#!/usr/bin/env bash
# Throwaway demo of openvpn-ui for the README screenshots: an OpenVPN server
# (ozon08/openvpn-server), the UI image, made-up certificates and two connected
# test clients. Everything lives in DIR and in containers named ovu-demo-*.
# Never point the screenshots at a real instance: the repo is public.
#
# Usage: demo-env.sh up|down [DIR]
#   up    builds the PKI, starts the containers and writes DIR/.env for capture.mjs
#   down  removes the containers, the network and DIR
# Env: UI_IMAGE (default ghcr.io/czerep1991/openvpn-ui:latest),
#      SERVER_IMAGE (default ozon08/openvpn-server:latest), UI_PORT (default 18090)
set -euo pipefail

CMD=${1:?usage: demo-env.sh up|down [DIR]}
DIR=${2:-${TMPDIR:-/tmp}/openvpn-ui-demo}
UI_IMAGE=${UI_IMAGE:-ghcr.io/czerep1991/openvpn-ui:latest}
SERVER_IMAGE=${SERVER_IMAGE:-ozon08/openvpn-server:latest}
UI_PORT=${UI_PORT:-18090}
NET=ovu-demo
URL="http://127.0.0.1:$UI_PORT"
CLIENTS_UP="alice-laptop office-gateway"
CERTS="alice-laptop bob-phone office-gateway carol-tablet"
REVOKE="carol-tablet"

down() {
  # shellcheck disable=SC2046,SC2086 # word splitting of the client list is intended
  docker rm -f ovu-demo-ui ovu-demo-server $(printf 'ovu-demo-%s ' $CLIENTS_UP) >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
  if [ -d "$DIR" ]; then
    # The containers leave files owned by root and UID 61195.
    docker run --rm -v "$(dirname "$DIR"):/work" --entrypoint sh "$UI_IMAGE" \
      -c "rm -rf '/work/$(basename "$DIR")'" >/dev/null 2>&1 || true
    rm -rf "$DIR"
  fi
}

wait_for() { # wait_for SECONDS DESCRIPTION COMMAND...
  local n=$1 what=$2; shift 2
  for _ in $(seq 1 "$n"); do "$@" >/dev/null 2>&1 && return 0; sleep 1; done
  echo "timeout: $what" >&2; exit 1
}

xsrf_of() { sed -n 's/.*name="_xsrf" value="\([^"]*\)".*/\1/p' | head -n 1; }

up() {
  [ ! -e "$DIR" ] || { echo "$DIR exists, run: $0 down $DIR" >&2; exit 1; }
  mkdir -p "$DIR"/{pki,clients,config,staticclients,log,run,db}
  : > "$DIR/server.conf"
  local pass jar; pass=$(head -c 18 /dev/urandom | base64 | tr -d '/+=')
  jar="$DIR/cookies"

  echo "PKI (demo CA, 2048-bit DH)..."
  docker run --rm -e EASYRSA_BATCH=1 -v "$DIR/pki:/pki" --entrypoint sh "$UI_IMAGE" -ec '
    cd /usr/share/easy-rsa
    ./easyrsa --pki-dir=/tmp/pki init-pki
    cp -a /tmp/pki/. /pki/
    ./easyrsa --pki-dir=/pki --req-cn="Demo CA" build-ca nopass
    ./easyrsa --pki-dir=/pki build-server-full server nopass
    ./easyrsa --pki-dir=/pki gen-crl
    openssl dhparam -dsaparam -out /pki/dh.pem 2048
    openvpn --genkey secret /pki/ta.key
    chmod -R go= /pki
  ' > "$DIR/pki.log" 2>&1 || { cat "$DIR/pki.log" >&2; exit 1; }

  docker network create "$NET" >/dev/null

  echo "UI ($UI_IMAGE), writes the default server.conf..."
  docker run -d --name ovu-demo-ui --network "$NET" -p "127.0.0.1:$UI_PORT:8080" \
    -e OPENVPN_ADMIN_USERNAME=admin -e OPENVPN_ADMIN_PASSWORD="$pass" \
    -v "$DIR/server.conf:/etc/openvpn/server.conf" \
    -v "$DIR/config:/etc/openvpn/config" -v "$DIR/clients:/etc/openvpn/clients" \
    -v "$DIR/staticclients:/etc/openvpn/staticclients" -v "$DIR/pki:/etc/openvpn/pki" \
    -v "$DIR/run:/etc/openvpn/run" -v "$DIR/log:/etc/openvpn/log:ro" \
    -v "$DIR/log:/var/log/openvpn:ro" -v "$DIR/db:/opt/openvpn-ui/db" \
    -v "$DIR/pki:/usr/share/easy-rsa/pki" "$UI_IMAGE" >/dev/null
  wait_for 60 "UI login page" curl -sf "$URL/login"
  wait_for 30 "server.conf" test -s "$DIR/server.conf"

  echo "OpenVPN server ($SERVER_IMAGE)..."
  docker run -d --name ovu-demo-server --network "$NET" \
    --cap-add NET_ADMIN --device /dev/net/tun --sysctl net.ipv4.ip_forward=1 \
    -e TRUST_SUB=10.0.70.0/24 -e GUEST_SUB=10.0.71.0/24 -e HOME_SUB=192.168.88.0/24 \
    -v "$DIR/pki:/etc/openvpn/pki" -v "$DIR/clients:/etc/openvpn/clients" \
    -v "$DIR/config:/etc/openvpn/config" -v "$DIR/staticclients:/etc/openvpn/staticclients" \
    -v "$DIR/log:/var/log/openvpn" -v "$DIR/server.conf:/etc/openvpn/server.conf" \
    -v "$DIR/run:/etc/openvpn/run" "$SERVER_IMAGE" >/dev/null
  wait_for 60 "management socket" docker exec ovu-demo-server test -S /etc/openvpn/run/mi.sock
  # Older server images do not hand the socket to the openvpn-mi group themselves.
  docker exec ovu-demo-server sh -c 'chgrp 61194 /etc/openvpn/run/mi.sock && chmod g+rw /etc/openvpn/run/mi.sock'
  # The server writes its logs with mode 0600, the UI reads them as another user.
  docker exec ovu-demo-server sh -c 'chmod 0644 /var/log/openvpn/*.log'

  echo "Certificates: $CERTS (revoked: $REVOKE)..."
  local x
  x=$(curl -s -c "$jar" "$URL/login" | xsrf_of)
  curl -s -o /dev/null -b "$jar" -c "$jar" --data-urlencode "_xsrf=$x" \
    --data-urlencode login=admin --data-urlencode "password=$pass" "$URL/login"
  for name in $CERTS; do
    x=$(curl -s -b "$jar" -c "$jar" "$URL/certificates" | xsrf_of)
    curl -s -o /dev/null -b "$jar" -c "$jar" --data-urlencode "_xsrf=$x" \
      --data-urlencode "Name=$name" --data-urlencode EasyRSACertExpire=825 \
      --data-urlencode EasyRSAReqEmail="$name@example.com" "$URL/certificates"
    wait_for 30 "profile $name" test -s "$DIR/clients/$name.ovpn"
  done
  for name in $REVOKE; do
    local page action
    page=$(curl -s -b "$jar" -c "$jar" "$URL/certificates")
    x=$(xsrf_of <<< "$page")
    action=$(grep -o "action=\"/certificates/revoke/$name/[^\"]*\"" <<< "$page" | head -n 1 | cut -d'"' -f2)
    [ -n "$action" ] || { echo "no revoke form for $name" >&2; exit 1; }
    curl -s -o /dev/null -b "$jar" -c "$jar" --data-urlencode "_xsrf=$x" "$URL$action"
  done

  # The server drops to nobody and has to read the CRL the UI rewrote.
  docker exec ovu-demo-server sh -c 'chmod o+x /etc/openvpn/pki && chmod 0644 /etc/openvpn/pki/crl.pem'

  echo "Test clients: $CLIENTS_UP..."
  for name in $CLIENTS_UP; do
    # Profiles have mode 0600 and belong to the web user.
    docker exec ovu-demo-ui cat "/etc/openvpn/clients/$name.ovpn" | sed \
      -e 's/^remote .*/remote ovu-demo-server 1194/' -e '/redirect-gateway/d' \
      -e '/^user /d' -e '/^group /d' > "$DIR/$name.client.ovpn"
    docker run -d --name "ovu-demo-$name" --network "$NET" --cap-add NET_ADMIN \
      --device /dev/net/tun -v "$DIR/$name.client.ovpn:/client.ovpn:ro" \
      --entrypoint openvpn "$SERVER_IMAGE" --config /client.ovpn >/dev/null
  done
  wait_for 60 "connected clients" sh -c "docker exec ovu-demo-server grep -c '^CLIENT_LIST' \
    /var/log/openvpn/openvpn-status.log | grep -qx $(wc -w <<< "$CLIENTS_UP")"
  # A little traffic, so the counters are not zero.
  for name in $CLIENTS_UP; do
    docker exec "ovu-demo-$name" ping -c 20 -i 0.2 -s 1200 10.0.70.1 >/dev/null 2>&1 || true
  done

  echo "Waiting for the monitor to record the sessions..."
  wait_for 150 "monitor sessions" sh -c "curl -s -b '$jar' '$URL/monitor' | grep -q office-gateway"

  printf 'UI_URL=%s\nUI_USER=admin\nUI_PASS=%s\n' "$URL" "$pass" > "$DIR/.env"
  chmod 600 "$DIR/.env"
  echo "Ready: $URL (credentials in $DIR/.env)"
}

case $CMD in
  up) up ;;
  down) down ;;
  *) echo "usage: demo-env.sh up|down [DIR]" >&2; exit 2 ;;
esac
