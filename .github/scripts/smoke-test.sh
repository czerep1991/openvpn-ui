#!/usr/bin/env bash
# Start test of the image, with a throwaway PKI and no OpenVPN server:
# - the start log has no errors,
# - the login page carries a CSRF token, and a login without it is refused,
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
WORK=$(mktemp -d "${RUNNER_TEMP:-/tmp}/openvpn-ui-smoke.XXXXXX")
URL="http://127.0.0.1:$PORT"
PASSWORD=$(head -c 24 /dev/urandom | base64 | tr -d '/+=')
JAR="$WORK/cookies"

cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  # The container leaves files owned by root and UID 61195.
  docker run --rm -v "$WORK:/work" --entrypoint sh "$IMAGE" -c 'rm -rf /work/openvpn' >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

fail() {
  echo "FAIL: $*" >&2
  echo "--- container log ---" >&2
  docker logs "$NAME" 2>&1 | grep -vE '^\s|^create table|^$' >&2 || true
  exit 1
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
' > "$WORK/pki.log" 2>&1 || { cat "$WORK/pki.log" >&2; fail "could not create the test PKI"; }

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

page=$(curl -s -c "$JAR" "$URL/login" || true)
xsrf=$(sed -n 's/.*name="_xsrf" value="\([^"]*\)".*/\1/p' <<< "$page")
[ -n "$xsrf" ] || fail "login form has no _xsrf token"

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

echo "OK: $IMAGE starts, the login page answers, the admin logs in, CSRF is enforced."
