#!/usr/bin/env python3
"""prop_gallery.py [--label NAME] [--out DIR] [--modes lit,dark] [--old] [--only kind,kind,...] [--keep]

Photographs the prop gallery (`night props`, server Career/PropGallery) as contact sheets: every
kind of furniture and fitting the houses are furnished with, each on the floor against the wall
under a plate with its name, the look it wears (mesh, build, store or parts) and what it is made
of. <out>/<sheet>_<mode>.jpg, one picture a sheet (P1, P2, ...). The loot's twin is
loot_gallery.py; the switch is Shared.CareerLooks' NEW_HOUSE_PROPS.

  --label NAME    the folder under build/gallery/ (default: props- and the date and time)
  --out DIR       another folder for the pictures instead
  --modes a,b     lit (the room's lamps), dark (a torch like the flashlight's); default lit,dark
  --old           every kind in its old build, whatever the switch says (a "before" set)
  --only k,...    just these kinds, by their builders' names (washer,armchair: a piece being worked on)
  --keep          leave the gallery standing and the playtest running (`night props go` to walk in)

STUDIO_ID must name the Studio window to use (studio.py list_roblox_studios '{}'): the script
won't run without it, so it can't land in somebody else's window. If that window is in Edit
mode it presses Play, starts Career, and stops again when it's done (unless --keep).
"""
import json, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
FOV = 40  # degrees: flatter than the game's 70, so the back shelf isn't much smaller than the front

def run(script, *args, timeout=240):
    p = subprocess.run([sys.executable, os.path.join(HERE, script), *args], capture_output=True, text=True, timeout=timeout)
    return (p.stdout or p.stderr).strip()

def studio(tool, args=None):
    return run("studio.py", tool, json.dumps(args or {}))

def lua(where, code):
    return studio("execute_luau", {"datamodel_type": where, "code": code})

def dbg(*args):
    out = run("dbg.py", *args)
    try:
        return json.loads(out)
    except ValueError:
        return out

def wait_for(what, fn, seconds):
    t0 = time.time()
    while time.time() - t0 < seconds:
        if fn():
            return
        time.sleep(2)
    sys.exit("gave up waiting for " + what)

SETUP = """
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera
shared.__propShot = shared.__propShot or { fov = cam.FieldOfView, type = cam.CameraType, hud = {} }
local st = shared.__propShot
for _, g in Players.LocalPlayer.PlayerGui:GetChildren() do
	if g:IsA("ScreenGui") and g.Enabled then
		table.insert(st.hud, g)
		g.Enabled = false
	end
end
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
pcall(function() RunService:UnbindFromRenderStep("PropGalleryCam") end)
-- (the game puts the camera back each frame: pin it after everything else)
RunService:BindToRenderStep("PropGalleryCam", Enum.RenderPriority.Last.Value + 10, function()
	if st.cf then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.FieldOfView = %d
		cam.CFrame = st.cf
	end
end)
local v = cam.ViewportSize
return string.format("%%d %%d", v.X, v.Y)
""" % FOV

AIM = """
local st = shared.__propShot
st.cf = CFrame.lookAt(Vector3.new(%f, %f, %f), Vector3.new(%f, %f, %f))
task.wait(0.6)
return "ok"
"""

RESTORE = """
local st = shared.__propShot
if st then
	pcall(function() game:GetService("RunService"):UnbindFromRenderStep("PropGalleryCam") end)
	local cam = workspace.CurrentCamera
	cam.FieldOfView = st.fov
	-- (Studio puts the camera's type back as it was when this call began, pinned: so change it
	-- once the call is over, or the view stays where the last picture was taken)
	local was = st.type
	task.delay(0.5, function()
		cam.CameraType = was
	end)
	for _, g in st.hud do
		g.Enabled = true
	end
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
	shared.__propShot = nil
end
return "ok"
"""

PITCH = 12  # degrees the camera looks down

def frame(s, tan_h, tan_v):
    """Where the camera stands and what it looks at, so a whole sheet is in the picture with a
    small margin: the nearest spot along a fixed downward line of sight from which every corner
    of the stepped shelves (front foot, front shelf's top, back top) is inside the view."""
    import math
    p = math.radians(PITCH)
    fwd = (0.0, -math.sin(p), math.cos(p))  # (the shelves face -Z: the camera looks toward +Z)
    up = (0.0, math.cos(p), math.sin(p))
    z0, z1 = s["z"] - s["d"] / 2, s["z"] + s["d"] / 2
    y0 = s["y"] - s["h"] / 2
    pts = []
    for dx in (-s["w"] / 2, s["w"] / 2):
        pts += [(s["x"] + dx, y0, z0), (s["x"] + dx, y0 + s["front"], z0), (s["x"] + dx, y0 + s["h"], z1)]
    best = None
    dist = 4.0
    while dist < 200 and not best:
        for k in range(0, 21):
            aim_y = y0 + s["h"] * k / 20
            cam = (s["x"], aim_y - fwd[1] * dist, s["z"] - fwd[2] * dist)
            ok = True
            for q in pts:
                v = (q[0] - cam[0], q[1] - cam[1], q[2] - cam[2])
                depth = v[1] * fwd[1] + v[2] * fwd[2]
                if depth <= 0.1 or abs(v[0]) / depth > tan_h * 0.96 or abs(v[1] * up[1] + v[2] * up[2]) / depth > tan_v * 0.94:
                    ok = False
                    break
            if ok:
                best = (cam, (s["x"], aim_y, s["z"]))
                break
        dist += 0.25
    if not best:
        sys.exit("could not frame sheet %s" % s.get("name"))
    return best

def main():
    import math
    a = sys.argv[1:]
    opt = {"label": "props-" + time.strftime("%Y%m%d-%H%M%S"), "modes": "lit,dark", "only": "", "out": ""}
    flags = set()
    i = 0
    while i < len(a):
        if a[i] in ("--label", "--modes", "--only", "--out"):
            opt[a[i][2:]] = a[i + 1]
            i += 2
        elif a[i] in ("--old", "--keep"):
            flags.add(a[i][2:])
            i += 1
        else:
            sys.exit(__doc__)
    if not os.environ.get("STUDIO_ID"):
        sys.exit("set STUDIO_ID to your Studio window's id first (studio.py list_roblox_studios '{}')")
    out_dir = opt["out"] or os.path.join(ROOT, "build", "gallery", opt["label"])
    os.makedirs(out_dir, exist_ok=True)

    started = False
    if "Play" not in studio("get_studio_state"):
        studio("start_stop_play", {"is_start": True})
        started = True
        wait_for("[Server] running", lambda: "[Server] running" in studio("get_console_output"), 120)
    state = dbg("night", "state")
    if not (isinstance(state, dict) and state.get("Phase")):
        dbg("start", "Career")
        wait_for("Career's base camp", lambda: isinstance(dbg("night", "state"), dict) and dbg("night", "state").get("Phase") == "Base", 90)
        time.sleep(3)

    w, h = (int(x) for x in lua("Client", SETUP).split())
    tan_v = math.tan(math.radians(FOV / 2))
    tan_h = tan_v * w / h
    shots = []
    try:
        for mode in opt["modes"].split(","):
            what = mode + (",old" if "old" in flags else "")
            g = dbg("night", "props", what, *([opt["only"]] if opt["only"] else []))
            if not isinstance(g, dict) or "sheets" not in g:
                sys.exit("night props said: %s" % (g,))
            time.sleep(2.5)  # (the models and their textures arrive)
            for key in sorted(g["sheets"], key=int):
                s = g["sheets"][key]
                cam, look = frame(s, tan_h, tan_v)
                lua("Client", AIM % (cam[0], cam[1], cam[2], look[0], look[1], look[2]))
                path = os.path.join(out_dir, "%s_%s%s.jpg" % (s["name"], "old-" if "old" in flags else "", mode))
                run("studio.py", "shot", path)
                shots.append(path)
                print("%s  %s" % (path, s["ids"]))
    finally:
        r = lua("Client", RESTORE)
        time.sleep(1)
        if r != "ok":
            print("the camera wasn't put back: " + r)
        if "keep" not in flags:
            dbg("night", "props", "clear")
            if started:
                studio("start_stop_play", {"is_start": False})
    print("%d pictures in %s" % (len(shots), out_dir))

main()
