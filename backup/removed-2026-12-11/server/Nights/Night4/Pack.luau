-- ModuleScript → Server.Nights.Night4.Pack
-- The woods dogs: what's left of the camp's dogs that ran off into the forest when the camp closed
-- (Game.Minions kind "WoodsDog", on the camp dogs' body: Dogs.buildDog, a shade darker). Nobody
-- keeps them and none of them wait anywhere: they're Night4/Attention's. Make yourself known out
-- in the dark on foot (a torch, running, a horn, a gunshot) and it sends one after you: it trails
-- you out of sight (Minions' stalk), tree to tree, closing in, a growl in the brush, and comes in
-- a rush. It runs in bursts (a lope, a stop to snarl, a lope), so on open ground a sprint gains on
-- it, and far enough ahead with trees between you it loses you (Minions' `shake`) and goes home.
-- A torch held on one while it trails drives it back into the trees (twice; then it comes). The
-- car, a hiding place, a building, the camp (his ground, not theirs) or the water and it gives up
-- on you. Four bat hits; it carries nothing (no drops).
--
-- Attention's levers (as Night1/Enemies' for the grinners): lease / drive / setTrail / free walk
-- one somewhere and say whether it may trail anyone; spot finds a place in the woods out of
-- everyone's sight; cue / call play its sounds out in the dark. An unleased one trails nobody
-- (it waits about where it is, and still goes for anyone who walks right up to it). "Debug:"
-- spawns (night enemy WoodsDog) trail whoever's near, as a free one would.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(ReplicatedStorage.Shared.Nights.Night4)
local Dogs = require(script.Parent.Dogs)
local Tactics = require(script.Parent.Tactics)

local Pack = {}

Pack.KIND = "WoodsDog"

local L = Data.Layout
local O = L.Origin

-- Tunables ------------------------------------------------------------------------------------------

local BURST = { 2.0, 3.0 } -- seconds of a lope at full speed...
local PAUSE = { 0.8, 1.1 } -- ...then it stops to snarl (not once it's right on you)
local ON_YOU = 8 -- this close it doesn't stop
local SNARL_CHANCE = 0.5
local DOG_SIZE = Vector3.new(3, 3.4, 3)
local SPOT_EDGE = L.Half - 40
local SPOT_RISE = 18 -- a spot no higher or lower than this off where you are (not up a ridge)
local AGENT =
	{ AgentRadius = 1.2, AgentHeight = 3.5, AgentCanJump = false, WaypointSpacing = 4, Costs = { Water = math.huge } }
local CUE_VOLUME = { rustle = 0.85, step = 0.9, brush = 1, crack = 1.3, run = 1.2 } -- (as Minions)
-- Far calls out in the dark (Attention's tells): a bark, a howl, a growl. Lower than life.
local CALLS = {
	bark = { names = { "N4Bark2", "N4Bark" }, pitch = { 0.78, 0.86 }, volume = 0.55 },
	howl = { names = { "N4Howl" }, pitch = { 0.8, 0.88 }, volume = 0.5 },
	growl = { names = { "N4Growl" }, pitch = { 0.76, 0.84 }, volume = 0.6 },
}

-- State -----------------------------------------------------------------------------------------------

export type Lease = { trail: boolean, goal: Vector3?, speed: number }

local Game: any = nil
local def: { [string]: any } = {}
local leases: { [Model]: Lease } = {}
type State = { [string]: any }
local states: { [Model]: State } = {}
local repelHinted: { [Player]: boolean } = {}
local refugeFn: ((Vector3, Player?) -> boolean)? = nil
local tactics: any = nil -- (Tactics: charge, flank or bolt when it spots you; made in define)

local function st(model: Model): State
	local s = states[model]
	if not s then
		s = {}
		states[model] = s
	end
	return s
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rand(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
end

local function face(root: BasePart, at: Vector3)
	local look = Vector3.new(at.X, root.Position.Y, at.Z)
	if (look - root.Position).Magnitude > 0.2 then
		root.CFrame = CFrame.lookAt(root.Position, look)
	end
end

local function targetOf(model: Model): (Player?, BasePart?)
	local tid = model:GetAttribute("TargetId")
	if typeof(tid) ~= "number" or tid == 0 then
		return nil, nil
	end
	local p = Players:GetPlayerByUserId(tid)
	if not p or not Game.Survivors.isAlive(p) then
		return nil, nil
	end
	return p, Game.Survivors.root(p)
end

-- Rays that only stop at the world (not at anyone, any minion or the monster).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function ignoreList(): { Instance }
	local list: { Instance } = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(list, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	if Game and Game.Monster then
		for _, m in Game.Monster.models() do
			table.insert(list, m)
		end
	end
	return list
end

local function refreshRays()
	rayParams.FilterDescendantsInstances = ignoreList()
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- Somewhere the pack won't follow (Attention says: the camp, indoors, the water...).
function Pack.refuge(pos: Vector3, player: Player?): boolean
	local fn = refugeFn
	if not fn then
		return false
	end
	local ok, res = pcall(fn, pos, player)
	return ok and res == true
end

function Pack.setRefuge(fn: ((Vector3, Player?) -> boolean)?)
	refugeFn = fn
end

-- Walking a held one ------------------------------------------------------------------------------------

-- Minions has just stood a held minion still (WalkSpeed 0, MoveTo itself). Once its tick is done
-- (deferred: after the whole Minions step), walk it toward `goal` instead.
local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

-- Walk a held one to `goal`: straight when the way is clear, else along a path (its own).
local function walk(s: State, model: Model, goal: Vector3, speed: number, t: number)
	local root = model.PrimaryPart :: BasePart
	refreshRays()
	if clearLine(root.Position, goal) then
		steer(model, goal, speed)
		return
	end
	local w = s.walk
	if not w then
		w = { path = PathfindingService:CreatePath(AGENT), points = {}, i = 0, nextAt = 0, busy = false }
		s.walk = w
	end
	if not w.busy and (not w.goal or (w.goal - goal).Magnitude > 4 or t >= w.nextAt) then
		w.goal = goal
		w.nextAt = t + 1.5
		w.busy = true
		local from = root.Position
		task.spawn(function()
			local ok = pcall(function()
				w.path:ComputeAsync(from, goal)
			end)
			w.busy = false
			if ok and w.path.Status == Enum.PathStatus.Success then
				w.points = w.path:GetWaypoints()
				w.i = math.min(2, #w.points)
			else
				w.points = {}
				w.i = 0
			end
		end)
	end
	local wp = w.points[w.i]
	if wp and (flat(wp.Position) - flat(root.Position)).Magnitude < 2 then
		w.i += 1
		wp = w.points[w.i]
	end
	steer(model, if wp then wp.Position else goal, speed)
end

local function snarl(root: BasePart)
	local c = CALLS.growl
	Net.Event:FireAllClients("Sfx", c.names[1], root, {
		Volume = 0.8,
		PlaybackSpeed = rand(c.pitch),
		RollOffMinDistance = 6,
		RollOffMaxDistance = 70,
	})
end

-- Lope, stop and snarl, lope; or walked somewhere by Attention.
local function hold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root or not Game then
		return false
	end
	local s = st(model)
	-- (A blow that staggers it mid-chase doesn't count as a new one.)
	local state = model:GetAttribute("MinionState")
	local chasing = state == "Chase" or (state == "Hurt" and s.wasChasing == true)
	if chasing and not s.wasChasing then
		-- It's seen you: hackles up, a bark (Minions' Alert), then it comes.
		s.pauseUntil = t + 0.6
		s.burstUntil = nil
	end
	s.wasChasing = chasing
	-- Its own move (Tactics: a flank round your back, or bolting) comes first.
	if tactics then
		local moved = tactics.step(model, t)
		if moved ~= nil then
			return moved
		end
	end
	-- Pacing about below someone up out of its reach (Minions' Out of reach): Minions has it.
	if Game.Minions.roaming(model) then
		return false
	end
	-- Attention is walking it somewhere (sent after someone, or off out of earshot), unless it's on
	-- someone now (or hurt: it's about to be): then that's that.
	local lease = leases[model]
	if lease and lease.goal then
		if chasing or state == "Hurt" or state == "Dead" then
			lease.goal = nil
		else
			s.pauseUntil = nil
			walk(s, model, lease.goal, lease.speed, t)
			return true
		end
	end
	local _, tr = targetOf(model)
	if s.pauseUntil then
		if t < s.pauseUntil then
			if tr then
				face(root, tr.Position)
			end
			return true
		end
		s.pauseUntil = nil
	end
	if chasing then
		s.burstUntil = s.burstUntil or (t + rand(BURST))
		if tr and flat(tr.Position - root.Position).Magnitude < ON_YOU then
			s.burstUntil = math.max(s.burstUntil, t + 0.6)
		elseif t >= s.burstUntil then
			s.burstUntil = nil
			s.pauseUntil = t + rand(PAUSE)
			if math.random() < SNARL_CHANCE then
				snarl(root)
			end
			return true
		end
	else
		s.burstUntil = nil
	end
	return false
end

-- Attention's levers -----------------------------------------------------------------------------------

local function gate(model: Model): boolean
	local l = leases[model]
	if l then
		return l.trail
	end
	return Pack.isDebug(model)
end

function Pack.lease(model: Model): Lease
	local l = leases[model]
	if not l then
		l = { trail = false, goal = nil, speed = 15 }
		leases[model] = l
	end
	return l
end

-- Walk it to `goal` at `speed` (nil: let it be, Minions has it). Dropped as soon as it's on someone.
function Pack.drive(model: Model, goal: Vector3?, speed: number?)
	local l = Pack.lease(model)
	l.goal = goal
	l.speed = speed or l.speed
end

function Pack.setTrail(model: Model, on: boolean)
	Pack.lease(model).trail = on
end

function Pack.free(model: Model)
	leases[model] = nil
end

function Pack.leased(model: Model): boolean
	return leases[model] ~= nil
end

function Pack.isDebug(model: Model): boolean
	local id = model:GetAttribute("SpawnId")
	return typeof(id) == "string" and string.sub(id, 1, 6) == "Debug:"
end

-- Every woods dog still on its feet.
function Pack.dogs(): { Model }
	local out = {}
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if
			m:IsA("Model")
			and m.PrimaryPart
			and m:GetAttribute("Minion") == Pack.KIND
			and m:GetAttribute("MinionState") ~= "Dead"
		then
			table.insert(out, m)
		end
	end
	return out
end

-- Gone (it walked off out of earshot): Minions drops it on its next tick.
function Pack.despawn(model: Model)
	leases[model] = nil
	states[model] = nil
	model:Destroy()
end

-- One of its warning sounds (its def's `warn` lists, as Minions plays them): from a point, or from
-- a part (it moves with it). `volume` scales it; `maxDistance` is its roll-off.
function Pack.cue(where: Vector3 | BasePart, kind: string, volume: number?, maxDistance: number?)
	local w = def.warn
	if type(w) ~= "table" then
		return
	end
	local list = w[kind] or w.rustle
	if type(list) ~= "table" or #list == 0 then
		return
	end
	Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], where, {
		Volume = (CUE_VOLUME[kind] or 0.9) * (w.volume or 1) * (volume or 1),
		PlaybackSpeed = (w.pitch or 1) * (0.92 + math.random() * 0.14),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = w.near or 14,
		RollOffMaxDistance = maxDistance or ((w.range or 95) + 15),
	})
end

-- A call out in the dark: "bark", "howl" or "growl", low and far (Attention's tells).
function Pack.call(where: Vector3, kind: string, volume: number?, maxDistance: number?)
	local c = CALLS[kind]
	if not c then
		return
	end
	Net.Event:FireAllClients("Sfx", c.names[math.random(1, #c.names)], where, {
		Volume = c.volume * (volume or 1),
		PlaybackSpeed = rand(c.pitch),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 20,
		RollOffMaxDistance = maxDistance or 260,
	})
end

-- Placing them -------------------------------------------------------------------------------------------

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = false
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

-- The forest floor at (x, z), from high above (through any canopy); nil in water.
function Pack.groundAt(p: Vector3): Vector3?
	terrainParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(p.X, O.Y + 400, p.Z), Vector3.new(0, -800, 0), terrainParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- Nothing solid where a dog would stand on `feet`.
local function roomFor(feet: Vector3): boolean
	local list = ignoreList()
	table.insert(list, workspace.Terrain)
	overlap.FilterDescendantsInstances = list
	local box = CFrame.new(feet + Vector3.new(0, DOG_SIZE.Y / 2 + 0.4, 0))
	return #workspace:GetPartBoundsInBox(box, DOG_SIZE, overlap) == 0
end

-- Nothing in the world between `a` and `b` (people, minions and the monster don't count).
function Pack.canSee(a: Vector3, b: Vector3): boolean
	refreshRays()
	return clearLine(a, b)
end

-- Can any survivor within `range` see `pos`?
function Pack.seenBySomeone(pos: Vector3, range: number): boolean
	refreshRays()
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - pos).Magnitude < range and clearLine(r.Position + Vector3.new(0, 1.5, 0), pos) then
			return true
		end
	end
	return false
end

-- A spot on the forest floor about `dist` from `origin` along `base` (or a little either side):
-- room to stand, not in the water, a refuge or anywhere `reject` says, not up a ridge, at least
-- `clear` from every survivor, and best of all where none of them can see it. nil: nowhere fits.
local SPOT_ANGLES = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }
local SPOT_STRETCH = { 1, 0.85, 1.2 }
function Pack.spot(
	origin: Vector3,
	base: Vector3,
	dist: number,
	clear: number,
	reject: ((Vector3) -> boolean)?
): Vector3?
	local b = flat(base)
	b = if b.Magnitude > 0.05 then b.Unit else Vector3.zAxis
	local eyes = {}
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r then
			table.insert(eyes, r.Position + Vector3.new(0, 1.5, 0))
		end
	end
	local fallback = nil
	for _, deg in SPOT_ANGLES do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(b)
		for _, k in SPOT_STRETCH do
			local q = origin + dir * dist * k
			local inside = math.abs(q.X - O.X) < SPOT_EDGE and math.abs(q.Z - O.Z) < SPOT_EDGE
			local g = if inside then Pack.groundAt(q) else nil
			if
				g
				and math.abs(g.Y - origin.Y) < SPOT_RISE
				and not Pack.refuge(g, nil)
				and not (reject and reject(g))
				and roomFor(g)
			then
				local ok, seen = true, false
				refreshRays()
				for _, e in eyes do
					local gap = flat(g - e).Magnitude
					if gap < clear then
						ok = false
						break
					elseif gap < 240 and clearLine(e, g + Vector3.new(0, 2.5, 0)) then
						seen = true
					end
				end
				if ok and not seen then
					return g
				elseif ok then
					fallback = fallback or g
				end
			end
		end
	end
	return fallback
end

-- One standing on `feet` (facing `toward`), once a round per `id`.
function Pack.spawnAt(id: string, feet: Vector3, toward: Vector3?): Model?
	local cf = CFrame.new(feet) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	if toward and flat(toward - feet).Magnitude > 0.5 then
		cf = CFrame.lookAt(feet, Vector3.new(toward.X, feet.Y, toward.Z))
	end
	local m = Game.Minions.spawnOnce(id, Pack.KIND, cf)
	if m then
		-- (Attention: which one it is, and where it came from.)
		m:SetAttribute("SpawnId", id)
		m:SetAttribute("Home", feet)
	end
	return m
end

-- The kind ----------------------------------------------------------------------------------------------

-- The camp dogs' body, a shade darker and rougher: these ones have lived out in the woods.
local function build(cf: CFrame): Model
	local m = Dogs.buildDog(cf)
	m.Name = Pack.KIND
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Material ~= Enum.Material.Neon and d.Name ~= "HumanoidRootPart" then
			d.Color = d.Color:Lerp(Color3.fromRGB(24, 22, 20), 0.22)
		end
	end
	return m
end

function Pack.define(game_)
	Game = game_
	-- Spotting you, it may come straight in, slip round to your back, or bolt (and a bullet may
	-- send it off): never the same thing every time.
	tactics = Tactics.new(Game, {
		flank = { breakSpeed = 15, circleSpeed = 17, creepSpeed = 9, creepCatch = 14, radius = 30 },
		flee = { speed = 21 },
		spot = function(origin: Vector3, dir: Vector3, dist: number, clear: number): Vector3?
			return Pack.spot(origin, dir, dist, clear)
		end,
		refuge = Pack.refuge,
		cue = function(root: BasePart, kind: string, volume: number?)
			Pack.cue(root, kind, volume)
		end,
		-- (Attention walking it off with no trail: the flank's off.)
		cancel = function(model: Model): boolean
			local l = leases[model]
			return l ~= nil and l.goal ~= nil and not l.trail
		end,
	})
	def = {
		build = build,
		health = 4,
		speed = 21, -- (in its bursts: a lope faster than you can run, then it stops)
		wander = 4,
		sight = 44,
		stealthSight = false, -- (by nose, like the camp dogs)
		hearing = 0.9,
		reach = 3.6,
		damage = 14,
		biteCooldown = 1.1,
		knock = 0.2,
		knockName = "dog",
		shriek = 150, -- the barking carries (in the camp, he hears it; out here, Attention does)
		leash = 160,
		-- (no `drops`: a dog has nothing on it)
		voice = 0.82, -- (low: Minions plays its sounds slower and deeper)
		sounds = { Alert = "N4Bark", Bite = "N4DogBite", Hit = "N4DogYelp", Die = "N4DogYelp" },
		stalk = {
			when = gate,
			range = 130,
			far = 50,
			near = 18,
			closeTime = 55,
			speed = 14,
			spot = 24,
			exposed = 5,
			light = 42,
			bold = 2,
			persist = 3,
			shake = 34, -- (it stops every few seconds: a sprint gets you this far ahead)
			shakeTime = 1.5,
			giveUp = 35,
			perTarget = 1,
			leash = 520,
			safe = function(pos: Vector3, player: Player?): boolean
				return Pack.refuge(pos, player)
			end,
			-- (The first time a light drives one off, whoever held it sees it go.)
			onRepel = function(_m: Model, player: Player)
				if not repelHinted[player] then
					repelHinted[player] = true
					Game.Nights.notify(
						player,
						"It backed off into the trees when your light found it.",
						Color3.fromRGB(214, 206, 186)
					)
				end
			end,
		},
		-- What you hear before it's close: leaves, light feet, a growl in the brush, a twig; and
		-- the brush crashing when it runs.
		warn = {
			range = 95,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "N4Growl" },
			crack = { "StalkCrack1", "StalkCrack2", "N4Twig", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.14,
			pitch = 0.92,
		},
		killTitle = "RUN TO GROUND",
		killText = "The camp's dogs never came back in from the woods.",
		feedText = "was run down by dogs in the woods",
		resultText = "Run down by the dogs",
		rewardName = "wild dog",
		agent = AGENT,
		hold = hold,
		onSpot = tactics.onSpot, -- (charge, flank or bolt)
		onHurt = tactics.onHurt, -- (a bullet may send it bolting)
		unreachable = { leave = true }, -- (up on a car roof or a dock post: it paces, then it's gone)
	}
	Game.Minions.define(Pack.KIND, def)
end

-- Debug (night tactic): what every woods dog does on spotting someone from now on.
function Pack.forceTactic(name: any): string
	return if tactics then tactics.force(name) else "auto"
end

-- Round start / end.
function Pack.reset()
	table.clear(states)
	table.clear(leases)
	table.clear(repelHinted)
	if tactics then
		tactics.reset()
	end
end

-- GigglesDebug "night" "pack": every woods dog and what it's doing.
function Pack.describe(): string
	local lines = {}
	for _, m in Pack.dogs() do
		local root = m.PrimaryPart :: BasePart
		local p = targetOf(m)
		local l = leases[m]
		table.insert(
			lines,
			string.format(
				"%s at (%.0f, %.0f) %s → %s%s %s",
				tostring(m:GetAttribute("SpawnId") or m.Name),
				root.Position.X - O.X,
				root.Position.Z - O.Z,
				tostring(m:GetAttribute("MinionState")),
				if p then p.Name else "-",
				if l
					then string.format(" · leased (trail %s%s)", tostring(l.trail), if l.goal then ", walking" else "")
					else "",
				if tactics then tactics.describe(m) else ""
			)
		)
	end
	if #lines == 0 then
		return "no woods dogs out"
	end
	return table.concat(lines, "\n")
end

return Pack
