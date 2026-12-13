-- ModuleScript → Server.Nights.Night4.Rig
-- Builds SUNNY, Camp Sundown's mascot. A big, stooped man in a faded yellow lifeguard
-- windbreaker ("LIFEGUARD" across the back, the camp's sun patch on the chest), sodden olive
-- work trousers, rubber boots that never dry out, a tin whistle on a red lanyard. Over his head
-- the old papier-mâché sun from the 1968 colour-war parade: cracked, water-stained, rays chipped
-- or snapped off, a painted grin that's been repainted too many times. Through the biggest crack,
-- if you're close, a pale cheek. He carries the boathouse's boat hook.
--
-- Rest pose, y up from the ground (0), facing -Z:
--   boots 0..1.3 · knees 2.0 · hips 3.6 · HumanoidRootPart 2.2..4.2 (HipHeight 2.2)
--   waist 4.3 · spine 5.3 · shoulders 6.45 · neck 6.75 → sun head centre 7.75 · ray tips ~9.3
-- Joints (Motor6D, every pivot axis-aligned with the model at rest, like Night 3's Unlit):
--   HumanoidRootPart ─Hips→ Pelvis ─Waist→ Torso ─Spine→ Chest ─Neck→ Head
--   Pelvis ─Left/RightHip→ Left/RightThigh ─Left/RightKnee→ Left/RightShin ─Left/RightAnkle→ Left/RightFoot
--   Chest ─Left/RightShoulder→ Left/RightUpperArm ─Left/RightElbow→ Left/RightLowerArm
--         ─Left/RightWrist→ Left/RightHand  (the boat hook is welded to RightHand)
-- Only the HumanoidRootPart collides. The model carries AnimRig = "Sunny" (client animates).

local Rig = {}

local C = {
	Jacket = Color3.fromRGB(206, 174, 86), -- faded lifeguard yellow
	JacketDark = Color3.fromRGB(160, 132, 64),
	JacketStain = Color3.fromRGB(132, 116, 70),
	Stripe = Color3.fromRGB(196, 190, 170),
	Trousers = Color3.fromRGB(70, 72, 52),
	TrousersWet = Color3.fromRGB(46, 48, 36),
	Boot = Color3.fromRGB(36, 40, 34),
	Skin = Color3.fromRGB(172, 166, 150), -- waterlogged
	SkinDark = Color3.fromRGB(128, 122, 110),
	Sun = Color3.fromRGB(222, 168, 66),
	SunPale = Color3.fromRGB(214, 186, 120),
	SunRay = Color3.fromRGB(210, 128, 50),
	Paint = Color3.fromRGB(26, 20, 16),
	Crack = Color3.fromRGB(70, 52, 34),
	Hole = Color3.fromRGB(8, 6, 5),
	Lanyard = Color3.fromRGB(150, 34, 30),
	Whistle = Color3.fromRGB(176, 176, 170),
	Pole = Color3.fromRGB(122, 94, 62),
	Hook = Color3.fromRGB(80, 78, 74),
}

local function part(name: string, size: Vector3, color: Color3, material: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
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

local function motor(name: string, p0: BasePart, p1: BasePart, jointWorld: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:ToObjectSpace(jointWorld)
	m.C1 = p1.CFrame:ToObjectSpace(jointWorld)
	m.Parent = p0
	return m
end

function Rig.build(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Sunny"
	local rng = Random.new(1968)
	local function W(x: number, y: number, z: number): CFrame
		return at * CFrame.new(x, y, z)
	end
	local function P(x: number, y: number, z: number): Vector3
		return (at * CFrame.new(x, y, z)).Position
	end
	local function body(name: string, size: Vector3, color: Color3, material: Enum.Material, cf: CFrame): Part
		local p = part(name, size, color, material)
		p.CFrame = cf
		p.Parent = model
		return p
	end
	local function attach(to: BasePart, p: BasePart, cf: CFrame): BasePart
		p.CFrame = cf
		local w = Instance.new("WeldConstraint")
		w.Part0 = to
		w.Part1 = p
		w.Parent = p
		p.Parent = model
		return p
	end
	local function rod(
		to: BasePart,
		name: string,
		a: Vector3,
		b: Vector3,
		d: number,
		color: Color3,
		material: Enum.Material?
	)
		local p = part(name, Vector3.new((b - a).Magnitude, d, d), color, material, Enum.PartType.Cylinder)
		return attach(to, p, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0))
	end

	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1), C.Jacket)
	root.CFrame = W(0, 3.2, 0)
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.Massless = false
	root.Parent = model

	-- Hips and legs ----------------------------------------------------------------------------
	local pelvis = body("Pelvis", Vector3.new(1.9, 0.85, 1.05), C.Trousers, Enum.Material.Fabric, W(0, 3.9, 0))
	motor("Hips", root, pelvis, W(0, 3.6, 0))
	-- Belt with a ring of keys that never jingle.
	attach(pelvis, part("Belt", Vector3.new(1.95, 0.22, 1.1), C.Boot, Enum.Material.Fabric), W(0, 4.2, 0))
	attach(
		pelvis,
		part("KeyRing", Vector3.new(0.08, 0.35, 0.35), C.Whistle, Enum.Material.Metal, Enum.PartType.Cylinder),
		W(0.85, 3.95, -0.4)
	)
	for _, s in { -1, 1 } do
		local side = if s < 0 then "Left" else "Right"
		local x = s * 0.5
		local thigh =
			body(side .. "Thigh", Vector3.new(0.8, 1.65, 0.85), C.Trousers, Enum.Material.Fabric, W(x, 2.8, 0))
		motor(side .. "Hip", pelvis, thigh, W(x, 3.6, 0))
		-- A wet patch creeping up from the knee.
		attach(thigh, part("Damp", Vector3.new(0.82, 0.6, 0.87), C.TrousersWet, Enum.Material.Fabric), W(x, 2.25, 0))
		local shin =
			body(side .. "Shin", Vector3.new(0.72, 1.55, 0.78), C.TrousersWet, Enum.Material.Fabric, W(x, 1.25, 0))
		motor(side .. "Knee", thigh, shin, W(x, 2.0, 0))
		-- Rubber boots to mid-shin, turned-down tops.
		attach(shin, part("Boot", Vector3.new(0.8, 1.0, 0.86), C.Boot, Enum.Material.SmoothPlastic), W(x, 0.95, 0))
		attach(
			shin,
			part("BootTop", Vector3.new(0.86, 0.18, 0.92), C.Boot:Lerp(C.Hook, 0.3), Enum.Material.SmoothPlastic),
			W(x, 1.48, 0)
		)
		local foot =
			body(side .. "Foot", Vector3.new(0.8, 0.45, 1.4), C.Boot, Enum.Material.SmoothPlastic, W(x, 0.225, -0.25))
		motor(side .. "Ankle", shin, foot, W(x, 0.45, 0))
	end

	-- Torso: the windbreaker -------------------------------------------------------------------
	local torso = body("Torso", Vector3.new(2.0, 1.05, 1.15), C.Jacket, Enum.Material.Fabric, W(0, 4.8, 0))
	motor("Waist", pelvis, torso, W(0, 4.3, 0))
	-- The jacket hangs past the belt, elastic hem.
	attach(torso, part("Hem", Vector3.new(2.08, 0.45, 1.22), C.JacketDark, Enum.Material.Fabric), W(0, 4.25, 0))
	attach(torso, part("Stain", Vector3.new(0.9, 0.7, 0.05), C.JacketStain, Enum.Material.Fabric), W(-0.45, 4.75, -0.6))
	local chest = body("Chest", Vector3.new(2.3, 1.45, 1.25), C.Jacket, Enum.Material.Fabric, W(0, 6.0, 0))
	motor("Spine", torso, chest, W(0, 5.3, 0))
	-- A pale stripe across the chest, the zip, the sun patch, the collar and bunched hood.
	attach(chest, part("Stripe", Vector3.new(2.32, 0.28, 1.27), C.Stripe, Enum.Material.Fabric), W(0, 5.75, 0))
	attach(chest, part("Zip", Vector3.new(0.08, 2.4, 0.05), C.Whistle, Enum.Material.Metal), W(0, 5.35, -0.64))
	local patch = part("Patch", Vector3.new(0.08, 0.42, 0.42), C.SunRay, Enum.Material.Fabric, Enum.PartType.Cylinder)
	attach(chest, patch, W(-0.6, 6.25, -0.63) * CFrame.Angles(0, math.rad(90), 0))
	attach(chest, part("Collar", Vector3.new(1.6, 0.35, 1.25), C.JacketDark, Enum.Material.Fabric), W(0, 6.75, 0.05))
	attach(
		chest,
		part("Hood", Vector3.new(1.5, 0.75, 0.6), C.JacketDark, Enum.Material.Fabric),
		W(0, 6.7, 0.65) * CFrame.Angles(math.rad(-15), 0, 0)
	)
	for _, s in { -1, 1 } do
		attach(
			chest,
			part("Shoulder", Vector3.new(0.9, 0.9, 0.9), C.Jacket, Enum.Material.Fabric, Enum.PartType.Ball),
			W(s * 1.2, 6.45, 0)
		)
	end
	-- LIFEGUARD across the back, in faded red.
	local back = part("Back", Vector3.new(2.1, 1.1, 0.05), C.Jacket, Enum.Material.Fabric)
	attach(chest, back, W(0, 6.05, 0.64) * CFrame.Angles(0, math.pi, 0))
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.fromScale(1, 0.6)
	txt.Position = UDim2.fromScale(0, 0.2)
	txt.BackgroundTransparency = 1
	txt.Text = "LIFEGUARD"
	txt.TextScaled = true
	txt.Font = Enum.Font.SourceSansBold
	txt.TextColor3 = Color3.fromRGB(150, 50, 40)
	txt.TextTransparency = 0.15
	txt.Parent = gui
	gui.Parent = back
	-- The whistle on its lanyard.
	local whistle = part("Whistle", Vector3.new(0.18, 0.18, 0.4), C.Whistle, Enum.Material.Metal)
	attach(chest, whistle, W(0.05, 5.55, -0.78) * CFrame.Angles(math.rad(-20), 0, 0))
	rod(chest, "Lanyard", P(-0.45, 6.78, -0.35), P(0.03, 5.62, -0.74), 0.07, C.Lanyard, Enum.Material.Fabric)
	rod(chest, "Lanyard", P(0.5, 6.78, -0.35), P(0.08, 5.62, -0.74), 0.07, C.Lanyard, Enum.Material.Fabric)

	-- Arms --------------------------------------------------------------------------------------
	local rightHand: BasePart? = nil
	for _, s in { -1, 1 } do
		local side = if s < 0 then "Left" else "Right"
		local x = s * 1.38
		local upper =
			body(side .. "UpperArm", Vector3.new(0.72, 1.5, 0.72), C.Jacket, Enum.Material.Fabric, W(x, 5.72, 0))
		motor(side .. "Shoulder", chest, upper, W(x, 6.45, 0))
		local lower =
			body(side .. "LowerArm", Vector3.new(0.64, 1.45, 0.64), C.Jacket, Enum.Material.Fabric, W(x, 4.3, 0))
		motor(side .. "Elbow", upper, lower, W(x, 5.0, 0))
		attach(lower, part("Cuff", Vector3.new(0.66, 0.25, 0.66), C.JacketDark, Enum.Material.Fabric), W(x, 3.68, 0))
		local hand =
			body(side .. "Hand", Vector3.new(0.48, 0.7, 0.38), C.Skin, Enum.Material.SmoothPlastic, W(x, 3.25, 0))
		motor(side .. "Wrist", lower, hand, W(x, 3.6, 0))
		for f = 0, 3 do
			attach(
				hand,
				part("Finger", Vector3.new(0.1, 0.42, 0.12), C.SkinDark),
				W(x + s * 0.02 + (f - 1.5) * 0.11, 2.78, -0.08)
			)
		end
		if s > 0 then
			rightHand = hand
		end
	end

	-- The boat hook: a long ash pole, an iron hook and spike, held point-down beside him -------
	if rightHand then
		local grip = P(1.38, 3.2, 0)
		local bottom = grip + (at.Rotation * Vector3.new(0.15, -3.0, -1.2))
		local top = grip + (at.Rotation * Vector3.new(-0.1, 3.4, 1.35))
		rod(rightHand, "Pole", bottom, top, 0.22, C.Pole, Enum.Material.Wood)
		local dir = (bottom - top).Unit
		local tip = bottom + dir * 0.55
		rod(rightHand, "Ferrule", bottom - dir * 0.35, bottom + dir * 0.05, 0.27, C.Hook, Enum.Material.Metal)
		rod(rightHand, "Spike", bottom, tip, 0.1, C.Hook, Enum.Material.Metal)
		local side = at.Rotation * Vector3.new(1, 0, 0)
		local hookOut = bottom - dir * 0.1 + side * 0.45
		rod(rightHand, "Hook", bottom - dir * 0.15, hookOut, 0.09, C.Hook, Enum.Material.Metal)
		rod(rightHand, "HookTip", hookOut, hookOut - dir * 0.4 - side * 0.1, 0.08, C.Hook, Enum.Material.Metal)
	end

	-- The sun head -------------------------------------------------------------------------------
	local headAt = W(0, 7.75, 0)
	local head = part("Head", Vector3.new(2.05, 2.05, 1.9), C.Sun, Enum.Material.Sand, Enum.PartType.Ball)
	head.CFrame = headAt
	head.Parent = model
	motor("Neck", chest, head, W(0, 6.75, 0))
	local function H(x: number, y: number, z: number): CFrame
		return headAt * CFrame.new(x, y, z)
	end
	-- A flattened face disc on the front (papier-mâché laid over chicken wire).
	local face = part("Face", Vector3.new(0.3, 1.85, 1.85), C.SunPale, Enum.Material.Sand, Enum.PartType.Cylinder)
	attach(head, face, H(0, 0, -0.85) * CFrame.Angles(0, math.rad(90), 0))
	-- Painted eyes: two happy black arcs, a dark eyehole cut beneath each.
	for _, s in { -1, 1 } do
		for k = -1, 1 do
			attach(
				head,
				part("Brow", Vector3.new(0.2, 0.08, 0.04), C.Paint),
				H(s * 0.42 + k * 0.15, 0.38 - math.abs(k) * 0.07, -1.01) * CFrame.Angles(0, 0, math.rad(-k * 28))
			)
		end
		attach(head, part("Eyehole", Vector3.new(0.3, 0.12, 0.05), C.Hole), H(s * 0.42, 0.2, -1.0))
	end
	-- The grin: a wide painted crescent of short strokes, with crooked painted teeth.
	for i = -5, 5 do
		local a = i / 5 * math.rad(62)
		local x = math.sin(a) * 0.62
		local y = -0.15 - math.cos(a) * 0.28
		attach(head, part("Grin", Vector3.new(0.15, 0.1, 0.04), C.Paint), H(x, y, -1.01) * CFrame.Angles(0, 0, a))
		if i % 2 == 0 and math.abs(i) < 5 then
			attach(head, part("Tooth", Vector3.new(0.09, 0.12, 0.045), C.Stripe), H(x, y + 0.09, -1.012))
		end
	end
	attach(head, part("Mouthhole", Vector3.new(0.5, 0.08, 0.05), C.Hole), H(0, -0.36, -0.995))
	-- Rosy painted cheeks, half flaked away.
	for _, s in { -1, 1 } do
		local cheek =
			part("Cheek", Vector3.new(0.04, 0.3, 0.3), C.SunRay, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		cheek.Transparency = 0.35
		attach(head, cheek, H(s * 0.72, -0.12, -0.96) * CFrame.Angles(0, math.rad(90), 0))
	end
	-- Rays around the rim: some whole, some chipped, two snapped off to stubs.
	local rays = 12
	for i = 0, rays - 1 do
		local a = i / rays * math.pi * 2 + math.rad(8)
		local kind = rng:NextInteger(1, 10)
		local len = if kind <= 2 then 0.25 elseif kind <= 5 then 0.5 else 0.8
		local r0 = 1.0
		local mid = r0 + len / 2
		local ray = part("Ray", Vector3.new(0.42 - len * 0.12, len, 0.22), C.SunRay, Enum.Material.Sand)
		attach(head, ray, H(math.cos(a) * mid, math.sin(a) * mid, -0.55) * CFrame.Angles(0, 0, a - math.pi / 2))
		if len >= 0.8 then
			local tip = part("RayTip", Vector3.new(0.18, 0.3, 0.2), C.SunRay, Enum.Material.Sand)
			attach(
				head,
				tip,
				H(math.cos(a) * (r0 + len + 0.1), math.sin(a) * (r0 + len + 0.1), -0.55)
					* CFrame.Angles(0, 0, a - math.pi / 2)
			)
		end
	end
	-- Cracks across the face and crown; the biggest one, low on the left, shows skin inside.
	for _, c in { { -0.3, 0.6, 50, 0.7 }, { 0.5, 0.75, -35, 0.5 }, { 0.2, -0.65, 15, 0.45 }, { -0.75, -0.25, 80, 0.4 } } do
		attach(
			head,
			part("Crack", Vector3.new(0.05, c[4], 0.05), C.Crack),
			H(c[1], c[2], -0.99) * CFrame.Angles(0, 0, math.rad(c[3]))
		)
	end
	attach(
		head,
		part("Break", Vector3.new(0.34, 0.42, 0.06), C.Hole),
		H(-0.62, -0.5, -0.94) * CFrame.Angles(0, math.rad(-20), math.rad(25))
	)
	attach(
		head,
		part("Cheekskin", Vector3.new(0.2, 0.26, 0.04), C.Skin),
		H(-0.61, -0.52, -0.9) * CFrame.Angles(0, math.rad(-20), math.rad(25))
	)
	-- Water stains on the crown.
	local stain = part("Stain", Vector3.new(1.4, 0.5, 1.5), C.JacketStain, Enum.Material.Sand, Enum.PartType.Ball)
	attach(head, stain, H(0.2, 0.72, 0.15))

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2.2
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
	model:SetAttribute("AnimRig", "Sunny")

	-- Speech (the server's Monster.say writes here).
	local bb = Instance.new("BillboardGui")
	bb.Name = "Voice"
	bb.Size = UDim2.fromOffset(380, 60)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 70
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = head
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Fondamento
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 206, 110)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Text = ""
	label.Parent = bb

	return model
end

return Rig
