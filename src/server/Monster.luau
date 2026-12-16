-- The monster's brain. A small state machine driven by sight and sound:
--   Inactive → Patrol ⇄ Investigate (heard something)
--                  ↘ Chase (saw you) → Kill (caught you)
--                  ↘ Search (lost you; checks your last known spot)
--   Hunt: after the phone call it storms straight to the phone, enraged.
--   Stunned: torn free of its grip, or shot enough (M.shot): it reels, then goes looking.
-- Lockers hide you completely unless it watched you climb in. It can't be hurt or killed, except
-- on a night whose profile says `killable` (Career): see Killable below.
-- With profile.pacing, an encounter's end buys the survivors involved a breather before the
-- pressure builds again (see Pacing below and Config.Monster.Pacing).
-- With profile.passive (Career's teacher; off everywhere else) all of that is only for whoever
-- has hurt it: till someone does it walks its rounds, after nobody (see the Profile's `passive`).
-- Walking (a straight run or a path's next waypoint) he goes round a parked car in the way
-- (server/Steer); fire on the ground he walks through (it doesn't catch him: Flame's patches are
-- the creatures'). Stuck with a fresh path, he steps aside and goes round the other way.
--
-- Every night supplies a monster *profile* (see docs/NIGHTS.md and server/Nights): its rig,
-- spawn, patrol points, voice lines and optional behaviour hooks. The state machine below is
-- shared; a night bends it with hooks and the public API at the bottom of this file.

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Clearance = require(script.Parent.Clearance)
local HpBar = require(script.Parent.HpBar)
local Regen = require(script.Parent.Regen)
local Steer = require(script.Parent.Steer)
local TeacherRig = require(script.Parent.TeacherRig)
local Dodge = require(script.Parent.Dodge) -- (the dodge roll: his grab closes on nothing)

local Monster = {}
-- A night's shelter (Career: the truck's back, a house): fn(playerPos, fromPos) -> true when the
-- player is somewhere he can't see into from where he is (canSee says no).
Monster.shelter = nil :: ((Vector3, Vector3) -> boolean)?
-- A night's say on who he lets be (Career: the police after them, Creatures.shunned; server/Minions
-- has the same hook for the creatures): fn(player) -> true while he doesn't see, hear or take them,
-- and loses whoever he was after. nil: nobody, as it was.
Monster.spared = nil :: ((Player) -> boolean)?
local function spared(player: Player): boolean
	local f = Monster.spared
	if not f then
		return false
	end
	local ok, yes = pcall(f, player)
	return ok and yes == true
end
-- A night's say on whose own noise he doesn't come to look at (Career: flying, out of his reach:
-- Creatures' Up in the air, 2026-12-15; server/Minions has the same hook): fn(player) -> true while
-- a noise they make where they are (ALOFT_NOISE studs: a pack's motor, a shot from up there) isn't
-- heard. What they set off somewhere else is, as ever. nil: every noise is heard, as it was.
Monster.aloft = nil :: ((Player) -> boolean)?
local ALOFT_NOISE = 12

local Game

export type Profile = {
	id: string?, -- which night's brain this is (night code checks it's still the one out)
	name: string?, -- shown in kill feed / results ("<NAME> WINS"); nil = nameless (every night now)
	namelessKillText: string?, -- kill feed verb with no name after it (default "was ripped apart")
	build: (cf: CFrame) -> Model, -- the rig; its PrimaryPart is a HumanoidRootPart, plus a Head
	spawn: Vector3,
	patrol: { Vector3 },
	outsidePatrol: { Vector3 }?, -- joins the patrol when MonsterRoamsOutside or enraged
	-- Far points (the woods' landmarks) it never wanders to at random, only drifts toward when
	-- a survivor is out near one: so going far afield isn't a safe zone (and it hears you there).
	driftPatrol: { Vector3 }?,
	lines: { [string]: { string } }?, -- Patrol/Investigate/Chase/Lost/Kill/Called (Config.MonsterLines)
	agent: { [string]: any }?, -- PathfindingService:CreatePath params
	attributes: { [string]: any }?, -- copied onto the model (CaughtTitle, CaughtText, VoicePitch...)
	killText: string?, -- feed: "<player> <killText> <name>!" (default "was ripped apart by")
	resultText: string?, -- results card line for its victims (default "Taken by <name>")
	sightRange: ((player: Player, range: number) -> number)?,
	-- Return true to skip the default behaviour this tick (t = os.clock()).
	tick: ((api: any, t: number) -> boolean?)?,
	-- Return true to swallow a noise.
	onHear: ((position: Vector3, radius: number, kind: string) -> boolean?)?,
	onKill: ((player: Player) -> ())?,
	onSpawn: ((model: Model) -> ())?,
	-- Mid-chase it keeps after you by ear once it loses sight (footsteps: see heardMoving), so
	-- breaking line of sight alone doesn't shake it; crouch, keep still, hide or get away.
	chaseByEar: boolean?,
	-- Caught, you get one last chance (server/Struggle): mash to break its grip in the open, hit
	-- the timed buttons when it drags you out of a hiding place.
	grabEscape: boolean?,
	-- Rounds in it add up to a stun, and a hit breaks its grip on a friend (M.shot,
	-- Config.Monster.Stun). false = on this night a shot only flinches it and draws it.
	gunStun: boolean?,
	-- A night's own states a shot may stun it out of too (the shared ones always can; any other
	-- custom state is scripted and plays out).
	stunStates: { [string]: boolean }?,
	-- The tension/breather rhythm (Config.Monster.Pacing): true for the defaults, or a table
	-- overriding some of them. nil = the old steady pressure (rounds drift toward you 45% of the time).
	pacing: (boolean | { [string]: any })?,
	-- More monsters on the same night, each with its own brain (spawned alongside this one).
	companions: { Profile }?,
	-- Killable (Career only; nil everywhere else: it can't be hurt). `health` in minion damage: a
	-- gun hit does its Config.Guns Damage (HeadDamage on the head), the bat 1, other blows what
	-- their caller says (Monster.damage), fire `burn` a second while he's alight (default 0.8).
	-- Down and stun still happen as on any night. At 0: State "Dead", TeacherRig's collapse with no
	-- rise, and the body lies there until the night's next Monster.spawn. onDeath(model, by) after.
	-- `regen` (true, or { after, rate }: server/Regen): let be a while it heals back up to `health`,
	-- only while it's up (not stunned, down or dead).
	killable: { health: number, burn: number?, regen: (boolean | { [string]: number })? }?,
	onDeath: ((model: Model, by: Player?) -> ())?,
	-- Passive (Career's teacher since 2026-12-13; nil or false everywhere else: it hunts as above).
	-- true, or { forget = seconds }: it's after nobody until someone hurts it. Till then it walks its
	-- rounds and that's all: it makes nobody out, catches nobody who stands in its way and comes to
	-- no noise or call (M.hear, M.hunt). Whoever hurts it (M.damage with a player, M.shot, M.burn; a
	-- bat that only draws it: startChase) is its foe from then: it sees, chases and catches them as
	-- ever, and hears again. A foe that's killed or gone it lets be at once; one it hasn't seen (or
	-- heard running: chaseByEar) or been hurt by in `forget` seconds (default 30; time it spends
	-- stunned or down isn't counted) it lets be too. With none left it's passive again, till the
	-- next blow. M.foes / M.provoke / M.calm are for a night's own code and its debug.
	passive: (boolean | { forget: number? })?,
	-- Its ground (N1: the walled schoolyard), which it never leaves. Points outside are dropped
	-- from its rounds, a noise or call from beyond brings it to the edge to look (only from
	-- within `hearOutside` studs of it), and a chase ends once you're `margin` studs outside.
	-- (`y`: the ground's height there, for a point pulled in from beyond: a sound up a hillside.)
	territory: {
		minX: number,
		maxX: number,
		minZ: number,
		maxZ: number,
		margin: number?,
		hearOutside: number?,
		y: number?,
	}?,
}

-- Only the HumanoidRootPart collides, so a slim agent is accurate; the full-size costume
-- (radius 2.2 / height 10) finds no route through the school's doorways at all.
-- Verified in Studio: 1.3 / 7.5 reaches every room, the yard and the gate.
local DEFAULT_AGENT = {
	AgentRadius = 1.3,
	AgentHeight = 7.5,
	AgentCanJump = false,
	AgentCanClimb = false,
	WaypointSpacing = 5,
	-- (Career/CopsIndoor's labels on shut doors: a wall to him, as ever.)
	Costs = { CopDoor = math.huge, CopForce = math.huge },
}

local function now()
	return os.clock()
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Every monster brain alive this night, the night's main one first.
local instances: { any } = {}
-- Who just tore free: nothing can grab them again until then (os.clock).
local safeUntil: { [Player]: number } = {}
-- When each last got away from a grip (a won struggle or a friend's shot): caught again within
-- Config.Struggle.Cooldown of it, there's no struggle, it just kills.
local escapedAt: { [Player]: number } = {}

-- The shared "MonsterState" (GameState attribute) is the most alarming of them all.
local STATE_RANK = { Kill = 7, Stunned = 6, Chase = 5, Hunt = 4, Search = 3, Investigate = 2, Patrol = 1 }
local function publishGameState()
	local best, bestRank = "Inactive", 0
	for _, inst in instances do
		local s = inst.state()
		local r = STATE_RANK[s] or 0.5
		if s ~= "Inactive" and s ~= "Dead" and r > bestRank then
			best, bestRank = s, r
		end
	end
	Net.gameState():SetAttribute("MonsterState", best)
end

local function grabbable(player: Player): boolean
	return not player:GetAttribute("Hidden")
		and not player:GetAttribute("InCutscene")
		and not player:GetAttribute("Grabbed")
		and not player:GetAttribute("CareerCuffing") -- (Career: a cop's arresting them)
		and not spared(player) -- (the night says he lets them be)
		and now() >= (safeUntil[player] or 0)
end

-- The shared AI's own states. A night's custom ones (Rising, Frozen...) are scripted: a shot
-- doesn't knock it out of them (unless the profile's stunStates says so).
local SHARED_STATES = { Patrol = true, Investigate = true, Search = true, Chase = true, Hunt = true }

-- A profile's pacing settings (Config.Monster.Pacing, with its own overrides), or nil.
local function pacingFor(prof: Profile?): { [string]: any }?
	local p = prof and prof.pacing
	if p == true then
		return Config.Monster.Pacing
	elseif type(p) == "table" then
		local merged = table.clone(Config.Monster.Pacing)
		for k, v in p do
			merged[k] = v
		end
		return merged
	end
	return nil
end

-- How far `p` is from the line a→b, across the floor.
local function passDistance(a: Vector3, b: Vector3, p: Vector3): number
	local ab, ap = flat(b - a), flat(p - a)
	local len2 = ab:Dot(ab)
	local k = if len2 > 0.01 then math.clamp(ap:Dot(ab) / len2, 0, 1) else 0
	return (ap - ab * k).Magnitude
end

-- One monster: its own senses, path and state. A night can field several (profile.companions);
-- each runs this same brain independently.
local function create()
	local M = {}

	local model: Model? = nil
	local humanoid: Humanoid? = nil
	local root: BasePart? = nil
	local head: BasePart? = nil

	local state = "Inactive"
	local target: Player? = nil
	local goal: Vector3? = nil
	local lastKnown: Vector3? = nil
	local lastSeenAt = 0
	local _stateSince = 0 -- (kept for debugging: when the current state began)
	local lookUntil = 0
	local enraged = false
	local mode = Config.getDifficulty(Config.DefaultNight)
	local patrolPoints: { Vector3 } = {}

	local profile: Profile? = nil
	local seenHide: { [Player]: any } = {}
	-- Passive (profile.passive): who has hurt it, and when it last had each (os.clock: hurt by them,
	-- saw them, heard them run). Empty: it's after nobody. Not passive: always empty, never read.
	local foes: { [Player]: number } = {}

	local waypoints: { PathWaypoint } = {}
	local wpIndex = 0
	local computing = false
	local lastPathTime = 0
	local pathFailures = 0
	local lastPos = Vector3.zero
	local lastPosTime = 0
	local stuckCount = 0
	local lastVoice = 0
	local voiceDelay = 6
	local lastPressure = 0
	local pausedUntil = 0 -- cutscenes (M.pauseFor)

	-- Stunned: until when, and why ("Freed": someone mashed free; "Shot": a gun did it; "Down":
	-- shot to the ground, Config.Monster.Down).
	local stunnedUntil = 0
	local stunKind = "Freed"
	local staggerTo: Vector3? = nil -- knocked back toward here...
	local staggerUntil = 0 -- ...until then
	-- Shot (M.shot): the recent hits, the stun immunity, the grip-break cooldown, the flinch.
	local hits: { { t: number, w: number } } = {}
	local immuneUntil = 0
	local gripReadyAt = 0
	local hitchUntil = 0
	local lastHitch = 0
	local lastPain = 0
	local lastMark = 0 -- (the Flinch attribute: a few times a second at most, it replicates)
	local gripped: Player? = nil -- who it has hold of (the struggle's on)
	-- Shot down (Config.Monster.Down): the rounds toward it, and when it can be put down again.
	local downHits: { { t: number, w: number } } = {}
	local downImmuneUntil = 0
	-- On fire (M.burn, the flamethrower): slowed till then; when it last screamed about it; when
	-- the flames reached it lately (Burn.DownAfter seconds of them put it down).
	local burningUntil = 0
	local lastScream = -100
	local burnLicks: { number } = {}
	-- Killable (profile.killable): what's left of it (nil: it can't be hurt), its full health, who
	-- set it alight last, and the burn's last tick; when it was last hurt and healed (its regen).
	local health: number? = nil
	local fullHealth = 0
	local burnBy: Player? = nil
	local lastBurnAt = 0
	local hurtAt = 0
	local lastHealAt = 0

	-- Pacing (profile.pacing): when each survivor's breather ends (os.clock), when it woke, and
	-- the spots it finished checking lately.
	local pacing: { [string]: any }? = nil
	local pace: { [Player]: number } = {}
	local activatedAt = 0
	local checked: { { pos: Vector3, t: number } } = {}

	local path = PathfindingService:CreatePath(DEFAULT_AGENT)
	-- Getting round a parked car (server/Steer; fire's no reason for him to go round): the way
	-- round he last went (1 | -1) and what round, kept to only till steerUntil (stuck: a step aside,
	-- and round the other way); a sidestep under way.
	local steerOpts: { [string]: any } = { radius = DEFAULT_AGENT.AgentRadius }
	local steerSide: number? = nil
	local steerKey: any = nil
	local steerUntil = 0
	local sidestepTo: Vector3? = nil
	local sidestepUntil = 0

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.IgnoreWater = true

	-- Who it's after, so each client can tell "chasing me" from "chasing my friend".
	local function publishTarget()
		if model then
			model:SetAttribute("TargetId", if target then target.UserId else 0)
		end
	end

	local function setState(newState: string)
		if state == "Dead" then
			return -- (killed: it stays that way until the next spawn)
		end
		publishTarget()
		if state == newState then
			return
		end
		state = newState
		_stateSince = now()
		if model then
			model:SetAttribute("State", newState)
			if newState ~= "Stunned" and model:GetAttribute("Downed") then
				model:SetAttribute("Downed", nil) -- (whatever moved it on: it's up)
			end
		end
		publishGameState()
	end

	local function speedFor(s: string): number
		local bonus = if enraged then mode.MonsterEnragedBonus else 0
		if s == "Chase" or s == "Hunt" then
			return mode.MonsterChaseSpeed + bonus
		elseif s == "Investigate" or s == "Search" then
			return mode.MonsterPatrolSpeed * 1.3 + bonus * 0.5
		elseif s == "Patrol" then
			return mode.MonsterPatrolSpeed + bonus * 0.5
		end
		return 0
	end

	-- Voice -------------------------------------------------------------------------------------

	function M.say(category: string)
		local all = (profile and profile.lines) or Config.MonsterLines
		local lines = all[category]
		if not lines or #lines == 0 or not head or state == "Dead" then
			return
		end
		local text = lines[math.random(1, #lines)]
		lastVoice = now()
		voiceDelay = math.random(Config.Monster.VoiceCooldown[1], Config.Monster.VoiceCooldown[2])
		-- Heard only: no speech bubble or subtitle (text on screen broke the immersion).
		Net.Event:FireAllClients("MonsterVoice", text, head)
	end

	-- Senses -----------------------------------------------------------------------------------

	local function characterHead(player: Player): BasePart?
		local c = player.Character
		return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
	end

	local function sightRange(player: Player): number
		local r = mode.MonsterSightRange
		if player:GetAttribute("FlashlightOn") then
			r *= Config.Monster.FlashlightSightMult
		else
			r *= 0.55
		end
		if player:GetAttribute("Crouching") then
			r *= Config.Monster.CrouchSightMult
		end
		if profile and profile.sightRange then
			r = profile.sightRange(player, r)
		end
		if state == "Chase" and target == player then
			r *= 1.5
		end
		if player:GetAttribute("InBush") then
			r = math.min(r, Config.Monster.BushRevealDistance)
		end
		return r
	end

	-- Stealth: how fast (per second) a survivor in plain view fills its awareness meter.
	-- Close up it's near-instant; at the edge of its sight it takes ~3 s. A lit flashlight makes
	-- you obvious, darkness hides you, crouching helps more the farther away you are, and keeping
	-- still beats moving.
	local awareness: { [Player]: number } = {}
	local lastSenseAt = 0

	local function noticeRate(player: Player, dist: number): number
		local range = math.max(sightRange(player), 1)
		local f = math.clamp(dist / range, 0, 1)
		local seconds = 0.35 + 2.8 * f ^ 1.4
		if player:GetAttribute("FlashlightOn") then
			seconds *= 0.55
		else
			seconds *= 1.35
		end
		if player:GetAttribute("Crouching") then
			seconds *= 1 + 1.6 * f
		end
		local r = Game.Survivors.root(player)
		if r then
			local v = r.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			if speed < 1 then
				seconds *= 1.4
			elseif speed > Config.WalkSpeed + 2 then
				seconds *= 0.7
			end
		end
		if enraged then
			seconds *= 0.75
		end
		return 1 / seconds
	end

	-- Each survivor sees their own meter (player attribute "Seen", 0..1) as the HUD's eye.
	local function setAwareness(player: Player, a: number)
		awareness[player] = a
		-- Several monsters: the eye shows whichever has noticed you most.
		for _, other in instances do
			if other ~= M then
				a = math.max(a, other.awareness(player))
			end
		end
		local shown = math.floor(a * 10 + 0.5) / 10
		if player:GetAttribute("Seen") ~= shown then
			player:SetAttribute("Seen", shown)
		end
	end

	function M.awareness(player: Player): number
		return awareness[player] or 0
	end

	local function canSee(player: Player): boolean
		if
			not head
			or not root
			or not Game.Survivors.isAlive(player)
			or player:GetAttribute("Hidden")
			or player:GetAttribute("Grabbed")
			or player:GetAttribute("CareerCuffing") -- (Career: being arrested; he loses interest)
			or spared(player) -- (the night says he lets them be)
		then
			return false
		end
		local ph = characterHead(player)
		if not ph then
			return false
		end
		if Monster.shelter then
			local ok, inside = pcall(Monster.shelter, ph.Position, head.Position)
			if ok and inside then
				return false -- (in there and he isn't: not even up close through the wall)
			end
		end
		local offset = ph.Position - head.Position
		local dist = offset.Magnitude
		if dist < Config.Monster.CloseSenseDistance and not player:GetAttribute("InBush") then
			return true
		end
		if dist > sightRange(player) then
			return false
		end
		if not (state == "Chase" and target == player) then
			local look = flat(root.CFrame.LookVector).Unit
			local dir = flat(offset)
			if dir.Magnitude > 0.1 and look:Dot(dir.Unit) < math.cos(math.rad(Config.Monster.FieldOfView / 2)) then
				return false
			end
		end
		local hit = workspace:Raycast(head.Position, offset, rayParams)
		return hit == nil or hit.Instance:IsDescendantOf(player.Character :: Model)
	end

	-- Footsteps it can follow without seeing you: a sprint carries (Noise.Sprint), a walk a little,
	-- crouch-walking or keeping still nothing at all, and never from a bush or a hiding place.
	local function heardMoving(player: Player, r: BasePart): boolean
		if
			not root
			or player:GetAttribute("Hidden")
			or player:GetAttribute("InBush")
			or player:GetAttribute("CareerCuffing")
			or spared(player)
		then
			return false
		end
		local v = r.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local reach = 0
		if speed > Config.WalkSpeed + 2 then
			reach = math.min(Config.Noise.Sprint, Config.Monster.EarChaseReach)
		elseif speed > Config.CrouchSpeed + 1 then
			reach = Config.Noise.Walk * 1.6
		end
		reach *= Game.Survivors.stepNoise(player) -- (Career's soft soles)
		return reach > 0 and (r.Position - root.Position).Magnitude < reach * mode.MonsterHearingMult
	end

	local function clearLine(from: Vector3, to: Vector3): boolean
		local offset = to - from
		local hit = workspace:Raycast(from, offset, rayParams)
		if not hit then
			return true
		end
		local c = hit.Instance:FindFirstAncestorOfClass("Model")
		return c ~= nil and Players:GetPlayerFromCharacter(c) ~= nil
	end

	-- Pacing (profile.pacing, Config.Monster.Pacing) ----------------------------------------------
	-- A tension/breather rhythm. When an encounter ends, the survivors in it (and anyone with them)
	-- get a breather: its rounds keep to the far side of its ground and never drift their way.
	-- After it, the chance a round drifts toward them climbs back from DriftMin to DriftMax.
	-- It still hears, still sees and still answers a hunt: a lull, not blindness.

	local function resting(p: Player, t: number): boolean
		return pacing ~= nil and t < (pace[p] or 0)
	end

	-- How likely a round of its patrol heads toward survivor `p`.
	local function driftChance(p: Player, t: number): number
		local P = pacing
		if not P then
			return Config.Monster.Pacing.DriftMax
		end
		local ends = pace[p]
		if ends and t < ends then
			return 0
		end
		local from = ends or (if P.StartCalm then activatedAt else -math.huge)
		local k = math.clamp((t - from) / math.max(P.Ramp, 1), 0, 1)
		return P.DriftMin + (P.DriftMax - P.DriftMin) * k
	end

	-- An encounter's over: `who`, and every survivor within Group studs of `around`, get a breather.
	local function rest(who: { Player }, around: Vector3?)
		local P = pacing
		if not P then
			return
		end
		local t = now()
		local list: { [Player]: boolean } = {}
		for _, p in who do
			list[p] = true
		end
		if around then
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r and (r.Position - around).Magnitude < P.Group then
					list[p] = true
				end
			end
		end
		local b = P.Breather
		for p in list do
			pace[p] = math.max(pace[p] or 0, t + b[1] + math.random() * (b[2] - b[1]))
		end
	end

	-- It finished checking `at`: a quiet noise from there soon after doesn't bring it straight back.
	local function remember(at: Vector3)
		local P = pacing
		if not P then
			return
		end
		local t = now()
		for i = #checked, 1, -1 do
			if t - checked[i].t > P.RecheckTime then
				table.remove(checked, i)
			end
		end
		table.insert(checked, { pos = at, t = t })
	end

	local function recentlyChecked(at: Vector3): boolean
		local P = pacing
		if not P then
			return false
		end
		local t = now()
		for _, c in checked do
			if t - c.t < P.RecheckTime and (c.pos - at).Magnitude < P.RecheckRadius then
				return true
			end
		end
		return false
	end

	-- Movement ----------------------------------------------------------------------------------

	local function computePath(dest: Vector3)
		if computing or not root then
			return
		end
		computing = true
		lastPathTime = now()
		local from = root.Position
		task.spawn(function()
			local ok = pcall(function()
				path:ComputeAsync(from, dest)
			end)
			if ok and path.Status == Enum.PathStatus.Success then
				waypoints = path:GetWaypoints()
				wpIndex = math.min(2, #waypoints)
				pathFailures = 0
			else
				waypoints = {}
				wpIndex = 0
				pathFailures += 1
			end
			computing = false
		end)
	end

	-- Its territory (profile.territory): how far outside it a point is (0 inside), and the
	-- nearest point inside (just in from the wall).
	local function outsideBy(p: Vector3): number
		local tz = profile and profile.territory
		if not tz then
			return 0
		end
		local dx = math.max(tz.minX - p.X, 0, p.X - tz.maxX)
		local dz = math.max(tz.minZ - p.Z, 0, p.Z - tz.maxZ)
		return math.sqrt(dx * dx + dz * dz)
	end
	local function intoTerritory(p: Vector3): Vector3
		local tz = profile and profile.territory
		if not tz or outsideBy(p) == 0 then
			return p
		end
		return Vector3.new(
			math.clamp(p.X, tz.minX + 6, tz.maxX - 6),
			tz.y or p.Y,
			math.clamp(p.Z, tz.minZ + 6, tz.maxZ - 6)
		)
	end
	local function territoryMargin(): number
		local tz = profile and profile.territory
		return if tz then tz.margin or 10 else math.huge
	end
	local function within(points: { Vector3 }): { Vector3 }
		if not (profile and profile.territory) then
			return points
		end
		local kept = {}
		for _, p in points do
			if outsideBy(p) == 0 then
				table.insert(kept, p)
			end
		end
		return kept
	end

	local function setGoal(dest: Vector3?, force: boolean?)
		if not dest then
			goal = nil
			waypoints = {}
			return
		end
		dest = intoTerritory(dest)
		local changed = goal == nil or (goal - dest).Magnitude > 3
		goal = dest
		if force or changed then
			computePath(dest)
		end
	end

	local function arrived(radius: number?): boolean
		if not goal or not root then
			return true
		end
		return flat(root.Position - goal).Magnitude < (radius or 4)
	end

	-- Walk toward `to`, round a parked car in the way (`after`: whoever he's after, when that's
	-- who `to` is: one up on a car he goes straight at). A sidestep under way comes first.
	local function walk(to: Vector3, after: Vector3?)
		if not humanoid or not root then
			return
		end
		local t = now()
		if sidestepTo and t < sidestepUntil and flat(sidestepTo - root.Position).Magnitude > 1 then
			humanoid:MoveTo(sidestepTo)
			return
		end
		sidestepTo = nil
		steerOpts.foot = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight
		steerOpts.goal = after
		steerOpts.side = steerSide
		steerOpts.key = steerKey
		steerOpts.force = t < steerUntil
		local leg, _, side, key = Steer.around(root.Position, to, steerOpts)
		if key ~= nil and side then
			steerSide, steerKey = side, key
		end
		humanoid:MoveTo(leg)
	end

	local function followPath()
		if not humanoid or not root or not goal then
			return
		end
		-- (A waypoint in a parked car the path didn't know of: the next.)
		while wpIndex >= 1 and wpIndex < #waypoints and Steer.blocked(waypoints[wpIndex].Position, steerOpts) do
			wpIndex += 1
		end
		if wpIndex >= 1 and wpIndex <= #waypoints then
			local wp = waypoints[wpIndex]
			if flat(root.Position - wp.Position).Magnitude < 2.6 then
				wpIndex += 1
				if wpIndex <= #waypoints then
					walk(waypoints[wpIndex].Position)
				end
			else
				walk(wp.Position)
			end
		elseif not computing then
			if pathFailures > 0 and clearLine(root.Position, goal) then
				walk(goal)
			elseif now() - lastPathTime > 1 then
				computePath(goal)
			end
		end
	end

	local function patrolCandidates(): { Vector3 }
		local outside = profile and profile.outsidePatrol
		if outside and (mode.MonsterRoamsOutside or enraged) then
			local all = table.clone(patrolPoints)
			for _, p in within(outside) do
				table.insert(all, p)
			end
			return all
		end
		return patrolPoints
	end

	-- Another monster is already there (or headed there): two of them roaming as a pair would
	-- leave half the map empty and make the full half hopeless.
	-- Patrol points it found no way to (behind the chained gate, out in the far woods), skipped
	-- for a while instead of standing there waiting for the stuck check to teleport it.
	local unreachable: { [string]: number } = {}
	local function pointKey(pt: Vector3): string
		return string.format("%d,%d", math.floor(pt.X + 0.5), math.floor(pt.Z + 0.5))
	end

	local function crowded(pt: Vector3): boolean
		if (unreachable[pointKey(pt)] or 0) > now() then
			return true
		end
		for _, other in instances do
			if other ~= M then
				local _, _, r = other.parts()
				local g = other.goal()
				if (r and (r.Position - pt).Magnitude < 40) or (g and (g - pt).Magnitude < 30) then
					return true
				end
			end
		end
		return false
	end

	-- Its rounds plus the far landmarks it may drift to (profile.driftPatrol).
	local function driftCandidates(points: { Vector3 }): { Vector3 }
		local drift = profile and profile.driftPatrol
		if drift and #drift > 0 and (mode.MonsterRoamsOutside or enraged) then
			local near = table.clone(points)
			drift = within(drift)
			table.move(drift, 1, #drift, #near + 1, near)
			return near
		end
		return points
	end

	-- With pacing: drift toward someone who's had their breather (more likely the longer since),
	-- to somewhere near them rather than onto them; else, while anyone is on a breather, the far
	-- side of its ground from them. nil = a plain random round.
	local function pacedPick(points: { Vector3 }): Vector3?
		local P = pacing :: { [string]: any }
		local t = now()
		local restingAt: { Vector3 } = {}
		local pressed: { Player } = {}
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			if r then
				if resting(p, t) then
					table.insert(restingAt, r.Position)
				elseif not p:GetAttribute("Hidden") then
					-- (Not toward a hiding place: it can't know, and circling one is camping it.)
					table.insert(pressed, p)
				end
			end
		end
		local function clearOfResting(pt: Vector3): boolean
			for _, rp in restingAt do
				if (pt - rp).Magnitude < P.Group then
					return false
				end
			end
			return true
		end
		if #pressed > 0 then
			local p = pressed[math.random(1, #pressed)]
			local r = Game.Survivors.root(p)
			if r and math.random() < driftChance(p, t) then
				local ring: { Vector3 } = {}
				local best, bestD = nil, math.huge
				for _, pt in driftCandidates(points) do
					local d = (pt - r.Position).Magnitude
					if d > 12 and not crowded(pt) and clearOfResting(pt) then
						if d >= P.DriftNear[1] and d <= P.DriftNear[2] then
							table.insert(ring, pt)
						end
						if d < bestD then
							best, bestD = pt, d
						end
					end
				end
				if #ring > 0 then
					return ring[math.random(1, #ring)]
				elseif best then
					return best
				end
			end
		end
		if #restingAt == 0 then
			return nil
		end
		local from = if root then root.Position else nil
		local scored = {}
		for _, pt in points do
			if not crowded(pt) then
				local away, passes = math.huge, false
				for _, rp in restingAt do
					away = math.min(away, (pt - rp).Magnitude)
					passes = passes or (from ~= nil and passDistance(from, pt, rp) < P.PassBy)
				end
				table.insert(scored, { pt = pt, away = away, passes = passes })
			end
		end
		if #scored == 0 then
			return nil
		end
		table.sort(scored, function(a, b)
			return a.away > b.away
		end)
		-- One of the farthest few, preferring a way there that doesn't walk past them.
		local n = math.min(#scored, math.max(2, math.ceil(#scored * P.FarShare)))
		local clean = {}
		for i = 1, n do
			if not scored[i].passes then
				table.insert(clean, scored[i].pt)
			end
		end
		if #clean > 0 then
			return clean[math.random(1, #clean)]
		end
		return scored[math.random(1, n)].pt
	end

	local function pickPatrolPoint(): Vector3
		local points = patrolCandidates()
		if #points == 0 then
			-- (A night with no patrol for this phase: stay put rather than error.)
			return if root then root.Position else (profile and profile.spawn or Vector3.zero)
		end
		if pacing then
			local paced = pacedPick(points)
			if paced then
				return paced
			end
		else
			local alive = Game.Survivors.alivePlayers()
			-- Often drift toward where the survivors are, so it never feels idle.
			if #alive > 0 and math.random() < Config.Monster.Pacing.DriftMax then
				local p = alive[math.random(1, #alive)]
				local r = Game.Survivors.root(p)
				if r then
					local best, bestD = nil, math.huge
					for _, pt in driftCandidates(points) do
						local d = (pt - r.Position).Magnitude
						if d < bestD and d > 12 and not crowded(pt) then
							best, bestD = pt, d
						end
					end
					if best then
						return best
					end
				end
			end
		end
		local pick = points[math.random(1, #points)]
		for _ = 1, 6 do
			if not crowded(pick) then
				break
			end
			pick = points[math.random(1, #points)]
		end
		return pick
	end

	local function startPatrol()
		target = nil
		setState("Patrol")
		setGoal(pickPatrolPoint(), true)
	end

	local function investigate(position: Vector3)
		setState("Investigate")
		lookUntil = 0
		setGoal(position, true)
	end

	local function startChase(player: Player)
		local wasChasing = state == "Chase"
		target = player
		lastSeenAt = now()
		if profile and profile.passive then
			foes[player] = lastSeenAt -- (passive: whoever it's after is a foe; nothing else sets it on anyone)
		end
		setState("Chase")
		publishTarget()
		if not wasChasing and now() - lastVoice > 2.5 then
			M.say("Chase")
		end
	end

	-- Passive (profile.passive) -----------------------------------------------------------------------

	-- May it go for `p` (make them out, chase, catch)? Anyone, unless it's passive: then only a foe.
	local function fair(p: Player): boolean
		return not (profile and profile.passive) or foes[p] ~= nil
	end

	-- `p` hurt it: passive, they're its foe from now (or still: it has them fresh again).
	local function provoke(p: Player?)
		if p and profile and profile.passive and state ~= "Dead" and Game.Survivors.isAlive(p) then
			foes[p] = now()
		end
	end

	-- It lets `p` be: no foe any more. After them, it goes back to its rounds (as when whoever it's
	-- chasing dies); looking for them, that plays out, after nobody.
	local function letBe(p: Player)
		foes[p] = nil
		if target == p then
			if state == "Chase" then
				rest({ p }, lastKnown)
				startPatrol()
			else
				target = nil
				publishTarget()
			end
		end
	end

	-- Passive, every step: a foe that's dead or gone it lets be, and one it hasn't had in `forget`
	-- seconds (profile.passive.forget, default 30). Reeling or down it loses nobody: the time counts
	-- from when it's up.
	local function settle(t: number)
		local pv = profile and profile.passive
		if not pv then
			return
		end
		local forget = (type(pv) == "table" and tonumber(pv.forget)) or 30
		local held = state == "Stunned"
		for p, at in foes do
			local gone = not p.Parent or not Game.Survivors.isAlive(p)
			if gone or (not held and t - at > forget) then
				letBe(p)
			elseif held then
				foes[p] = t
			end
		end
	end

	local teleportAwayFromPlayers: () -> () -- (defined below, with the path following)

	-- The end of a catch: the death card, the body, the kill feed.
	local function finish(player: Player)
		local prof = profile
		local vr = Game.Survivors.root(player)
		rest({ player }, if vr then vr.Position else nil) -- (whoever saw it happen gets a moment)
		foes[player] = nil -- (passive: that's the end of it with them, a life to spare or not)
		player:SetAttribute("Status", "Dead")
		player:SetAttribute(
			"DeathCause",
			(prof and prof.resultText) or (if prof and prof.name then "Taken by " .. prof.name else "Ripped apart")
		)
		player:SetAttribute("Attacked", true) -- (Round: with a life to spare, you come to where you fell)
		if model then
			model:SetAttribute("KillPhase", "Attack")
		end
		Net.Event:FireClient(player, "Caught", head)
		M.say("Kill")
		if prof and prof.onKill then
			task.spawn(prof.onKill, player)
		end
		task.delay(1.35, function()
			Game.Survivors.ripApart(player, if root then root.Position else nil)
			Game.Round.onPlayerDied(player)
			local name = prof and prof.name
			local line = if name
				then ((prof and prof.killText) or "was ripped apart by") .. " " .. name
				else (prof and prof.namelessKillText) or "was ripped apart"
			Net.Event:FireAllClients("Feed", player.DisplayName .. " " .. line .. "!")
		end)
		task.delay(2.8, function()
			if state == "Kill" then
				if model then
					model:SetAttribute("KillPhase", nil)
				end
				-- They had a life to spare (Round brings them round where they fell): it thinks it's
				-- done with them and goes, off to the far end of its ground.
				if Game.Round.isRespawning(player) then
					teleportAwayFromPlayers()
				end
				startPatrol()
			end
		end)
	end

	-- Reeling -------------------------------------------------------------------------------------

	-- How long a gun stun holds it: Config.Monster.Stun.Time (a night's MonsterStunTime instead)
	-- × the mode's MonsterStunMult (Easy 1.25, Medium 1, Hard 0.75).
	local function stunLength(): number
		return (mode.MonsterStunTime or Config.Monster.Stun.Time) * (mode.MonsterStunMult or 1)
	end

	-- A deep, pained sound from it, at its head. (A full-auto burst is one groan, not nine.)
	local function pain(big: boolean)
		local t = now()
		if not head or (not big and t - lastPain < 0.8) then
			return
		end
		lastPain = t
		if big then
			Net.Event:FireAllClients(
				"Sfx",
				"MonsterGrowl",
				head,
				{ PlaybackSpeed = 0.7, Volume = 1.3, RollOffMaxDistance = 220 }
			)
		else
			Net.Event:FireAllClients(
				"Sfx",
				"MonsterBreath",
				head,
				{ PlaybackSpeed = 0.55, Volume = 1.5, RollOffMaxDistance = 160 }
			)
		end
	end

	-- The way a blow from `from` knocks it (flat, unit; straight back when there's no `from`).
	local function knockedFrom(from: Vector3?): Vector3
		if not root then
			return Vector3.new(0, 0, 1)
		end
		local away = if from then flat(root.Position - from) else Vector3.zero
		if away.Magnitude < 0.1 then
			away = -flat(root.CFrame.LookVector)
		end
		return if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	end

	-- It reels for `seconds`: a stumble back from the blow (step), and the model's Reel / ReelFor /
	-- HitDir attributes for the body's sway (TeacherRig's gait, client MonsterFX's lean).
	local function reel(from: Vector3?, seconds: number)
		if not model or not root then
			return
		end
		local S = Config.Monster.Stun
		local away = knockedFrom(from)
		staggerTo = root.Position + away * S.StaggerDistance
		staggerUntil = now() + S.StaggerTime
		model:SetAttribute("HitDir", away)
		model:SetAttribute("ReelFor", seconds)
		model:SetAttribute("Reel", workspace:GetServerTimeNow())
	end

	-- Dazed: whatever it had half-noticed, it has to make out again.
	local function daze()
		local cap = Config.Monster.Stun.DazedAwareness
		for p, a in awareness do
			if a > cap and p.Parent then
				setAwareness(p, cap)
			end
		end
	end

	-- Shot down (M.shot): it reels back from the blow, dazed, and loses track of everyone. Once
	-- it's up it goes to look where the shot came from. `seconds`: a debug override. `kind` "Down":
	-- it falls instead (TeacherRig's collapse, the model's Downed attribute) and lies there.
	local function stun(shooter: Player?, from: Vector3?, seconds: number?, kind: string?)
		if not model or not root or not humanoid then
			return
		end
		local S = Config.Monster.Stun
		local t = now()
		local length = seconds or stunLength()
		local was = target
		stunnedUntil = t + length
		immuneUntil = stunnedUntil + S.Immunity
		table.clear(hits)
		hitchUntil = 0
		stunKind = kind or "Shot"
		local sr = shooter and Game.Survivors.root(shooter)
		lastKnown = if sr then sr.Position elseif from then from else lastKnown
		target = nil
		-- (Whoever it was about to drag out of a hiding place gets their chance.)
		table.clear(seenHide)
		daze()
		setGoal(nil)
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
		if kind == "Down" then
			local D = Config.Monster.Down
			staggerTo = nil
			downImmuneUntil = stunnedUntil + D.RiseTime + D.Immunity
			table.clear(downHits)
			model:SetAttribute("HitDir", knockedFrom(from))
			model:SetAttribute("Downed", true)
		else
			reel(from, length)
		end
		setState("Stunned")
		pain(true)
		local who = {}
		for _, p in { shooter, was } do
			if p then
				table.insert(who, p)
			end
		end
		rest(who, root.Position)
	end

	-- They tore free: shoved a step away, it reels for a moment, then it's right back after them.
	-- `by`: a friend's shot broke its grip. Then it reels as long as a gun stun (unless it was
	-- stunned lately) and goes to look where the shot came from, not after the one it let go.
	local function breakFree(player: Player, by: Player?)
		local S = Config.Monster.Stun
		local t = now()
		local vr = Game.Survivors.root(player)
		gripped = nil
		local from: Vector3? = nil
		if vr then
			vr.Anchored = false
			local away = if root then flat(vr.Position - root.Position) else Vector3.zero
			away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
			vr.AssemblyLinearVelocity = away * 34 + Vector3.new(0, 9, 0)
			lastKnown = vr.Position
			from = vr.Position
		end
		if model then
			model:SetAttribute("KillPhase", nil)
		end
		local length = Config.Struggle.StunTime
		if by then
			length = if t >= immuneUntil then stunLength() else Config.Struggle.StunTime
			immuneUntil = math.max(immuneUntil, t + length + S.Immunity)
			gripReadyAt = t + S.GripCooldown
			table.clear(hits)
			local br = Game.Survivors.root(by)
			if br then
				lastKnown = br.Position
				from = br.Position
			end
			stunKind = "Shot"
			target = nil
		else
			stunKind = "Freed"
			target = player
		end
		if by or pacing then
			daze()
		end
		lastSeenAt = t
		stunnedUntil = t + length
		-- (Nothing grabs them again until a moment after it's back up, however long it reels.)
		safeUntil[player] = t + math.max(Config.Struggle.Grace, length + 1.5)
		escapedAt[player] = t
		if humanoid and root then
			humanoid.WalkSpeed = 0
			humanoid:MoveTo(root.Position)
		end
		reel(from, length)
		setState("Stunned")
		if by then
			pain(true)
		end
		M.say("Escaped")
		rest({ player, by :: any }, if vr then vr.Position else nil)
	end

	-- Up again. Torn free by a mash, it's straight back after them (with pacing it goes where it
	-- saw them run, and has to make them out again); shot, it goes to look where that came from.
	local function endStun()
		staggerTo = nil
		local who = target
		local wr = who and Game.Survivors.root(who)
		local fled = who ~= nil and wr ~= nil and Game.Survivors.isAlive(who) and not who:GetAttribute("Hidden")
		if stunKind == "Freed" and not pacing and fled then
			startChase(who :: Player)
			return
		elseif stunKind == "Freed" and pacing and fled then
			lastKnown = (wr :: BasePart).Position
		end
		target = nil
		setState("Search")
		lookUntil = 0
		setGoal(lastKnown or (root :: BasePart).Position, true)
	end

	-- `how`: "Locker" when it dragged them out of a hiding place (the timed buttons), else a grab in
	-- the open (mash). A night without grabEscape just kills.
	local function kill(player: Player, how: string?)
		if
			player:GetAttribute("Status") ~= "Alive"
			or Dodge.refuse(player, "Grab") -- (mid dodge roll, server/Dodge)
			or player:GetAttribute("Grabbed")
			or not root
			or not humanoid
			or state == "Dead"
		then
			return
		end
		-- (Beside a wall his grab and strike play at the share of their reach that fits there:
		-- server/Clearance, TeacherRig.)
		if model then
			local body = Clearance.body(model)
			model:SetAttribute("BiteFit", if body then Clearance.lunge(root, body) else 1)
		end
		setState("Kill")
		target = nil
		setGoal(nil)
		humanoid:MoveTo(root.Position)
		humanoid.WalkSpeed = 0
		local vr = Game.Survivors.root(player)
		-- Out of any seat first: an anchored body belted into a car would pin the car with it.
		local vh = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local seat = vh and vh.SeatPart
		if seat then
			local weld = seat:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
			(vh :: Humanoid).Sit = false
		end
		if vr then
			vr.Anchored = true
			local p = vr.Position
			root.CFrame = CFrame.lookAt(root.Position, Vector3.new(p.X, root.Position.Y, p.Z))
			-- Face it: the struggle (and the death) happens looking it in the eye.
			local mp = root.Position
			vr.CFrame = CFrame.lookAt(p, Vector3.new(mp.X, p.Y, mp.Z))
		end
		-- (No second chance so soon after the last: caught again within Struggle.Cooldown, it's over.)
		local last = escapedAt[player]
		if not (profile and profile.grabEscape) or (last and now() - last < Config.Struggle.Cooldown) then
			finish(player)
			return
		end
		local me = model
		if me then
			me:SetAttribute("KillPhase", "Grab")
		end
		player:SetAttribute("Grabbed", true)
		gripped = player
		task.spawn(function()
			local escaped = Game.Struggle.run(player, how or "Mash", head)
			player:SetAttribute("Grabbed", nil)
			if gripped == player then
				gripped = nil
			end
			if model ~= me or state ~= "Kill" then
				-- (Despawned or the night ended mid-struggle, or a friend's shot already tore them
				-- free (M.shot → breakFree): just let go.)
				local r = Game.Survivors.root(player)
				if r and player:GetAttribute("Status") == "Alive" then
					r.Anchored = false
				end
				return
			end
			if escaped and Game.Survivors.isAlive(player) then
				breakFree(player)
			else
				finish(player)
			end
		end)
	end

	-- Killable (profile.killable: Career) ---------------------------------------------------------
	-- Every other night `health` is nil and none of this does anything: it can't be hurt.

	-- Killed: everything stops, State "Dead" (TeacherRig's collapse, with no rise: the model's Dead
	-- attribute), a deep groan as it goes down (no words), and whoever it had hold of drops free.
	-- It's out of everything (Monster.models / nearest leave it out) until the next spawn.
	local function die(by: Player?, from: Vector3?)
		if not model or not root or not humanoid or state == "Dead" then
			return
		end
		local victim = gripped
		gripped = nil
		local br = by and Game.Survivors.root(by)
		local dir = knockedFrom(from or (if br then br.Position else nil))
		setState("Dead")
		target = nil
		lastKnown = nil
		setGoal(nil)
		waypoints = {}
		stunnedUntil, staggerTo, burningUntil = 0, nil, 0
		table.clear(seenHide)
		humanoid.WalkSpeed = 0
		humanoid:MoveTo(root.Position)
		root.Anchored = false
		model:SetAttribute("KillPhase", nil)
		model:SetAttribute("HitDir", dir)
		model:SetAttribute("Health", 0)
		model:SetAttribute("Dead", true)
		model:SetAttribute("Downed", true) -- (the collapse; Dead keeps it down)
		for p in awareness do
			if p.Parent then
				setAwareness(p, 0)
			end
		end
		if Game.Minions and Game.Minions.removeTarget then
			Game.Minions.removeTarget(model)
		end
		if victim then
			Game.Struggle.release(victim) -- (the struggle ends; kill()'s task lets go of them)
		end
		local h = head
		if h then
			Net.Event:FireAllClients(
				"Sfx",
				"MonsterGrowl",
				h,
				{ PlaybackSpeed = 0.42, Volume = 1.7, RollOffMaxDistance = 300 }
			)
			task.delay(1.6, function()
				if h.Parent then
					Net.Event:FireAllClients(
						"Sfx",
						"MonsterBreath",
						h,
						{ PlaybackSpeed = 0.38, Volume = 1.6, RollOffMaxDistance = 160 }
					)
				end
			end)
		end
		local prof = profile
		if prof and prof.onDeath then
			task.spawn(prof.onDeath, model, by)
		end
	end

	-- Hurt it by `amount` (minion damage: a bat 1, an axe 2; Monster.damage). `kind` says what did it:
	-- "Gun" (M.shot's own), "Fire" (the burn, below), "Bat", "Axe", "Grenade"...; "Car" never hurts it
	-- (the car's thrown instead: server/Vehicles/FreeCar). A blow other than a round or the flames
	-- jerks it and draws it to whoever struck. Returns (it took it, that killed it).
	function M.damage(amount: number, by: Player?, kind: string?, from: Vector3?): (boolean, boolean)
		local h = health
		if
			not h
			or not model
			or not root
			or state == "Inactive"
			or state == "Dead"
			or kind == "Car"
			or not (amount > 0)
		then
			return false, false
		end
		local t = now()
		if t < pausedUntil or (Game.Round and Game.Round.phase ~= "Playing") then
			return false, false
		end
		provoke(by) -- (passive: whoever hurts it is its foe, whatever they did it with)
		h = math.max(0, h - amount)
		health = h
		hurtAt = t -- (its regen waits again from now)
		model:SetAttribute("Health", math.floor(h * 10 + 0.5) / 10)
		HpBar.set(model, h, fullHealth) -- (the bar over it: client HealthBars)
		if h <= 0 then
			die(by, from)
			return true, true
		end
		if kind ~= "Gun" and kind ~= "Fire" then
			local br = by and Game.Survivors.root(by)
			if t - lastMark >= 0.25 then
				lastMark = t
				model:SetAttribute("HitDir", knockedFrom(from or (if br then br.Position else nil)))
				model:SetAttribute("Flinch", workspace:GetServerTimeNow())
			end
			pain(false)
			if by and SHARED_STATES[state] and Game.Survivors.isAlive(by) then
				startChase(by)
			end
		end
		return true, false
	end

	-- Alight and killable: the flames hurt it (profile.killable.burn a second) for as long as it
	-- burns (M.burn's Burn.Time after the last of them), down or not.
	local function burnTick()
		local t = now()
		local dt = math.clamp(t - lastBurnAt, 0, 0.3)
		lastBurnAt = t
		local k = profile and profile.killable
		if k and health and t < burningUntil and dt > 0 then
			M.damage((k.burn or 0.8) * dt, burnBy, "Fire")
		end
	end

	-- Killable and let be a while (profile.killable.regen: Career): it heals back up to its full
	-- health (server/Regen). Only while it's up: stunned or down (a shot or the flames put it
	-- there) it stays as hurt as it was until it's on its feet, and dead stays dead.
	local function healTick()
		local t = now()
		local dt = math.clamp(t - lastHealAt, 0, 0.3)
		lastHealAt = t
		local k = profile and profile.killable
		local h = health
		if not k or not k.regen or not h or not model or state == "Dead" or state == "Stunned" then
			return
		end
		local healed = Regen.step(k.regen, h, fullHealth, hurtAt, t, dt)
		if healed ~= h then
			health = healed
			model:SetAttribute("Health", math.floor(healed * 10 + 0.5) / 10)
			HpBar.mend(model, healed, fullHealth)
		end
	end

	-- Hooks from other systems --------------------------------------------------------------------

	function M.onPlayerHid(player: Player, lockerInfo)
		if not head or state == "Inactive" or state == "Dead" then
			return
		end
		local r = Game.Survivors.root(player)
		if not r then
			return
		end
		local dist = (r.Position - head.Position).Magnitude
		-- (A night's monster can count other states as watching too: Night 3's demon stares.)
		local watchStates = profile and (profile :: any).watchStates
		local watching = target == player
			and (state == "Chase" or (watchStates ~= nil and watchStates[state] == true))
			and now() - lastSeenAt < 1.2
		-- An unseen hide forgets an older seen one, or it would drag you out of the old locker.
		seenHide[player] = if watching and dist < Config.Monster.CatchSeenHideDistance then lockerInfo else nil
	end

	function M.hear(position: Vector3, radius: number, kind: string)
		if not root or state == "Inactive" or state == "Kill" or state == "Stunned" or state == "Dead" then
			return
		end
		if kind == "Phone" then
			return
		end
		if profile and profile.passive and next(foes) == nil then
			return -- (passive, and after nobody: it comes to no noise)
		end
		if profile and profile.onHear and profile.onHear(position, radius, kind) then
			return
		end
		local effective = radius * mode.MonsterHearingMult
		if (position - root.Position).Magnitude > effective then
			return
		end
		-- Beyond its ground it only comes to the edge to look, and only for something close by.
		local tz = profile and profile.territory
		if tz and outsideBy(position) > (tz.hearOutside or 40) then
			return
		end
		if state == "Chase" or state == "Hunt" then
			return
		end
		-- (Pacing: it just looked there. A quiet sound from the same room isn't worth going back
		-- for yet: a locker door, a drawer, a footstep. Anything louder still is.)
		if pacing and effective < pacing.QuietNoise and recentlyChecked(position) then
			return
		end
		if
			state ~= "Investigate" or (goal and (position - root.Position).Magnitude < (goal - root.Position).Magnitude)
		then
			investigate(position)
			if now() - lastVoice > 3 and math.random() < 0.6 then
				M.say("Investigate")
			end
		end
	end

	-- `voice`: which line it says (default "Called": it heard the phone, the car...).
	function M.hunt(position: Vector3, voice: string?)
		if not root or state == "Dead" then
			return
		end
		if profile and profile.passive and next(foes) == nil then
			return -- (passive, and after nobody: it comes to no call either)
		end
		enraged = true
		target = nil
		setState("Hunt")
		setGoal(position, true)
		M.say(voice or "Called")
	end

	function M.setEnraged(on: boolean)
		enraged = on
	end

	function M.state(): string
		return state
	end

	function M.model(): Model?
		return model
	end

	-- Lifecycle ---------------------------------------------------------------------------------------

	function M.spawn(difficulty, prof: Profile?)
		M.despawn()
		mode = difficulty
		enraged = false
		seenHide = {}
		pausedUntil = 0 -- (a cutscene at the end of the last night mustn't hold this one still)
		profile = prof
		pacing = pacingFor(prof)
		-- (Every night passes a profile. With none there is no map of his own to read: he stands at
		-- this spot and has nowhere to patrol.)
		local spawnAt = if prof then prof.spawn else Vector3.new(0, 5, 40)
		patrolPoints = if prof then prof.patrol else {}
		local agent = table.clone(DEFAULT_AGENT)
		for k, v in (prof and prof.agent) or {} do
			agent[k] = v
		end
		path = PathfindingService:CreatePath(agent)
		steerOpts.radius = agent.AgentRadius or DEFAULT_AGENT.AgentRadius
		local cf = CFrame.new(spawnAt - Vector3.new(0, 4, 0)) * CFrame.Angles(0, math.pi, 0)
		local m = if prof and prof.build then prof.build(cf) else TeacherRig.build(cf)
		m:SetAttribute("IsMonster", true)
		m:SetAttribute("MonsterName", prof and prof.name)
		for k, v in (prof and prof.attributes) or {} do
			m:SetAttribute(k, v)
		end
		m.Parent = workspace
		model = m
		humanoid = m:FindFirstChildOfClass("Humanoid")
		root = m.PrimaryPart
		head = m:FindFirstChild("Head") :: BasePart?
		if root then
			pcall(function()
				(root :: BasePart):SetNetworkOwner(nil)
			end)
		end
		rayParams.FilterDescendantsInstances = { m }
		state = "Inactive"
		m:SetAttribute("State", "Inactive")
		publishGameState()
		-- Monsters walk through each other (only roots collide): two meeting in a corridor
		-- mustn't wedge.
		for _, other in instances do
			local _, _, r = other.parts()
			if other ~= M and r and root then
				local nc = Instance.new("NoCollisionConstraint")
				nc.Part0, nc.Part1 = root, r
				nc.Parent = root
			end
		end
		if humanoid then
			humanoid.WalkSpeed = 0
		end
		-- Killable (Career): its health, and a bat (anything by Minions' inFront / damage) hits it
		-- like a minion, through M.damage.
		local k = prof and prof.killable
		health = if k then math.max(1, tonumber(k.health) or 40) else nil
		fullHealth = health or 0
		burnBy, lastBurnAt = nil, 0
		hurtAt, lastHealAt = 0, 0
		if health then
			m:SetAttribute("Health", health)
			m:SetAttribute("MaxHealth", health)
			if Game.Minions and Game.Minions.addTarget then
				Game.Minions.addTarget(m, function(amount: number, by: Player?, opts: any, from: Vector3): boolean
					local src = if type(opts) == "table" and type(opts.source) == "string" then opts.source else "Bat"
					local _, died = M.damage(amount, by, src, from)
					return died
				end)
			end
		end
		if prof and prof.onSpawn then
			prof.onSpawn(m)
		end
	end

	function M.activate()
		if model and state == "Inactive" then
			activatedAt = now() -- (pacing: the pressure builds from here)
			startPatrol()
			M.say("Patrol")
		end
	end

	function M.despawn()
		if model then
			if Game.Minions and Game.Minions.removeTarget then
				Game.Minions.removeTarget(model)
			end
			model:Destroy()
		end
		health, burnBy = nil, nil
		for p in awareness do
			if p.Parent then
				p:SetAttribute("Seen", 0)
			end
		end
		table.clear(awareness)
		table.clear(foes)
		model, humanoid, root, head = nil, nil, nil, nil
		state = "Inactive"
		target = nil
		goal = nil
		waypoints = {}
		lastKnown = nil -- (or the next night's first search heads for where it last saw someone here)
		lookUntil = 0
		stunnedUntil = 0
		staggerTo = nil
		table.clear(hits)
		table.clear(downHits)
		downImmuneUntil = 0
		burningUntil = 0
		table.clear(burnLicks)
		immuneUntil, gripReadyAt, hitchUntil, lastHitch, lastMark = 0, 0, 0, 0, 0
		gripped = nil
		table.clear(pace)
		table.clear(checked)
		activatedAt = 0
		publishGameState()
	end

	function teleportAwayFromPlayers()
		if not model then
			return
		end
		local best, bestScore = nil, -1
		for _ = 1, if #patrolPoints > 0 then 10 else 0 do
			local p = patrolPoints[math.random(1, #patrolPoints)]
			local nearest = math.huge
			for _, pl in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(pl)
				if r then
					nearest = math.min(nearest, (r.Position - p).Magnitude)
				end
			end
			if nearest > bestScore then
				best, bestScore = p, nearest
			end
		end
		if best then
			model:PivotTo(CFrame.new(best + Vector3.new(0, 1.6, 0)))
			waypoints = {}
		end
	end

	local function step()
		if not model or not humanoid or not root or state == "Inactive" or state == "Dead" then
			return
		end
		if health then
			burnTick() -- (killable: the flames may finish it)
			healTick() -- (and let be a while, it heals: killable.regen)
		end
		if state == "Kill" or state == "Dead" then
			return
		end
		local t = now()
		settle(t) -- (passive: who it's still after)
		-- Held still for a cutscene, or the night's over (the results card is up): nobody gets
		-- caught after the end.
		if t < pausedUntil or (Game.Round and Game.Round.phase == "Results") then
			humanoid.WalkSpeed = 0
			return
		end
		-- Reeling (torn free of, or shot down): a stumble back from the blow, then dazed until
		-- it's up (endStun). Before the night's tick: its hooks wait until it's on its feet, so
		-- nothing a night scripts (a beam, a ward, a stare) cuts a stun short or moves it.
		if state == "Stunned" then
			if staggerTo and t < staggerUntil then
				local S = Config.Monster.Stun
				humanoid.WalkSpeed = S.StaggerDistance / math.max(S.StaggerTime, 0.1)
				humanoid:MoveTo(staggerTo)
			else
				if staggerTo then
					staggerTo = nil
					humanoid:MoveTo(root.Position)
				end
				humanoid.WalkSpeed = 0
			end
			if t >= stunnedUntil then
				if stunKind == "Down" then
					-- Up again (TeacherRig's rise): on its feet RiseTime later, then off to look.
					stunKind = "Shot"
					stunnedUntil = t + Config.Monster.Down.RiseTime
					model:SetAttribute("Downed", nil)
				else
					endStun()
				end
			end
			return
		end
		if profile and profile.tick and profile.tick(M, t) then
			return
		end

		-- Catch anyone within reach (not someone frozen for a cutscene it walks through, nor
		-- someone another monster's already got hold of or who just tore free; passive: only a foe).
		for _, p in Game.Survivors.alivePlayers() do
			if grabbable(p) and fair(p) then
				local r = Game.Survivors.root(p)
				-- Reach is measured across the floor (with some height either way): a tall body's
				-- root sits well above yours, and one that ends up on top of you still has you.
				local off = if r then r.Position - root.Position else nil
				-- (Never through a wall: server/Clearance.)
				if
					off
					and flat(off).Magnitude < Config.Monster.KillDistance
					and math.abs(off.Y) < 8
					and not Clearance.blocked(root.Position, (r :: BasePart).Position)
				then
					kill(p)
					return
				end
			end
		end

		-- Look for survivors. Being in view fills that survivor's awareness meter; it only gives
		-- chase once the meter is full (see noticeRate), and a half-full meter makes it come and look.
		local dt = math.clamp(t - lastSenseAt, 0, 0.3)
		lastSenseAt = t
		local seen: Player? = nil
		local seenDist = math.huge
		local glimpse: Player? = nil
		local glimpseA = 0
		for _, p in Game.Survivors.alivePlayers() do
			local r = Game.Survivors.root(p)
			local a = awareness[p] or 0
			-- (Passive: it only makes out a foe, and one in its sight is a foe still.)
			if r and fair(p) and canSee(p) then
				if foes[p] then
					foes[p] = t
				end
				local dist = (r.Position - root.Position).Magnitude
				if (state == "Chase" and p == target) or dist < Config.Monster.CloseSenseDistance then
					a = 1
				else
					a = math.min(1, a + noticeRate(p, dist) * dt)
				end
				if a >= 1 and outsideBy(r.Position) > territoryMargin() then
					-- Off its ground: it won't come after you, only to the edge, to stare.
					if a > glimpseA then
						glimpse, glimpseA = p, a
					end
				elseif a >= 1 then
					local d = if p == target then dist * 0.6 else dist -- prefer whoever it's already chasing
					if d < seenDist then
						seen, seenDist = p, d
					end
				elseif a > glimpseA then
					glimpse, glimpseA = p, a
				end
			else
				a = math.max(0, a - dt * 0.25)
			end
			setAwareness(p, a)
		end
		if seen and (state ~= "Hunt" or seenDist < 40) then
			startChase(seen)
		elseif glimpse and glimpseA > 0.45 and (state == "Patrol" or state == "Search") then
			-- "Did something just move?" It comes to look.
			local r = Game.Survivors.root(glimpse)
			if r then
				investigate(r.Position)
				if now() - lastVoice > 3 and math.random() < 0.5 then
					M.say("Investigate")
				end
			end
		end

		humanoid.WalkSpeed = speedFor(state)
		if t < hitchUntil then
			-- A round just hit it (M.shot): a hitch in its stride.
			humanoid.WalkSpeed *= Config.Monster.Stun.FlinchSlow
		end
		if t < burningUntil then
			humanoid.WalkSpeed *= Config.Monster.Burn.Slow -- (on fire: slower, never stopped)
		end

		if state == "Chase" and target then
			local tr = Game.Survivors.root(target)
			local locker = seenHide[target]
			if target:GetAttribute("Hidden") and locker then
				-- It watched you climb in. It knows.
				setGoal(locker.Exit.Position)
				followPath()
				if arrived(5) then
					seenHide[target] = nil
					local victim = target
					Game.Survivors.unhide(victim, true)
					local vr = Game.Survivors.root(victim)
					if vr then
						vr.Anchored = true
						victim.Character:PivotTo(locker.Exit)
					end
					kill(victim, "Locker")
					if state ~= "Kill" and vr and victim:GetAttribute("Status") == "Alive" then
						vr.Anchored = false -- (it couldn't take them after all: never leave them pinned)
					end
					return
				end
			elseif not Game.Survivors.isAlive(target) then
				rest({ target }, lastKnown)
				startPatrol()
			elseif tr and outsideBy(tr.Position) > territoryMargin() then
				-- You got off its ground. It stops at the edge and watches you go.
				rest({ target }, tr.Position)
				setState("Search")
				lookUntil = 0
				setGoal(tr.Position, true)
				if math.random() < 0.7 then
					M.say("Lost")
				end
			elseif tr and seen == target then
				lastKnown = tr.Position
				lastSeenAt = t
				if (tr.Position - root.Position).Magnitude < 35 and clearLine(root.Position, tr.Position) then
					goal = tr.Position
					waypoints = {}
					walk(tr.Position, tr.Position)
				else
					if t - lastPathTime > Config.Monster.RepathInterval then
						setGoal(tr.Position, true)
					end
					followPath()
				end
			elseif tr and profile and profile.chaseByEar and heardMoving(target, tr) then
				-- Out of sight, not out of earshot: it runs at the sound of you crashing through
				-- the dark (and can't lose you within 2 s of hearing you).
				lastKnown = tr.Position
				lastSeenAt = math.max(lastSeenAt, t - mode.MonsterLoseTime + 2)
				if foes[target] then
					foes[target] = t -- (passive: heard, it hasn't lost them)
				end
				if t - lastPathTime > Config.Monster.RepathInterval * 2 then
					setGoal(tr.Position, true)
				end
				followPath()
			elseif
				t - lastSeenAt > mode.MonsterLoseTime
				or target:GetAttribute("Hidden")
				or target:GetAttribute("CareerCuffing")
				or spared(target) -- (the night says he lets them be: at once, not after the lose time)
			then
				-- Lost you. (Pacing: you, and whoever's with you, get a breather.)
				rest({ target }, if tr then tr.Position else lastKnown)
				setState("Search")
				lookUntil = 0
				setGoal(lastKnown or root.Position, true)
				if math.random() < 0.7 then
					M.say("Lost")
				end
			else
				-- Keep running to where it last saw you.
				if lastKnown then
					setGoal(lastKnown)
				end
				followPath()
			end
		elseif state == "Hunt" then
			followPath()
			if arrived(6) or (#waypoints == 0 and pathFailures > 2 and not computing) then
				setState("Investigate")
				lookUntil = t + Config.Monster.InvestigateLookTime
			end
		elseif state == "Investigate" or state == "Search" then
			if arrived(5) or (#waypoints == 0 and pathFailures > 2) then
				if lookUntil == 0 then
					lookUntil = t + Config.Monster.InvestigateLookTime
				end
				-- Turn its head around slowly while it listens. (A keyframe-animated rig scans
				-- smoothly by itself: SmoothTurn, see TeacherRig.)
				if not model:GetAttribute("SmoothTurn") then
					root.CFrame *= CFrame.Angles(0, math.rad(9), 0)
				end
				if t > lookUntil then
					lookUntil = 0
					remember(goal or root.Position)
					startPatrol()
				end
			else
				followPath()
			end
		elseif state == "Patrol" then
			if arrived(5) then
				setGoal(pickPatrolPoint(), true)
			elseif
				goal
				and #waypoints == 0
				and pathFailures >= 2
				and not computing
				and not clearLine(root.Position, goal)
			then
				-- No way there: forget that point for a minute and go somewhere it can reach.
				unreachable[pointKey(goal)] = now() + 60
				pathFailures = 0
				setGoal(pickPatrolPoint(), true)
			else
				followPath()
			end
			-- When enraged it periodically "smells" the nearest survivor (with pacing, not one on a
			-- breather).
			if enraged and t - lastPressure > 14 then
				lastPressure = t
				local alive = Game.Survivors.alivePlayers()
				local best, bestD = nil, math.huge
				for _, p in alive do
					local r = Game.Survivors.root(p)
					if r and not p:GetAttribute("Hidden") and not resting(p, t) and fair(p) then
						local d = (r.Position - root.Position).Magnitude
						if d < bestD then
							best, bestD = r.Position, d
						end
					end
				end
				if best then
					investigate(best)
				end
			end
		end

		-- Voice lines when someone is close enough to hear.
		if t - lastVoice > voiceDelay then
			for _, p in Game.Survivors.alivePlayers() do
				local r = Game.Survivors.root(p)
				if r and (r.Position - root.Position).Magnitude < Config.Monster.VoiceRange then
					local cat = if state == "Chase"
						then "Chase"
						elseif state == "Investigate" then "Investigate"
						else "Patrol"
					M.say(cat)
					break
				end
			end
		end

		-- Stuck detection.
		if t - lastPosTime > 2 then
			local moved = (root.Position - lastPos).Magnitude
			lastPos = root.Position
			lastPosTime = t
			local wantsToMove = goal ~= nil and not arrived(5) and humanoid.WalkSpeed > 0
			if wantsToMove and moved < 1.5 then
				stuckCount += 1
				if goal then
					computePath(goal)
					if stuckCount == 2 or stuckCount == 3 then
						-- (Still stuck with a fresh path: a step aside, and round the other way a while.)
						local s
						sidestepTo, s = Steer.sidestep(root.Position, goal, -(steerSide or 1), rayParams)
						sidestepUntil = t + 1.2
						steerSide, steerUntil = s, t + 3
					end
				end
				if stuckCount >= 4 then
					stuckCount = 0
					teleportAwayFromPlayers()
					startPatrol()
				end
			else
				stuckCount = 0
			end
		end
	end

	-- Public API for night profiles' hooks --------------------------------------------------------
	-- (tick/onHear receive this module as `api`.)

	M.setState = setState
	M.setGoal = setGoal
	M.followPath = followPath
	M.arrived = arrived
	M.startPatrol = startPatrol
	M.investigate = investigate
	M.startChase = startChase
	M.kill = kill
	M.canSee = canSee
	M.clearLine = clearLine
	M.speedFor = speedFor
	M.setAwareness = setAwareness
	M.noticeRate = noticeRate
	M.teleportAway = function()
		teleportAwayFromPlayers()
	end
	M.step = step

	-- Shot ----------------------------------------------------------------------------------------
	-- A round hit it (server/Gun): `gun` is the Config.Guns entry, `part` what the ray hit, `from`
	-- where it was fired. It can't be hurt or killed. Returns what happened, for the shooter's line:
	--   "Downed"   enough hits in a while (Config.Monster.Down): it falls, and lies there a while
	--   "Down"     it's on the ground already
	--   "Stunned"  enough hits in a short while (Config.Monster.Stun): it reels back, dazed
	--   "Freed"    it had someone in its grip: they tear free, as from a won struggle
	--   "Flinch"   a hitch in its stride; the hits add up, and it comes for the shooter
	--   "Shrug"    the same flinch, but it can't be stunned now (just was, a night's scripted
	--              state, or the profile's gunStun = false)
	--   "Held"     its grip holds (the kill's past saving, or it was shot loose too lately)
	--   "Reeling"  it's down already
	--   "Killed"   killable (profile.killable) and that round finished it
	--   "None"     nothing (not out yet, a cutscene, the night's over, the shooter can't act, dead)
	-- opts.debug: skip the shooter's own checks (Studio: shoot it while it holds you).
	function M.shot(
		shooter: Player,
		gun: { [string]: any }?,
		part: BasePart?,
		from: Vector3?,
		opts: { [string]: any }?
	): string
		if not model or not root or not humanoid or state == "Inactive" or state == "Dead" then
			return "None"
		end
		local t = now()
		-- Never mid-cutscene (it's held still, or someone's watching one) nor after the end.
		if t < pausedUntil or (Game.Round and Game.Round.phase ~= "Playing") then
			return "None"
		end
		for _, p in Game.Survivors.alivePlayers() do
			if p:GetAttribute("InCutscene") then
				return "None"
			end
		end
		if
			not (opts and opts.debug)
			and (shooter:GetAttribute("Status") ~= "Alive" or shooter:GetAttribute("Grabbed"))
		then
			return "None"
		end
		provoke(shooter) -- (passive: a round in it, killable or not, and the shooter's its foe)
		-- Killable (profile.killable): the round hurts it too, its gun's minion damage (HeadDamage on
		-- the head), down or not. The rest (flinch, stun, Down) as on any night.
		if health and gun then
			local dmg = tonumber(if part and part.Name == "Head" then gun.HeadDamage else gun.Damage)
			if dmg and dmg > 0 then
				local _, died = M.damage(dmg, shooter, "Gun", from)
				if died then
					return "Killed"
				end
			end
		end
		local S = Config.Monster.Stun
		local canStun = not (profile and profile.gunStun == false)
		-- Every round that lands counts toward putting it down (reeling or not, immune to a stun
		-- or not): DOWN's Threshold within its Window. Not again for a while once it's up.
		local function downed(): boolean
			local D = Config.Monster.Down
			if not canStun or t < downImmuneUntil then
				return false
			end
			local w = (gun and tonumber(gun.StunHit)) or 1
			if part and part.Name == "Head" then
				w *= S.HeadMult
			end
			table.insert(downHits, { t = t, w = w })
			local sum = 0
			for i = #downHits, 1, -1 do
				if t - downHits[i].t > D.Window then
					table.remove(downHits, i)
				else
					sum += downHits[i].w
				end
			end
			if sum >= D.Threshold - 1e-6 then
				stun(shooter, from, D.Time, "Down")
				return true
			end
			return false
		end
		if state == "Stunned" then
			if stunKind == "Down" or model:GetAttribute("Downed") then
				return "Down"
			end
			if downed() then
				return "Downed"
			end
			pain(false)
			return "Reeling"
		end
		if state == "Kill" then
			local victim = gripped
			if
				canStun
				and victim
				and (victim ~= shooter or (opts and opts.debug))
				and t >= gripReadyAt
				and model:GetAttribute("KillPhase") == "Grab"
				and Game.Survivors.isAlive(victim)
				and Game.Struggle.release(victim)
			then
				breakFree(victim, shooter)
				return "Freed"
			end
			pain(false)
			return "Held"
		end
		-- The body jerks whatever it's doing (client MonsterFX; at most a few times a second).
		local away = knockedFrom(from)
		if t - lastMark >= 0.25 then
			lastMark = t
			model:SetAttribute("HitDir", away)
			model:SetAttribute("Flinch", workspace:GetServerTimeNow())
		end
		local stunnable = SHARED_STATES[state] or (profile and profile.stunStates and profile.stunStates[state])
		if not stunnable then
			pain(false)
			return "Shrug" -- (a night's scripted state: it plays out)
		end
		if downed() then
			return "Downed"
		end
		local immune = t < immuneUntil
		if canStun and not immune then
			-- The rounds add up (none count while it's immune).
			local w = (gun and tonumber(gun.StunHit)) or 1
			if part and part.Name == "Head" then
				w *= S.HeadMult
			end
			table.insert(hits, { t = t, w = w })
			local sum = 0
			for i = #hits, 1, -1 do
				if t - hits[i].t > S.Window then
					table.remove(hits, i)
				else
					sum += hits[i].w
				end
			end
			if sum >= S.Threshold - 1e-6 then
				stun(shooter, from)
				return "Stunned"
			end
		end
		pain(false)
		-- A hitch in its stride (not every round of a burst)...
		if t - lastHitch >= (if immune then S.FlinchGapImmune else S.FlinchGap) then
			lastHitch = t
			hitchUntil = t + S.FlinchTime
		end
		-- ...and now it knows who did it.
		if SHARED_STATES[state] and Game.Survivors.isAlive(shooter) then
			startChase(shooter)
		end
		return if canStun and not immune then "Flinch" else "Shrug"
	end

	-- Debug (GigglesDebug "monster stun"): stunned now as if `by` shot it, whatever the hits or
	-- the immunity. With someone in its grip, they tear free instead.
	function M.forceStun(by: Player?, seconds: number?): string
		if not model or not root or state == "Inactive" or state == "Dead" then
			return "None"
		end
		if state == "Kill" then
			local victim = gripped
			if victim and Game.Struggle.release(victim) then
				immuneUntil = 0
				breakFree(victim, by)
				return "Freed"
			end
			return "Held"
		end
		local br = by and Game.Survivors.root(by)
		immuneUntil = 0
		provoke(by) -- (passive: as if they'd shot it, so they're its foe)
		stun(by, if br then br.Position else nil, seconds)
		return "Stunned"
	end

	-- Caught by fire (server/Flame: napalm, a bolt, a bottle): it can't burn, but it's on fire for
	-- Config.Monster.Burn.Time after the last of it, slowed (Burn.Slow) and no less set on whoever
	-- did it. Catching light, it screams with the pain (a second or two; not again for ScreamGap).
	-- Kept in the flames (Burn.DownAfter seconds of them within DownWindow) it goes down for
	-- DownTime, like a gun's Down but shorter, sharing its Immunity: once up, fire only slows it
	-- for a while. Returns whether it took (nothing mid-kill or while it's down), and "Downed" when
	-- that put it down.
	function M.burn(by: Player?): (boolean, string?)
		if
			not model
			or not root
			or not humanoid
			or not head
			or state == "Inactive"
			or state == "Kill"
			or state == "Dead"
		then
			return false
		end
		local t = now()
		if t < pausedUntil or (Game.Round and Game.Round.phase ~= "Playing") or state == "Stunned" then
			return false
		end
		local B = Config.Monster.Burn
		burnBy = by or burnBy -- (killable: whose fire it is, while it burns)
		provoke(by) -- (passive: and its foe)
		-- (Each lick is one of server/Flame's, at most TeacherGap apart a burner.)
		table.insert(burnLicks, t)
		for i = #burnLicks, 1, -1 do
			if t - burnLicks[i] > B.DownWindow then
				table.remove(burnLicks, i)
			end
		end
		local need = math.ceil(B.DownAfter / Config.Flame.TeacherGap)
		if #burnLicks >= need and t >= downImmuneUntil and not (profile and profile.gunStun == false) then
			table.clear(burnLicks)
			burningUntil = t + B.Time
			local br = by and Game.Survivors.root(by)
			stun(by, if br then br.Position else nil, B.DownTime, "Down")
			return true, "Downed"
		end
		local fresh = t >= burningUntil
		burningUntil = t + B.Time
		if fresh and t - lastScream >= B.ScreamGap then
			lastScream = t
			Net.Event:FireAllClients("Sfx", "Scream", head, {
				PlaybackSpeed = 0.7,
				Volume = 1.5,
				RollOffMaxDistance = 260,
				PlaybackRegionsEnabled = true,
				PlaybackRegion = NumberRange.new(0, B.ScreamLength),
			})
			if t - lastMark >= 0.25 then
				lastMark = t
				model:SetAttribute("HitDir", -flat(root.CFrame.LookVector))
				model:SetAttribute("Flinch", workspace:GetServerTimeNow())
			end
		end
		if by and SHARED_STATES[state] and Game.Survivors.isAlive(by) and target ~= by then
			startChase(by)
		end
		return true
	end

	-- Debug (GigglesDebug "monster down"): shot to the ground now as if `by` did it (`seconds`:
	-- how long it lies there, default Config.Monster.Down.Time).
	function M.forceDown(by: Player?, seconds: number?): string
		if not model or not root or state == "Inactive" or state == "Kill" or state == "Dead" then
			return "None"
		end
		local br = by and Game.Survivors.root(by)
		downImmuneUntil = 0
		provoke(by) -- (passive: as if they'd shot it, so they're its foe)
		stun(by, if br then br.Position else nil, seconds or Config.Monster.Down.Time, "Down")
		return "Downed"
	end

	-- Debug (GigglesDebug "monster grab"): it steps up in front of `player` and grabs them.
	function M.debugGrab(player: Player): boolean
		local r = Game.Survivors.root(player)
		if not model or not root or state == "Inactive" or state == "Kill" or state == "Dead" or not r then
			return false
		end
		local look = flat(r.CFrame.LookVector)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.new(0, 0, -1)
		local at = r.Position + look * 3.5 - Vector3.new(0, 2.5, 0) -- (its pivot is its feet)
		model:PivotTo(CFrame.lookAt(at, at - look))
		waypoints = {}
		kill(player)
		return state == "Kill"
	end

	-- Debug (GigglesDebug "monster pacing"): the stun meter and every survivor's pacing.
	-- `what`: "rest" puts `player` on a breather now; "press" ends every breather and the ramp.
	function M.pacingReport(what: string?, player: Player?): { [string]: any }
		local t = now()
		if what == "rest" and player then
			if pacing then
				pace[player] = nil
				rest({ player }, nil)
			end
		elseif what == "press" then
			local P = pacing or Config.Monster.Pacing
			for _, p in Game.Survivors.alivePlayers() do
				pace[p] = t - P.Ramp - 1
			end
			activatedAt = t - P.Ramp - 1
		end
		local S = Config.Monster.Stun
		local meter = 0
		for _, h in hits do
			if t - h.t <= S.Window then
				meter += h.w
			end
		end
		local players = {}
		for _, p in Game.Survivors.alivePlayers() do
			players[p.Name] = {
				BreatherLeft = math.floor(math.max(0, (pace[p] or 0) - t) * 10) / 10,
				Drift = math.floor(driftChance(p, t) * 100 + 0.5) / 100,
				Hidden = p:GetAttribute("Hidden") == true,
			}
		end
		return {
			Pacing = pacing ~= nil,
			State = state,
			StunMeter = math.floor(meter * 100 + 0.5) / 100,
			StunThreshold = S.Threshold,
			StunTime = stunLength(),
			StunLeft = if state == "Stunned" then math.floor(math.max(0, stunnedUntil - t) * 10) / 10 else 0,
			ImmuneLeft = math.floor(math.max(0, immuneUntil - t) * 10) / 10,
			GripBreakIn = math.floor(math.max(0, gripReadyAt - t) * 10) / 10,
			BurnLicks = #burnLicks,
			DownImmuneLeft = math.floor(math.max(0, downImmuneUntil - t) * 10) / 10,
			Checked = #checked,
			Players = players,
		}
	end

	-- Hold perfectly still (cutscenes). Its state is kept; it resumes where it was.
	function M.pauseFor(seconds: number)
		pausedUntil = math.max(pausedUntil, now() + seconds)
	end

	-- Where it's headed right now (Studio debug / tests).
	function M.goal(): Vector3?
		return goal
	end

	function M.target(): Player?
		return target
	end

	function M.parts(): (Model?, Humanoid?, BasePart?, BasePart?)
		return model, humanoid, root, head
	end

	function M.mode()
		return mode
	end

	function M.profile(): Profile?
		return profile
	end

	function M.isEnraged(): boolean
		return enraged
	end

	-- Killable (profile.killable): what's left of it (nil when it can't be hurt), and whether it's dead.
	function M.health(): number?
		return health
	end

	function M.isDead(): boolean
		return state == "Dead"
	end

	-- Passive (profile.passive; a night's own code and its debug). M.foes(): who it's after, and
	-- the seconds each has left before it lets them be if it doesn't see them or get hurt by them
	-- again (empty: it's after nobody, or it isn't passive). M.provoke(player): they're its foe now,
	-- as if they'd hurt it, and from its own states it comes for them (false: it isn't passive, it
	-- isn't out, or they aren't alive). M.calm(player?): it lets them (nil: everyone) be, now.
	function M.foes(): { [Player]: number }
		local pv = profile and profile.passive
		local forget = (type(pv) == "table" and tonumber(pv.forget)) or 30
		local t = now()
		local out = {}
		for p, at in foes do
			out[p] = math.max(0, forget - (t - at))
		end
		return out
	end

	function M.provoke(player: Player): boolean
		if not model or state == "Inactive" then
			return false
		end
		provoke(player)
		if not foes[player] then
			return false
		end
		if SHARED_STATES[state] then
			startChase(player)
		end
		return true
	end

	function M.calm(player: Player?)
		for p in foes do
			if not player or p == player then
				letBe(p)
			end
		end
	end

	return M
end

-- The module: the night's main monster, plus any companions (Profile.companions) ---------------
-- Everything that asks about "the monster" (a night's objectives, the car, cutscenes) talks to the
-- main one. What every monster should hear or feel (noises, hides, pauses) goes to all of them.

local primary = create()
instances[1] = primary

local function others(): { any }
	return table.move(instances, 2, #instances, 1, {})
end

function Monster.spawn(difficulty, prof: Profile?)
	Monster.despawn()
	if prof and (prof :: any).none then
		return -- (a night with no monster: Career with Config.Teacher off. Nothing is built.)
	end
	primary.spawn(difficulty, prof)
	for _, companion in (prof and prof.companions) or {} do
		local inst = create()
		table.insert(instances, inst)
		inst.spawn(difficulty, companion)
	end
end

function Monster.despawn()
	for i = #instances, 2, -1 do
		instances[i].despawn()
		table.remove(instances, i)
	end
	primary.despawn()
	table.clear(safeUntil)
	table.clear(escapedAt)
end

function Monster.activate()
	for _, inst in instances do
		inst.activate()
	end
end

function Monster.hear(position: Vector3, radius: number, kind: string)
	for _, inst in instances do
		inst.hear(position, radius, kind)
	end
end

function Monster.onPlayerHid(player: Player, lockerInfo)
	for _, inst in instances do
		inst.onPlayerHid(player, lockerInfo)
	end
end

function Monster.pauseFor(seconds: number)
	for _, inst in instances do
		inst.pauseFor(seconds)
	end
end

function Monster.setEnraged(on: boolean)
	for _, inst in instances do
		inst.setEnraged(on)
	end
end

function Monster.setAwareness(player: Player, a: number)
	for _, inst in instances do
		inst.setAwareness(player, a)
	end
end

-- A big noise (the phone, the car): the main monster storms there; the others come to look.
function Monster.hunt(position: Vector3, voice: string?)
	primary.hunt(position, voice)
	for _, inst in others() do
		local s = inst.state()
		if s ~= "Inactive" and s ~= "Kill" and s ~= "Chase" and s ~= "Stunned" then
			inst.investigate(position)
		end
	end
end

-- Every monster brain (main first), for code that has to treat them all (doors, filters).
function Monster.all(): { any }
	return table.clone(instances)
end

-- (Not one that's been killed: Career's killable teacher lies where he fell, a body like any other.)
function Monster.models(): { Model }
	local out = {}
	for _, inst in instances do
		local m = inst.model()
		if m and inst.state() ~= "Dead" then
			table.insert(out, m)
		end
	end
	return out
end

-- The monster brain nearest to a spot (the bat: whichever one you just hit).
function Monster.nearest(position: Vector3): any?
	local best, bestD = nil, math.huge
	for _, inst in instances do
		local _, _, r = inst.parts()
		if r and inst.state() ~= "Dead" then
			local d = (r.Position - position).Magnitude
			if d < bestD then
				best, bestD = inst, d
			end
		end
	end
	return best
end

-- Killable (a profile's `killable`: Career) ---------------------------------------------------------
-- Monster.damage(model, amount, by?, kind?, from?) -> (took, died): hurt whichever monster `model`
-- is by `amount` minion damage. kind: "Axe" (2), "Grenade" (the blast's falloff), "Bat" (1, though
-- the bat gets there by itself through Minions.inFront / damage), "Debug"...; "Car" never hurts.
-- Guns and the flamethrower need nothing (Monster's shot and burn). On a night without `killable`
-- (Night 1) it does nothing and returns false, so callers needn't check.
function Monster.damage(model: Model, amount: number, by: Player?, kind: string?, from: Vector3?): (boolean, boolean)
	for _, inst in instances do
		if inst.model() == model then
			return inst.damage(amount, by, kind, from)
		end
	end
	return false, false
end

-- Can `model` (default: any monster out tonight) be hurt right now: killable and not dead yet?
function Monster.killable(model: Model?): boolean
	for _, inst in instances do
		local m = inst.model()
		if m and (model == nil or m == model) and inst.health() ~= nil and inst.state() ~= "Dead" then
			return true
		end
	end
	return false
end

-- What's left of `model` (default: the main monster), or nil when it can't be hurt.
function Monster.health(model: Model?): number?
	for _, inst in instances do
		if model == nil or inst.model() == model then
			return inst.health()
		end
	end
	return nil
end

-- The rest of the API is the main monster's.
for _, name in
	{
		"say",
		"awareness",
		"state",
		"model",
		"setState",
		"setGoal",
		"followPath",
		"arrived",
		"startPatrol",
		"investigate",
		"startChase",
		"kill",
		"canSee",
		"clearLine",
		"speedFor",
		"noticeRate",
		"teleportAway",
		"goal",
		"target",
		"parts",
		"mode",
		"profile",
		"isEnraged",
		"shot",
		"forceStun",
		"forceDown",
		"burn",
		"debugGrab",
		"pacingReport",
		"isDead",
		"foes",
		"provoke",
		"calm",
	}
do
	(Monster :: any)[name] = function(...)
		return primary[name](...)
	end
end

function Monster.init(game_)
	Game = game_
	Game.Noise.listen(function(position, radius, kind, source)
		local up = Monster.aloft
		if up and source then
			-- (Up in the air: he doesn't go and stand under their motor.)
			local ok, yes = pcall(up, source)
			local sr = if ok and yes == true then Game.Survivors.root(source) else nil
			if sr and (position - sr.Position).Magnitude < ALOFT_NOISE then
				return
			end
		end
		Monster.hear(position, radius, kind)
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			for _, inst in table.clone(instances) do
				local ok, err = pcall(inst.step)
				if not ok then
					warn("[Monster] step error:", err)
				end
				-- Walls (server/Clearance, as Minions' walkers): he stops short of one by his own
				-- reach, and steps off one he's too near.
				if Clearance.active() then
					local model, humanoid, root = inst.parts()
					if model and humanoid and root and model.Parent and humanoid.Health > 0 and not root.Anchored then
						local body = Clearance.body(model)
						if body then
							Clearance.govern(model, humanoid, root, body)
						end
					end
				end
			end
		end
	end)
end

return Monster
