#!/bin/sh
# Tests the online link against a local mosquitto with a throwaway certificate.
# Usage: tests/relay.sh [godot]     (needs mosquitto and openssl)
GODOT="${1:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost" \
	-keyout "$WORK/key.pem" -out "$WORK/ca.crt" 2>/dev/null
chmod 644 "$WORK/key.pem"; chmod 755 "$WORK"
cat > "$WORK/broker.conf" <<CONF
listener 8883
allow_anonymous true
certfile $WORK/ca.crt
keyfile $WORK/key.pem
CONF
HOME="$WORK" XDG_DATA_HOME="$WORK/data" timeout 300 "$GODOT" --headless --path "$ROOT" -s res://tests/relay.gd -- \
	--config "$WORK/broker.conf" --relay=localhost:1,tls://localhost:8883 --relay-ca="$WORK/ca.crt"
CODE=$?
pkill -f "mosquitto -c $WORK/broker.conf"
exit $CODE
