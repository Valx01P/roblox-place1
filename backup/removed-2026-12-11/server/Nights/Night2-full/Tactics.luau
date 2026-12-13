-- ModuleScript → Server.Nights.Night2.Tactics
-- What a Night 2 minion does when it has just spotted you, so it's never the same thing twice
-- (Minions' `onSpot` / `onHurt`, walked by the kind's own `hold`; Night 1's grinner does its own):
--   charge  Minions' chase, as ever: it howls or shrieks and comes straight in.
--   back    (the lost miners) it falls back into the dark as if it's lost you, waits there a
--           moment, then comes after you slow and quiet, to take you from behind: a scuff of a
--           boot now and then, if you're listening. Turn and hold it in your sight (or your beam)
--           and it's caught: it comes for you then and there, or it melts back into the dark.
--           Anyone walking right into it, it has. Up close at last, it strikes, howling.
--   flee    it bolts off down the drift and lets you be a while (Minions.forget); then Minions
--           has it again, and it can come another time.
-- The roll weighs by how far off you are (close up it mostly comes straight in), and never the
-- same move twice running if it can help it. A gunshot it lives through may send it bolting too
-- (`shotFlee`): it still takes the round. A bat that catches one sneaking up turns it on you.
--
--   local tac = Tactics.new({ weights = {...}, flee = {...}, back = {...}?, walk = fn, ... })
--   def.onSpot = tac.spot; def.onHurt = tac.hurt
--   -- in the kind's hold, every tick: if tac.step(model, t) then return true end
--   tac.caught(model)  -- something caught it at it (a beam in its face): it decides now
--   tac.mode(model)    -- "flee" | "back:<phase>" | nil (for debug lists)
-- Tactics.force("charge" | "back" | "flee" | "auto"): every kind's roll from now on (Studio).

local Players = game:GetService("Players")

local Props = require(script.Parent.Props)

local Tactics = {}

local UP = Vector3.new(0, 2, 0)
local NAMES = { "charge", "back", "flee" }
local REPEAT = 0.4 -- the move it made last time weighs this much less
local forced: string? = nil
local all: { any } = {} -- (every kind's set, for Tactics.modeOf)

local Game

function Tactics.init(game_)
	Game = game_
end

-- Every kind's move from now on, whatever the roll (nil / "auto": the roll again).
function Tactics.force(name: any): string
	forced = if name == "charge" or name == "back" or name == "flee" then name else nil
	return forced or "auto"
end

-- Whatever kind it is: its move right now ("flee", "back:creep"...), or nil.
function Tactics.modeOf(model: Model): string?
	for _, tac in all do
		local m = tac.mode(model)
		if m then
			return m
		end
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitFlat(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- Rays that only stop at the rock and the timbers, never at bodies.
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
rays.IgnoreWater = true
local function refreshRays()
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
	rays.FilterDescendantsInstances = list
end

local function clearLine(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rays) == nil
end

local function eyeOf(p: Player, r: BasePart): Vector3
	local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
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

local function targetOf(model: Model): Player?
	local id = model:GetAttribute("TargetId")
	return if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
end

-- A spot about `dist` off down the open way from `here`, heading away from `from`: of a few
-- headings round "straight away", the one with the most open rock before it hits a wall.
local function awayPoint(here: Vector3, from: Vector3, dist: number): Vector3
	local away = unitFlat(here - from, Vector3.xAxis)
	local best, bestLen = here + away * 4, -1
	for _, deg in { 0, 30, -30, 65, -65, 105, -105 } do
		local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(away)
		local origin = here + UP
		local hit = workspace:Raycast(origin, dir * dist, rays)
		local len = if hit then (hit.Position - origin).Magnitude - 2.5 else dist
		-- (Straight away is worth a little more than the sideways ways.)
		local score = len * (1 - math.abs(deg) / 400)
		if len > 4 and score > bestLen then
			local g = Props.floor(here + dir * len + Vector3.new(0, 1, 0), 5)
			if g then
				best, bestLen = g, score
			end
		end
	end
	return best
end

export type Weights = { [string]: number }
export type Opts = {
	weights: { close: Weights, near: Weights, far: Weights },
	closeAt: number, -- studs: under this, `close` weights...
	nearAt: number, -- ...under this, `near`; else `far`
	shotFlee: number, -- chance a gunshot it lives through sends it bolting
	flee: { time: number, dist: number, speed: number, forget: number, gone: number },
	back: {
		breakDist: number,
		breakTime: number,
		breakSpeed: number,
		wait: { number },
		creepSpeed: number,
		creepCatch: number,
		strike: number,
		bump: number,
		seenRange: number,
		seenCos: number,
		seenTime: number,
		seenCharge: number,
		maxTime: number,
		near: number,
	}?,
	walk: (model: Model, goal: Vector3, speed: number, t: number) -> (),
	cue: ((root: BasePart, kind: string, volume: number?) -> ())?,
	skip: ((model: Model) -> boolean)?, -- true: no move of its own this time (Minions' chase)
}

type Move = { [string]: any }
type State = { move: Move?, last: string? }

export type Tactics = {
	spot: (Model, Player, string?) -> (string | boolean)?,
	hurt: (Model, Player?, { [string]: any }?) -> (),
	step: (Model, number) -> boolean,
	caught: (Model) -> (),
	mode: (Model) -> string?,
	clear: (Model) -> (),
}

function Tactics.new(o: Opts): Tactics
	local states: { [Model]: State } = setmetatable({}, { __mode = "k" }) :: any

	local function st(model: Model): State
		local s = states[model]
		if not s then
			s = { move = nil, last = nil }
			states[model] = s
		end
		return s :: State
	end

	local function pick(s: State, dist: number): string
		if forced and (forced ~= "back" or o.back) then
			return forced
		end
		local w = if dist < o.closeAt then o.weights.close elseif dist < o.nearAt then o.weights.near else o.weights.far
		local weights: Weights = table.clone(w)
		if s.last and weights[s.last] then
			weights[s.last] *= REPEAT
		end
		local total = 0
		for _, name in NAMES do
			total += weights[name] or 0
		end
		local roll = math.random() * total
		for _, name in NAMES do
			roll -= weights[name] or 0
			if roll <= 0 and (weights[name] or 0) > 0 then
				return name
			end
		end
		return "charge"
	end

	-- It bolts: away from `from`, and lets `who` be a while.
	local function startFlee(model: Model, s: State, from: Vector3, who: { Player }, t: number)
		local root = model.PrimaryPart
		if not root then
			return
		end
		for _, p in who do
			Game.Minions.forget(model, p, o.flee.forget)
		end
		refreshRays()
		s.move = {
			kind = "flee",
			from = from,
			goal = awayPoint(root.Position, from, o.flee.dist),
			untilT = t + o.flee.time,
		}
		s.last = "flee"
		if o.cue then
			o.cue(root, "run", 1)
		end
	end

	local function startBack(model: Model, s: State, p: Player, pr: BasePart, t: number)
		local root = model.PrimaryPart
		local b = o.back
		if not root or not b then
			return
		end
		refreshRays()
		s.move = {
			kind = "back",
			player = p,
			phase = "break",
			started = t,
			since = t,
			lastT = t,
			seen = 0,
			caught = false,
			goal = awayPoint(root.Position, pr.Position, b.breakDist),
			nextCue = t + rand(2, 3.5),
		}
		s.last = "back"
		if o.cue then
			o.cue(root, "rustle", 0.8) -- (it turns away into the dark)
		end
	end

	-- The end of a move: it goes for `p` now (Minions' chase, howling).
	local function strike(model: Model, s: State, p: Player)
		s.move = nil
		Game.Minions.engage(model, p)
	end

	local function watching(p: Player, r: BasePart, root: BasePart, b: { [string]: any }): boolean
		local eye = eyeOf(p, r)
		local chest = root.Position + UP
		local to = chest - eye
		local dist = to.Magnitude
		return dist > 0.1 and dist < b.seenRange and lookOf(p, r):Dot(to.Unit) > b.seenCos and clearLine(eye, chest)
	end

	local function fleeStep(model: Model, root: BasePart, mv: Move, t: number): boolean
		local here = root.Position
		local near = false
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and (r.Position - here).Magnitude < o.flee.gone then
				near = true
				break
			end
		end
		if t >= mv.untilT or not near then
			return false
		end
		if flat(mv.goal - here).Magnitude < 4 then
			refreshRays()
			mv.goal = awayPoint(here, mv.from, o.flee.dist * 0.6) -- (there, and still close: on, farther)
		end
		o.walk(model, mv.goal, o.flee.speed, t)
		return true
	end

	-- Falling back and coming up behind, this tick. True: it moved itself; false: Minions has it.
	local function backStep(model: Model, root: BasePart, s: State, mv: Move, t: number): boolean
		local b = o.back :: any
		local dt = math.clamp(t - mv.lastT, 0, 0.3)
		mv.lastT = t
		local p: Player = mv.player
		local pr = if p.Parent and Game.Survivors.isAlive(p) then Game.Survivors.root(p) else nil
		-- Out of its reach now (hidden, in a cutscene), or it's taken too long: Minions decides.
		if not pr or p:GetAttribute("Hidden") or p:GetAttribute("InCutscene") then
			s.move = nil
			return false
		end
		refreshRays()
		local here = root.Position
		local dist = (pr.Position - here).Magnitude
		if t - mv.started > b.maxTime then
			if dist <= b.near then
				strike(model, s, p)
				return false
			end
			startFlee(model, s, pr.Position, { p }, t)
			return true
		end
		-- Anyone walking right into it while it's sneaking up: it has them.
		if mv.phase ~= "break" then
			for _, q in Game.Survivors.alivePlayers() do
				local qr = Game.Survivors.root(q)
				if
					qr
					and not q:GetAttribute("Hidden")
					and (qr.Position - here).Magnitude < b.bump
					and clearLine(here + UP, qr.Position)
				then
					strike(model, s, q)
					return false
				end
			end
		end
		-- Caught at it (they held it in their sight, or their beam found its face): it comes for
		-- them then and there, or it's gone.
		if mv.phase ~= "break" then
			if mv.caught or watching(p, pr, root, b) then
				mv.seen += if mv.caught then b.seenTime else dt
				if mv.seen >= b.seenTime then
					if math.random() < b.seenCharge then
						strike(model, s, p)
						return false
					end
					startFlee(model, s, pr.Position, { p }, t)
					return true
				end
			else
				mv.seen = math.max(0, mv.seen - dt)
			end
		end
		if mv.phase == "break" then
			local outOfSight = not clearLine(eyeOf(p, pr), here + UP)
			if (outOfSight and dist > 14) or flat(mv.goal - here).Magnitude < 3 or t - mv.since > b.breakTime then
				mv.phase = "wait"
				mv.since = t
				mv.waitFor = rand(b.wait[1], b.wait[2])
			else
				o.walk(model, mv.goal, b.breakSpeed, t)
				return true
			end
		end
		if mv.phase == "wait" then
			-- Stock still in the dark, listening. (Minions stands it still.)
			if t - mv.since < mv.waitFor then
				return true
			end
			mv.phase = "creep"
			mv.since = t
		end
		-- Up behind them, slow and quiet.
		if dist <= b.strike then
			strike(model, s, p)
			return false
		end
		if o.cue and t >= mv.nextCue and dist < 40 then
			mv.nextCue = t + rand(2.2, 3.6)
			o.cue(root, if math.random() < 0.7 then "step" else "brush", 0.5)
		end
		local running = flat(pr.AssemblyLinearVelocity).Magnitude > 9
		o.walk(model, pr.Position, if running then b.creepCatch else b.creepSpeed, t)
		return true
	end

	local tac = {} :: Tactics

	-- Minions' onSpot: nil, it comes straight in; "trail", it falls back to come up behind them;
	-- false, it bolts.
	function tac.spot(model: Model, player: Player, _why: string?): (string | boolean)?
		if not Game or (o.skip and o.skip(model)) then
			return nil
		end
		local root = model.PrimaryPart
		local pr = Game.Survivors.root(player)
		if not root or not pr then
			return nil
		end
		local s = st(model)
		local choice = pick(s, (pr.Position - root.Position).Magnitude)
		local t = os.clock()
		if choice == "back" and o.back then
			startBack(model, s, player, pr, t)
			return "trail"
		elseif choice == "flee" then
			startFlee(model, s, pr.Position, { player }, t)
			return false
		end
		s.last = "charge"
		return nil
	end

	-- Minions' onHurt: a hit it lived through. Bolting already, a gunshot only keeps it going (a
	-- bat that catches it turns it round); sneaking up, any hit turns it on whoever hit it;
	-- otherwise a gunshot may send it bolting (`shotFlee`).
	function tac.hurt(model: Model, by: Player?, opts: { [string]: any }?)
		local root = model.PrimaryPart
		if not root or not Game then
			return
		end
		local s = st(model)
		local shot = opts ~= nil and opts.source == "Gun"
		local mv = s.move
		if mv and mv.kind == "flee" then
			if shot and by then
				Game.Minions.forget(model, by, o.flee.forget)
			else
				s.move = nil
			end
			return
		elseif mv and mv.kind == "back" then
			s.move = nil
			if by and Game.Survivors.isAlive(by) then
				Game.Minions.engage(model, by)
			end
			return
		end
		if not shot or math.random() >= o.shotFlee then
			return
		end
		local who: { Player } = {}
		local from = root.Position - unitFlat(root.CFrame.LookVector, Vector3.zAxis)
		local br = by and Game.Survivors.root(by)
		if by and br then
			from = br.Position
			table.insert(who, by)
		end
		local victim = targetOf(model)
		if victim and victim ~= by then
			table.insert(who, victim)
		end
		startFlee(model, s, from, who, os.clock())
	end

	-- Every tick, from the kind's hold: true while its own move is walking it (or standing it
	-- still), false once Minions has it.
	function tac.step(model: Model, t: number): boolean
		local s = states[model]
		local mv = s and s.move
		local root = model.PrimaryPart
		if not s or not mv or not root or not Game then
			return false
		end
		local state = model:GetAttribute("MinionState")
		if state == "Dead" or state == "Chase" then
			s.move = nil
			return false
		end
		local ok, res = pcall(function()
			if mv.kind == "flee" then
				return fleeStep(model, root, mv, t)
			end
			return backStep(model, root, s, mv, t)
		end)
		if not ok then
			warn("[Night2.Tactics] step:", res)
			s.move = nil
			return false
		end
		if not res and s.move == mv then
			s.move = nil
		end
		return res == true
	end

	function tac.caught(model: Model)
		local s = states[model]
		local mv = s and s.move
		if mv and mv.kind == "back" and mv.phase ~= "break" then
			mv.caught = true
		end
	end

	function tac.mode(model: Model): string?
		local s = states[model]
		local mv = s and s.move
		if not mv then
			return nil
		end
		return if mv.kind == "back" then "back:" .. tostring(mv.phase) else mv.kind
	end

	function tac.clear(model: Model)
		states[model] = nil
	end

	table.insert(all, tac)
	return tac
end

return Tactics
