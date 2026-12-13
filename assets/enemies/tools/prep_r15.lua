-- Edit DataModel. Turns Workspace.<NAME>Static_autosetup (Roblox avatar auto-setup output) into the
-- template ServerStorage.CreatorStore.Enemies.<NAME>, prepared like the teacher's: no scripts,
-- unanchored, only the HumanoidRootPart collides, feet at the origin. An older template of the
-- same name is moved to ServerStorage._Removed (never destroyed).
local NAME = "__NAME__"
-- Where the mesh came from (the template's Source attribute); left as the placeholder: the Hunyuan line.
local SOURCE = "__SOURCE__"
local SS = game:GetService("ServerStorage")
local store = SS:FindFirstChild("CreatorStore")
assert(store, "no CreatorStore")
local folder = store:FindFirstChild("Enemies")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = store
end
local src = workspace:FindFirstChild(NAME .. "Static_autosetup")
assert(src, "no Workspace." .. NAME .. "Static_autosetup")
local hum = src:FindFirstChildOfClass("Humanoid")
local meshes = 0
for _, d in src:GetDescendants() do
	if d:IsA("MeshPart") then
		meshes += 1
	end
end
assert(hum and src:FindFirstChild("HumanoidRootPart") and meshes >= 15, "auto-setup output looks broken: " .. meshes .. " meshparts, humanoid=" .. tostring(hum ~= nil))
local old = folder:FindFirstChild(NAME)
if old then
	local bin = SS:FindFirstChild("_Removed") or Instance.new("Folder")
	bin.Name = "_Removed"
	bin.Parent = SS
	old.Name = NAME .. "_old"
	old.Parent = bin
end
local m = src:Clone()
m.Name = NAME
local removed = {}
for _, d in m:GetDescendants() do
	if
		d.Parent
		and (
			d:IsA("LuaSourceContainer")
			or d:IsA("BindableFunction")
			or d:IsA("BindableEvent")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("WrapTarget")
			or (d:IsA("Folder") and d.Name == "InitialPoses")
			or d.ClassName == "Status"
		)
	then
		removed[d.ClassName] = (removed[d.ClassName] or 0) + 1
		d:Destroy()
	end
end
for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = false
		d.CanTouch = false
		d.CanCollide = d.Name == "HumanoidRootPart"
		d.Massless = d.Name ~= "HumanoidRootPart"
		d.CastShadow = d.Name ~= "HumanoidRootPart"
	end
end
m.PrimaryPart = m.HumanoidRootPart
-- Feet on y = 0: the lowest mesh bottom.
m:PivotTo(CFrame.new())
local lowest = math.huge
for _, d in m:GetDescendants() do
	if d:IsA("MeshPart") then
		local cf, size = d.CFrame, d.Size
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					lowest = math.min(lowest, (cf * Vector3.new(sx * size.X / 2, sy * size.Y / 2, sz * size.Z / 2)).Y)
				end
			end
		end
	end
end
m.PrimaryPart.PivotOffset = m.PrimaryPart.PivotOffset * CFrame.new(0, lowest - m:GetPivot().Y, 0)
m:PivotTo(CFrame.new())
m:SetAttribute(
	"Source",
	(if SOURCE:sub(1, 2) == "__" then "Hunyuan3D 2.1 from assets/enemies/" .. NAME else SOURCE)
		.. "; Roblox avatar auto-setup (Development)"
)
m.Parent = folder
local counts = {}
for _, d in m:GetDescendants() do
	counts[d.ClassName] = (counts[d.ClassName] or 0) + 1
end
local s = {}
for k, v in counts do
	table.insert(s, k .. "=" .. v)
end
table.sort(s)
local r = {}
for k, v in removed do
	table.insert(r, k .. "=" .. v)
end
local _, size = m:GetBoundingBox()
return string.format(
	"%s: size (%.2f, %.2f, %.2f) hip %.2f root y %.2f\nremoved: %s\nkept: %s",
	NAME,
	size.X,
	size.Y,
	size.Z,
	m.Humanoid.HipHeight,
	m.HumanoidRootPart.Position.Y,
	table.concat(r, ", "),
	table.concat(s, ", ")
)
