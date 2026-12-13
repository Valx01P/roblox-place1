-- ModuleScript → Server.Nights.Night3.Rig
-- Builds "the Unlit": the thing the Choir called up. Twelve feet of ash-grey skin under a
-- rotted oxblood robe that drags along the floor (it glides; nobody has seen its feet), a
-- long neck craning forward, and a horse-long skull of bare bone with branching black antlers.
-- Deep in its eye sockets and through a split down its brow, embers still burn. The Choir's
-- candles have melted onto its antlers and shoulders. Its arms hang to the floor.
--
-- Rest pose, y up from the ground (0), facing -Z:
--   robe hem 0.15 · HumanoidRootPart 2.5..4.5 (HipHeight 2.5) · hips 4.4 · waist 5.1
--   spine 6.8 · shoulders 8.5 · neck 8.75 → head centre ~10.2 · antler tips ~12.6
-- Joints (Motor6D, every pivot axis-aligned with the model at rest so a Transform is a rotation
-- in model axes when its parents rest — see client/Nights/Night3/Demon.luau):
--   HumanoidRootPart ─Hips→ Pelvis ─Skirt1..6→ robe panels
--                                  ─Waist→ Torso ─Spine→ Chest ─Neck→ Neck1 ─Neck2→ Head ─Jaw→ Jaw
--   Chest ─Left/RightShoulder→ UpperArm ─Elbow→ LowerArm ─Wrist→ Hand ─Finger1..4→ finger
-- Only the HumanoidRootPart collides.

local CollectionService = game:GetService("CollectionService")

local Rig = {}

local C = {
	Robe = Color3.fromRGB(52, 14, 16),
	RobeDark = Color3.fromRGB(26, 12, 13),
	Skin = Color3.fromRGB(66, 62, 60),
	SkinDark = Color3.fromRGB(40, 37, 36),
	Bone = Color3.fromRGB(206, 196, 172),
	BoneDark = Color3.fromRGB(150, 140, 118),
	Antler = Color3.fromRGB(30, 26, 24),
	Ember = Color3.fromRGB(255, 92, 28),
	EmberDeep = Color3.fromRGB(170, 34, 10),
	Socket = Color3.fromRGB(4, 3, 3),
	Wax = Color3.fromRGB(214, 204, 178),
	WaxRed = Color3.fromRGB(110, 22, 18),
	Flame = Color3.fromRGB(255, 170, 80),
	Claw = Color3.fromRGB(16, 14, 14),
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

local function attach(model: Model, body: BasePart, p: BasePart, offsetWorld: CFrame): BasePart
	p.CFrame = offsetWorld
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = p
	w.Parent = p
	p.Parent = model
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

-- A cylinder between two world points.
local function rod(name: string, a: Vector3, b: Vector3, d: number, color: Color3, material: Enum.Material?): Part
	local p = part(name, Vector3.new((b - a).Magnitude, d, d), color, material, Enum.PartType.Cylinder)
	p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	return p
end

function Rig.build(at: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "TheUnlit"
	local rng = Random.new(1313)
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

	local root = part("HumanoidRootPart", Vector3.new(2.4, 2, 1.4), C.Robe)
	root.CFrame = W(0, 3.5, 0)
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.Massless = false
	root.Parent = model

	-- Hips and the dragging robe -------------------------------------------------------------
	local pelvis = body("Pelvis", Vector3.new(2.4, 1.3, 1.7), C.Robe, Enum.Material.Fabric, W(0, 4.6, 0))
	motor("Hips", root, pelvis, W(0, 4.4, 0))
	for i = 1, 6 do
		local a = (i - 1) / 6 * math.pi * 2
		local yaw = CFrame.Angles(0, a, 0)
		local top = W(0, 4.9, 0) * yaw * CFrame.new(0, 0, -1.05)
		local len = 4.8
		local panel = part("Skirt" .. i, Vector3.new(2.2, len, 0.3), if i % 2 == 0 then C.RobeDark else C.Robe)
		panel.Material = Enum.Material.Fabric
		panel.CFrame = top * CFrame.Angles(math.rad(13), 0, 0) * CFrame.new(0, -len / 2, 0)
		panel.Parent = model
		motor("Skirt" .. i, pelvis, panel, CFrame.new(top.Position) * (at - at.Position))
		-- Ragged strips trailing from the hem.
		for k = -1, 1, 2 do
			local strip =
				part("Rag", Vector3.new(0.45, rng:NextNumber(0.6, 1.4), 0.12), C.RobeDark, Enum.Material.Fabric)
			strip.CastShadow = false
			attach(
				model,
				panel,
				strip,
				panel.CFrame
					* CFrame.new(k * rng:NextNumber(0.3, 0.8), -len / 2 - 0.2, 0.05)
					* CFrame.Angles(0, 0, math.rad(rng:NextNumber(-12, 12)))
			)
		end
	end

	-- Torso: a robe cinched with rope over something thin --------------------------------------
	local torso = body("Torso", Vector3.new(2.1, 1.8, 1.4), C.Robe, Enum.Material.Fabric, W(0, 5.9, 0))
	motor("Waist", pelvis, torso, W(0, 5.1, 0))
	attach(
		model,
		torso,
		part(
			"Cord",
			Vector3.new(0.35, 1.6, 1.6),
			Color3.fromRGB(90, 70, 46),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		),
		W(0, 5.35, 0) * CFrame.Angles(0, 0, math.rad(90))
	)

	-- Chest: the robe hangs open over ash-grey ribs with an ember smouldering behind them ------
	local chest = body("Chest", Vector3.new(2.8, 2.2, 1.6), C.SkinDark, Enum.Material.Basalt, W(0, 7.7, 0.05))
	motor("Spine", torso, chest, W(0, 6.8, 0))
	for _, s in { -1, 1 } do
		-- Mantle panels over each shoulder, open at the front.
		attach(
			model,
			chest,
			part("Mantle", Vector3.new(1.25, 2.5, 1.85), C.Robe, Enum.Material.Fabric),
			W(s * 0.85, 7.85, 0.1) * CFrame.Angles(0, 0, math.rad(s * -6))
		)
		attach(
			model,
			chest,
			part("Shoulder", Vector3.new(1.3, 1.3, 1.3), C.RobeDark, Enum.Material.Fabric, Enum.PartType.Ball),
			W(s * 1.5, 8.45, 0)
		)
	end
	attach(model, chest, part("Hood", Vector3.new(2.6, 1.3, 1.6), C.RobeDark, Enum.Material.Fabric), W(0, 8.75, 0.45))
	for i = 0, 4 do
		local y = 7.0 + i * 0.36
		attach(
			model,
			chest,
			part("Rib", Vector3.new(1.0 - math.abs(i - 2) * 0.08, 0.14, 0.2), C.Bone, Enum.Material.SmoothPlastic),
			W(0, y, -0.83)
		)
	end
	local core = part("Core", Vector3.new(0.7, 1.4, 0.3), C.EmberDeep, Enum.Material.Neon)
	core.CastShadow = false
	attach(model, chest, core, W(0, 7.65, -0.68))
	local coreLight = Instance.new("PointLight")
	coreLight.Name = "CoreGlow"
	coreLight.Color = C.Ember
	coreLight.Range = 7
	coreLight.Brightness = 0.7
	coreLight.Shadows = false
	coreLight.Parent = core

	-- Neck: two long segments craning forward -------------------------------------------------
	local neck1 = body(
		"Neck1",
		Vector3.new(0.6, 1.5, 0.6),
		C.Skin,
		Enum.Material.Basalt,
		W(0, 9.25, -0.75) * CFrame.Angles(math.rad(-42), 0, 0)
	)
	motor("Neck", chest, neck1, W(0, 8.75, -0.35))
	attach(
		model,
		neck1,
		part("Vertebra", Vector3.new(0.4, 0.4, 0.4), C.BoneDark, Enum.Material.SmoothPlastic, Enum.PartType.Ball),
		W(0, 9.45, -0.55)
	)

	-- Head: a long skull of bare bone, eyes like coals at the bottom of a well -----------------
	local headAt = W(0, 10.2, -1.85)
	local head = part("Head", Vector3.new(1.4, 1.45, 2.1), C.Bone, Enum.Material.SmoothPlastic)
	head.CFrame = headAt
	head.Parent = model
	motor("Neck2", neck1, head, W(0, 9.85, -1.25))
	local function H(x: number, y: number, z: number): CFrame
		return headAt * CFrame.new(x, y, z)
	end
	attach(model, head, part("Cranium", Vector3.new(1.55, 1.5, 1.6), C.Bone, nil, Enum.PartType.Ball), H(0, 0.15, 0.35))
	attach(model, head, part("Snout", Vector3.new(0.95, 0.85, 1.5), C.Bone), H(0, -0.3, -1.45))
	attach(model, head, part("SnoutTip", Vector3.new(0.8, 0.6, 0.5), C.BoneDark), H(0, -0.38, -2.2))
	for _, s in { -1, 1 } do
		local socket = part("Socket", Vector3.new(0.6, 0.6, 0.6), C.Socket, nil, Enum.PartType.Ball)
		attach(model, head, socket, H(s * 0.42, 0.18, -0.85))
		local ember = part("Eye", Vector3.new(0.15, 0.15, 0.15), C.Ember, Enum.Material.Neon, Enum.PartType.Ball)
		ember.CastShadow = false
		attach(model, head, ember, H(s * 0.42, 0.15, -1.08))
		-- Cheekbones.
		attach(model, head, part("Cheek", Vector3.new(0.25, 0.3, 0.9), C.BoneDark), H(s * 0.62, -0.25, -0.75))
	end
	-- The split down its brow, glowing from inside.
	local split = part("Split", Vector3.new(0.08, 0.9, 0.06), C.Ember, Enum.Material.Neon)
	split.CastShadow = false
	attach(model, head, split, H(0.05, 0.55, -0.95) * CFrame.Angles(math.rad(-30), 0, math.rad(8)))
	local eyeGlow = Instance.new("PointLight")
	eyeGlow.Name = "EyeGlow"
	eyeGlow.Color = C.Ember
	eyeGlow.Range = 6
	eyeGlow.Brightness = 1.1
	eyeGlow.Shadows = false
	eyeGlow.Parent = head
	-- Upper teeth along the snout.
	for i = 0, 4 do
		for _, s in { -1, 1 } do
			attach(
				model,
				head,
				part("Tooth", Vector3.new(0.08, 0.32, 0.08), C.Bone),
				H(s * 0.36, -0.85, -0.9 - i * 0.28) * CFrame.Angles(0, 0, math.rad(s * 6))
			)
		end
	end
	local jaw = part("Jaw", Vector3.new(0.8, 0.3, 1.9), C.BoneDark)
	jaw.CFrame = H(0, -0.88, -1.35)
	jaw.Parent = model
	motor("Jaw", head, jaw, H(0, -0.7, -0.35))
	for i = 0, 3 do
		for _, s in { -1, 1 } do
			local t = part("Tooth", Vector3.new(0.08, 0.28, 0.08), C.Bone)
			attach(model, jaw, t, H(s * 0.3, -0.62, -1.0 - i * 0.3))
		end
	end

	-- Antlers: blackened, branching, with the Choir's candles melted onto the tines -------------
	local candles = {}
	for _, s in { -1, 1 } do
		local base = P(s * 0.45, 10.75, -1.45)
		local p1 = P(s * 1.25, 11.55, -1.05)
		local p2 = P(s * 2.05, 12.05, -0.45)
		local p3 = P(s * 2.55, 12.55, 0.25)
		local segs = {
			{ base, p1, 0.26 },
			{ p1, p2, 0.22 },
			{ p2, p3, 0.17 },
			{ p1, P(s * 1.45, 12.35, -1.65), 0.13 },
			{ p2, P(s * 2.25, 12.85, -1.0), 0.13 },
			{ p2:Lerp(p3, 0.5), P(s * 2.0, 12.95, 0.15), 0.13 },
		}
		for k, seg in segs do
			local r = rod(if k <= 3 then "Antler" else "Tine", seg[1], seg[2], seg[3], C.Antler, Enum.Material.Wood)
			attach(model, head, r, r.CFrame)
			if k == 4 or k == 6 then
				table.insert(candles, seg[2])
			end
		end
	end
	local flames = {}
	for _, tip in candles do
		local stub = part("CandleStub", Vector3.new(0.45, 0.22, 0.22), C.Wax, nil, Enum.PartType.Cylinder)
		attach(model, head, stub, CFrame.new(tip + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)))
		local drip = part("Drip", Vector3.new(0.09, 0.45, 0.09), C.WaxRed)
		attach(model, head, drip, CFrame.new(tip + Vector3.new(0.08, -0.05, 0)))
		local f = part("Flame", Vector3.new(0.1, 0.24, 0.1), C.Flame, Enum.Material.Neon)
		f.CastShadow = false
		attach(model, head, f, CFrame.new(tip + Vector3.new(0, 0.55, 0)))
		table.insert(flames, f)
	end
	local candleLight = Instance.new("PointLight")
	candleLight.Name = "AntlerCandles"
	candleLight.Color = C.Flame
	candleLight.Range = 9
	candleLight.Brightness = 0.55
	candleLight.Shadows = false
	candleLight:SetAttribute("Flicker", 0.3)
	candleLight.Parent = flames[1] or head
	CollectionService:AddTag(candleLight, "FlameLight")
	-- A torn veil hanging from the antlers down its back.
	local veil = part("Veil", Vector3.new(2.4, 3.6, 0.06), C.RobeDark, Enum.Material.Fabric)
	veil.Transparency = 0.3
	veil.CastShadow = false
	attach(model, head, veil, W(0, 9.35, -0.45) * CFrame.Angles(math.rad(-18), 0, 0))

	-- Arms: far too long, hanging to the floor --------------------------------------------------
	for _, s in { -1, 1 } do
		local side = if s < 0 then "Left" else "Right"
		local x = s * 1.75
		local upper =
			body(side .. "UpperArm", Vector3.new(0.5, 3.0, 0.5), C.Skin, Enum.Material.Basalt, W(x, 7.0, -0.1))
		motor(side .. "Shoulder", chest, upper, W(x, 8.5, -0.1))
		-- A ragged sleeve over the upper arm.
		attach(
			model,
			upper,
			part("Sleeve", Vector3.new(0.95, 2.4, 0.95), C.Robe, Enum.Material.Fabric),
			W(x + s * 0.05, 7.4, -0.1)
		)
		attach(
			model,
			upper,
			part("SleeveRag", Vector3.new(0.9, 1.1, 0.12), C.RobeDark, Enum.Material.Fabric),
			W(x + s * 0.1, 5.85, 0.25) * CFrame.Angles(math.rad(10), 0, math.rad(s * 8))
		)
		local lower =
			body(side .. "LowerArm", Vector3.new(0.4, 3.0, 0.4), C.Skin, Enum.Material.Basalt, W(x, 4.0, -0.1))
		motor(side .. "Elbow", upper, lower, W(x, 5.5, -0.1))
		attach(
			model,
			lower,
			part("Knuckle", Vector3.new(0.5, 0.5, 0.5), C.SkinDark, Enum.Material.Basalt, Enum.PartType.Ball),
			W(x, 5.45, -0.1)
		)
		local hand =
			body(side .. "Hand", Vector3.new(0.55, 0.85, 0.28), C.SkinDark, Enum.Material.Basalt, W(x, 2.1, -0.1))
		motor(side .. "Wrist", lower, hand, W(x, 2.5, -0.1))
		for f = 1, 4 do
			local fx = x + s * (-0.27 + (f - 1) * 0.18)
			local pivot = W(fx, 1.7, -0.1)
			local finger = part(side .. "Finger" .. f, Vector3.new(0.11, 0.95, 0.11), C.Skin, Enum.Material.Basalt)
			finger.CFrame = pivot * CFrame.new(0, -0.47, 0)
			finger.Parent = model
			motor(side .. "Finger" .. f, hand, finger, pivot)
			attach(
				model,
				finger,
				part("Claw", Vector3.new(0.08, 0.85, 0.08), C.Claw, Enum.Material.SmoothPlastic),
				pivot * CFrame.new(0, -1.3, -0.12) * CFrame.Angles(math.rad(-18), 0, 0)
			)
		end
	end

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.HipHeight = 2.5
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

	-- Speech (the server's Monster.say writes here).
	local bb = Instance.new("BillboardGui")
	bb.Name = "Voice"
	bb.Size = UDim2.fromOffset(380, 60)
	bb.StudsOffset = Vector3.new(0, 3.6, 0)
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
	label.TextColor3 = Color3.fromRGB(255, 120, 60)
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Text = ""
	label.Parent = bb

	return model
end

return Rig
