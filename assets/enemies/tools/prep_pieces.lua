-- Edit DataModel. Turns an imported, split creature (Workspace.__SRC__: MeshParts Body + WingL/WingR
-- for the bat, Body + Tail1/Tail2 for the rat, anywhere inside) into the template
-- ServerStorage.CreatorStore.Enemies.__NAME__ that server/EnemyRig's buildPieces expects:
-- the pieces as direct children, no scripts, anchored, facing -Z, WorldPivot on the ground under
-- the body's centre. An older template of the same name goes to ServerStorage._Removed.
-- __YAW__ = degrees about +Y, __ROLL__ = degrees about the model's length (Z) first, to set it upright.
local NAME, SRC, YAW, ROLL = "__NAME__", "__SRC__", __YAW__, __ROLL__
local SS = game:GetService("ServerStorage")
local store = SS:FindFirstChild("CreatorStore")
assert(store, "no CreatorStore")
local folder = store:FindFirstChild("Enemies")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = store
end
local src = workspace:FindFirstChild(SRC)
assert(src, "no Workspace." .. SRC)
local want = if NAME == "Bat" then { "Body", "WingL", "WingR" } else { "Body", "Tail1", "Tail2" }
local found = {}
for _, d in src:GetDescendants() do
	if d:IsA("MeshPart") then
		for _, w in want do
			if d.Name == w or string.find(d.Name, "^" .. w) then
				found[w] = found[w] or d
			end
		end
	end
end
for _, w in want do
	assert(found[w], "no MeshPart " .. w .. " under " .. SRC)
end
local old = folder:FindFirstChild(NAME)
if old then
	local bin = SS:FindFirstChild("_Removed") or Instance.new("Folder")
	bin.Name = "_Removed"
	bin.Parent = SS
	old.Name = NAME .. "_old"
	old.Parent = bin
end
local m = Instance.new("Model")
m.Name = NAME
local body = found.Body
local turn = CFrame.Angles(0, math.rad(YAW), 0) * CFrame.Angles(0, 0, math.rad(ROLL))
local centre = body.Position
for _, w in want do
	local p = found[w]:Clone()
	p.Name = w
	for _, d in p:GetDescendants() do
		if not (d:IsA("SurfaceAppearance") or d:IsA("Attachment")) then
			d:Destroy()
		end
	end
	p.CFrame = CFrame.new(centre) * turn * CFrame.new(-centre) * found[w].CFrame
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = true
	p.Parent = m
end
-- Ground under the body: the lowest corner of any piece.
local lowest = math.huge
for _, p in m:GetChildren() do
	local cf, size = p.CFrame, p.Size
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			for _, sz in { -1, 1 } do
				lowest = math.min(lowest, (cf * Vector3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)).Y)
			end
		end
	end
end
local b = m.Body.Position
m.WorldPivot = CFrame.new(b.X, lowest, b.Z)
m:PivotTo(CFrame.new())
m:SetAttribute("Source", "Hunyuan3D 2.1 from assets/enemies/" .. NAME .. "; Blender split (tools/split.py)")
m.Parent = folder
local _, size = m:GetBoundingBox()
local out = {}
for _, p in m:GetChildren() do
	table.insert(out, string.format("%s pos (%.2f, %.2f, %.2f) size (%.2f, %.2f, %.2f) SA=%s", p.Name, p.Position.X, p.Position.Y, p.Position.Z, p.Size.X, p.Size.Y, p.Size.Z, tostring(p:FindFirstChildOfClass("SurfaceAppearance") ~= nil)))
end
return string.format("%s: size (%.2f, %.2f, %.2f)\n%s", NAME, size.X, size.Y, size.Z, table.concat(out, "\n"))
