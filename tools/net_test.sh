#!/usr/bin/env bash
# Two instance network test on localhost, headless (what CI runs on Linux).
# Needs GODOT_BIN or "godot" on the PATH. Exit code 0 = host and guest agree.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT_BIN:-godot}"
SPEED="${1:-4}"
PORT=24699
mkdir -p out
rm -f out/host/track.csv out/client/track.csv
"$GODOT" --headless --path . -- --netplay=host --demo --speed="$SPEED" --port="$PORT" > out/host.log 2>&1 &
HOST_PID=$!
"$GODOT" --headless --path . -- --netplay=client --demo --port="$PORT" > out/client.log 2>&1
CLIENT=$?
wait "$HOST_PID"
HOST=$?
grep -h -E "NET |FRAMES|AUTOPLAY" out/host.log out/client.log
if [ "$HOST" -ne 0 ] || [ "$CLIENT" -ne 0 ]; then
	echo "host exit $HOST, guest exit $CLIENT"
	exit 1
fi
"$GODOT" --headless --path . -s res://tools/net_compare.gd -- "$SPEED"
