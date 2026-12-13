-- ModuleScript → Server.Nights.Night2.Attention
-- Night 2's mine attention director. Down here the things that hunt you are half blind: the
-- lost miners make out a light only from a little way off, and in the dark they go by sound.
-- So every survivor has an ATTENTION meter (0..1): how much the mine has HEARD of them. Running
-- feet on the rock are the main thing; walking about upright adds a little; the noises you make
-- (prying, levering the cart, wading, searching, a door, a gunshot) add to it, in bursts. An
-- electric torch left on carries too (its glare runs a long way down a drift); a candle is only
-- a candle. Quiet brings it down: standing still, crouching, pinching the candle out, hiding.
--   Low       nothing
--   Rising    now and then, far off down a drift, a lamp knocking, a boot on the rock (from where
--             one would come): the hint. The first time, one quiet line says why
--   Building  a wandering miner (Miners.ROAMER) comes out of the dark: a free one already about,
--             or one out of everyone's sight a long way off. It shuffles toward you, stops dead
--             and listens, shuffles on; then it stands in the dark ~25 studs off, listening, its
--             lamp knocking now and then. Walk about upright, run, keep your light up in its
--             view, and it makes you out and comes (Minions has it from there)
--   Full      it comes for you
-- Go quiet (crouch with no light, or hide) and it loses interest: it shuffles off out of earshot
-- (a spawned one well out of everyone's hearing is gone until it's needed again: the same one
-- comes back), and you get 2–4 minutes before anything is sent again.
-- Passes: every 3–6 minutes in the mine, careful or not, one comes by anyway. You hear it coming;
-- it stops ~24 studs off and listens for a few seconds; crouched still in the dark (or hidden)
-- you're nothing to it and it shuffles on. Moving about upright, running, wading, a light in its
-- view: it finds you.
-- Not harassing: one at a time on anyone, two at most across the party (anything chasing anyone
-- counts); nothing in the first two minutes, nor for a while after the blast (the teacher's
-- hunt is enough); nothing on anyone in a cutscene or hiding, or already chased, or with the
-- teacher close by; a bite or a death backs it right off. Running from something doesn't count
-- (nor for ~8 s after you've lost it: Miners.fleeing), and a miner that loses you stands a moment
-- listening, then goes.
-- It runs in the stages before and after the blast (WayOut … Charges, Ladder), not during the
-- blast or the escape. Only the wandering miners are sent: the ones at their posts (the pool,
-- the dig, the chapel, the lift room) keep to them.
-- Debug: GigglesDebug "night" "attention" [pass | send | set <0..1> | calm | recall | on | off |
-- auto | log | cover] (docs/NIGHTS.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Beam = require(script.Parent.Beam)
local Map = require(script.Parent.Map)
local Miners = require(script.Parent.Miners)

local Attention = {}

-- Tunables ------------------------------------------------------------------------------------------

local TICK = 0.25
local STAGES = { WayOut = true, Supplies = true, Store = true, Charges = true, Ladder = true }
local START_GRACE = 120 -- seconds after it first runs (the opening's in there) before anything's sent
local BLAST_QUIET = 75 -- nothing sent this long after the blast (the teacher hunts then)

-- The meter, per second. Sprinting alone: Rising ~20 s, Building ~40 s. Torch on and walking:
-- Rising ~50 s, Building ~90 s. Walking upright with a candle slowly drains; crouched, still, in
-- the dark, faster. The bursts (NOISE_*) are what a loud job adds.
local TORCH_GAIN = 0.0045
local TORCH_CROUCHED = 0.75 -- (x this, crouched)
local SPRINT_GAIN = 0.017 -- running feet (not while something's after you, nor just after)
local WALK_GAIN = 0.0015 -- walking about upright (crouch-walking adds nothing)
local QUIET_DECAY = 0.003 -- torch off
local DARK_DECAY = 0.002 -- ...and no candle either
local CROUCH_DECAY = 0.008 -- ...and crouched
local STILL_DECAY = 0.003 -- ...and standing still
local COVER_DECAY = 0.04 -- hidden
local SAFE_DECAY = 0.05 -- a seat, a cutscene
local AWAKE_GAIN = 1.2 -- gains x this after the blast
local SPRINT_SPEED = Config.WalkSpeed + 2 -- (as Survivors' "Sprint" noise)
-- Noises you make: radius x NOISE_GAIN, at most NOISE_MAX each and NOISE_BUCKET in a burst
-- (draining at NOISE_LEAK / s). Footsteps are counted above, not here.
local NOISE_GAIN = 0.0016
local NOISE_MAX = 0.2
local NOISE_BUCKET = 0.3
local NOISE_LEAK = 0.05
local NOISE_SCALE = { Splash = 0.12, Creak = 0.5 } -- (wading splashes every half second)
local NOISE_IGNORE = {
	Walk = true,
	Sprint = true,
	Shriek = true,
	Phone = true,
	Locker = true, -- (getting into a hiding place isn't held against you)
	[Miners.SETTLE] = true,
}

-- Levels (a little hysteresis on the way down).
local RISING, RISING_OFF = 0.30, 0.24
local BUILDING, BUILDING_OFF = 0.55, 0.45
local FULL = 0.98
local RECALL_AT = 0.32 -- one sent after you loses interest below this (unless it's on you)
local AFTER_RECALL = 0.22 -- and the meter drops to at most this

-- The hint: one quiet line, once a round, the first time it gets to Rising.
local HINT_LIGHT = "Your flashlight carries a long way down here."
local HINT_LOUD = "Every sound carries down here."
local HINT_COLOR = Color3.fromRGB(200, 206, 218)
-- Sounds off down the drifts (Miners.cue: a lamp knocking, a boot on rock), from a tunnel toward
-- where one would come from.
local RISING_EVERY = { 18, 32 } -- seconds apart while Rising (no one sent yet)
local RISING_DIST = { 70, 105 }
local RISING_VOLUME = 0.6
local BUILD_EVERY = { 9, 15 } -- once one's on its way (until its own sounds are in earshot)
local BUILD_DIST = { 45, 70 }
local BUILD_VOLUME = 0.8
local HINT_ROLLOFF = 120
local HEAR = 90 -- a miner's own cues carry this far (Miners' warn.range)
local CRACK_CHANCE = 0.18

-- Sending one.
local DISPATCH_RANGE = 260 -- a wandering miner already about this close comes...
local SPAWN_DIST = { 85, 140 } -- ...else one comes out of a drift out of sight this far off
local SPAWN_CLEAR = 65 -- (never nearer than this to anyone)
local SPAWN_TEACHER = 40 -- (nor to the teacher)
local SPAWNS = 2 -- spawned at most this many a round (+1 with 3+ of you); one that shuffled off out
-- of earshot comes back as the same one, one that's killed stays dead
local APPROACH_SPEED = 11
local FAR_SPEED = 15 -- (more than 120 studs off)
local APPROACH_MAX = 70 -- seconds to get there, or it's stuck: let it be, try again later
local SHUFFLE = { 4, 7 } -- it walks this long...
local LISTEN_STOP = { 1.2, 2.6 } -- ...then stops dead and listens this long
local STUCK_TIME = 8
local RETRY = 20
local LURK_DIST = 26 -- it stands this far off, listening...
local LURK_FAR = 40 -- ...and follows on if you get this far
local LURK_CUES = { 4, 8 } -- (its lamp knocking, a boot shifting, this often)
local CLOSE_SPEED = 14 -- Full (or it made you out): it comes in...
local CLOSE_MAX = 20 -- ...until you're in its sight (Minions does the rest)
local FREE_MAX = 12 -- left to Minions this long without it coming to anything: back to listening
local LOST_PAUSE = 3.5 -- lost them: it stands listening this long (Miners) before it goes
local LOW_RECALL = 6 -- crouched in the dark (or hidden) this long: it loses interest
local LEASE_MAX = 150 -- on you this long without coming for you: it loses interest
local LEAVE_DIST = 110 -- it shuffles off to a drift this far from everyone
local LEAVE_SPEED = 10
local LEAVE_MAX = 45
local LEAVE_VOLUME = 0.75
local GONE_DIST = 130 -- a spawned one this far from everyone, out of sight, is gone
local BUMP = 8 -- anyone walking right into one it's walking somewhere: Minions decides
local TEACHER_CLEAR = 70 -- the teacher this close (or on you): nothing new sent

-- Not harassing.
local PARTY_CAP = 2 -- pursuers across the party
local COOLDOWN = { 120, 240 } -- after one loses interest, passes you by, or you shake it off
local FULL_OVERRIDE = 60 -- a full meter cuts a cooldown short once it's this old
local BITE_BACKOFF = 75 -- hurt: nothing new sent for this long
local DEATH_BACKOFF = { 150, 240 } -- caught: this long after getting back up
local FLEE_GRACE = 8 -- after a chase: your running doesn't count

-- Passes.
local PASS_EVERY = { 200, 380 } -- seconds in the mine (out, not hidden)
local PASS_PARTY = 0.25 -- x(1 + this for each of you past the first)
local PASS_AWAKE = 0.85 -- x this after the blast
local PASS_GAP = 45 -- across the party, at least this far apart
local PASS_RETRY = 30 -- (mine seconds) couldn't come: try again this much later
local PASS_LISTEN = 24 -- it stops this far off...
local PASS_HOLD = { 5, 8 } -- ...and listens this long, then shuffles on
local PASS_SPEED = 10
local NOTICE_TIME = 2 -- seconds of a torch in its plain view, close, to make you out; walking
-- upright counts CONSPICUOUS.walk of that, and so on. Full within NOTICE_NEAR, nothing past NOTICE_FAR
local NOTICE_NEAR, NOTICE_FAR = 14, 40
local NOTICE_FADE = 0.15 -- (/s while you're doing nothing it can make out)
local HEARD_ONLY = 0.75 -- (sounds x this when it can't see you; a light it can't see barely counts)
local CONSPICUOUS = {
	torch = 1,
	glow = 0.2, -- a torch round a corner: the glare on the rock
	candle = 0.6,
	sprint = 1,
	wade = 0.8,
	wadeLow = 0.3,
	walk = 0.5,
	stand = 0.08,
	creep = 0.04,
}

-- State -----------------------------------------------------------------------------------------

type Meter = {
	a: number,
	level: string,
	cooldownUntil: number,
	cooldownFrom: number,
	retryAt: number,
	bittenAt: number,
	health: number?,
	down: boolean,
	chased: boolean,
	fleeUntil: number,
	mine: number,
	nextPass: number,
	nextHint: number,
	hintDir: Vector3?,
	hintDirAt: number,
	noise: number,
	hinted: boolean,
	lowSince: number?,
}

type Lease = {
	model: Model,
	target: Player,
	why: string, -- "attention" | "pass"
	phase: string, -- approach | lurk | close | free | prowlIn | listen | leave | chase
	since: number,
	started: number,
	spawned: boolean,
	walkUntil: number,
	stopUntil: number,
	pauseUntil: number,
	holdUntil: number,
	freedAt: number,
	lostSince: number?,
	nextCue: number,
	movedFrom: Vector3,
	movedAt: number,
	goal: Vector3?,
	notice: { [Player]: number },
}

export type Context = {
	stage: () -> string,
	patrol: () -> { Vector3 }, -- the teacher's live patrol points (only the open parts of the mine)
	blasted: () -> boolean,
	hides: { any }, -- the hiding places (Props.Locker)
}

local Game
local ctx: Context
local token = 0
local enabled = true -- (debug "off")
local override = false -- (debug "on": runs whatever the stage)
local logging = false
local active = false
local activated = false -- (the start grace runs from the first time it's on, once a round)
local activeSince = 0
local awake = false
local blastAt = -math.huge
local lastPassAt = -math.huge
local spawned = 0 -- spawned this round
local stash = 0 -- spawned ones that shuffled off out of earshot (they come back as the same one)
local spawnSeq = 0
local meters: { [Player]: Meter } = {}
local leases: { Lease } = {}

-- Helpers ----------------------------------------------------------------------------------------

local UP_CHEST = Vector3.new(0, 2, 0)
local UP_EYE = Vector3.new(0, 1.5, 0)
local O = Shared.Layout.Origin

local function rand(range: { number }): number
	return range[1] + math.random() * (range[2] - range[1])
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	return if f.Magnitude > 0.05 then f.Unit else fallback
end

local function flatSpeed(part: BasePart): number
	return flat(part.AssemblyLinearVelocity).Magnitude
end

local function log(...: any)
	if logging then
		print("[N2 Attention]", ...)
	end
end

local function seated(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function covered(p: Player): boolean
	return p:GetAttribute("Hidden") == true
end

-- A shape in the dark: crouched with no light at all, or hidden.
local function low(p: Player): boolean
	return covered(p) or (p:GetAttribute("Crouching") == true and not Beam.lit(p))
end

-- Out of their reach for now: hidden, or in a seat.
local function sheltered(p: Player): boolean
	return covered(p) or seated(p)
end

local function sprinting(p: Player, r: BasePart): boolean
	return p:GetAttribute("Crouching") ~= true and (p:GetAttribute("Sprinting") == true or flatSpeed(r) > SPRINT_SPEED)
end

local function nearestDist(pos: Vector3): number
	local best = math.huge
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if qr then
			best = math.min(best, (qr.Position - pos).Magnitude)
		end
	end
	return best
end

-- Rays that only stop at the world (not at anyone, any minion or the monster).
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
rayParams.RespectCanCollide = true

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
	for _, m in Game.Monster.models() do
		table.insert(list, m)
	end
	rayParams.FilterDescendantsInstances = list
end

local function canSee(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- Can any survivor within `range` see `pos`? (Call refreshRays first.)
local function seenBySomeone(pos: Vector3, range: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		local r = Game.Survivors.root(p)
		if r and (r.Position - pos).Magnitude < range and canSee(r.Position + UP_EYE, pos) then
			return true
		end
	end
	return false
end

-- Anyone (not hidden or seated) right up against it, in the open.
local function bumped(root: BasePart): boolean
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if
			qr
			and not q:GetAttribute("Hidden")
			and not seated(q)
			and (qr.Position - root.Position).Magnitude < BUMP
			and canSee(root.Position + UP_CHEST, qr.Position + UP_EYE)
		then
			return true
		end
	end
	return false
end

-- Anything chasing `p` right now (any minion)?
local function hunted(p: Player): boolean
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("TargetId") == p.UserId then
			local s = m:GetAttribute("MinionState")
			if s == "Chase" or s == "Hurt" then
				return true
			end
		end
	end
	return false
end

-- The teacher (awake) close by, or after them.
local function teacherNear(p: Player, at: Vector3): boolean
	local ok, near = pcall(function(): boolean
		local st = Game.Monster.state()
		if st == "Inactive" then
			return false
		end
		if (st == "Chase" or st == "Hunt") and Game.Monster.target() == p then
			return true
		end
		local _, _, mr = Game.Monster.parts()
		return mr ~= nil and (mr.Position - at).Magnitude < TEACHER_CLEAR
	end)
	return ok and near == true
end

local function teacherAt(): Vector3?
	local ok, at = pcall(function(): Vector3?
		local _, _, mr = Game.Monster.parts()
		return mr and mr.Position
	end)
	return if ok then at else nil
end

local function wet(pos: Vector3): boolean
	if Map.inWater(pos) then
		return true
	end
	for _, w in Shared.Layout.Water do
		if flat(pos - w.Center).Magnitude < w.Radius + 4 then
			return true
		end
	end
	return false
end

local function leaseFor(p: Player): Lease?
	for _, l in leases do
		if l.target == p then
			return l
		end
	end
	return nil
end

-- How many are after the party: the ones it sent (not shuffling off), and anything else on
-- someone (a miner, a blindling, a bat).
local function partyPursuers(): number
	local n = 0
	for _, l in leases do
		if l.phase ~= "leave" then
			n += 1
		end
	end
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:IsA("Model") and not Miners.leased(m) then
			local s = m:GetAttribute("MinionState")
			local tid = m:GetAttribute("TargetId")
			if (s == "Chase" or s == "Hurt") and typeof(tid) == "number" and tid ~= 0 then
				n += 1
			end
		end
	end
	return n
end

local function spawnCap(): number
	return SPAWNS + (if #Game.Nights.participants() >= 3 then 1 else 0)
end

local function passGap(): number
	local n = math.max(1, #Game.Nights.participants())
	return rand(PASS_EVERY) * (1 + PASS_PARTY * (n - 1)) * (if awake then PASS_AWAKE else 1)
end

local function meterOf(p: Player): Meter
	local M = meters[p]
	if not M then
		M = {
			a = 0,
			level = "Low",
			cooldownUntil = 0,
			cooldownFrom = 0,
			retryAt = 0,
			bittenAt = -math.huge,
			health = nil,
			down = false,
			chased = false,
			fleeUntil = 0,
			mine = 0,
			nextPass = passGap(),
			nextHint = 0,
			hintDir = nil,
			hintDirAt = -math.huge,
			noise = 0,
			hinted = false,
			lowSince = nil,
		}
		meters[p] = M
	end
	return M :: Meter
end

local function levelOf(M: Meter): string
	local a = M.a
	if a >= FULL then
		return "Full"
	elseif a >= BUILDING or (a >= BUILDING_OFF and (M.level == "Building" or M.level == "Full")) then
		return "Building"
	elseif a >= RISING or (a >= RISING_OFF and M.level ~= "Low") then
		return "Rising"
	end
	return "Low"
end

-- How easy `q` is to make out for one standing listening: 0 hidden / crouched still in the dark.
-- `see`: nothing between it and them (a light it can't see barely counts; a sound still carries).
local function conspicuous(q: Player, qr: BasePart, see: boolean): number
	if covered(q) or seated(q) or q:GetAttribute("InCutscene") then
		return 0
	end
	local crouch = q:GetAttribute("Crouching") == true
	local speed = flatSpeed(qr)
	local light = 0
	if Beam.torch(q) then
		light = if see then CONSPICUOUS.torch else CONSPICUOUS.glow
	elseif Beam.candle(q) and see then
		light = CONSPICUOUS.candle
	end
	local sound = 0
	if sprinting(q, qr) and speed > 3 then
		sound = CONSPICUOUS.sprint
	elseif speed > 3 then
		sound = if crouch then CONSPICUOUS.creep else CONSPICUOUS.walk
	elseif not crouch then
		sound = CONSPICUOUS.stand
	end
	if speed > 2 and Map.inWater(qr.Position) then
		sound = math.max(sound, if crouch then CONSPICUOUS.wadeLow else CONSPICUOUS.wade)
	end
	if not see then
		sound *= HEARD_ONLY
	end
	return math.max(light, sound)
end

-- A wandering miner already about, nobody's sent and on nobody, within `range` of `at`.
local function freeMiner(at: Vector3, range: number): Model?
	local best, bestD = nil, range
	for _, m in Miners.all(Miners.ROAMER) do
		local root = m.PrimaryPart
		local tid = m:GetAttribute("TargetId")
		if
			root
			and not Miners.leased(m)
			and not Miners.isFlinching(m)
			and m:GetAttribute("MinionState") == "Idle"
			and (tid == nil or tid == 0)
		then
			local dist = flat(root.Position - at).Magnitude
			if dist < bestD then
				best, bestD = m, dist
			end
		end
	end
	return best
end

-- A drift for one to come out of: one of the teacher's patrol points (so only the open parts of
-- the mine) `dist` off, not in the water, out of everyone's sight and well away from all of them
-- and from the teacher, as near `bearing` as it can be. nil: nowhere fits.
local function spawnSpot(r: BasePart, bearing: Vector3, dist: { number }): Vector3?
	refreshRays()
	local ta = teacherAt()
	local minions = workspace:FindFirstChild("Minions")
	local others: { Vector3 } = {}
	for _, m in if minions then minions:GetChildren() else {} do
		local mr = m:IsA("Model") and m.PrimaryPart
		if mr then
			table.insert(others, mr.Position)
		end
	end
	local best, bestScore = nil, math.huge
	local mid = (dist[1] + dist[2]) / 2
	for _, pt in ctx.patrol() do
		local d = flat(pt - r.Position).Magnitude
		if d >= dist[1] and d <= dist[2] and math.abs(pt.Y - r.Position.Y) < 40 and not wet(pt) then
			local ok = nearestDist(pt) >= SPAWN_CLEAR and not (ta and (ta - pt).Magnitude < SPAWN_TEACHER)
			if ok then
				for _, o in others do
					if (o - pt).Magnitude < 20 then
						ok = false
						break
					end
				end
			end
			if ok and not seenBySomeone(pt + UP_CHEST, 240) then
				local dir = flatUnit(pt - r.Position, bearing)
				local score = math.abs(d - mid) * 0.4 - dir:Dot(bearing) * 30
				if score < bestScore then
					best, bestScore = pt, score
				end
			end
		end
	end
	return best
end

-- Which way it would come from: the one on its way, else a wandering one already about, else a
-- drift somewhere off in the dark (kept for a minute, so the sounds keep coming from one place).
local function bearingFor(p: Player, M: Meter, r: BasePart, now: number): Vector3
	local l = leaseFor(p)
	local lr = l and l.model.PrimaryPart
	if lr then
		return flatUnit(lr.Position - r.Position, Vector3.zAxis)
	end
	local m = freeMiner(r.Position, DISPATCH_RANGE)
	local mr = m and m.PrimaryPart
	if mr then
		return flatUnit(mr.Position - r.Position, Vector3.zAxis)
	end
	if not M.hintDir or now - M.hintDirAt > 60 then
		local back = -flatUnit(r.CFrame.LookVector, Vector3.zAxis)
		local guess = CFrame.Angles(0, math.rad((math.random() - 0.5) * 160), 0):VectorToWorldSpace(back)
		local at = spawnSpot(r, guess, SPAWN_DIST)
		M.hintDir = if at then flatUnit(at - r.Position, guess) else guess
		M.hintDirAt = now
	end
	return M.hintDir :: Vector3
end

-- A sound off down a drift about `dist` away along `dir`: from a tunnel (a patrol point) that way
-- you can't see, else just from out there in the rock.
local function hintAt(r: BasePart, dir: Vector3, dist: number, kind: string, volume: number)
	refreshRays()
	local best, bestScore = nil, math.huge
	for _, pt in ctx.patrol() do
		local d = flat(pt - r.Position).Magnitude
		if d > dist - 25 and d < dist + 30 and math.abs(pt.Y - r.Position.Y) < 30 then
			local along = flatUnit(pt - r.Position, dir):Dot(dir)
			if along > 0.5 and not canSee(r.Position + UP_EYE, pt + UP_CHEST) then
				local score = math.abs(d - dist) - along * 25
				if score < bestScore then
					best, bestScore = pt, score
				end
			end
		end
	end
	Miners.cue(best or (r.Position + dir * dist), kind, volume, HINT_ROLLOFF)
end

-- Its own cues while it's being walked somewhere (Minions plays them only while it has it), as
-- Minions does: far, a lamp knocking now and then; nearer, its boots; close, a pick dragged.
local function bodyCues(l: Lease, now: number, volume: number)
	if now < l.nextCue then
		return
	end
	local root = l.model.PrimaryPart
	if not root then
		return
	end
	local near = nearestDist(root.Position)
	if near > HEAR then
		l.nextCue = now + 1
		return
	end
	local moving = flatSpeed(root) > 1.5
	local kind, gap
	if not moving then
		kind, gap = "rustle", rand({ 4, 8 })
	elseif near < HEAR * 0.35 then
		kind = if math.random() < 0.55 then "step" else "brush"
		gap = rand({ 1.3, 2.6 })
	elseif near < HEAR * 0.65 then
		kind = if math.random() < 0.5 then "step" else "rustle"
		gap = rand({ 2.4, 4.6 })
	else
		kind, gap = "rustle", rand({ 4.5, 8.5 })
	end
	if moving and near < HEAR * 0.55 and math.random() < CRACK_CHANCE then
		kind = "crack"
		gap += 1.2
	end
	Miners.cue(root, kind, volume)
	l.nextCue = now + gap
end

local function moved(l: Lease, root: BasePart, now: number)
	l.movedFrom = root.Position
	l.movedAt = now
end

local function stuck(l: Lease, root: BasePart, now: number): boolean
	if (root.Position - l.movedFrom).Magnitude > 4 then
		moved(l, root, now)
		return false
	end
	return now - l.movedAt > STUCK_TIME
end

local function describeLease(l: Lease): string
	local root = l.model.PrimaryPart
	local r = Game.Survivors.root(l.target)
	return string.format(
		"%s (%s) %s → %s, %s studs, %ds",
		l.model.Name,
		l.why,
		l.phase,
		l.target.Name,
		if root and r then tostring(math.floor((root.Position - r.Position).Magnitude)) else "?",
		math.floor(os.clock() - l.started)
	)
end

-- Leases --------------------------------------------------------------------------------------------

local function unlist(l: Lease)
	local i = table.find(leases, l)
	if i then
		table.remove(leases, i)
	end
end

-- Done with it: a spawned one well out of everyone's earshot (and sight) is gone; the rest are
-- let be where they are (it stands there in the dark, listening).
local function finish(l: Lease, why: string)
	unlist(l)
	local m = l.model
	local root = m.PrimaryPart
	if l.spawned and m.Parent and root and m:GetAttribute("MinionState") ~= "Dead" then
		refreshRays()
		if nearestDist(root.Position) >= GONE_DIST and not seenBySomeone(root.Position + UP_CHEST, 240) then
			Miners.despawn(m)
			stash += 1
			log("gone:", describeLease(l), why)
			return
		end
	end
	Miners.free(m)
	log("done:", describeLease(l), why)
end

-- Off it goes: to a drift well away from everyone (the nearest such, away from its survivor).
local function leaveSpot(l: Lease, root: BasePart): Vector3
	local r = Game.Survivors.root(l.target)
	local from = if r then r.Position else root.Position - root.CFrame.LookVector
	local away = flatUnit(root.Position - from, -flatUnit(root.CFrame.LookVector, Vector3.zAxis))
	local best, bestScore = nil, math.huge
	local far, farD = nil, -1
	for _, pt in ctx.patrol() do
		if not wet(pt) then
			local clear = nearestDist(pt)
			local d = (pt - root.Position).Magnitude
			if clear >= LEAVE_DIST then
				local score = d - (if flatUnit(pt - root.Position, away):Dot(away) > 0 then 60 else 0)
				if score < bestScore then
					best, bestScore = pt, score
				end
			elseif clear > farD then
				far, farD = pt, clear
			end
		end
	end
	return best or far or (root.Position + away * LEAVE_DIST)
end

-- It loses interest in its survivor. `cool`: they earned the breather (went quiet, hid, it passed
-- them by, they shook it off).
local function recall(l: Lease, why: string, cool: boolean, now: number)
	local M = meters[l.target]
	if M then
		M.a = math.min(M.a, AFTER_RECALL)
		if cool then
			M.cooldownFrom = now
			M.cooldownUntil = math.max(M.cooldownUntil, now + rand(COOLDOWN))
		end
		M.nextPass = math.max(M.nextPass, M.mine + passGap())
	end
	l.phase = "leave"
	l.since = now
	local root = l.model.PrimaryPart
	if root then
		moved(l, root, now)
		l.goal = leaveSpot(l, root)
		Miners.drive(l.model, l.goal, LEAVE_SPEED)
	end
	log("recall:", describeLease(l), why)
end

-- Couldn't get there (stuck, nowhere to go): let it be, no harm done; try again in a while.
local function abort(l: Lease, why: string, now: number)
	unlist(l)
	Miners.free(l.model)
	local M = meters[l.target]
	if M then
		M.retryAt = now + RETRY
	end
	log("abort:", describeLease(l), why)
end

-- Minions has it now (in its sight, or someone walked into it): it sees what it sees.
local function release(l: Lease, now: number, why: string)
	l.phase = "free"
	l.goal = nil
	l.freedAt = now
	Miners.drive(l.model, nil)
	log("free:", describeLease(l), why)
end

local function listenHere(l: Lease, now: number, phase: string)
	l.phase = phase
	l.since = now
	l.goal = nil
	l.nextCue = math.min(l.nextCue, now + rand({ 1.5, 3 }))
	local root = l.model.PrimaryPart
	if root then
		Miners.drive(l.model, root.Position, 0)
		moved(l, root, now)
	end
end

local function approachAgain(l: Lease, now: number)
	l.phase = "approach"
	l.since = now
	l.walkUntil = now + rand(SHUFFLE)
	l.stopUntil = 0
	local root = l.model.PrimaryPart
	if root then
		moved(l, root, now)
	end
end

local function send(p: Player, M: Meter, r: BasePart, why: string, now: number): Lease?
	local bearing = bearingFor(p, M, r, now)
	local m = freeMiner(r.Position, DISPATCH_RANGE)
	if not m and (stash > 0 or spawned < spawnCap()) then
		local at = spawnSpot(r, bearing, SPAWN_DIST) or spawnSpot(r, bearing, { SPAWN_DIST[1], 200 })
		if at then
			spawnSeq += 1
			m = Miners.spawnAt(at, r.Position - at, "N2Roamer:" .. spawnSeq, Miners.ROAMER)
			if m then
				m:SetAttribute("N2Roamer", true)
				if stash > 0 then
					stash -= 1
				else
					spawned += 1
				end
			end
		end
	end
	local root = m and m.PrimaryPart
	if not m or not root then
		M.retryAt = now + RETRY
		return nil
	end
	local l: Lease = {
		model = m,
		target = p,
		why = why,
		phase = if why == "pass" then "prowlIn" else "approach",
		since = now,
		started = now,
		spawned = m:GetAttribute("N2Roamer") == true,
		walkUntil = now + rand(SHUFFLE),
		stopUntil = 0,
		pauseUntil = 0,
		holdUntil = 0,
		freedAt = 0,
		lostSince = nil,
		nextCue = now + rand({ 1, 3 }),
		movedFrom = root.Position,
		movedAt = now,
		goal = nil,
		notice = {},
	}
	Miners.lease(m)
	table.insert(leases, l)
	if why == "pass" then
		lastPassAt = now
		-- Somewhere down a drift, a lamp knocks on a prop: here it comes.
		hintAt(r, flatUnit(root.Position - r.Position, bearing), rand(RISING_DIST), "crack", RISING_VOLUME)
	end
	M.nextHint = math.min(M.nextHint, now + rand({ 3, 6 }))
	log("send:", describeLease(l))
	return l
end

-- It's made someone out: it stops dead (its lamp knocks), and comes.
local function found(l: Lease, q: Player, now: number)
	l.target = q
	local M = meterOf(q)
	M.a = math.max(M.a, BUILDING + 0.1)
	local root = l.model.PrimaryPart
	if root then
		Miners.cue(root, "crack", 1)
		Miners.drive(l.model, root.Position, 0)
	end
	l.phase = "close"
	l.since = now
	l.pauseUntil = now + 0.8
	log("found:", describeLease(l))
end

-- Standing listening: anyone it can make out (see `conspicuous`). True: it found someone.
local function listen(l: Lease, root: BasePart, now: number, dt: number): boolean
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		local d = qr and (qr.Position - root.Position).Magnitude
		if qr and d and d < NOTICE_FAR then
			local see = canSee(root.Position + UP_CHEST, qr.Position + UP_EYE)
			local c = conspicuous(q, qr, see)
			if c > 0 then
				local f = math.clamp((NOTICE_FAR - d) / (NOTICE_FAR - NOTICE_NEAR), 0, 1)
				l.notice[q] = (l.notice[q] or 0) + dt * c * f / NOTICE_TIME
				if l.notice[q] >= 1 and (q == l.target or not leaseFor(q)) then
					found(l, q, now)
					return true
				end
			else
				l.notice[q] = math.max(0, (l.notice[q] or 0) - dt * NOTICE_FADE)
			end
		end
	end
	return false
end

-- Its lamp knocking, a boot shifting: what you hear of one standing in the dark near you.
local function standCues(l: Lease, root: BasePart, now: number)
	if now >= l.nextCue then
		Miners.cue(root, if math.random() < 0.6 then "rustle" else "step", 0.8)
		l.nextCue = now + rand(LURK_CUES)
	end
end

local function updateLease(l: Lease, now: number, dt: number)
	local m = l.model
	local root = m.PrimaryPart
	local state = m:GetAttribute("MinionState")
	if not m.Parent or not root or state == "Dead" then
		unlist(l) -- (killed: dead stays dead)
		Miners.free(m)
		log("dead:", describeLease(l))
		return
	end
	refreshRays()
	local p = l.target
	local M = meters[p]
	local tid = m:GetAttribute("TargetId")
	-- On someone: Minions has it (a chase is a chase).
	if state == "Chase" or state == "Hurt" then
		if l.phase ~= "chase" then
			log("chase:", describeLease(l))
		end
		l.phase = "chase"
		l.goal = nil
		l.lostSince = nil
		local who = if typeof(tid) == "number" and tid ~= 0 then Players:GetPlayerByUserId(tid) else nil
		if who and who ~= p and not leaseFor(who) then
			l.target = who
		end
		return
	end
	local alive = p.Parent ~= nil and Game.Survivors.isAlive(p)
	local r = if alive then Game.Survivors.root(p) else nil
	if l.phase == "chase" then
		-- Off them: it lost them (outrun, out of its sight, hidden). It stands a moment, head
		-- cocked (Miners), then it goes.
		if M then
			M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
		end
		l.lostSince = l.lostSince or now
		if alive and now - (l.lostSince :: number) < LOST_PAUSE then
			return
		end
		recall(l, "lost them", alive, now)
		return
	end
	if l.phase == "leave" then
		if bumped(root) then
			finish(l, "walked into") -- (Minions decides)
		elseif not l.goal or flat(l.goal - root.Position).Magnitude < 6 or now - l.since > LEAVE_MAX then
			finish(l, "shuffled off")
		elseif stuck(l, root, now) then
			finish(l, "stuck")
		else
			Miners.drive(m, l.goal, LEAVE_SPEED)
			bodyCues(l, now, LEAVE_VOLUME)
		end
		return
	end
	if not r or not M then
		recall(l, "gone", false, now)
		return
	end
	if p:GetAttribute("InCutscene") then
		if l.phase ~= "free" then
			Miners.drive(m, root.Position, 0) -- (everything holds for a cutscene)
		end
		return
	end
	local dist = (root.Position - r.Position).Magnitude
	-- Out of reach: it loses interest. On a pass it stands by your hiding place all the same,
	-- listening (only a seat sends it straight off).
	local passing = l.phase == "prowlIn" or l.phase == "listen"
	if (passing and seated(p)) or (not passing and sheltered(p)) then
		recall(l, "hid", true, now)
		return
	end
	if l.phase ~= "close" and l.phase ~= "free" and bumped(root) then
		release(l, now, "walked into") -- (Minions decides)
		return
	end

	if l.phase == "approach" then
		if dist <= LURK_DIST + 4 then
			listenHere(l, now, "lurk")
			log("lurking:", describeLease(l))
			return
		end
		if now - l.since > APPROACH_MAX or stuck(l, root, now) then
			abort(l, "couldn't get there", now)
			return
		end
		-- Shuffle, stop dead and listen, shuffle on.
		if now >= l.walkUntil and now >= l.stopUntil then
			l.stopUntil = now + rand(LISTEN_STOP)
			l.walkUntil = l.stopUntil + rand(SHUFFLE)
		end
		if now < l.stopUntil then
			Miners.drive(m, root.Position, 0)
			moved(l, root, now)
			return
		end
		l.goal = r.Position
		Miners.drive(m, r.Position, if dist > 120 then FAR_SPEED else APPROACH_SPEED)
		bodyCues(l, now, 0.85)
	elseif l.phase == "lurk" then
		if (M.lowSince and now - M.lowSince >= LOW_RECALL) or M.a < RECALL_AT then
			recall(l, "went quiet", true, now)
			return
		end
		if now - l.started > LEASE_MAX then
			recall(l, "too long", true, now)
			return
		end
		if dist > LURK_FAR then
			approachAgain(l, now) -- (they moved on: after them)
			return
		end
		Miners.drive(m, root.Position, 0)
		if listen(l, root, now, dt) then
			return
		end
		if M.a >= FULL and not low(p) then
			l.phase = "close"
			l.since = now
			moved(l, root, now)
			log("close:", describeLease(l))
			return
		end
		standCues(l, root, now)
	elseif l.phase == "close" then
		if now < l.pauseUntil then
			Miners.drive(m, root.Position, 0)
			return
		end
		if low(p) then
			listenHere(l, now, "lurk") -- (gone dark: it listens; it loses interest if they stay that way)
			return
		end
		local dark, lit = Miners.sight()
		if
			dist <= dark - 1
			or (Beam.lit(p) and dist <= lit - 3 and canSee(root.Position + UP_CHEST, r.Position + UP_EYE))
			or now - l.since > CLOSE_MAX
		then
			release(l, now, "in its sight") -- (Minions has it come)
			return
		end
		l.goal = r.Position
		Miners.drive(m, r.Position, CLOSE_SPEED)
		bodyCues(l, now, 1)
	elseif l.phase == "free" then
		-- Minions has it. It never made them out: back to listening (or it's lost interest).
		if now - l.freedAt > FREE_MAX then
			if (M.lowSince and now - M.lowSince >= LOW_RECALL) or M.a < RECALL_AT or now - l.started > LEASE_MAX then
				recall(l, "lost interest", true, now)
			elseif dist > LURK_FAR then
				approachAgain(l, now)
			else
				listenHere(l, now, "lurk")
			end
		end
	elseif l.phase == "prowlIn" then
		if flat(root.Position - r.Position).Magnitude <= PASS_LISTEN then
			listenHere(l, now, "listen")
			l.holdUntil = now + rand(PASS_HOLD)
			log("listening:", describeLease(l))
			return
		end
		if now - l.since > APPROACH_MAX or stuck(l, root, now) then
			abort(l, "couldn't get there", now)
			return
		end
		if listen(l, root, now, dt) then
			return
		end
		if now >= l.walkUntil and now >= l.stopUntil then
			l.stopUntil = now + rand(LISTEN_STOP)
			l.walkUntil = l.stopUntil + rand(SHUFFLE)
		end
		if now < l.stopUntil then
			Miners.drive(m, root.Position, 0)
			moved(l, root, now)
			return
		end
		l.goal = r.Position
		Miners.drive(m, r.Position, if dist > 120 then FAR_SPEED else PASS_SPEED)
		bodyCues(l, now, 0.9)
	elseif l.phase == "listen" then
		Miners.drive(m, root.Position, 0)
		if listen(l, root, now, dt) then
			return
		end
		standCues(l, root, now)
		if now >= l.holdUntil then
			recall(l, "passed by", true, now)
		end
	end
end

local function releaseAll()
	for _, l in leases do
		Miners.free(l.model)
	end
	table.clear(leases)
end

-- The meter ------------------------------------------------------------------------------------------

local function canSend(p: Player, M: Meter, r: BasePart, now: number, why: string): (boolean, string?)
	if now < activeSince + START_GRACE or now < blastAt + BLAST_QUIET then
		return false, "grace"
	elseif leaseFor(p) then
		return false, "busy"
	elseif p:GetAttribute("InCutscene") or sheltered(p) then
		return false, "safe"
	elseif hunted(p) or now < M.fleeUntil or Miners.fleeing(p) then
		return false, "pursued"
	elseif teacherNear(p, r.Position) then
		return false, "teacher"
	elseif now < M.bittenAt + BITE_BACKOFF then
		return false, "hurt"
	elseif now < M.retryAt then
		return false, "retry"
	elseif
		now < M.cooldownUntil and not (why == "attention" and M.a >= FULL and now >= M.cooldownFrom + FULL_OVERRIDE)
	then
		return false, "cooldown"
	elseif partyPursuers() >= PARTY_CAP then
		return false, "party"
	elseif why == "pass" and now < lastPassAt + PASS_GAP then
		return false, "spacing"
	end
	return true, nil
end

local function updateMeter(p: Player, M: Meter, now: number, dt: number)
	local alive = Game.Survivors.isAlive(p)
	local r = if alive then Game.Survivors.root(p) else nil
	if not r then
		M.down = M.down or not alive
		return
	end
	if M.down then
		-- Back on their feet after being caught: it backs right off.
		M.down = false
		M.a = 0
		M.health = nil
		M.cooldownFrom = now
		M.cooldownUntil = math.max(M.cooldownUntil, now + rand(DEATH_BACKOFF))
		M.nextPass = math.max(M.nextPass, M.mine + passGap())
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		if M.health and h.Health < M.health - 0.5 then
			M.bittenAt = now
		end
		M.health = h.Health
	end
	-- Something after them (or just lost): their running doesn't count.
	local chased = hunted(p)
	if M.chased and not chased then
		M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
	end
	M.chased = chased
	local lease = leaseFor(p)
	local fleeing = chased or now < M.fleeUntil or Miners.fleeing(p) or (lease ~= nil and lease.phase == "close")

	local out = not p:GetAttribute("InCutscene") and not seated(p)
	local rate
	if not out then
		rate = -SAFE_DECAY
	elseif covered(p) then
		rate = -COVER_DECAY
	else
		local torch = Beam.torch(p)
		local candle = Beam.candle(p)
		local crouch = p:GetAttribute("Crouching") == true
		local speed = flatSpeed(r)
		local gain = 0
		if torch then
			gain += TORCH_GAIN * (if crouch then TORCH_CROUCHED else 1)
		end
		if speed > 3 and sprinting(p, r) then
			if not fleeing then
				gain += SPRINT_GAIN
			end
		elseif speed > 3 and not crouch then
			gain += WALK_GAIN
		end
		gain *= if awake then AWAKE_GAIN else 1
		local loss = 0
		if not torch then
			loss += QUIET_DECAY
			if not candle then
				loss += DARK_DECAY
			end
			if crouch then
				loss += CROUCH_DECAY
			end
			if speed <= 1.5 then
				loss += STILL_DECAY
			end
		end
		rate = gain - loss
	end
	M.a = math.clamp(M.a + rate * dt, 0, 1)
	M.noise = math.max(0, M.noise - NOISE_LEAK * dt)
	if low(p) then
		M.lowSince = M.lowSince or now
	else
		M.lowSince = nil
	end
	local was = M.level
	M.level = levelOf(M)
	if M.level ~= was then
		log(p.Name, was, "→", M.level, string.format("%.2f", M.a))
		if was == "Low" then
			M.nextHint = now + rand({ 2, 5 })
		end
	end
	if not out or covered(p) then
		return
	end
	M.mine += dt
	if M.level ~= "Low" and not M.hinted then
		M.hinted = true
		local loud = sprinting(p, r) and flatSpeed(r) > 3 -- (their own feet tipped it over)
		Game.Nights.notify(p, if Beam.torch(p) and not loud then HINT_LIGHT else HINT_LOUD, HINT_COLOR)
	end

	-- Sounds off down the drifts: far off while it's only Rising; nearer once one's on its way
	-- (until its own sounds are in earshot).
	local coming = lease ~= nil and lease.phase ~= "leave"
	if (M.level ~= "Low" or coming) and now >= M.nextHint then
		local lr = lease and lease.model.PrimaryPart
		if not chased and (not lr or (lr.Position - r.Position).Magnitude > HEAR + 15) then
			local roll = math.random()
			local kind = if coming
				then (if roll < 0.4 then "rustle" elseif roll < 0.75 then "step" else "brush")
				else (if roll < 0.62 then "rustle" else "crack")
			hintAt(
				r,
				bearingFor(p, M, r, now),
				rand(if coming then BUILD_DIST else RISING_DIST),
				kind,
				if coming then BUILD_VOLUME else RISING_VOLUME
			)
			M.nextHint = now + rand(if coming then BUILD_EVERY else RISING_EVERY)
		else
			M.nextHint = now + 3
		end
	end

	-- Building: send one.
	if not lease and M.a >= BUILDING and canSend(p, M, r, now, "attention") then
		lease = send(p, M, r, "attention", now)
	end
	-- A pass, every few minutes down here.
	if not lease and M.mine >= M.nextPass then
		local ok, why = canSend(p, M, r, now, "pass")
		if ok then
			M.nextPass = M.mine + (if send(p, M, r, "pass", now) then passGap() else PASS_RETRY)
		elseif why ~= "grace" and why ~= "spacing" and why ~= "party" then
			M.nextPass = M.mine + PASS_RETRY
		end
	end
end

-- The tick --------------------------------------------------------------------------------------------

local function running(): boolean
	if not enabled then
		return false
	elseif override then
		return true
	end
	return STAGES[ctx.stage()] == true
end

local function step(dt: number)
	local now = os.clock()
	local on = running()
	if on and not active then
		active = true
		if not activated then
			activated = true
			activeSince = now
		end
		log("on")
	elseif not on and active then
		active = false
		releaseAll()
		log("off")
	end
	-- The blast: everything down here heard it.
	if not awake and ctx.blasted() then
		awake = true
		blastAt = now
		log("awake: the blast")
	end
	if not active then
		return
	end
	for _, l in table.clone(leases) do
		local ok, err = pcall(updateLease, l, now, dt)
		if not ok then
			warn("[N2 Attention] lease:", err)
			unlist(l)
			Miners.free(l.model)
		end
	end
	for _, p in Players:GetPlayers() do
		local status = p:GetAttribute("Status")
		if status == "Alive" or status == "Dead" then
			updateMeter(p, meterOf(p), now, dt)
		end
	end
end

local function loop(myToken: number)
	local last = os.clock()
	while myToken == token do
		task.wait(TICK)
		if myToken ~= token then
			break
		end
		local now = os.clock()
		local dt = math.min(now - last, 1)
		last = now
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[N2 Attention] step:", err)
		end
	end
end

-- Debug -----------------------------------------------------------------------------------------------

-- #9: wherever one can come from (the open patrol points), how far it is to the nearest hiding
-- place. (Crouching in the dark works anywhere; this is for a place to get into.)
local function coverReport(): { [string]: any }
	local spots: { Vector3 } = {}
	for _, h in ctx.hides do
		local exit = h.Exit
		if typeof(exit) == "CFrame" then
			table.insert(spots, exit.Position)
		elseif h.Model and h.Model.Parent then
			table.insert(spots, h.Model:GetPivot().Position)
		end
	end
	local worst = {}
	local sum, n, over = 0, 0, 0
	for _, pt in ctx.patrol() do
		local best = math.huge
		for _, s in spots do
			best = math.min(best, (s - pt).Magnitude)
		end
		sum += best
		n += 1
		if best > 45 then
			over += 1
		end
		table.insert(worst, { at = pt, d = best })
	end
	table.sort(worst, function(a, b)
		return a.d > b.d
	end)
	local lines = {}
	for i = 1, math.min(6, #worst) do
		local w = worst[i]
		table.insert(
			lines,
			string.format("%d studs at (%d, %d)", math.floor(w.d), math.floor(w.at.X - O.X), math.floor(w.at.Z - O.Z))
		)
	end
	return {
		hides = #spots,
		points = n,
		mean = if n > 0 then math.floor(sum / n) else 0,
		farther45 = over,
		worst = lines,
	}
end

local function report(): { [string]: any }
	local now = os.clock()
	local players = {}
	for p, M in meters do
		local l = leaseFor(p)
		table.insert(
			players,
			string.format(
				"%s: %.2f %s · cooldown %ds · hurt %s · mine %ds · pass in %ds%s%s",
				p.Name,
				M.a,
				M.level,
				math.max(0, math.ceil(M.cooldownUntil - now)),
				if now < M.bittenAt + BITE_BACKOFF then math.ceil(M.bittenAt + BITE_BACKOFF - now) .. "s" else "no",
				math.floor(M.mine),
				math.max(0, math.ceil(M.nextPass - M.mine)),
				if now < M.fleeUntil then " · fleeing" else "",
				if l then " · " .. describeLease(l) else ""
			)
		)
	end
	local list = {}
	for _, l in leases do
		table.insert(list, describeLease(l))
	end
	local out = {
		running = active,
		mode = if not enabled then "off" elseif override then "forced on" else "auto",
		stage = ctx.stage(),
		grace = if active
			then math.max(0, math.ceil(math.max(activeSince + START_GRACE, blastAt + BLAST_QUIET) - now))
			else nil,
		awake = awake,
		pursuers = partyPursuers() .. "/" .. PARTY_CAP,
		spawns = string.format("%d/%d spawned, %d gone off", spawned, spawnCap(), stash),
		players = players,
		leases = list,
	}
	for _, line in players do
		print("[N2 Attention]", line)
	end
	return out
end

-- GigglesDebug:Invoke("night", "attention", arg): no arg = the report (each survivor's meter,
-- level, cooldown, mine time, next pass; what's been sent). "pass" / "send": one comes by / is
-- sent at you now (ignoring the timers and the caps). "set 0.7": your meter. "calm": your meter to
-- 0 and no cooldowns. "recall": the one after you loses interest. "on" (runs whatever the stage) /
-- "off" / "auto". "log": print what it does as it does it (toggle). "cover": how far the drifts
-- one can come from are from a hiding place.
local function debugCommand(player: Player, arg: any): any
	local word, rest = string.match(tostring(arg or ""), "^%s*(%S*)%s*(.-)%s*$")
	word = string.lower(word or "")
	local now = os.clock()
	local M = meterOf(player)
	if word == "pass" or word == "send" then
		local r = Game.Survivors.root(player)
		if not active then
			return "not running (stage " .. tostring(ctx.stage()) .. "): try 'on'"
		elseif not r then
			return "no body"
		end
		local old = leaseFor(player)
		if old then
			finish(old, "debug")
		end
		local l = send(player, M, r, if word == "pass" then "pass" else "attention", now)
		if l and word == "send" then
			M.a = math.max(M.a, BUILDING)
		end
		return if l
			then describeLease(l)
			else "nothing to send (no wandering miner about, no spawns left or nowhere out of sight)"
	elseif word == "set" then
		M.a = math.clamp(tonumber(rest) or 0, 0, 1)
	elseif word == "calm" then
		M.a = 0
		M.cooldownUntil = 0
		M.retryAt = 0
		M.bittenAt = -math.huge
		M.fleeUntil = 0
	elseif word == "recall" then
		local l = leaseFor(player)
		if l and l.phase ~= "chase" then
			recall(l, "debug", false, now)
		end
	elseif word == "on" then
		enabled, override = true, true
	elseif word == "off" then
		enabled, override = false, false
	elseif word == "auto" then
		enabled, override = true, false
	elseif word == "log" then
		logging = not logging
		return "log " .. (if logging then "on" else "off")
	elseif word == "cover" then
		return coverReport()
	end
	return report()
end

-- Lifecycle ----------------------------------------------------------------------------------------

-- Once, from Objectives.init. `debug` is Night.debug.
function Attention.build(game_, context: Context, debug: { [string]: any })
	Game = game_
	ctx = context
	debug.attention = debugCommand
	-- The noises you make down here (not footsteps: those are counted from how you move).
	Game.Noise.listen(function(_: Vector3, radius: number, kind: string, source: Player?)
		if not active or not source or NOISE_IGNORE[kind] then
			return
		end
		local M = meters[source]
		if
			not M
			or seated(source)
			or source:GetAttribute("InCutscene")
			or M.chased
			or os.clock() < M.fleeUntil
			or Miners.fleeing(source)
		then
			return
		end
		local bump = math.min(NOISE_MAX, radius * NOISE_GAIN * (NOISE_SCALE[kind] or 1))
		bump *= if awake then AWAKE_GAIN else 1
		bump = math.min(bump, math.max(0, NOISE_BUCKET - M.noise))
		M.noise += bump
		M.a = math.min(1, M.a + bump)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		meters[p] = nil
	end)
end

-- Round start (after Miners.reset).
function Attention.reset()
	token += 1
	releaseAll()
	table.clear(meters)
	active = false
	activated = false
	activeSince = 0
	awake = false
	blastAt = -math.huge
	lastPassAt = -math.huge
	spawned = 0
	stash = 0
	task.spawn(loop, token)
end

function Attention.stop()
	token += 1
	releaseAll()
	table.clear(meters)
	active = false
end

return Attention
