-- ModuleScript → Server.Nights.Night2.Blindlings
-- The blindlings: small pale things bred down here in the dark. Six long legs, a body like a
-- skinned salamander, a smooth head where the eyes have grown over, and a mouth that splits
-- open sideways. They can barely see (they notice you only up close) but they hear everything:
-- prying, levering, wading, the cart going over, the blast. When one finds you it shrieks: the
-- teacher hears that, and the two nearest lost miners come to look (Miners' answersShriek).
--
-- Unlike the teacher they can be fought: two bat hits (Game.Minions). Spawned as nests in
-- two Warrens dead ends, and released by the noisy jobs (Objectives): sealed in the foreman's
-- office, nesting under the ore cart, and swarming the main shaft after the blast. The client
-- animates them (client/Nights/Night2/Blindlings).
-- Finding you, one mostly comes straight in, shrieking; now and then it skitters off down the
-- drift instead, silent (Tactics), and a gunshot it lives through may send it scuttling too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Props = require(script.Parent.Props)
local Tactics = require(script.Parent.Tactics)

local Blindlings = {}
Blindlings.onDeath = nil :: ((Model, Player?) -> ())?

local Game

local KIND = "Blindling"
local SKIN = Color3.fromRGB(204, 196, 184)
local SKIN_DARK = Color3.fromRGB(150, 140, 128)
local GUM = Color3.fromRGB(92, 36, 38)
local TOOTH = Color3.fromRGB(224, 216, 194)
local HIP = 0.85
-- Its move on finding you (Tactics): no stalking, just in at you or away.
local TACTICS = {
	weights = {
		close = { charge = 0.85, flee = 0.15 },
		near = { charge = 0.8, flee = 0.2 },
		far = { charge = 0.7, flee = 0.3 },
	},
	closeAt = 6,
	nearAt = 11,
	shotFlee = 0.2,
	flee = { time = 5, dist = 26, speed = 17, forget = 18, gone = 60 },
}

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
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function egg(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = piece(model, name, size, cf, color, mat)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

local function motor(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame?): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = c0
	m.C1 = c1 or CFrame.new()
	m.Parent = p0
	return m
end

-- One blindling, crouched at `cf` on the ground. Joints the client animates:
--   Body (root→body), Neck, JawL/JawR, Tail1/Tail2, Hip<side><i> and Knee<side><i>
--   (side L/R, i 1..3 front to back).
function Blindlings.build(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = KIND
	local base = cf * CFrame.new(0, HIP + 0.45, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.3, 0.9, 2.2)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m

	-- A long low body, slick and pale, ribs showing through.
	local body =
		egg(m, "Body", Vector3.new(1.15, 0.7, 2.1), base * CFrame.new(0, 0.1, 0), SKIN, Enum.Material.SmoothPlastic)
	body.Reflectance = 0.06
	motor("Body", root, body, CFrame.new(0, 0.1, 0))
	for i = 1, 4 do
		local rib = egg(
			m,
			"Rib" .. i,
			Vector3.new(1.17, 0.12, 0.16),
			body.CFrame * CFrame.new(0, 0.04, -0.5 + i * 0.26) * CFrame.Angles(0.15, 0, 0),
			SKIN_DARK
		)
		weld(body, rib)
	end
	-- Translucent spines down the back.
	for i = 1, 5 do
		local spine = piece(
			m,
			"Spine" .. i,
			Vector3.new(0.06, 0.32 - math.abs(i - 3) * 0.06, 0.22),
			body.CFrame * CFrame.new(0, 0.38, -0.7 + i * 0.28) * CFrame.Angles(-0.5, 0, 0),
			Color3.fromRGB(226, 220, 210),
			Enum.Material.Glass
		)
		spine.Transparency = 0.25
		weld(body, spine)
	end
	-- A thin rat's tail in two pieces.
	local tail1 = piece(m, "Tail1", Vector3.new(0.16, 0.14, 1.1), body.CFrame * CFrame.new(0, 0.02, 1.5), SKIN_DARK)
	motor("Tail1", body, tail1, CFrame.new(0, 0.02, 0.95), CFrame.new(0, 0, -0.55))
	local tail2 = piece(m, "Tail2", Vector3.new(0.09, 0.08, 1.1), tail1.CFrame * CFrame.new(0, 0, 1.05), SKIN_DARK)
	motor("Tail2", tail1, tail2, CFrame.new(0, 0, 0.55), CFrame.new(0, 0, -0.55))

	-- The head: smooth where the eyes should be, two shallow dents, a mouth that splits sideways.
	local head = egg(m, "Head", Vector3.new(0.78, 0.5, 0.95), body.CFrame * CFrame.new(0, 0.05, -1.35), SKIN)
	motor("Neck", body, head, CFrame.new(0, 0.05, -0.95), CFrame.new(0, 0, 0.4))
	for _, x in { -0.2, 0.2 } do
		local dent = egg(
			m,
			"Dent",
			Vector3.new(0.2, 0.12, 0.24),
			head.CFrame * CFrame.new(x, 0.17, -0.18),
			Color3.fromRGB(176, 166, 154)
		)
		weld(head, dent)
	end
	local maw = egg(m, "Maw", Vector3.new(0.34, 0.3, 0.42), head.CFrame * CFrame.new(0, -0.04, -0.34), GUM)
	weld(head, maw)
	for _, side in { -1, 1 } do
		local jaw = piece(
			m,
			if side < 0 then "JawL" else "JawR",
			Vector3.new(0.1, 0.3, 0.62),
			head.CFrame * CFrame.new(side * 0.2, -0.06, -0.42),
			SKIN_DARK
		)
		motor(
			if side < 0 then "JawL" else "JawR",
			head,
			jaw,
			CFrame.new(side * 0.2, -0.06, -0.14),
			CFrame.new(0, 0, 0.28)
		)
		for t = 1, 4 do
			local tooth = piece(
				m,
				"Tooth",
				Vector3.new(0.06, 0.09, 0.05),
				jaw.CFrame * CFrame.new(-side * 0.06, -0.06 + (t % 2) * 0.1, -0.24 + t * 0.1),
				TOOTH
			)
			weld(jaw, tooth)
		end
	end

	-- Six long legs: up and out from the body, then a sharp knee down to the ground.
	local L1, L2 = 1.0, 2.1
	for _, side in { -1, 1 } do
		for i = 1, 3 do
			local z = (i - 2) * 0.62
			local out = Vector3.new(side, 0, (i - 2) * 0.55).Unit
			local dir = out * math.cos(0.55) + Vector3.yAxis * math.sin(0.55)
			local up = (Vector3.yAxis - dir * dir:Dot(Vector3.yAxis)).Unit
			local hipCf = CFrame.fromMatrix(Vector3.new(side * 0.45, 0.02, z), dir, up)
			local tag = (if side < 0 then "L" else "R") .. i
			local upper = piece(
				m,
				"Upper" .. tag,
				Vector3.new(L1, 0.13, 0.13),
				body.CFrame * hipCf * CFrame.new(L1 / 2, 0, 0),
				SKIN
			)
			motor("Hip" .. tag, body, upper, hipCf, CFrame.new(-L1 / 2, 0, 0))
			local kneeCf = CFrame.new(L1 / 2, 0, 0) * CFrame.Angles(0, 0, -1.76)
			local lower = piece(
				m,
				"Lower" .. tag,
				Vector3.new(L2, 0.09, 0.09),
				upper.CFrame * kneeCf * CFrame.new(L2 / 2, 0, 0),
				SKIN_DARK
			)
			motor("Knee" .. tag, upper, lower, kneeCf, CFrame.new(-L2 / 2, 0, 0))
			local knuckle =
				egg(m, "Knuckle", Vector3.new(0.2, 0.2, 0.2), upper.CFrame * CFrame.new(L1 / 2, 0, 0), SKIN_DARK)
			weld(upper, knuckle)
		end
	end

	local hum = Instance.new("Humanoid")
	hum.HipHeight = HIP
	hum.MaxHealth = 100
	hum.Health = 100
	-- Six legs, no hands: they swarm the shaft's foot but never climb its ladder (or anything).
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
	hum.Parent = m
	m.PrimaryPart = root
	return m
end

-- Minions has just stood a held one still: once its tick is done, walk it toward `goal` instead
-- (straight: Tactics picks a goal down the open way).
local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

function Blindlings.define(game_)
	Game = game_
	Tactics.init(game_)
	local opts: any = table.clone(TACTICS)
	opts.walk = function(model: Model, goal: Vector3, speed: number)
		steer(model, goal, speed)
	end
	opts.cue = function(root: BasePart)
		-- (its joints popping as it scuttles off)
		Net.Event:FireAllClients("Sfx", "N2Click", root, { Volume = 0.6, PlaybackSpeed = 0.9 + math.random() * 0.2 })
	end
	local tactics = Tactics.new(opts)
	local def: { [string]: any }
	def = {
		build = Blindlings.build,
		health = 2, -- (Night2/Objectives' hint says two hits)
		speed = 15,
		wander = 3,
		sight = 13, -- nearly blind: they find you up close...
		stealthSight = false, -- (...light or dark, whichever way they face)
		hearing = 0.95, -- ...or by the noise you make
		reach = 3.3,
		damage = 11,
		biteCooldown = 1.2,
		knock = 0.15,
		knockName = "blind thing",
		shriek = 75,
		drops = { coins = { 0.3, 1, 2 }, ammo = { 0.06, 2, 2 } }, -- (what they picked off the dead)
		leash = 80,
		voice = 0.86, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N2BlindShriek", Bite = "N2BlindBite", Hit = "N2BlindHit", Die = "N2BlindDie" },
		killTitle = "PICKED CLEAN",
		killText = "They couldn't see you. They didn't need to.",
		feedText = "was picked clean by the blindlings",
		agent = { AgentRadius = 1.1, AgentHeight = 2.6, AgentCanJump = false, Costs = { Water = 3 } },
		onSpot = tactics.spot, -- (mostly straight in; now and then it's off)
		onHurt = tactics.hurt,
		hold = tactics.step, -- (only while it's scuttling off: else Minions has it)
		inspect = {
			"Pale as a grub. It's never seen daylight.",
			"No eyes at all. It hunted by sound.",
			"Six legs, and every one of them still twitching.",
		},
		onDeath = function(model: Model, killer: Player?)
			tactics.clear(model)
			if Blindlings.onDeath then
				Blindlings.onDeath(model, killer)
			end
		end,
	}
	Game.Minions.define(KIND, def)
end

-- Spawn `n` blindlings around `points` (each snapped down onto the rock), facing anywhere.
-- `n` blindlings around `points`. With `id` each one appears once per round (Minions.spawnOnce
-- with id .. k), so an event that fires twice never brings a second batch.
function Blindlings.spawn(points: { Vector3 }, n: number, spread: number?, id: string?): { Model }
	local out = {}
	if #points == 0 or not Game then
		return out
	end
	for k = 1, n do
		local p = points[(k - 1) % #points + 1]
		local s = spread or 3
		local at = p + Vector3.new((math.random() * 2 - 1) * s, 0, (math.random() * 2 - 1) * s)
		local ground = Props.floor(at, 4) or p
		local cf = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local model = if id then Game.Minions.spawnOnce(id .. k, KIND, cf) else Game.Minions.spawn(KIND, cf)
		if model then
			table.insert(out, model)
		end
	end
	return out
end

return Blindlings
