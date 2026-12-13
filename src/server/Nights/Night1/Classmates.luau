-- ModuleScript → Server.Nights.Night1.Classmates
-- "The other kids": Class 2B, still at the party. Small, pale and doughy, with heads too big for
-- them: swollen, with mask-like faces, empty eye holes and gaping mouths. (The body is EnemyRig's
-- "GhostKid"; until it's imported, the old primitive kid in a paper-plate mask stands in.) They only
-- move when nobody is looking: a flashlight beam on one freezes it in place (it can't move or bite
-- while lit). The bat kills them in three hits, but holding the bat means your light is off,
-- so it works best with a friend: one shines, one swings.
--
-- They appear once each per round (Minions.spawnOnce): at the old playground, out of the
-- well, at the shrine, under Pike's cabin, around the monster when he wakes, out of the boiler
-- room, when the phone rings, and the odd one curled up in a container. Bodies stay where
-- they fall. The GhostKid body animates itself (EnemyRig.animate: a dead stop while Frozen); the
-- client (client/Nights/Night1/Kids) poses the primitive one and whispers for both.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Classmates = {}
Classmates.KIND = "Classmate"
Classmates.BODY = "GhostKid" -- CreatorStore.Enemies.GhostKid (server/EnemyRig)

local Game

local SKIN = Color3.fromRGB(150, 152, 150)
local SKIN_DARK = Color3.fromRGB(112, 114, 112)
local PLATE = Color3.fromRGB(222, 214, 192)
local CLOTHES = {
	Color3.fromRGB(122, 64, 62), -- faded red sweater
	Color3.fromRGB(70, 88, 112), -- washed-out denim
	Color3.fromRGB(150, 134, 82), -- mustard dress
	Color3.fromRGB(78, 100, 76), -- green cardigan
	Color3.fromRGB(110, 86, 116), -- lilac
}
local HATS = {
	Color3.fromRGB(170, 60, 70),
	Color3.fromRGB(60, 110, 160),
	Color3.fromRGB(190, 160, 60),
}
local HIP = 1.45

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function motor(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = c0
	m.C1 = c1
	m.Parent = p0
	return m
end

-- A paper-plate mask: two ragged eye holes and a crayon smile.
local function mask(model: Model, head: BasePart, rng: Random)
	local plate = piece(
		model,
		"Mask",
		Vector3.new(0.06, 1.05, 1.05),
		head.CFrame * CFrame.new(0, 0.02, -0.56) * CFrame.Angles(0, math.rad(90), 0),
		PLATE
	)
	plate.Shape = Enum.PartType.Cylinder
	weld(head, plate)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Right
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 1
	gui.Parent = plate
	local function eye(x: number, y: number, size: number)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(size, size * 1.15)
		f.BackgroundColor3 = Color3.fromRGB(6, 6, 6)
		f.BorderSizePixel = 0
		f.Rotation = (rng:NextNumber() - 0.5) * 30
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
		f.Parent = gui
	end
	eye(0.33, 0.37, 0.2)
	eye(0.67, 0.37 + (rng:NextNumber() - 0.5) * 0.06, 0.18)
	-- A wide crayon smile: a ")" turned on its side.
	local smile = Instance.new("TextLabel")
	smile.AnchorPoint = Vector2.new(0.5, 0.5)
	smile.Position = UDim2.fromScale(0.5, 0.64)
	smile.Size = UDim2.fromScale(0.5, 0.75)
	smile.BackgroundTransparency = 1
	smile.Text = ")"
	smile.TextScaled = true
	smile.Font = Enum.Font.PermanentMarker
	smile.TextColor3 = Color3.fromRGB(160, 34, 34)
	smile.Rotation = 90 + (rng:NextNumber() - 0.5) * 16
	smile.Parent = gui
end

-- The primitive kid (the fallback body) standing at `cf` (on the ground). Joints the client
-- animates: Waist (root→torso), Neck, ShoulderL/R, ElbowL/R, HipL/R, KneeL/R.
function Classmates.buildPrimitive(cf: CFrame): Model
	local rng = Random.new()
	local m = Instance.new("Model")
	m.Name = Classmates.KIND
	local base = cf * CFrame.new(0, HIP + 0.9, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.3, 1.8, 0.9)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m

	local cloth = CLOTHES[rng:NextInteger(1, #CLOTHES)]
	local torso =
		piece(m, "Torso", Vector3.new(1.05, 1.35, 0.55), base * CFrame.new(0, 0.05, 0), cloth, Enum.Material.Fabric)
	motor("Waist", root, torso, CFrame.new(0, 0.05, 0), CFrame.new())
	-- A collar, and a thin neck.
	local collar = piece(
		m,
		"Collar",
		Vector3.new(0.9, 0.14, 0.5),
		torso.CFrame * CFrame.new(0, 0.66, 0),
		PLATE,
		Enum.Material.Fabric
	)
	weld(torso, collar)
	local neck = piece(m, "NeckBone", Vector3.new(0.26, 0.4, 0.26), torso.CFrame * CFrame.new(0, 0.85, 0), SKIN_DARK)
	weld(torso, neck)

	local head = piece(m, "Head", Vector3.new(1.05, 1.1, 1.0), torso.CFrame * CFrame.new(0, 1.55, 0), SKIN)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.05, 1.1, 1.05)
	mesh.Parent = head
	motor("Neck", torso, head, CFrame.new(0, 0.95, 0), CFrame.new(0, -0.6, 0))
	-- Lank hair.
	local hair = piece(
		m,
		"Hair",
		Vector3.new(1.12, 0.5, 1.05),
		head.CFrame * CFrame.new(0, 0.38, 0.06),
		Color3.fromRGB(40, 34, 30),
		Enum.Material.Fabric
	)
	weld(head, hair)
	mask(m, head, rng)
	if rng:NextNumber() < 0.55 then
		-- A party hat, a little crooked.
		local hat = HATS[rng:NextInteger(1, #HATS)]
		local hcf = head.CFrame * CFrame.new(0.12, 0.62, 0) * CFrame.Angles(0, 0, math.rad(-14))
		for k = 0, 1 do
			local w = Instance.new("WedgePart")
			w.Name = "Hat"
			w.Size = Vector3.new(0.12, 0.85, 0.32)
			w.CFrame = hcf * CFrame.Angles(0, k * math.pi, 0) * CFrame.new(0, 0.42, -0.16)
			w.Color = hat
			w.Material = Enum.Material.SmoothPlastic
			w.Anchored = false
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.Massless = true
			w.Parent = m
			weld(head, w)
		end
		for k = 0, 1 do
			local w = Instance.new("WedgePart")
			w.Name = "Hat"
			w.Size = Vector3.new(0.12, 0.85, 0.32)
			w.CFrame = hcf * CFrame.Angles(0, math.pi / 2 + k * math.pi, 0) * CFrame.new(0, 0.42, -0.16)
			w.Color = hat
			w.Material = Enum.Material.SmoothPlastic
			w.Anchored = false
			w.CanCollide = false
			w.CanQuery = false
			w.CanTouch = false
			w.Massless = true
			w.Parent = m
			weld(head, w)
		end
	end

	-- Arms too long for a child: hanging nearly to the knees.
	for _, side in { -1, 1 } do
		local tag = if side < 0 then "L" else "R"
		local shoulder = CFrame.new(side * 0.66, 0.52, 0)
		local upper = piece(
			m,
			"UpperArm" .. tag,
			Vector3.new(0.26, 1.15, 0.26),
			torso.CFrame * shoulder * CFrame.new(0, -0.55, 0),
			cloth,
			Enum.Material.Fabric
		)
		motor("Shoulder" .. tag, torso, upper, shoulder, CFrame.new(0, 0.55, 0))
		local lower =
			piece(m, "LowerArm" .. tag, Vector3.new(0.2, 1.1, 0.2), upper.CFrame * CFrame.new(0, -1.1, 0), SKIN)
		motor("Elbow" .. tag, upper, lower, CFrame.new(0, -0.55, 0), CFrame.new(0, 0.55, 0))
		local hand =
			piece(m, "Hand" .. tag, Vector3.new(0.26, 0.42, 0.14), lower.CFrame * CFrame.new(0, -0.68, 0), SKIN_DARK)
		weld(lower, hand)
		-- Legs.
		local hipCf = CFrame.new(side * 0.27, -0.66, 0)
		local thigh = piece(
			m,
			"Thigh" .. tag,
			Vector3.new(0.36, 0.78, 0.36),
			torso.CFrame * hipCf * CFrame.new(0, -0.38, 0),
			Color3.fromRGB(46, 44, 50),
			Enum.Material.Fabric
		)
		motor("Hip" .. tag, torso, thigh, hipCf, CFrame.new(0, 0.38, 0))
		local shin = piece(m, "Shin" .. tag, Vector3.new(0.28, 0.8, 0.28), thigh.CFrame * CFrame.new(0, -0.78, 0), SKIN)
		motor("Knee" .. tag, thigh, shin, CFrame.new(0, -0.38, 0), CFrame.new(0, 0.4, 0))
		local shoe = piece(
			m,
			"Shoe" .. tag,
			Vector3.new(0.34, 0.22, 0.56),
			shin.CFrame * CFrame.new(0, -0.44, -0.08),
			Color3.fromRGB(30, 26, 24)
		)
		weld(shin, shoe)
	end

	local hum = Instance.new("Humanoid")
	hum.HipHeight = HIP
	hum.MaxHealth = 100
	hum.Health = 100
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

-- One kid standing at `cf` (feet on the ground): the GhostKid body once it's imported, else the
-- primitive one.
function Classmates.build(cf: CFrame): Model
	if EnemyRig.available(Classmates.BODY) then
		return EnemyRig.build(Classmates.BODY, cf)
	end
	return Classmates.buildPrimitive(cf)
end

-- Frozen while lit: any survivor shining their light on it from close enough, in line of sight.
local litParams = RaycastParams.new()
litParams.FilterType = Enum.RaycastFilterType.Exclude
litParams.IgnoreWater = true
local COS_CONE = math.cos(math.rad(23))

local function lookOf(player: Player, root: BasePart): Vector3
	local flat = root.CFrame.LookVector
	local pitch = player:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		local h = Vector3.new(flat.X, 0, flat.Z)
		h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
		return (h * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)).Unit
	end
	return flat
end

-- The first survivor found whose flashlight beam is on `model`: within `range`, inside the cone
-- (cosine `cosCone`, default the kids' ~23°), with a clear line from their head to `aimUp` studs
-- above the model's root. Returns (player, distance, head) or nil. (Night 1's other enemies use
-- it too: Enemies.luau.)
function Classmates.beamOn(model: Model, range: number, cosCone: number?, aimUp: number?): (Player?, number, BasePart?)
	local root = model.PrimaryPart
	if not root or not Game then
		return nil, math.huge, nil
	end
	local cone = cosCone or COS_CONE
	local aim = root.Position + Vector3.new(0, aimUp or 1, 0)
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
			local r = Game.Survivors.root(p)
			local c = p.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			if r and head then
				local to = aim - head.Position
				local dist = to.Magnitude
				-- (`range` is for the plain flashlight: the super flashlight reaches further.)
				if dist < range * Config.lightReach(p) and dist > 0.1 and lookOf(p, r):Dot(to.Unit) > cone then
					litParams.FilterDescendantsInstances = { c, model, workspace:FindFirstChild("Minions") :: Instance }
					if workspace:Raycast(head.Position, to, litParams) == nil then
						return p, dist, head
					end
				end
			end
		end
	end
	return nil, math.huge, nil
end

function Classmates.held(model: Model, _t: number): boolean
	if not model.PrimaryPart or not Game then
		return false
	end
	local frozen = Classmates.beamOn(model, Config.FlashlightRange * 0.55) ~= nil
	if model:GetAttribute("Frozen") ~= frozen then
		model:SetAttribute("Frozen", frozen)
	end
	return frozen
end

-- Spawn `n` kids around `cf` (each dropped onto whatever is below), once per round per `id`.
local dropParams = RaycastParams.new()
dropParams.FilterType = Enum.RaycastFilterType.Exclude
dropParams.IgnoreWater = true

function Classmates.spawn(id: string, cf: CFrame, n: number, spread: number?): { Model }
	local out = {}
	if not Game then
		return out
	end
	local s = spread or 3
	for k = 1, n do
		local a = (k / n) * math.pi * 2 + math.random() * 0.8
		local p = cf.Position + Vector3.new(math.cos(a) * s * math.random(), 0, math.sin(a) * s * math.random())
		local filter = { workspace:FindFirstChild("Minions") :: Instance }
		for _, pl in Game.Survivors.alivePlayers() do
			if pl.Character then
				table.insert(filter, pl.Character)
			end
		end
		dropParams.FilterDescendantsInstances = filter
		local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), dropParams)
		local ground = if hit then hit.Position else cf.Position
		local face = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local model = Game.Minions.spawnOnce(id .. k, Classmates.KIND, face)
		if model then
			table.insert(out, model)
		end
	end
	return out
end

-- How many to bring for an event, by how many people are playing.
function Classmates.count(base: number, perExtra: number?): number
	local n = 0
	for _, p in Game.Nights.participants() do
		if Game.Survivors.isAlive(p) then
			n += 1
		end
	end
	return base + math.floor(math.max(0, n - 1) * (perExtra or 0.5))
end

function Classmates.define(game_)
	Game = game_
	local d = Config.getDifficulty("Night1")
	Game.Minions.define(Classmates.KIND, {
		build = Classmates.build,
		-- (The GhostKid body: idle / walk / run, a dead stop while lit. The primitive one: the client.)
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 3,
		speed = 16,
		wander = 3,
		sight = d.KidSight or 40,
		hearing = 0.6,
		reach = 3.4,
		damage = 12,
		biteCooldown = 1.3,
		knock = 0.2,
		stagger = 0.45,
		poise = 0.8, -- (a beam still stops them dead: one shines, one swings)
		knockName = "child",
		shriek = 70, -- (the teacher hears it; so do the grinners in the woods and the hall creep)
		drops = { coins = { 0.35, 1, 3 }, ammo = { 0.08, 2, 2 } }, -- (pocket money, now and then)
		leash = 120,
		voice = 0.82, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N1KidAlert", Bite = "N1KidBite", Hit = "N1KidHit", Die = "N1KidDie" },
		killTitle = "YOU'RE IT",
		killText = "They just wanted someone new to play with.",
		feedText = "was dragged into the kids' game",
		agent = { AgentRadius = 1.1, AgentHeight = 4, AgentCanJump = false },
		hold = Classmates.held,
	})
end

return Classmates
