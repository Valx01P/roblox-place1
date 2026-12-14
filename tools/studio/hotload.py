#!/usr/bin/env python3
"""hotload.py FILE... — put changed source files into an already-open Studio window, no relaunch.

For when a new Studio window cannot be opened (on 2026-12-14 every new launch stopped at Roblox's
"Login to continue in Studio" dialog, while the windows already open kept working) and the window
is not connected to `rojo serve`. Stops the playtest in the window, then sets each script's source
in the edit view from the file (ScriptEditorService:UpdateSourceAsync: setting Source directly is
refused from 200000 chars up). A ModuleScript that does not exist yet is created. Press Play
afterwards (`studio.py start_stop_play '{"is_start":true}'`).

  STUDIO_ID=<window id> python3 tools/studio/hotload.py src/server/Nights/Career/Base.luau ...

Env: STUDIO_ID (required: the window's id from `studio.py list_roblox_studios '{}'`),
     HOT_ROOT (the tree the files are read from, default this repo: a side worktree, say).
Paths are relative to that tree. Mapping, as default.project.json: src/server ->
ServerScriptService.Server, src/shared -> ReplicatedStorage.Shared, src/client ->
StarterPlayer.StarterPlayerScripts.Client; `init.luau` is its folder's own script, `X.server.luau` a
Script, `X.client.luau` a LocalScript. Only .luau sources: not the project file, not assets.
The change lives in that window's memory only (it is not saved to the place file).
"""
import json, os, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))
ROOT = os.environ.get("HOT_ROOT", REPO)
ROOTS = {
    "src/server": ["ServerScriptService", "Server"],
    "src/shared": ["ReplicatedStorage", "Shared"],
    "src/client": ["StarterPlayer", "StarterPlayerScripts", "Client"],
}
EQ = "=" * 7  # the long string's level: no source holds "]=======]"

LUA = """
local path = { %(path)s }
local at = game:GetService(path[1])
for i = 2, #path do
	local nxt = at:FindFirstChild(path[i])
	if not nxt then
		if i < #path then return "no " .. path[i] .. " under " .. at:GetFullName() end
		nxt = Instance.new("%(cls)s")
		nxt.Name = path[i]
		nxt.Parent = at
	end
	at = nxt
end
if not at:IsA("LuaSourceContainer") then return at:GetFullName() .. " is a " .. at.ClassName end
local src = [%(eq)s[
%(src)s]%(eq)s]
local was = #at.Source
-- (Script.Source refuses 200000 chars or more; the script editor's own call takes any length.)
game:GetService("ScriptEditorService"):UpdateSourceAsync(at, function()
	return src
end)
return at:GetFullName() .. ": " .. was .. " -> " .. #at.Source .. " chars"
"""


def studio(*a, inp=None):
    r = subprocess.run(
        [sys.executable, os.path.join(HERE, "studio.py"), *a], input=inp, capture_output=True, text=True
    )
    out = (r.stdout + r.stderr).strip()
    return out.splitlines()[-1] if out else ""


def main():
    files = sys.argv[1:]
    if not files or not os.environ.get("STUDIO_ID"):
        print(__doc__)
        sys.exit(1)
    print("stop:", studio("start_stop_play", '{"is_start":false}'))
    for f in files:
        rel = os.path.relpath(os.path.abspath(os.path.join(ROOT, f)), ROOT)
        base = next((k for k in ROOTS if rel.startswith(k + "/")), None)
        if not base or not rel.endswith(".luau"):
            print(f"{rel}: not a source file under src/server, src/shared or src/client: skipped")
            continue
        segs = rel[len(base) + 1 :].split("/")
        name, cls = segs[-1], "ModuleScript"
        if name.endswith(".server.luau"):
            stem, cls = name[: -len(".server.luau")], "Script"
        elif name.endswith(".client.luau"):
            stem, cls = name[: -len(".client.luau")], "LocalScript"
        else:
            stem = name[: -len(".luau")]
        path = ROOTS[base] + segs[:-1] + ([] if stem == "init" else [stem])
        src = open(os.path.join(ROOT, rel)).read()
        if "]" + EQ + "]" in src:
            print(f"{rel}: holds the loader's own string bracket: skipped")
            continue
        lua = LUA % {"path": ", ".join(json.dumps(x) for x in path), "cls": cls, "eq": EQ, "src": src}
        print(studio("lua", "Edit", "-", inp=lua))


if __name__ == "__main__":
    main()
