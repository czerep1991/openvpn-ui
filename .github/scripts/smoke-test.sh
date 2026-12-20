#!/usr/bin/env bash
# Start test of the image, with a throwaway PKI and no OpenVPN server:
# - with server.conf mounted read-only, the start still grants the web user access to the PKI,
# - the start log has no errors, and the web user can read and write the PKI,
# - the login page carries a CSRF token, and a login without it is refused,
# - the login page shows EXPECT_VERSION, when it is set,
# - the admin from the environment can log in and open the dashboard,
# - no panic and no critical error after these requests.
# Without OpenVPN the dashboard logs that the management socket is missing,
# so errors after the start are not checked.
#
# Usage: smoke-test.sh IMAGE [PORT]
set -euo pipefail

IMAGE=${1:?usage: smoke-test.sh IMAGE [PORT]}
PORT=${2:-18080}
NAME="openvpn-ui-smoke-$$"
NAME_RO="$NAME-ro"
WORK=$(mktemp -d "${RUNNER_TEMP:-/tmp}/openvpn-ui-smoke.XXXXXX")
URL="http://127.0.0.1:$PORT"
PASSWORD=$(head -c 24 /dev/urandom | base64 | tr -d '/+=')
JAR="$WORK/cookies"

cleanup() {
  docker rm -f "$NAME" "$NAME_RO" >/dev/null 2>&1 || true
  # The container leaves files owned by root and UID 61195.
  docker run --rm -v "$WORK:/work" --entrypoint sh "$IMAGE" -c 'rm -rf /work/openvpn' >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

fail() {
  echo "FAIL: $*" >&2
  echo "--- container log ---" >&2
  docker logs "${LOG_NAME:-$NAME}" 2>&1 | grep -vE '^\s|^create table|^$' >&2 || true
  exit 1
}

# The web user lists and writes the PKI, and reads but cannot change the CA key.
check_pki_access() {
  docker exec -u openvpn-ui "$1" sh -ec '
    cd /etc/openvpn/pki
    ls private >/dev/null
    test -w private
    test -r index.txt
    test -w index.txt
    test -r private/ca.key
    test ! -w private/ca.key
  ' || fail "openvpn-ui cannot read and write the PKI ($2)"
}

# Throwaway PKI, same layout as the upstream docker-compose.yml. No DH, the UI does not need it.
mkdir -p "$WORK/openvpn/pki"
docker run --rm -e EASYRSA_BATCH=1 -v "$WORK/openvpn/pki:/pki" --entrypoint sh "$IMAGE" -ec '
  cd /usr/share/easy-rsa
  ./easyrsa --pki-dir=/tmp/pki init-pki
  cp -a /tmp/pki/. /pki/
  ./easyrsa --pki-dir=/pki --req-cn=smoke-test-ca build-ca nopass
  ./easyrsa --pki-dir=/pki build-server-full server nopass
  ./easyrsa --pki-dir=/pki gen-crl
  openvpn --genkey secret /pki/ta.key
  chmod -R go= /pki
' > "$WORK/pki.log" 2>&1 || { cat "$WORK/pki.log" >&2; fail "could not create the test PKI"; }

# Variant with server.conf mounted read-only, as on a host that keeps its own server.conf.
# The PKI is still owner-only, so the start script has to grant the access.
touch "$WORK/openvpn/server.conf"
LOG_NAME=$NAME_RO
docker run -d --name "$NAME_RO" \
  -e OPENVPN_ADMIN_USERNAME=admin \
  -e OPENVPN_ADMIN_PASSWORD="$PASSWORD" \
  -v "$WORK/openvpn:/etc/openvpn" \
  -v "$WORK/openvpn/server.conf:/etc/openvpn/server.conf:ro" \
  -v "$WORK/openvpn/pki:/usr/share/easy-rsa/pki" \
  "$IMAGE" >/dev/null
for _ in $(seq 1 30); do
  docker logs "$NAME_RO" 2>&1 | grep -q 'Starting OpenVPN UI!' && break
  [ "$(docker inspect -f '{{.State.Running}}' "$NAME_RO")" = true ] || fail "container with read-only server.conf stopped"
  sleep 1
done
RO_LOG=$(docker logs "$NAME_RO" 2>&1)
grep -q 'Starting OpenVPN UI!' <<< "$RO_LOG" || fail "container with read-only server.conf did not start"
grep -q 'INFO: /etc/openvpn/server.conf is not writable' <<< "$RO_LOG" || fail "no notice about the read-only server.conf"
if grep -E 'WARNING|ERROR|Read-only file system' <<< "$RO_LOG"; then
  fail "warnings in the start log with read-only server.conf"
fi
check_pki_access "$NAME_RO" "read-only server.conf"
docker rm -f "$NAME_RO" >/dev/null
rm "$WORK/openvpn/server.conf"
LOG_NAME=$NAME

docker run -d --name "$NAME" -p "127.0.0.1:$PORT:8080" \
  -e OPENVPN_ADMIN_USERNAME=admin \
  -e OPENVPN_ADMIN_PASSWORD="$PASSWORD" \
  -v "$WORK/openvpn:/etc/openvpn" \
  -v "$WORK/openvpn/pki:/usr/share/easy-rsa/pki" \
  "$IMAGE" >/dev/null

for _ in $(seq 1 30); do
  [ "$(curl -s -o /dev/null -w '%{http_code}' "$URL/login" || true)" = 200 ] && break
  [ "$(docker inspect -f '{{.State.Running}}' "$NAME")" = true ] || fail "container stopped"
  sleep 1
done
curl -sf -o /dev/null "$URL/login" || fail "login page does not answer"
START_LOG=$(docker logs "$NAME" 2>&1)
grep -q 'http server Running' <<< "$START_LOG" || fail "no start message"
if grep -E '\[E\]|\[C\]|panic|ERROR' <<< "$START_LOG"; then
  fail "errors in the start log"
fi
check_pki_access "$NAME" "writable server.conf"

page=$(curl -s -c "$JAR" "$URL/login" || true)
xsrf=$(sed -n 's/.*name="_xsrf" value="\([^"]*\)".*/\1/p' <<< "$page")
[ -n "$xsrf" ] || fail "login form has no _xsrf token"
if [ -n "${EXPECT_VERSION:-}" ]; then
  grep -qF ">v$EXPECT_VERSION<" <<< "$page" || fail "login page does not show version $EXPECT_VERSION"
fi

code=$(curl -s -o /dev/null -w '%{http_code}' --data-urlencode login=admin --data-urlencode "password=$PASSWORD" "$URL/login" || true)
[ "$code" = 403 ] || fail "login without _xsrf answered $code, expected 403"

reply=$(curl -s -o /dev/null -b "$JAR" -c "$JAR" -w '%{http_code} %{redirect_url}' \
  --data-urlencode "_xsrf=$xsrf" --data-urlencode login=admin --data-urlencode "password=$PASSWORD" "$URL/login" || true)
code=${reply%% *}
location=${reply#* }
[ "$code" = 303 ] && [ "$location" = "$URL/" ] || fail "login answered $code $location, expected 303 to /"

code=$(curl -s -o /dev/null -b "$JAR" -w '%{http_code}' "$URL/" || true)
[ "$code" = 200 ] || fail "dashboard answered $code"

if docker logs "$NAME" 2>&1 | grep -E '\[C\]|panic'; then
  fail "panic or critical error after the requests"
fi

echo "OK: $IMAGE starts, also with read-only server.conf, the web user can use the PKI, the login page answers, the admin logs in, CSRF is enforced."
