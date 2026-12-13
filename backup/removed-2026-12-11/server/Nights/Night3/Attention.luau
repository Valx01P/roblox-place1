-- ModuleScript → Server.Nights.Night3.Attention
-- Night 3's island attention director: the Choir searching its island for the offering that got
-- away. Out on the island every survivor has an ATTENTION meter (0..1): how much the Choir has
-- noticed of them. A torch in the jungle at night is the main thing; running feet and the noises
-- you make (searching, bailing the boat, a gunshot, the tomb) add to it. Torch off, crouching,
-- undergrowth, a hiding place, or being back in the temple bring it down.
--   Low       nothing
--   Rising    now and then, far off on the wind, a verse of their hymn (or something moving in
--             the trees), from the way one would come: the hint. The first time, one quiet line
--             says why
--   Building  a SEEKER is sent (Cultists' ChoirSeeker, out of everyone's sight ~110 studs off, or
--             one already out there). It walks in toward where you LAST GAVE YOURSELF AWAY (your
--             light, your running, a noise: not where you are), rats scatter ahead of it, and
--             there it searches in closing circles, stopping to listen; near the spot it stops
--             singing. Your light on its gold mask, or moving about upright near it, and it has you
--   Full      it comes straight for you (then it's an ordinary Minions chase: break its sight)
-- Go quiet (torch off, crouch, undergrowth, a hide, the temple) and it searches the wrong place
-- and gives up: it walks off out of earshot (a spawned one nobody can see is gone until it's
-- needed again: the same one comes back), and you get 2–4 minutes before anything is sent again.
-- Passes: every 3–6 minutes of island time, careful or not, a seeker comes by singing (you hear
-- it coming), walks past ~30 studs to one side and on; keep still in the dark or in cover and it
-- walks on. A torch, running, or walking about upright near it, and it finds you.
-- A husk's shriek: a seeker on its way or searching nearby goes to look there instead.
-- Not harassing: one at a time on anyone, two at most across the party (any of the Choir after
-- someone counts); nothing in the first 75 s; nothing on anyone in a cutscene, hidden, or already
-- chased; a bite or a death backs it right off. Running from something doesn't count (nor for ~8 s
-- after you've lost it).
-- It runs only in the Island stage (doors open → the boat's cord first pulled), and only for
-- survivors out on the island: the temple and its forecourt are the teacher's ground then
-- (Demon.GROUND), never the Choir's search.
-- Debug: GigglesDebug "night" "attention" [pass | send | set <0..1> | calm | recall | on | off |
-- auto | log] (docs/NIGHTS.md).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Cultists = require(script.Parent.Cultists)
local Demon = require(script.Parent.Demon)

local Attention = {}

-- Tunables ------------------------------------------------------------------------------------------

local TICK = 0.25
local STAGES = { Island = true } -- Objectives stages it runs in
local START_GRACE = 75 -- seconds after it starts before anything is sent (hints only)

-- The meter, per second. Torch on alone: Rising ~38 s, Building ~70 s, Full ~2 min (walking: a
-- little sooner). Torch off and walking it slowly drains; crouched or still, faster.
local LIGHT_GAIN = 0.008
local LIGHT_CROUCHED = 0.75 -- (x this, crouched)
local SPRINT_GAIN = 0.015 -- running feet (not while something's after you, nor just after)
local WALK_GAIN = 0.0018 -- walking about upright (crouch-walking adds nothing)
local DARK_DECAY = 0.006 -- torch off
local CROUCH_DECAY = 0.010 -- ...and crouched
local STILL_DECAY = 0.004 -- ...and standing still
local COVER_DECAY = 0.04 -- hidden, or crouched in undergrowth
local SAFE_DECAY = 0.05 -- back in the temple, a cutscene
local SPRINT_SPEED = Config.WalkSpeed + 2 -- (as Survivors' "Sprint" noise)
-- Noises you make: radius x NOISE_GAIN, at most NOISE_MAX each and NOISE_BUCKET in a burst
-- (draining at NOISE_LEAK / s). Footsteps are counted above, not here.
local NOISE_GAIN = 0.0012
local NOISE_MAX = 0.2
local NOISE_BUCKET = 0.3
local NOISE_LEAK = 0.06
local NOISE_SCALE = { Bail = 0.8, Splash = 0.5 } -- (ten scoops; the surf)
local NOISE_IGNORE = {
	Walk = true,
	Sprint = true,
	Shriek = true,
	Phone = true,
	Choir = true,
	ChoirStep = true,
	Snuff = true,
}

-- Levels (a little hysteresis on the way down).
local RISING, RISING_OFF = 0.30, 0.24
local BUILDING, BUILDING_OFF = 0.55, 0.45
local FULL = 0.98
local RECALL_AT = 0.32 -- one sent after you gives up below this (unless it has you)
local AFTER_RECALL = 0.22 -- and the meter drops to at most this

-- The hint: one quiet line, once a round, the first time it gets to Rising.
local HINT_LIGHT = "Your light carries a long way out here."
local HINT_LOUD = "Sound carries out here, even through the rain."
local HINT_COLOR = Color3.fromRGB(200, 206, 218)
-- Sounds out in the dark, toward where one would come from.
local RISING_EVERY = { 18, 32 } -- seconds apart while Rising (no one sent yet)
local RISING_DIST = { 80, 96 } -- studs off
local RISING_VOLUME = 0.6
local BUILD_EVERY = { 9, 15 } -- once one's on its way (until its own steps are in earshot)
local BUILD_DIST = { 52, 66 }
local BUILD_VOLUME = 0.8
local HINT_ROLLOFF = 125
local HEAR = 85 -- a seeker's own steps carry this far (Cultists' SEEKER_WARN.range)
local VERSE_TIME = { 5, 8.5 } -- a verse of the hymn on the wind lasts this long (MaxTime: Scares' cap)...
local VERSE_VOLUME = 0.7 -- ...this loud (N3CultHymn, pitched down: many voices, far off)
local VERSE_CHANCE = 0.6 -- (else something moving in the trees)
local RATS_DIST = 60 -- one coming within this of you: rats scatter ahead of it (once a send)

-- Sending one.
local SPAWN_DIST = 110 -- a new one starts about this far off, out of everyone's sight
local PASS_SPAWN = 125
local SPAWNS = 2 -- at most this many new ones a round (+1 with three or more of you); one that's
-- gone off out of earshot comes back instead of a new one
local DISPATCH_RANGE = 300 -- one already out there (left where it was) and this close goes instead
local RETRY = 20 -- couldn't send (nowhere to start, stuck): try again after this
local APPROACH_SPEED = 12
local FAR_SPEED = 16 -- (while it's more than 120 studs off)
local APPROACH_MAX = 60
local STUCK_TIME = 7
-- Searching where you gave yourself away.
local SEARCH_FAR, SEARCH_NEAR = 30, 11 -- its circles, wide at first, then tight...
local SEARCH_CLOSE = 70 -- ...over this long (faster while your light is on, slower if you're low)
local SEARCH_SPEED = 8
local SEARCH_MAX = 95 -- searched this long without finding anyone: gives up
local SEARCH_LOW = 12 -- you've been low (crouched dark / undergrowth / hidden) this long: gives up
local RECENTER = 24 -- you gave yourself away this far from where it's searching: it goes there
local RECENTER_SPEED = 11
local PAUSE = { 1.8, 3.4 } -- it stops to listen at each point
local HUSH_NEAR = 44 -- searching this close to the spot (or closer to you), it stops singing
-- Noticing (searching or passing): how easy you are to make out (CONSPICUOUS), how near, and if
-- it can see you or only hear you.
local NOTICE_TIME = 2 -- seconds of fully conspicuous, in range, before it has you
local NOTICE_NEAR, NOTICE_FAR = 16, 40
local NOTICE_FAR_LIT = 64 -- (a torch: seen from further)
local HEARD_ONLY = 0.55
local POINT_BLANK = 12 -- in plain view this close (and not low): it has you at once
local CONSPICUOUS = { light = 1, sprint = 1, walk = 0.55, stand = 0.12, creep = 0.04 }
local MASK_RANGE = 46 -- your torch on its gold mask this close (and in the beam)...
local MASK_COS = math.cos(math.rad(16))
local MASK_TIME = 0.4 -- ...this long: it has you
-- It has you.
local FOUND_PAUSE = 0.8
local CLOSE_SPEED = 13.5
local CLOSE_DIST = 20 -- it walks straight at you until it can see you this close (or 12)...
local CLOSE_MAX = 20 -- ...or for this long; then it's Minions' (it sees you: a chase)
local LOOSE_MAX = 5 -- Minions' and no chase in this long (it lost you on the way): back to searching
local BUMP = 3 -- walked right into someone: Minions decides
-- Losing interest.
local LEASE_MAX = 170 -- on anyone this long: it gives up
local LEAVE_DIST = 120
local LEAVE_SPEED = 10
local LEAVE_MAX = 45
local GONE_DIST = 140 -- a spawned one this far from everyone (and unseen) is gone, not left
local PARTY_CAP = 2
local COOLDOWN = { 120, 240 } -- after it gives up on you
local FULL_OVERRIDE = 60 -- ...unless you've got it Full again after this long
local BITE_BACKOFF = 75
local DEATH_BACKOFF = { 150, 240 }
local FLEE_GRACE = 8
-- Passes (the procession).
local PASS_EVERY = { 180, 360 } -- seconds of island time
local PASS_PARTY = 0.25 -- x(1 + this per extra survivor): fewer each with more of you
local PASS_GAP = 45 -- between any two passes
local PASS_RETRY = 30
local PASS_OFFSET = { 24, 34 } -- how far to one side it walks by
local PASS_ENTRY = 80
local PASS_EXIT = 85
local PASS_IN_SPEED = 10
local PASS_SPEED = 7
local PASS_MAX = 50
-- A husk's shriek: a seeker on its way or searching within this goes to look there.
local SHRIEK_RANGE = 130

local UP_EYE = Vector3.new(0, 1.5, 0)
local UP_CHEST = Vector3.new(0, 1, 0)
local ROOM = Vector3.new(3, 5, 3)

-- State ------------------------------------------------------------------------------------------------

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
	out: number, -- seconds out on the island this round
	nextPass: number,
	nextHint: number,
	hintDir: Vector3?,
	hintDirAt: number,
	noise: number,
	hinted: boolean,
	lowSince: number?,
	seen: Vector3?, -- where they last gave themselves away
	seenAt: number,
}

type Lease = {
	model: Model,
	target: Player,
	why: string, -- "attention" | "pass" | "debug"
	phase: string, -- approach | search | close | loose | chase | prowlIn | prowl | leave
	since: number,
	started: number,
	spawned: boolean,
	center: Vector3, -- where it searches
	centerAt: number,
	progress: number, -- 0..1: wide circles to tight
	angle: number,
	side: number,
	pauseUntil: number,
	nextCue: number,
	movedFrom: Vector3,
	movedAt: number,
	goal: Vector3?,
	notice: { [Player]: number },
	mask: { [Player]: number },
	rats: boolean,
	dir: Vector3,
	offset: number,
	closedAt: number,
	searchedAt: number,
}

local Game
local stageOf: () -> string = function()
	return ""
end
local nodes: { Vector3 } = {}
local token = 0
local meters: { [Player]: Meter } = {}
local leases: { Lease } = {}
local active = false
local activeSince = 0
local enabled = true
local override = false
local logging = false
local lastPassAt = -math.huge
local spawned = 0
local stash = 0
local verseSeq = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

-- Helpers ----------------------------------------------------------------------------------------------

local function rand(r: { number }): number
	return r[1] + math.random() * (r[2] - r[1])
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
		print("[N3 Attention]", ...)
	end
end

local function ignoreList(): { Instance }
	local ignore: { Instance } = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	local drops = workspace:FindFirstChild("MinionDrops")
	if drops then
		table.insert(ignore, drops)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local m = Game and Game.Monster and Game.Monster.model()
	if m then
		table.insert(ignore, m)
	end
	return ignore
end

local function canSee(a: Vector3, b: Vector3): boolean
	rayParams.FilterDescendantsInstances = ignoreList()
	return workspace:Raycast(a, b - a, rayParams) == nil
end

-- The temple and its forecourt (Demon.GROUND, whether or not the teacher is kept to it right now).
local function templeGround(p: Vector3): boolean
	local g = Demon.GROUND
	return p.X >= g.minX and p.X <= g.maxX and p.Z >= g.minZ and p.Z <= g.maxZ
end

-- Out on the island (not the temple, its forecourt or the basement).
local function outOnIsland(p: Vector3): boolean
	return Demon.zoneOf(p) == "Island" and not templeGround(p)
end

local function seated(p: Player): boolean
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

-- Crouched in anything tagged "Concealment" (Night 3's thickets and reeds; as Minions' cover).
local boxes: { [Instance]: { cf: CFrame, half: Vector3 } } = {}
local function insideCover(inst: Instance, pos: Vector3): boolean
	local cf, half
	if inst:IsA("BasePart") then
		cf, half = inst.CFrame, inst.Size / 2
	elseif inst:IsA("Model") then
		local box = boxes[inst]
		if not box or box.half.Magnitude < 0.1 then
			local bcf, size = inst:GetBoundingBox()
			box = { cf = bcf, half = size / 2 }
			boxes[inst] = box
		end
		cf, half = box.cf, box.half
	else
		return false
	end
	local radius = inst:GetAttribute("Radius")
	if typeof(radius) == "number" then
		return flat(pos - cf.Position).Magnitude <= radius and math.abs(pos.Y - cf.Position.Y) <= half.Y + 4
	end
	local p = cf:PointToObjectSpace(pos)
	return math.abs(p.X) <= half.X + 0.5 and math.abs(p.Z) <= half.Z + 0.5 and math.abs(p.Y) <= half.Y + 3.5
end

-- Hidden, or crouched in undergrowth (worked out once a tick).
local coverNow: { [Player]: boolean } = {}
local function covered(p: Player): boolean
	if p:GetAttribute("Hidden") == true or p:GetAttribute("InBush") == true then
		return true
	end
	if p:GetAttribute("Crouching") ~= true then
		return false
	end
	local known = coverNow[p]
	if known ~= nil then
		return known
	end
	local hit = false
	local r = Game.Survivors.root(p)
	if r then
		for _, inst in CollectionService:GetTagged("Concealment") do
			if inst:IsDescendantOf(workspace) and insideCover(inst, r.Position) then
				hit = true
				break
			end
		end
	end
	coverNow[p] = hit
	return hit
end

-- A shape in the dark: crouched with the torch off, or covered.
local function low(p: Player): boolean
	return (p:GetAttribute("Crouching") == true and not p:GetAttribute("FlashlightOn")) or covered(p)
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

local function seenBySomeone(pos: Vector3, range: number): boolean
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if qr and (qr.Position - pos).Magnitude < range and canSee(qr.Position + UP_EYE, pos) then
			return true
		end
	end
	return false
end

local function bumped(root: BasePart): boolean
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if
			qr
			and not q:GetAttribute("Hidden")
			and (qr.Position - root.Position).Magnitude < BUMP
			and canSee(root.Position + UP_CHEST, qr.Position + UP_EYE)
		then
			return true
		end
	end
	return false
end

-- Is anything chasing `p` (any minion)?
local function chasedNow(p: Player): boolean
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:GetAttribute("TargetId") == p.UserId then
			local s = m:GetAttribute("MinionState")
			if s == "Chase" or s == "Hurt" or s == "Stalk" then
				return true
			end
		end
	end
	return false
end

-- The minion at `at` (a shriek goes up at its root) is a husk.
local function huskAt(at: Vector3): boolean
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		if m:IsA("Model") and m:GetAttribute("Minion") == "Husk" then
			local r = m.PrimaryPart
			if r and (r.Position - at).Magnitude < 3 then
				return true
			end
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

local function leaseOf(m: Model): Lease?
	for _, l in leases do
		if l.model == m then
			return l
		end
	end
	return nil
end

-- How many of the Choir are after the party: the ones it sent (not walking off), and any others
-- (a patrol, the dock's) chasing someone.
local function partyPursuers(): number
	local n = 0
	for _, l in leases do
		if l.phase ~= "leave" then
			n += 1
		end
	end
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		local kind = m:GetAttribute("Minion")
		if (kind == Cultists.KIND or kind == Cultists.SEEKER) and m:IsA("Model") and not leaseOf(m) then
			local tid = m:GetAttribute("TargetId")
			if m:GetAttribute("MinionState") == "Chase" and typeof(tid) == "number" and tid ~= 0 then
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
	return rand(PASS_EVERY) * (1 + PASS_PARTY * (n - 1))
end

local function meterOf(p: Player): Meter
	local M = meters[p]
	if not M then
		local nm: Meter = {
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
			out = 0,
			nextPass = passGap(),
			nextHint = 0,
			hintDir = nil,
			hintDirAt = 0,
			noise = 0,
			hinted = false,
			lowSince = nil,
			seen = nil,
			seenAt = -math.huge,
		}
		meters[p] = nm
		return nm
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

-- How easy `q` is to make out: 0 hidden / in cover / crouched still in the dark.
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

-- Is `q` holding a torch on its gold mask (in the beam, nothing between)?
local function lookOf(q: Player, qr: BasePart): Vector3
	local f = qr.CFrame.LookVector
	local pitch = q:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		local h = flatUnit(f, Vector3.zAxis)
		return (h * math.cos(pitch) + Vector3.new(0, math.sin(pitch), 0)).Unit
	end
	return f
end

local function onMask(q: Player, qr: BasePart, head: BasePart): boolean
	if not q:GetAttribute("FlashlightOn") or q:GetAttribute("Hidden") then
		return false
	end
	local eye = q.Character and q.Character:FindFirstChild("Head")
	local from = if eye and eye:IsA("BasePart") then eye.Position else qr.Position + UP_EYE
	local to = head.Position - from
	return to.Magnitude < MASK_RANGE
		and to.Magnitude > 0.5
		and lookOf(q, qr):Dot(to.Unit) > MASK_COS
		and canSee(from, head.Position)
end

local function headOf(m: Model): BasePart?
	local h = m:FindFirstChild("Head")
	if h and h:IsA("BasePart") then
		return h
	end
	return m.PrimaryPart
end

-- Open island ground under `q` with room to stand (not the sea, the temple or its forecourt).
local function standAt(q: Vector3): Vector3?
	local g = Cultists.groundAt(q)
	if not g or not outOnIsland(g) then
		return nil
	end
	overlap.FilterDescendantsInstances = ignoreList()
	local parts = workspace:GetPartBoundsInBox(CFrame.new(g + Vector3.new(0, ROOM.Y / 2 + 0.6, 0)), ROOM, overlap)
	for _, part in parts do
		if part.CanCollide then
			return nil
		end
	end
	return g
end

-- One of the island's walkable spots (its patrol nodes: on the paths and between them) about
-- `dist` from `origin` toward `base`, at least `clear` from every survivor, and best of all where
-- none of them can see it. nil: nowhere fits.
local function islandSpot(origin: Vector3, base: Vector3, dist: number, clear: number): Vector3?
	local b = flatUnit(base, Vector3.zAxis)
	local best, bestScore = nil, math.huge
	local fallback, fallbackScore = nil, math.huge
	for _, n in nodes do
		local g = n - Vector3.new(0, 2, 0)
		if outOnIsland(g) then
			local gap = math.huge
			for _, q in Game.Survivors.alivePlayers() do
				local qr = Game.Survivors.root(q)
				if qr then
					gap = math.min(gap, flat(qr.Position - g).Magnitude)
				end
			end
			if gap >= clear then
				local off = flat(g - origin)
				local d = off.Magnitude
				local along = if d > 0.1 then b:Dot(off.Unit) else 0
				local score = math.abs(d - dist) + (1 - along) * 40 + math.random() * 10
				if not seenBySomeone(g + Vector3.new(0, 3.5, 0), 240) then
					if score < bestScore then
						best, bestScore = g, score
					end
				elseif gap > 160 and score < fallbackScore then
					fallback, fallbackScore = g, score -- (far enough off in the rain not to make out)
				end
			end
		end
	end
	return best or fallback
end

-- Where its circles take it next: around `center` at `radius`, a step on from `angle`.
local function ringPoint(l: Lease, radius: number): Vector3
	for _ = 1, 5 do
		l.angle += l.side * math.rad(55 + math.random() * 55)
		local q = l.center + Vector3.new(math.cos(l.angle), 0, math.sin(l.angle)) * radius
		local g = standAt(q)
		if g then
			return g
		end
	end
	return standAt(l.center) or l.center
end

-- Which way it would come from: the one on its way, else the nearest one out there, else
-- somewhere behind you (kept for a minute, so the sounds keep coming from the same dark).
local function bearingFor(p: Player, M: Meter, r: BasePart, now: number): Vector3
	local l = leaseFor(p)
	local lr = l and l.model.PrimaryPart
	if lr then
		return flatUnit(lr.Position - r.Position, Vector3.zAxis)
	end
	if not M.hintDir or now - M.hintDirAt > 60 then
		local back = -flatUnit(r.CFrame.LookVector, Vector3.zAxis)
		M.hintDir = CFrame.Angles(0, math.rad((math.random() - 0.5) * 140), 0):VectorToWorldSpace(back)
		M.hintDirAt = now
	end
	return M.hintDir :: Vector3
end

-- A point `dist` off along `dir` from `r`, on the ground if there's ground (the sea: its surface).
local function outThere(r: BasePart, dir: Vector3, dist: number): Vector3
	local q = r.Position + dir * dist
	if templeGround(q) then
		q = r.Position - dir * dist
	end
	local g = Cultists.groundAt(q)
	return if g then g + UP_EYE else Vector3.new(q.X, r.Position.Y + 1, q.Z)
end

-- A verse of the hymn on the wind, from `at` (many voices, far off; it stops mid-word).
local function verse(at: Vector3, volume: number)
	verseSeq += 1
	local key = "N3Verse" .. verseSeq
	Net.Event:FireAllClients("SfxStart", key, "N3CultHymn", at, {
		Volume = volume,
		PlaybackSpeed = 0.74 + math.random() * 0.1,
		TimePosition = math.random() * 18,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 16,
		RollOffMaxDistance = HINT_ROLLOFF + 20,
		MaxTime = VERSE_TIME[2] + 1,
	})
	task.delay(rand(VERSE_TIME), function()
		Net.Event:FireAllClients("SfxStop", key)
	end)
end

-- Rats running from something in the undergrowth, between it and you.
local function rats(at: Vector3)
	for i = 1, 3 do
		task.delay((i - 1) * (0.15 + math.random() * 0.25), function()
			local off = Vector3.new(math.random(-5, 5), 0, math.random(-5, 5))
			Net.Event:FireAllClients("Sfx", "N3RatSqueak", at + off, {
				Volume = 0.55,
				PlaybackSpeed = 1 + math.random() * 0.25,
				RollOffMaxDistance = 90,
			})
		end)
	end
	Cultists.cue(at, "rustle", 1.1, HINT_ROLLOFF)
end

-- Its own cues while it's being walked somewhere (Minions plays them only while it has it).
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
	if moving and near < HEAR * 0.55 and math.random() < 0.14 then
		kind = "crack"
		gap += 1.2
	end
	Cultists.cue(root, kind, volume)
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
		"seeker (%s) %s → %s, %s studs, %ds%s",
		l.why,
		l.phase,
		l.target.Name,
		if root and r then tostring(math.floor((root.Position - r.Position).Magnitude)) else "?",
		math.floor(os.clock() - l.started),
		if l.phase == "search" then string.format(", searching %.0f%%", l.progress * 100) else ""
	)
end

local function hush(l: Lease, on: boolean)
	Cultists.hush(l.model, on)
end

-- Leases ------------------------------------------------------------------------------------------------

local function unlist(l: Lease)
	local i = table.find(leases, l)
	if i then
		table.remove(leases, i)
	end
end

-- Done with it: a spawned one well out of everyone's earshot (and sight) is gone; the rest are
-- let be where they are (it wanders there, singing).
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
		and not seenBySomeone(root.Position + UP_CHEST, 240)
	then
		Cultists.despawn(m)
		stash += 1
		log("gone:", describeLease(l), why)
		return
	end
	Cultists.free(m)
	log("done:", describeLease(l), why)
end

local function leaveSpot(l: Lease, root: BasePart): Vector3
	local r = Game.Survivors.root(l.target)
	local from = if r then r.Position else root.Position - root.CFrame.LookVector
	local away = flatUnit(root.Position - from, -flatUnit(root.CFrame.LookVector, Vector3.zAxis))
	return islandSpot(root.Position, away, LEAVE_DIST, LEAVE_DIST * 0.8) or (root.Position + away * 30)
end

-- It gives up on its survivor. `cool`: they earned the breather (went quiet, hid, it passed them
-- by, they shook it off).
local function recall(l: Lease, why: string, cool: boolean, now: number)
	local M = meters[l.target]
	if M then
		M.a = math.min(M.a, AFTER_RECALL)
		if cool then
			M.cooldownFrom = now
			M.cooldownUntil = math.max(M.cooldownUntil, now + rand(COOLDOWN))
		end
		M.nextPass = math.max(M.nextPass, M.out + passGap())
	end
	l.phase = "leave"
	l.since = now
	hush(l, false)
	local root = l.model.PrimaryPart
	if root then
		moved(l, root, now)
		l.goal = leaveSpot(l, root)
		Cultists.drive(l.model, l.goal, LEAVE_SPEED)
	end
	log("recall:", describeLease(l), why)
end

-- Couldn't get there (stuck, nowhere to go): let it be, no harm done; try again in a while.
local function abort(l: Lease, why: string, now: number)
	unlist(l)
	Cultists.free(l.model)
	local M = meters[l.target]
	if M then
		M.retryAt = now + RETRY
	end
	log("abort:", describeLease(l), why)
end

-- Minions has it now (it should see you: a chase).
local function loose(l: Lease, now: number)
	l.phase = "loose"
	l.since = now
	l.goal = nil
	Cultists.drive(l.model, nil)
end

local function search(l: Lease, center: Vector3, now: number)
	l.phase = "search"
	l.since = now
	l.center = center
	l.centerAt = now
	l.goal = nil
	l.pauseUntil = 0
	l.searchedAt = now
	local root = l.model.PrimaryPart
	if root then
		moved(l, root, now)
		l.angle = math.atan2(root.Position.Z - center.Z, root.Position.X - center.X)
	end
end

-- One of the Choir that isn't busy (not sent, not after anyone) within `range` of `at`: the nearest.
local function freeSeeker(at: Vector3, range: number): Model?
	local best, bestD = nil, range
	for _, m in Cultists.seekers() do
		local root = m.PrimaryPart
		local tid = m:GetAttribute("TargetId")
		if
			root
			and not Cultists.leased(m)
			and m:GetAttribute("MinionState") == "Idle"
			and (tid == nil or tid == 0)
			and outOnIsland(root.Position)
		then
			local dist = flat(root.Position - at).Magnitude
			if dist < bestD then
				best, bestD = m, dist
			end
		end
	end
	return best
end

local function send(p: Player, M: Meter, r: BasePart, why: string, now: number): Lease?
	local bearing = bearingFor(p, M, r, now)
	local m = freeSeeker(r.Position, DISPATCH_RANGE)
	local fresh = false
	if m then
		Cultists.lease(m)
	elseif stash > 0 or spawned < spawnCap() then
		local dist = if why == "pass" then PASS_SPAWN else SPAWN_DIST
		local at = islandSpot(r.Position, bearing, dist, dist * 0.75)
		if at then
			m = Cultists.spawnSeeker(at, r.Position - at)
			if m then
				fresh = true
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
		spawned = fresh or m:GetAttribute("N3Seeker") == true,
		center = M.seen or r.Position,
		centerAt = now,
		progress = 0,
		angle = 0,
		side = if math.random() < 0.5 then 1 else -1,
		pauseUntil = 0,
		nextCue = now + rand({ 1, 3 }),
		movedFrom = root.Position,
		movedAt = now,
		goal = nil,
		notice = {},
		mask = {},
		rats = false,
		dir = flatUnit(r.Position - root.Position, -flatUnit(r.CFrame.LookVector, Vector3.zAxis)),
		offset = rand(PASS_OFFSET),
		closedAt = -math.huge,
		searchedAt = now,
	}
	m:SetAttribute("N3Seeker", if l.spawned then true else nil)
	hush(l, false)
	table.insert(leases, l)
	if why == "pass" then
		lastPassAt = now
		-- Somewhere out there, the hymn: here they come.
		verse(outThere(r, flatUnit(root.Position - r.Position, bearing), rand(RISING_DIST)), VERSE_VOLUME)
	end
	M.nextHint = math.min(M.nextHint, now + rand({ 3, 6 }))
	log("send:", describeLease(l))
	return l
end

-- It's made someone out: it stops dead (the hymn breaks off), then comes.
local function found(l: Lease, q: Player, now: number)
	l.target = q
	local M = meterOf(q)
	M.a = math.max(M.a, BUILDING + 0.1)
	local root = l.model.PrimaryPart
	if root then
		local qr = Game.Survivors.root(q)
		Cultists.drive(l.model, if qr then qr.Position else root.Position, 0) -- (standing, facing you)
		moved(l, root, now)
	end
	hush(l, true)
	l.phase = "close"
	l.since = now
	l.pauseUntil = now + FOUND_PAUSE
	log("found:", describeLease(l))
end

-- Anyone it can make out from where it is (searching or passing). true: it has someone.
local function notice(l: Lease, root: BasePart, now: number, dt: number): boolean
	local head = headOf(l.model) or root
	local p = l.target
	for _, q in Game.Survivors.alivePlayers() do
		local qr = Game.Survivors.root(q)
		if not qr or q:GetAttribute("Hidden") or q:GetAttribute("InCutscene") then
			continue
		end
		if q ~= p and leaseFor(q) then
			continue
		end
		local d = (qr.Position - root.Position).Magnitude
		if d < MASK_RANGE and onMask(q, qr, head) then
			l.mask[q] = (l.mask[q] or 0) + dt
			if l.mask[q] >= MASK_TIME then
				found(l, q, now)
				return true
			end
		else
			l.mask[q] = 0
		end
		if d < POINT_BLANK and not low(q) and canSee(root.Position + UP_CHEST, qr.Position + UP_EYE) then
			found(l, q, now)
			return true
		end
		local far = if q:GetAttribute("FlashlightOn") then NOTICE_FAR_LIT else NOTICE_FAR
		if d < far then
			local c = conspicuous(q, qr)
			if c > 0 then
				local f = math.clamp((far - d) / (far - NOTICE_NEAR), 0, 1)
				if not canSee(root.Position + UP_CHEST, qr.Position + UP_EYE) then
					f *= HEARD_ONLY
				end
				l.notice[q] = (l.notice[q] or 0) + dt * c * f / NOTICE_TIME
				if l.notice[q] >= 1 then
					found(l, q, now)
					return true
				end
			end
		end
	end
	return false
end

local function updateLease(l: Lease, now: number, dt: number)
	local m = l.model
	local root = m.PrimaryPart
	local state = m:GetAttribute("MinionState")
	if not m.Parent or not root or state == "Dead" then
		unlist(l) -- (killed: dead stays dead)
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
		hush(l, true)
		local who = if typeof(tid) == "number" and tid ~= 0 then Players:GetPlayerByUserId(tid) else nil
		if who and who ~= p and not leaseFor(who) then
			l.target = who
		end
		return
	end
	local alive = p.Parent ~= nil and Game.Survivors.isAlive(p)
	local r = if alive then Game.Survivors.root(p) else nil
	if l.phase == "chase" then
		-- Off them: it lost them (outrun, out of its sight, hidden).
		if M then
			M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
		end
		recall(l, "lost them", alive, now)
		return
	end
	if l.phase == "leave" then
		if bumped(root) then
			finish(l, "walked into") -- (Minions decides)
		elseif not l.goal or flat(l.goal - root.Position).Magnitude < 6 or now - l.since > LEAVE_MAX then
			finish(l, "walked off")
		elseif stuck(l, root, now) then
			finish(l, "stuck")
		else
			Cultists.drive(m, l.goal, LEAVE_SPEED)
			bodyCues(l, now, 0.7)
		end
		return
	end
	if not r or not M then
		recall(l, "gone", false, now)
		return
	end
	if p:GetAttribute("InCutscene") then
		Cultists.drive(m, root.Position, 0)
		return -- (everything holds for a cutscene)
	end
	-- Out of its reach: back in the temple, or the boat, or hidden (unless it's on a pass: then it
	-- walks on by your hiding place).
	local passing = l.phase == "prowlIn" or l.phase == "prowl"
	if not outOnIsland(r.Position) or seated(p) or (not passing and p:GetAttribute("Hidden")) then
		recall(l, "out of reach", true, now)
		return
	end
	if l.goal and l.phase ~= "close" and l.phase ~= "loose" and bumped(root) then
		loose(l, now) -- (walked right into it: Minions decides)
		return
	end
	if now - l.started > LEASE_MAX and (l.phase == "search" or l.phase == "approach") then
		recall(l, "too long", true, now)
		return
	end
	local dist = (root.Position - r.Position).Magnitude

	if l.phase == "approach" or l.phase == "search" then
		-- Where you last gave yourself away: if that's moved on, so does it.
		if M.seen and M.seenAt > l.centerAt and flat(M.seen - l.center).Magnitude > RECENTER then
			l.center = M.seen
			l.centerAt = M.seenAt
			if l.phase == "search" then
				l.progress = math.max(0, l.progress - 0.35)
				l.goal = nil
				l.pauseUntil = 0
			end
		end
		-- Rats run from it, between it and you.
		if not l.rats and dist < RATS_DIST and dist > 24 then
			l.rats = true
			rats(root.Position:Lerp(r.Position, 0.35))
		end
		if notice(l, root, now, dt) then
			return
		end
	end

	if l.phase == "approach" then
		local toCenter = flat(l.center - root.Position).Magnitude
		if toCenter <= SEARCH_FAR + 6 then
			search(l, l.center, now)
			log("searching:", describeLease(l))
			return
		end
		if now - l.since > APPROACH_MAX or stuck(l, root, now) then
			abort(l, "couldn't get there", now)
			return
		end
		l.goal = l.center
		Cultists.drive(m, l.center, if toCenter > 120 then FAR_SPEED else APPROACH_SPEED)
		bodyCues(l, now, 0.85)
	elseif l.phase == "search" then
		if M.a < RECALL_AT or (M.lowSince and now - M.lowSince >= SEARCH_LOW) or now - l.since > SEARCH_MAX then
			recall(l, "searched in vain", true, now)
			return
		end
		if M.a >= FULL and not low(p) and now - l.closedAt > 8 then
			found(l, p, now)
			return
		end
		local k = if p:GetAttribute("FlashlightOn") then 1.4 elseif low(p) then 0.5 else 1
		l.progress = math.min(1, l.progress + dt * k / SEARCH_CLOSE)
		local radius = SEARCH_FAR + (SEARCH_NEAR - SEARCH_FAR) * l.progress
		hush(l, flat(root.Position - l.center).Magnitude < HUSH_NEAR + radius * 0.3 or dist < HUSH_NEAR)
		if now < l.pauseUntil then
			Cultists.drive(m, l.center, 0) -- (stopped, listening, looking about)
			bodyCues(l, now, 0.6)
			return
		end
		local far = flat(root.Position - l.center).Magnitude > radius + 14
		if not l.goal or flat(l.goal - root.Position).Magnitude < 3 or stuck(l, root, now) then
			if l.goal and not far then
				l.pauseUntil = now + rand(PAUSE)
				l.goal = nil
				return
			end
			l.goal = ringPoint(l, radius)
			moved(l, root, now)
		end
		Cultists.drive(m, l.goal, if far then RECENTER_SPEED else SEARCH_SPEED)
		bodyCues(l, now, 0.9)
	elseif l.phase == "close" then
		if now < l.pauseUntil then
			Cultists.drive(m, r.Position, 0)
			return
		end
		if low(p) and dist > 12 then
			search(l, r.Position, now) -- (gone dark: it searches where you were)
			l.progress = 0.6
			l.closedAt = now
			return
		end
		if
			dist <= 12
			or (dist <= CLOSE_DIST and canSee(root.Position + UP_CHEST, r.Position + UP_EYE))
			or now - l.since > CLOSE_MAX
		then
			l.closedAt = now
			loose(l, now)
			return
		end
		l.goal = r.Position
		Cultists.drive(m, r.Position, CLOSE_SPEED)
		bodyCues(l, now, 1)
	elseif l.phase == "loose" then
		if now - l.since > LOOSE_MAX then
			search(l, r.Position, now)
			l.progress = 0.5
			hush(l, true)
		end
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
			Cultists.drive(m, entry, if far > 140 then FAR_SPEED else PASS_IN_SPEED)
			bodyCues(l, now, 0.9)
		end
	elseif l.phase == "prowl" then
		if notice(l, root, now, dt) then
			return
		end
		local goal = l.goal :: Vector3
		if flat(goal - root.Position).Magnitude < 8 or now - l.since > PASS_MAX or stuck(l, root, now) then
			recall(l, "passed by", true, now)
			return
		end
		Cultists.drive(m, goal, PASS_SPEED)
		bodyCues(l, now, 1)
	end
end

-- Stop directing: every seeker nobody can see goes back into the jungle; the rest are let be.
local function releaseAll(vanish: boolean)
	for _, l in leases do
		Cultists.free(l.model)
	end
	table.clear(leases)
	if not vanish then
		return
	end
	for _, m in Cultists.seekers() do
		local root = m.PrimaryPart
		local tid = m:GetAttribute("TargetId")
		if
			root
			and not Cultists.leased(m)
			and (tid == nil or tid == 0)
			and nearestDist(root.Position) > 60
			and not seenBySomeone(root.Position + UP_CHEST, 240)
		then
			Cultists.despawn(m)
		end
	end
end

-- The meter ------------------------------------------------------------------------------------------

local function canSend(p: Player, M: Meter, r: BasePart, now: number, why: string): (boolean, string?)
	if now < activeSince + START_GRACE then
		return false, "grace"
	elseif leaseFor(p) then
		return false, "busy"
	elseif p:GetAttribute("InCutscene") or covered(p) or seated(p) or not outOnIsland(r.Position) then
		return false, "safe"
	elseif chasedNow(p) or now < M.fleeUntil then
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
		M.seen = nil
		M.cooldownFrom = now
		M.cooldownUntil = math.max(M.cooldownUntil, now + rand(DEATH_BACKOFF))
		M.nextPass = math.max(M.nextPass, M.out + passGap())
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if h then
		if M.health and h.Health < M.health - 0.5 then
			M.bittenAt = now
		end
		M.health = h.Health
	end
	-- Something after them (or just lost): their running doesn't count.
	local chased = Game.Minions.isChased(p) or chasedNow(p)
	if M.chased and not chased then
		M.fleeUntil = math.max(M.fleeUntil, now + FLEE_GRACE)
	end
	M.chased = chased
	local lease = leaseFor(p)
	local fleeing = chased or now < M.fleeUntil or (lease ~= nil and lease.phase == "close")

	local out = not p:GetAttribute("InCutscene") and not seated(p) and outOnIsland(r.Position)
	local light = p:GetAttribute("FlashlightOn") == true
	local rate
	if not out then
		rate = -SAFE_DECAY
	elseif covered(p) then
		rate = -COVER_DECAY
	else
		local crouch = p:GetAttribute("Crouching") == true
		local speed = flatSpeed(r)
		local gain = 0
		if light then
			gain += LIGHT_GAIN * (if crouch then LIGHT_CROUCHED else 1)
		end
		local sprinting = speed > SPRINT_SPEED and not crouch
		if sprinting then
			if not fleeing then
				gain += SPRINT_GAIN
			end
		elseif speed > 3 and not crouch then
			gain += WALK_GAIN
		end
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
		-- Giving themselves away: a torch shows a long way in the jungle; so do running feet.
		if light or (sprinting and not fleeing) then
			M.seen = r.Position
			M.seenAt = now
		end
	end
	M.a = math.clamp(M.a + rate * dt, 0, 1)
	M.noise = math.max(0, M.noise - NOISE_LEAK * dt)
	if low(p) or not out then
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
	M.out += dt
	if M.level ~= "Low" and not M.hinted then
		M.hinted = true
		Game.Nights.notify(p, if light then HINT_LIGHT else HINT_LOUD, HINT_COLOR)
	end

	-- Out in the dark: the hymn on the wind while it's only Rising; something nearer once one's on
	-- its way (until its own steps are in earshot).
	local coming = lease ~= nil and lease.phase ~= "leave"
	if (M.level ~= "Low" or coming) and now >= M.nextHint then
		local lr = lease and lease.model.PrimaryPart
		if not chased and (not lr or (lr.Position - r.Position).Magnitude > HEAR + 15) then
			local dir = bearingFor(p, M, r, now)
			if coming then
				local roll = math.random()
				Cultists.cue(
					outThere(r, dir, rand(BUILD_DIST)),
					if roll < 0.4 then "rustle" elseif roll < 0.75 then "step" else "crack",
					BUILD_VOLUME,
					HINT_ROLLOFF
				)
				M.nextHint = now + rand(BUILD_EVERY)
			else
				local at = outThere(r, dir, rand(RISING_DIST))
				if math.random() < VERSE_CHANCE then
					verse(at, VERSE_VOLUME)
				else
					Cultists.cue(at, if math.random() < 0.6 then "rustle" else "crack", RISING_VOLUME, HINT_ROLLOFF)
				end
				M.nextHint = now + rand(RISING_EVERY)
			end
		else
			M.nextHint = now + 3
		end
	end

	-- Building: send one.
	if not lease and M.a >= BUILDING and canSend(p, M, r, now, "attention") then
		lease = send(p, M, r, "attention", now)
	end
	-- A pass, every few minutes out here.
	if not lease and M.out >= M.nextPass then
		local ok, why = canSend(p, M, r, now, "pass")
		if ok then
			M.nextPass = M.out + (if send(p, M, r, "pass", now) then passGap() else PASS_RETRY)
		elseif why ~= "grace" and why ~= "spacing" and why ~= "party" then
			M.nextPass = M.out + PASS_RETRY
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
	return STAGES[stageOf()] == true
end

local function step(dt: number)
	local now = os.clock()
	table.clear(coverNow)
	local on = running()
	if on and not active then
		active = true
		activeSince = now
		log("on")
	elseif not on and active then
		active = false
		releaseAll(true)
		log("off")
	end
	if not active then
		return
	end
	for _, l in table.clone(leases) do
		local ok, err = pcall(updateLease, l, now, dt)
		if not ok then
			warn("[N3 Attention] lease:", err)
			unlist(l)
			Cultists.free(l.model)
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
			warn("[N3 Attention] step:", err)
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
				"%s: %.2f %s · cooldown %ds · hurt %s · island %ds · pass in %ds%s%s%s",
				p.Name,
				M.a,
				M.level,
				math.max(0, math.ceil(M.cooldownUntil - now)),
				if now < M.bittenAt + BITE_BACKOFF then math.ceil(M.bittenAt + BITE_BACKOFF - now) .. "s" else "no",
				math.floor(M.out),
				math.max(0, math.ceil(M.nextPass - M.out)),
				if M.seen then string.format(" · gave themselves away %ds ago", math.floor(now - M.seenAt)) else "",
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
		stage = stageOf(),
		grace = if active then math.max(0, math.ceil(activeSince + START_GRACE - now)) else nil,
		pursuers = partyPursuers() .. "/" .. PARTY_CAP,
		spawns = string.format("%d/%d spawned, %d gone off, %d out", spawned, spawnCap(), stash, #Cultists.seekers()),
		players = players,
		leases = list,
	}
	for _, line in players do
		print("[N3 Attention]", line)
	end
	return out
end

-- GigglesDebug:Invoke("night", "attention", arg): no arg = the report (each survivor's meter,
-- level, cooldown, island time, next pass; what's been sent). "pass" / "send": one comes by / is
-- sent at you now (ignoring the timers and the caps). "set 0.7": your meter. "calm": your meter to
-- 0 and no cooldowns. "recall": the one after you gives up. "on" (runs whatever the stage) /
-- "off" / "auto". "log": print what it does as it does it (toggle).
local function debugCommand(player: Player, arg: any): any
	local word, rest = string.match(tostring(arg or ""), "^%s*(%S*)%s*(.-)%s*$")
	word = string.lower(word or "")
	local now = os.clock()
	local M = meterOf(player)
	if word == "pass" or word == "send" then
		local r = Game.Survivors.root(player)
		if not active then
			return "not running (stage " .. tostring(stageOf()) .. "): try 'on'"
		elseif not r then
			return "no body"
		elseif not outOnIsland(r.Position) then
			return "you're not out on the island (the temple and its forecourt don't count)"
		end
		local old = leaseFor(player)
		if old then
			finish(old, "debug")
		end
		M.seen = r.Position
		M.seenAt = now
		local l = send(player, M, r, if word == "pass" then "pass" else "attention", now)
		if l and word == "send" then
			M.a = math.max(M.a, BUILDING)
		end
		return if l then describeLease(l) else "nothing to send (nowhere out of sight to start, no spawns left)"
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

-- Once, from Night.build. `debug` is Night.debug; `stage` reads the Objectives stage; `islandNodes`
-- the island's walkable spots (map.Nodes.Island, stored at ground + 2).
function Attention.build(game_, debug: { [string]: any }, stage: () -> string, islandNodes: { Vector3 })
	Game = game_
	stageOf = stage
	nodes = islandNodes
	debug.attention = debugCommand
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
		if not active then
			return
		end
		-- A husk shrieking: a seeker on its way or searching nearby goes to look.
		if kind == "Shriek" then
			if not huskAt(pos) then
				return
			end
			for _, l in leases do
				local root = l.model.PrimaryPart
				if
					root
					and (l.phase == "approach" or l.phase == "search")
					and (root.Position - pos).Magnitude < SHRIEK_RANGE
				then
					l.center = pos
					l.centerAt = os.clock()
					if l.phase == "search" then
						l.progress = 0.3
						l.goal = nil
						l.pauseUntil = 0
					end
					log("shriek:", describeLease(l))
				end
			end
			return
		end
		-- The noises you make out here (not footsteps: those are counted from how you move).
		if not source or NOISE_IGNORE[kind] then
			return
		end
		local M = meters[source]
		if
			not M
			or seated(source)
			or source:GetAttribute("InCutscene")
			or not outOnIsland(pos)
			or M.chased
			or os.clock() < M.fleeUntil
		then
			return
		end
		local bump = math.min(NOISE_MAX, radius * NOISE_GAIN * (NOISE_SCALE[kind] or 1))
		bump = math.min(bump, math.max(0, NOISE_BUCKET - M.noise))
		M.noise += bump
		M.a = math.min(1, M.a + bump)
		M.seen = pos
		M.seenAt = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(p: Player)
		meters[p] = nil
	end)
end

-- Round start (after Cultists.reset).
function Attention.reset()
	token += 1
	table.clear(leases)
	table.clear(meters)
	table.clear(boxes)
	active = false
	lastPassAt = -math.huge
	spawned = 0
	stash = 0
	task.spawn(loop, token)
end

function Attention.stop()
	token += 1
	releaseAll(false)
	table.clear(meters)
	active = false
end

return Attention
