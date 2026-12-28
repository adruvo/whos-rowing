#!/usr/bin/env bash
# Network test on localhost, headless (what CI runs on Linux).
#   tools/net_test.sh [speed] [guests] [round trip ms] [jitter ms] [loss percent]
#                      [river] [leg]
# NET_FULL=1: all four legs of the river instead of the two of the demo.
# NET_STAGE=open: a voyage on the open river, or the id of a stage (StageDefs.IDS).
# NET_MOST=3: the open river ends after so many stretches. NET_SEED=5: another river.
# NET_HANDS=1: the guests play with both hands, and the host tells what the crew got to do (TALLY).
# NET_PORT=24800: a port of its own, for two of them at once.
# NET_VERBOSE=1: the logs name every resource that is left at the end.
# Needs GODOT_BIN or "godot" on the PATH. Exit code 0 = host and guests agree.
set -u
cd "$(dirname "$0")/.."
GODOT="${GODOT_BIN:-godot}"
SPEED="${1:-4}"
GUESTS="${2:-1}"
DELAY="${3:-0}"
JITTER="${4:-0}"
LOSS="${5:-0}"
PORT="${NET_PORT:-24699}"
SHORT="--demo"
if [ -n "${NET_FULL:-}" ]; then SHORT=""; fi
LINE="$SHORT --speed=$SPEED --port=$PORT --crew=$((GUESTS + 1)) --delay=$DELAY --jitter=$JITTER --loss=$LOSS"
if [ -n "${6:-}" ]; then LINE="$LINE --river=$6"; fi
if [ -n "${7:-}" ]; then LINE="$LINE --leg=$7"; fi
if [ -n "${NET_MOST:-}" ]; then LINE="$LINE --most=$NET_MOST"; fi
if [ -n "${NET_SEED:-}" ]; then LINE="$LINE --seed=$NET_SEED"; fi
if [ -n "${NET_STAGE:-}" ]; then LINE="$LINE --stage=$NET_STAGE"; fi
if [ -n "${NET_HANDS:-}" ]; then LINE="$LINE --hands"; fi
mkdir -p out
rm -f out/host.log out/guest*.log out/host/track.csv out/guest*/track.csv
PIDS=""
for ROLE in host $(seq -f "guest%g" 1 "$GUESTS"); do
	# shellcheck disable=SC2086
	"$GODOT" --headless --path . ${NET_VERBOSE:+--verbose} -- --netplay="$ROLE" $LINE > "out/$ROLE.log" 2>&1 &
	PIDS="$PIDS $!"
done
FAILED=0
for PID in $PIDS; do
	wait "$PID" || FAILED=1
done
grep -H -E "NET |TALLY|FRAMES|AUTOPLAY|SCRIPT ERROR" out/host.log out/guest*.log
if [ "$FAILED" -ne 0 ]; then
	echo "an instance failed"
	exit 1
fi
"$GODOT" --headless --path . -s res://tools/net_compare.gd -- "$GUESTS" "$DELAY" "$JITTER"
