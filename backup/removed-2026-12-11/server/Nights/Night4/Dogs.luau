-- ModuleScript → Server.Nights.Night4.Dogs
-- What else lives out here (Game.Minions — the ones you CAN fight: a rat in one bat hit, a dog in four):
--   CampDog  half-wild guard dogs gone feral since the camp closed: mangy, rib-thin, a rope
--            collar or a length of chain still on. Guards: each keeps to its patch, goes for
--            whoever walks right up to it in plain view, and stares, growling, at anyone standing
--            about in its sight before it comes (Minions' stalk, never trailing). When one comes
--            it barks: in the camp the killer hears that from a long way off; out at the gas
--            station it carries to the woods (Night4/Attention). Get far enough ahead and out of
--            its sight a moment and it gives up on you (`shake`; your running doesn't call it
--            straight back). Pairs at the burnt gas station and the maintenance yard, two in the
--            kennel run behind the director's house.
--   (The woods dogs, Night4/Pack, are the same body run wild: Attention's.)
--   Rat      the boathouse is full of them: fast, small, a nip each, a swarm together. The real
--            rat body (EnemyRig "Rat": ServerStorage.CreatorStore.Enemies.Rat, animated by
--            client/EnemyFX) once it's imported; until then the part-built one below.
-- Each appears once a round (Minions.spawnOnce) and stays dead.
--
-- Rigs (client/Nights/Night4/Fauna animates the part-built ones by MinionState):
--   CampDog: HumanoidRootPart ─Root→ Body; Body ─Neck→ Head ─Jaw→ Jaw; Body ─Tail→ Tail;
--            Body ─FrontLeftHip/FrontRightHip/BackLeftHip/BackRightHip→ FrontLeftLeg/... (legs
--            hang straight down from the hip pivot); facing −Z. AnimRig = "CampDog".
--   Rat:     HumanoidRootPart ─Root→ Body; Body ─Tail→ Tail. AnimRig = "CampRat" (not "Rat":
--            that's EnemyRig's body, which client/EnemyFX animates).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Tactics = require(script.Parent.Tactics)

local Dogs = {}

local Game
local guardTactics: any = nil -- (a guard dog's charge / flank / bolt: made in define)

-- A guard dog's own sounds while it slips round you or bolts (it has no `warn` cues).
local GUARD_CUES: { [string]: { string } } = {
	rustle = { "StalkRustle1", "StalkRustle2", "LeafStep" },
	step = { "StalkStep1", "StalkStep2", "StalkStep3" },
	brush = { "N4Growl" },
	run = { "StalkCrash1", "StalkCrash2" },
}
local function guardCue(root: BasePart, kind: string, volume: number?)
	local list = GUARD_CUES[kind] or GUARD_CUES.rustle
	Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], root, {
		Volume = 0.8 * (volume or 1),
		PlaybackSpeed = 0.9 + math.random() * 0.12,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 10,
		RollOffMaxDistance = 80,
	})
end

local FUR = {
	Color3.fromRGB(74, 62, 50),
	Color3.fromRGB(58, 52, 46),
	Color3.fromRGB(96, 80, 60),
	Color3.fromRGB(44, 40, 38),
}

local function piece(model: Model, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.Fabric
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

local function motor(name: string, p0: BasePart, p1: BasePart, jointWorld: CFrame)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = p0.CFrame:ToObjectSpace(jointWorld)
	m.C1 = p1.CFrame:ToObjectSpace(jointWorld)
	m.Parent = p0
	return m
end

local function humanoid(m: Model, hip: number, root: BasePart)
	local h = Instance.new("Humanoid")
	h.HipHeight = hip
	h.MaxHealth = 100
	h.Health = 100
	h.Parent = m
	m.PrimaryPart = root
end

local rngDog = Random.new(77)

-- A feral dog standing at `cf` (ground level), facing cf's -Z.
function Dogs.buildDog(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "CampDog"
	local fur = FUR[rngDog:NextInteger(1, #FUR)]
	local dark = fur:Lerp(Color3.new(0, 0, 0), 0.35)
	local HIP = 1.2
	local base = cf * CFrame.new(0, HIP + 0.9, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.4, 1.8, 3.2)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m
	local function W(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	-- Body: a lean barrel, chest deeper than the tucked-up belly, ribs showing.
	local body = piece(m, "Body", Vector3.new(1.15, 1.15, 2.6), W(0, 0.5, 0), fur)
	motor("Root", root, body, W(0, 0.5, 0))
	weld(body, piece(m, "Chest", Vector3.new(1.25, 1.35, 1.1), W(0, 0.45, -0.85), fur))
	weld(body, piece(m, "Haunch", Vector3.new(1.2, 1.05, 0.9), W(0, 0.55, 0.95), dark))
	for i = 0, 2 do
		weld(body, piece(m, "Rib", Vector3.new(1.18, 0.07, 0.12), W(0, 0.2 + i * 0.16, -0.25 + i * 0.22), dark))
	end
	-- Ruff of matted fur and a frayed rope collar.
	weld(body, piece(m, "Ruff", Vector3.new(1.3, 1.0, 0.6), W(0, 0.85, -1.3), dark))
	weld(body, piece(m, "Collar", Vector3.new(0.95, 0.95, 0.2), W(0, 1.0, -1.5), Color3.fromRGB(120, 96, 60)))
	-- Head: long muzzle, pricked ears, eyes that catch the light.
	local head = piece(m, "Head", Vector3.new(0.85, 0.8, 0.9), W(0, 1.25, -1.85), fur)
	motor("Neck", body, head, W(0, 1.0, -1.45))
	weld(head, piece(m, "Muzzle", Vector3.new(0.5, 0.42, 0.75), W(0, 1.1, -2.5), fur))
	weld(
		head,
		piece(
			m,
			"Nose",
			Vector3.new(0.22, 0.18, 0.12),
			W(0, 1.24, -2.88),
			Color3.fromRGB(20, 18, 18),
			Enum.Material.SmoothPlastic
		)
	)
	for _, s in { -1, 1 } do
		local ear = piece(
			m,
			"Ear",
			Vector3.new(0.2, 0.42, 0.14),
			W(s * 0.28, 1.78, -1.75) * CFrame.Angles(0, 0, math.rad(s * -14)),
			dark
		)
		weld(head, ear)
		local eye = piece(
			m,
			"Eye",
			Vector3.new(0.1, 0.1, 0.06),
			W(s * 0.26, 1.38, -2.27),
			Color3.fromRGB(230, 196, 90),
			Enum.Material.Neon
		)
		eye.CastShadow = false
		weld(head, eye)
	end
	local jaw = piece(m, "Jaw", Vector3.new(0.44, 0.18, 0.7), W(0, 0.86, -2.45), dark)
	motor("Jaw", head, jaw, W(0, 0.94, -2.1))
	for _, s in { -1, 1 } do
		weld(
			jaw,
			piece(
				m,
				"Fang",
				Vector3.new(0.06, 0.16, 0.06),
				W(s * 0.15, 1.0, -2.75),
				Color3.fromRGB(220, 212, 190),
				Enum.Material.SmoothPlastic
			)
		)
	end
	-- Tail: low, ragged.
	local tail =
		piece(m, "Tail", Vector3.new(0.22, 0.22, 1.3), W(0, 0.75, 1.95) * CFrame.Angles(math.rad(35), 0, 0), dark)
	motor("Tail", body, tail, W(0, 0.95, 1.4))
	-- Legs hang straight down from each hip pivot (y 0.3 → ground at -0.9 - HIP + ...).
	local legLen = HIP + 0.9 + 0.3 - 0.05
	for _, spec in
		{
			{ "FrontLeft", -0.4, -1.0 },
			{ "FrontRight", 0.4, -1.0 },
			{ "BackLeft", -0.4, 1.0 },
			{ "BackRight", 0.4, 1.0 },
		}
	do
		local pivot = W(spec[2], 0.3, spec[3])
		local leg =
			piece(m, spec[1] .. "Leg", Vector3.new(0.3, legLen, 0.32), pivot * CFrame.new(0, -legLen / 2, 0), fur)
		motor(spec[1] .. "Hip", body, leg, pivot)
		weld(leg, piece(m, "Paw", Vector3.new(0.36, 0.18, 0.46), pivot * CFrame.new(0, -legLen + 0.09, -0.08), dark))
	end
	humanoid(m, HIP, root)
	m:SetAttribute("AnimRig", "CampDog")
	return m
end

-- A boathouse rat.
function Dogs.buildRat(cf: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "Rat"
	local HIP = 0.35
	local base = cf * CFrame.new(0, HIP + 0.3, 0)
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(0.8, 0.6, 1.4)
	root.CFrame = base
	root.Transparency = 1
	root.CanCollide = true
	root.CanQuery = true
	root.CastShadow = false
	root.Parent = m
	local fur = Color3.fromRGB(64, 56, 50)
	local body = piece(m, "Body", Vector3.new(0.62, 0.5, 1.1), base * CFrame.new(0, 0, 0), fur)
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(0.65, 0.55, 1.15)
	motor("Root", root, body, base)
	local head = piece(m, "Head", Vector3.new(0.38, 0.34, 0.5), base * CFrame.new(0, 0.02, -0.68), fur)
	weld(body, head)
	weld(
		body,
		piece(
			m,
			"Nose",
			Vector3.new(0.12, 0.1, 0.1),
			base * CFrame.new(0, 0, -0.95),
			Color3.fromRGB(170, 120, 120),
			Enum.Material.SmoothPlastic
		)
	)
	for _, s in { -1, 1 } do
		weld(
			body,
			piece(
				m,
				"Ear",
				Vector3.new(0.16, 0.16, 0.05),
				base * CFrame.new(s * 0.16, 0.2, -0.55),
				Color3.fromRGB(150, 110, 108)
			)
		)
		local eye = piece(
			m,
			"Eye",
			Vector3.new(0.06, 0.06, 0.04),
			base * CFrame.new(s * 0.12, 0.08, -0.85),
			Color3.fromRGB(200, 40, 30),
			Enum.Material.Neon
		)
		eye.CastShadow = false
		weld(body, eye)
	end
	local tail = piece(
		m,
		"Tail",
		Vector3.new(0.08, 0.08, 1.3),
		base * CFrame.new(0, -0.08, 1.15),
		Color3.fromRGB(160, 120, 116),
		Enum.Material.SmoothPlastic
	)
	motor("Tail", body, tail, base * CFrame.new(0, -0.08, 0.5))
	humanoid(m, HIP, root)
	m:SetAttribute("AnimRig", "CampRat")
	return m
end

-- The rat Minions builds: the real body when it's been imported, else the part-built one.
function Dogs.ratBody(cf: CFrame): Model
	if EnemyRig.available("Rat") then
		return EnemyRig.build("Rat", cf)
	end
	return Dogs.buildRat(cf)
end

function Dogs.define(game_)
	Game = game_
	-- A guard mostly comes straight for you; now and then it slips round behind you instead, or
	-- yelps and bolts (and comes back to its patch later). A bullet may send it off too.
	guardTactics = Tactics.new(Game, {
		weights = {
			close = { charge = 0.8, flank = 0.05, flee = 0.15 },
			near = { charge = 0.6, flank = 0.2, flee = 0.2 },
			far = { charge = 0.35, flank = 0.35, flee = 0.3 },
		},
		flank = {
			breakDist = 28,
			breakSpeed = 14,
			radius = 22,
			circleSpeed = 16,
			creepSpeed = 8,
			creepCatch = 13,
			maxTime = 30,
		},
		flee = { dist = 40, speed = 19, time = 6, gone = 34, forget = 14 },
		cue = guardCue,
	})
	Game.Minions.define("CampDog", {
		build = Dogs.buildDog,
		health = 4,
		speed = 19,
		wander = 4,
		sight = 46,
		stealthSight = false, -- (a guard dog goes by its nose: crouching in the dark doesn't fool it)
		hearing = 0.9,
		reach = 3.6,
		damage = 16,
		biteCooldown = 1.1,
		knock = 0.25,
		knockName = "dog",
		shriek = 220, -- the barking carries: he comes (on his ground)
		leash = 120,
		-- (no `drops`: a dog has nothing on it)
		voice = 0.9, -- (a shade lower than life)
		sounds = { Alert = "N4Bark", Bite = "N4DogBite", Hit = "N4DogYelp", Die = "N4DogYelp" },
		-- A guard, not a tracker: it never trails anyone (`when`), so it waits about its patch, goes
		-- for whoever comes right up to it in plain view (`spot`) and stares at anyone standing about
		-- in its sight (`exposed`) before it comes. The stalk is what lets you get away from it:
		-- far enough ahead and out of its sight a moment and it gives up on you and goes home.
		stalk = {
			when = function(): boolean
				return false
			end,
			spot = 40,
			exposed = 4,
			persist = 3,
			shake = 30,
			shakeTime = 1.5,
			giveUp = 25,
			perTarget = 2,
			light = 0, -- (a torch doesn't drive a guard dog off)
			leash = 130,
		},
		killTitle = "THE DOGS GOT YOU",
		killText = "They were somebody's dogs once.",
		feedText = "was dragged down by the camp dogs",
		agent = { AgentRadius = 1.2, AgentHeight = 3.5, AgentCanJump = false },
		onSpot = guardTactics.onSpot, -- (charge, slip round behind you, or bolt)
		onHurt = guardTactics.onHurt, -- (a bullet may send it bolting)
		hold = function(model: Model, t: number): boolean
			return guardTactics.step(model, t) == true
		end,
	})
	Game.Minions.define("Rat", {
		build = Dogs.ratBody,
		health = 1,
		speed = 15,
		wander = 3,
		sight = 22,
		hearing = 0.5,
		reach = 2.4,
		damage = 6,
		biteCooldown = 0.9,
		knock = 0,
		shriek = 30,
		leash = 45,
		-- (no `drops`: a rat has nothing on it)
		sounds = { Alert = "N4Rat", Bite = "N4Rat", Hit = "N4RatDie", Die = "N4RatDie" },
		killTitle = "THE RATS GOT YOU",
		killText = "The boathouse belongs to them now.",
		feedText = "was swarmed by boathouse rats",
		agent = { AgentRadius = 0.8, AgentHeight = 1.5, AgentCanJump = false },
	})
end

-- Debug (night tactic): what every camp dog does on spotting someone from now on.
function Dogs.forceTactic(name: any): string
	return if guardTactics then guardTactics.force(name) else "auto"
end

function Dogs.reset()
	if guardTactics then
		guardTactics.reset()
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

-- Spawn `n` of `kind` around world CFrame `at` (each snapped down onto whatever's below), once a
-- round per `id` (a dead one stays dead).
function Dogs.spawn(kind: string, at: CFrame, n: number, spread: number, id: string): { Model }
	local out = {}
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
		local a = (i / n) * math.pi * 2
		local p = at.Position + Vector3.new(math.cos(a) * spread, 0, math.sin(a) * spread)
		local hit = workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), groundParams)
		local ground = if hit then hit.Position else p
		local cf = CFrame.new(ground) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
		local model = Game.Minions.spawnOnce(id .. ":" .. i, kind, cf)
		if model then
			table.insert(out, model)
		end
	end
	return out
end

return Dogs
