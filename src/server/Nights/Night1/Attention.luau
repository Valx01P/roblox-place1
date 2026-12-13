-- ModuleScript → Server.Nights.Night1.Attention
-- Night 1's woods attention director. Out in the woods every survivor has an ATTENTION meter
-- (0..1): how much the things in the trees have noticed of them. A torch left on is the main
-- thing; running feet and the noises you make (searching, a door, a gunshot, the car) add to it.
-- Torch off, crouching, a thicket, a hiding place or a refuge (Enemies.refuge) bring it down.
--   Low       nothing
--   Rising    now and then, far off in the dark, a rustle or a twig snapping (toward where one
--             would come from): the hint. The first time, one quiet line says why
--   Building  a grinner is SENT (Enemies' levers): the nearest den's, or one out of your sight far
--             behind you. It walks up out of earshot; from ~80 studs the stalk system (Minions'
--             stalk) has it: it trails you tree to tree, closing in, its cues getting nearer
--   Full      it comes for you
-- Go quiet (crouch with the torch off, get into a thicket, hide, reach a refuge) and it loses
-- interest: it walks off, back to its den or away out of earshot (a spawned one that's out of
-- everyone's earshot is gone until it's needed again: the same one comes back), and you get
-- 2–4 minutes before anything is sent again.
-- Passes: every 3–6 minutes of woods time, careful or not, one comes by anyway. You hear it coming,
-- it walks past ~30 studs to one side, and if you're hidden or keeping still in the dark it walks
-- on and away. A torch, running, or walking about upright near it, and it finds you.
-- Not harassing: one at a time on anyone, two at most across the party; nothing in the first 90 s;
-- nothing on anyone in a cutscene, in the car, in a refuge, or already stalked or chased; a bite
-- or a death backs it right off. Running from something doesn't count (nor for ~8 s after you've
-- lost it), and Enemies' forestHold lets a grinner lose you if you get 40 studs off and out of
-- its sight for a moment.
-- It runs in the Woods stage once the prologue has left the car (Prologue "School" / "Done").
-- While it runs, the grinners trail only whom it sends (Enemies.direct): the counting no longer
-- sets them all off at once, it wakes the woods instead (the meter climbs faster, a pass soon).
-- Debug: GigglesDebug "night" "attention" [pass | send | set <0..1> | calm | recall | on | off |
-- auto | log] (docs/NIGHTS.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Enemies = require(script.Parent.Enemies)

local Attention = {}

-- Tunables ------------------------------------------------------------------------------------------

local TICK = 0.25
local STAGES = { Woods = true } -- Objectives stages it runs in...
local PROLOGUE_OUT = { School = true, Done = true } -- ...once the prologue has left the car
local START_GRACE = 90 -- seconds after it starts before anything is sent (hints only)

-- The meter, per second. Torch on alone: Rising ~35 s, Building ~65 s, Full ~2 min (walking: a
-- little sooner). Torch off and walking it slowly drains; crouched or still, faster.
local LIGHT_GAIN = 0.0085
local LIGHT_CROUCHED = 0.75 -- (x this, crouched)
local SPRINT_GAIN = 0.016 -- running feet (not while something's after you, nor just after)
local WALK_GAIN = 0.002 -- walking about upright (crouch-walking adds nothing)
local DARK_DECAY = 0.006 -- torch off
local CROUCH_DECAY = 0.010 -- ...and crouched
local STILL_DECAY = 0.004 -- ...and standing still
local COVER_DECAY = 0.04 -- hidden, or crouched in a thicket
local SAFE_DECAY = 0.05 -- a refuge, a seat, a cutscene
local AWAKE_GAIN = 1.3 -- gains x this once the counting has woken the woods
local SPRINT_SPEED = Config.WalkSpeed + 2 -- (as Survivors' "Sprint" noise)
-- Noises you make: radius x NOISE_GAIN, at most NOISE_MAX each and NOISE_BUCKET in a burst
-- (draining at NOISE_LEAK / s). Footsteps are counted above, not here.
local NOISE_GAIN = 0.0012
local NOISE_MAX = 0.2
local NOISE_BUCKET = 0.3
local NOISE_LEAK = 0.06
local NOISE_SCALE = { Wind = 0.35 } -- (the crank is every half second)
local NOISE_IGNORE = { Walk = true, Sprint = true, Shriek = true, Phone = true }

-- Levels (a little hysteresis on the way down).
local RISING, RISING_OFF = 0.30, 0.24
local BUILDING, BUILDING_OFF = 0.55, 0.45
local FULL = 0.98
local RECALL_AT = 0.32 -- one sent after you loses interest below this (unless it's on you)
local AFTER_RECALL = 0.22 -- and the meter drops to at most this

-- The hint: one quiet line, once a round, the first time it gets to Rising.
local HINT_LIGHT = "Your light carries out here."
local HINT_LOUD = "Sound carries out here."
local HINT_COLOR = Color3.fromRGB(200, 206, 218)
-- Sounds out in the dark (Stalk* foley via Enemies.cue), toward where one would come from.
local RISING_EVERY = { 18, 32 } -- seconds apart while Rising (no one sent yet)
local RISING_DIST = { 85, 100 }
local RISING_VOLUME = 0.6
local BUILD_EVERY = { 9, 15 } -- once one's on its way (until its own steps are in earshot)
local BUILD_DIST = { 58, 72 }
local BUILD_VOLUME = 0.8
local HINT_ROLLOFF = 125
local HEAR = 105 -- a grinner's own cues carry this far (its def's warn.range)
local CRACK_CHANCE = 0.18

-- Sending one.
local DISPATCH_RANGE = 300 -- a den's (or any idle) grinner this close comes...
local SPAWN_DIST = 115 -- ...else one comes out of your sight this far behind you
local PASS_SPAWN = 130
local SPAWNS = 2 -- spawned at most this many a round (+1 with 3+ of you); one that walked off out
-- of earshot comes back as the same one, one that's killed stays dead
local RELEASE_DIST = 80 -- the stalk system takes over this close (it picks up a dark trail at 90)
local REAPPROACH_DIST = 55 -- (lost the trail: walked in closer, at most REAPPROACH times)
local REAPPROACH = 2
local LOST_TRAIL = 4 -- seconds off the trail before that
local APPROACH_SPEED = 15
local FAR_SPEED = 20 -- (more than 150 studs off)
local APPROACH_MAX = 50 -- seconds to get there, or it's stuck: let it be, try again later
local STUCK_TIME = 7
local RETRY = 20
local CLOSE_SPEED = 18 -- Full: it comes in...
local CLOSE_DIST = 22 -- ...until it can see you this close (Minions does the rest)
local CLOSE_MAX = 20
local LOW_RECALL = 6 -- crouched with the torch off (or in cover) this long: it loses interest
local LEASE_MAX = 180 -- on you this long without coming for you: it loses interest
local LEAVE_DIST = 125 -- it walks off this far (or home to its den, if that's out of earshot)
local LEAVE_SPEED = 12
local LEAVE_MAX = 40
local LEAVE_VOLUME = 0.75
local GONE_DIST = 150 -- a spawned one this far from everyone, out of sight, is gone
local BUMP = 12 -- anyone walking right into one it's walking somewhere: Minions decides

-- Not harassing.
local PARTY_CAP = 2 -- pursuers across the party (one per survivor: Minions' perTarget too)
local COOLDOWN = { 120, 240 } -- after one loses interest, passes you by, or you shake it off
local FULL_OVERRIDE = 60 -- a full meter cuts a cooldown short once it's this old
local BITE_BACKOFF = 75 -- hurt: nothing new sent for this long
local DEATH_BACKOFF = { 150, 240 } -- caught: this long after getting back up
local FLEE_GRACE = 8 -- after a chase: your running doesn't count

-- Passes.
local PASS_EVERY = { 180, 360 } -- seconds of woods time (out there, not hidden, not safe)
local PASS_PARTY = 0.25 -- x(1 + this for each of you past the first)
local PASS_AWAKE = 0.8 -- x this once the woods are awake
local PASS_GAP = 45 -- across the party, at least this far apart
local PASS_RETRY = 30 -- (woods seconds) couldn't come: try again this much later
local PASS_OFFSET = { 24, 34 } -- it walks by this far to one side of you...
local PASS_ENTRY = 85 -- ...from this far before you...
local PASS_EXIT = 90 -- ...to this far past
local PASS_IN_SPEED = 10 -- (on its way, within 140 studs)
local PASS_SPEED = 8
local PASS_MAX = 45
local NOTICE_TIME = 2 -- seconds of a torch in its plain view, close, to find you; walking upright
-- counts CONSPICUOUS.walk of that, and so on. Full within NOTICE_NEAR, nothing past NOTICE_FAR
local NOTICE_NEAR, NOTICE_FAR = 30, 60
local HEARD_ONLY = 0.6 -- (x this when it can't see you, only hear you)
local CONSPICUOUS = { light = 1, sprint = 1, walk = 0.55, stand = 0.12, creep = 0.04 }
-- The counting wakes the woods: everyone out there gets this much, and a pass this soon.
local COUNT_BUMP = 0.2
local COUNT_PASS = { 20, 40 }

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
	woods: number,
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
	phase: string, -- approach | stalk | close | prowlIn | prowl | leave | chase
	since: number,
	started: number,
	spawned: boolean,
	releaseAt: number,
	reapproach: number,
	idleSince: number?,
	closedAt: number,
	pauseUntil: number,
	nextCue: number,
	movedFrom: Vector3,
	movedAt: number,
	dir: Vector3,
	side: number,
	offset: number,
	goal: Vector3?,
	notice: { [Player]: number },
}

local Game
local prologueState: () -> string = function(): string
	return "Done"
end
local token = 0
local enabled = true -- (debug "off")
local override = false -- (debug "on": runs whatever the stage or the prologue)
local logging = false
local active = false
local activeSince = 0
local awake = false
local lastPassAt = -math.huge
local spawned = 0 -- spawned this round
local stash = 0 -- spawned ones that walked off out of earshot (they come back as the same one)
local spawnSeq = 0
local meters: { [Player]: Meter } = {}
local leases: { Lease } = {}

-- Helpers ----------------------------------------------------------------------------------------

local UP_CHEST = Vector3.new(0, 2, 0)
local UP_EYE = Vector3.new(0, 1.5, 0)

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
		print("[Attention]", ...)
	end
end

local function seated(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Hidden, or crouched in a thicket.
local function covered(p: Player): boolean
	return p:GetAttribute("Hidden") == true or p:GetAttribute("InBush") == true
end

-- A shape in the dark: crouched with the torch off, or covered.
local function low(p: Player): boolean
	return covered(p) or (p:GetAttribute("Crouching") == true and not p:GetAttribute("FlashlightOn"))
end

-- Out of their reach for now: hidden, in a seat, somewhere safe.
local function sheltered(p: Player, r: BasePart): boolean
	return p:GetAttribute("Hidden") == true or seated(p) or Enemies.refuge(r.Position, nil)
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

-- Anyone (not hidden or seated) right up against it, in the open.
local function bumped(root: BasePart): boolean
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if
			qr
			and not q:GetAttribute("Hidden")
			and not seated(q)
			and (qr.Position - root.Position).Magnitude < BUMP
			and Enemies.canSee(root.Position + UP_CHEST, qr.Position + UP_EYE)
		then
			return true
		end
	end
	return false
end

-- Is anything chasing `p` (any minion), or stalking them?
local function hunters(p: Player): (boolean, boolean)
	local chased, stalked = false, false
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("TargetId") == p.UserId then
			local s = m:GetAttribute("MinionState")
			if s == "Chase" or s == "Hurt" then
				chased = true
			elseif s == "Stalk" then
				stalked = true
			end
		end
	end
	return chased, stalked
end

local function leaseFor(p: Player): Lease?
	for _, l in leases do
		if l.target == p then
			return l
		end
	end
	return nil
end

-- How many are after the party: the ones it sent (not walking off), and any others trailing or
-- chasing someone.
local function partyPursuers(): number
	local n = 0
	for _, l in leases do
		if l.phase ~= "leave" then
			n += 1
		end
	end
	for _, m in Enemies.grinners() do
		if not Enemies.leased(m) then
			local s = m:GetAttribute("MinionState")
			local tid = m:GetAttribute("TargetId")
			if (s == "Stalk" or s == "Chase") and typeof(tid) == "number" and tid ~= 0 then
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
			woods = 0,
			nextPass = passGap(),
			nextHint = 0,
			hintDir = nil,
			hintDirAt = 0,
			noise = 0,
			hinted = false,
			lowSince = nil,
		}
		meters[p] = M
	end
	return M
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

-- How easy `q` is to make out (for a pass): 0 hidden / in cover / crouched still in the dark.
local function conspicuous(q: Player, qr: BasePart): number
	if covered(q) or seated(q) or q:GetAttribute("InCutscene") then
		return 0
	end
	local crouch = q:GetAttribute("Crouching") == true
	local speed = flatSpeed(qr)
	local c = if q:GetAttribute("FlashlightOn") then CONSPICUOUS.light else 0
	if speed > SPRINT_SPEED and not crouch then
		c = math.max(c, CONSPICUOUS.sprint)
	elseif speed > 3 then
		c = math.max(c, if crouch then CONSPICUOUS.creep else CONSPICUOUS.walk)
	elseif not crouch then
		c = math.max(c, CONSPICUOUS.stand)
	end
	return c
end

-- An idle grinner nobody's sent (not a debug one) within `range` of `at`: the nearest.
local function freeGrinner(at: Vector3, range: number): Model?
	local best, bestD = nil, range
	for _, m in Enemies.grinners() do
		local root = m.PrimaryPart
		local tid = m:GetAttribute("TargetId")
		if
			root
			and not Enemies.leased(m)
			and not Enemies.isDebug(m)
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

-- Which way it would come from: the one on its way, else the nearest idle one, else somewhere
-- behind you (kept for a minute, so the sounds keep coming from the same dark).
local function bearingFor(p: Player, M: Meter, r: BasePart, now: number): Vector3
	local l = leaseFor(p)
	local lr = l and l.model.PrimaryPart
	if lr then
		return flatUnit(lr.Position - r.Position, Vector3.zAxis)
	end
	local m = freeGrinner(r.Position, DISPATCH_RANGE)
	local mr = m and m.PrimaryPart
	if mr then
		return flatUnit(mr.Position - r.Position, Vector3.zAxis)
	end
	if not M.hintDir or now - M.hintDirAt > 60 then
		local back = -flatUnit(r.CFrame.LookVector, Vector3.zAxis)
		M.hintDir = CFrame.Angles(0, math.rad((math.random() - 0.5) * 140), 0):VectorToWorldSpace(back)
		M.hintDirAt = now
	end
	return M.hintDir :: Vector3
end

-- A sound out in the dark, `dist` studs off along `dir` (on the ground; never from a refuge).
local function hintAt(r: BasePart, dir: Vector3, dist: number, kind: string, volume: number)
	local q = r.Position + dir * dist
	if Enemies.refuge(q, nil) then
		q = r.Position - dir * dist
	end
	local g = Enemies.groundAt(q)
	local at = if g then g + UP_EYE else Vector3.new(q.X, r.Position.Y + 1, q.Z)
	Enemies.cue(at, kind, volume, HINT_ROLLOFF)
end

-- Its own cues while it's being walked somewhere (Minions plays them only while it has it), as
-- Minions does: far, a rustle now and then; nearer, soft steps; close, brush and a branch.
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
		kind, gap = "rustle", rand({ 4, 9 })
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
	Enemies.cue(root, kind, volume)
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
		tostring(l.model:GetAttribute("SpawnId") or l.model.Name),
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
-- let be where they are (a den's grinner waits about its den again).
local function finish(l: Lease, why: string)
	unlist(l)
	local m = l.model
	local root = m.PrimaryPart
	if
		l.spawned
		and m.Parent
		and root
		and m:GetAttribute("MinionState") ~= "Dead"
		and nearestDist(root.Position) >= GONE_DIST
		and not Enemies.seenBySomeone(root.Position + UP_CHEST, 240)
	then
		Enemies.despawn(m)
		stash += 1
		log("gone:", describeLease(l), why)
		return
	end
	Enemies.free(m)
	log("done:", describeLease(l), why)
end

-- Off it goes: no more trailing anyone; back to its den if that's out of earshot, else away.
local function leaveSpot(l: Lease, root: BasePart): Vector3
	local home = l.model:GetAttribute("Home")
	if typeof(home) == "Vector3" and nearestDist(home) >= LEAVE_DIST then
		return home
	end
	local r = Game.Survivors.root(l.target)
	local from = if r then r.Position else root.Position - root.CFrame.LookVector
	local away = flatUnit(root.Position - from, -flatUnit(root.CFrame.LookVector, Vector3.zAxis))
	return Enemies.woodsSpot(root.Position, away, LEAVE_DIST, LEAVE_DIST * 0.8) or (root.Position + away * LEAVE_DIST)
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
		M.nextPass = math.max(M.nextPass, M.woods + passGap())
	end
	l.phase = "leave"
	l.since = now
	Enemies.setTrail(l.model, false)
	local root = l.model.PrimaryPart
	if root then
		moved(l, root, now)
		l.goal = leaveSpot(l, root)
		Enemies.drive(l.model, l.goal, LEAVE_SPEED)
	end
	log("recall:", describeLease(l), why)
end

-- Couldn't get there (stuck, nowhere to go): let it be, no harm done; try again in a while.
local function abort(l: Lease, why: string, now: number)
	unlist(l)
	Enemies.free(l.model)
	local M = meters[l.target]
	if M then
		M.retryAt = now + RETRY
	end
	log("abort:", describeLease(l), why)
end

-- The stalk system has it now: it trails whoever it picks up (it may be a friend).
local function toStalk(l: Lease)
	l.phase = "stalk"
	l.goal = nil
	l.idleSince = nil
	Enemies.drive(l.model, nil)
	Enemies.setTrail(l.model, true)
end

local function send(p: Player, M: Meter, r: BasePart, why: string, now: number): Lease?
	local bearing = bearingFor(p, M, r, now)
	local m = freeGrinner(r.Position, DISPATCH_RANGE)
	if not m and (stash > 0 or spawned < spawnCap()) then
		local at = Enemies.woodsSpot(
			r.Position,
			bearing,
			if why == "pass" then PASS_SPAWN else SPAWN_DIST,
			(if why == "pass" then PASS_SPAWN else SPAWN_DIST) * 0.75
		)
		if at then
			spawnSeq += 1
			m = Enemies.spawnAt("Attention:" .. spawnSeq, Enemies.FOREST, at, r.Position)
			if m then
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
	local id = m:GetAttribute("SpawnId")
	local l: Lease = {
		model = m,
		target = p,
		why = why,
		phase = if why == "pass" then "prowlIn" else "approach",
		since = now,
		started = now,
		spawned = typeof(id) == "string" and string.sub(id, 1, 10) == "Attention:",
		releaseAt = RELEASE_DIST,
		reapproach = 0,
		idleSince = nil,
		closedAt = -math.huge,
		pauseUntil = 0,
		nextCue = now + rand({ 1, 3 }),
		movedFrom = root.Position,
		movedAt = now,
		dir = flatUnit(r.Position - root.Position, -flatUnit(r.CFrame.LookVector, Vector3.zAxis)),
		side = if math.random() < 0.5 then 1 else -1,
		offset = rand(PASS_OFFSET),
		goal = nil,
		notice = {},
	}
	Enemies.lease(m)
	Enemies.setTrail(m, false)
	table.insert(leases, l)
	if why == "pass" then
		lastPassAt = now
		-- Somewhere out there, a branch: here it comes.
		hintAt(r, flatUnit(root.Position - r.Position, bearing), rand(RISING_DIST), "crack", RISING_VOLUME)
	end
	M.nextHint = math.min(M.nextHint, now + rand({ 3, 6 }))
	log("send:", describeLease(l))
	return l
end

-- It's made someone out on a pass: it stops dead (a branch cracks), and comes.
local function found(l: Lease, q: Player, now: number)
	l.target = q
	local M = meterOf(q)
	M.a = math.max(M.a, BUILDING + 0.1)
	local root = l.model.PrimaryPart
	if root then
		Enemies.cue(root, "crack", 1)
		l.goal = root.Position
		Enemies.drive(l.model, root.Position, 0)
	end
	l.phase = "close"
	l.since = now
	l.pauseUntil = now + 0.8
	log("found:", describeLease(l))
end

local function updateLease(l: Lease, now: number, dt: number)
	local m = l.model
	local root = m.PrimaryPart
	local state = m:GetAttribute("MinionState")
	if not m.Parent or not root or state == "Dead" then
		unlist(l) -- (killed: dead stays dead)
		Enemies.free(m)
		log("dead:", describeLease(l))
		return
	end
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
		local who = if typeof(tid) == "number" and tid ~= 0 then Players:GetPlayerByUserId(tid) else nil
		if who and who ~= p and not leaseFor(who) then
			l.target = who
		end
		return
	end
	local alive = p.Parent ~= nil and Game.Survivors.isAlive(p)
	local r = if alive then Game.Survivors.root(p) else nil
	if l.phase == "chase" then
		-- Off them: it lost them (outrun, hidden) or it's gone back to trailing them.
		if M then
			M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
		end
		if r and state == "Stalk" and tid == p.UserId then
			toStalk(l)
		else
			recall(l, "lost them", alive, now)
			return
		end
	end
	if l.phase == "leave" then
		if bumped(root) then
			finish(l, "walked into") -- (Minions decides)
		elseif not l.goal or flat(l.goal - root.Position).Magnitude < 6 or now - l.since > LEAVE_MAX then
			finish(l, "walked off")
		elseif stuck(l, root, now) then
			finish(l, "stuck")
		else
			Enemies.drive(m, l.goal, LEAVE_SPEED)
			bodyCues(l, now, LEAVE_VOLUME)
		end
		return
	end
	if not r or not M then
		recall(l, "gone", false, now)
		return
	end
	if p:GetAttribute("InCutscene") then
		return -- (everything holds for a cutscene)
	end
	local dist = (root.Position - r.Position).Magnitude
	-- Out of reach: it loses interest (a thicket hides you unless it's right on you). On a pass it
	-- walks on by your hiding place (only a refuge or a seat sends it straight off).
	local passing = l.phase == "prowlIn" or l.phase == "prowl"
	if
		(passing and (seated(p) or Enemies.refuge(r.Position, nil)))
		or (not passing and (sheltered(p, r) or (covered(p) and dist > 12)))
	then
		recall(l, "hid", true, now)
		return
	end
	if l.goal and l.phase ~= "close" and bumped(root) then
		toStalk(l) -- (walked right into it: Minions decides)
		return
	end

	if l.phase == "approach" then
		if flat(root.Position - r.Position).Magnitude <= l.releaseAt then
			toStalk(l)
			log("trailing:", describeLease(l))
			return
		end
		if now - l.since > APPROACH_MAX or stuck(l, root, now) then
			abort(l, "couldn't get there", now)
			return
		end
		local from = flatUnit(root.Position - r.Position, -flatUnit(r.CFrame.LookVector, Vector3.zAxis))
		l.goal = r.Position + from * (l.releaseAt - 12)
		Enemies.drive(m, l.goal, if dist > 150 then FAR_SPEED else APPROACH_SPEED)
		bodyCues(l, now, 0.85)
	elseif l.phase == "stalk" then
		if typeof(tid) == "number" and tid ~= 0 and tid ~= p.UserId then
			-- On a friend's trail instead: theirs now (unless one's already on them).
			local who = Players:GetPlayerByUserId(tid)
			if state == "Stalk" and who and not leaseFor(who) then
				l.target = who
				log("switched:", describeLease(l))
				return
			end
		end
		if tid ~= p.UserId then
			l.idleSince = l.idleSince or now
			if now - (l.idleSince :: number) > LOST_TRAIL then
				if M.a >= BUILDING_OFF and l.reapproach < REAPPROACH then
					l.reapproach += 1
					l.phase = "approach"
					l.since = now
					l.releaseAt = REAPPROACH_DIST
					moved(l, root, now)
					Enemies.setTrail(m, false)
					log("re-approach:", describeLease(l))
				else
					recall(l, "lost the trail", true, now)
				end
			end
			return
		end
		l.idleSince = nil
		-- Gone quiet (crouched in the dark, in cover) long enough, or the meter's down: it loses
		-- interest. On them too long without coming: the same.
		if (M.lowSince and now - M.lowSince >= LOW_RECALL) or M.a < RECALL_AT then
			recall(l, "went quiet", true, now)
			return
		end
		if now - l.started > LEASE_MAX then
			recall(l, "too long", true, now)
			return
		end
		-- Full: it comes for them.
		if M.a >= FULL and not low(p) and now - l.closedAt > 8 then
			l.phase = "close"
			l.since = now
			moved(l, root, now)
			log("close:", describeLease(l))
		end
	elseif l.phase == "close" then
		if now < l.pauseUntil then
			Enemies.drive(m, root.Position, 0)
			return
		end
		if low(p) then
			toStalk(l) -- (gone dark: back to creeping; it loses interest if they stay that way)
			return
		end
		if
			dist <= 12
			or (dist <= CLOSE_DIST and Enemies.canSee(root.Position + UP_CHEST, r.Position + UP_EYE))
			or now - l.since > CLOSE_MAX
		then
			l.closedAt = now
			toStalk(l) -- (in its sight now: Minions has it come)
			return
		end
		l.goal = r.Position
		Enemies.drive(m, r.Position, CLOSE_SPEED)
		bodyCues(l, now, 1)
	elseif l.phase == "prowlIn" then
		local u = l.dir
		local v = Vector3.new(-u.Z, 0, u.X) * l.side
		local entry = r.Position + v * l.offset - u * PASS_ENTRY
		local far = flat(root.Position - r.Position).Magnitude
		if flat(entry - root.Position).Magnitude < 10 or far < PASS_ENTRY + 5 then
			-- From here it walks on by (past where you are now).
			l.goal = r.Position + v * l.offset + u * PASS_EXIT
			l.phase = "prowl"
			l.since = now
			moved(l, root, now)
			log("prowl:", describeLease(l))
		elseif now - l.since > APPROACH_MAX or stuck(l, root, now) then
			abort(l, "couldn't get there", now)
		else
			l.goal = entry
			Enemies.drive(m, entry, if far > 140 then FAR_SPEED else PASS_IN_SPEED)
			bodyCues(l, now, 0.9)
		end
	elseif l.phase == "prowl" then
		-- Anyone it can make out as it goes by.
		for _, q in Game.Survivors.alivePlayers() do
			local qr = Game.Survivors.root(q)
			local d = qr and (qr.Position - root.Position).Magnitude
			if qr and d and d < NOTICE_FAR then
				local c = conspicuous(q, qr)
				if c > 0 then
					local f = math.clamp((NOTICE_FAR - d) / (NOTICE_FAR - NOTICE_NEAR), 0, 1)
					if not Enemies.canSee(root.Position + UP_CHEST, qr.Position + UP_EYE) then
						f *= HEARD_ONLY
					end
					l.notice[q] = (l.notice[q] or 0) + dt * c * f / NOTICE_TIME
					if l.notice[q] >= 1 and (q == p or not leaseFor(q)) then
						found(l, q, now)
						return
					end
				end
			end
		end
		local goal = l.goal :: Vector3
		if flat(goal - root.Position).Magnitude < 8 or now - l.since > PASS_MAX or stuck(l, root, now) then
			recall(l, "passed by", true, now)
			return
		end
		Enemies.drive(m, goal, PASS_SPEED)
		bodyCues(l, now, 1)
	end
end

local function releaseAll()
	for _, l in leases do
		Enemies.free(l.model)
	end
	table.clear(leases)
end

-- The meter ------------------------------------------------------------------------------------------

local function canSend(p: Player, M: Meter, r: BasePart, now: number, why: string): (boolean, string?)
	if now < activeSince + START_GRACE then
		return false, "grace"
	elseif leaseFor(p) then
		return false, "busy"
	elseif p:GetAttribute("InCutscene") or covered(p) or sheltered(p, r) then
		return false, "safe"
	end
	local chased, stalked = hunters(p)
	if chased or stalked or now < M.fleeUntil then
		return false, "pursued"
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
		M.nextPass = math.max(M.nextPass, M.woods + passGap())
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		if M.health and h.Health < M.health - 0.5 then
			M.bittenAt = now
		end
		M.health = h.Health
	end
	-- Something after them (or just lost): their running doesn't count.
	local chased = hunters(p)
	local fledAt = Enemies.fledAt(p)
	if fledAt then
		M.fleeUntil = math.max(M.fleeUntil, fledAt + FLEE_GRACE)
	end
	if M.chased and not chased then
		M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
	end
	M.chased = chased
	local lease = leaseFor(p)
	local fleeing = chased or now < M.fleeUntil or (lease ~= nil and lease.phase == "close")

	local out = not p:GetAttribute("InCutscene") and not seated(p) and not Enemies.refuge(r.Position, nil)
	local rate
	if not out then
		rate = -SAFE_DECAY
	elseif covered(p) then
		rate = -COVER_DECAY
	else
		local light = p:GetAttribute("FlashlightOn") == true
		local crouch = p:GetAttribute("Crouching") == true
		local speed = flatSpeed(r)
		local gain = 0
		if light then
			gain += LIGHT_GAIN * (if crouch then LIGHT_CROUCHED else 1)
		end
		if speed > SPRINT_SPEED and not crouch then
			if not fleeing then
				gain += SPRINT_GAIN
			end
		elseif speed > 3 and not crouch then
			gain += WALK_GAIN
		end
		gain *= if awake then AWAKE_GAIN else 1
		local loss = 0
		if not light then
			loss += DARK_DECAY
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
	if not out or p:GetAttribute("Hidden") then
		return
	end
	M.woods += dt
	if M.level ~= "Low" and not M.hinted then
		M.hinted = true
		Game.Nights.notify(p, if p:GetAttribute("FlashlightOn") then HINT_LIGHT else HINT_LOUD, HINT_COLOR)
	end

	-- Sounds out in the dark: far off while it's only Rising; nearer once one's on its way (until
	-- its own steps are in earshot).
	local coming = lease ~= nil and lease.phase ~= "leave"
	if (M.level ~= "Low" or coming) and now >= M.nextHint then
		local lr = lease and lease.model.PrimaryPart
		if not chased and (not lr or (lr.Position - r.Position).Magnitude > HEAR + 15) then
			local roll = math.random()
			local kind = if coming
				then (if roll < 0.4 then "rustle" elseif roll < 0.75 then "step" else "crack")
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
	-- A pass, every few minutes out here.
	if not lease and M.woods >= M.nextPass then
		local ok, why = canSend(p, M, r, now, "pass")
		if ok then
			M.nextPass = M.woods + (if send(p, M, r, "pass", now) then passGap() else PASS_RETRY)
		elseif why ~= "grace" and why ~= "spacing" and why ~= "party" then
			M.nextPass = M.woods + PASS_RETRY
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
	return STAGES[Game.Objectives.stage] == true and PROLOGUE_OUT[prologueState()] == true
end

local function step(dt: number)
	local now = os.clock()
	local on = running()
	if on and not active then
		active = true
		activeSince = now
		awake = Enemies.isStalking()
		log("on")
	elseif not on and active then
		active = false
		releaseAll()
		log("off")
	end
	Enemies.direct(active)
	if not active then
		return
	end
	-- The counting has woken the woods: everyone out there is noticed, and one comes by soon.
	if not awake and Enemies.isStalking() then
		awake = true
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r and not Enemies.refuge(r.Position, nil) then
				local M = meterOf(p)
				M.a = math.min(1, M.a + COUNT_BUMP)
				M.nextPass = math.min(M.nextPass, M.woods + rand(COUNT_PASS))
			end
		end
		log("awake: the counting")
	end
	for _, l in table.clone(leases) do
		local ok, err = pcall(updateLease, l, now, dt)
		if not ok then
			warn("[Attention] lease:", err)
			unlist(l)
			Enemies.free(l.model)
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
			warn("[Attention] step:", err)
		end
	end
end

-- Debug -----------------------------------------------------------------------------------------------

local function report(): { [string]: any }
	local now = os.clock()
	local players = {}
	for p, M in meters do
		local l = leaseFor(p)
		table.insert(
			players,
			string.format(
				"%s: %.2f %s · cooldown %ds · hurt %s · woods %ds · pass in %ds%s%s",
				p.Name,
				M.a,
				M.level,
				math.max(0, math.ceil(M.cooldownUntil - now)),
				if now < M.bittenAt + BITE_BACKOFF then math.ceil(M.bittenAt + BITE_BACKOFF - now) .. "s" else "no",
				math.floor(M.woods),
				math.max(0, math.ceil(M.nextPass - M.woods)),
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
		stage = Game.Objectives.stage,
		prologue = prologueState(),
		grace = if active then math.max(0, math.ceil(activeSince + START_GRACE - now)) else nil,
		awake = awake,
		pursuers = partyPursuers() .. "/" .. PARTY_CAP,
		spawns = string.format("%d/%d spawned, %d gone off", spawned, spawnCap(), stash),
		players = players,
		leases = list,
	}
	for _, line in players do
		print("[Attention]", line)
	end
	return out
end

-- GigglesDebug:Invoke("night", "attention", arg): no arg = the report (each survivor's meter,
-- level, cooldown, woods time, next pass; what's been sent). "pass" / "send": one comes by / is
-- sent at you now (ignoring the timers and the caps). "set 0.7": your meter. "calm": your meter to
-- 0 and no cooldowns. "recall": the one after you loses interest. "on" (runs whatever the stage
-- or the prologue) / "off" (the old way: the counting sets every grinner trailing) / "auto".
-- "log": print what it does as it does it (toggle).
local function debugCommand(player: Player, arg: any): any
	local word, rest = string.match(tostring(arg or ""), "^%s*(%S*)%s*(.-)%s*$")
	word = string.lower(word or "")
	local now = os.clock()
	local M = meterOf(player)
	if word == "pass" or word == "send" then
		local r = Game.Survivors.root(player)
		if not active then
			return "not running (stage "
				.. tostring(Game.Objectives.stage)
				.. ", prologue "
				.. prologueState()
				.. "): try 'on'"
		elseif not r then
			return "no body"
		end
		local old = leaseFor(player)
		if old then
			finish(old, "debug")
		end
		local l = send(player, M, r, word == "pass" and "pass" or "attention", now)
		if l and word == "send" then
			M.a = math.max(M.a, BUILDING)
		end
		return if l then describeLease(l) else "nothing to send (no idle grinner within range, no spawns left)"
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
	end
	return report()
end

-- Lifecycle ----------------------------------------------------------------------------------------

-- Once, from Night.build. `debug` is Night.debug; `prologue` reads Prologue.state().
function Attention.build(game_, debug: { [string]: any }, prologue: () -> string)
	Game = game_
	prologueState = prologue
	debug.attention = debugCommand
	-- The noises you make out here (not footsteps: those are counted from how you move).
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
		if not active or not source or NOISE_IGNORE[kind] then
			return
		end
		local M = meters[source]
		if
			not M
			or seated(source)
			or source:GetAttribute("InCutscene")
			or Enemies.refuge(pos, nil)
			or M.chased
			or os.clock() < M.fleeUntil
		then
			return
		end
		local bump = math.min(NOISE_MAX, radius * NOISE_GAIN * (NOISE_SCALE[kind] or 1))
		bump = math.min(bump, math.max(0, NOISE_BUCKET - M.noise))
		M.noise += bump
		M.a = math.min(1, M.a + bump)
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		meters[p] = nil
	end)
end

-- Round start (after Enemies.reset).
function Attention.reset()
	token += 1
	releaseAll()
	table.clear(meters)
	active = false
	awake = false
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
	Enemies.direct(false)
end

return Attention
