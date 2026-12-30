#!/bin/sh
# Runs a host and a guest side by side on this machine.
# Usage: tests/coop.sh [godot] [--relay=127.0.0.1:1883 ...]
# With --relay they play by room code through that MQTT broker instead.
GODOT="${1:-godot}"
[ $# -gt 0 ] && shift
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
mkdir -p "$WORK/sync" "$WORK/host" "$WORK/guest"
for role in host guest; do
	HOME="$WORK/$role" XDG_DATA_HOME="$WORK/$role/data" timeout 240 "$GODOT" --headless --path "$ROOT" res://tests/coop.tscn -- --role "$role" --dir "$WORK/sync" "$@" > "$WORK/$role.log" 2>&1 &
	eval "PID_$role=$!"
done
wait "$PID_host"; H=$?
wait "$PID_guest"; G=$?
grep -hE "PASS|FAIL|passed|SCRIPT ERROR|^ERROR|   at:" "$WORK/host.log" "$WORK/guest.log"
echo "host exit $H, guest exit $G, logs in $WORK"
[ "$H" = 0 ] && [ "$G" = 0 ]
