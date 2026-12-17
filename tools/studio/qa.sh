#!/bin/sh
# qa.sh TREE NAME [edit|close]
#   A test window of your own, so the owner's Studio window is never touched.
#   Builds TREE's code into TREE/build/NAME.rbxl, (re)opens that place in its own Studio window,
#   presses Play, starts a Career heist and prints console failures.
#     edit    stop after opening (Edit mode, no playtest)
#     close   stop the playtest and close the window; nothing is built or opened
#   QA_TESTER=1 in the environment: once the heist has started, the session is made a tester's
#   (`night career econ tester`: every weapon, endless rounds, $100,000, the 2,000 health bar).
#   Without it the window is a brand-new regular player, as the game is since 2026-12-16.
#   The window makes no sound: the place it is built from has one script more than the tree's,
#   QaMute.client.luau beside this file, which holds every sound in each of its playtests at
#   volume 0 (the owner, 2026-12-17: "mute all future test windows"). QA_SOUND=1 in the
#   environment leaves it out. No Studio setting is used for it: those are saved for every window.
#   The window's id is written to TREE/build/NAME.id. Name it on every later call:
#     export STUDIO_ID=$(cat build/NAME.id)
#   NAME must not be heist or heist-test: those windows are the owner's. Nothing here reaches any
#   window but NAME.rbxl, and only the process that was started for TREE/build/NAME.rbxl is ever
#   closed. The daemon (studiod.py) must already be running. Notes: tools/studio/README.md and
#   docs/WORKING.md.
HERE=$(cd "$(dirname "$0")" && pwd)
TREE=$1; NAME=$2; MODE=$3
case "$NAME" in ""|heist|heist-test) echo "qa.sh: bad name '$NAME'"; exit 2;; esac
[ -d "$TREE/src" ] || { echo "qa.sh: no tree at $TREE"; exit 2; }
cd "$TREE" || exit 2
TREE=$(pwd)
nap() { python3 -c "import time; time.sleep($1)"; }
winid() {
  STUDIO_ID=none python3 "$HERE/studio.py" list_roblox_studios '{}' 2>/dev/null | NAME=$NAME python3 -c '
import sys, json, os
try:
    d = json.load(sys.stdin)
except Exception:
    d = {"studios": []}
for s in d.get("studios", []):
    if s.get("name") == os.environ["NAME"] + ".rbxl":
        print(s["id"])
        break
'
}
ID=$(winid)
if [ -n "$ID" ]; then
  STUDIO_ID=$ID python3 "$HERE/studio.py" start_stop_play '{"is_start":false}' 2>&1 | tail -1
  PID=$(pgrep -f "localPlaceFile.*$TREE/build/$NAME.rbxl" | head -1)
  if [ -z "$PID" ]; then
    echo "qa.sh: $NAME.rbxl is open but not from $TREE/build: closing nothing. Use hotload.py instead."
    exit 3
  fi
  kill -INT "$PID"; nap 4; kill -HUP "$PID" 2>/dev/null; nap 2
fi
if [ "$MODE" = "close" ]; then
  rm -f "build/$NAME.id"
  [ -n "$ID" ] && echo "closed $NAME.rbxl" || echo "qa.sh: $NAME.rbxl was not open"
  exit 0
fi
mkdir -p build
# The project the window's place is built from: the tree's own, and for a silent window (every
# one, without QA_SOUND) a copy of it in build/ with QaMute as a LocalScript in ReplicatedFirst.
PROJECT=default.project.json
if [ -z "$QA_SOUND" ]; then
  python3 -c '
import json, os, sys
mute, out = sys.argv[1], sys.argv[2]
p = json.load(open("default.project.json"))
def rel(node):
    if isinstance(node, dict):
        for k, v in node.items():
            if k == "$path" and isinstance(v, str) and not os.path.isabs(v):
                node[k] = "../" + v
            else:
                rel(v)
rel(p["tree"])
first = p["tree"].setdefault("ReplicatedFirst", {"$className": "ReplicatedFirst"})
first["QaMute"] = {"$path": os.path.relpath(mute, os.path.dirname(os.path.abspath(out)))}
json.dump(p, open(out, "w"), indent=2)
' "$HERE/QaMute.client.luau" "build/$NAME.project.json" && PROJECT="build/$NAME.project.json"
  [ "$PROJECT" = default.project.json ] && echo "qa.sh: could not write the silent project: THIS WINDOW WILL MAKE SOUND"
fi
~/.rokit/bin/rojo build "$PROJECT" -o "build/$NAME.rbxl" 2>&1 | tail -1
# (Studio 0.751, 2026-12-15: `open -a RobloxStudio <file>` now stops at Studio's start page with
# no place open, and `open --args` never reaches Studio. Its own binary run on the file is what
# Studio itself does for a local place. STUDIO_BIN: another install's path.)
# (Started in a session of its own with INT and HUP as Studio expects them: `close` above ends
# it with those, and under nohup or a plain `&` both are ignored and the window never closes.)
python3 -c '
import os, signal, subprocess, sys
def own():
    os.setsid()
    signal.signal(signal.SIGHUP, signal.SIG_DFL)
    signal.signal(signal.SIGINT, signal.SIG_DFL)
subprocess.Popen(sys.argv[1:], preexec_fn=own, stdin=subprocess.DEVNULL,
                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
' "${STUDIO_BIN:-/Applications/RobloxStudio.app/Contents/MacOS/RobloxStudio}" \
  -localPlaceFile "$TREE/build/$NAME.rbxl" -task EditFile
ID=
for i in $(seq 1 40); do
  nap 3
  ID=$(winid)
  if [ -n "$ID" ]; then break; fi
done
if [ -z "$ID" ]; then echo "qa.sh: $NAME.rbxl did not open: nothing sent"; exit 1; fi
echo "$ID" > "build/$NAME.id"
export STUDIO_ID=$ID
echo "window $NAME.rbxl id: $ID"
[ "$MODE" = "edit" ] && exit 0
nap 6
python3 "$HERE/studio.py" start_stop_play '{"is_start":true}' 2>&1 | tail -1
nap 14
if [ -z "$QA_SOUND" ]; then
  # (Run once more from here: it says whether the window is silent, and silences it if the
  # script in the place did not run.)
  python3 "$HERE/studio.py" lua Client "$HERE/QaMute.client.luau" 2>&1 | grep -o "\[QaMute\].*" | tail -1 \
    | grep . || echo "qa.sh: SOUND IS ON in $NAME.rbxl: QaMute did not answer"
fi
python3 "$HERE/dbg.py" start Career 2>&1 | tail -1
nap 8
python3 "$HERE/dbg.py" night career phase heist 2>&1 | tail -1
nap 5
python3 "$HERE/dbg.py" night state 2>&1 | grep -o '"Phase":"[A-Za-z]*"'
if [ -n "$QA_TESTER" ]; then
  python3 "$HERE/dbg.py" night career econ tester 2>&1 | tail -1 | cut -c1-120
fi
# anything that failed to build (a bad enum member passes the compile check)
python3 "$HERE/studio.py" get_console_output '{}' 2>&1 | grep -i "failed:\|attempt to\|is not a valid member" | sort | uniq -c | head -8
exit 0
