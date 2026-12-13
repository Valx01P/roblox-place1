-- ModuleScript → Server.Nights.Night4.Bigfoot
-- The thing in the deep woods off the camp road (Game.Minions kind "Bigfoot", EnemyRig body
-- "Bigfoot", 9.8 tall). One a round, and a set-piece rather than a grind:
--
--   • Its patch: the woods south-west of the camp road, a couple of hundred studs short of the
--     staff gate, where a Forest Service car went off the road (one headlight still burning into
--     the trees). Its trunk's been torn open and a trail of dropped tools leads off to the bed of
--     snapped branches where it lies up, and the ranger's tool bag (bolt cutters) lies at the edge
--     of it: the short, dangerous answer to the chained gate (the long, safe one is the gas
--     station / motel / RV park). Territorial: it never strays far from that bed (leash).
--   • The sighting: the first time a car comes up the road it walks into the dead car's headlight
--     and stands there watching it go by. It never goes for anyone in a car (moving or not).
--   • Senses: it sees a lit torch from 46 studs, a dark shape only from 26; it hears running.
--     When it spots you it roars. (The teacher keeps to the camp: the roar out here brings
--     nobody. Nothing answers a shriek on this night, and Night4/Attention sends no woods dogs
--     into its woods while it lives: Bigfoot.holds / denPos.)
--   • Fighting it: it's slow to turn. It plants, huffs, and charges in a straight line: side-step
--     and it thunders past (into a tree, if you're clever, which stuns it) and stands winded.
--     A torch beam in its eyes (it has to be facing you) makes it rear up and stop; afterwards it
--     is wise to the light for a while, and comes down angry at whoever held it. Fourteen bat hits.
--     Co-op: one keeps the light in its eyes, the others swing; or one draws it off while another
--     grabs the bag. Solo: go round it in the dark, crouched; or dazzle it and swap to the bat,
--     bait the charge and hit it while it's winded.
--
-- Bigfoot.build(root, out)  the wreck site (before World.finish: it keeps trees off it)
-- Bigfoot.define(game)      the Minions kind
-- Bigfoot.reset(diff)       per round;  Bigfoot.tick() from Objectives' loop (spawns it)
-- Bigfoot.holds() / denPos()  its woods are still its own (Attention keeps the pack out of them)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Kit = require(script.Parent.Kit)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)

local Bigfoot = {}

local KIND = "Bigfoot"
Bigfoot.KIND = KIND

local L = Kit.L
local C = Kit.C
local M = Kit.M
local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local RAD = math.rad

-- The site, along the camp road from Fork C (the staff gate is ~1367 along). Offsets are studs
-- from the road's centre line, out to the south-west (away from the ridge).
local SITE_S = 1150
local CAR_OFF = 40
local BAG_OFF = 80
local DEN_OFF = 100

-- Senses.
local SIGHT_LIT = 46 -- a torch is on within LIT_NEAR of it
local SIGHT_DARK = 26
local LIT_NEAR = 80
local SPAWN_RIDING = 420 -- a car this close to the watch point: it comes to look
local SPAWN_FOOT = 230 -- someone on foot this close to its bed
local WATCH_TIME = 24
local WATCH_KEEP = 200 -- it watches a car until it's this far off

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
-- The rear-up: Roblox's R15 "cheer" (both arms up), slowed and held near the top. Blank it to
-- fall back to a dead stop.
local REAR_ANIM = "rbxassetid://507770677"

-- Its own knock-down on a bite (instead of Minions' knock: see the report).
local KNOCK = 0.6
local KNOCK_NAME = "something huge"
-- Floored, you get this long on your feet (to swing, shoot or run) before it comes at you again.
local KNOCK_GRACE = 0.9
-- Every bullet that hits it has this chance to drive it back to its bed a while (a bat never does).
local SHOT_RETREAT = 0.2
local RETREAT_TIME = 7
local RETREAT_FORGET = 18

local TUNE = {
	Easy = { bite = 18, charge = 22, speed = 26, rear = 3.0, immune = 5, gap = { 8, 11 } },
	Medium = { bite = 24, charge = 30, speed = 30, rear = 2.6, immune = 6, gap = { 6, 9 } },
	Hard = { bite = 28, charge = 34, speed = 33, rear = 2.2, immune = 7, gap = { 5, 7 } },
}

local TEXT_NOTEBOOK = "FOREST SERVICE · DISTRICT 4. A damp field notebook. The last pages:\n\n"
	.. "Sept 28. Bark stripped off the pines by the camp road again. Nine feet up. Not bears.\n"
	.. "Oct 2. Prints by the culvert, half again my boot. The stride's wrong for a man.\n"
	.. "Oct 3. Something drags deer off the road at night. Going out after dark with the camera.\n\n"
	.. "The rest are blank."
Bigfoot.TRUNK_TEXT =
	"The trunk's been wrenched open, the tool bag gone. A wrench in the leaves past the car, a tape measure further in: something dragged it into the trees."
Bigfoot.BAG_TEXT = "The ranger's tool bag, torn open. Inside: bolt cutters."

local Game: any = nil
local def: { [string]: any } = {}
local tune = TUNE.Medium
local site: { [string]: any }? = nil

type Brain = {
	phase: string, -- "Free" (Minions drives it) | "Watch" | "Windup" | "Charge" | "Recover" | "Rear"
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
	arrived: boolean,
	rearTrack: AnimationTrack?,
	graceUntil: number?, -- (someone it just floored gets back up before it comes again)
}
local brains: { [Model]: Brain } = {}
local spawned = false
local lastWarn = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

-- Helpers ----------------------------------------------------------------------------------------------

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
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

local function setIgnore(extra: { Instance }?)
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
	for _, e in extra or {} do
		table.insert(ignore, e)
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
	return tune.gap[1] + math.random() * (tune.gap[2] - tune.gap[1])
end

local function setPhase(m: Model, b: Brain, phase: string, t: number, dur: number?)
	b.phase = phase
	b.phaseAt = t
	b.until_ = t + (dur or 0)
	m:SetAttribute("BigfootPhase", phase)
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

-- Someone on foot it can see from here (what Minions would chase).
local function footSeen(root: BasePart): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if onFoot(p) and not p:GetAttribute("InCutscene") then
			local r = rootOf(p)
			if
				r
				and (r.Position - root.Position).Magnitude < (def.sight or SIGHT_DARK)
				and clearLine(root.Position, r.Position)
			then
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

local function nearestRider(pos: Vector3, range: number): Vector3?
	local best, bestD = nil, range
	for _, p in Game.Survivors.alivePlayers() do
		if riding(p) then
			local r = rootOf(p)
			if r then
				local d = flatDist(r.Position, pos)
				if d < bestD then
					best, bestD = r.Position, d
				end
			end
		end
	end
	return best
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
	sfx("N4BigfootMaul", root.Position, { Volume = 1.2 })
	sfx("N4Thud", root.Position, { Volume = 1, PlaybackSpeed = 0.75 })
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

-- Phases ------------------------------------------------------------------------------------------------

local function rear(m: Model, b: Brain, t: number, p: Player, root: BasePart)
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
	sfx("N4BigfootRear", eyeOf(m, root), { Volume = 1.3, PlaybackSpeed = 0.9 })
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
	sfx("N4BigfootHuff", root.Position, { Volume = 1.1, PlaybackSpeed = 0.85 })
end

local function charge(m: Model, b: Brain, t: number, root: BasePart, h: Humanoid)
	setPhase(m, b, "Charge", t, CHARGE_TIME)
	local look = flat(root.CFrame.LookVector)
	b.dir = if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis
	b.from = root.Position
	b.lastPos = root.Position
	b.hit = {}
	sfx("N4BigfootCharge", root.Position, { Volume = 1.3, PlaybackSpeed = 0.8 })
	drive(m, h, tune.speed, b.from + b.dir * 90)
end

local function recover(m: Model, b: Brain, t: number, dur: number, root: BasePart)
	setPhase(m, b, "Recover", t, dur)
	b.nextCharge = t + dur + gap()
	sfx("N4BigfootHuff", root.Position, { Volume = 0.9, PlaybackSpeed = 0.75 })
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
	-- Ran into something solid (a trunk, a wall, a car): stunned.
	if t - b.phaseAt > 0.35 and moved < 0.5 then
		sfx("N4TreeCrack", pos + b.dir * 2, { Volume = 0.9, PlaybackSpeed = 1.15 })
		sfx("N4Thud", pos, { Volume = 1.1, PlaybackSpeed = 0.7 })
		recover(m, b, t, STUN, root)
		return true
	end
	if flatDist(pos, b.from) >= CHARGE_DIST or t >= b.until_ or (pos - b.home).Magnitude > (def.leash or 110) * 1.1 then
		recover(m, b, t, RECOVER, root)
		return true
	end
	drive(m, h, tune.speed, b.from + b.dir * 90)
	return true
end

-- The sighting: it stands in the dead car's headlight and watches the car go by.
local function watching(m: Model, b: Brain, root: BasePart, h: Humanoid, t: number, dt: number): boolean
	if t > b.until_ or footSeen(root) then
		setPhase(m, b, "Free", t)
		return false
	end
	local car = nearestRider(root.Position, WATCH_KEEP)
	if not car and t - b.phaseAt > 8 then
		setPhase(m, b, "Free", t)
		return false
	end
	local goal = site and site.watch
	if goal and not b.arrived then
		if flatDist(root.Position, goal) > 2.5 and t - b.phaseAt < 12 then
			drive(m, h, 8, goal)
			return true
		end
		b.arrived = true
	end
	if car then
		turn(root, car, TURN_RATE * 0.6 * dt)
	end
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
			arrived = false,
			rearTrack = nil,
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

	-- A torch in its eyes: it rears up, whatever it was doing.
	if b.phase ~= "Rear" and t >= b.immuneUntil then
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
		if p and r then
			local d = flatDist(r.Position, root.Position)
			if d >= CHARGE_MIN * 0.6 and d <= CHARGE_MAX + 6 then
				windup(m, b, t, p, root)
				return true
			end
		end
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
		-- Shot, it falls back to its bed (and lets them be a while), then it's free again.
		local den = if site then site.den.Position else b.home
		if t >= b.until_ or flatDist(root.Position, den) < 6 then
			setPhase(m, b, "Free", t)
			return false
		end
		drive(m, h, (def.speed or 13.5) * 1.1, den)
		return true
	end

	if b.phase == "Watch" then
		return watching(m, b, root, h, t, dt)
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

	-- Free: Minions has it (wander, chase, bite). Two exceptions.
	local p = targetOf(m)
	if not p then
		b.lastTarget = nil
		return false
	end
	local r = rootOf(p)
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
	if r and t >= b.nextCharge and m:GetAttribute("MinionState") == "Chase" then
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
			warn("[Night4/Bigfoot]", res)
		end
		return false
	end
	return res == true
end

-- Minions' onHurt: a bullet may send it back to its bed (it still takes the round), letting the
-- shooter and whoever it was after be a while. Not in the middle of a charge or a rear-up.
local function onHurt(m: Model, by: Player?, opts: { [string]: any }?)
	if not (opts and opts.source == "Gun") or math.random() >= SHOT_RETREAT then
		return
	end
	local b = brains[m]
	local root = m.PrimaryPart
	if not b or not root or (b.phase ~= "Free" and b.phase ~= "Recover" and b.phase ~= "Windup") then
		return
	end
	local victim = targetOf(m)
	for _, p in { by, victim } do
		if p then
			Game.Minions.forget(m, p, RETREAT_FORGET)
		end
	end
	b.victim = nil
	setPhase(m, b, "Retreat", os.clock(), RETREAT_TIME)
	sfx("N4BigfootHuff", root.Position, { Volume = 1.2, PlaybackSpeed = 0.7 })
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

-- The site -------------------------------------------------------------------------------------------------

local function along(points: { Vector2 }, s: number): (Vector2, Vector2)
	local acc = 0
	for i = 1, #points - 1 do
		local a, e = points[i], points[i + 1]
		local len = (e - a).Magnitude
		if s <= acc + len or i == #points - 1 then
			local k = math.clamp((s - acc) / len, 0, 1)
			return a + (e - a) * k, (e - a).Unit
		end
		acc += len
	end
	return points[#points], (points[#points] - points[#points - 1]).Unit
end

local function rot2(v: Vector2, a: number): Vector2
	local c, s = math.cos(a), math.sin(a)
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

local CORNERS = {}
for _, x in { -1, 1 } do
	for _, y in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(CORNERS, V3(x, y, z))
		end
	end
end

-- A model's extents in frame `cf` (min, max corners).
local function extents(m: Instance, cf: CFrame): (Vector3, Vector3)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 then
			local half = p.Size / 2
			for _, c in CORNERS do
				local l = cf:PointToObjectSpace(p.CFrame:PointToWorldSpace(half * c))
				lo = lo:Min(l)
				hi = hi:Max(l)
			end
		end
	end
	if lo.X == math.huge then
		return V3(-3, 0, -7), V3(3, 5, 7)
	end
	return lo, hi
end

-- Something lying on the ground at night-local q.
local function onGround(
	parent: Instance,
	q: Vector2,
	size: Vector3,
	yaw: number,
	color: Color3,
	mat: Enum.Material,
	props: { [string]: any }?
): Part
	local g = Kit.ground(q.X, q.Y)
	return Kit.deco(parent, size, CF(g + V3(0, size.Y / 2, 0)) * ANG(0, yaw, 0), color, mat, props)
end

function Bigfoot.build(root: Instance, out)
	local road = L.Roads.CampRoad
	local p, d = along(road.points, SITE_S)
	local left = Vector2.new(d.Y, -d.X) -- (away from the ridge)
	local function at(off: number, fwd: number): Vector2
		return p + left * off + d * fwd
	end
	local rng = Random.new(1972)
	local m = Kit.model("RangerWreck", root)
	local green = Color3.fromRGB(62, 82, 60)

	-- The car: off the road nose-first into the trees, settled into the ditch on one side.
	local face = rot2(left, RAD(18))
	local face3 = V3(face.X, 0, face.Y)
	local carQ = at(CAR_OFF, 3)
	local base = Kit.ground(carQ.X, carQ.Y)
	local carCF = CFrame.lookAt(base, base + face3) * ANG(RAD(-3), 0, RAD(3)) * CF(0, -0.3, 0)
	local carModel, main = Kit.store("OldCar", m, carCF)
	if carModel then
		for _, part in carModel:GetDescendants() do
			if part:IsA("BasePart") and string.find(string.lower(part.Name), "body") then
				part.Color = green
			end
		end
	else
		carModel = Kit.model("OldCar", m)
		main = Kit.part(carModel, V3(6, 2.4, 14), carCF * CF(0, 1.9, 0), green, M.Metal, { Name = "Body" })
		Kit.part(
			carModel,
			V3(5.4, 2, 7),
			carCF * CF(0, 4.1, 1),
			green:Lerp(Color3.new(), 0.3),
			M.Metal,
			{ Name = "Cabin" }
		)
		for _, w in { { -3, -4.5 }, { 3, -4.5 }, { -3, 4.5 }, { 3, 4.5 } } do
			Kit.part(carModel, V3(0.9, 2.3, 2.3), carCF * CF(w[1], 1.1, w[2]), C.Char, M.Fabric, {
				Shape = Enum.PartType.Cylinder,
			})
		end
	end
	local lo, hi = extents(carModel :: Model, carCF)
	-- Claw gouges down the roof, bare metal.
	for i = -1, 1 do
		Kit.deco(
			m,
			V3(0.14, 0.06, 3.6),
			carCF * CF(i * 0.45 + (hi.X + lo.X) / 2, hi.Y + 0.02, (hi.Z + lo.Z) / 2 + 0.5) * ANG(0, RAD(12), 0),
			C.Chrome,
			M.Metal,
			{ Name = "Gouge" }
		)
	end
	-- One headlight still burning into the trees (a failing connection: it stutters).
	local lensAt = carCF * CF(lo.X + (hi.X - lo.X) * 0.2, lo.Y + (hi.Y - lo.Y) * 0.38, lo.Z - 0.06)
	local lens = Kit.deco(m, V3(0.8, 0.55, 0.15), lensAt * ANG(RAD(6), 0, 0), Color3.fromRGB(255, 232, 186), M.Neon, {
		Name = "Headlight",
	})
	local beam = Instance.new("SpotLight")
	beam.Face = Enum.NormalId.Front
	beam.Angle = 42
	beam.Range = 48
	beam.Brightness = 2.2
	beam.Color = Color3.fromRGB(255, 226, 170)
	beam.Shadows = true
	beam:SetAttribute("Flicker", 0.16)
	beam.Parent = lens
	CollectionService:AddTag(beam, "FlameLight")
	local glow = Instance.new("PointLight")
	glow.Range = 7
	glow.Brightness = 0.5
	glow.Color = beam.Color
	glow.Parent = lens
	-- Glass in the leaves under the dead one.
	for _ = 1, 4 do
		local q = Kit.local2(carCF * V3(rng:NextNumber(lo.X, hi.X) * 0.5, 0, lo.Z - rng:NextNumber(0.6, 2.4)))
		onGround(m, q, V3(0.3, 0.05, 0.22), rng:NextNumber() * 6, Color3.fromRGB(150, 160, 160), M.Glass, {
			Name = "Glass",
			Transparency = 0.3,
		})
	end
	-- The trunk (torn open: the lore) and the driver's door, ripped off and thrown into the ferns.
	if main then
		Kit.searchable(out, main, "Trunk", "WreckCab", { noise = 10, time = 1.2 })
	end
	local doorQ = Kit.local2(carCF * V3(lo.X - 7, 0, 1.5))
	local door = onGround(m, doorQ, V3(4.2, 0.22, 3.4), rng:NextNumber() * 6, green, M.Metal, { Name = "TornDoor" })
	for i = 0, 2 do
		Kit.deco(
			m,
			V3(0.12, 0.05, 2.8),
			door.CFrame * CF(-0.6 + i * 0.6, 0.12, 0) * ANG(0, RAD(10), 0),
			C.Chrome,
			M.Metal
		)
	end
	-- The ranger's notebook in the leaves by the driver's side.
	local noteQ = Kit.local2(carCF * V3(lo.X - 1.6, 0, -1))
	local ng = Kit.ground(noteQ.X, noteQ.Y)
	local paper = Kit.paper(m, CF(ng) * ANG(0, rng:NextNumber() * 6, 0), 1, 1.3)
	Kit.note(out, paper, "Ranger's notebook", TEXT_NOTEBOOK, "Road")

	-- The trail: what fell out of the bag as it went.
	local drops = {
		{ 50, V3(1.5, 0.18, 0.3), C.Steel, M.Metal, "Wrench" },
		{ 59, V3(0.55, 0.45, 0.55), C.SunYellow, M.SmoothPlastic, "TapeMeasure" },
		{ 67, V3(0.35, 0.35, 1.3), C.Iron, M.Metal, "DeadTorch" },
		{ 74, V3(1.6, 0.28, 1.6), Color3.fromRGB(150, 120, 74), M.Fabric, "RangerHat" },
	}
	for _, dr in drops do
		local q = at(dr[1], rng:NextNumber(-3, 1))
		onGround(m, q, dr[2], rng:NextNumber() * 6, dr[3], dr[4], { Name = dr[5] })
		Kit.footprint(out, q, 3)
	end
	-- Its bed: a trampled ring of snapped branches, old bones, the tool bag at the edge of it.
	local denQ = at(DEN_OFF, -6)
	local denG = Kit.ground(denQ.X, denQ.Y)
	Kit.disc(m, denG + V3(0, 0.05, 0), 9, 0.1, Color3.fromRGB(40, 50, 34), M.Grass, {
		Name = "Trampled",
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local q = denQ + Vector2.new(math.cos(a), math.sin(a)) * rng:NextNumber(3.6, 5)
		local len = rng:NextNumber(4.5, 7)
		onGround(m, q, V3(0.42, 0.42, len), a + math.pi / 2 + rng:NextNumber(-0.4, 0.4), C.LogDark, M.Wood, {
			Name = "Branch",
		})
	end
	for i = 1, 4 do
		local q = denQ + Vector2.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6))
		onGround(
			m,
			q,
			V3(0.22, 0.22, rng:NextNumber(1.1, 2)),
			rng:NextNumber() * 6,
			Color3.fromRGB(196, 186, 160),
			M.Slate,
			{
				Name = "Bone" .. i,
			}
		)
	end
	local bagQ = at(BAG_OFF, -3)
	local bagG = Kit.ground(bagQ.X, bagQ.Y)
	local bag = Kit.part(
		m,
		V3(2.4, 1, 1.2),
		CF(bagG + V3(0, 0.5, 0)) * ANG(0, rng:NextNumber() * 6, 0),
		Color3.fromRGB(96, 82, 56),
		M.Fabric,
		{ Name = "ToolBag", CanCollide = false }
	)
	Kit.deco(
		m,
		V3(2.2, 0.08, 0.9),
		bag.CFrame * CF(0, 0.55, 0.8) * ANG(RAD(-35), 0, 0),
		Color3.fromRGB(84, 70, 48),
		M.Fabric
	)
	Kit.searchable(out, bag, "Tool bag", "Wreck", { noise = 14, time = 2 })
	-- Two dead pines near it with the bark torn off eight or nine feet up.
	for _, sp in { { DEN_OFF - 12, 9 }, { DEN_OFF + 8, -16 } } do
		local q = at(sp[1], sp[2])
		local g = Kit.ground(q.X, q.Y)
		Kit.part(m, V3(18, 1.5, 1.5), CF(g + V3(0, 8.6, 0)) * ANG(0, 0, RAD(90)), Color3.fromRGB(70, 58, 46), M.Wood, {
			Name = "Snag",
			Shape = Enum.PartType.Cylinder,
		})
		-- (Strips of bare wood on the trunk's skin, facing out.)
		for k = 0, 2 do
			local a = rng:NextNumber() * math.pi * 2
			local dir = V3(math.cos(a), 0, math.sin(a))
			local y = g + V3(0, 7.2 + k * 0.7, 0)
			Kit.deco(
				m,
				V3(0.5, rng:NextNumber(1.8, 2.8), 0.1),
				CFrame.lookAt(y + dir * 0.78, y + dir * 2),
				Color3.fromRGB(176, 150, 110),
				M.Wood,
				{ Name = "Stripped" }
			)
		end
		Kit.footprint(out, q, 2.5)
	end

	-- Keep the forest off it: the gap the car tore from the road, the car, the trail, the bed.
	for _, off in { 18, 28 } do
		Kit.footprint(out, at(off, 3), 5)
	end
	Kit.footprint(out, carQ, 10)
	for off = 50, DEN_OFF - 10, 9 do
		Kit.footprint(out, at(off, -2), 4)
	end
	Kit.footprint(out, denQ, 13)
	local watchQ = Kit.local2(carCF * V3((lo.X + hi.X) / 2, 0, lo.Z - 15))
	Kit.footprint(out, watchQ, 4)

	local watchG = Kit.ground(watchQ.X, watchQ.Y)
	local edge = at(6, 3)
	local roadG = Kit.ground(edge.X, edge.Y)
	local toRoad = flat(roadG - denG)
	site = {
		den = CFrame.lookAt(denG, denG + (if toRoad.Magnitude > 1 then toRoad.Unit else Vector3.zAxis)),
		watch = watchG,
		wreck = base,
		road = roadG,
	}
end

-- The Minions kind ----------------------------------------------------------------------------------------

function Bigfoot.define(game_)
	Game = game_
	def = {
		build = EnemyRig.builder(KIND),
		onSpawn = function(m: Model)
			attach(m)
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 14,
		speed = 13.5, -- (a walk can't outpace it; a sprint can, for a while)
		wander = 4.5,
		sight = SIGHT_DARK, -- (raised to SIGHT_LIT while a torch is on near it: see think)
		ownLight = true, -- (so Minions adds nothing for a torch on top)
		hearing = 0.9,
		reach = 5.2,
		damage = tune.bite,
		biteCooldown = 1.8,
		knock = 0, -- (its knock-down is its own, KNOCK: Minions' would read "SLAPPED by Bigfoot!")
		knockback = 0.1,
		stagger = 0.3,
		poise = 1.8, -- (a blow rocks it once in a while; it doesn't stop for the rest)
		finisher = { lift = 3.2, reach = 3.6, time = 2.3, throw = 55 }, -- up, and thrown into the trees
		shriek = 320,
		drops = { ammo = { 1, 4, 5 }, coins = { 1, 6, 10 } }, -- (off the rangers it got: always something)
		leash = 110,
		voice = 0.8, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N4BigfootRoar", Bite = "N4BigfootMaul", Hit = "N4BigfootHurt", Die = "N4BigfootDie" },
		killTitle = "THESE WERE ITS WOODS",
		killText = "The rangers stopped coming here years ago.",
		feedText = "was mauled in the deep woods",
		resultText = "Mauled in the woods",
		rewardName = "bigfoot",
		reward = 3,
		agent = { AgentRadius = 1.8, AgentHeight = 9.5, AgentCanJump = false },
		hold = hold,
		onHurt = onHurt, -- (a bullet may drive it back to its bed a while)
	}
	Game.Minions.define(KIND, def)
end

function Bigfoot.reset(difficulty)
	local mode = difficulty and difficulty.Mode
	tune = TUNE[mode] or TUNE.Medium
	def.damage = tune.bite
	spawned = false
	table.clear(brains)
end

-- Bring it out (once a round): to watch the first car come up the road, or to meet whoever
-- walks into its woods.
local function spawnIt(watch: boolean)
	spawned = true
	if not site then
		return
	end
	local m = Game.Minions.spawnOnce("N4Bigfoot", KIND, site.den)
	if m and watch then
		local b = brainOf(m)
		setPhase(m, b, "Watch", os.clock(), WATCH_TIME)
	end
end

function Bigfoot.tick()
	if spawned or not site or not Game then
		return
	end
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			if riding(p) then
				if flatDist(r.Position, site.watch) < SPAWN_RIDING then
					spawnIt(true)
					return
				end
			elseif flatDist(r.Position, site.den.Position) < SPAWN_FOOT then
				spawnIt(false)
				return
			end
		end
	end
end

-- Where the wreck is (world), for the HUD marker at the chained gate.
function Bigfoot.wreckPos(): Vector3?
	return site and site.wreck
end

-- Its bed (world): the middle of its woods (Night4/Attention keeps the pack out of them).
function Bigfoot.denPos(): Vector3?
	return site and site.den.Position
end

-- Do its woods still belong to it? (Not out yet, or out and alive.)
function Bigfoot.holds(): boolean
	if not site then
		return false
	end
	if not spawned then
		return true
	end
	for m in brains do
		if m.Parent and m:GetAttribute("MinionState") ~= "Dead" then
			return true
		end
	end
	return false
end

-- Debug ------------------------------------------------------------------------------------------------

function Bigfoot.describe(): string
	local lines = {}
	for m, b in brains do
		local root = m.PrimaryPart
		local pos = if root then root.Position - Kit.O else Vector3.zero
		local tp = targetOf(m)
		table.insert(
			lines,
			string.format(
				"%s at (%.0f, %.0f) %s phase=%s state=%s target=%s sight=%s stand-in=%s",
				m.Name,
				pos.X,
				pos.Z,
				if root then string.format("%.0f from home", (root.Position - b.home).Magnitude) else "",
				b.phase,
				tostring(m:GetAttribute("MinionState")),
				if tp then tp.Name else "-",
				tostring(def.sight),
				tostring(m:GetAttribute("StandIn") == true)
			)
		)
	end
	if #lines == 0 then
		return "no bigfoot yet (spawned=" .. tostring(spawned) .. ", site=" .. tostring(site ~= nil) .. ")"
	end
	return table.concat(lines, "\n")
end

-- Stand `p` on the camp road beside the wreck, looking at it.
function Bigfoot.debugTp(p: Player): string
	if not site or not p.Character then
		return "no site"
	end
	local at = site.road + V3(0, 4, 0)
	p.Character:PivotTo(CFrame.lookAt(at, V3(site.wreck.X, at.Y, site.wreck.Z)))
	return "on the camp road by the wreck"
end

return Bigfoot
