-- Edit DataModel. An imported <NAME>_R15.glb (15 MeshParts named for the R15 body parts, cut by
-- r15split.py) -> a classic Motor6D R15 rig in ServerStorage.CreatorStore.Enemies.<NAME>, set up
-- like prep_r15.lua's templates (no scripts, unanchored, only the root collides, feet at y = 0,
-- facing -Z). The joints come from <NAME>_R15.joints.json (glTF axes), mapped into Studio by fitting
-- the 15 part centres. The T-posed arms are turned down to hang (ARM_DOWN degrees from level) in the
-- rest pose, with every elbow/wrist frame squared to the body so R15 animations bend the right way.
-- Placeholders: __NAME__ __SRC__ __DATA__ (Lua table: joints, centres)
local NAME, SRC = "__NAME__", "__SRC__"
local DATA = __DATA__
-- (r15bend.py bends the arms down in the mesh itself and sets DATA.armDown: then no turn here)
local ARM_DOWN = if DATA.armDown then 0 else math.rad(80)
local SS = game:GetService("ServerStorage")

local function find(path)
	local inst = game
	for seg in path:gmatch("[^%.]+") do
		inst = if seg == "Workspace" then workspace else inst:FindFirstChild(seg)
		assert(inst, "missing " .. seg .. " in " .. path)
	end
	return inst
end
local src = find(SRC)
local PARTS = {
	"Head", "UpperTorso", "LowerTorso",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
}
local got = {}
for _, d in src:GetDescendants() do
	if d:IsA("MeshPart") then
		for _, n in PARTS do
			if d.Name == n or d.Name == n .. "_Geo" then
				got[n] = d
			end
		end
	end
end
for _, n in PARTS do
	assert(got[n], "no MeshPart named " .. n .. " under " .. SRC)
end

local function v3(t)
	return Vector3.new(t[1], t[2], t[3])
end
-- glTF -> Studio: one of the 8 axis maps that keep Y up (sign flips, X/Z swap), a scale and a shift.
local maps = {}
for _, swap in { false, true } do
	for _, sx in { 1, -1 } do
		for _, sz in { 1, -1 } do
			table.insert(maps, function(v: Vector3): Vector3
				local a, b = if swap then v.Z else v.X, if swap then v.X else v.Z
				return Vector3.new(sx * a, v.Y, sz * b)
			end)
		end
	end
end
local gs, ss = {}, {}
for _, n in PARTS do
	table.insert(gs, v3(DATA.centres[n]))
	table.insert(ss, got[n].Position)
end
local function mean(list)
	local s = Vector3.zero
	for _, v in list do
		s += v
	end
	return s / #list
end
local gm, sm = mean(gs), mean(ss)
local gv, sv = 0, 0
for i = 1, #gs do
	gv += (gs[i] - gm).Magnitude ^ 2
	sv += (ss[i] - sm).Magnitude ^ 2
end
local scale = math.sqrt(sv / gv)
local best, bestErr = nil, math.huge
for _, f in maps do
	local err = 0
	for i = 1, #gs do
		err += ((sm + f(gs[i] - gm) * scale) - ss[i]).Magnitude ^ 2
	end
	if err < bestErr then
		best, bestErr = f, err
	end
end
local rms = math.sqrt(bestErr / #gs)
assert(rms < 0.05 * scale * 5.6, string.format("part centres don't fit any axis map (rms %.3f)", rms))
local function toStudio(t)
	return sm + best(v3(t) - gm) * scale
end
-- Handedness: glTF +X is the character's left, +Z its front. A mirrored import would swap sides.
local front = best(Vector3.zAxis)
local left = best(Vector3.xAxis)
local up = Vector3.yAxis
local det = left:Cross(up):Dot(front) -- (+1 for a proper turn: left x up = front for this model)
assert(math.abs(det) > 0.5, "bad axis map")
assert(det > 0, "the import is mirrored: left and right would swap")

local m = Instance.new("Model")
m.Name = NAME
for _, n in PARTS do
	local p = got[n]:Clone()
	p.Name = n
	for _, d in p:GetChildren() do
		if not d:IsA("SurfaceAppearance") then
			d:Destroy()
		end
	end
	p.Anchored = true
	p.Parent = m
end
local P = {}
for _, n in PARTS do
	P[n] = m[n]
end

-- The body's frame: -Z = the front, +Y up (so +X = the character's right).
local J = {}
for k, t in DATA.joints do
	J[k] = toStudio(t)
end
local bodyRot = CFrame.lookAt(Vector3.zero, front, up).Rotation
local function at(name, extra: CFrame?)
	return CFrame.new(J[name]) * bodyRot * (extra or CFrame.new())
end

local root = Instance.new("Part")
root.Name = "HumanoidRootPart"
root.Size = Vector3.new(2, 2, 1)
root.Transparency = 1
root.CFrame = at("Root")
root.Anchored = true
root.Parent = m

-- Arms: the left arm sticks out along the body's -X; turning it about the body's Z by +a brings
-- it down; the right by -a. C1 carries the inverse so the rest pose hangs.
local DOWN = { Left = CFrame.Angles(0, 0, ARM_DOWN), Right = CFrame.Angles(0, 0, -ARM_DOWN) }
local function joint(name, part0: BasePart, part1: BasePart, world0: CFrame, world1: CFrame)
	local a0 = Instance.new("Attachment")
	a0.Name = name .. "RigAttachment"
	a0.CFrame = part0.CFrame:ToObjectSpace(world0)
	a0.Parent = part0
	local a1 = Instance.new("Attachment")
	a1.Name = name .. "RigAttachment"
	a1.CFrame = part1.CFrame:ToObjectSpace(world1)
	a1.Parent = part1
	local j = Instance.new("Motor6D")
	j.Name = name
	j.Part0 = part0
	j.Part1 = part1
	j.C0 = a0.CFrame
	j.C1 = a1.CFrame
	j.Parent = part1
	return j
end
joint("Root", root, P.LowerTorso, at("Root"), at("Root"))
joint("Waist", P.LowerTorso, P.UpperTorso, at("Waist"), at("Waist"))
joint("Neck", P.UpperTorso, P.Head, at("Neck"), at("Neck"))
for _, side in { "Left", "Right" } do
	local undo = DOWN[side]:Inverse()
	joint(side .. "Shoulder", P.UpperTorso, P[side .. "UpperArm"], at(side .. "Shoulder"), at(side .. "Shoulder", undo))
	joint(side .. "Elbow", P[side .. "UpperArm"], P[side .. "LowerArm"], at(side .. "Elbow", undo), at(side .. "Elbow", undo))
	joint(side .. "Wrist", P[side .. "LowerArm"], P[side .. "Hand"], at(side .. "Wrist", undo), at(side .. "Wrist", undo))
	joint(side .. "Hip", P.LowerTorso, P[side .. "UpperLeg"], at(side .. "Hip"), at(side .. "Hip"))
	joint(side .. "Knee", P[side .. "UpperLeg"], P[side .. "LowerLeg"], at(side .. "Knee"), at(side .. "Knee"))
	joint(side .. "Ankle", P[side .. "LowerLeg"], P[side .. "Foot"], at(side .. "Ankle"), at(side .. "Ankle"))
end

-- Put every part where its joint holds it at rest (arms hanging), walking out from the root.
local function settle(part: BasePart)
	for _, d in m:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 == part then
			d.Part1.CFrame = part.CFrame * d.C0 * d.C1:Inverse()
			settle(d.Part1)
		end
	end
end
settle(root)

local hum = Instance.new("Humanoid")
hum.RigType = Enum.HumanoidRigType.R15
hum.AutomaticScalingEnabled = false
Instance.new("Animator").Parent = hum
hum.Parent = m

for _, d in m:GetDescendants() do
	if d:IsA("BasePart") then
		d.Anchored = false
		d.CanTouch = false
		d.CanCollide = d.Name == "HumanoidRootPart"
		d.Massless = d.Name ~= "HumanoidRootPart"
		d.CastShadow = d.Name ~= "HumanoidRootPart"
	end
end
m.PrimaryPart = root
m.Parent = workspace -- (briefly, for the measurements)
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
hum.HipHeight = (root.Position.Y - root.Size.Y / 2) - lowest
root.PivotOffset = CFrame.new(0, lowest - root.Position.Y, 0)
m:PivotTo(CFrame.new())
m:SetAttribute("Source", "Hunyuan3D 2.1 from assets/enemies/" .. NAME .. "; cut by r15split.py, Motor6D R15 (auto-setup couldn't rig it)")

local store = SS:FindFirstChild("CreatorStore")
local folder = store:FindFirstChild("Enemies")
local old = folder:FindFirstChild(NAME)
if old then
	local bin = SS:FindFirstChild("_Removed") or Instance.new("Folder")
	bin.Name = "_Removed"
	bin.Parent = SS
	old.Name = NAME .. "_old"
	old.Parent = bin
end
m.Parent = folder
local _, size = m:GetBoundingBox()
return string.format(
	"%s: map rms %.3f scale %.3f front (%.0f,%.0f,%.0f); size (%.2f, %.2f, %.2f) hip %.2f root y %.2f",
	NAME, rms, scale, front.X, front.Y, front.Z, size.X, size.Y, size.Z, hum.HipHeight, root.Position.Y
)
