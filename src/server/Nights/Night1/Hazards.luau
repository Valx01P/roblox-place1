-- ModuleScript → ServerScriptService.Server.Nights.Night1.Hazards
-- The night's environmental hazards: things that punish not paying attention. Every one works by
-- noise (the monster comes to see what it was) and none by luck: each is telegraphed, each has a
-- careful way past, and where they are (and how many, by mode) is re-rolled every round.
--   • BEAR TRAPS on the hunters' trails: steel jaws half under the leaves. They catch the
--     flashlight. Walk into one and it SNAPS shut on your ankle, loud: you're held until a friend
--     prises it open (one hold), or you work your foot out alone (several holds, each one rattling
--     the chain), and you limp for a while after. Crouched, your feet find it first; once anyone's
--     found a trap, anyone can spring it with a stick (loud, but the trail's safe after).
--   • CROWS picking at the trails near the landmarks, croaking now and then. Go near them upright
--     and the whole flock goes up screaming. Crouch past them slowly.
--   • TIN-CAN ALARM LINES strung across trails near the hunters' places, knee high. Walk into one
--     and it rattles for the whole wood. Jump it, or go round a post.
--   • BROKEN GLASS in the school (a smashed pane, a fallen light): it crunches underfoot, loud at
--     a walk and louder running. Crouched, you cross it quietly; or find the way round it.
-- Night1 (init.luau) calls build / reset / stop / onPlayerDied.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Build = require(script.Parent.Parent.Parent.Map.Build)

local Hazards = {}

local Game
local gs = Net.gameState()
local token = 0

-- How many of each, by mode.
local COUNTS = {
	Easy = { traps = 4, flocks = 3, lines = 2, glass = 3 },
	Medium = { traps = 6, flocks = 4, lines = 3, glass = 4 },
	Hard = { traps = 9, flocks = 5, lines = 3, glass = 6 },
}
-- Studs the monster hears each from (scaled by the mode's hearing).
local NOISE = {
	Snap = 220, -- a trap shutting on someone (and their yell)
	Spring = 110, -- springing a found trap with a stick
	Wrench = 55, -- working your own foot out: each heave rattles the chain
	Crows = 170,
	Cans = 140,
	GlassWalk = 40,
	GlassRun = 85,
}
local WRENCHES = 4 -- holds it takes to get your own foot out
local LIMP_TIME = 18
local SCHOOL_FLOOR = 0.6
local GLASS_SPOTS = {
	-- { x, z, half-width, half-depth, chance weight } on the school floor
	{ 0, -56, 3.2, 2.4, 3 }, -- the front doors' smashed pane: everyone comes in this way
	{ 0, -32, 3, 2.6, 1 },
	{ -108, 0, 3.6, 4.2, 1 }, -- corridor: fallen light tubes (room to edge round them)
	{ -84, 1, 3.4, 4.4, 1 },
	{ -46, -1, 3.6, 4.2, 1 },
	{ 36, 1, 3.2, 4.4, 1 },
	{ 88, 0, 3.6, 4.4, 1 },
	{ 112, 1, 3.2, 4, 1 },
	{ -100, 66, 3.4, 2.6, 1 }, -- classrooms / library / cafeteria / office: under broken windows
	{ -60, 66, 3.4, 2.6, 1 },
	{ 100, 66, 3.4, 2.6, 1 },
	{ 60, 66, 3.2, 2.4, 1 },
	{ 84, -66, 3.6, 2.6, 1 },
	{ 28, -66, 3, 2.4, 1 },
	{ -28, -66, 3, 2.4, 1 },
	{ -64, -30, 2.6, 2.4, 1 }, -- the restroom mirror
}
local RED = Color3.fromRGB(255, 90, 80)
local WARN = Color3.fromRGB(255, 200, 140)

type Trap = {
	model: Model,
	pos: Vector3,
	jaws: { { part: BasePart, open: CFrame, shut: CFrame } },
	prompt: ProximityPrompt,
	state: string, -- "Set" | "Shut" (on someone) | "Sprung"
	victim: Player?,
	wrenches: number,
	felt: { [Player]: boolean },
}
type Line = { model: Model, a: Vector3, b: Vector3, cans: { BasePart }, string: BasePart, state: string }
type Flock = { pos: Vector3, crows: { BasePart }, state: string, nextCaw: number }
type Patch = { cf: CFrame, a: number, b: number, last: { [Player]: number } }

local folder: Folder? = nil
local schoolFolder: Folder? = nil
local traps: { Trap } = {}
local lines: { Line } = {}
local flocks: { Flock } = {}
local patches: { Patch } = {}
local lastPos: { [Player]: Vector3 } = {}
local toldGlass: { [Player]: boolean } = {}
local signsBuilt = false
local crunches = 0

-- Helpers ----------------------------------------------------------------------------------------

local function notify(player: Player?, text: string, color: Color3?)
	Game.Nights.notify(player, text, color)
end

local function sfx(name: string, where: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

local function flat(v: Vector3): number
	return Vector3.new(v.X, 0, v.Z).Magnitude
end

-- Distance in XZ from p to the segment a-b.
local function toSegment(p: Vector3, a: Vector3, b: Vector3): number
	local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local ap = Vector3.new(p.X - a.X, 0, p.Z - a.Z)
	local len2 = ab:Dot(ab)
	local t = if len2 > 0 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
	return (ap - ab * t).Magnitude
end

-- Do the XZ segments p1-p2 and q1-q2 cross?
local function crosses(p1: Vector3, p2: Vector3, q1: Vector3, q2: Vector3): boolean
	local function side(a: Vector3, b: Vector3, c: Vector3): number
		return (b.X - a.X) * (c.Z - a.Z) - (b.Z - a.Z) * (c.X - a.X)
	end
	local d1, d2 = side(q1, q2, p1), side(q1, q2, p2)
	local d3, d4 = side(p1, p2, q1), side(p1, p2, q2)
	return ((d1 > 0) ~= (d2 > 0)) and ((d3 > 0) ~= (d4 > 0))
end

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.IgnoreWater = false

-- The terrain surface under (x, z) (nil in the creek), and what it's made of.
local function ground(x: number, z: number): (Vector3?, Enum.Material?)
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), groundRay)
	if not hit or hit.Material == Enum.Material.Water then
		return nil, nil
	end
	return hit.Position, hit.Material
end

-- Bare trail (mud, packed earth): no grass blades to hide a trap or a crow from the flashlight.
local function bare(x: number, z: number): Vector3?
	local g, material = ground(x, z)
	if g and (material == Enum.Material.Mud or material == Enum.Material.Ground) then
		-- (and a stud round it, so it isn't on the grass's edge)
		for _, o in { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) } do
			local _, m = ground(x + o.X, z + o.Z)
			if m ~= Enum.Material.Mud and m ~= Enum.Material.Ground then
				return nil
			end
		end
		return g
	end
	return nil
end

-- Nothing solid (a rock, a prop, a tree) in the way of a hazard's footprint.
local clearParams = OverlapParams.new()
clearParams.FilterType = Enum.RaycastFilterType.Exclude
local function clear(at: Vector3, size: Vector3): boolean
	clearParams.FilterDescendantsInstances = { workspace.Terrain, folder :: any }
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, size.Y / 2 + 0.3, 0)), size, clearParams) do
		if part.CanCollide and part.Transparency < 1 then
			return false
		end
	end
	return true
end

local function inYard(p: Vector3): boolean
	-- The school grounds and the road in front: no traps, crows or lines out there.
	return p.X > -200 and p.X < 200 and p.Z > -205 and p.Z < 150
end

local function nearLandmark(p: Vector3, pad: number): boolean
	for _, info in Game.Map.Woods.LandmarkInfo or {} do
		if flat(p - Vector3.new(info[1], 0, info[2])) < info[4] + pad then
			return true
		end
	end
	return false
end

local function part(props: { [string]: any }): BasePart
	props.CanQuery = if props.CanQuery == nil then false else props.CanQuery
	props.CanTouch = false
	return Build.part(props)
end

-- Bear traps --------------------------------------------------------------------------------------

local STEEL = Color3.fromRGB(96, 88, 80)
local RUST = Color3.fromRGB(104, 70, 46)

local function buildTrap(parent: Instance, at: Vector3, yaw: number, rng: Random): Trap
	local m = Instance.new("Model")
	m.Name = "BearTrap"
	local base = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	local thin = { CanCollide = false, CastShadow = false }
	local function piece(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, cls: string?): BasePart
		local props = table.clone(thin)
		props.Size = size
		props.CFrame = cf
		props.Color = color
		props.Material = material or Enum.Material.Metal
		props.Parent = m
		props.CanQuery = false
		props.CanTouch = false
		return if cls then Build.new(cls, props) else Build.part(props)
	end
	-- The spring bar and the pan in the middle (the trigger: stand on it).
	piece(Vector3.new(2.3, 0.1, 0.32), base * CFrame.new(0, 0.05, 0), STEEL)
	local pan =
		piece(Vector3.new(0.06, 0.62, 0.62), base * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.pi / 2), RUST)
	pan.Shape = Enum.PartType.Cylinder
	pan.Name = "Pan"
	-- Two jaws, flat open on the ground either side of the hinge (base X axis), teeth up. Shut,
	-- each swings up 90 degrees about the hinge and the teeth meet.
	local jaws = {}
	local R, SEG = 0.95, 5
	for _, s in { -1, 1 } do
		local hinge = base
		local turn = CFrame.Angles(math.rad(-90 * s), 0, 0)
		for k = 0, SEG - 1 do
			local a0, a1 = k / SEG * math.pi, (k + 1) / SEG * math.pi
			local p0 = Vector3.new(R * math.cos(a0), 0.08, s * R * math.sin(a0))
			local p1 = Vector3.new(R * math.cos(a1), 0.08, s * R * math.sin(a1))
			local mid = (p0 + p1) / 2
			local bar = piece(
				Vector3.new((p1 - p0).Magnitude + 0.04, 0.09, 0.09),
				base * CFrame.lookAt(mid, mid + (p1 - p0)) * CFrame.Angles(0, math.pi / 2, 0),
				STEEL
			)
			local tooth = piece(
				Vector3.new(0.07, 0.2, 0.14),
				base * CFrame.new(mid.X, 0.2, mid.Z) * CFrame.Angles(0, math.atan2(mid.X, mid.Z), 0),
				STEEL,
				Enum.Material.Metal,
				"WedgePart"
			)
			for _, p in { bar, tooth } do
				table.insert(jaws, { part = p, open = p.CFrame, shut = hinge * turn * hinge:Inverse() * p.CFrame })
			end
		end
	end
	-- A chain off one end to a stake, and leaves half over it all.
	for i = 1, 4 do
		piece(
			Vector3.new(0.24, 0.06, 0.12),
			base * CFrame.new(1.2 + i * 0.22, 0.04, 0.03 * (i % 2)) * CFrame.Angles(i % 2 * math.pi / 2, 0, 0),
			RUST
		)
	end
	local stake = piece(
		Vector3.new(0.6, 0.14, 0.14),
		base * CFrame.new(2.25, 0.2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Color3.fromRGB(78, 60, 40),
		Enum.Material.Wood
	)
	stake.Shape = Enum.PartType.Cylinder
	for _ = 1, 5 do
		local d = rng:NextNumber(0.2, 1.1)
		local a = rng:NextNumber() * math.pi * 2
		piece(
			Vector3.new(rng:NextNumber(0.35, 0.6), 0.03, rng:NextNumber(0.25, 0.45)),
			base
				* CFrame.new(math.cos(a) * d, 0.06 + rng:NextNumber() * 0.08, math.sin(a) * d)
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber() * 6, rng:NextNumber(-0.3, 0.3)),
			if rng:NextNumber() < 0.5 then Color3.fromRGB(92, 64, 34) else Color3.fromRGB(70, 60, 32),
			Enum.Material.Fabric
		)
	end
	m:SetAttribute("State", "Set")
	m.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Spring it"
	prompt.ObjectText = "Bear trap"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Enabled = false -- until someone's found it
	prompt.Parent = pan
	return {
		model = m,
		pos = at,
		jaws = jaws,
		prompt = prompt,
		state = "Set",
		victim = nil,
		wrenches = 0,
		felt = {},
	}
end

local function setState(t: Trap, state: string)
	t.state = state
	t.model:SetAttribute("State", state)
end

local function shut(t: Trap)
	for _, j in t.jaws do
		j.part.CFrame = j.shut
	end
	sfx("N1TrapSnap", t.pos, { Volume = 1.8, PlaybackSpeed = 0.62, RollOffMaxDistance = 320 })
	sfx("Gate", t.pos, { Volume = 0.6, PlaybackSpeed = 1.4, RollOffMaxDistance = 140 })
end

local function release(t: Trap, limp: boolean)
	local victim = t.victim
	t.victim = nil
	setState(t, "Sprung")
	t.prompt.Enabled = false
	if not victim then
		return
	end
	victim:SetAttribute("Snared", nil)
	if limp and victim.Parent then
		victim:SetAttribute("Limping", true)
		local myToken = token
		task.delay(LIMP_TIME, function()
			if myToken == token and victim.Parent then
				victim:SetAttribute("Limping", nil)
				notify(victim, "Your ankle takes your weight again.")
			end
		end)
	end
end

local function snap(t: Trap, victim: Player)
	setState(t, "Shut")
	t.victim = victim
	t.wrenches = 0
	shut(t)
	sfx("N1KidHit", t.pos, { Volume = 0.7, PlaybackSpeed = 0.8, RollOffMaxDistance = 90 })
	victim:SetAttribute("Snared", true)
	local root = Game.Survivors.root(victim)
	if root then
		-- Pulled into the jaws.
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local at = Vector3.new(t.pos.X, root.Position.Y, t.pos.Z)
		root.CFrame = if look.Magnitude > 0.01 then CFrame.lookAt(at, at + look) else CFrame.new(at)
		root.AssemblyLinearVelocity = Vector3.zero
	end
	Net.Event:FireClient(victim, "Bitten", t.pos, 30)
	Game.Noise.emit(t.pos, NOISE.Snap, "Trap", victim)
	notify(victim, "SNAP! A BEAR TRAP. Look down and hold E to prise it, or get a friend. HE HEARD THAT.", RED)
	for _, p in Game.Survivors.alivePlayers() do
		if p ~= victim then
			notify(p, victim.DisplayName .. " is caught in a bear trap! Follow the screaming.", RED)
		end
	end
	t.prompt.ActionText = "Prise it open"
	t.prompt.ObjectText = victim.DisplayName .. "'s ankle"
	t.prompt.HoldDuration = 1.2
	t.prompt.Enabled = true
end

local function onTrapPrompt(t: Trap, player: Player)
	if player:GetAttribute("Status") ~= "Alive" then
		return
	end
	if t.state == "Set" then
		-- A stick across the pan: it bites the wood instead of somebody.
		setState(t, "Sprung")
		t.prompt.Enabled = false
		shut(t)
		Game.Noise.emit(t.pos, NOISE.Spring, "Trap", player)
		notify(player, "The jaws snap shut on the stick. Safe now, but that was loud.", WARN)
	elseif t.state == "Shut" and t.victim then
		if player == t.victim then
			t.wrenches += 1
			sfx("Gate", t.pos, { Volume = 0.7, PlaybackSpeed = 1.2 + math.random() * 0.2, RollOffMaxDistance = 120 })
			Game.Noise.emit(t.pos, NOISE.Wrench, "Trap", player)
			if t.wrenches >= WRENCHES then
				release(t, true)
				notify(player, "You drag your foot free. You won't be running for a while.", WARN)
			else
				notify(player, string.format("The jaws give... (%d/%d) The chain rattles.", t.wrenches, WRENCHES))
			end
		else
			local victim = t.victim :: Player
			sfx("Gate", t.pos, { Volume = 0.6, PlaybackSpeed = 1.1 })
			release(t, true)
			notify(player, "You prise the jaws apart and " .. victim.DisplayName .. " pulls free.", WARN)
			notify(victim, player.DisplayName .. " prises the jaws open. You're out, but limping.", WARN)
		end
	end
end

local function checkTraps(p: Player, from: Vector3, pos: Vector3, speed: number, crouched: boolean)
	for _, t in traps do
		if t.state ~= "Set" then
			continue
		end
		local up = pos.Y - t.pos.Y
		if up > 4.6 or up < -1.5 then
			continue
		end
		local d = toSegment(t.pos, from, pos)
		local careful = crouched and speed < Config.CrouchSpeed + 1.5
		if d < 1.25 and not careful then
			snap(t, p)
			return
		elseif d < (if careful then 3.2 else 0) and not t.felt[p] then
			-- Low and slow, your feet (or your eyes) find it first.
			t.felt[p] = true
			t.prompt.Enabled = true
			notify(p, "A BEAR TRAP under the leaves. Step round it, or spring it with a stick.", WARN)
		end
	end
end

-- Tin-can alarm lines -----------------------------------------------------------------------------

local function buildLine(parent: Instance, a: Vector3, b: Vector3, rng: Random): Line
	local m = Instance.new("Model")
	m.Name = "CanLine"
	local wood = Color3.fromRGB(72, 56, 38)
	local H = 0.95
	for _, p in { a, b } do
		local post = part({
			Name = "Post",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(H + 0.45, 0.2, 0.2),
			CFrame = CFrame.new(p + Vector3.new(0, (H + 0.45) / 2 - 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Color = wood,
			Material = Enum.Material.Wood,
			Parent = m,
		})
		post.CanCollide = false
	end
	local ta, tb = a + Vector3.new(0, H, 0), b + Vector3.new(0, H, 0)
	local cord = part({
		Name = "Cord",
		Size = Vector3.new(0.035, 0.035, (tb - ta).Magnitude),
		CFrame = CFrame.lookAt((ta + tb) / 2, tb),
		Color = Color3.fromRGB(150, 140, 116),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CastShadow = false,
		Parent = m,
	})
	local cans = {}
	local n = rng:NextInteger(4, 6)
	for i = 1, n do
		local at = ta:Lerp(tb, (i - 0.5) / n) - Vector3.new(0, 0.27, 0)
		local can = part({
			Name = "Can",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.5, 0.34, 0.34),
			CFrame = CFrame.new(at) * CFrame.Angles(0, rng:NextNumber() * 6, math.pi / 2 + rng:NextNumber(-0.2, 0.2)),
			Color = if rng:NextNumber() < 0.5 then Color3.fromRGB(150, 150, 146) else Color3.fromRGB(128, 92, 62),
			Material = Enum.Material.Metal,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
		table.insert(cans, can)
	end
	m.Parent = parent
	return { model = m, a = a, b = b, cans = cans, string = cord, state = "Set" }
end

local function rattle(l: Line, p: Player)
	l.state = "Down"
	local mid = (l.a + l.b) / 2
	sfx("N1Cans", mid, { Volume = 1.6, RollOffMaxDistance = 300 })
	sfx("N1Cans", mid, { Volume = 1.2, PlaybackSpeed = 0.8, RollOffMaxDistance = 300 })
	Game.Noise.emit(mid, NOISE.Cans, "Cans", p)
	notify(p, "Cans clatter on a tripwire. Everything in the woods heard that.", RED)
	-- The cord snaps and the cans drop in the leaves.
	l.string.Transparency = 1
	for _, can in l.cans do
		local g = ground(can.Position.X, can.Position.Z)
		if g then
			TweenService:Create(
				can,
				TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = CFrame.new(g + Vector3.new(0, 0.17, 0)) * CFrame.Angles(0, math.random() * 6, 0) }
			):Play()
		end
	end
end

local function checkLines(p: Player, from: Vector3, pos: Vector3)
	for _, l in lines do
		if l.state ~= "Set" then
			continue
		end
		local g = l.a:Lerp(l.b, 0.5)
		-- (Feet over the cord: jumped it.)
		if pos.Y - g.Y > 4.05 or pos.Y - g.Y < -1 then
			continue
		end
		if crosses(from, pos, l.a, l.b) or toSegment(pos, l.a, l.b) < 0.5 then
			rattle(l, p)
		end
	end
end

-- Crows ---------------------------------------------------------------------------------------

local function buildCrow(parent: Instance, at: Vector3, rng: Random): BasePart
	-- (Glossy black: the flashlight catches a blue-black sheen on the feathers before the shape.)
	local black = Color3.fromRGB(26, 27, 32)
	local yaw = rng:NextNumber() * math.pi * 2
	local peck = rng:NextNumber() < 0.5
	local body = part({
		Name = "Crow",
		Size = Vector3.new(0.62, 0.56, 1.2),
		CFrame = CFrame.new(at + Vector3.new(0, 0.36, 0))
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(if peck then -0.45 else -0.12, 0, 0),
		Color = black,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.14,
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	Build.new("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = body })
	local function attach(size: Vector3, offset: CFrame, cls: string?, sphere: boolean?, color: Color3?)
		local props = {
			Size = size,
			CFrame = body.CFrame * offset,
			Color = color or black,
			Material = Enum.Material.SmoothPlastic,
			Anchored = false,
			Massless = true,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = body,
		}
		local p = if cls then Build.new(cls, props) else Build.part(props)
		if sphere then
			Build.new("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = p })
		end
		Build.new("WeldConstraint", { Part0 = body, Part1 = p, Parent = p })
	end
	attach(Vector3.new(0.42, 0.42, 0.46), CFrame.new(0, 0.22, -0.62), nil, true)
	attach(
		Vector3.new(0.1, 0.12, 0.36),
		CFrame.new(0, 0.19, -0.98) * CFrame.Angles(0, math.pi, 0),
		"WedgePart",
		false,
		Color3.fromRGB(40, 40, 42)
	)
	attach(Vector3.new(0.36, 0.06, 0.66), CFrame.new(0, 0.1, 0.76) * CFrame.Angles(0.25, 0, 0))
	return body
end

local function burst(f: Flock, p: Player)
	f.state = "Gone"
	sfx("N1CrowBurst", f.pos, { Volume = 1.5, RollOffMaxDistance = 320 })
	sfx("N1Crow", f.pos + Vector3.new(0, 6, 0), { Volume = 1.2, PlaybackSpeed = 1.05, RollOffMaxDistance = 260 })
	task.delay(0.5, function()
		sfx("N1Crow2", f.pos + Vector3.new(0, 10, 0), { Volume = 1.1, PlaybackSpeed = 0.95, RollOffMaxDistance = 260 })
	end)
	Game.Noise.emit(f.pos, NOISE.Crows, "Crows", p)
	notify(p, "The crows burst up, screaming. Everything knows where you are now.", RED)
	for _, crow in f.crows do
		local away = (crow.Position - (Game.Survivors.root(p) or crow).Position) * Vector3.new(1, 0, 1)
		local dir = if away.Magnitude > 0.1
			then away.Unit
			else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
		dir = (dir + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 0.8).Unit
		local goal = crow.Position + dir * (28 + math.random() * 20) + Vector3.new(0, 22 + math.random() * 14, 0)
		task.delay(math.random() * 0.35, function()
			if not crow.Parent then
				return
			end
			local tween = TweenService:Create(
				crow,
				TweenInfo.new(2.2 + math.random() * 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = CFrame.lookAt(goal, goal + dir) }
			)
			tween.Completed:Once(function()
				crow:Destroy()
			end)
			tween:Play()
		end)
	end
end

local function checkFlocks(p: Player, pos: Vector3, crouched: boolean)
	for _, f in flocks do
		if f.state ~= "Settled" or math.abs(pos.Y - f.pos.Y) > 8 then
			continue
		end
		local d = flat(pos - f.pos)
		if d < (if crouched then 4.5 else 12) then
			burst(f, p)
		end
	end
end

-- Broken glass ------------------------------------------------------------------------------------

local function buildPatch(parent: Instance, spec, rng: Random): Patch
	local yaw = rng:NextNumber(-0.4, 0.4)
	local cf = CFrame.new(spec[1], SCHOOL_FLOOR, spec[2]) * CFrame.Angles(0, yaw, 0)
	local a, b = spec[3], spec[4]
	local m = Instance.new("Model")
	m.Name = "BrokenGlass"
	for _ = 1, 26 do
		local r = math.sqrt(rng:NextNumber()) * 0.95
		local th = rng:NextNumber() * math.pi * 2
		local p = cf * CFrame.new(math.cos(th) * r * a, 0.03, math.sin(th) * r * b)
		Build.new("WedgePart", {
			Name = "Shard",
			Size = Vector3.new(0.04, rng:NextNumber(0.2, 0.75), rng:NextNumber(0.25, 0.95)),
			CFrame = p * CFrame.Angles(0, rng:NextNumber() * 6.28, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Color = Color3.fromRGB(196, 212, 218),
			Material = Enum.Material.Glass,
			Transparency = 0.35,
			Reflectance = 0.3,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Parent = m,
		})
	end
	-- What broke: a fluorescent tube down from the ceiling, half the time.
	if rng:NextNumber() < 0.5 then
		for i, s in { -1, 1 } do
			part({
				Name = "Tube",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(rng:NextNumber(1.4, 2.2), 0.2, 0.2),
				CFrame = cf
					* CFrame.new(s * rng:NextNumber(0.6, 1.4), 0.1, (i - 1.5) * rng:NextNumber(0.4, 1.2))
					* CFrame.Angles(0, rng:NextNumber() * 6, 0),
				Color = Color3.fromRGB(226, 226, 220),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CastShadow = false,
				Parent = m,
			})
		end
	end
	m.Parent = parent
	return { cf = cf, a = a + 0.4, b = b + 0.4, last = {} }
end

local function checkGlass(p: Player, pos: Vector3, speed: number, crouched: boolean)
	if speed < 1.2 or pos.Y > SCHOOL_FLOOR + 6 then
		return
	end
	local now = os.clock()
	for _, g in patches do
		local lp = g.cf:PointToObjectSpace(pos)
		if (lp.X / g.a) ^ 2 + (lp.Z / g.b) ^ 2 > 1 then
			continue
		end
		local running = speed > Config.WalkSpeed + 2
		local interval = if crouched then 0.75 elseif running then 0.28 else 0.42
		if now - (g.last[p] or 0) < interval then
			return
		end
		g.last[p] = now
		local at = Vector3.new(pos.X, SCHOOL_FLOOR + 0.2, pos.Z)
		crunches += 1
		local key = "N1Glass" .. crunches -- (its own key: the last crunch's stop mustn't cut this one)
		Net.Event:FireAllClients("SfxStart", key, "N1Glass", at, {
			Volume = if crouched then 0.22 elseif running then 1.3 else 0.9,
			PlaybackSpeed = 0.9 + math.random() * 0.25,
			TimePosition = math.random() * 4.2,
			RollOffMaxDistance = if crouched then 22 else 120,
		})
		task.delay(if crouched then 0.22 elseif running then 0.26 else 0.32, function()
			Net.Event:FireAllClients("SfxStop", key)
		end)
		if not crouched then
			Game.Noise.emit(pos, if running then NOISE.GlassRun else NOISE.GlassWalk, "Glass", p)
		end
		if not toldGlass[p] then
			toldGlass[p] = true
			notify(p, "Glass crunches underfoot. Crouch (C) to cross quietly, or go round.", WARN)
		end
		return
	end
end

-- Placement ---------------------------------------------------------------------------------------

-- Points along the woods' trails (skipping the first walk from the crash to the road: the opening
-- shouldn't end in a trap), each with the trail's direction there.
local function trailPoints(step: number): { { at: Vector3, dir: Vector3 } }
	local out = {}
	local woods = Game.Map.Woods
	-- (Clear of the crash too: the first minute is the story's, not a trap's.)
	local crash = woods.Trails and woods.Trails[1] and woods.Trails[1][1]
	local car = woods.Car and woods.Car.Root
	local carAt = if car then car.Position else crash
	for i, seg in woods.Trails or {} do
		if i <= 2 then
			continue
		end
		local a, b = seg[1], seg[2]
		local len = flat(b - a)
		local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
		for d = step / 2, len - step / 2, step do
			local p = a + dir * d
			if not inYard(p) and not (carAt and flat(p - carAt) < 75) and not (crash and flat(p - crash) < 75) then
				table.insert(out, { at = p, dir = dir })
			end
		end
	end
	return out
end

local function spaced(p: Vector3, taken: { Vector3 }, gap: number): boolean
	for _, q in taken do
		if flat(p - q) < gap then
			return false
		end
	end
	return true
end

local function shuffle<T>(list: { T }, rng: Random): { T }
	for i = #list, 2, -1 do
		local j = rng:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

local function placeTraps(n: number, rng: Random, taken: { Vector3 })
	for _, c in shuffle(trailPoints(14), rng) do
		if #traps >= n then
			break
		end
		local side = Vector3.new(-c.dir.Z, 0, c.dir.X)
		local p = c.at + side * rng:NextNumber(-1, 1)
		local g = bare(p.X, p.Z)
		if g and not nearLandmark(g, -4) and spaced(g, taken, 34) and clear(g, Vector3.new(3, 2, 3)) then
			table.insert(taken, g)
			local t = buildTrap(folder :: Folder, g, rng:NextNumber() * math.pi * 2, rng)
			t.prompt.Triggered:Connect(function(player)
				onTrapPrompt(t, player)
			end)
			table.insert(traps, t)
		end
	end
end

local function placeLines(n: number, rng: Random, taken: { Vector3 })
	for _, c in shuffle(trailPoints(20), rng) do
		if #lines >= n then
			break
		end
		local side = Vector3.new(-c.dir.Z, 0, c.dir.X)
		local half = rng:NextNumber(4.2, 5)
		local ga = ground(c.at.X + side.X * half, c.at.Z + side.Z * half)
		local gb = ground(c.at.X - side.X * half, c.at.Z - side.Z * half)
		if
			ga
			and gb
			and math.abs(ga.Y - gb.Y) < 1.2
			and not nearLandmark(c.at, 0)
			and spaced(c.at, taken, 40)
			and clear(ga, Vector3.new(1, 1.4, 1))
			and clear(gb, Vector3.new(1, 1.4, 1))
		then
			table.insert(taken, c.at)
			table.insert(lines, buildLine(folder :: Folder, ga, gb, rng))
		end
	end
end

local function placeFlocks(n: number, rng: Random, taken: { Vector3 })
	-- On the trail in to a landmark, a short way out from its clearing: between you and it.
	local spots = {}
	for name, info in Game.Map.Woods.LandmarkInfo or {} do
		if name ~= "Bridge" then
			table.insert(spots, info)
		end
	end
	for _, info in shuffle(spots, rng) do
		if #flocks >= n then
			break
		end
		local center = Vector3.new(info[1], 0, info[2])
		local g: Vector3? = nil
		for _, c in shuffle(trailPoints(6), rng) do
			local d = flat(c.at - center)
			if d > info[4] + 4 and d < info[4] + 26 and not inYard(c.at) and spaced(c.at, taken, 24) then
				local at = bare(c.at.X, c.at.Z)
				if at and clear(at, Vector3.new(5, 1.5, 5)) then
					g = at
					break
				end
			end
		end
		if g then
			table.insert(taken, g)
			local m = Instance.new("Model")
			m.Name = "Crows"
			m.Parent = folder
			local crows = {}
			for _ = 1, rng:NextInteger(5, 8) do
				local a = rng:NextNumber() * math.pi * 2
				local r = rng:NextNumber(0.4, 2.6)
				local cg = ground(g.X + math.cos(a) * r, g.Z + math.sin(a) * r) or g
				table.insert(crows, buildCrow(m, cg, rng))
			end
			table.insert(
				flocks,
				{ pos = g, crows = crows, state = "Settled", nextCaw = os.clock() + rng:NextNumber(1, 6) }
			)
		end
	end
end

local function placeGlass(n: number, rng: Random)
	local pool = table.clone(GLASS_SPOTS)
	while #patches < n and #pool > 0 do
		local total = 0
		for _, s in pool do
			total += s[5]
		end
		local roll = rng:NextNumber() * total
		for i, s in pool do
			roll -= s[5]
			if roll <= 0 then
				table.insert(patches, buildPatch(schoolFolder :: Folder, s, rng))
				table.remove(pool, i)
				break
			end
		end
	end
end

-- The hunters' warning, once (the terrain has settled by the first round): at the head of the
-- trails out of the crash clearing and off the road, facing whoever's coming.
local SIGN_TRAILS = { 11, 4, 3, 5 }
local function buildSigns()
	signsBuilt = true
	local woods = Game.Map.Woods
	for _, i in SIGN_TRAILS do
		local seg = (woods.Trails or {})[i]
		if not seg then
			continue
		end
		local a, b = seg[1], seg[2]
		local dir = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit
		local side = Vector3.new(-dir.Z, 0, dir.X)
		-- (The crash clearing's edge is ringed with hiding bushes: past them, out there.)
		local p = a + dir * (if i == SIGN_TRAILS[1] then 27 else 16) + side * 4.6
		local g = ground(p.X, p.Z)
		if not g then
			continue
		end
		local m = Build.model("TrapSign", woods.Model)
		local lean = CFrame.Angles(math.rad(3), 0, math.rad(-5))
		local post = Build.part({
			Name = "Post",
			Size = Vector3.new(0.35, 5, 0.35),
			CFrame = CFrame.new(g + Vector3.new(0, 1.9, 0)) * lean,
			Color = Color3.fromRGB(66, 50, 34),
			Material = Enum.Material.Wood,
			Parent = m,
		})
		local eye = g + Vector3.new(0, 3.7, 0)
		local board = part({
			Name = "Board",
			Size = Vector3.new(3.4, 2.2, 0.15),
			CFrame = CFrame.lookAt(eye, eye - dir) * CFrame.new(0, 0, -0.26) * CFrame.Angles(0, 0, math.rad(4)),
			Color = Color3.fromRGB(150, 132, 100),
			Material = Enum.Material.WoodPlanks,
			Parent = m,
		})
		Build.label(board, "PRIVATE LAND\nTRAPS SET\nKEEP OUT", {
			Font = Enum.Font.SpecialElite,
			TextColor3 = Color3.fromRGB(110, 26, 20),
		})
		-- A rusted jaw nailed under it, the hunters' joke.
		part({
			Name = "Jaw",
			Size = Vector3.new(1.4, 0.12, 0.12),
			CFrame = board.CFrame * CFrame.new(0, -1.35, -0.12),
			Color = RUST,
			Material = Enum.Material.Metal,
			CanCollide = false,
			Parent = m,
		})
		post.CanCollide = true
	end
end

-- Contract ----------------------------------------------------------------------------------------

local function loop(myToken: number)
	while myToken == token do
		task.wait(0.1)
		if gs:GetAttribute("Phase") ~= "Playing" then
			continue
		end
		local now = os.clock()
		for _, f in flocks do
			-- Settled crows croak now and then: that's the warning.
			if f.state == "Settled" and now >= f.nextCaw then
				f.nextCaw = now + 5 + math.random() * 8
				sfx(if math.random() < 0.5 then "N1Crow" else "N1Crow2", f.pos + Vector3.new(0, 1, 0), {
					Volume = 0.55,
					PlaybackSpeed = 0.85 + math.random() * 0.25,
					RollOffMaxDistance = 90,
				})
			end
		end
		for _, p in Game.Survivors.alivePlayers() do
			local root = Game.Survivors.root(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if
				not root
				or (hum and hum.SeatPart) -- (in the car: it's the car on the trail, not their feet)
				or p:GetAttribute("Hidden")
				or p:GetAttribute("Riding")
				or p:GetAttribute("InCutscene")
			then
				lastPos[p] = nil
				continue
			end
			local pos = root.Position
			local from = lastPos[p] or pos
			lastPos[p] = pos
			if flat(pos - from) > 12 then
				from = pos -- (teleported: a respawn, a cutscene's end)
			end
			local v = root.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local crouched = p:GetAttribute("Crouching") == true
			checkTraps(p, from, pos, speed, crouched)
			checkLines(p, from, pos)
			checkFlocks(p, pos, crouched)
			checkGlass(p, pos, speed, crouched)
		end
		-- Yanked out of a trap (a bat, a ragdoll): it's let go.
		for _, t in traps do
			local victim = t.victim
			local root = victim and Game.Survivors.root(victim)
			if victim and (not root or flat(root.Position - t.pos) > 5) then
				release(t, true)
			end
		end
	end
end

function Hazards.build(game_)
	Game = game_
	Players.PlayerRemoving:Connect(function(player)
		Hazards.onPlayerDied(player)
		lastPos[player] = nil
		toldGlass[player] = nil
	end)
end

function Hazards.reset(difficulty, rng: Random)
	Hazards.stop()
	if not signsBuilt then
		buildSigns()
	end
	local f = Instance.new("Folder")
	f.Name = "N1Hazards"
	f.Parent = Game.Map.Woods.Model
	folder = f
	local sf = Instance.new("Folder")
	sf.Name = "N1Hazards"
	sf.Parent = Game.Map.School.Model
	schoolFolder = sf
	local counts = COUNTS[difficulty and difficulty.Mode or "Medium"] or COUNTS.Medium
	local taken: { Vector3 } = {}
	local woods = Game.Map.Woods
	for _, s in woods.Spawns or {} do
		table.insert(taken, if typeof(s) == "CFrame" then s.Position else s)
	end
	placeTraps(counts.traps, rng, taken)
	placeLines(counts.lines, rng, taken)
	placeFlocks(counts.flocks, rng, taken)
	placeGlass(counts.glass, rng)
	if game:GetService("RunService"):IsStudio() then
		print(
			string.format(
				"[Night1] hazards: %d traps, %d can lines, %d crow flocks, %d glass",
				#traps,
				#lines,
				#flocks,
				#patches
			)
		)
	end
	task.spawn(loop, token)
end

function Hazards.stop()
	token += 1
	for _, t in traps do
		if t.victim then
			t.victim:SetAttribute("Snared", nil)
		end
	end
	for _, p in Players:GetPlayers() do
		p:SetAttribute("Snared", nil)
		p:SetAttribute("Limping", nil)
	end
	table.clear(traps)
	table.clear(lines)
	table.clear(flocks)
	table.clear(patches)
	table.clear(lastPos)
	table.clear(toldGlass)
	for _, f in { folder, schoolFolder } do
		if f then
			f:Destroy()
		end
	end
	folder, schoolFolder = nil, nil
end

function Hazards.onPlayerDied(player: Player)
	for _, t in traps do
		if t.victim == player then
			release(t, false)
		end
	end
	player:SetAttribute("Snared", nil)
	player:SetAttribute("Limping", nil)
	lastPos[player] = nil
end

-- Studio: where everything is this round (GigglesDebug "night", "hazards").
function Hazards.describe(): string
	local out = {}
	for _, t in traps do
		table.insert(out, string.format("trap %s (%.0f, %.0f)", t.state, t.pos.X, t.pos.Z))
	end
	for _, l in lines do
		local m = (l.a + l.b) / 2
		table.insert(out, string.format("cans %s (%.0f, %.0f)", l.state, m.X, m.Z))
	end
	for _, f in flocks do
		table.insert(out, string.format("crows %s (%.0f, %.0f)", f.state, f.pos.X, f.pos.Z))
	end
	for _, g in patches do
		table.insert(out, string.format("glass (%.0f, %.0f)", g.cf.Position.X, g.cf.Position.Z))
	end
	return table.concat(out, "\n")
end

return Hazards
