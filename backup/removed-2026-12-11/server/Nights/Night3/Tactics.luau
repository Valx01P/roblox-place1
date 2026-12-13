-- ModuleScript → Server.Nights.Night3.Tactics
-- What the Choir (cultists, seekers) and the husks do when one has just spotted you, so no two
-- meetings go the same way (Minions' onSpot / onHurt / hold, as Night 1's grinner):
--   charge: Minions' chase, as ever (a cultist calls out the Choir as it comes).
--   flank:  it turns away as if it's lost interest, gets out of your sight, goes round you to your
--           back, and comes in from behind, quiet (a cultist stops its hymn: "Sneaking"); it
--           strikes from a few studs off. Turn and catch it at it and it either comes for you
--           then and there or slips away. Anyone walking right into it, it goes for.
--   flee:   it backs off out of everyone's sight and lets you be a while (Minions.forget), then
--           Minions has it again: it can come another time.
-- Which one: by how far off you are (TACTICS), never the same twice running if it can help it.
-- Every gun round that hits one and doesn't kill it has SHOT_FLEE of a chance to send it off;
-- a bat that catches one bolting turns it round on you. Indoors (the basement, the temple) it
-- goes round you tighter than out on the island.
-- Out of reach (up on something it can't climb): Minions' own default (it paces below, gives up).

local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(ReplicatedStorage.Shared.Nights.Night3)
local Net = require(ReplicatedStorage.Shared.Net)

local Tactics = {}

local Game

local CLOSE = 10
local NEAR = 22
local TACTICS = {
	close = { charge = 0.7, flank = 0.15, flee = 0.15 },
	near = { charge = 0.55, flank = 0.25, flee = 0.2 },
	far = { charge = 0.15, flank = 0.6, flee = 0.25 },
}
local REPEAT = 0.5 -- (the last one it picked counts this much)
local NAMES = { "charge", "flank", "flee" }
local SHOT_FLEE = 0.2
local AFTER_STRIKE = 12 -- seconds after it struck (or was hit) in which a fresh sighting is a charge
-- Going round you. `in`: the basement and the temple; `out`: the island.
local FLANK = {
	inside = { breakDist = 16, radius = 13, strike = 6 },
	outside = { breakDist = 34, radius = 28, strike = 8 },
	breakTime = 5,
	turn = 50, -- (degrees round you per step)
	circleTime = 16,
	behind = 45, -- (within this many degrees of straight behind you: at your back)
	creepTime = 12,
	seenCone = math.cos(math.rad(30)),
	seenRange = 70,
	seenTime = 0.3,
	seenCharge = 0.55, -- caught at it: it comes for you; else it slips away
	bump = 5,
	maxTime = 40,
}
local FLEE = { inside = 24, outside = 50, time = 7, gone = 40, forget = 22 }
local FLEE_ANGLES = { 0, 35, -35, 70, -70, 110, -110 }
local UP = Vector3.new(0, 2, 0)

export type Cfg = {
	breakSpeed: number,
	circleSpeed: number,
	creepSpeed: number,
	creepCatch: number,
	fleeSpeed: number,
	agent: { [string]: any }?,
	steps: { string }?, -- soft sounds now and then as it creeps in (Shared.Sounds names)
	stepVolume: number?,
}

type Tac = {
	kind: string, -- "flank" | "flee"
	cfg: Cfg,
	player: Player?,
	phase: string?,
	started: number,
	since: number,
	lastT: number,
	seen: number,
	goal: Vector3,
	nextGoal: number,
	nextCue: number,
	from: Vector3?,
	who: { Player }?,
	untilT: number,
}

type Mind = { tactic: Tac?, last: string?, calmUntil: number, sneak: boolean }

local minds: { [Model]: Mind } = setmetatable({}, { __mode = "k" }) :: any
local forced: string? = nil

local function mind(model: Model): Mind
	local m = minds[model]
	if not m then
		m = { tactic = nil, last = nil, calmUntil = 0, sneak = false }
		minds[model] = m
	end
	return m
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitFlat(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function inBox(p: Vector3, b): boolean
	return p.X >= b.min.X and p.X <= b.max.X and p.Y >= b.min.Y and p.Y <= b.max.Y and p.Z >= b.min.Z and p.Z <= b.max.Z
end

local L = Data.Layout
local function indoors(p: Vector3): boolean
	return inBox(p, L.Temple) or inBox(p, L.Crypt) or inBox(p, L.Chamber) or inBox(p, L.Stair)
end

local function spots(p: Vector3)
	return if indoors(p) then FLANK.inside else FLANK.outside
end

-- Raycasts: the world only (no bodies, no minions).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local function refreshRays()
	local ignore = {}
	local folder = workspace:FindFirstChild("Minions")
	if folder then
		table.insert(ignore, folder)
	end
	for _, p in Game.Survivors.alivePlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- `to` from `from`, as far as the way is clear (stopping short of a wall), dropped to the floor.
local function reachable(from: Vector3, to: Vector3): Vector3
	local hit = workspace:Raycast(from, to - from, rayParams)
	local at = to
	if hit then
		local d = (hit.Position - from).Magnitude - 2
		at = from + (to - from).Unit * math.max(0, d)
	end
	local down = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -24, 0), rayParams)
	return if down then down.Position + Vector3.new(0, 2.5, 0) else at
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

local function seenBySomeone(pos: Vector3, range: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - pos).Magnitude < range and clearLine(eyeOf(p, r), pos) then
			return true
		end
	end
	return false
end

local function anyoneWithin(pos: Vector3, range: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - pos).Magnitude < range then
			return true
		end
	end
	return false
end

local function turnToward(from: Vector3, to: Vector3, maxDeg: number): Vector3
	local a = math.min(math.acos(math.clamp(from:Dot(to), -1, 1)), math.rad(maxDeg))
	local left = CFrame.Angles(0, a, 0):VectorToWorldSpace(from)
	local right = CFrame.Angles(0, -a, 0):VectorToWorldSpace(from)
	return if left:Dot(to) >= right:Dot(to) then left else right
end

local function outOfReach(p: Player): boolean
	if p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") or p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function sfx(name: string, at: BasePart, volume: number?)
	Net.Event:FireAllClients("Sfx", name, at, { Volume = volume or 0.5, RollOffMaxDistance = 60 })
end

-- Walking it ------------------------------------------------------------------------------------
-- Minions has just stood a held one still (WalkSpeed 0, MoveTo itself). After its tick (deferred)
-- walk it on toward the goal: straight when the way is clear, else along a path.

type Walk = { path: Path, points: { PathWaypoint }, i: number, goal: Vector3?, nextAt: number, busy: boolean }
local walks: { [Model]: Walk } = setmetatable({}, { __mode = "k" }) :: any

local function steer(model: Model, goal: Vector3, speed: number)
	task.defer(function()
		local h = model:FindFirstChildOfClass("Humanoid")
		if h and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

local function walk(model: Model, root: BasePart, goal: Vector3, speed: number, t: number, agent: { [string]: any }?)
	if clearLine(root.Position, goal) then
		steer(model, goal, speed)
		return
	end
	local w = walks[model]
	if not w then
		local nw: Walk = {
			path = PathfindingService:CreatePath(agent or { AgentRadius = 1.2, AgentHeight = 5, AgentCanJump = false }),
			points = {},
			i = 0,
			goal = nil,
			nextAt = 0,
			busy = false,
		}
		walks[model] = nw
		w = nw
	end
	local ww = w :: Walk
	if not ww.busy and (not ww.goal or (ww.goal - goal).Magnitude > 4 or t >= ww.nextAt) then
		ww.goal = goal
		ww.nextAt = t + 1.5
		ww.busy = true
		local from = root.Position
		task.spawn(function()
			local ok = pcall(function()
				ww.path:ComputeAsync(from, goal)
			end)
			ww.busy = false
			if ok and ww.path.Status == Enum.PathStatus.Success then
				ww.points = ww.path:GetWaypoints()
				ww.i = math.min(2, #ww.points)
			else
				ww.points = {}
				ww.i = 0
			end
		end)
	end
	local wp = ww.points[ww.i]
	if wp and (flat(wp.Position) - flat(root.Position)).Magnitude < 2 then
		ww.i += 1
		wp = ww.points[ww.i]
	end
	steer(model, if wp then wp.Position else goal, speed)
end

-- Picking ----------------------------------------------------------------------------------------

local function pick(md: Mind, dist: number): string
	if forced then
		return forced
	end
	local w = if dist < CLOSE then TACTICS.close elseif dist <= NEAR then TACTICS.near else TACTICS.far
	local weights: { [string]: number } = table.clone(w)
	if md.last and weights[md.last] then
		weights[md.last] *= REPEAT
	end
	local total = 0
	for _, name in NAMES do
		total += weights[name]
	end
	local roll = math.random() * total
	for _, name in NAMES do
		roll -= weights[name]
		if roll <= 0 then
			return name
		end
	end
	return "charge"
end

local function sneak(model: Model, md: Mind, on: boolean)
	if md.sneak ~= on then
		md.sneak = on
		model:SetAttribute("Sneaking", if on then true else nil)
	end
end

local function endTactic(model: Model, md: Mind)
	md.tactic = nil
	sneak(model, md, false)
	model:SetAttribute("Tactic", nil)
end

-- A point up to `dist` away from `from`, as far as the way is clear (a little to either side if
-- straight back is a wall).
local function fleePoint(here: Vector3, from: Vector3, dist: number): Vector3
	local away = unitFlat(here - from, Vector3.zAxis)
	local jitter = (math.random() - 0.5) * 0.6
	local best, bestScore = here, -math.huge
	for _, deg in FLEE_ANGLES do
		local a = math.rad(deg) + jitter
		local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(away)
		local hit = workspace:Raycast(here + UP, dir * dist, rayParams)
		local len = if hit then (hit.Position - (here + UP)).Magnitude - 1.5 else dist
		local score = len + math.cos(a) * dist * 0.5
		if len > 2 and score > bestScore then
			best, bestScore = here + dir * len, score
		end
	end
	return best
end

local function startFlee(model: Model, root: BasePart, md: Mind, cfg: Cfg, from: Vector3, who: { Player }, t: number)
	refreshRays()
	for _, p in who do
		Game.Minions.forget(model, p, FLEE.time + FLEE.forget)
	end
	local here = root.Position
	local dist = if indoors(here) then FLEE.inside else FLEE.outside
	md.tactic = {
		kind = "flee",
		cfg = cfg,
		player = who[1],
		started = t,
		since = t,
		lastT = t,
		seen = 0,
		goal = fleePoint(here, from, dist),
		nextGoal = 0,
		nextCue = 0,
		from = from,
		who = who,
		untilT = t + FLEE.time,
	}
	md.last = "flee"
	sneak(model, md, true)
	model:SetAttribute("Tactic", "flee")
end

local function startFlank(model: Model, root: BasePart, md: Mind, cfg: Cfg, p: Player, pr: BasePart, t: number)
	refreshRays()
	local s = spots(pr.Position)
	-- Off to one side and away, as if it's lost interest.
	local away = unitFlat(root.Position - pr.Position, -unitFlat(lookOf(p, pr), Vector3.zAxis))
	local side = CFrame.Angles(0, math.rad(if math.random() < 0.5 then 50 else -50), 0):VectorToWorldSpace(away)
	md.tactic = {
		kind = "flank",
		cfg = cfg,
		player = p,
		phase = "break",
		started = t,
		since = t,
		lastT = t,
		seen = 0,
		goal = reachable(pr.Position + UP, pr.Position + side * s.breakDist),
		nextGoal = 0,
		nextCue = t + 2 + math.random() * 1.5,
		untilT = t + FLANK.maxTime,
	}
	md.last = "flank"
	sneak(model, md, true)
	model:SetAttribute("Tactic", "flank:break")
end

-- The end of a flank: it goes for `p` now (Minions' chase: the cultist calls out as it comes).
local function strike(model: Model, md: Mind, p: Player, t: number)
	endTactic(model, md)
	md.calmUntil = t + AFTER_STRIKE
	Game.Minions.engage(model, p)
end

-- Let go: Minions has it again, idle (and it leaves `p` be a moment).
local function letGo(model: Model, md: Mind, p: Player?, seconds: number?)
	endTactic(model, md)
	if p then
		Game.Minions.forget(model, p, seconds or 4)
	end
end

-- The moves, each tick --------------------------------------------------------------------------

local function flankStep(model: Model, root: BasePart, md: Mind, tac: Tac, t: number): boolean
	local dt = math.clamp(t - tac.lastT, 0, 0.3)
	tac.lastT = t
	local p = tac.player :: Player
	local pr = if p.Parent and Game.Survivors.isAlive(p) then Game.Survivors.root(p) else nil
	if not pr or outOfReach(p) or t > tac.untilT then
		letGo(model, md, p)
		return false
	end
	refreshRays()
	local here = root.Position
	local cfg = tac.cfg
	local s = spots(pr.Position)
	-- Anyone walking right into it (once it's turned away): it has them.
	if tac.phase ~= "break" then
		for _, q in Game.Survivors.alivePlayers() do
			local qr = Game.Survivors.root(q)
			if
				qr
				and not outOfReach(q)
				and (qr.Position - here).Magnitude < FLANK.bump
				and clearLine(here + UP, qr.Position)
			then
				strike(model, md, q, t)
				return false
			end
		end
		-- Caught at it: it comes then and there, or it's gone.
		if watching(p, pr, root) then
			tac.seen += dt
			if tac.seen >= FLANK.seenTime then
				if math.random() < FLANK.seenCharge then
					strike(model, md, p, t)
					return false
				end
				startFlee(model, root, md, cfg, pr.Position, { p }, t)
				return true
			end
		else
			tac.seen = math.max(0, tac.seen - dt)
		end
	end
	local dist = (pr.Position - here).Magnitude
	local back = -unitFlat(lookOf(p, pr), Vector3.zAxis)
	local bearing = unitFlat(here - pr.Position, back)
	if tac.phase == "break" then
		local hidden = not clearLine(eyeOf(p, pr), here + UP)
		if
			(hidden and dist > s.radius * 0.8)
			or flat(tac.goal - here).Magnitude < 3
			or t - tac.since > FLANK.breakTime
		then
			tac.phase = "circle"
			tac.since = t
			tac.nextGoal = 0
			model:SetAttribute("Tactic", "flank:circle")
		else
			walk(model, root, tac.goal, cfg.breakSpeed, t, cfg.agent)
			return true
		end
	end
	if tac.phase == "creep" and bearing:Dot(back) < math.cos(math.rad(FLANK.behind + 35)) then
		tac.phase = "circle" -- (they've turned without seeing it: round again)
		tac.since = t
		tac.nextGoal = 0
		model:SetAttribute("Tactic", "flank:circle")
	end
	if tac.phase == "circle" then
		if bearing:Dot(back) > math.cos(math.rad(FLANK.behind)) then
			tac.phase = "creep"
			tac.since = t
			model:SetAttribute("Tactic", "flank:creep")
		elseif t - tac.since > FLANK.circleTime then
			-- Never got round them: near enough, it comes; else it's gone.
			if dist <= NEAR then
				strike(model, md, p, t)
				return false
			end
			startFlee(model, root, md, cfg, pr.Position, { p }, t)
			return true
		else
			if t >= tac.nextGoal or flat(tac.goal - here).Magnitude < 3 then
				tac.nextGoal = t + 1
				local dir = turnToward(bearing, back, FLANK.turn)
				tac.goal = reachable(pr.Position + UP, pr.Position + dir * s.radius)
			end
			walk(model, root, tac.goal, cfg.circleSpeed, t, cfg.agent)
			return true
		end
	end
	-- In from behind, slow and quiet.
	if dist <= s.strike then
		strike(model, md, p, t)
		return false
	end
	if t - tac.since > FLANK.creepTime then
		if dist <= NEAR then
			strike(model, md, p, t)
			return false
		end
		letGo(model, md, p)
		return false
	end
	if cfg.steps and t >= tac.nextCue and dist < 40 then
		tac.nextCue = t + 2 + math.random() * 1.6
		sfx(cfg.steps[math.random(1, #cfg.steps)], root, cfg.stepVolume)
	end
	local speed = if flat(pr.AssemblyLinearVelocity).Magnitude > 6 then cfg.creepCatch else cfg.creepSpeed
	walk(model, root, pr.Position, speed, t, cfg.agent)
	return true
end

local function fleeStep(model: Model, root: BasePart, md: Mind, tac: Tac, t: number): boolean
	refreshRays()
	local here = root.Position
	if t >= tac.untilT or (not anyoneWithin(here, FLEE.gone) and not seenBySomeone(here + UP, 120)) then
		local who = tac.who or {}
		endTactic(model, md)
		for _, p in who do
			if p.Parent then
				Game.Minions.forget(model, p, FLEE.forget)
			end
		end
		return false
	end
	if flat(tac.goal - here).Magnitude < 3 then
		-- (There, and still seen: on, farther.)
		tac.goal = fleePoint(here, tac.from or here, if indoors(here) then FLEE.inside * 0.7 else FLEE.outside * 0.6)
	end
	walk(model, root, tac.goal, tac.cfg.fleeSpeed, t, tac.cfg.agent)
	return true
end

-- The Minions hooks ------------------------------------------------------------------------------

local function onSpot(cfg: Cfg)
	return function(model: Model, player: Player, why: string?): string | boolean | nil
		local root = model.PrimaryPart
		local pr = Game.Survivors.root(player)
		if not root or not pr then
			return nil
		end
		local md = mind(model)
		local t = os.clock()
		local dist = (pr.Position - root.Position).Magnitude
		-- Right on top of it, or it only just had a go at someone: straight in.
		if not forced and (dist < 4 or t < md.calmUntil or why == "bold") then
			return nil
		end
		local choice = pick(md, dist)
		md.last = choice
		if choice == "flank" then
			startFlank(model, root, md, cfg, player, pr, t)
			return "trail"
		elseif choice == "flee" then
			startFlee(model, root, md, cfg, pr.Position, { player }, t)
			return false
		end
		return nil
	end
end

local function onHurt(cfg: Cfg)
	return function(model: Model, by: Player?, opts: { [string]: any }?)
		local root = model.PrimaryPart
		if not root then
			return
		end
		if model:GetAttribute("Vigil") == true then
			return -- (struck at prayer: Night3/Cultists wakes it, and it comes)
		end
		local md = mind(model)
		local t = os.clock()
		local shot = opts ~= nil and opts.source == "Gun"
		local tac = md.tactic
		if tac and tac.kind == "flee" then
			if shot and by then
				Game.Minions.forget(model, by, FLEE.time + FLEE.forget) -- (still bolting)
			else
				endTactic(model, md) -- (a bat caught up with it: it turns on you)
				md.calmUntil = t + AFTER_STRIKE
			end
			return
		end
		if shot and math.random() < SHOT_FLEE then
			local who: { Player } = {}
			local from = root.Position - unitFlat(root.CFrame.LookVector, Vector3.zAxis)
			local br = by and Game.Survivors.root(by)
			if by and br then
				from = br.Position
				table.insert(who, by)
			end
			if tac and tac.player and tac.player ~= by then
				table.insert(who, tac.player)
			end
			startFlee(model, root, md, cfg, from, who, t)
			return
		end
		if tac then
			-- Hit mid-flank: it's on them now (Minions already turned it on whoever hit it).
			endTactic(model, md)
		end
		md.calmUntil = t + AFTER_STRIKE
	end
end

-- Give kind `def` (a Minions def table, before Minions.define) these moves. Its own `hold`, if it
-- has one, still runs whenever no move is under way.
function Tactics.wrap(game_, def: { [string]: any }, cfg: Cfg)
	Game = game_
	def.onSpot = onSpot(cfg)
	def.onHurt = onHurt(cfg)
	local own = def.hold
	def.hold = function(model: Model, t: number): boolean
		local md = minds[model]
		local tac = md and md.tactic
		if tac then
			local root = model.PrimaryPart
			if not root or model:GetAttribute("MinionState") == "Dead" then
				endTactic(model, md :: Mind)
			else
				local busy = if tac.kind == "flank"
					then flankStep(model, root, md :: Mind, tac, t)
					else fleeStep(model, root, md :: Mind, tac, t)
				if busy then
					return true
				end
			end
		end
		return if own then own(model, t) else false
	end
	return def
end

-- Debug: what every one does on spotting someone from now on ("charge" | "flank" | "flee";
-- anything else: back to the roll). Returns what's set.
function Tactics.force(name: any): string
	forced = if name == "charge" or name == "flank" or name == "flee" then name else nil
	return forced or "auto"
end

-- Debug: the move a minion is in the middle of, if any.
function Tactics.describe(model: Model): string?
	local md = minds[model]
	local tac = md and md.tactic
	if not tac then
		return if md and md.last then "(last: " .. md.last .. ")" else nil
	end
	return tac.kind .. (if tac.phase then ":" .. tac.phase else "")
end

function Tactics.reset()
	table.clear(minds)
	table.clear(walks)
end

return Tactics
