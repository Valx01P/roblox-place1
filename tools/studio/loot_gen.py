#!/usr/bin/env python3
"""loot_gen.py [--set NAME] [--out DIR] <command> [Id ...]   — models made with Studio's mesh generator
(docs/LOOT-MODELS.md). The set is the loot unless --set names another: its prompts are
assets/<set>/prompts.json and its templates ServerStorage.CreatorStore.<folder>, the folder that
file names ("folder"; Loot without one). `--set props` is the houses' furniture and fittings
(Neighborhood/PropLooks): its own file and its own folder, so the loot is never touched.

  gen  Id [Id ...]    generate a candidate for each kind from its prompt in assets/loot/prompts.json
                      (several at once), set it up (one Model, base centre on its pivot, front -Z,
                      fitted to its box, collisions, attributes) under ServerStorage.LootCandidates,
                      and photograph them together
  adopt Id [Id ...]   the same setting up for what a generation left in the Workspace (found by its
                      prompt), when `gen` was cut short
  shot Id [Id ...]    photograph candidates again: build/gallery/candidates/<label>_{lit,dark,front}.jpg
                      (--kept: the templates in the store instead; --label NAME: the pictures' name)
  fix  Id [Id ...]    apply the prompt file's turn / material / reflectance / size to a candidate again
                      (after editing them: no new generation)
  keep Id [Id ...]    candidate → ServerStorage.CreatorStore.Loot.<Id> (an older template is replaced)
  drop Id [Id ...]    take a template out of the store
  list                the templates and the candidates, with their sizes and triangles
  export              back up assets/CreatorStore.rbxm into backup/creatorstore/ and write the open
                      place's ServerStorage.CreatorStore over it (rbxm_export.py)

A kind's entry may also say (the props use these; a loot kind needs none of them):
  "fit": "exact"      stretch the mesh to its box on every side (a piece that must fill a footprint
                      and reach a height), not just fit inside it
  "tops": [[x, z]..]  places on it, in its own frame, where something is set down: how high the mesh
                      stands at each is measured and kept as the template's attributes Top1, Top2...
                      ([x, z, below]: the highest it stands there under that height: a lower shelf)
  "collision"         Box (default), Hull or PreciseConvexDecomposition (a tub you can step into)
  "tint": true        give the mesh a SurfaceAppearance of its own texture (named Tint), so the game
                      can colour each copy through its Color (an armchair's fabric)
--out DIR: where the pictures go (default build/gallery/candidates).

Edit mode only (stop a playtest first). STUDIO_ID must name the Studio window to use: the script
won't run without it. A refused generation is reported and skipped: don't reword a prompt to get
round a refusal.
"""
import json, os, subprocess, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
SET = "loot"
PROMPTS = os.path.join(ROOT, "assets", "loot", "prompts.json")
OUT = os.path.join(ROOT, "build", "gallery", "candidates")
FOLDER = "Loot"  # (the set's folder in the store; its candidates wait in ServerStorage.<FOLDER>Candidates)

def run(script, *args, timeout=400, env=None):
    e = dict(os.environ, **(env or {}))
    p = subprocess.run([sys.executable, os.path.join(HERE, script), *args], capture_output=True, text=True, timeout=timeout, env=e)
    return (p.stdout or p.stderr).strip()

def studio(tool, args=None, timeout=180):
    return run("studio.py", tool, json.dumps(args or {}), env={"STUDIO_TIMEOUT": str(timeout)})

def lua(code, timeout=180):
    lib = LIB.replace("__FOLDER__", FOLDER)
    return studio("execute_luau", {"datamodel_type": "Edit", "code": lib + code}, timeout)

def lit(obj):
    """A Python value as a Luau string holding JSON (decoded there with HttpService)."""
    return json.dumps(json.dumps(obj))

LIB = r"""
local SS = game:GetService("ServerStorage")
local CS = game:GetService("CollectionService")
local H = game:GetService("HttpService")
local function folder(parent, name)
	local f = parent:FindFirstChild(name)
	if not f then
		f = Instance.new("Folder")
		f.Name = name
		f.Parent = parent
	end
	return f
end
local function candidates() return folder(SS, "__FOLDER__Candidates") end
local function store() return folder(SS.CreatorStore, "__FOLDER__") end
local function tris(m)
	local n = 0
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			local ok, k = pcall(function()
				local em = game:GetService("AssetService"):CreateEditableMeshAsync(Content.fromUri(d.MeshId))
				local faces = #em:GetFaces()
				em:Destroy()
				return faces
			end)
			n += if ok then k else 0
		end
	end
	return n
end
-- Its parts turned, fitted inside spec.size, its base centre on the origin, front -Z. The
-- generator stands things up as it likes (a phone on end), so unless spec.turn = { rx, ry, rz }
-- (degrees) says how it should be turned, it's laid whichever way fills its box best: that gets
-- flat things flat, but not which face is up or which end is the front (look, then set turn).
local TURNS = {
	CFrame.identity,
	CFrame.Angles(math.rad(90), 0, 0),
	CFrame.Angles(0, 0, math.rad(90)),
	CFrame.Angles(0, math.rad(90), 0),
	CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, 0, math.rad(90)),
	CFrame.Angles(0, 0, math.rad(90)) * CFrame.Angles(math.rad(90), 0, 0),
}
local function settle(m, spec)
	local want = spec.size
	local function turned(r)
		m.WorldPivot = CFrame.new((m:GetBoundingBox()).Position)
		m:PivotTo(r)
		m.WorldPivot = CFrame.identity -- (so the box is measured along the world's axes)
		local _, s = m:GetBoundingBox()
		return math.min(want[1] / s.X, want[2] / s.Y, want[3] / s.Z)
	end
	local r = CFrame.identity
	if spec.turn then
		local t = spec.turn
		r = CFrame.Angles(0, math.rad(t[2]), 0) * CFrame.Angles(math.rad(t[1]), 0, 0) * CFrame.Angles(0, 0, math.rad(t[3]))
	else
		local best = turned(CFrame.identity) * 1.05 -- (as it came, unless another way is clearly better)
		for _, cand in TURNS do
			local k = turned(cand)
			turned(cand:Inverse())
			if k > best then
				best, r = k, cand
			end
		end
	end
	local k = turned(r)
	m:ScaleTo(m:GetScale() * k)
	local box, s2 = m:GetBoundingBox()
	if spec.fit == "exact" then
		-- (one mesh, stretched to the box on every side: its own axes may be turned, so the
		-- box's sides are matched to the part's by which way each of its axes points)
		local mp = m:FindFirstChildWhichIsA("MeshPart")
		local cf = mp.CFrame
		local function along(v)
			local a = Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
			if a.X >= a.Y and a.X >= a.Z then return want[1] / s2.X end
			if a.Y >= a.X and a.Y >= a.Z then return want[2] / s2.Y end
			return want[3] / s2.Z
		end
		mp.Size = Vector3.new(mp.Size.X * along(cf.XVector), mp.Size.Y * along(cf.YVector), mp.Size.Z * along(cf.ZVector))
		box, s2 = m:GetBoundingBox()
	end
	m:PivotTo(CFrame.new(-(box.Position - Vector3.new(0, s2.Y / 2, 0))))
	m.WorldPivot = CFrame.identity
	for _, d in m:GetDescendants() do
		if d:IsA("MeshPart") then
			d.Anchored = true
			d.CollisionFidelity = Enum.CollisionFidelity[spec.collision or "Box"]
			d.RenderFidelity = Enum.RenderFidelity.Automatic
			d.Material = Enum.Material[spec.material or "SmoothPlastic"]
			d.Reflectance = spec.reflectance or 0
			d.CastShadow = s2.Magnitude > 0.6
			-- (spec.tint: a SurfaceAppearance holding the mesh's own texture, so a script can
			-- tint the piece at run time through its Color; a MeshPart's own Color doesn't
			-- tint a textured mesh, and a script can't give a SurfaceAppearance its ColorMap)
			local sa = d:FindFirstChild("Tint")
			if sa then
				sa:Destroy()
			end
			if spec.tint and d.TextureID ~= "" then
				sa = Instance.new("SurfaceAppearance")
				sa.Name = "Tint"
				sa.ColorMap = d.TextureID
				sa.Parent = d
			end
		end
	end
	m:SetAttribute("Turned", r)
	-- How high the mesh stands at each of spec.tops (x, z in the model's frame, its base centre the
	-- origin): the highest point of any of its triangles over that spot, kept as Top1, Top2...
	for k in m:GetAttributes() do
		if string.match(k, "^Top%d+$") then
			m:SetAttribute(k, nil)
		end
	end
	if spec.tops then
		local mp = m:FindFirstChildWhichIsA("MeshPart")
		local em = game:GetService("AssetService"):CreateEditableMeshAsync(Content.fromUri(mp.MeshId))
		local scale = mp.Size / mp.MeshSize
		local pts = {}
		local function at(v)
			local p = pts[v]
			if not p then
				p = mp.CFrame * (em:GetPosition(v) * scale)
				pts[v] = p
			end
			return p
		end
		local tops = {}
		for _, f in em:GetFaces() do
			local vs = em:GetFaceVertices(f)
			local a, b, c = at(vs[1]), at(vs[2]), at(vs[3])
			for i, t in spec.tops do
				local x, z = t[1], t[2]
				local d = (b.Z - c.Z) * (a.X - c.X) + (c.X - b.X) * (a.Z - c.Z)
				if math.abs(d) > 1e-9 then
					local u = ((b.Z - c.Z) * (x - c.X) + (c.X - b.X) * (z - c.Z)) / d
					local v = ((c.Z - a.Z) * (x - c.X) + (a.X - c.X) * (z - c.Z)) / d
					local w = 1 - u - v
					if u >= -1e-4 and v >= -1e-4 and w >= -1e-4 then
						local y = u * a.Y + v * b.Y + w * c.Y
						if (not t[3] or y < t[3]) and (not tops[i] or y > tops[i]) then
							tops[i] = y
						end
					end
				end
			end
		end
		em:Destroy()
		for i in spec.tops do
			m:SetAttribute("Top" .. i, tops[i] and math.floor(tops[i] * 1000 + 0.5) / 1000 or nil)
		end
	end
	return s2
end
"""

PREPARE = r"""
local spec = H:JSONDecode(%s)
-- What the generator left in the Workspace: by the job's tag, or (adopt) by its prompt.
local src = if spec.tag then CS:GetTagged(spec.tag)[1] else nil
if not src then
	for _, c in workspace:GetChildren() do
		-- (its name is the prompt, cut short when that's long)
		local n = math.min(#c.Name, #spec.prompt)
		if c:IsA("Model") and CS:HasTag(c, "AssistantAIGeneratedAsset") and n >= 20 and string.sub(c.Name, 1, n) == string.sub(spec.prompt, 1, n) then
			src = c
		end
	end
end
if not src then
	return "ERR nothing generated for " .. spec.id .. " in the Workspace"
end
local m = Instance.new("Model")
m.Name = spec.id
local n = 0
for _, d in src:GetDescendants() do
	if d:IsA("MeshPart") then
		n += 1
		local c = d:Clone()
		c.Name = if n == 1 then "Mesh" else "Mesh" .. n
		c.Parent = m
	end
end
if n == 0 then
	return "ERR no mesh in what was generated for " .. spec.id
end
m:SetAttribute("Source", "Studio generate_mesh")
m:SetAttribute("GenerationId", src:GetAttribute("RBX_AI_GENERATION_ID"))
m:SetAttribute("Prompt", spec.prompt)
m.Parent = workspace -- (measured in the world, then put away)
local s = settle(m, spec)
m:SetAttribute("Triangles", tris(m))
local old = candidates():FindFirstChild(spec.id)
if old then
	old:Destroy()
end
m.Parent = candidates()
src:Destroy()
return string.format("%%s %%.2f x %%.2f x %%.2f, %%d triangles, %%d mesh part(s)", spec.id, s.X, s.Y, s.Z, m:GetAttribute("Triangles"), n)
"""

FIX = r"""
local spec = H:JSONDecode(%s)
local m = candidates():FindFirstChild(spec.id)
if not m then
	return "ERR no candidate " .. spec.id
end
-- (back to how it was generated, then turned and fitted again)
local was = m:GetAttribute("Turned")
m.Parent = workspace
m.WorldPivot = CFrame.new((m:GetBoundingBox()).Position)
m:PivotTo(if typeof(was) == "CFrame" then was:Inverse() else CFrame.identity)
m.WorldPivot = CFrame.identity
local s = settle(m, spec)
m.Parent = candidates()
return string.format("%%s %%.2f x %%.2f x %%.2f", spec.id, s.X, s.Y, s.Z)
"""

KEEP = r"""
local out = {}
for _, id in H:JSONDecode(%s) do
	local m = candidates():FindFirstChild(id)
	if m then
		local old = store():FindFirstChild(id)
		if old then
			old:Destroy()
		end
		m.Parent = store()
		table.insert(out, id)
	else
		table.insert(out, id .. " (no candidate)")
	end
end
return table.concat(out, ", ")
"""

DROP = r"""
local out = {}
for _, id in H:JSONDecode(%s) do
	local m = store():FindFirstChild(id)
	if m then
		m:Destroy()
		table.insert(out, id)
	end
end
return "dropped: " .. table.concat(out, ", ")
"""

LIST = r"""
local rows = {}
for _, f in { store(), candidates() } do
	local names = {}
	for _, m in f:GetChildren() do
		local _, s = m:GetBoundingBox()
		local tops = {}
		for i = 1, 9 do
			local t = m:GetAttribute("Top" .. i)
			if t then
				table.insert(tops, string.format("%.2f", t))
			end
		end
		table.insert(names, string.format("  %-16s %.2f x %.2f x %.2f  %s tris%s", m.Name, s.X, s.Y, s.Z, tostring(m:GetAttribute("Triangles") or "?"), if #tops > 0 then "  tops " .. table.concat(tops, " ") else ""))
	end
	table.sort(names)
	table.insert(rows, f:GetFullName() .. " (" .. #names .. ")")
	for _, n in names do
		table.insert(rows, n)
	end
end
return table.concat(rows, "\n")
"""

# A row of models on a wooden table in front of a wall (what a shelf in a house looks like), the
# first on the left (no name plates: Studio's Edit-mode pictures leave GUIs out). mode "lit": three soft lamps. "dark": a torch like the flashlight's (client
# Avatar's layers) held 6 studs off, a little to the right of the camera.
BOOTH = r"""
local spec = H:JSONDecode(%s)
local old = workspace:FindFirstChild("_PhotoStudio")
if old then
	old:Destroy()
end
if spec.clear then
	return "cleared"
end
local f = Instance.new("Folder")
f.Name = "_PhotoStudio"
f.Parent = workspace
local function box(size, cf, color, mat)
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = f
	return p
end
local from = if spec.kept then store() else candidates()
local list = {}
local total, tallest, deepest = 0, 0, 0
for _, id in spec.ids do
	local t = from:FindFirstChild(id)
	if t then
		local m = t:Clone()
		local _, s = m:GetBoundingBox()
		local w = math.max(s.X, 0.5) + spec.gap
		table.insert(list, { m = m, s = s, id = id, w = w })
		total += w
		tallest = math.max(tallest, s.Y)
		deepest = math.max(deepest, s.Z)
	end
end
if #list == 0 then
	return "ERR none of those are there"
end
local Y = 1000 -- (high over the empty map)
box(Vector3.new(total + 30, 1, 30), CFrame.new(0, Y - 0.5, 0), Color3.fromRGB(104, 76, 52), Enum.Material.Wood)
box(Vector3.new(total + 30, 30, 1), CFrame.new(0, Y + 15, deepest / 2 + 2.5), Color3.fromRGB(146, 138, 124))
box(Vector3.new(total + 30, 1, 30), CFrame.new(0, Y + 30, 0), Color3.fromRGB(146, 138, 124))
-- (the camera is on the -Z side looking +Z: +X is its left, so the first goes at the +X end)
local x = total / 2
for _, e in list do
	e.m:PivotTo(CFrame.new(x - e.w / 2, Y, 0))
	e.m.Parent = f
	x -= e.w
end
local function lamp(pos, brightness, shadows)
	local h = box(Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), Color3.new(1, 1, 1))
	h.Transparency = 1
	h.CanCollide = false
	local l = Instance.new("PointLight")
	l.Range = 50
	l.Brightness = brightness
	l.Shadows = shadows
	l.Color = Color3.fromRGB(255, 244, 228)
	l.Parent = h
end
if spec.mode == "dark" then
	local n = math.max(1, math.floor(total / 7 + 0.5))
	for i = 1, n do
		local tx = -total / 2 + (i - 0.5) * total / n
		local h = box(Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(Vector3.new(tx + 0.8, Y + tallest + 2.2, -5.5), Vector3.new(tx, Y + tallest * 0.4, 0)), Color3.new(1, 1, 1))
		h.Transparency = 1
		h.CanCollide = false
		for _, layer in { { 150, 12, 1.8, false }, { 100, 30, 1.2, true }, { 45, 60, 1.1, true } } do
			local l = Instance.new("SpotLight")
			l.Face = Enum.NormalId.Front
			l.Angle = layer[1]
			l.Range = layer[2]
			l.Brightness = layer[3]
			l.Shadows = layer[4]
			l.Color = Color3.fromRGB(255, 206, 150)
			l.Parent = h
		end
	end
else
	lamp(Vector3.new(-total / 4 - 2, Y + tallest + 4, -6), 0.35, false)
	lamp(Vector3.new(total / 4 + 2, Y + tallest + 4, -6), 0.35, false)
	lamp(Vector3.new(0, Y + tallest + 6, -9), 0.8, true)
end
return string.format("%%f %%f %%f %%f", total, tallest, deepest, Y)
"""

def specs():
    d = json.load(open(PROMPTS))
    return d

def spec_of(d, kid):
    k = d["kinds"].get(kid)
    if not k:
        sys.exit("no prompt for %s in %s" % (kid, PROMPTS))
    return k

def need_edit():
    if not os.environ.get("STUDIO_ID"):
        sys.exit("set STUDIO_ID to your Studio window's id first (studio.py list_roblox_studios '{}')")
    if "Current Studio Mode: Edit" not in studio("get_studio_state"):
        sys.exit("the window isn't in Edit mode (stop the playtest first)")

def shoot(ids, label, kept=False):
    """Pictures of the models in rows of five: from the front and above (lit, dark), and from low in front."""
    import math
    os.makedirs(OUT, exist_ok=True)
    paths = []
    rows = [ids[i:i + 5] for i in range(0, len(ids), 5)]
    for n, row in enumerate(rows):
        name = label + ("" if len(rows) == 1 else "-%d" % (n + 1))
        for mode in ("lit", "dark"):
            r = lua(BOOTH % lit({"ids": row, "mode": mode, "gap": 0.3, "kept": kept}))
            if r.startswith("ERR") or len(r.split()) != 4:
                sys.exit("booth: " + r)
            total, tallest, deepest, y = (float(v) for v in r.split())
            time.sleep(2.5)  # (textures arrive: a picture taken at once shows grey shapes)
            # (Studio's camera sees 70 degrees up and down; its picture is about 1.7 times as wide as tall)
            t = math.tan(math.radians(35))
            dist = max((total / 2 + 0.15) / (t * 1.7), (tallest + deepest * 0.6 + 0.3) / 2 / t) * 1.08 + deepest / 2
            aim = (0, y + tallest * 0.4, -0.2)
            views = [("", (-dist * 0.2, aim[1] + dist * 0.55, -dist * 0.82))]
            if mode == "lit":
                views.append(("_front", (dist * 0.15, aim[1] + dist * 0.16, -dist * 0.98)))
            for suffix, cam in views:
                path = os.path.join(OUT, "%s_%s%s.jpg" % (name, mode, suffix))
                run("studio.py", "shot", path, *[str(v) for v in cam], *[str(v) for v in aim])
                paths.append(path)
    lua(BOOTH % lit({"clear": True}))
    return paths

def generate(d, ids):
    """Start every generation, then wait for them all. Returns { id: tag } and prints what failed.
    The generator is given a cube as big as the kind's longest side, not the kind's own box: asked
    to fill a flat or thin box it squashes the thing (a phone came out a little brick). settle()
    turns and fits what it makes afterwards. A kind's "gen": [x, y, z] overrides the cube."""
    jobs = {}
    for kid in ids:
        k = spec_of(d, kid)
        args = {
            "textPrompt": (k["prompt"] + " " + d.get("style", "")).strip(),
            "size": dict(zip("xyz", k.get("gen") or [max(k["size"])] * 3)),
            "maxTriangles": k.get("tris", 2000),
            "segmentation": "none",
            "async": True,
        }
        r = studio("generate_mesh", args)
        try:
            jobs[kid] = json.JSONDecoder().raw_decode(r)[0]["jobId"]
            print("%s: started" % kid)
        except (ValueError, KeyError):
            print("%s: NOT STARTED: %s" % (kid, r[:300]))
    done = {}
    t0 = time.time()
    while jobs and time.time() - t0 < 900:
        for kid, job in list(jobs.items()):
            r = studio("wait_job_finished", {"jobId": job, "timeout": 20}, timeout=60)
            try:
                j = json.JSONDecoder().raw_decode(r)[0]  # (a line of advice can follow the JSON)
            except ValueError:
                print("%s: %s" % (kid, r[:300]))
                del jobs[kid]
                continue
            status = j.get("status")
            if status == "Running":
                continue
            del jobs[kid]
            res = j.get("jobResult") or {}
            tag = (res.get("structuredContent") or {}).get("tag")
            if status == "Completed" and tag and not res.get("isError"):
                done[kid] = tag
                print("%s: generated in %.0f s" % (kid, time.time() - t0))
            else:
                print("%s: FAILED (%s): %s" % (kid, status, json.dumps(res)[:400]))
    for kid in jobs:
        print("%s: still running after 15 minutes; left alone" % kid)
    return done

def main():
    global SET, PROMPTS, OUT, FOLDER
    a = sys.argv[1:]
    while len(a) >= 2 and a[0] in ("--set", "--out"):
        if a[0] == "--set":
            SET = a[1]
            PROMPTS = os.path.join(ROOT, "assets", SET, "prompts.json")
        else:
            OUT = os.path.abspath(a[1])
        a = a[2:]
    if not a:
        sys.exit(__doc__)
    if SET != "loot":
        FOLDER = json.load(open(PROMPTS)).get("folder") or sys.exit("%s names no \"folder\"" % PROMPTS)
    cmd, rest = a[0], a[1:]
    label, kept, ids = None, False, []
    i = 0
    while i < len(rest):
        if rest[i] == "--label":
            label = rest[i + 1]
            i += 2
        elif rest[i] == "--kept":
            kept = True
            i += 1
        else:
            ids.append(rest[i])
            i += 1
    need_edit()
    if cmd == "list":
        print(lua(LIST))
    elif cmd == "gen":
        d = specs()
        done = generate(d, ids)
        ok = []
        for kid, tag in done.items():
            k = spec_of(d, kid)
            r = lua(PREPARE % lit(dict(k, id=kid, tag=tag)))
            print(r)
            if not r.startswith("ERR"):
                ok.append(kid)
        if ok:
            for p in shoot(ok, label or "_".join(ok)[:60]):
                print(p)
    elif cmd == "adopt":
        d = specs()
        ok = []
        for kid in ids:
            r = lua(PREPARE % lit(dict(spec_of(d, kid), id=kid)))
            print(r)
            if not r.startswith("ERR"):
                ok.append(kid)
        if ok:
            for p in shoot(ok, label or "_".join(ok)[:60]):
                print(p)
    elif cmd == "fix":
        d = specs()
        for kid in ids:
            print(lua(FIX % lit(dict(spec_of(d, kid), id=kid))))
        for p in shoot(ids, label or "_".join(ids)[:60]):
            print(p)
    elif cmd == "shot":
        for p in shoot(ids, label or "_".join(ids)[:60], kept):
            print(p)
    elif cmd == "keep":
        print("kept: " + lua(KEEP % lit(ids)))
    elif cmd == "drop":
        print(lua(DROP % lit(ids)))
    elif cmd == "export":
        src = os.path.join(ROOT, "assets", "CreatorStore.rbxm")
        bak = os.path.join(ROOT, "backup", "creatorstore", "CreatorStore.before-%s-%s.rbxm" % (SET, time.strftime("%Y%m%d-%H%M")))
        with open(src, "rb") as fi, open(bak, "wb") as fo:
            fo.write(fi.read())
        print("backed up to " + bak)
        print(run("rbxm_export.py", "ServerStorage.CreatorStore", src, timeout=900))
    else:
        sys.exit(__doc__)

main()
