#!/usr/bin/env bash
# Crew trouble test, see tools/net_trouble.cmd.
#   tools/net_trouble.sh [round trip ms] [jitter ms] [loss percent] [port] [river] [trouble|stalls]
# Needs GODOT_BIN or "godot" on the PATH.
set -u
cd "$(dirname "$0")/.."
mkdir -p out
export NO_STEAM=1
"${GODOT_BIN:-godot}" --headless --path . -s res://tools/net_trouble_run.gd -- "$@"
