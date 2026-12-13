-- ModuleScript → Server.Nights.Night2.Rig
-- (Unused since the teacher became every night's monster.) Builds "The Tallow Man": a starved, waxen thing that crawls on all fours (and on the
-- ceiling). Pale tallow skin with a dull sheen, a smooth eyeless egg of a head with two soot
-- dimples, a slit jaw that hangs open, a burnt wick stub on its crown with a dying ember
-- (it brightens after it drinks a flame), wax drips off its chin and elbows, a knobbed spine,
-- short upper arms and very long forearms ending in three needle fingers, and legs that fold
-- up high like a spider's.
--
-- Rest pose = the crawl, relative to the ground at y = 0, facing -Z:
--   HumanoidRootPart 2x2x2 at y 3 (HipHeight 2) · body ~3.2–4.0 · hands and feet on the floor
--   head tip at z ≈ -4.2 · feet at z ≈ +4.6 · elbows/knees up at ~5.1
-- Joints (all Motor6D, every pivot axis-aligned with the model at rest, so a Transform is a
-- rotation in model axes while its parents are at rest; client/Nights/Night2 animates them):
--   HumanoidRootPart ─Root→ Pelvis ─Spine→ Belly ─Chest→ Chest ─Neck→ Head ─Jaw→ Jaw
--   Chest ─Left/RightShoulder→ UpperArm ─Elbow→ Forearm ─Wrist→ Hand
--   Pelvis ─Left/RightHip→ Thigh ─Knee→ Shin ─Ankle→ Foot
-- The Root pivot is the HumanoidRootPart's centre: flipping it 180° about Z (plus a lift) hangs
-- the whole body from the ceiling while the collider walks the floor for pathfinding.
-- Decorative parts are welded with WeldConstraints. Only the HumanoidRootPart collides.

local Rig = {}

local C = {
	Wax = Color3.fromRGB(196, 182, 150),
	WaxPale = Color3.fromRGB(214, 204, 176),
	WaxDark = Color3.fromRGB(142, 126, 98),
	Soot = Color3.fromRGB(34, 29, 26),
	Mouth = Color3.fromRGB(12, 7, 7),
	Ember = Color3.fromRGB(255, 118, 40),
}

local function part(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Reflectance = 0.05
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = true
	if shape then
		p.Shape = shape
	end
	return p
end

-- An egg/ellipsoid: a block with a sphere mesh (Ball parts must be uniform).
local function egg(name: string, size: Vector3, color: Color3): Part
	local p = part(name, size, color)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

function Rig.build(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "TallowMan"

	local function W(v: Vector3): CFrame
		return at * CFrame.new(v)
	end
	local function place(p: BasePart, cf: CFrame): BasePart
		p.CFrame = at * cf
		p.Parent = model
		return p
	end
	local function weld(body: BasePart, p: BasePart, cf: CFrame): BasePart
		p.CFrame = at * cf
		local w = Instance.new("WeldConstraint")
		w.Part0 = body
		w.Part1 = p
		w.Parent = p
		p.Parent = model
		return p
	end
	local function motor(name: string, p0: BasePart, p1: BasePart, pivot: Vector3): Motor6D
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = p0
		m.Part1 = p1
		local jointWorld = W(pivot)
		m.C0 = p0.CFrame:ToObjectSpace(jointWorld)
		m.C1 = p1.CFrame:ToObjectSpace(jointWorld)
		m.Parent = p0
		return m
	end
	-- A limb bone from a to b (model space), thick x thick in cross-section.
	local function bone(name: string, a: Vector3, b: Vector3, thick: number, color: Color3): Part
		local p = egg(name, Vector3.new(thick, thick, (b - a).Magnitude + thick * 0.6), color)
		place(p, CFrame.lookAt((a + b) / 2, b))
		return p
	end
	local function knob(body: BasePart, pos: Vector3, d: number, color: Color3?)
		weld(body, part("Knob", Vector3.new(d, d, d), color or C.WaxDark, Enum.PartType.Ball), CFrame.new(pos))
	end
	local function drip(body: BasePart, pos: Vector3, len: number)
		weld(body, egg("Drip", Vector3.new(0.13, len, 0.13), C.WaxPale), CFrame.new(pos - Vector3.new(0, len / 2, 0)))
	end

	local root = part("HumanoidRootPart", Vector3.new(2, 2, 2), C.Wax)
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.Massless = false
	root.CastShadow = false
	place(root, CFrame.new(0, 3, 0))

	-- Trunk ---------------------------------------------------------------------------------
	local pelvis = place(egg("Pelvis", Vector3.new(1.5, 0.85, 1.4), C.Wax), CFrame.new(0, 3.25, 1.7)) :: Part
	motor("Root", root, pelvis, Vector3.new(0, 3, 0))
	local belly = place(egg("Belly", Vector3.new(0.95, 0.62, 1.9), C.WaxDark), CFrame.new(0, 3.32, 0.25)) :: Part
	motor("Spine", pelvis, belly, Vector3.new(0, 3.3, 1.0))
	local chest = place(egg("Chest", Vector3.new(1.85, 1.0, 1.8), C.Wax), CFrame.new(0, 3.55, -1.5)) :: Part
	motor("Chest", belly, chest, Vector3.new(0, 3.4, -0.65))
	-- Ribs showing through the wax, and a knobbed spine down the back.
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			weld(
				chest,
				part("Rib", Vector3.new(0.06, 0.55, 0.09), C.WaxDark),
				CFrame.new(s * 0.86, 3.45, -1.0 - i * 0.38) * CFrame.Angles(0, 0, math.rad(s * 18))
			)
		end
	end
	for i, z in { -1.9, -1.3, -0.7 } do
		knob(chest, Vector3.new(0, 4.02 - i * 0.03, z), 0.26)
	end
	for _, z in { -0.1, 0.5 } do
		knob(belly, Vector3.new(0, 3.66, z), 0.22)
	end
	for _, z in { 1.3, 1.9 } do
		knob(pelvis, Vector3.new(0, 3.68, z), 0.24)
	end
	drip(chest, Vector3.new(0.3, 3.08, -1.7), 0.45)
	drip(belly, Vector3.new(-0.2, 3.02, 0.3), 0.3)

	-- Head: an eyeless egg, low and forward on a thin neck ------------------------------------
	local head = place(egg("Head", Vector3.new(0.82, 1.12, 1.95), C.WaxPale), CFrame.new(0, 4.02, -3.4)) :: Part
	motor("Neck", chest, head, Vector3.new(0, 3.75, -2.4))
	weld(head, egg("NeckBone", Vector3.new(0.36, 0.36, 1.0), C.WaxDark), CFrame.new(0, 3.8, -2.55))
	-- A thin slit of a mouth right across the face, lined with needle teeth; the jaw hangs below.
	weld(head, egg("Mouth", Vector3.new(0.78, 0.1, 1.05), C.Mouth), CFrame.new(0, 3.7, -3.72))
	for i = -3, 3 do
		local x = i * 0.1
		local z = -4.12 + math.abs(i) * 0.06
		weld(
			head,
			part("Tooth", Vector3.new(0.035, 0.2, 0.035), C.WaxPale),
			CFrame.new(x, 3.62, z) * CFrame.Angles(math.rad(-12), 0, math.rad(i * 3))
		)
	end
	local jaw = place(egg("Jaw", Vector3.new(0.72, 0.28, 1.35), C.Wax), CFrame.new(0, 3.44, -3.5)) :: Part
	motor("Jaw", head, jaw, Vector3.new(0, 3.72, -2.9))
	drip(jaw, Vector3.new(0.12, 3.32, -3.95), 0.6)
	drip(jaw, Vector3.new(-0.18, 3.34, -3.5), 0.35)
	-- The burnt wick on its crown with a dying ember.
	weld(
		head,
		part("Wick", Vector3.new(0.5, 0.09, 0.09), C.Soot, Enum.PartType.Cylinder),
		CFrame.new(0, 4.6, -3.1) * CFrame.Angles(0, 0, math.rad(90 - 14))
	)
	local ember = weld(
		head,
		part("Ember", Vector3.new(0.17, 0.17, 0.17), C.Ember, Enum.PartType.Ball),
		CFrame.new(-0.06, 4.86, -3.1)
	)
	ember.Material = Enum.Material.Neon
	ember.CastShadow = false
	local glow = Instance.new("PointLight")
	glow.Name = "Ember"
	glow.Color = C.Ember
	glow.Range = 6
	glow.Brightness = 0.25
	glow.Shadows = false
	glow.Parent = ember

	-- Arms: short upper arm out and up, a very long forearm down to needle fingers -----------
	for _, s in { -1, 1 } do
		local side = if s < 0 then "Left" else "Right"
		local shoulder = Vector3.new(s * 0.9, 3.65, -2.0)
		local elbow = Vector3.new(s * 2.35, 5.05, -2.7)
		local wrist = Vector3.new(s * 2.05, 0.55, -4.0)
		local upper = bone(side .. "UpperArm", shoulder, elbow, 0.34, C.Wax)
		motor(side .. "Shoulder", chest, upper, shoulder)
		local fore = bone(side .. "Forearm", elbow, wrist, 0.27, C.Wax)
		motor(side .. "Elbow", upper, fore, elbow)
		knob(fore, elbow, 0.42)
		drip(fore, elbow - Vector3.new(0, 0.15, 0), 0.5)
		local hand =
			place(egg(side .. "Hand", Vector3.new(0.48, 0.16, 0.8), C.WaxDark), CFrame.new(s * 2.07, 0.32, -4.45))
		motor(side .. "Wrist", fore, hand, wrist)
		for f = -1, 1 do
			local base = Vector3.new(s * 2.07 + f * 0.15, 0.24, -4.8)
			local dir = CFrame.Angles(0, math.rad(f * 18 - s * 8), 0).LookVector
			local tip = base + dir * 1.35 - Vector3.new(0, 0.12, 0)
			local finger = egg("Finger", Vector3.new(0.09, 0.09, 1.45), C.WaxPale)
			weld(hand, finger, CFrame.lookAt((base + tip) / 2, tip))
		end
	end

	-- Legs: thighs fold up high, long shins down to splayed feet ------------------------------
	for _, s in { -1, 1 } do
		local side = if s < 0 then "Left" else "Right"
		local hip = Vector3.new(s * 0.65, 3.15, 2.1)
		local knee = Vector3.new(s * 2.3, 5.2, 2.7)
		local ankle = Vector3.new(s * 2.0, 0.5, 3.9)
		local thigh = bone(side .. "Thigh", hip, knee, 0.4, C.Wax)
		motor(side .. "Hip", pelvis, thigh, hip)
		local shin = bone(side .. "Shin", knee, ankle, 0.3, C.Wax)
		motor(side .. "Knee", thigh, shin, knee)
		knob(shin, knee, 0.46)
		local foot = place(egg(side .. "Foot", Vector3.new(0.42, 0.16, 1.0), C.WaxDark), CFrame.new(s * 2.1, 0.28, 4.4))
		motor(side .. "Ankle", shin, foot, ankle)
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = true
	humanoid.MaxHealth = math.huge
	humanoid.Health = math.huge
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.UseJumpPower = true
	humanoid.JumpPower = 0
	humanoid.Parent = model
	model.PrimaryPart = root
	return model
end

return Rig
