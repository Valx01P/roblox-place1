-- ModuleScript → Server.Nights.Night1.Bigfoot
-- The big one in the woods (Game.Minions kind "Bigfoot", EnemyRig body "Bigfoot", 9.8 tall;
-- brought over from the cut camp night: backup/removed-2026-12-11 Night4/Bigfoot). Not the
-- teacher: something else that lives out here, and it can be killed.
--
--   • When: the first grinner to go down (Enemies.onGrinnerDeath) brings it. ARRIVE_AFTER later
--     it turns up in the trees about ARRIVE_DIST from whoever's out in the woods (the killer if
--     they're still out there), out of their sight where it can be, and well away from the
--     schoolyard (YARD_KEEP). A roar and a tree cracking a long way off. Once a round.
--   • Then it comes looking: for SEEK_TIME it follows the one it came for at a walk (Minions'
--     investigate: slower than you walk), crunching through the brush, until it sees you. Hide,
--     get in the car, reach the yard, the school or a lantern's pool, or get past its leash
--     (110 from where it turned up) and it stops.
--   • It CALLS THEM: every CALL_GAP seconds (CALL_GAP_FIGHT while it's after someone), with one
--     of you within CALL_RANGE, it plants and roars (heard a long way off: that's how you find
--     it), and a few cave creeps (Creeps.call) come out of the trees behind it, out of your
--     sight, and go to look for whoever's nearest. At most CALL_CAP of them up at once. It keeps
--     on until it's dead: kill it and the woods go quiet.
--   • Senses: it sees a lit torch from SIGHT_LIT, a dark shape only from SIGHT_DARK; it hears
--     running. When it spots you it roars (a short radius: the teacher keeps to his yard, and no
--     grinner answers it).
--   • Fighting it: it's slow to turn. It plants, huffs and charges in a straight line: side-step
--     and it thunders past (into a tree, if you're clever, which stuns it) and stands winded.
--     A torch beam in its eyes (it has to be facing you) makes it rear up and stop; afterwards it's
--     wise to the light for a while, and comes down angry at whoever held it. Its roar while it
--     calls is a moment it stands still too. 12 / 14 / 16 bat hits (a pistol round is 2). A bullet
--     may drive it back a while. Its bites knock you flat more often than not; down, it stands
--     over you until you're up.
--   • It never comes into the yard or the school (YARD_EDGE: it turns back), and never goes for
--     anyone in a car (it stands and watches them go).
--   • Second wind: the first time you take it down it goes down like any dead thing (limp, the
--     same thought, no more calls; nothing to loot yet) and RISE_AFTER seconds later it heaves
--     itself back up with a roar at half its health (Minions' secondWind) and goes for the
--     nearest of you, calling them again. The next death is for good: drops, reward, body.
--   • Its kill: it grabs you, lifts you overhead and slams you into the ground three times, holds
--     you up to its face and roars, then hurls you into the trees (Minions' Finisher sequences:
--     KILL; seen from your own eyes, the cam jolting on every slam). A hit on it, yours or a
--     friend's, still breaks it off.
--   • The BIGFOOT troll (Config.Shop, server/Trolls → Night.onTroll → Bigfoot.troll): sends it
--     after a friend out in the woods. One already out there turns and goes for them; else a
--     fresh one comes out of the trees TROLL_DIST from them. Sent, it follows them TROLL_SEEK
--     seconds as far as it takes (its home moves with it), letting everyone else be, and still
--     calls its creeps. It doesn't use up the night's own arrival (that still comes after the
--     first grinner's down, but never while one's out there: never two at once).
-- Co-op: one keeps the light in its eyes, the others swing; one keeps the creeps off. Solo: bait
-- the charge and hit it while it's winded, or dazzle it and swap to the bat; back off from the
-- creeps it calls and take them one at a time.
--
-- Bigfoot.define(game)     the Minions kind (and the grinner-death hook)
-- Bigfoot.reset(diff)      per round (nil: the night's over)
-- Bigfoot.tick()           from init's proximityLoop: brings it once a grinner's down
-- Bigfoot.troll(by, victim)  the troll: (sent?, a line for whoever sent it)
-- Bigfoot.debug(player, arg, extra)  GigglesDebug "night bigfoot [spawn|call|arm|troll [n]|grab]"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Enemies = require(script.Parent.Enemies)
local Creeps = require(script.Parent.Creeps)

local Bigfoot = {}

local KIND = "Bigfoot"
Bigfoot.KIND = KIND

local V3 = Vector3.new
local RAD = math.rad

-- Turning up.
local ARRIVE_AFTER = { 20, 60 } -- seconds after the first grinner goes down
local ARRIVE_DIST = 80 -- studs from whoever's out in the woods (out of their sight if it can)
local ARRIVE_CLEAR = 55 -- never nearer than this to any of you
local RETRY = 5 -- (nobody out in the woods, or nowhere fits: try again after this)
local YARD_KEEP = 140 -- where it turns up stays this far from the schoolyard...
local YARD_EDGE = 25 -- ...and it turns back this close to it
-- Coming for you.
local SEEK_TIME = 45 -- it follows the one it came for this long (as if it heard them)...
local SEEK_EVERY = 4 -- ...checking where they are this often
-- Senses.
local SIGHT_LIT = 46 -- a torch is on within LIT_NEAR of it
local SIGHT_DARK = 26
local LIT_NEAR = 80

-- The charge.
local CHARGE_MIN = 14
local CHARGE_MAX = 40
local CHARGE_TIME = 1.7
local CHARGE_DIST = 48
local WINDUP = 1.0
local TURN_RATE = RAD(110) -- per second, planted (the charge itself can't turn at all)
local HIT_RADIUS = 4.6
local RECOVER = 1.7 -- it missed: winded
local STUN = 2.8 -- it ran into something
local HIT_RECOVER = 1.1 -- it connected

-- The light.
local DAZZLE_RANGE = Config.FlashlightRange * 0.75
local DAZZLE_COS = math.cos(RAD(16))
-- The rear-up (and the call): Roblox's R15 "cheer" (both arms up), slowed and held near the top.
-- Blank it to fall back to a dead stop.
local REAR_ANIM = "rbxassetid://507770677"

-- Calling them.
local CALL_RANGE = 150 -- it calls only while one of you is this close
local CALL_GAP = { 25, 40 } -- seconds between calls...
local CALL_GAP_FIGHT = { 15, 22 } -- ...while it's after someone
local CALL_FIRST = { 9, 15 } -- the first, this soon after it turns up
local CALL_TIME = 1.8 -- planted, roaring
local CALL_SIZE = { 2, 3 } -- creeps a call (+1 with three or more of you)
local CALL_PER_PLAYER = 2 -- the cap goes up this much for each of you past the first...
local CALL_CAP_MAX = 12 -- ...to at most this
local CALL_DIST = 24 -- where they come out: about this far from it, away from you...
local CALL_CLEAR = 20 -- ...at least this far from every one of you
local CALL_LURE = 90 -- they go to look for whoever's nearest within this of where they came out

-- Its own knock-down on a bite (instead of Minions' knock: that would read "SLAPPED by...").
local KNOCK = 0.6
local KNOCK_NAME = "something huge"
-- Floored, you get this long on your feet (to swing, shoot or run) before it comes at you again.
local KNOCK_GRACE = 0.9
-- Every bullet that hits it has this chance to drive it back a while (a bat never does).
local SHOT_RETREAT = 0.2
-- Sent after someone (the BIGFOOT troll: Bigfoot.troll).
local TROLL_SEEK = 75 -- it follows them this long, as far as it takes...
local TROLL_EVERY = 2.5 -- ...checking where they are this often
local TROLL_DIST = { 50, 70 } -- a fresh one comes out of the trees this far from them
local TROLL_FORGET = 30 -- everyone else, it lets be this long

-- Its kill (Minions' Finisher sequences). The hold's frame: on the ground under it, -Z toward
-- you; FACES turns you to face it, ON_BACK lays you on your back.
local FACES = CFrame.Angles(0, math.pi, 0)
local ON_BACK = CFrame.Angles(RAD(82), 0, 0)
local HOLD_GRAB = CFrame.new(0, 6.2, -3.4) * FACES -- (off your feet, at its chest)
local HOLD_HIGH = CFrame.new(0, 12.6, -0.6) * FACES * ON_BACK -- (overhead, both arms up)
local HOLD_MID = CFrame.new(0, 9, -1.8) * FACES * CFrame.Angles(RAD(60), 0, 0)
local HOLD_DOWN = CFrame.new(0.6, 0.9, -5.4) * FACES * ON_BACK -- (on your back in the dirt)
local HOLD_DOWN2 = CFrame.new(-0.9, 0.9, -5) * FACES * ON_BACK * CFrame.Angles(0, 0, RAD(24))
local HOLD_FACE = CFrame.new(0, 7.6, -2.4) * FACES -- (up to its face)
local HOLD_WIND = CFrame.new(1.6, 9.4, -0.4) * FACES * CFrame.Angles(RAD(-20), 0, RAD(-15)) -- (back over its shoulder)
local THUD = { "N1BigfootThud", { Volume = 1.5, PlaybackSpeed = 0.6 } }
local KILL = {
	time = 5.4,
	chance = 1, -- (always: its bite that would kill, or its charge)
	reach = 3.6,
	throw = 120, -- (into the trees)
	throwLift = 0.42,
	cam = "eyes",
	sequence = {
		{ t = 0, to = HOLD_GRAB, ease = 0.3, beat = "grab" },
		{
			t = 0.55,
			to = HOLD_HIGH,
			ease = 0.55,
			style = "Back",
			beat = "lift",
			sound = { "N1BigfootRear", { Volume = 1.3, PlaybackSpeed = 0.7 } },
			shake = 0.4,
		},
		{
			t = 1.35,
			to = HOLD_DOWN,
			ease = 0.16,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 1.6, rumble = 0.1, flash = true },
		},
		{
			t = 1.75,
			to = HOLD_HIGH,
			ease = 0.42,
			beat = "lift",
			sound = { "N1BigfootHuff", { Volume = 1.1, PlaybackSpeed = 0.7 } },
		},
		{
			t = 2.3,
			to = HOLD_DOWN2,
			ease = 0.15,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 1.9, rumble = 0.1, flash = true },
		},
		{ t = 2.65, to = HOLD_MID, ease = 0.28, beat = "lift" },
		{
			t = 3.05,
			to = HOLD_DOWN,
			ease = 0.13,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 2.3, rumble = 0.15, flash = true },
		},
		{ t = 3.19, sound = { "N1GrinHit", { Volume = 1.1, PlaybackSpeed = 0.8 } } }, -- (something gives)
		{ t = 3.45, to = HOLD_FACE, ease = 0.4, beat = "face" },
		{
			t = 3.95,
			beat = "roar",
			sound = { "N1BigfootRoar", { Volume = 1.8, PlaybackSpeed = 0.62 } },
			shake = 0.9,
			rumble = 1,
		},
		{
			t = 5.05,
			to = HOLD_WIND,
			ease = 0.3,
			beat = "wind",
			sound = { "N1BigfootHuff", { Volume = 1.2, PlaybackSpeed = 0.65 } },
		},
	},
}
local RETREAT_TIME = 7
local RETREAT_FORGET = 18

local TUNE = {
	Easy = { health = 12, bite = 18, charge = 22, speed = 26, rear = 3.0, immune = 5, gap = { 8, 11 }, cap = 4 },
	Medium = { health = 14, bite = 24, charge = 30, speed = 30, rear = 2.6, immune = 6, gap = { 6, 9 }, cap = 6 },
	Hard = { health = 16, bite = 28, charge = 34, speed = 33, rear = 2.2, immune = 7, gap = { 5, 7 }, cap = 8 },
}

-- (Read-only, for another night's copy of it: Career/Creatures.)
Bigfoot.KILL = KILL
Bigfoot.TUNE = TUNE
Bigfoot.REAR_ANIM = REAR_ANIM

local THOUGHT_ARRIVE = "That wasn't one of them. Something bigger, out in the trees."
local THOUGHT_CALL = "It's calling them. More of those pale things, coming out of the trees."
local THOUGHT_DEAD = "It's down. Nothing's answering it now."
local THOUGHT_RISE = "It's getting up. It's getting UP."
-- Second wind (Minions' secondWind): down this long, then up at this much of its health.
local RISE_AFTER = 5
local RISE_HEALTH = 0.5
local RISE_HEAVE = 1.1 -- (seconds heaving itself up off the ground)

local Game: any = nil
local def: { [string]: any } = {}
local tune = TUNE.Medium

type Brain = {
	phase: string, -- "Free" (Minions drives it) | "Call" | "Windup" | "Charge" | "Recover" | "Rear" | "Retreat"
	phaseAt: number,
	until_: number,
	lastT: number,
	home: Vector3,
	dir: Vector3,
	from: Vector3,
	lastPos: Vector3,
	victim: Player?,
	dazzledBy: Player?,
	lastTarget: Player?,
	hit: { [Player]: boolean },
	nextCharge: number,
	immuneUntil: number,
	rearTrack: AnimationTrack?,
	graceUntil: number?, -- (someone it just floored gets back up before it comes again)
	seekWho: Player?, -- (the one it came for, while it follows them)
	seekUntil: number,
	nextSeek: number,
	nextCall: number,
	trolled: boolean, -- (sent after seekWho by the troll: as far as it takes)
	down: boolean, -- (playing dead: its second wind's coming)
	sentAfter: Player?, -- (the troll, while it was down: who it goes for when it gets up)
}
local brains: { [Model]: Brain } = {}
local arriveAt: number? = nil -- (a grinner's down: it comes at this time)
local arriveFor: Player? = nil -- (whoever killed it: who it comes for first, if they're out there)
local spawned = false
local called: { Model } = {} -- every creep it's brought this round
local callN = 0
local calledOnce = false
local lastWarn = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Helpers ----------------------------------------------------------------------------------------------

local function sfx(name: string, where: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

-- Heard a long way off (its call, its arrival): that's how you find it.
local FAR = { RollOffMode = Enum.RollOffMode.InverseTapered, RollOffMinDistance = 30, RollOffMaxDistance = 320 }
local function farSfx(name: string, where: Vector3 | BasePart, volume: number, speed: number)
	local p = table.clone(FAR) :: { [string]: any }
	p.Volume = volume
	p.PlaybackSpeed = speed
	sfx(name, where, p)
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function flat(v: Vector3): Vector3
	return V3(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function riding(p: Player): boolean
	if p:GetAttribute("Riding") then
		return true
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.SeatPart ~= nil
end

local function onFoot(p: Player): boolean
	return Game.Survivors.isAlive(p) and not p:GetAttribute("Hidden") and not riding(p)
end

local function targetOf(m: Model): Player?
	local id = m:GetAttribute("TargetId")
	if typeof(id) ~= "number" or id == 0 then
		return nil
	end
	return Players:GetPlayerByUserId(id)
end

-- How far `pos` is outside the schoolyard's box (0 inside it).
local function yardGap(pos: Vector3): number
	local yard = Game.Map.Woods.Yard
	if not yard then
		return math.huge
	end
	local dx = math.max(yard.minX - pos.X, 0, pos.X - yard.maxX)
	local dz = math.max(yard.minZ - pos.Z, 0, pos.Z - yard.maxZ)
	return math.sqrt(dx * dx + dz * dz)
end

local function yardCentre(): Vector3?
	local yard = Game.Map.Woods.Yard
	return if yard then V3((yard.minX + yard.maxX) / 2, 0, (yard.minZ + yard.maxZ) / 2) else nil
end

-- Somewhere it won't follow you: the yard (and a margin round it), the school, a lantern's pool.
local function safe(p: Player, pos: Vector3): boolean
	return yardGap(pos) < YARD_EDGE + 10 or Enemies.refuge(pos, p)
end

local function setIgnore()
	local ignore: { Instance } = {}
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(ignore, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	if Game and Game.Monster then
		for _, mm in Game.Monster.models() do
			table.insert(ignore, mm)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
end

local function clearLine(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, rayParams) == nil
end

-- Where a survivor is looking (their facing, pitched by the replicated LookPitch).
local function lookOf(p: Player, r: BasePart): Vector3
	local h = flat(r.CFrame.LookVector)
	h = if h.Magnitude > 0.01 then h.Unit else Vector3.zAxis
	local pitch = p:GetAttribute("LookPitch")
	if typeof(pitch) == "number" then
		return (h * math.cos(pitch) + V3(0, math.sin(pitch), 0)).Unit
	end
	return h
end

local function eyeOf(m: Model, root: BasePart): Vector3
	local head = m:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head.Position
	end
	return root.Position + V3(0, 4, 0)
end

-- Turn (planted) toward `at`, at most `maxStep` radians.
local function turn(root: BasePart, at: Vector3, maxStep: number)
	local look = flat(root.CFrame.LookVector)
	local want = flat(at - root.Position)
	if look.Magnitude < 0.01 or want.Magnitude < 0.5 then
		return
	end
	look, want = look.Unit, want.Unit
	local ang = math.acos(math.clamp(look:Dot(want), -1, 1))
	if ang < 0.01 then
		return
	end
	local s = if look:Cross(want).Y >= 0 then 1 else -1
	local nl = CFrame.Angles(0, math.min(ang, maxStep) * s, 0):VectorToWorldSpace(look)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + nl)
end

-- Minions holds a `hold`ing minion still every tick (WalkSpeed 0); while one of our phases moves
-- it, put the move back right after (deferred: it runs once Minions' tick has yielded).
local function drive(m: Model, h: Humanoid, speed: number, goal: Vector3)
	task.defer(function()
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			h.WalkSpeed = speed
			h:MoveTo(goal)
		end
	end)
end

local function gap(): number
	return rand(tune.gap[1], tune.gap[2])
end

local function setPhase(m: Model, b: Brain, phase: string, t: number, dur: number?)
	b.phase = phase
	b.phaseAt = t
	b.until_ = t + (dur or 0)
	m:SetAttribute("BigfootPhase", phase)
end

-- A thought for everyone alive within `range` of `pos` (on their screen, in their head).
local function thinkNear(pos: Vector3, range: number, text: string)
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and (r.Position - pos).Magnitude < range then
			Net.Event:FireClient(p, "Thought", text)
		end
	end
end

-- The survivor nearest `pos` within `range` (on foot, or anyone with `any`), and how far.
local function nearest(pos: Vector3, range: number, any: boolean?): (Player?, BasePart?, number)
	local best, bestR, bestD = nil, nil, range
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r and (any or onFoot(p)) then
			local d = (r.Position - pos).Magnitude
			if d < bestD then
				best, bestR, bestD = p, r, d
			end
		end
	end
	return best, bestR, bestD
end

-- Senses --------------------------------------------------------------------------------------------------

local function litNear(pos: Vector3): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("FlashlightOn") and not p:GetAttribute("Hidden") then
			local r = rootOf(p)
			if r and (r.Position - pos).Magnitude < LIT_NEAR then
				return true
			end
		end
	end
	return false
end

-- Whoever has a torch in its eyes: lit, close enough, aimed at its head (within ~16°), a clear
-- line, and it's facing them.
local function dazzler(m: Model, root: BasePart): Player?
	local eye = eyeOf(m, root)
	local facing = flat(root.CFrame.LookVector)
	for _, p in Game.Survivors.alivePlayers() do
		if p:GetAttribute("FlashlightOn") and onFoot(p) then
			local c = p.Character
			local head = c and c:FindFirstChild("Head")
			local r = rootOf(p)
			if head and head:IsA("BasePart") and r then
				local to = eye - head.Position
				local dist = to.Magnitude
				local toward = flat(head.Position - root.Position)
				if
					dist > 1.5
					and dist < DAZZLE_RANGE * Config.lightReach(p) -- (further with the super flashlight)
					and lookOf(p, r):Dot(to.Unit) > DAZZLE_COS
					and (toward.Magnitude < 1 or facing:Dot(toward.Unit) > 0.2)
					and clearLine(head.Position, eye)
				then
					return p
				end
			end
		end
	end
	return nil
end

-- Hitting people -----------------------------------------------------------------------------------------

local function knockDown(p: Player, root: BasePart, force: number, dur: number)
	local r = rootOf(p)
	if not r or not Game.Items then
		return
	end
	local away = flat(r.Position - root.Position)
	away = if away.Magnitude > 0.1 then away.Unit else flat(root.CFrame.LookVector).Unit
	if Game.Items.ragdoll(p, away * force + V3(0, force * 0.42, 0), dur, KNOCK_NAME, "Car") then
		-- (Down, you can't fight back: it stands over you, huffing, till you're up.)
		local b = brains[root.Parent :: Model]
		if b then
			b.graceUntil = math.max(b.graceUntil or 0, os.clock() + dur + KNOCK_GRACE)
		end
	end
end

-- The charge connecting: a heavy blow that always puts you down (unless it kills you).
local function maul(p: Player, root: BasePart)
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	if not h or h.Health <= 0 then
		return
	end
	local dmg = tune.charge
	-- A charge that would kill: it seizes them instead (Minions' finisher, its kill animation).
	if h.Health - dmg <= 0 and Game.Minions.finisher(root.Parent :: Model, p, true) then
		return
	end
	sfx("N1BigfootMaul", root.Position, { Volume = 1.2, PlaybackSpeed = 0.85 })
	sfx("N1BigfootThud", root.Position, { Volume = 1, PlaybackSpeed = 0.75 })
	Net.Event:FireClient(p, "Bitten", root.Position, dmg)
	if h.Health - dmg <= 0 then
		Net.Event:FireClient(p, "Card", def.killTitle, def.killText, 3)
		Net.Event:FireAllClients("Feed", p.DisplayName .. " " .. def.feedText .. ".")
		p:SetAttribute("DeathCause", def.resultText)
		Game.Minions.leftForDead(root.Parent :: Model, p)
	else
		knockDown(p, root, 52, 1.5)
	end
	h:TakeDamage(dmg)
end

-- Calling them ------------------------------------------------------------------------------------------

local function calledAlive(): number
	local n = 0
	for _, c in called do
		if c.Parent and c:GetAttribute("MinionState") ~= "Dead" then
			n += 1
		end
	end
	return n
end

local function callCap(): number
	local players = math.max(1, #Game.Nights.participants())
	return math.min(CALL_CAP_MAX, tune.cap + (players - 1) * CALL_PER_PLAYER)
end

-- Where they come out: behind it (away from the nearest of you), out of your sight, clear of the
-- yard. nil: nowhere fits.
local function callSpot(root: BasePart, from: BasePart?): Vector3?
	local away = if from then flat(root.Position - from.Position) else flat(-root.CFrame.LookVector)
	for _, dist in { CALL_DIST, CALL_DIST * 1.5 } do
		local at = Enemies.woodsSpot(root.Position, away, dist, CALL_CLEAR)
		if at and yardGap(at) > YARD_EDGE + 20 then
			return at
		end
	end
	return nil
end

-- Out of the trees at `at`: `n` creeps, a crash of brush, a groan, and off they go to look for
-- whoever's nearest.
local function letOut(at: Vector3, n: number)
	callN += 1
	local group = Creeps.call(string.format("BigfootCall:%d:%.2f", callN, os.clock()), at, n)
	if #group == 0 then
		return
	end
	for _, c in group do
		table.insert(called, c)
	end
	sfx("StalkCrash" .. math.random(1, 3), at, {
		Volume = 1.1,
		PlaybackSpeed = 0.8,
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = 12,
		RollOffMaxDistance = 110,
	})
	Game.Minions.scream(group)
	local _, r = nearest(at, CALL_LURE)
	if r then
		for _, c in group do
			Game.Minions.investigate(c, r.Position)
		end
	end
end

-- It plants and roars; a moment later they come out (CALL_TIME planted: a moment to hit it).
local function call(m: Model, b: Brain, t: number, root: BasePart): boolean
	local cap = callCap()
	local up = calledAlive()
	if up >= cap then
		b.nextCall = t + 6
		return false
	end
	local who, near = nearest(root.Position, CALL_RANGE, true)
	if not who then
		b.nextCall = t + 4
		return false
	end
	local at = callSpot(root, near)
	if not at then
		b.nextCall = t + 6
		return false
	end
	local n = math.random(CALL_SIZE[1], CALL_SIZE[2]) + (if #Game.Nights.participants() >= 3 then 1 else 0)
	n = math.min(n, cap - up)
	local fighting = m:GetAttribute("MinionState") == "Chase"
	local g = if fighting then CALL_GAP_FIGHT else CALL_GAP
	b.nextCall = t + CALL_TIME + rand(g[1], g[2])
	setPhase(m, b, "Call", t, CALL_TIME)
	m:SetAttribute("Frozen", true)
	local tr = b.rearTrack
	if tr then
		tr:Play(0.2, 1, 1.1)
		task.delay(0.5, function()
			if b.phase == "Call" and tr.IsPlaying then
				tr:AdjustSpeed(0)
			end
		end)
	end
	farSfx("N1BigfootRoar", eyeOf(m, root), 1.6, 0.7)
	if not calledOnce then
		calledOnce = true
		local pos = root.Position
		task.delay(2.5, function()
			thinkNear(pos, CALL_RANGE + 40, THOUGHT_CALL)
		end)
	end
	task.delay(1, function()
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			letOut(at, n)
		end
	end)
	return true
end

local function endCall(m: Model, b: Brain)
	m:SetAttribute("Frozen", false)
	if b.rearTrack and b.rearTrack.IsPlaying then
		b.rearTrack:Stop(0.4)
	end
end

-- Phases ------------------------------------------------------------------------------------------------

local function rear(m: Model, b: Brain, t: number, p: Player, root: BasePart)
	if b.phase == "Call" then
		endCall(m, b)
	end
	setPhase(m, b, "Rear", t, tune.rear)
	b.dazzledBy = p
	b.victim = nil
	m:SetAttribute("Frozen", true) -- (its walk / idle stop dead; the rear-up plays over them)
	local tr = b.rearTrack
	if tr then
		tr:Play(0.2, 1, 0.85)
		task.delay(0.55, function()
			if b.phase == "Rear" and tr.IsPlaying then
				tr:AdjustSpeed(0)
			end
		end)
	end
	sfx("N1BigfootRear", eyeOf(m, root), { Volume = 1.3, PlaybackSpeed = 0.8 })
end

local function endRear(m: Model, b: Brain, t: number)
	m:SetAttribute("Frozen", false)
	if b.rearTrack and b.rearTrack.IsPlaying then
		b.rearTrack:Stop(0.45)
	end
	b.immuneUntil = t + tune.immune
end

local function windup(m: Model, b: Brain, t: number, p: Player, root: BasePart)
	setPhase(m, b, "Windup", t, WINDUP)
	b.victim = p
	sfx("N1BigfootHuff", root.Position, { Volume = 1.1, PlaybackSpeed = 0.8 })
end

local function charge(m: Model, b: Brain, t: number, root: BasePart, h: Humanoid)
	setPhase(m, b, "Charge", t, CHARGE_TIME)
	local look = flat(root.CFrame.LookVector)
	b.dir = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	b.from = root.Position
	b.lastPos = root.Position
	b.hit = {}
	sfx("N1BigfootCharge", root.Position, { Volume = 1.3, PlaybackSpeed = 0.75 })
	drive(m, h, tune.speed, b.from + b.dir * 90)
end

local function recover(m: Model, b: Brain, t: number, dur: number, root: BasePart)
	setPhase(m, b, "Recover", t, dur)
	b.nextCharge = t + dur + gap()
	sfx("N1BigfootHuff", root.Position, { Volume = 0.9, PlaybackSpeed = 0.7 })
end

local function retreat(m: Model, b: Brain, t: number, root: BasePart, forgetFor: number)
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if p == targetOf(m) or p == b.victim or (r and (r.Position - root.Position).Magnitude < 40) then
			Game.Minions.forget(m, p, forgetFor)
		end
	end
	b.victim = nil
	b.seekWho = nil
	b.trolled = false
	setPhase(m, b, "Retreat", t, RETREAT_TIME)
	sfx("N1BigfootHuff", root.Position, { Volume = 1.2, PlaybackSpeed = 0.65 })
end

local function charging(m: Model, b: Brain, root: BasePart, h: Humanoid, t: number): boolean
	local pos = root.Position
	local moved = flatDist(pos, b.lastPos)
	b.lastPos = pos
	-- Anyone in its path goes down.
	for _, p in Game.Survivors.alivePlayers() do
		if not b.hit[p] and onFoot(p) then
			local r = rootOf(p)
			if r and flatDist(r.Position, pos) < HIT_RADIUS and math.abs(r.Position.Y - pos.Y) < 7 then
				b.hit[p] = true
				maul(p, root)
				recover(m, b, t, HIT_RECOVER, root)
				return true
			end
		end
	end
	-- Ran into something solid (a trunk, a rock, the car): stunned.
	if t - b.phaseAt > 0.35 and moved < 0.5 then
		sfx("N1TreeCrack", pos + b.dir * 2, { Volume = 0.9, PlaybackSpeed = 1.15 })
		sfx("N1BigfootThud", pos, { Volume = 1.1, PlaybackSpeed = 0.7 })
		recover(m, b, t, STUN, root)
		return true
	end
	if
		flatDist(pos, b.from) >= CHARGE_DIST
		or t >= b.until_
		or (pos - b.home).Magnitude > (def.leash or 110) * 1.1
		or yardGap(pos) < YARD_EDGE
	then
		recover(m, b, t, RECOVER, root)
		return true
	end
	drive(m, h, tune.speed, b.from + b.dir * 90)
	return true
end

local function brainOf(m: Model): Brain
	local b = brains[m]
	if not b then
		local t = os.clock()
		b = {
			phase = "Free",
			phaseAt = t,
			until_ = t,
			lastT = t,
			home = m:GetPivot().Position,
			dir = Vector3.zAxis,
			from = Vector3.zero,
			lastPos = Vector3.zero,
			victim = nil,
			dazzledBy = nil,
			lastTarget = nil,
			hit = {},
			nextCharge = t + 2,
			immuneUntil = 0,
			rearTrack = nil,
			seekWho = nil,
			seekUntil = 0,
			nextSeek = 0,
			nextCall = t + rand(CALL_FIRST[1], CALL_FIRST[2]),
			trolled = false,
			down = false,
			sentAfter = nil,
		}
		brains[m] = b
	end
	return b
end

local function think(m: Model, t: number): boolean
	local root = m.PrimaryPart
	local h = m:FindFirstChildOfClass("Humanoid")
	if not root or not h then
		return false
	end
	local b = brainOf(m)
	local dt = math.clamp(t - b.lastT, 0, 0.3)
	b.lastT = t
	setIgnore()
	-- What it can see from here: a torch from a long way off, a dark shape only close up.
	def.sight = if litNear(root.Position) then SIGHT_LIT else SIGHT_DARK

	-- Up against the yard: it turns back (it never comes in).
	if b.phase ~= "Retreat" and b.phase ~= "Rear" and yardGap(root.Position) < YARD_EDGE then
		if b.phase == "Call" then
			endCall(m, b)
		end
		retreat(m, b, t, root, 20)
	end

	-- A torch in its eyes: it rears up, whatever it was doing.
	if b.phase ~= "Rear" and b.phase ~= "Retreat" and t >= b.immuneUntil then
		local p = dazzler(m, root)
		if p then
			rear(m, b, t, p, root)
		end
	end

	if b.phase == "Rear" then
		if t < b.until_ then
			return true
		end
		endRear(m, b, t)
		-- It comes down angry, at whoever held the light.
		local p = b.dazzledBy
		local r = p and onFoot(p) and rootOf(p)
		if p and r and not safe(p, r.Position) then
			local d = flatDist(r.Position, root.Position)
			if d >= CHARGE_MIN * 0.6 and d <= CHARGE_MAX + 6 then
				windup(m, b, t, p, root)
				return true
			end
		end
		setPhase(m, b, "Free", t)
	end

	if b.phase == "Call" then
		if t < b.until_ then
			local p = targetOf(m)
			local r = p and rootOf(p)
			if r then
				turn(root, r.Position, TURN_RATE * 0.4 * dt)
			end
			return true
		end
		endCall(m, b)
		setPhase(m, b, "Free", t)
	end

	if b.phase == "Windup" then
		local p = b.victim
		local r = p and onFoot(p) and rootOf(p)
		if not r then
			setPhase(m, b, "Free", t)
			return false
		end
		turn(root, r.Position, TURN_RATE * dt)
		if t >= b.until_ then
			charge(m, b, t, root, h)
		end
		return true
	end

	if b.phase == "Charge" then
		return charging(m, b, root, h, t)
	end

	if b.phase == "Recover" then
		if t < b.until_ then
			local p = targetOf(m)
			local r = p and rootOf(p)
			if r and b.until_ - t < 0.7 then
				turn(root, r.Position, TURN_RATE * 0.5 * dt)
			end
			return true
		end
		setPhase(m, b, "Free", t) -- (on: someone it floored still gets up first)
	end

	if b.phase == "Retreat" then
		-- Shot (or up against the yard), it falls back to where it turned up, then it's free again.
		if t >= b.until_ or flatDist(root.Position, b.home) < 6 then
			setPhase(m, b, "Free", t)
			return false
		end
		drive(m, h, (def.speed or 13.5) * 1.1, b.home)
		return true
	end

	-- Someone it just floored: it stands over them till they're up (no bite, no charge).
	if b.graceUntil and t < b.graceUntil then
		local p = targetOf(m)
		local r = p and rootOf(p)
		if r then
			turn(root, r.Position, TURN_RATE * 0.5 * dt)
		end
		return true
	end

	-- Time to call them (planted, roaring; the creeps come out behind it).
	if t >= b.nextCall and call(m, b, t, root) then
		return true
	end

	-- Free: Minions has it (wander, chase, bite), with a few exceptions.
	local p = targetOf(m)
	if not p or m:GetAttribute("MinionState") ~= "Chase" then
		b.lastTarget = nil
		-- Following the one it came for (as if it heard them), until it sees someone.
		local who = b.seekWho
		if who and t >= b.seekUntil then
			b.seekWho = nil
			b.trolled = false
		elseif who and t >= b.nextSeek then
			b.nextSeek = t + (if b.trolled then TROLL_EVERY else SEEK_EVERY)
			local r = onFoot(who) and rootOf(who)
			-- (Past its leash it would only turn for home on sight of them: they got away. Sent
			-- after them by the troll, it goes as far as it takes: its home moves with it.)
			local reach = r and (b.trolled or flatDist(r.Position, b.home) < (def.leash or 110))
			if r and reach and not safe(who, r.Position) then
				if b.trolled and yardGap(root.Position) > YARD_KEEP * 0.5 then
					b.home = root.Position
					Game.Minions.rehome(m, root.Position)
				end
				Game.Minions.investigate(m, r.Position)
			else
				b.seekWho = nil -- (hidden, in the car, somewhere safe, or too far: it stops)
				b.trolled = false
			end
		end
		return false
	end
	if not b.trolled then
		b.seekWho = nil -- (found someone; sent after them, it keeps after them if it loses them)
	end
	local r = rootOf(p)
	if r and safe(p, r.Position) then
		-- Into the yard, the school, a lantern's pool: it lets them be a while.
		Game.Minions.forget(m, p, 15)
		return false
	end
	if riding(p) then
		-- Never anyone in a car: it stands and watches them go. (Held, Minions keeps the target;
		-- once the car's past where Minions could still see it, let go and Minions drops it.)
		if r and (r.Position - root.Position).Magnitude < (def.sight or SIGHT_DARK) * 1.6 + 2 then
			if clearLine(root.Position, r.Position) then
				turn(root, r.Position, TURN_RATE * 0.5 * dt)
			end
			return true
		end
		return false
	end
	if b.lastTarget ~= p then
		b.lastTarget = p
		b.nextCharge = math.max(b.nextCharge, t + 1.6) -- (the roar first)
	end
	if r and t >= b.nextCharge then
		local d = flatDist(r.Position, root.Position)
		if
			d >= CHARGE_MIN
			and d <= CHARGE_MAX
			and (root.Position - b.home).Magnitude < (def.leash or 110)
			and clearLine(root.Position, r.Position)
		then
			windup(m, b, t, p, root)
			return true
		end
	end
	return false
end

local function hold(m: Model, t: number): boolean
	local ok, res = pcall(think, m, t)
	if not ok then
		if os.clock() - lastWarn > 5 then
			lastWarn = os.clock()
			warn("[Night1/Bigfoot]", res)
		end
		return false
	end
	return res == true
end

-- Minions' onHurt: a bullet may drive it back a while (it still takes the round), letting the
-- shooter and whoever it was after be. Not in the middle of a charge or a rear-up.
local function onHurt(m: Model, _by: Player?, opts: { [string]: any }?)
	if not (opts and opts.source == "Gun") or math.random() >= SHOT_RETREAT then
		return
	end
	local b = brains[m]
	local root = m.PrimaryPart
	if not b or not root or (b.phase ~= "Free" and b.phase ~= "Recover" and b.phase ~= "Windup") then
		return
	end
	retreat(m, b, os.clock(), root, RETREAT_FORGET)
end

-- After it's in the world: its brain, the rear-up track, its own knock-downs.
local function attach(m: Model)
	local b = brainOf(m)
	m:SetAttribute("BigfootPhase", b.phase)
	m.Destroying:Connect(function()
		brains[m] = nil
	end)
	local h = m:FindFirstChildOfClass("Humanoid")
	local animator = h and h:FindFirstChildOfClass("Animator")
	if animator and REAR_ANIM ~= "" and m:GetAttribute("AnimRig") == "Enemy" then
		local a = Instance.new("Animation")
		a.AnimationId = REAR_ANIM
		local ok, tr = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok and tr then
			tr.Priority = Enum.AnimationPriority.Action
			tr.Looped = false
			b.rearTrack = tr
		end
	end
	-- Its kill (KILL's beats): both arms up to lift you or wind up the throw, down with each slam
	-- (EnemyRig strikes on those), and let go when it's over or broken off.
	m:GetAttributeChangedSignal("KillBeat"):Connect(function()
		local tr = b.rearTrack
		local beat = m:GetAttribute("KillBeat")
		if not tr or typeof(beat) ~= "string" then
			return
		end
		if string.find(beat, "^lift") or string.find(beat, "^wind") then
			tr:Play(0.12, 1, 1.5)
			task.delay(0.3, function()
				if tr.IsPlaying and m:GetAttribute("KillBeat") == beat then
					tr:AdjustSpeed(0)
				end
			end)
		elseif tr.IsPlaying then
			tr:Stop(if string.find(beat, "^slam") then 0.05 else 0.3)
		end
	end)
	m:GetAttributeChangedSignal("KillAt"):Connect(function()
		if m:GetAttribute("KillAt") == nil and b.rearTrack and b.rearTrack.IsPlaying and b.phase ~= "Rear" then
			b.rearTrack:Stop(0.3)
		end
	end)
	-- A bite (Minions' BiteAt) knocks you flat more often than not.
	m:GetAttributeChangedSignal("BiteAt"):Connect(function()
		if m:GetAttribute("MinionState") == "Dead" or math.random() > KNOCK then
			return
		end
		local p = targetOf(m)
		local root = m.PrimaryPart
		if not p or not root or not onFoot(p) then
			return
		end
		local r = rootOf(p)
		local ph = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and ph and ph.Health > 0 and (r.Position - root.Position).Magnitude < (def.reach or 5) + 2 then
			knockDown(p, root, 34, 1.1)
		end
	end)
end

-- Turning up -------------------------------------------------------------------------------------------

-- Out in the woods (not in or near the yard, not in the school, not in a seat).
local function outThere(p: Player): BasePart?
	local r = rootOf(p)
	if not r or not onFoot(p) or p:GetAttribute("InCutscene") then
		return nil
	end
	if yardGap(r.Position) < 40 or (Game.Map.isInsideSchool and Game.Map.isInsideSchool(r.Position)) then
		return nil
	end
	return r
end

-- In the trees about ARRIVE_DIST from `who` (away from the yard, out of sight where it can be),
-- coming for them. `id`: its spawnOnce id; `dist`: how far instead; `trolled`: sent by the troll
-- (no thought for them: they only hear it). Returns it, or nil when nowhere fits.
local function arrive(who: Player, id: string, dist: number?, trolled: boolean?): Model?
	local r = rootOf(who)
	if not r then
		return nil
	end
	local centre = yardCentre()
	local away = if centre then flat(r.Position - centre) else flat(r.CFrame.LookVector)
	local base = dist or ARRIVE_DIST
	for _, k in { 1, 1.4, 0.8 } do
		local at = Enemies.woodsSpot(r.Position, away, base * k, math.min(ARRIVE_CLEAR, base * k * 0.7))
		if at and yardGap(at) >= (if dist then YARD_EDGE + 30 else YARD_KEEP) then
			local m = Enemies.spawnAt(id, KIND, at, r.Position)
			if m then
				local t = os.clock()
				local b = brainOf(m)
				b.home = at
				b.seekWho = who
				b.seekUntil = t + (if trolled then TROLL_SEEK else SEEK_TIME)
				b.nextSeek = t + 2.5 -- (a beat after the roar)
				b.trolled = trolled == true
				farSfx("N1BigfootRoar", at + V3(0, 7, 0), 1.4, 0.65)
				task.delay(0.6, function()
					farSfx("N1TreeCrack", at + V3(0, 4, 0), 1, 0.9)
				end)
				if not trolled then
					task.delay(3, function()
						thinkNear(at, 220, THOUGHT_ARRIVE)
					end)
				end
			end
			return m
		end
	end
	return nil
end

-- Second wind (Minions' secondWind) ------------------------------------------------------------------

-- Down, as if for good: everything it was doing stops, and those near think it's over.
local function fallen(m: Model)
	local b = brains[m]
	if b then
		if b.phase == "Call" then
			endCall(m, b)
		end
		m:SetAttribute("Frozen", false)
		if b.rearTrack and b.rearTrack.IsPlaying then
			b.rearTrack:Stop(0.1)
		end
		setPhase(m, b, "Free", os.clock())
		b.down = true
		b.victim = nil
		b.seekWho = nil
		b.trolled = false
		b.graceUntil = nil
	end
	local root = m.PrimaryPart
	if root then
		local pos = root.Position
		task.delay(2.5, function()
			thinkNear(pos, 160, THOUGHT_DEAD)
		end)
	end
end

-- Getting back up: a roar as it heaves itself off the ground, and it's after the nearest of you
-- again (Minions puts it back in the fight once it's on its feet), calling them again soon.
local function rising(m: Model)
	local root = m.PrimaryPart
	if not root then
		return
	end
	local t = os.clock()
	local b = brainOf(m)
	b.down = false
	setPhase(m, b, "Free", t)
	b.immuneUntil = 0
	b.nextCharge = t + RISE_HEAVE + 2
	b.nextCall = t + RISE_HEAVE + rand(5, 9)
	local who = nearest(root.Position, 250)
	local sent = b.sentAfter
	b.sentAfter = nil
	if sent and Game.Survivors.isAlive(sent) then
		who = sent -- (the troll, while it was down)
		b.trolled = true
		-- (Once it's back in the fight, everyone else it lets be: Minions goes for the nearest.)
		task.delay(RISE_HEAVE + 0.1, function()
			for _, p in Game.Survivors.alivePlayers() do
				if p ~= sent and m.Parent then
					Game.Minions.forget(m, p, TROLL_FORGET)
				end
			end
		end)
	end
	if who then
		b.seekWho = who
		b.seekUntil = t + (if b.trolled then TROLL_SEEK else SEEK_TIME)
		b.nextSeek = t + RISE_HEAVE + 0.5
	end
	sfx("N1BigfootRear", root, { Volume = 1.3, PlaybackSpeed = 0.6 })
	task.delay(RISE_HEAVE * 0.6, function()
		if m.Parent then
			farSfx("N1BigfootRoar", eyeOf(m, root), 1.7, 0.62)
		end
	end)
	local pos = root.Position
	task.delay(0.9, function()
		thinkNear(pos, 130, THOUGHT_RISE)
	end)
end

-- A grinner's down (Enemies.onGrinnerDeath): the big one comes, a while later.
local function grinnerDied(_m: Model, killer: Player?)
	if spawned or arriveAt then
		return
	end
	arriveAt = os.clock() + rand(ARRIVE_AFTER[1], ARRIVE_AFTER[2])
	arriveFor = killer
end

-- The Minions kind ----------------------------------------------------------------------------------------

function Bigfoot.define(game_)
	Game = game_
	Enemies.onGrinnerDeath = grinnerDied
	def = {
		build = EnemyRig.builder(KIND),
		onSpawn = function(m: Model)
			attach(m)
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
			EnemyRig.animate(m, { lookIdle = true, rises = true }) -- (its second wind)
		end,
		health = tune.health, -- (Bigfoot.reset sets it by mode)
		speed = 13.5, -- (a walk can't outpace it; a sprint can, for a while)
		wander = 4.5,
		sight = SIGHT_DARK, -- (raised to SIGHT_LIT while a torch is on near it: see think)
		ownLight = true, -- (so Minions adds nothing for a torch on top)
		hearing = 0.9,
		reach = 5.2,
		damage = tune.bite,
		biteCooldown = 1.8,
		knock = 0, -- (its knock-down is its own, KNOCK)
		knockback = 0.1,
		stagger = 0.3,
		poise = 1.8, -- (a blow rocks it once in a while; it doesn't stop for the rest)
		finisher = KILL, -- overhead, slammed down three times, a roar in your face, hurled
		shriek = 100, -- (its roar on spotting you: short of the yard, where he keeps)
		-- (Its roar brings no grinners, and it answers nobody's scream: a function that says no
		-- marks it an answering kind in Minions, which is what keeps them from chaining.)
		answersShriek = function(): boolean
			return false
		end,
		drops = { ammo = { 1, 4, 5 }, coins = { 1, 6, 10 } }, -- (always something)
		reward = 3,
		leash = 110,
		voice = 0.8, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N1BigfootRoar", Bite = "N1BigfootMaul", Hit = "N1BigfootHurt", Die = "N1BigfootDie" },
		-- Something big moving through the brush: you hear it coming.
		warn = {
			range = 120,
			near = 18,
			rustle = { "StalkRustle1", "StalkRustle2", "StalkRustle3", "StalkRustle4" },
			step = { "StalkStep1", "StalkStep2", "StalkStep3", "StalkStep4" },
			brush = { "StalkBrush1", "StalkBrush2", "StalkBrush3" },
			crack = { "StalkCrack1", "StalkCrack2", "StalkCrack3", "StalkCrack4", "TwigSnap" },
			run = { "StalkCrash1", "StalkCrash2", "StalkCrash3" },
			crackChance = 0.4,
			pitch = 0.7,
			volume = 1.15,
		},
		killTitle = "TOO BIG TO RUN FROM",
		killText = "It called them all night. You followed the sound.",
		feedText = "was torn apart by something huge in the trees",
		resultText = "Torn apart in the woods",
		rewardName = "bigfoot",
		agent = { AgentRadius = 1.8, AgentHeight = 9.5, AgentCanJump = false },
		hold = hold,
		onHurt = onHurt, -- (a bullet may drive it back a while)
		-- The first time it's killed it only plays dead, and gets back up (see the header).
		secondWind = {
			after = RISE_AFTER,
			health = RISE_HEALTH,
			heave = RISE_HEAVE,
			onFall = fallen,
			onRise = rising,
		},
		onDeath = function(m: Model)
			brains[m] = nil
			local root = m.PrimaryPart
			if root then
				local pos = root.Position
				task.delay(2.5, function()
					thinkNear(pos, 160, THOUGHT_DEAD)
				end)
			end
		end,
	}
	Game.Minions.define(KIND, def)
end

function Bigfoot.reset(difficulty: { [string]: any }?)
	local mode = difficulty and difficulty.Mode
	tune = TUNE[mode or "Medium"] or TUNE.Medium
	def.health = tune.health
	def.damage = tune.bite
	spawned = false
	arriveAt = nil
	arriveFor = nil
	calledOnce = false
	callN = 0
	table.clear(called)
	table.clear(brains)
end

-- From init's proximityLoop (every half second): once a grinner's down and its time has come,
-- it turns up near whoever's out in the woods (the one who killed it first).
function Bigfoot.tick()
	if spawned or not arriveAt or not Game or os.clock() < (arriveAt :: number) then
		return
	end
	for m, b in brains do
		if m.Parent and (m:GetAttribute("MinionState") ~= "Dead" or b.down) then
			arriveAt = os.clock() + RETRY -- (one's already out there, sent by the troll: never two)
			return
		end
	end
	local ok, err = pcall(function()
		local list = Game.Survivors.alivePlayers()
		if arriveFor and table.find(list, arriveFor) then
			table.remove(list, table.find(list, arriveFor))
			table.insert(list, 1, arriveFor)
		end
		for _, p in list do
			if outThere(p) and arrive(p, "Bigfoot") then
				spawned = true
				return
			end
		end
		arriveAt = os.clock() + RETRY -- (nobody out there, or nowhere fits yet)
	end)
	if not ok then
		arriveAt = os.clock() + RETRY
		warn("[Night1/Bigfoot] tick:", err)
	end
end

-- Debug ------------------------------------------------------------------------------------------------

function Bigfoot.describe(): string
	local lines = {}
	local t = os.clock()
	for m, b in brains do
		local root = m.PrimaryPart
		local h = m:FindFirstChildOfClass("Humanoid")
		local tp = targetOf(m)
		table.insert(
			lines,
			string.format(
				"%s at %s (%.0f from home) phase=%s state=%s hp=%s target=%s seek=%s call in %.0fs, sight=%s stand-in=%s",
				m.Name,
				if root then tostring(Vector3.new(math.floor(root.Position.X), 0, math.floor(root.Position.Z))) else "?",
				if root then (root.Position - b.home).Magnitude else 0,
				b.phase,
				tostring(m:GetAttribute("MinionState")),
				if b.down then "down (rising)" else tostring(Game.Minions.healthOf(m) or (h and h.Health) or "?"),
				if tp then tp.Name else "-",
				if b.seekWho and t < b.seekUntil then b.seekWho.Name else "-",
				math.max(0, b.nextCall - t),
				tostring(def.sight),
				tostring(m:GetAttribute("StandIn") == true)
			)
		)
	end
	table.insert(
		lines,
		string.format(
			"spawned=%s arrives in %s · its creeps up %d / cap %d (%d called this round)",
			tostring(spawned),
			if arriveAt then string.format("%.0fs", math.max(0, (arriveAt :: number) - t)) else "-",
			if Game then calledAlive() else 0,
			if Game then callCap() else 0,
			#called
		)
	)
	return table.concat(lines, "\n")
end

-- The troll ------------------------------------------------------------------------------------------

-- Why it can't be sent after `p` right now (a line for whoever tried), or nil.
local function notThere(p: Player): string?
	local r = rootOf(p)
	if not r or not Game.Survivors.isAlive(p) or p:GetAttribute("InCutscene") or p:GetAttribute("Grabbed") then
		return "Not now."
	elseif p:GetAttribute("Hidden") then
		return "They're hidden. It won't find them."
	elseif riding(p) then
		return "They're in the car. It won't go near the car."
	elseif yardGap(r.Position) < 40 or (Game.Map.isInsideSchool and Game.Map.isInsideSchool(r.Position)) then
		return "Not out there. It won't go near the school."
	end
	return nil
end

local trollN = 0

-- The BIGFOOT troll (server/Trolls → Night.onTroll): after `victim`, if they're out in the woods.
-- One already out there turns and goes for them; else one comes out of the trees TROLL_DIST from
-- them. Returns whether it went (the charge is spent) and a quiet line for `by`. `victim` only
-- hears it: the far roar, a tree cracking.
function Bigfoot.troll(_by: Player, victim: Player): (boolean, string)
	local why = notThere(victim)
	if why then
		return false, why
	end
	local vr = rootOf(victim) :: BasePart
	local t = os.clock()
	local sent = "🦶 It's coming for " .. victim.DisplayName .. "."
	local best, bestD = nil, math.huge
	for m in brains do
		local root = m.PrimaryPart
		if root and m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			local d = (root.Position - vr.Position).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
	end
	if not best then
		-- (One playing dead: it goes for them when it gets up. A second one now would give it away.)
		for m, b in brains do
			if m.Parent and b.down then
				b.sentAfter = victim
				return true, sent
			end
		end
	end
	if best then
		local b = brainOf(best)
		local root = best.PrimaryPart :: BasePart
		for _, p in Game.Survivors.alivePlayers() do
			if p ~= victim then
				Game.Minions.forget(best, p, TROLL_FORGET)
			end
		end
		b.seekWho = victim
		b.seekUntil = t + TROLL_SEEK
		b.nextSeek = 0
		b.trolled = true
		-- (Heading home past its leash, it'd ignore everyone: here's home now.)
		b.home = root.Position
		Game.Minions.rehome(best, root.Position)
		farSfx("N1BigfootRoar", eyeOf(best, root), 1.5, 0.66)
		return true, sent
	end
	trollN += 1
	local id = string.format("Troll:Bigfoot:%d:%.2f", trollN, t)
	if not arrive(victim, id, rand(TROLL_DIST[1], TROLL_DIST[2]), true) then
		return false, "Nowhere for it to come from. Try again in a moment."
	end
	return true, sent
end

-- Debug ------------------------------------------------------------------------------------------------

-- GigglesDebug "night bigfoot [spawn|call|arm|troll [n]|grab]": no arg, what it's doing; "spawn":
-- out of the trees ~45 studs from you now (coming for you); "call": every one calls its creeps
-- now; "arm": as if a grinner just went down (it turns up in ~3 s, by the usual rules); "troll
-- [n]": the troll, sent by you after player n (default 1: you, solo), skipping the two-player
-- rule; "grab": the nearest one does its kill on you (spawned in front of you if none); "hurt
-- <n>": n bat hits' worth of damage into the nearest one on its feet; "kill": all of it (the
-- first time, its second wind).
function Bigfoot.debug(player: Player, arg: any, extra: any): string
	local word = string.lower(tostring(arg or ""))
	if word == "troll" then
		local victim = Players:GetPlayers()[tonumber(extra) or 1] or player
		local _, line = Bigfoot.troll(player, victim)
		return line .. "\n" .. Bigfoot.describe()
	elseif word == "hurt" or word == "kill" then
		local r = rootOf(player)
		local best, bestD = nil, math.huge
		for m, b in brains do
			local root = m.PrimaryPart
			local d = if root and r then (root.Position - r.Position).Magnitude else math.huge
			if not b.down and m:GetAttribute("MinionState") ~= "Dead" and d < bestD then
				best, bestD = m, d
			end
		end
		if not best or not r then
			return "no bigfoot on its feet\n" .. Bigfoot.describe()
		end
		local hp = Game.Minions.healthOf(best) or 0
		local amount = if word == "kill" then hp + 1 else math.max(1, tonumber(extra) or 1)
		local died = Game.Minions.damage(best, r.Position, amount, player)
		return (if died then "down\n" else string.format("hit for %d\n", amount)) .. Bigfoot.describe()
	elseif word == "grab" then
		local r = rootOf(player)
		local best, bestD = nil, 60
		for m in brains do
			local root = m.PrimaryPart
			local d = if root and r then (root.Position - r.Position).Magnitude else math.huge
			if m:GetAttribute("MinionState") ~= "Dead" and d < bestD then
				best, bestD = m, d
			end
		end
		if not best and r then
			local at = Enemies.ahead(player, 5)
			best = if at
				then Enemies.spawnAt(string.format("Debug:BigfootGrab:%.3f", os.clock()), KIND, at, r.Position)
				else nil
		end
		return if best and Game.Minions.finisher(best, player, true) then "grabbed" else "couldn't"
	end
	if word == "spawn" or word == "here" then
		local m = arrive(player, string.format("Debug:Bigfoot:%.3f", os.clock()), 45)
		if m then
			spawned = true
		end
		return (if m then "out of the trees\n" else "nowhere fits round you\n") .. Bigfoot.describe()
	elseif word == "call" then
		for _, b in brains do
			b.nextCall = 0
		end
		return "calling\n" .. Bigfoot.describe()
	elseif word == "arm" then
		spawned = false
		arriveAt = os.clock() + 3
		arriveFor = player
		return "armed: in ~3 s\n" .. Bigfoot.describe()
	end
	return Bigfoot.describe()
end

return Bigfoot
