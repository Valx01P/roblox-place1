-- ModuleScript → Server.Nights.Night3.Husks
-- The Choir's husks: what the Unlit left of the cultists who called it up. Small things that
-- crawl on all fours in their rotten robes, mouths sealed with wax, a candle stub still burning
-- on their backs, humming the hymn that summoned it. You see the little flames coming before
-- you see them.
--
-- Unlike the Unlit they can be fought: two bat hits (Game.Minions). They don't care about the
-- candle circles or the salt. They bite, and when one spots you it shrieks, and IT hears that.
-- Not always straight at you, though: one may crawl round to come at you from behind, or scuttle
-- off into the dark (Night3/Tactics).
-- Spawned as nests and as ambushes the objectives set off (see Objectives).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Tactics = require(script.Parent.Tactics)

local Husks = {}

local Game

local ROBE = Color3.fromRGB(46, 30, 28)
local ROBE_DARK = Color3.fromRGB(30, 20, 20)
local WAX = Color3.fromRGB(214, 200, 168)
local SKIN = Color3.fromRGB(150, 136, 118)

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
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

local function motor(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame?)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = c0
	m.C1 = c1 or CFrame.new()
	m.Parent = p0
	return m
end

-- One husk, standing (crawling) at `cf` on the ground.
function Husks.build(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Husk"
	local HIP = 1.1
	local base = cf * CFrame.new(0, HIP + 0.8, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.8, 1.6, 2.6)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m
	-- Hunched robed body, low to the ground.
	local torso =
		piece(m, "Torso", Vector3.new(1.5, 1.2, 2.3), base * CFrame.new(0, 0.2, 0), ROBE, Enum.Material.Fabric)
	motor("Torso", root, torso, CFrame.new(0, 0.2, 0))
	local hump = piece(
		m,
		"Hump",
		Vector3.new(1.6, 1, 1.4),
		torso.CFrame * CFrame.new(0, 0.55, 0.35),
		ROBE_DARK,
		Enum.Material.Fabric
	)
	hump.Shape = Enum.PartType.Ball
	hump.Size = Vector3.new(1.7, 1.2, 1.7)
	weld(torso, hump)
	-- Tatters dragging off the back and sides.
	for i, off in { { -0.6, 0.9, 0.2 }, { 0.6, 0.9, -0.15 }, { 0, 1.25, 0.1 } } do
		local t = piece(
			m,
			"Tatter" .. i,
			Vector3.new(0.7, 0.06, 1.2),
			torso.CFrame * CFrame.new(off[1], -0.4, off[2]) * CFrame.Angles(0.5, 0, off[3]),
			ROBE_DARK,
			Enum.Material.Fabric
		)
		weld(torso, t)
	end
	-- Head: a hood with a pale wax face, the mouth sealed over, two holes for eyes.
	local head = piece(
		m,
		"Head",
		Vector3.new(0.95, 0.95, 0.95),
		torso.CFrame * CFrame.new(0, 0.35, -1.45),
		WAX,
		Enum.Material.Plastic
	)
	head.Shape = Enum.PartType.Ball
	motor("Head", torso, head, CFrame.new(0, 0.35, -1.25), CFrame.new(0, 0, 0.2))
	local hood = piece(
		m,
		"Hood",
		Vector3.new(1.25, 1.15, 1.2),
		head.CFrame * CFrame.new(0, 0.12, 0.18),
		ROBE_DARK,
		Enum.Material.Fabric
	)
	hood.Shape = Enum.PartType.Ball
	weld(head, hood)
	for _, x in { -0.19, 0.19 } do
		local eye = piece(
			m,
			"Eye",
			Vector3.new(0.17, 0.2, 0.08),
			head.CFrame * CFrame.new(x, 0.08, -0.45),
			Color3.new(0, 0, 0),
			Enum.Material.SmoothPlastic
		)
		weld(head, eye)
	end
	-- The wax seal over the mouth, with drips.
	local seal = piece(
		m,
		"Seal",
		Vector3.new(0.5, 0.3, 0.2),
		head.CFrame * CFrame.new(0, -0.22, -0.42),
		Color3.fromRGB(236, 224, 190),
		Enum.Material.Glass
	)
	weld(head, seal)
	for i, x in { -0.12, 0.08 } do
		local drip = piece(
			m,
			"Drip" .. i,
			Vector3.new(0.08, 0.26 + i * 0.08, 0.08),
			head.CFrame * CFrame.new(x, -0.42, -0.4),
			Color3.fromRGB(236, 224, 190),
			Enum.Material.Glass
		)
		weld(head, drip)
	end
	-- Long bony arms and legs, crawling on all fours.
	local function limb(name: string, at: CFrame, len: number)
		local l = piece(m, name, Vector3.new(0.26, len, 0.26), torso.CFrame * at, SKIN, Enum.Material.SmoothPlastic)
		motor(name, torso, l, at * CFrame.new(0, 0, 0), CFrame.new(0, len / 2 - 0.1, 0))
		local hand = piece(
			m,
			name .. "End",
			Vector3.new(0.4, 0.14, 0.5),
			l.CFrame * CFrame.new(0, -len / 2, -0.1),
			SKIN,
			Enum.Material.SmoothPlastic
		)
		weld(l, hand)
		return l
	end
	-- (Joint frames: shoulders/hips; the limb hangs down and a little out from them.)
	limb("ArmL", CFrame.new(-0.7, -0.2, -0.85) * CFrame.Angles(0.35, 0, -0.25), 1.9)
	limb("ArmR", CFrame.new(0.7, -0.2, -0.85) * CFrame.Angles(0.35, 0, 0.25), 1.9)
	limb("LegL", CFrame.new(-0.6, -0.3, 0.9) * CFrame.Angles(-0.3, 0, -0.2), 1.6)
	limb("LegR", CFrame.new(0.6, -0.3, 0.9) * CFrame.Angles(-0.3, 0, 0.2), 1.6)
	-- The candle stub on its back, still burning.
	local candle = piece(
		m,
		"Candle",
		Vector3.new(0.3, 0.55, 0.3),
		torso.CFrame * CFrame.new(0.25, 1.25, 0.45),
		Color3.fromRGB(222, 210, 180),
		Enum.Material.SmoothPlastic
	)
	weld(torso, candle)
	local flame = piece(
		m,
		"Flame",
		Vector3.new(0.14, 0.26, 0.14),
		candle.CFrame * CFrame.new(0, 0.4, 0),
		Color3.fromRGB(255, 170, 80),
		Enum.Material.Neon
	)
	weld(candle, flame)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 150, 80)
	light.Range = 7
	light.Brightness = 0.7
	light.Shadows = false
	light.Parent = flame
	light:SetAttribute("Flicker", 0.35)
	CollectionService:AddTag(light, "FlameLight")

	local hum = Instance.new("Humanoid")
	hum.HipHeight = HIP
	hum.MaxHealth = 100
	hum.Health = 100
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

function Husks.define(game_)
	Game = game_
	local agent = { AgentRadius = 1.2, AgentHeight = 3, AgentCanJump = false }
	-- When one spots you it may crawl round behind you instead, or scuttle off (Night3/Tactics).
	Game.Minions.define(
		"Husk",
		Tactics.wrap(Game, {
			build = Husks.build,
			health = 2, -- (Night3/Objectives' hint says two hits)
			speed = 14.5,
			wander = 3.5,
			sight = 34,
			hearing = 0.6,
			reach = 3.4,
			damage = 15,
			biteCooldown = 1.2,
			knock = 0.22,
			stagger = 0.45,
			poise = 0.9,
			knockName = "husk",
			shriek = 70,
			drops = { coins = { 0.3, 1, 3 }, ammo = { 0.06, 2, 2 } }, -- (whatever was in their pockets)
			leash = 85,
			voice = 0.84, -- (deep: Minions plays its sounds lower)
			sounds = { Alert = "N3HuskShriek", Bite = "N3HuskBite", Hit = "N3HuskHit", Die = "N3HuskDie" },
			killTitle = "THE CHOIR TOOK YOU",
			killText = "They hummed over you until you stopped moving.",
			feedText = "was dragged down by the husks",
			agent = agent,
			inspect = {
				"Dry as paper inside. Something wore it like a coat.",
				"The wax over its mouth is still soft. The candle on its back hasn't gone out.",
				"A Choir robe, rotted through. It was one of them, once.",
			},
		}, {
			breakSpeed = 12,
			circleSpeed = 14,
			creepSpeed = 8,
			creepCatch = 12.5,
			fleeSpeed = 16,
			agent = agent,
		})
	)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- Spawn `n` husks around `points` (world positions; each is snapped down onto the ground). With
-- an `id`, each one appears only once a round (Minions.spawnOnce): a dead husk stays dead.
function Husks.spawn(points: { Vector3 }, n: number, spread: number?, id: string?): { Model }
	local out = {}
	if #points == 0 then
		return out
	end
	local ignore = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	groundParams.FilterDescendantsInstances = ignore
	for i = 1, n do
		local base = points[(i - 1) % #points + 1]
		local s = spread or 2.5
		local at = base + Vector3.new((math.random() - 0.5) * 2 * s, 0, (math.random() - 0.5) * 2 * s)
		local hit = workspace:Raycast(at + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), groundParams)
		local ground = if hit then hit.Position else at
		local cf = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local model = if id then Game.Minions.spawnOnce(id .. ":" .. i, "Husk", cf) else Game.Minions.spawn("Husk", cf)
		if model then
			table.insert(out, model)
		end
	end
	return out
end

-- How many for a group of this size (it must still be fair alone).
function Husks.scale(base: number): number
	local alive = #Game.Survivors.alivePlayers()
	if alive <= 1 then
		return math.max(1, base - 1)
	end
	return base + (if alive >= 4 then 1 else 0)
end

return Husks
