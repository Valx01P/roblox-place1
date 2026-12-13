-- ModuleScript → Server.Nights.Night1.Enemies
-- Night 1's other things that bite (Game.Minions; the bodies are Server.EnemyRig's, stand-ins until
-- they're imported). Each turns up once a round, at a place or a moment (init.luau wires the
-- events), and its body stays where it fell.
--   • SchoolRat ("rat"): packs in the school's dark corners: out of the maintenance shed when its
--     padlock comes off, the kitchen cupboards when someone opens them, the restroom stalls when
--     someone walks in, and from behind the boiler once the generator starts its racket. One bat
--     hit, fast, small bites, and a squeal too quiet to carry far (it rarely brings the teacher).
--     A flashlight beam SCATTERS them for a moment (then they're used to it for a few seconds):
--     a friend's light buys the one with the bat some room. Alone, a small pack is a few swings.
--   • HallCreep: the tall thin thing in the halls, out once the lights come back on (a second one
--     when the call goes out, with three or more of you). It hunts by sight and it's patient: it
--     stops to watch you first, and a crouched, dark shape far down the hall is nothing to it. It
--     won't follow you out of the school. Nine hits; blade fingers (34 a strike, often knocks you
--     flat). It HATES light: a beam on it pins it where it stands (no moving, no striking). Out of
--     the beam it stays stunned a moment, then slinks off into the dark, waits, and comes back
--     round at you. Co-op: one keeps it pinned, one bats it. Solo: pin it close, switch to the bat
--     while it's stunned, and get the light back on it when it comes again.
--   • ForestCreep ("grinner"): the gaunt grinning thing on long legs in the woods. A few lurk in
--     dens off the trails from the start (Enemies.dens), one waits by the creek at the
--     footbridge, and one finds whoever goes back out into the woods once the school is open.
--     Once the child starts counting out in the woods, they STALK (Minions' stalk): each trails
--     one of you out of sight, tree to tree, closing in; you hear it first (rustles, soft steps,
--     a branch cracking: Minions' warn). It comes for you when you're close, when you stand still
--     in the open too long, or when it's done waiting. A torch beam on it out past ~26 studs
--     drives it back into the trees (three times; the fourth, it charges). Hiding, a bush, a
--     seat, the schoolyard, the school or a lantern's pool makes it give up on you for a while.
--     When it spots you, you never know what it'll do (grinSpot): come straight in (close up,
--     mostly), FLANK you (break off as if it's leaving, circle wide out of sight and creep in
--     from behind, quiet; turn and catch it at it and it comes, or melts away), or BOLT. A
--     bullet that hits it may send it bolting too (grinHurt). A little slower than your sprint,
--     in bursts: it lopes, stops to look, lopes (no stops once it's on you); keep running and you
--     get away. Up where it can't reach you (the bus roof), it paces below, then goes (Minions'
--     Out of reach). Twelve hits (by mode), it bites hard and now and then knocks you flat; the
--     first blow in a while staggers it, the rest it shrugs off. Seized, you can still swing or
--     shoot: a hit breaks it off. When it comes it SHRIEKS, and the teacher hears that.
--     A kid's shriek out in the woods brings the nearest two (Minions' answersShriek), and the
--     hall creep answers one in the school. The big ones drop rounds and coins when they die.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Layout = require(ReplicatedStorage.Shared.Nights.Night1).Layout
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Classmates = require(script.Parent.Classmates)

local Enemies = {}
Enemies.RAT = "SchoolRat"
Enemies.HALL = "HallCreep"
Enemies.FOREST = "ForestCreep"
-- (Night1/Bigfoot sets it: called with the body and its killer when a grinner goes down.)
Enemies.onGrinnerDeath = nil :: ((Model, Player?) -> ())?

local Game

-- Rats: a beam this close (and this wide) scatters them, this far, for a moment.
local RAT_LIGHT = Config.FlashlightRange * 0.5
local RAT_CONE = math.cos(math.rad(28))
local RAT_FLEE = 13
local RAT_FLEE_SPEED = 21
local RAT_BRAVE = 2.5 -- after a scatter, this long before a beam scatters them again
local RAT_SIZE = Vector3.new(1.2, 0.8, 1.2)
-- The hall creep: a beam this far pins it; this long stunned after it leaves the beam.
local HALL_LIGHT = Config.FlashlightRange * 0.75
local HALL_CONE = math.cos(math.rad(22))
local HALL_DAZE = 1.4
local HALL_SLINK = 15 -- how fast it slinks off into the dark
local HALL_AGENT = { AgentRadius = 1.3, AgentHeight = 7.5, AgentCanJump = false, WaypointSpacing = 4 }
-- (Corridor spots it can come out at: the one farthest from all of you.)
local HALL_SPOTS = {
	Vector3.new(108, 0, 0),
	Vector3.new(78, 0, 1),
	Vector3.new(52, 0, -1),
	Vector3.new(-22, 0, 1),
	Vector3.new(-62, 0, -1),
	Vector3.new(-110, 0, 0),
}
local CREEP_SIZE = Vector3.new(2.6, 6.5, 2.6)
-- The grinner: its health by mode, and where its dens go (off the trails, apart, away from the
-- crash and the schoolyard).
-- (Six pistol hits to the body on any mode: Config.Guns.Pistol.Damage 2. Fewer to the head.)
local GRIN_HEALTH = { Easy = 10, Medium = 12, Hard = 12 }
-- Its pace: its fastest is a little under your sprint (Config.RunSpeed 20; a walk is 12), so
-- whoever keeps running (stamina; a candy bar refills it) gets away, and at a walk it has you.
-- Trailing you it goes GRIN_TRAIL (x1.4 catching up, still under a sprint).
local GRIN_SPEED = 18
local GRIN_TRAIL = 13
local GRIN_REAR = 1.4 -- it rears up and screams this long before it first comes in
-- What it does when it spots you (grinSpot): come straight in ("charge"), "flank" or "flee", by
-- how far off you are (close: under 10 studs; near: under TACTIC_NEAR). The one it picked last
-- time has TACTIC_REPEAT of its weight, so it's never the same thing over and over.
local TACTIC_NEAR = 22
local TACTICS = {
	close = { charge = 0.7, flank = 0.15, flee = 0.15 },
	near = { charge = 0.55, flank = 0.25, flee = 0.2 },
	far = { charge = 0.15, flank = 0.6, flee = 0.25 },
}
local TACTIC_REPEAT = 0.5
local TACTIC_NAMES = { "charge", "flank", "flee" }
local forcedTactic: string? = nil -- (debug: night tactic)
-- Flanking: off as if it's leaving (break) till it's out of your sight, round you wide (circle)
-- to your back, then in from behind (creep), slow and quiet, and it strikes from `strike` studs.
local FLANK = {
	breakDist = 46, -- (how far off from you it heads)
	breakSpeed = 14,
	breakTime = 7,
	radius = 34, -- (how wide it goes round)
	circleSpeed = 16,
	turn = 55, -- (degrees round you per step)
	circleTime = 20,
	behind = 40, -- (within this many degrees of straight behind you: at your back)
	creepSpeed = 10,
	creepCatch = 13.5, -- (creeping after someone walking off)
	creepTime = 14,
	strike = 9,
	seenCone = math.cos(math.rad(38)), -- turn and look right at it (this near the middle of your view)
	seenRange = 80,
	seenTime = 0.2,
	seenCharge = 0.55, -- ...and it comes for you then and there; else it melts back into the trees
	bump = 8, -- anyone walking right into it: it strikes them
	maxTime = 45,
}
-- Bolting: off out of everyone's sight, and it lets them be a while (Minions.forget). Every
-- bullet that hits it has SHOT_FLEE of a chance to send it off (a bat never does).
local FLEE = { dist = 60, speed = GRIN_SPEED, time = 8, gone = 45, forget = 25 }
local SHOT_FLEE = 0.2
local DEN_OFF_TRAIL = { 28, 48 }
local DEN_SPACING = 150
local DEN_FROM_SPAWN = 170
local DEN_FROM_YARD = 60

local forestDef: { [string]: any } = {}
-- On once the woods counting has started (init.luau): the grinners trail you.
local stalking = false
local repelHinted: { [Player]: boolean } = {}

-- Night1/Attention's hold on the grinners (Enemies.direct / lease / drive, below). A leased grinner
-- is walked to `goal` (forestHold) and trails anyone only if `trail`; while Attention runs
-- (`directed`), the unleased ones trail nobody (debug spawns excepted).
type Lease = { trail: boolean, goal: Vector3?, speed: number }
local leases: { [Model]: Lease } = {}
local directed = false
local gatedCfg: { [string]: any }? = nil -- (the stalk table whose `when` has the gate in it)
local FOREST_AGENT = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false, WaypointSpacing = 4 }
-- Outrunning one: this far off (past where it hears your running feet: Sprint 45 x hearing 0.8)
-- and out of its sight this long (longer with your torch on), and it's lost you. For a moment
-- you count as in a refuge (`shaken`), so Minions has it give up on you (and head home).
local SHAKE_GAP = 40
local SHAKE_TIME = 1.5
local SHAKE_TIME_LIT = 2.6
local SHAKE_PULSE = 0.5
local shaken: { [Player]: number } = {}
local fled: { [Player]: number } = {} -- when each last shook one off (Attention's grace)
local CUE_VOLUME = { rustle = 0.85, step = 0.9, brush = 1, crack = 1.3, run = 1.2 } -- (as Minions)

-- Per-model behaviour state (cleared every round; Minions keeps the rest).
type State = { [string]: any }
local states: { [Model]: State } = {}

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

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function sfx(name: string, where: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

local function setFrozen(model: Model, on: boolean)
	if model:GetAttribute("Frozen") ~= on then
		model:SetAttribute("Frozen", on)
	end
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

-- Walk a held minion to `goal`: straight when the way is clear, else along a path (its own).
local function walk(s: State, model: Model, goal: Vector3, speed: number, t: number, agent: { [string]: any })
	local root = model.PrimaryPart :: BasePart
	refreshRays()
	if clearLine(root.Position, goal) then
		steer(model, goal, speed)
		return
	end
	local w = s.walk
	if not w then
		w = { path = PathfindingService:CreatePath(agent), points = {}, i = 0, nextAt = 0, busy = false }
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

-- A point up to `dist` away from `light`, as far as the way is clear (a little to either side if
-- straight back is a wall).
local FLEE_ANGLES = { 0, 30, -30, 60, -60, 95, -95 }
local function fleePoint(here: Vector3, light: Vector3, dist: number): Vector3
	local away = flat(here - light)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	local jitter = (math.random() - 0.5) * 0.6
	local best, bestScore = here, -math.huge
	for _, deg in FLEE_ANGLES do
		local a = math.rad(deg) + jitter
		local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(away)
		local hit = workspace:Raycast(here, dir * dist, rayParams)
		local len = if hit then (hit.Position - here).Magnitude - 1.5 else dist
		local score = len + math.cos(a) * dist * 0.5
		if len > 2 and score > bestScore then
			best, bestScore = here + dir * len, score
		end
	end
	return best
end

-- Rats ----------------------------------------------------------------------------------------------

local function ratHold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root or not Game then
		return false
	end
	local s = st(model)
	if s.mode == "scatter" then
		if t < s.untilT then
			steer(model, s.goal, RAT_FLEE_SPEED)
			return true
		end
		s.mode = nil
		s.braveUntil = t + RAT_BRAVE
	end
	if t < (s.braveUntil or 0) then
		return false
	end
	local _, _, head = Classmates.beamOn(model, RAT_LIGHT, RAT_CONE, 0.4)
	if not head then
		return false
	end
	-- Caught in the light: they bolt, every which way away from it.
	refreshRays()
	s.mode = "scatter"
	s.untilT = t + rand(1.2, 2.1)
	s.goal = fleePoint(root.Position, head.Position, RAT_FLEE)
	if math.random() < 0.4 then
		sfx("N1RatAlert", root.Position, { Volume = 0.4, PlaybackSpeed = rand(1.05, 1.3) })
	end
	steer(model, s.goal, RAT_FLEE_SPEED)
	return true
end

-- The hall creep ------------------------------------------------------------------------------------

-- Somewhere to slink off to, away from whoever lit it: a patrol point farther from them, best
-- one they can't see (round a corner, into a dark room). Else straight back from the light.
local function slinkPoint(root: BasePart, from: Vector3): Vector3
	local here = root.Position
	local best, bestScore = nil, -math.huge
	for _, p in Game.Map.School.PatrolPoints or {} do
		local d = flat(p - here).Magnitude
		if d > 12 and d < 70 then
			local gain = flat(p - from).Magnitude - flat(here - from).Magnitude
			if gain > 6 then
				local score = gain - d * 0.3
				if not clearLine(from, p) then
					score += 25
				end
				if score > bestScore then
					best, bestScore = p, score
				end
			end
		end
	end
	return best or fleePoint(here, from, 20)
end

local function anyoneWithin(pos: Vector3, r: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local pr = Game.Survivors.root(p)
		if pr and (pr.Position - pos).Magnitude < r then
			return true
		end
	end
	return false
end

-- It hunts by sight: crouched, light off, not running, and far enough down the hall, you're
-- just another shape in the dark.
local function unseen(p: Player, dist: number): boolean
	return dist > 18
		and p:GetAttribute("Crouching") == true
		and not p:GetAttribute("FlashlightOn")
		and not p:GetAttribute("Sprinting")
end

local function hallHold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root or not Game then
		return false
	end
	local s = st(model)
	-- Light: pinned where it stands, for as long as the beam stays on it.
	local _, _, head = Classmates.beamOn(model, HALL_LIGHT, HALL_CONE, 2)
	if head then
		if s.mode ~= "pinned" then
			s.mode = "pinned"
			-- It flinches back from the light.
			local away = flat(root.Position - head.Position)
			if away.Magnitude > 0.1 then
				root.AssemblyLinearVelocity = away.Unit * 9 + Vector3.new(0, 2, 0)
			end
			if t > (s.hissAt or 0) then
				s.hissAt = t + 3
				sfx("N1CreepHiss", root.Position + Vector3.new(0, 5, 0), { Volume = 0.8, PlaybackSpeed = 0.85 })
			end
		end
		s.litAt = t
		s.lightFrom = head.Position
		setFrozen(model, true)
		return true
	end
	if s.mode == "pinned" then
		if t - (s.litAt or 0) < HALL_DAZE then
			return true -- still stunned
		end
		-- Out of the light: off into the dark, to come back round.
		setFrozen(model, false)
		refreshRays()
		s.mode = "slink"
		s.untilT = t + 5
		s.goal = slinkPoint(root, s.lightFrom or root.Position)
	end
	if s.mode == "slink" then
		if t < s.untilT and s.goal and flat(s.goal - root.Position).Magnitude > 3 then
			walk(s, model, s.goal, HALL_SLINK, t, HALL_AGENT)
			return true
		end
		s.mode = "lurk"
		s.untilT = t + rand(2.5, 4.5)
		s.skipWatch = true
	end
	if s.mode == "lurk" then
		-- (Standing still in the dark. Walk right up to it and it's on you.)
		if t < s.untilT and not anyoneWithin(root.Position, 8) then
			return true
		end
		s.mode = nil
		if s.skipWatch then
			s.skipWatch = nil
			s.noWatchUntil = t + 6
		end
	end
	if s.mode == "home" then
		if s.home and t < s.untilT and flat(s.home - root.Position).Magnitude > 6 then
			walk(s, model, s.home, 12, t, HALL_AGENT)
			return true
		end
		s.mode = nil
	end
	if s.mode == "watch" then
		local p: Player? = s.watching
		local r = p and Game.Survivors.isAlive(p) and Game.Survivors.root(p) or nil
		if p and r and t < s.untilT then
			local d = (r.Position - root.Position).Magnitude
			if d >= 11 then
				face(root, r.Position)
				return true
			end
		end
		s.mode = nil
		s.noWatchUntil = t + 8
	end

	-- Free: Minions hunts. Spotting someone new it stops to watch them first.
	local target, tr = targetOf(model)
	local tid = if target then target.UserId else 0
	local fresh = tid ~= (s.lastTid or 0)
	s.lastTid = tid
	if not target or not tr then
		return false
	end
	-- It won't follow anyone out of the school: back to its halls, to wait.
	if s.home and Game.Map.isInsideSchool(root.Position) and not Game.Map.isInsideSchool(tr.Position) then
		s.mode = "home"
		s.untilT = t + 10
		return true
	end
	local d = (tr.Position - root.Position).Magnitude
	if unseen(target, d) then
		s.mode = "lurk"
		s.untilT = t + rand(2.5, 4)
		return true
	end
	if fresh and d > 16 and t >= (s.noWatchUntil or 0) then
		s.mode = "watch"
		s.watching = target
		s.untilT = t + rand(1.8, 3)
		face(root, tr.Position)
		return true
	end
	return false
end

-- The woods creep -----------------------------------------------------------------------------------

-- Mid-chase: has its quarry got far enough off, out of its sight, for long enough? Then it's lost
-- them (true): they're `shaken` for a moment, so Minions has it give up on them this very tick.
-- (Not while another of them is right there with them.)
local function shakeOff(model: Model, root: BasePart, s: State, t: number): boolean
	local p, tr = targetOf(model)
	-- (Hidden: Minions has it at the door of a hide that locks, or giving up at any other.)
	if not p or not tr or p:GetAttribute("Hidden") == true then
		s.lostSince = nil
		return false
	end
	refreshRays()
	local eye = tr.Position + Vector3.new(0, 1.5, 0)
	if (tr.Position - root.Position).Magnitude < SHAKE_GAP or clearLine(root.Position + Vector3.new(0, 2, 0), eye) then
		s.lostSince = nil
		return false
	end
	s.lostSince = s.lostSince or t
	if t - s.lostSince < (if p:GetAttribute("FlashlightOn") then SHAKE_TIME_LIT else SHAKE_TIME) then
		return false
	end
	s.lostSince = nil
	for _, other in Enemies.grinners() do
		local o = other.PrimaryPart
		if
			other ~= model
			and o
			and (o.Position - tr.Position).Magnitude < SHAKE_GAP * 0.75
			and clearLine(o.Position + Vector3.new(0, 2, 0), eye)
		then
			return false
		end
	end
	local now = os.clock()
	shaken[p] = now + SHAKE_PULSE
	fled[p] = now
	s.pauseUntil = nil
	s.burstUntil = nil
	return true
end

-- When it spots you: charge, flank or flee ---------------------------------------------------------
-- Minions asks (forestDef.onSpot = grinSpot) whenever a grinner has just spotted someone it isn't
-- after, and it rolls TACTICS (by how far off they are; never the same thing over and over):
--   charge: Minions' chase, as ever: it rears up and screams (forestHold), then comes in bursts.
--   flank: it breaks off as if it's leaving, slips out of their sight, circles wide round to their
--     back and creeps in, quiet (a soft step now and then, if you're listening), then strikes from
--     a few studs behind them, screaming. Turn and catch it at it and it comes for you then and
--     there, or melts back into the trees (it bolts). Anyone walking right into it, it strikes.
--   flee: it bolts out of everyone's sight and lets them be a while (Minions.forget). Then Minions
--     has it again: it drifts back about its den, and it can come another time.
-- A bullet that hits it can send it bolting too (grinHurt). Its move is st(model).tactic (`mode`
-- for night enemies); forestHold walks it.

local UP = Vector3.new(0, 2, 0)

local function unitFlat(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function inSeat(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function eyeOf(p: Player, r: BasePart): Vector3
	local c = p.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	return if head then head.Position else r.Position + Vector3.new(0, 1.5, 0)
end

-- Where `p` is looking: their body's facing (it turns with the camera), tipped by LookPitch.
local function lookOf(p: Player, r: BasePart): Vector3
	local h = unitFlat(r.CFrame.LookVector, Vector3.zAxis)
	local pitch = p:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		return (h * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)).Unit
	end
	return h
end

-- `p` looking right at it: near the middle of their view, nothing in between.
local function watching(p: Player, r: BasePart, root: BasePart): boolean
	local eye = eyeOf(p, r)
	local chest = root.Position + UP
	local to = chest - eye
	local dist = to.Magnitude
	return dist > 0.1
		and dist < FLANK.seenRange
		and lookOf(p, r):Dot(to.Unit) > FLANK.seenCone
		and clearLine(eye, chest)
end

-- `from` turned toward `to` (both flat units) by at most `maxDeg`, the shorter way round.
local function turnToward(from: Vector3, to: Vector3, maxDeg: number): Vector3
	local a = math.min(math.acos(math.clamp(from:Dot(to), -1, 1)), math.rad(maxDeg))
	local left = CFrame.Angles(0, a, 0):VectorToWorldSpace(from)
	local right = CFrame.Angles(0, -a, 0):VectorToWorldSpace(from)
	return if left:Dot(to) >= right:Dot(to) then left else right
end

local function pickTactic(s: State, dist: number): string
	if forcedTactic then
		return forcedTactic
	end
	local w = if dist < 10 then TACTICS.close elseif dist <= TACTIC_NEAR then TACTICS.near else TACTICS.far
	local weights: { [string]: number } = table.clone(w)
	if s.lastTactic and weights[s.lastTactic] then
		weights[s.lastTactic] *= TACTIC_REPEAT
	end
	local total = 0
	for _, name in TACTIC_NAMES do
		total += weights[name]
	end
	local roll = math.random() * total
	for _, name in TACTIC_NAMES do
		roll -= weights[name]
		if roll <= 0 then
			return name
		end
	end
	return "charge"
end

local function endTactic(s: State)
	s.tactic = nil
	s.mode = nil
end

-- It bolts: away from `from`, out of everyone's sight, and lets `who` be a while.
local function startFlee(model: Model, root: BasePart, s: State, from: Vector3, who: { Player }, t: number)
	for _, p in who do
		Game.Minions.forget(model, p, FLEE.forget)
	end
	refreshRays()
	local here = root.Position
	local away = unitFlat(here - from, -unitFlat(root.CFrame.LookVector, Vector3.zAxis))
	s.tactic = {
		kind = "flee",
		from = from,
		goal = Enemies.woodsSpot(here, away, FLEE.dist, FLEE.gone) or fleePoint(here, from, FLEE.dist),
		untilT = t + FLEE.time,
	}
	s.mode = "flee"
	s.pauseUntil = nil
	s.burstUntil = nil
	Enemies.cue(root, "run") -- (crashing off through the brush)
end

-- It breaks off from `p`: off as if it's leaving, to come round at them from behind.
local function startFlank(root: BasePart, s: State, p: Player, pr: BasePart, t: number)
	local away = unitFlat(root.Position - pr.Position, -unitFlat(lookOf(p, pr), Vector3.zAxis))
	s.tactic = {
		kind = "flank",
		player = p,
		phase = "break",
		started = t,
		since = t,
		lastT = t,
		seen = 0,
		goal = Enemies.woodsSpot(pr.Position, away, FLANK.breakDist, FLANK.breakDist * 0.7)
			or (root.Position + away * 30),
		nextGoal = 0,
		nextCue = t + rand(2, 3.5),
	}
	s.mode = "flank:break"
	s.pauseUntil = nil
	s.burstUntil = nil
	Enemies.cue(root, "rustle", 0.8) -- (it turns away into the leaves)
end

-- The end of a flank: it goes for `p` (Minions' chase, screaming), rearing up `rear` seconds first.
local function strike(model: Model, s: State, p: Player, rear: number)
	endTactic(s)
	s.rearFor = rear
	Game.Minions.engage(model, p)
end

-- A flank, this tick. True: it moved itself; false: Minions has it now (it struck, or let go).
local function flankStep(model: Model, root: BasePart, s: State, tac: { [string]: any }, t: number): boolean
	local dt = math.clamp(t - tac.lastT, 0, 0.3)
	tac.lastT = t
	local p: Player = tac.player
	local pr = if p.Parent and Game.Survivors.isAlive(p) then Game.Survivors.root(p) else nil
	-- Out of its reach now (hidden, sat down, somewhere safe), or it's taken too long: Minions
	-- decides (it gives up on them, or trails them on).
	if
		not pr
		or p:GetAttribute("Hidden")
		or p:GetAttribute("InCutscene")
		or inSeat(p)
		or Enemies.refuge(pr.Position, p)
		or t - tac.started > FLANK.maxTime
	then
		endTactic(s)
		return false
	end
	refreshRays()
	local here = root.Position
	-- Anyone walking right into it while it's sneaking round: it has them. (Not while it's still
	-- turning away: it may have spotted them close up.)
	for _, q in if tac.phase == "break" then {} else Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if
			qr
			and not q:GetAttribute("Hidden")
			and (qr.Position - here).Magnitude < FLANK.bump
			and clearLine(here + UP, qr.Position)
		then
			strike(model, s, q, 0)
			return false
		end
	end
	local dist = (pr.Position - here).Magnitude
	-- Caught at it (they turned and looked right at it): it comes then and there, or it's gone.
	if tac.phase ~= "break" then
		if watching(p, pr, root) then
			tac.seen += dt
			if tac.seen >= FLANK.seenTime then
				if math.random() < FLANK.seenCharge then
					strike(model, s, p, 0.5)
					return false
				end
				startFlee(model, root, s, pr.Position, { p }, t)
				return true
			end
		else
			tac.seen = math.max(0, tac.seen - dt)
		end
	end
	local back = -unitFlat(lookOf(p, pr), Vector3.zAxis)
	local bearing = unitFlat(here - pr.Position, back)
	if tac.phase == "break" then
		local outOfSight = not clearLine(eyeOf(p, pr), here + UP)
		if (outOfSight and dist > 26) or flat(tac.goal - here).Magnitude < 4 or t - tac.since > FLANK.breakTime then
			tac.phase = "circle"
			tac.since = t
			tac.nextGoal = 0
			s.mode = "flank:circle"
		else
			walk(s, model, tac.goal, FLANK.breakSpeed, t, FOREST_AGENT)
			return true
		end
	end
	if tac.phase == "creep" and bearing:Dot(back) < math.cos(math.rad(FLANK.behind + 35)) then
		-- They've turned (without seeing it): round again.
		tac.phase = "circle"
		tac.since = t
		tac.nextGoal = 0
		s.mode = "flank:circle"
	end
	if tac.phase == "circle" then
		if bearing:Dot(back) > math.cos(math.rad(FLANK.behind)) then
			tac.phase = "creep"
			tac.since = t
			s.mode = "flank:creep"
		elseif t - tac.since > FLANK.circleTime then
			-- Never got round them (they kept turning, kept moving): near enough, it comes; else it's gone.
			if dist <= TACTIC_NEAR then
				strike(model, s, p, 0.5)
				return false
			end
			startFlee(model, root, s, pr.Position, { p }, t)
			return true
		else
			if t >= tac.nextGoal or flat(tac.goal - here).Magnitude < 5 then
				-- A step round them toward their back, out of their sight where it can be.
				tac.nextGoal = t + 1
				local dir = turnToward(bearing, back, FLANK.turn)
				tac.goal = Enemies.woodsSpot(pr.Position, dir, FLANK.radius, FLANK.radius * 0.75)
					or (pr.Position + dir * FLANK.radius)
			end
			walk(s, model, tac.goal, FLANK.circleSpeed, t, FOREST_AGENT)
			return true
		end
	end
	-- In from behind, slow and quiet: a soft step now and then, if you're listening.
	if dist <= FLANK.strike then
		strike(model, s, p, 0)
		return false
	end
	if t - tac.since > FLANK.creepTime then
		if dist <= TACTIC_NEAR then
			strike(model, s, p, 0.5)
			return false
		end
		startFlee(model, root, s, pr.Position, { p }, t)
		return true
	end
	if t >= tac.nextCue and dist < 40 then
		tac.nextCue = t + rand(2, 3.4)
		Enemies.cue(root, if math.random() < 0.7 then "step" else "brush", 0.5)
	end
	local speed = if flat(pr.AssemblyLinearVelocity).Magnitude > 6 then FLANK.creepCatch else FLANK.creepSpeed
	walk(s, model, pr.Position, speed, t, FOREST_AGENT)
	return true
end

-- Bolting, this tick. True: it moved itself; false: it's done (gone from everyone's sight).
local function fleeStep(model: Model, root: BasePart, s: State, tac: { [string]: any }, t: number): boolean
	local here = root.Position
	if t >= tac.untilT or (not anyoneWithin(here, FLEE.gone) and not Enemies.seenBySomeone(here + UP, 160)) then
		endTactic(s)
		return false
	end
	if flat(tac.goal - here).Magnitude < 4 then
		refreshRays()
		tac.goal = fleePoint(here, tac.from, FLEE.dist * 0.6) -- (there, and still seen: on, farther)
	end
	walk(s, model, tac.goal, FLEE.speed, t, FOREST_AGENT)
	return true
end

-- Minions' onSpot: it has just spotted `player`. nil: it comes straight in (Minions' chase);
-- "trail": it flanks them; false: it bolts.
local function grinSpot(model: Model, player: Player, why: string?): string | boolean | nil
	local root = model.PrimaryPart
	local pr = if Game then Game.Survivors.root(player) else nil
	if not root or not pr then
		return nil
	end
	if why == "bold" and not forcedTactic then
		return nil -- (one beam too many: that's always straight in)
	end
	local s = st(model)
	local pick = pickTactic(s, (pr.Position - root.Position).Magnitude)
	s.lastTactic = pick
	local t = os.clock()
	if pick == "flank" then
		startFlank(root, s, player, pr, t)
		return "trail"
	elseif pick == "flee" then
		startFlee(model, root, s, pr.Position, { player }, t)
		return false
	end
	return nil
end

-- Minions' onHurt: a hit it lived through. A bullet may send it bolting (SHOT_FLEE), away from
-- whoever fired, instead of pressing on (it still takes the round). One already bolting keeps
-- going under fire; a bat that catches up with it turns it round on you.
local function grinHurt(model: Model, by: Player?, opts: { [string]: any }?)
	local root = model.PrimaryPart
	if not root or not Game then
		return
	end
	local s = st(model)
	local shot = opts ~= nil and opts.source == "Gun"
	local tac = s.tactic
	if tac and tac.kind == "flee" then
		if shot and by then
			Game.Minions.forget(model, by, FLEE.forget)
		else
			endTactic(s)
		end
		return
	end
	if not shot or math.random() >= SHOT_FLEE then
		return -- (forestHold ends a flank it was hit in the middle of: it's on them now)
	end
	local who: { Player } = {}
	local from = root.Position - unitFlat(root.CFrame.LookVector, Vector3.zAxis)
	local br = by and Game.Survivors.root(by)
	if by and br then
		from = br.Position
		table.insert(who, by)
	end
	local victim = targetOf(model) -- (whoever it was going for)
	if victim and victim ~= by then
		table.insert(who, victim)
	end
	s.lastTactic = "flee"
	startFlee(model, root, s, from, who, os.clock())
end

local function forestHold(model: Model, t: number): boolean
	local root = model.PrimaryPart
	if not root or not Game then
		return false
	end
	local s = st(model)
	-- (A blow that staggers it mid-chase doesn't count as a new one.)
	local state = model:GetAttribute("MinionState")
	local chasing = state == "Chase" or (state == "Hurt" and s.wasChasing == true)
	if chasing and not s.wasChasing then
		-- It's coming for you: it rears up and screams (Minions' Alert + shriek) before the first run,
		-- long enough to turn and get a few shots off. (Less, or not at all, at the end of a flank:
		-- `rearFor`, it's right behind you.)
		local rear = s.rearFor or GRIN_REAR
		s.rearFor = nil
		s.pauseUntil = if rear > 0 then t + rear else nil
		s.burstUntil = nil
	end
	s.wasChasing = chasing
	local lease = leases[model]
	-- Its own move (grinSpot, grinHurt) comes first. Bolting goes on whatever else wants it; a
	-- flank ends once it's hit (it's on them now) or Attention calls it off (a walk with no trail).
	local tac = s.tactic
	if tac then
		if tac.kind == "flee" and state ~= "Dead" then
			return fleeStep(model, root, s, tac, t) -- (false: done, Minions has it this tick)
		elseif state == "Dead" or chasing or state == "Hurt" or (lease and lease.goal and not lease.trail) then
			endTactic(s)
		else
			return flankStep(model, root, s, tac, t) -- (false: it struck, or let go)
		end
	end
	-- Pacing about below someone up out of its reach (Minions' Out of reach): Minions has it.
	if Game.Minions.roaming(model) then
		return false
	end
	-- Night1/Attention is walking it somewhere (sent after someone, or off out of earshot), unless
	-- it's on someone now (or hurt: it's about to be): then that's that.
	if lease and lease.goal then
		if chasing or state == "Hurt" or state == "Dead" then
			lease.goal = nil
		else
			s.pauseUntil = nil
			walk(s, model, lease.goal, lease.speed, t, FOREST_AGENT)
			return true
		end
	end
	-- Outrun it: it's lost you (Minions alone would go on blind, then trail you again).
	if chasing then
		if shakeOff(model, root, s, t) then
			return false
		end
	else
		s.lostSince = nil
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
	-- Lope, stop and look, lope. (Once it's on you, it doesn't stop.)
	if chasing then
		s.burstUntil = s.burstUntil or (t + rand(2.4, 3.4))
		if tr and flat(tr.Position - root.Position).Magnitude < 7 then
			s.burstUntil = math.max(s.burstUntil, t + 0.6)
		elseif t >= s.burstUntil then
			s.burstUntil = nil
			s.pauseUntil = t + rand(0.7, 1.05)
			return true
		end
	else
		s.burstUntil = nil
	end
	return false
end

-- Where the grinners won't follow you: the schoolyard behind its wall, the school, and the pools
-- of the lanterns, the campsite's embers and the road's sodium lamp.
local pools: { { at: Vector3, r: number, light: Light } }? = nil

local function lightPools(): { { at: Vector3, r: number, light: Light } }
	if pools then
		return pools
	end
	local list = {}
	local woods = Game.Map.Woods
	local model = woods and woods.Model
	for _, l in if model then model:GetDescendants() else {} do
		local holder = l.Parent
		if holder and holder:IsA("BasePart") then
			if l:IsA("PointLight") and (l.Name == "LanternLight" or l.Name == "EmberGlow") then
				table.insert(list, { at = holder.Position, r = math.max(8, l.Range * 0.6), light = l })
			elseif l:IsA("SpotLight") and holder.Name == "SodiumLamp" then
				table.insert(list, { at = holder.Position, r = 16, light = l })
			end
		end
	end
	pools = list
	return list
end

function Enemies.refuge(pos: Vector3, player: Player?): boolean
	if player and (shaken[player] or 0) > os.clock() then
		return true -- (they've just outrun one: every grinner on them lets them go)
	end
	local yard = Game.Map.Woods.Yard
	if yard and pos.X > yard.minX and pos.X < yard.maxX and pos.Z > yard.minZ and pos.Z < yard.maxZ then
		return true
	end
	if Game.Map.isInsideSchool and Game.Map.isInsideSchool(pos) then
		return true
	end
	for _, pool in lightPools() do
		if pool.light.Enabled and flat(pos - pool.at).Magnitude < pool.r then
			return true
		end
	end
	return false
end

function Enemies.setStalking(on: boolean)
	stalking = on
end

function Enemies.isStalking(): boolean
	return stalking
end

-- Placing them -------------------------------------------------------------------------------------

local dropParams = RaycastParams.new()
dropParams.FilterType = Enum.RaycastFilterType.Exclude
dropParams.IgnoreWater = true
local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.IgnoreWater = false
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

-- Whatever's under `p` (a floor, the ground), looking down from `up` studs above it.
local function ground(p: Vector3, up: number): Vector3?
	dropParams.FilterDescendantsInstances = ignoreList()
	local hit = workspace:Raycast(p + Vector3.new(0, up, 0), Vector3.new(0, -(up + 14), 0), dropParams)
	return if hit then hit.Position else nil
end

-- The woods floor at (x, z), from high above (through any canopy); nil in water.
local function terrainGround(p: Vector3): Vector3?
	terrainParams.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(p.X, 400, p.Z), Vector3.new(0, -800, 0), terrainParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

-- Nothing solid where a body of `size` would stand on `feet`.
local function roomFor(feet: Vector3, size: Vector3): boolean
	local list = ignoreList()
	table.insert(list, workspace.Terrain)
	overlap.FilterDescendantsInstances = list
	local box = CFrame.new(feet + Vector3.new(0, size.Y / 2 + 0.4, 0))
	return #workspace:GetPartBoundsInBox(box, size, overlap) == 0
end

-- One `kind` standing on `feet` (facing `toward`), once a round per `id`.
function Enemies.spawnAt(id: string, kind: string, feet: Vector3, toward: Vector3?): Model?
	local cf = CFrame.new(feet) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	if toward and flat(toward - feet).Magnitude > 0.5 then
		cf = CFrame.lookAt(feet, Vector3.new(toward.X, feet.Y, toward.Z))
	end
	local m = Game.Minions.spawnOnce(id, kind, cf)
	if m then
		-- (Night1/Attention: which one it is, and where its den is.)
		m:SetAttribute("SpawnId", id)
		m:SetAttribute("Home", feet)
	end
	return m
end

-- A pack of `n` around `at` (each on whatever floor is under it, clear of furniture).
function Enemies.pack(id: string, kind: string, at: Vector3, n: number, spread: number, size: Vector3?): { Model }
	local out = {}
	local box = size or RAT_SIZE
	for k = 1, n do
		local feet: Vector3? = nil
		for _ = 1, 6 do
			local a = math.random() * math.pi * 2
			local r = spread * math.sqrt(math.random())
			local g = ground(at + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 2)
			if g and roomFor(g, box) then
				feet = g
				break
			end
		end
		local m = Enemies.spawnAt(id .. ":" .. k, kind, feet or ground(at, 2) or at, nil)
		if m then
			table.insert(out, m)
		end
	end
	return out
end

function Enemies.rats(id: string, at: Vector3, n: number, spread: number): { Model }
	return Enemies.pack(id, Enemies.RAT, at, n, spread, RAT_SIZE)
end

-- A corridor spot for the hall creep: the one farthest from all of you (best of all where none of
-- you can see it). Returns (feet, the nearest of you).
function Enemies.hallSpot(): (Vector3?, Vector3?)
	local floor = Game.Map.School.Floor or 0.6
	refreshRays()
	local best, bestScore, toward = nil, -math.huge, nil
	for _, s in HALL_SPOTS do
		local p = Vector3.new(s.X, floor, s.Z)
		local near, nearAt, seen = math.huge, nil, false
		for _, pl in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(pl)
			if r then
				local d = (r.Position - p).Magnitude
				if d < near then
					near, nearAt = d, r.Position
				end
				if d < 100 and clearLine(r.Position, p + Vector3.new(0, 4, 0)) then
					seen = true
				end
			end
		end
		local score = math.min(near, 160) - (if seen then 60 else 0) - (if near < 28 then 400 else 0)
		if score > bestScore then
			best, bestScore, toward = p, score, nearAt
		end
	end
	if not best then
		return nil, nil
	end
	return ground(best, 3) or best, toward
end

-- Which side of the creek `p` is on (+1 / -1), by the nearest stretch of it.
local function creekSide(p: Vector3): number
	local creek = Layout.Creek
	local bestD, side = math.huge, 1
	for i = 1, #creek - 1 do
		local a, b = creek[i], creek[i + 1]
		local ab = flat(b - a)
		local ap = flat(p - a)
		local k = math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1)
		local d = (ap - ab * k).Magnitude
		if d < bestD then
			bestD = d
			side = if ab:Cross(ap).Y >= 0 then 1 else -1
		end
	end
	return side
end

-- A spot on a trail across the creek from `from`, ~45 studs past the footbridge.
function Enemies.creekSpot(bridge: Vector3, from: Vector3): Vector3?
	local side = creekSide(from)
	local best, bestErr = nil, math.huge
	for _, seg in Game.Map.Woods.Trails or {} do
		local a, b = seg[1], seg[2]
		local len = flat(b - a).Magnitude
		if len < 1 then
			continue
		end
		for k = 0, math.floor(len / 4) do
			local p = a + (b - a) * math.min(1, k * 4 / len)
			local d = flat(p - bridge).Magnitude
			local err = math.abs(d - 46)
			if d > 36 and d < 58 and err < bestErr and creekSide(p) ~= side then
				local g = terrainGround(p)
				if g and roomFor(g, CREEP_SIZE) then
					best, bestErr = g, err
				end
			end
		end
	end
	return best
end

-- A spot in a landmark's clearing, on the far side from whoever's coming (`from`).
function Enemies.landmarkSpot(base: CFrame, radius: number, from: Vector3): Vector3?
	local c = base.Position
	local away = flat(c - from)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
	for _, deg in { 0, 25, -25, 50, -50, 80, -80, 120, -120, 180 } do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(away)
		for _, frac in { 0.55, 0.35, 0.8 } do
			local g = terrainGround(c + dir * radius * frac)
			if g and roomFor(g, CREEP_SIZE) then
				return g
			end
		end
	end
	return nil
end

-- Somewhere `dist` in front of `player` on the ground (debug spawns).
function Enemies.ahead(player: Player, dist: number, side: number?): Vector3?
	local r = Game.Survivors.root(player)
	if not r then
		return nil
	end
	local p = (r.CFrame * CFrame.new(side or 0, 0, -dist)).Position
	return ground(p, 6) or terrainGround(p)
end

-- Somewhere on the woods floor about `dist` behind `player` (a little to either side if that's
-- in a tree): debug spawns of a stalker.
function Enemies.behind(player: Player, dist: number): Vector3?
	local r = Game.Survivors.root(player)
	if not r then
		return nil
	end
	for _, deg in { 0, 30, -30, 60, -60, 100, -100 } do
		local p = (r.CFrame * CFrame.Angles(0, math.rad(180 + deg), 0) * CFrame.new(0, 0, -dist)).Position
		local g = terrainGround(p)
		if g and roomFor(g, CREEP_SIZE) then
			return g
		end
	end
	return nil
end

-- `n` dens for the grinners: on the woods floor 28–48 studs off a trail (in the trees, where you
-- pass by), 150+ apart, well away from the crash, the schoolyard and the landmarks' clearings.
function Enemies.denSpots(n: number): { Vector3 }
	local woods = Game.Map.Woods
	local trails = woods.Trails or {}
	local yard = woods.Yard
	local edge = (woods.World or Layout.World) - 30
	local out = {}
	if #trails == 0 then
		return out
	end
	for _ = 1, 400 do
		if #out >= n then
			break
		end
		local seg = trails[math.random(1, #trails)]
		local ab = flat(seg[2] - seg[1])
		if ab.Magnitude < 24 then
			continue
		end
		local dir = ab.Unit
		local side = if math.random() < 0.5 then 1 else -1
		local p = seg[1]:Lerp(seg[2], rand(0.15, 0.85))
			+ Vector3.new(-dir.Z, 0, dir.X) * side * rand(DEN_OFF_TRAIL[1], DEN_OFF_TRAIL[2])
		local ok = math.abs(p.X) < edge and math.abs(p.Z) < edge
		if
			ok
			and yard
			and p.X > yard.minX - DEN_FROM_YARD
			and p.X < yard.maxX + DEN_FROM_YARD
			and p.Z > yard.minZ - DEN_FROM_YARD
			and p.Z < yard.maxZ + DEN_FROM_YARD
		then
			ok = false
		end
		if ok then
			for _, cf in woods.Spawns or {} do
				if flat(cf.Position - p).Magnitude < DEN_FROM_SPAWN then
					ok = false
					break
				end
			end
		end
		if ok then
			for name, base in woods.Landmarks or {} do
				local info = woods.LandmarkInfo and woods.LandmarkInfo[name]
				if flat(base.Position - p).Magnitude < (if info then info[4] else 20) + 18 then
					ok = false
					break
				end
			end
		end
		if ok then
			for _, q in out do
				if flat(q - p).Magnitude < DEN_SPACING then
					ok = false
					break
				end
			end
		end
		if ok then
			local g = terrainGround(p)
			if g and roomFor(g, CREEP_SIZE) and not Enemies.refuge(g, nil) then
				table.insert(out, g)
			end
		end
	end
	return out
end

-- The grinners in their dens (once a round each): returns how many came out.
function Enemies.dens(n: number): number
	local made = 0
	for k, at in Enemies.denSpots(n) do
		if Enemies.spawnAt("Den:" .. k, Enemies.FOREST, at, nil) then
			made += 1
		end
	end
	return made
end

-- Night1/Attention's levers ------------------------------------------------------------------------
-- Attention.luau decides who's after whom. It leases a grinner, walks it somewhere (Minions has a
-- held one stand still; forestHold walks it, so Minions' own cues are silent meanwhile and
-- Attention plays them through Enemies.cue), and says whether it may trail anyone (a gate in its
-- stalk's `when`). While Attention runs (Enemies.direct(true)) the unleased grinners trail nobody:
-- they wait about their dens (and still go for anyone who walks up to them). "Debug:" spawns
-- (night enemy / night stalker) keep the old rule: the counting.

-- nil = the def's own `when` (the counting).
local function gate(model: Model): boolean?
	local l = leases[model]
	if l then
		return l.trail
	end
	if not directed or Enemies.isDebug(model) then
		return nil
	end
	return false
end

function Enemies.direct(on: boolean)
	local cfg = forestDef.stalk
	if on and type(cfg) == "table" and cfg ~= gatedCfg then
		gatedCfg = cfg
		local base = cfg.when
		cfg.when = function(model: Model): boolean
			local g = gate(model)
			if g ~= nil then
				return g
			end
			return if type(base) == "function" then base(model) == true else true
		end
	end
	if directed and not on then
		table.clear(leases)
	end
	directed = on
end

function Enemies.lease(model: Model): Lease
	local l = leases[model]
	if not l then
		l = { trail = false, goal = nil, speed = 15 }
		leases[model] = l
	end
	return l
end

-- Walk it to `goal` at `speed` (nil: let it be, Minions has it). Dropped as soon as it's on someone.
function Enemies.drive(model: Model, goal: Vector3?, speed: number?)
	local l = Enemies.lease(model)
	l.goal = goal
	l.speed = speed or l.speed
end

function Enemies.setTrail(model: Model, on: boolean)
	Enemies.lease(model).trail = on
end

function Enemies.free(model: Model)
	leases[model] = nil
end

function Enemies.leased(model: Model): boolean
	return leases[model] ~= nil
end

function Enemies.isDebug(model: Model): boolean
	local id = model:GetAttribute("SpawnId")
	return typeof(id) == "string" and string.sub(id, 1, 6) == "Debug:"
end

-- Every grinner still on its feet.
function Enemies.grinners(): { Model }
	local out = {}
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if
			m:IsA("Model")
			and m.PrimaryPart
			and m:GetAttribute("Minion") == Enemies.FOREST
			and m:GetAttribute("MinionState") ~= "Dead"
		then
			table.insert(out, m)
		end
	end
	return out
end

-- Gone (it walked off out of earshot): Minions drops it on its next tick.
function Enemies.despawn(model: Model)
	leases[model] = nil
	states[model] = nil
	model:Destroy()
end

-- When `player` last outran one (forestHold), if ever this round.
function Enemies.fledAt(player: Player): number?
	return fled[player]
end

-- One of the grinner's warning sounds (its def's `warn` lists, as Minions plays them): from a
-- point, or from a part (it moves with it). `volume` scales it; `maxDistance` is its roll-off.
function Enemies.cue(where: Vector3 | BasePart, kind: string, volume: number?, maxDistance: number?)
	local w = forestDef.warn
	if type(w) ~= "table" then
		return
	end
	local list = w[kind] or w.rustle
	if type(list) ~= "table" or #list == 0 then
		return
	end
	Net.Event:FireAllClients("Sfx", list[math.random(1, #list)], where, {
		Volume = (CUE_VOLUME[kind] or 0.9) * (w.volume or 1) * (volume or 1),
		PlaybackSpeed = (w.pitch or 1) * rand(0.92, 1.06),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = w.near or 14,
		RollOffMaxDistance = maxDistance or ((w.range or 100) + 15),
	})
end

-- The woods floor under `p` (nil in water).
function Enemies.groundAt(p: Vector3): Vector3?
	return terrainGround(p)
end

-- Nothing in the world between `a` and `b` (people, minions and the monster don't count).
function Enemies.canSee(a: Vector3, b: Vector3): boolean
	refreshRays()
	return clearLine(a, b)
end

-- Can any survivor within `range` see `pos`?
function Enemies.seenBySomeone(pos: Vector3, range: number): boolean
	refreshRays()
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - pos).Magnitude < range and clearLine(r.Position + Vector3.new(0, 1.5, 0), pos) then
			return true
		end
	end
	return false
end

-- A spot on the woods floor about `dist` from `origin` along `base` (or a little either side): room
-- to stand, not in a refuge or the water, inside the woods, at least `clear` from every survivor,
-- and best of all where none of them can see it. nil: nowhere fits.
local SPOT_ANGLES = { 0, 25, -25, 50, -50, 80, -80, 115, -115, 150, -150, 180 }
local SPOT_STRETCH = { 1, 0.85, 1.2 }
function Enemies.woodsSpot(origin: Vector3, base: Vector3, dist: number, clear: number): Vector3?
	local edge = (Game.Map.Woods.World or Layout.World) - 30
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
			local g = if math.abs(q.X) < edge and math.abs(q.Z) < edge then terrainGround(q) else nil
			if g and not Enemies.refuge(g, nil) and roomFor(g, CREEP_SIZE) then
				local ok, seen = true, false
				refreshRays()
				for _, e in eyes do
					local gap = flat(g - e).Magnitude
					if gap < clear then
						ok = false
						break
					elseif gap < 240 and clearLine(e, g + Vector3.new(0, 3.5, 0)) then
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

-- Definitions --------------------------------------------------------------------------------------

function Enemies.define(game_)
	Game = game_
	Game.Minions.define(Enemies.RAT, {
		build = EnemyRig.builder("Rat"),
		onSpawn = EnemyRig.animate, -- (no-op on the rat's pieces: client/EnemyFX animates them)
		health = 1,
		speed = 17,
		wander = 4,
		sight = 26,
		hearing = 0.6,
		reach = 2.6,
		damage = 6,
		biteCooldown = 0.9,
		knock = 0,
		knockback = 1,
		shriek = 18, -- a squeal: only the teacher close by hears it
		leash = 55,
		-- (no `drops`: a rat has nothing on it)
		sounds = { Alert = "N1RatAlert", Bite = "N1RatBite", Hit = "N1RatHit", Die = "N1RatDie" },
		killTitle = "GNAWED",
		killText = "Nobody's fed Willow Creek's rats since 1987.",
		feedText = "was swarmed by rats in the dark",
		resultText = "Eaten by rats",
		rewardName = "rat",
		agent = { AgentRadius = 0.7, AgentHeight = 1.4, AgentCanJump = false },
		hold = ratHold,
	})
	Game.Minions.define(Enemies.HALL, {
		build = EnemyRig.builder("HallCreep"),
		onSpawn = function(m: Model)
			st(m).home = m:GetPivot().Position
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 9,
		speed = 17, -- quicker than a walk; a sprint gets away from it
		wander = 4,
		sight = 70, -- the length of a hall
		hearing = 0.35,
		reach = 5,
		damage = 34,
		biteCooldown = 1.35,
		knock = 0.55,
		knockback = 0.15,
		stagger = 0.4,
		poise = 1.4, -- (the first blow stops it; batting away at it after that doesn't)
		finisher = { lift = 2.2, reach = 2.6, time = 2.1 }, -- lifts you by the throat
		shriek = 0, -- it doesn't make a sound
		-- A kid screaming in the school brings it (never outside: it keeps to its halls).
		answersShriek = function(_m: Model, at: Vector3): boolean
			return Game.Map.isInsideSchool(at)
		end,
		answerRange = 110,
		drops = { ammo = { 0.7, 3, 5 }, coins = { 0.6, 3, 6 } },
		leash = 260,
		voice = 0.84, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N1CreepHiss", Bite = "N1CreepSlash", Hit = "N1CreepHit", Die = "N1CreepDie" },
		killTitle = "OPENED UP",
		killText = "It was in the hall all along. You never put a light on it.",
		feedText = "was cut down by something tall in the halls",
		resultText = "Cut down in the halls",
		rewardName = "hall stalker",
		agent = HALL_AGENT,
		hold = hallHold,
	})
	forestDef = {
		build = EnemyRig.builder("ForestCreep"),
		onSpawn = function(m: Model)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = GRIN_HEALTH.Medium, -- (Enemies.reset sets it by mode)
		speed = GRIN_SPEED, -- in its bursts, a little under your sprint: keep running and you get away
		wander = 5,
		sight = 64,
		hearing = 0.8,
		reach = 5,
		damage = 28,
		biteCooldown = 1.1,
		knock = 0.25, -- (a quarter of its bites: down, you can't fight back)
		knockback = 0.3,
		stagger = 0.35,
		poise = 1.6, -- (spam the bat and only the first blow in a while stops it)
		-- Its killing bite seizes you instead; your own swing or shot breaks it off, as a friend's does.
		finisher = { reach = 2.8, time = 1.8 },
		onSpot = grinSpot, -- (charge, flank or bolt)
		onHurt = grinHurt, -- (a bullet may send it bolting)
		-- Up where it can't reach you (the bus roof, a ledge): it paces about below a few seconds,
		-- then goes home, or (home's right there) walks off and is gone. Minions' Out of reach.
		unreachable = { leave = true },
		shriek = 160, -- the scream carries: he comes
		-- A kid screaming out in the woods brings the nearest of them (not into the yard or the
		-- school; and one grinner's own scream doesn't call the others: Minions).
		answersShriek = function(_m: Model, at: Vector3): boolean
			local yard = Game.Map.Woods.Yard
			if yard and at.X > yard.minX and at.X < yard.maxX and at.Z > yard.minZ and at.Z < yard.maxZ then
				return false
			end
			return not Game.Map.isInsideSchool(at)
		end,
		answerRange = 170,
		drops = { ammo = { 0.55, 2, 4 }, coins = { 0.6, 2, 5 } },
		leash = 180,
		-- It trails you once the counting starts (init.luau: Enemies.setStalking).
		stalk = {
			when = function(): boolean
				return stalking
			end,
			range = 150,
			far = 64,
			-- (It comes for you from this far out: room to react, light it up or shoot.)
			near = 32,
			closeTime = 70,
			speed = GRIN_TRAIL, -- (x1.4 catching up: 18.2, still under a sprint)
			spot = 40,
			exposed = 5,
			light = 58,
			bold = 3,
			giveUp = 35,
			persist = 4,
			perTarget = 1,
			leash = 460,
			safe = function(pos: Vector3, player: Player?): boolean
				return Enemies.refuge(pos, player)
			end,
			-- (The first time a light drives one off, whoever held it learns they can.)
			onRepel = function(_m: Model, player: Player)
				if not repelHinted[player] then
					repelHinted[player] = true
					Game.Nights.notify(
						player,
						"It slid back into the trees when your light found it. Keep looking behind you.",
						Color3.fromRGB(190, 210, 255)
					)
				end
			end,
		},
		-- What you hear before it's close: leaves, soft steps, a branch, and crashing brush when
		-- it runs (ProSoundEffects foley in Shared.Sounds; a big body, so a little lower).
		warn = {
			range = 105,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4", "LeafStep" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.18,
			pitch = 0.88,
		},
		voice = 0.84, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N1GrinShriek", Bite = "N1GrinBite", Hit = "N1GrinHit", Die = "N1GrinDie" },
		killTitle = "RUN DOWN",
		killText = "It was grinning the whole way.",
		feedText = "was run down by something on long legs",
		resultText = "Run down in the woods",
		rewardName = "grinner",
		agent = { AgentRadius = 1.2, AgentHeight = 6, AgentCanJump = false },
		hold = forestHold,
		-- (The first one down brings something bigger out of the trees: Night1/Bigfoot.)
		onDeath = function(m: Model, killer: Player?)
			local fn = Enemies.onGrinnerDeath
			if fn then
				fn(m, killer)
			end
		end,
	}
	Game.Minions.define(Enemies.FOREST, forestDef)
end

-- Round start / end. (No difficulty: the night's over, the grinners stop trailing.)
function Enemies.reset(difficulty: { [string]: any }?)
	table.clear(states)
	table.clear(repelHinted)
	table.clear(leases)
	table.clear(shaken)
	table.clear(fled)
	directed = false
	stalking = false
	pools = nil
	local mode = difficulty and difficulty.Mode
	forestDef.health = GRIN_HEALTH[mode or "Medium"] or GRIN_HEALTH.Medium
end

-- Debug (night tactic): what every grinner does on spotting someone from now on: "charge" (or
-- "headon"), "flank" or "flee"; "auto" goes back to the roll. Returns what's set.
function Enemies.forceTactic(name: any): string
	local n = if typeof(name) == "string" then string.lower(name) else ""
	if n == "auto" or n == "off" or n == "roll" then
		forcedTactic = nil
	elseif n == "charge" or n == "headon" or n == "head-on" then
		forcedTactic = "charge"
	elseif n == "flank" or n == "flee" then
		forcedTactic = n
	end
	return forcedTactic or "auto"
end

-- What a grinner is up to on its own (grinSpot, grinHurt): "flank", "flee", or nil.
function Enemies.tacticOf(model: Model): string?
	local s = states[model]
	local tac = s and s.tactic
	return if tac then tac.kind else nil
end

-- GigglesDebug "night" "enemies": what's out there and what each is doing.
function Enemies.describe(): { string }
	local out = {}
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:IsA("Model") then
			local kind = m:GetAttribute("Minion")
			local s = states[m]
			local at = m:GetPivot().Position
			local l = leases[m]
			table.insert(
				out,
				string.format(
					"%s %s%s%s%s%s @ (%d, %d, %d)",
					tostring(kind),
					Game.Minions.describe(m) or tostring(m:GetAttribute("MinionState")),
					if s and s.mode then " / " .. s.mode else "",
					if s and s.lastTactic then " (last spotted you: " .. s.lastTactic .. ")" else "",
					if l
						then " [sent" .. (if l.goal then ", walking" else "") .. (if l.trail then ", trails" else "") .. "]"
						else "",
					if m:GetAttribute("StandIn") then " [stand-in]" else "",
					math.floor(at.X),
					math.floor(at.Y),
					math.floor(at.Z)
				)
			)
		end
	end
	return out
end

return Enemies
