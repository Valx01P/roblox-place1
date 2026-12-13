-- ModuleScript → Server.Nights.Night4.Tactics
-- What a Night 4 dog does the moment it spots you, so you never know which it'll be (the
-- grinner's charge / flank / bolt from Night1/Enemies, for any Minions kind that wants it):
--   charge: Minions' chase, as ever (the kind's own hold still has its lope and stop).
--   flank: it breaks off as if it's going, slips out of your sight, circles wide to your back
--     and creeps in, quiet (a soft step now and then, if you're listening), then comes from a few
--     studs behind you. Turn and catch it at it and it comes then and there, or it's gone.
--   flee: it bolts out of everyone's sight and lets you be a while (Minions.forget); then Minions
--     has it again, and it can come another time.
-- Closer means more likely straight in; farther, more likely round the back. A bullet that hits
-- it has `shotFlee` of a chance to send it bolting (a bat never does).
--
--   local T = Tactics.new(game, cfg)   -- cfg: see DEFAULTS (every field optional)
--   def.onSpot = T.onSpot; def.onHurt = T.onHurt
--   in the def's hold: local r = T.step(model, t); if r ~= nil then return r end
--     (true: it moved itself this tick; false: Minions has it now; nil: no move of its own)
--   T.force("charge" | "flank" | "flee" | "auto"), T.describe(model), T.reset()

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")

local Tactics = {}

type State = { [string]: any }

local NAMES = { "charge", "flank", "flee" }
local UP = Vector3.new(0, 2, 0)

local DEFAULTS = {
	close = 10, -- studs: "close" under this...
	near = 22, -- ..."near" under this, else "far"
	weights = {
		close = { charge = 0.7, flank = 0.15, flee = 0.15 },
		near = { charge = 0.55, flank = 0.25, flee = 0.2 },
		far = { charge = 0.15, flank = 0.6, flee = 0.25 },
	},
	repeatK = 0.5, -- (the same move twice running is this much less likely)
	shotFlee = 0.2,
	flank = {
		breakDist = 40,
		breakSpeed = 14,
		breakTime = 6,
		radius = 30,
		circleSpeed = 16,
		turn = 55,
		circleTime = 18,
		behind = 40,
		creepSpeed = 9,
		creepCatch = 13,
		creepTime = 12,
		strike = 8,
		seenCone = math.cos(math.rad(38)),
		seenRange = 80,
		seenTime = 0.2,
		seenCharge = 0.55,
		bump = 7,
		maxTime = 40,
	},
	flee = { dist = 55, speed = 19, time = 7, gone = 40, forget = 22 },
	agent = { AgentRadius = 1.2, AgentHeight = 3.5, AgentCanJump = false, WaypointSpacing = 4 },
	-- Hooks (all optional):
	--   spot(origin, dir, dist, clear): Vector3?  -- a place to go, out of sight if it can be
	--   refuge(pos, player): boolean               -- somewhere it won't follow
	--   cue(root, kind, volume)                    -- "rustle" | "step" | "brush" | "run"
	--   cancel(model): boolean                     -- the night wants it back (a flank ends)
}

local function merge(base: { [string]: any }, over: { [string]: any }?): { [string]: any }
	local out = table.clone(base)
	for k, v in over or {} do
		if type(v) == "table" and type(base[k]) == "table" and k ~= "agent" then
			out[k] = merge(base[k], v)
		else
			out[k] = v
		end
	end
	return out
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

function Tactics.new(Game: any, over: { [string]: any }?)
	local cfg = merge(DEFAULTS, over)
	local FLANK, FLEE = cfg.flank, cfg.flee
	local T = {}
	local states: { [Model]: State } = {}
	local forced: string? = nil

	local function st(model: Model): State
		local s = states[model]
		if not s then
			s = {}
			states[model] = s
			model.Destroying:Connect(function()
				states[model] = nil
			end)
		end
		return s
	end

	-- Rays that only stop at the world.
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true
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
		if Game.Monster and Game.Monster.models then
			for _, m in Game.Monster.models() do
				table.insert(list, m)
			end
		end
		rayParams.FilterDescendantsInstances = list
	end
	local function clearLine(a: Vector3, b: Vector3): boolean
		return workspace:Raycast(a, b - a, rayParams) == nil
	end

	local function inSeat(p: Player): boolean
		if p:GetAttribute("Riding") then
			return true
		end
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		return h ~= nil and h.SeatPart ~= nil
	end

	local function eyeOf(p: Player, r: BasePart): Vector3
		local head = p.Character and p.Character:FindFirstChild("Head") :: BasePart?
		return if head then head.Position else r.Position + Vector3.new(0, 1.5, 0)
	end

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

	local function turnToward(from: Vector3, to: Vector3, maxDeg: number): Vector3
		local a = math.min(math.acos(math.clamp(from:Dot(to), -1, 1)), math.rad(maxDeg))
		local left = CFrame.Angles(0, a, 0):VectorToWorldSpace(from)
		local right = CFrame.Angles(0, -a, 0):VectorToWorldSpace(from)
		return if left:Dot(to) >= right:Dot(to) then left else right
	end

	local function refuge(pos: Vector3, p: Player?): boolean
		if not cfg.refuge then
			return false
		end
		local ok, res = pcall(cfg.refuge, pos, p)
		return ok and res == true
	end

	local function cue(root: BasePart, kind: string, volume: number?)
		if cfg.cue then
			pcall(cfg.cue, root, kind, volume)
		end
	end

	-- Straight down onto whatever's under `p` (nil: nothing within reach).
	local function ground(p: Vector3): Vector3?
		local hit = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), rayParams)
		return if hit and hit.Material ~= Enum.Material.Water then hit.Position else nil
	end

	-- Away from `from`, as far as the way's open (a few headings tried; walls cut it short).
	local FLEE_ANGLES = { 0, 30, -30, 60, -60, 95, -95 }
	local function fleePoint(here: Vector3, from: Vector3, dist: number): Vector3
		local away = unitFlat(here - from, Vector3.zAxis)
		local jitter = (math.random() - 0.5) * 0.6
		local best, bestScore = here, -math.huge
		for _, deg in FLEE_ANGLES do
			local a = math.rad(deg) + jitter
			local dir = CFrame.Angles(0, a, 0):VectorToWorldSpace(away)
			local hit = workspace:Raycast(here + UP, dir * dist, rayParams)
			local len = if hit then (hit.Position - here - UP).Magnitude - 1.5 else dist
			local score = len + math.cos(a) * dist * 0.5
			if len > 2 and score > bestScore then
				best, bestScore = here + dir * len, score
			end
		end
		return ground(best) or best
	end

	-- A place about `dist` from `origin` along `dir`: the night's own pick, else the open way.
	local function spotAt(origin: Vector3, dir: Vector3, dist: number, clear: number): Vector3
		if cfg.spot then
			local ok, res = pcall(cfg.spot, origin, dir, dist, clear)
			if ok and typeof(res) == "Vector3" then
				return res
			end
		end
		refreshRays()
		local hit = workspace:Raycast(origin + UP, dir * dist, rayParams)
		local len = if hit then math.max(2, (hit.Position - origin - UP).Magnitude - 2) else dist
		local q = origin + dir * len
		return ground(q) or q
	end

	-- Walking it (it's held: Minions has stood it still this tick; once its step is done, walk it).
	local function steer(model: Model, goal: Vector3, speed: number)
		task.defer(function()
			local h = model:FindFirstChildOfClass("Humanoid")
			if h and model.Parent and h.Health > 0 and model:GetAttribute("MinionState") ~= "Dead" then
				h.WalkSpeed = speed
				h:MoveTo(goal)
			end
		end)
	end

	local function walk(s: State, model: Model, goal: Vector3, speed: number, t: number)
		local root = model.PrimaryPart :: BasePart
		if clearLine(root.Position + UP, goal + UP) then
			steer(model, goal, speed)
			return
		end
		local w = s.walk
		if not w then
			w = { path = PathfindingService:CreatePath(cfg.agent), points = {}, i = 0, nextAt = 0, busy = false }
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
		if wp and flat(wp.Position - root.Position).Magnitude < 2 then
			w.i += 1
			wp = w.points[w.i]
		end
		steer(model, if wp then wp.Position else goal, speed)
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

	local function seenBySomeone(pos: Vector3, range: number): boolean
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and (r.Position - pos).Magnitude < range and clearLine(eyeOf(p, r), pos) then
				return true
			end
		end
		return false
	end

	local function targetOf(model: Model): Player?
		local tid = model:GetAttribute("TargetId")
		if typeof(tid) ~= "number" or tid == 0 then
			return nil
		end
		local p = Players:GetPlayerByUserId(tid)
		return if p and Game.Survivors.isAlive(p) then p else nil
	end

	local function pick(s: State, dist: number): string
		if forced then
			return forced
		end
		local w = if dist < cfg.close
			then cfg.weights.close
			elseif dist <= cfg.near then cfg.weights.near
			else cfg.weights.far
		local weights: { [string]: number } = table.clone(w)
		if s.lastTactic and weights[s.lastTactic] then
			weights[s.lastTactic] *= cfg.repeatK
		end
		local total = 0
		for _, name in NAMES do
			total += weights[name] or 0
		end
		local roll = math.random() * total
		for _, name in NAMES do
			roll -= weights[name] or 0
			if roll <= 0 then
				return name
			end
		end
		return "charge"
	end

	local function finish(s: State)
		s.tactic = nil
	end

	local function startFlee(model: Model, root: BasePart, s: State, from: Vector3, who: { Player }, t: number)
		for _, p in who do
			Game.Minions.forget(model, p, FLEE.forget)
		end
		refreshRays()
		local here = root.Position
		local away = unitFlat(here - from, -unitFlat(root.CFrame.LookVector, Vector3.zAxis))
		local goal = if cfg.spot then spotAt(here, away, FLEE.dist, FLEE.gone) else fleePoint(here, from, FLEE.dist)
		s.tactic = { kind = "flee", from = from, goal = goal, untilT = t + FLEE.time }
		cue(root, "run", 1)
	end

	local function startFlank(root: BasePart, s: State, p: Player, pr: BasePart, t: number)
		refreshRays()
		local away = unitFlat(root.Position - pr.Position, -unitFlat(lookOf(p, pr), Vector3.zAxis))
		s.tactic = {
			kind = "flank",
			player = p,
			phase = "break",
			started = t,
			since = t,
			lastT = t,
			seen = 0,
			goal = spotAt(pr.Position, away, FLANK.breakDist, FLANK.breakDist * 0.7),
			nextGoal = 0,
			nextCue = t + rand(2, 3.5),
		}
		cue(root, "rustle", 0.8)
	end

	local function strike(model: Model, s: State, p: Player)
		finish(s)
		Game.Minions.engage(model, p)
	end

	local function flankStep(model: Model, root: BasePart, s: State, tac: State, t: number): boolean
		local dt = math.clamp(t - tac.lastT, 0, 0.3)
		tac.lastT = t
		local p: Player = tac.player
		local pr = if p.Parent and Game.Survivors.isAlive(p) then Game.Survivors.root(p) else nil
		if
			not pr
			or p:GetAttribute("Hidden")
			or p:GetAttribute("InCutscene")
			or inSeat(p)
			or refuge(pr.Position, p)
			or t - tac.started > FLANK.maxTime
		then
			finish(s)
			return false
		end
		refreshRays()
		local here = root.Position
		-- Anyone walking right into it while it's sneaking round: it has them.
		if tac.phase ~= "break" then
			for _, q in Game.Survivors.alivePlayers() do
				local qr = Game.Survivors.root(q)
				if
					qr
					and not q:GetAttribute("Hidden")
					and (qr.Position - here).Magnitude < FLANK.bump
					and clearLine(here + UP, qr.Position)
				then
					strike(model, s, q)
					return false
				end
			end
		end
		local dist = (pr.Position - here).Magnitude
		-- Caught at it: it comes then and there, or it's gone.
		if tac.phase ~= "break" then
			if watching(p, pr, root) then
				tac.seen += dt
				if tac.seen >= FLANK.seenTime then
					if math.random() < FLANK.seenCharge then
						strike(model, s, p)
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
			if (outOfSight and dist > 22) or flat(tac.goal - here).Magnitude < 4 or t - tac.since > FLANK.breakTime then
				tac.phase = "circle"
				tac.since = t
				tac.nextGoal = 0
			else
				walk(s, model, tac.goal, FLANK.breakSpeed, t)
				return true
			end
		end
		if tac.phase == "creep" and bearing:Dot(back) < math.cos(math.rad(FLANK.behind + 35)) then
			tac.phase = "circle" -- (they've turned without seeing it: round again)
			tac.since = t
			tac.nextGoal = 0
		end
		if tac.phase == "circle" then
			if bearing:Dot(back) > math.cos(math.rad(FLANK.behind)) then
				tac.phase = "creep"
				tac.since = t
			elseif t - tac.since > FLANK.circleTime then
				if dist <= cfg.near then
					strike(model, s, p)
					return false
				end
				startFlee(model, root, s, pr.Position, { p }, t)
				return true
			else
				if t >= tac.nextGoal or flat(tac.goal - here).Magnitude < 5 then
					tac.nextGoal = t + 1
					local dir = turnToward(bearing, back, FLANK.turn)
					tac.goal = spotAt(pr.Position, dir, FLANK.radius, FLANK.radius * 0.75)
				end
				walk(s, model, tac.goal, FLANK.circleSpeed, t)
				return true
			end
		end
		-- In from behind, slow and quiet.
		if dist <= FLANK.strike then
			strike(model, s, p)
			return false
		end
		if t - tac.since > FLANK.creepTime then
			if dist <= cfg.near then
				strike(model, s, p)
				return false
			end
			startFlee(model, root, s, pr.Position, { p }, t)
			return true
		end
		if t >= tac.nextCue and dist < 40 then
			tac.nextCue = t + rand(2, 3.4)
			cue(root, if math.random() < 0.7 then "step" else "brush", 0.5)
		end
		local speed = if flat(pr.AssemblyLinearVelocity).Magnitude > 6 then FLANK.creepCatch else FLANK.creepSpeed
		walk(s, model, pr.Position, speed, t)
		return true
	end

	local function fleeStep(model: Model, root: BasePart, s: State, tac: State, t: number): boolean
		local here = root.Position
		refreshRays()
		if t >= tac.untilT or (not anyoneWithin(here, FLEE.gone) and not seenBySomeone(here + UP, 160)) then
			finish(s)
			return false
		end
		if flat(tac.goal - here).Magnitude < 4 then
			tac.goal = fleePoint(here, tac.from, FLEE.dist * 0.6) -- (there, and still seen: on, farther)
		end
		walk(s, model, tac.goal, FLEE.speed, t)
		return true
	end

	-- Minions' onSpot: nil = straight in; "trail" = it flanks; false = it bolts.
	function T.onSpot(model: Model, player: Player, why: string?): string | boolean | nil
		local root = model.PrimaryPart
		local pr = Game.Survivors.root(player)
		if not root or not pr then
			return nil
		end
		if why == "bold" and not forced then
			return nil -- (one beam too many: that's always straight in)
		end
		local s = st(model)
		local choice = pick(s, (pr.Position - root.Position).Magnitude)
		s.lastTactic = choice
		local t = os.clock()
		if choice == "flank" then
			startFlank(root, s, player, pr, t)
			return "trail"
		elseif choice == "flee" then
			startFlee(model, root, s, pr.Position, { player }, t)
			return false
		end
		return nil
	end

	-- Minions' onHurt: a bullet may send it bolting (it still takes the round).
	function T.onHurt(model: Model, by: Player?, opts: { [string]: any }?)
		local root = model.PrimaryPart
		if not root then
			return
		end
		local s = st(model)
		local shot = opts ~= nil and opts.source == "Gun"
		local tac = s.tactic
		if tac and tac.kind == "flee" then
			if shot and by then
				Game.Minions.forget(model, by, FLEE.forget)
			else
				finish(s) -- (a bat that catches up with it turns it round)
			end
			return
		end
		if not shot or math.random() >= cfg.shotFlee then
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
		s.lastTactic = "flee"
		startFlee(model, root, s, from, who, os.clock())
	end

	-- Its own move this tick (from the def's hold): true = it moved itself, false = Minions has it
	-- now, nil = no move of its own going.
	function T.step(model: Model, t: number): boolean?
		local s = states[model]
		local tac = s and s.tactic
		if not s or not tac then
			return nil
		end
		local root = model.PrimaryPart
		local state = model:GetAttribute("MinionState")
		if not root or state == "Dead" then
			finish(s)
			return nil
		end
		if tac.kind == "flee" then
			return fleeStep(model, root, s, tac, t)
		end
		if state == "Chase" or state == "Hurt" or (cfg.cancel and cfg.cancel(model)) then
			finish(s) -- (hit mid-flank, or on someone now: Minions has it)
			return nil
		end
		return flankStep(model, root, s, tac, t)
	end

	-- Debug: what every one of these does on spotting someone from now on ("auto": the roll).
	-- (nil: just say what's set.)
	function T.force(name: any): string
		if name ~= nil then
			local n = if typeof(name) == "string" then string.lower(name) else nil
			forced = if n and table.find(NAMES, n) then n else nil
		end
		return forced or "auto"
	end

	function T.describe(model: Model): string
		local s = states[model]
		local tac = s and s.tactic
		local last = s and s.lastTactic
		if tac then
			return tac.kind .. (if tac.phase then ":" .. tac.phase else "")
		end
		return if last then "(last: " .. last .. ")" else ""
	end

	function T.reset()
		table.clear(states)
	end

	return T
end

return Tactics
