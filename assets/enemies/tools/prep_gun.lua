-- Imported gun mesh -> ServerStorage.CreatorStore.Gear.<ID>, the frame server/Gun.luau expects:
-- a Model, PrimaryPart "Handle" (the mesh) whose pivot sits at the grip with -Z down the barrel
-- and +Y up, plus a "Muzzle" attachment at the bore's tip. Reads the mesh's own vertices:
--   barrel axis = the longer horizontal side; rear = the end that hangs lower (the grip);
--   muzzle = middle of the front 1.5% slice; grip = __GF__ of the length back from the front,
--   __GT__ of the height down from the top. Also drops a marked copy in Workspace (GunPreview_<ID>)
--   for a screenshot check. Placeholders: __ID__ __SRC__ __GF__ __GT__
local AssetService = game:GetService("AssetService")
local ServerStorage = game:GetService("ServerStorage")
local ID, SRC, GF, GT = "__ID__", "__SRC__", __GF__, __GT__

local function find(path)
	local inst = game
	for seg in path:gmatch("[^%.]+") do
		inst = if seg == "Workspace" then workspace else inst:FindFirstChild(seg)
		assert(inst, "missing " .. seg .. " in " .. path)
	end
	return inst
end
local src = find(SRC)
local mp = if src:IsA("MeshPart") then src else src:FindFirstChildWhichIsA("MeshPart", true)
assert(mp, "no MeshPart under " .. SRC)

local ok, em = pcall(function()
	return AssetService:CreateEditableMeshAsync(Content.fromUri(mp.MeshId))
end)
if not ok then
	em = AssetService:CreateEditableMeshAsync(mp.MeshId)
end
local verts = {}
local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
for _, v in em:GetVertices() do
	local p = em:GetPosition(v)
	table.insert(verts, p)
	mn = mn:Min(p)
	mx = mx:Max(p)
end
em:Destroy()
local ext = mx - mn
local center = (mn + mx) / 2
local scale = mp.Size / ext
local function toPart(p: Vector3): Vector3
	return (p - center) * scale
end

local axisX = ext.X >= ext.Z
local function along(p)
	return if axisX then p.X else p.Z
end
local function cross(p)
	return if axisX then p.Z else p.X
end
local function mk(a, y, c)
	return if axisX then Vector3.new(a, y, c) else Vector3.new(c, y, a)
end
local lo, hi = along(mn), along(mx)
local L = hi - lo
local botLo, botHi = math.huge, math.huge
for _, p in verts do
	local a = (along(p) - lo) / L
	if a < 0.3 then
		botLo = math.min(botLo, p.Y)
	elseif a > 0.7 then
		botHi = math.min(botHi, p.Y)
	end
end
local frontAtHi = botLo < botHi -- the low end (grip) is the rear
local function fOf(p) -- 0 at the muzzle end, 1 at the rear
	local a = (along(p) - lo) / L
	return if frontAtHi then 1 - a else a
end

local ylo, yhi, clo, chi = math.huge, -math.huge, math.huge, -math.huge
for _, p in verts do
	if fOf(p) < 0.015 then
		ylo, yhi = math.min(ylo, p.Y), math.max(yhi, p.Y)
		clo, chi = math.min(clo, cross(p)), math.max(chi, cross(p))
	end
end
local muzzleMesh = mk(if frontAtHi then hi else lo, (ylo + yhi) / 2, (clo + chi) / 2)

local gA = if frontAtHi then hi - GF * L else lo + GF * L
local gY = mx.Y - GT * ext.Y
local c0, c1 = math.huge, -math.huge
for _, p in verts do
	if math.abs(along(p) - gA) < 0.03 * L and math.abs(p.Y - gY) < 0.08 * ext.Y then
		c0, c1 = math.min(c0, cross(p)), math.max(c1, cross(p))
	end
end
if c0 > c1 then
	c0, c1 = cross(center), cross(center)
end
local gripMesh = mk(gA, gY, (c0 + c1) / 2)

local gripPart, muzzlePart = toPart(gripMesh), toPart(muzzleMesh)
local dir = (if axisX then Vector3.xAxis else Vector3.zAxis) * (if frontAtHi then 1 else -1)
local pivotLocal = CFrame.lookAt(gripPart, gripPart + dir, Vector3.yAxis)

local function build(parent: Instance, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	local h = mp:Clone()
	h.Name = "Handle"
	for _, d in h:GetChildren() do
		if not d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	h.Anchored = true
	h.CanCollide = false
	h.CanQuery = false
	h.CanTouch = false
	h.CastShadow = false
	h.Massless = true
	h.CFrame = CFrame.new()
	h.PivotOffset = pivotLocal
	h.Parent = m
	local a = Instance.new("Attachment")
	a.Name = "Muzzle"
	a.Position = muzzlePart
	a.Parent = h
	m.PrimaryPart = h
	m.Parent = parent
	m:PivotTo(CFrame.new())
	return m
end

local store = ServerStorage:FindFirstChild("CreatorStore")
local gear = store:FindFirstChild("Gear") or Instance.new("Folder", store)
gear.Name = "Gear"
local old = gear:FindFirstChild(ID)
if old then
	local rem = ServerStorage:FindFirstChild("_Removed") or Instance.new("Folder", ServerStorage)
	rem.Name = "_Removed"
	old.Name = ID .. "_old"
	old.Parent = rem
end
local tpl = build(gear, ID)

-- A marked copy for a look: red = grip pivot, green = muzzle; the pivot's -Z drawn in yellow.
local prevOld = workspace:FindFirstChild("GunPreview_" .. ID)
if prevOld then
	prevOld:Destroy()
end
local pv = build(workspace, "GunPreview_" .. ID)
local at = CFrame.new(0, 60, 0)
pv:PivotTo(at)
local function dot(n, pos, color, size)
	local s = Instance.new("Part")
	s.Name = n
	s.Shape = Enum.PartType.Ball
	s.Size = Vector3.one * size
	s.Color = color
	s.Material = Enum.Material.Neon
	s.Anchored = true
	s.CanCollide = false
	s.Position = pos
	s.Parent = pv
end
local len = math.max(mp.Size.X, mp.Size.Z)
dot("GripDot", at.Position, Color3.new(1, 0, 0), len * 0.04)
dot("MuzzleDot", pv.Handle.Muzzle.WorldPosition, Color3.new(0, 1, 0), len * 0.04)
dot("AheadDot", (at * CFrame.new(0, 0, -len * 0.3)).Position, Color3.new(1, 1, 0), len * 0.025)

local tip = pivotLocal:PointToObjectSpace(muzzlePart)
return string.format(
	"%s: size (%.2f, %.2f, %.2f) axis %s front at %s; muzzle from grip (gun frame) x %.2f y %.2f z %.2f; bottoms lo %.2f hi %.2f; template %s",
	ID,
	mp.Size.X,
	mp.Size.Y,
	mp.Size.Z,
	if axisX then "X" else "Z",
	if frontAtHi then "+" else "-",
	tip.X,
	tip.Y,
	tip.Z,
	botLo,
	botHi,
	tpl:GetFullName()
)
