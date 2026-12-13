#!/bin/bash
# prep_enemy.sh <Name> "<source text>"  — Workspace.<Name>Static_autosetup -> ServerStorage.CreatorStore.Enemies.<Name>
# (assets/enemies/tools/prep_r15.lua with its placeholders filled in, run in the Edit DataModel).
here="$(cd "$(dirname "$0")" && pwd)"; repo="$(cd "$here/../.." && pwd)"
tmp="$(mktemp -t prep_enemy).luau"
python3 - "$repo/assets/enemies/tools/prep_r15.lua" "$1" "$2" > "$tmp" <<'PY'
import sys
s = open(sys.argv[1]).read().replace("__NAME__", sys.argv[2])
if len(sys.argv) > 3 and sys.argv[3]:
    s = s.replace("__SOURCE__", sys.argv[3])
print(s)
PY
python3 "$here/studio.py" lua Edit "$tmp"; rm -f "$tmp"
