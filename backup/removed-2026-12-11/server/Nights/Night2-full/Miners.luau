-- ModuleScript → Server.Nights.Night2.Miners
-- The lost miners: the No. 9 men who never came up out of Widow's Reach, gone feral and
-- half blind after so long in the dark (bodies: EnemyRig CaveCreep / CaveCreepPale, mixed).
-- Unlike the teacher they can be fought: seven bat hits (Game.Minions kind "LostMiner").
--
--   • Half blind. In the dark they only make you out close up (DARK_SIGHT), but a lit candle
--     or a flashlight that's on shows from far off (LIT_SIGHT): your light draws them, and
--     anyone standing in it.
--   • They listen. Left alone a miner stands dead still, head cocked, until it hears something:
--     wading, prying, the cart, running, a search, a door. Then it rushes the noise. Footsteps
--     carry a little way, crouching none; a noise from too far off only turns its head (they
--     don't wander off across the mine after every bang).
--   • Up close they can't abide a beam. A flashlight full in the face makes one flinch: it turns
--     its head away and stops dead. It can only take so much (GLARE_MAX) before it pushes
--     through the glare and comes on regardless (immune for a while).
--   • A fast lunge when they're nearly on you, and they're deadly in numbers.
-- Co-op: one keeps a beam in its eyes while the others club it. Alone: flash it, swap to the
-- bat, a few hits, flash it again; or pinch your candle out, crouch, and slip past in the dark.
--
-- Where (each one once per round): standing in the Black Pool's water; digging at the far side
-- of whichever tunnel caved in this round; at the chapel altar when its door is unlocked (an
-- event: 2-4 of them); and the lift-man, shut in the lift room (an event, behind its door).
--
-- They answer a shriek (Minions' answersShriek): when something small screams (a blindling, a
-- roost bursting) the two nearest that stand listening within ANSWER_RANGE (a wandering one:
-- ROAMER_ANSWER) come to look. One miner's own howl doesn't bring the rest.
-- Spotting you, one doesn't always come straight in (Tactics, by how far off you are): it may fall
-- back into the dark as if it's lost you, wait, and come up behind you slow and quiet (turn and
-- hold it in your sight or your beam and it's caught: it comes then and there, or it's gone), or
-- it may bolt off down the drift. A gunshot it lives through sends it bolting one time in five.
-- You can get away: out of its sight it loses you, stands a moment listening (LOST_LISTEN), and
-- for ESCAPE_GRACE seconds after (or while anything's after you) your running feet don't wake
-- the others (Miners.fleeing; the bats ask it too).
-- Their sounds (Minions' `warn` cues, from the body): the scuff of a boot on rock, a lamp
-- knocking, a pick dragged; one standing still and listening shifts now and then if you're in
-- earshot. Deep and slow, like their voices.
--
-- Wandering miners ("WanderingMiner", Miners.ROAMER): the same men, sent out of the dark by
-- Night2/Attention when the noise you make carries (see there). Night2/Attention leases one
-- (Miners.lease / drive / free) and walks it about; `hold` does the walking, and the moment it's
-- on someone Minions has it. Their leash is long: they've no post to go back to.
--
-- (Minions has no per-minion senses yet, so `hold`, which Minions calls first thing every tick,
-- also sets this kind's sight and speed for the miner whose turn it is.)

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local EnemyRig = require(script.Parent.Parent.Parent.EnemyRig)
local Beam = require(script.Parent.Beam)
local Props = require(script.Parent.Props)
local Tactics = require(script.Parent.Tactics)

local Miners = {}

Miners.KIND = "LostMiner"
Miners.ROAMER = "WanderingMiner"
Miners.SETTLE = "MinerSettle" -- (a noise kind: see `settle`)

local KIND = Miners.KIND
local ROAMER = Miners.ROAMER
local BODIES = { "CaveCreep", "CaveCreepPale" }
local O = Shared.Layout.Origin

local DARK_SIGHT = 10 -- studs: they make you out in the dark only this close...
local LIT_SIGHT = 36 -- ...or your light from this far
local SPEED = 14.5 -- a chase: quicker than a walk, slower than a run
local CHARGE = 23 -- rushing a noise (Minions walks to a noise at 0.6 x speed: ~14)
local LUNGE_SPEED = 26
local LUNGE_RANGE = 10
local LUNGE_TIME = 0.5
local LUNGE_GAP = 3.2
local HEARING = 0.85
local EAR_REACH = 70 -- a noise farther than this (straight line) turns its head, no more
local LISTEN_AFTER = 10 -- seconds of quiet before it goes back to standing still
local FLINCH_RANGE = 22
local FLINCH_COS = math.cos(math.rad(20))
local FLINCH_LINGER = 1.6 -- dazzled this long after the beam leaves its face
local GLARE_MAX = 4.5 -- seconds of flinching it can take before it pushes through
local IMMUNE = 5
local SIZE = Vector3.new(2.4, 6, 2.4) -- (spawn clearance)
local ANSWER_RANGE = 90 -- a shriek this close brings the two nearest listeners (Minions' answerRange;
-- inside their leash, so one that gets there doesn't turn straight round for home)...
local ROAMER_ANSWER = 140 -- ...a wandering one (no post) from farther
local ANSWER_MAX = 2
local LOST_LISTEN = 3 -- seconds it stands listening after losing whoever it was after
local ESCAPE_GRACE = 8 -- after one loses you: your running doesn't wake the others
local ROAMER_LEASH = 600 -- (a wandering one has no post: it doesn't break off a chase to go home)
local IDLE_TELL_EVERY = { 7, 14 } -- one standing still shifts (a scuff, a lamp) this often...
local IDLE_TELL_NEAR, IDLE_TELL_FAR = 18, 55 -- ...while someone's this far off (close: it's quiet)
local AGENT = { AgentRadius = 1.3, AgentHeight = 6, AgentCanJump = false }
-- Its move on spotting you (Tactics): in the dark it only makes you out close up, and close up
-- it mostly comes straight in; a light seen from down the drift, it's as likely to stalk.
local TACTICS = {
	weights = {
		close = { charge = 0.7, back = 0.12, flee = 0.18 },
		near = { charge = 0.5, back = 0.3, flee = 0.2 },
		far = { charge = 0.25, back = 0.5, flee = 0.25 },
	},
	closeAt = 9,
	nearAt = 20,
	shotFlee = 0.2,
	flee = { time = 7, dist = 34, speed = 17, forget = 22, gone = 70 },
	back = {
		breakDist = 20, -- falls back this far down the drift...
		breakTime = 3.5,
		breakSpeed = 15,
		wait = { 1.5, 4 }, -- ...stands this long in the dark...
		creepSpeed = 8, -- ...then comes after you, slow (quicker when you run: creepCatch)
		creepCatch = 13,
		strike = 5, -- this close: it strikes
		bump = 3.2, -- anyone walking right into it
		seenRange = 30, -- held in your sight (this close, this near the middle) seenTime seconds:
		seenCos = math.cos(math.rad(18)),
		seenTime = 0.8,
		seenCharge = 0.5, -- ...it charges, else it's gone
		maxTime = 30,
		near = 18, -- (out of time this close: it comes; farther, it's gone)
	},
}
-- Minions' cues (def.warn), and Miners.cue for Night2/Attention's sounds out in the dark.
local WARN = {
	range = 90,
	near = 12,
	volume = 0.85,
	pitch = 0.82,
	crackChance = 0.18,
	rustle = { "N2Clank", "MonsterStep" }, -- a lamp knocking, a boot shifting on rock
	step = { "MonsterStep" },
	brush = { "N2Scrape", "MonsterStep" }, -- a pick dragged behind it
	crack = { "N2Clank" },
	run = { "MonsterStep", "N2Rocks" },
}
local CUE_VOLUME = { rustle = 0.85, step = 0.9, brush = 1, crack = 1.3, run = 1.2 } -- (as Minions')

local AMBER = Color3.fromRGB(255, 196, 120)
local COLD = Color3.fromRGB(170, 200, 255)

export type Hooks = {
	notify: (Player?, string, Color3?) -> (),
	say: (string, number, Player?, string, Color3?) -> (),
	sfx: (string, Vector3, { [string]: any }?) -> (),
	live: () -> boolean,
}

-- Night2/Attention walking one somewhere: `goal` nil = Minions has it as usual.
type Lease = { goal: Vector3?, speed: number }
type Walk = { path: Path, points: { PathWaypoint }, i: number, nextAt: number, busy: boolean, goal: Vector3? }

type State = {
	lastT: number,
	flinchUntil: number,
	flinching: boolean,
	glare: number,
	immuneUntil: number,
	lastCry: number,
	lungeUntil: number,
	lungeReady: number,
	activeUntil: number,
	heardUntil: number,
	chased: boolean,
	chasing: Player?, -- who it's after (to tell when it loses them)
	lostAt: number,
	nextTell: number,
	walk: Walk?,
}

local Game
local hooks: Hooks
local states: { [Model]: State } = {}
local tactics: Tactics.Tactics
local leases: { [Model]: Lease } = {}
local escapedAt: { [Player]: number } = {}
local told: { [string]: boolean } = {}
local nextBody = 0
local rng = Random.new()

local function L(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else fallback
end

local function rand(range: { number }): number
	return range[1] + rng:NextNumber() * (range[2] - range[1])
end

-- Spots, local (x, z): where they stand when the round starts / an event lets them out.
local POOL = { Vector2.new(58, 129), Vector2.new(48, 120) } -- knee-deep, south-west of the island
local ALTAR = Vector2.new(167, 128)
local CHAPEL = { -- facing the altar, backs to the door (x 141)
	Vector2.new(161, 128),
	Vector2.new(163.5, 117.5),
	Vector2.new(157, 128),
	Vector2.new(163.5, 138.5),
}
local LIFT = { at = Vector2.new(243.5, -14.5), face = Vector3.new(-0.3, 0, -1) } -- at the dead levers

-- Placement ------------------------------------------------------------------------------------------

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = true

local OFFSETS = {
	Vector3.zero,
	Vector3.new(1.5, 0, 0),
	Vector3.new(-1.5, 0, 0),
	Vector3.new(0, 0, 1.5),
	Vector3.new(0, 0, -1.5),
	Vector3.new(2.5, 0, 2.5),
	Vector3.new(-2.5, 0, -2.5),
	Vector3.new(2.5, 0, -2.5),
	Vector3.new(-2.5, 0, 2.5),
	Vector3.new(4, 0, 0),
	Vector3.new(-4, 0, 0),
	Vector3.new(0, 0, 4),
	Vector3.new(0, 0, -4),
}

-- A floor point near `at` with room for something `size` big (nothing solid in the way).
function Miners.clearSpot(at: Vector3, size: Vector3): Vector3
	local filter: { Instance } = { workspace.Terrain }
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(filter, minions)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(filter, p.Character)
		end
	end
	overlap.FilterDescendantsInstances = filter
	for _, off in OFFSETS do
		local g = Props.floor(at + off, 4)
		if g then
			local box = CFrame.new(g + Vector3.new(0, size.Y / 2 + 0.3, 0))
			if #workspace:GetPartBoundsInBox(box, size, overlap) == 0 then
				return g
			end
		end
	end
	return Props.floor(at, 4) or at
end

-- Senses -------------------------------------------------------------------------------------------

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function targetRoot(model: Model): BasePart?
	local id = model:GetAttribute("TargetId")
	local p = if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
	return p and rootOf(p)
end

local function targetPlayer(model: Model): Player?
	local id = model:GetAttribute("TargetId")
	return if typeof(id) == "number" and id ~= 0 then Players:GetPlayerByUserId(id) else nil
end

-- Anyone carrying a light within `range` of pos.
local function litNear(pos: Vector3, range: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if Beam.exposed(p) and Beam.lit(p) then
			local r = rootOf(p)
			if r and (r.Position - pos).Magnitude < range then
				return true
			end
		end
	end
	return false
end

local function someoneNear(pos: Vector3, range: number): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if Beam.exposed(p) then
			local r = rootOf(p)
			if r and (r.Position - pos).Magnitude < range then
				return true
			end
		end
	end
	return false
end

-- The survivor with a flashlight beam full in this one's face, if any.
local function beamedBy(model: Model, root: BasePart): Player?
	local head = model:FindFirstChild("Head")
	local points = {
		if head and head:IsA("BasePart") then head.Position else root.Position + Vector3.new(0, 2.6, 0),
		root.Position + Vector3.new(0, 0.8, 0),
	}
	for _, p in Game.Survivors.alivePlayers() do
		if Beam.exposed(p) and Beam.torch(p) then
			local r = rootOf(p)
			if
				r
				and (r.Position - root.Position).Magnitude < FLINCH_RANGE
				and Beam.aimedAt(p, points, FLINCH_RANGE + 3, FLINCH_COS, { model })
			then
				return p
			end
		end
	end
	return nil
end

local function tellOnce(key: string, p: Player?, text: string, color: Color3?)
	if told[key] then
		return
	end
	told[key] = true
	hooks.notify(p, text, color)
end

-- The beam -------------------------------------------------------------------------------------------

local function startFlinch(model: Model, s: State, root: BasePart, by: Player?, t: number)
	s.flinching = true
	model:SetAttribute("Frozen", true)
	model:SetAttribute("Flinching", true)
	-- It wrenches its face away from the light and staggers back a step.
	local br = by and rootOf(by)
	local away =
		unit(flat(root.Position - (if br then br.Position else root.Position - root.CFrame.LookVector)), Vector3.zAxis)
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local turned = CFrame.Angles(0, side * math.rad(rng:NextNumber(35, 60)), 0):VectorToWorldSpace(away)
	root.CFrame = CFrame.lookAt(root.Position, root.Position + turned)
	root.AssemblyLinearVelocity = away * 9 + Vector3.new(0, 2, 0)
	if t - s.lastCry > 2.5 then
		s.lastCry = t
		hooks.sfx("N2MinerFlinch", root.Position, { Volume = 1, PlaybackSpeed = rng:NextNumber(0.85, 1.05) })
	end
	if by then
		local alone = #Game.Survivors.alivePlayers() <= 1
		tellOnce(
			"flinch" .. by.UserId,
			by,
			if alone
				then "It can't bear the beam up close. Flash it, bat it, flash it again."
				else "It can't bear the beam up close. Hold it in its eyes while a friend bats it.",
			COLD
		)
	end
end

local function endFlinch(model: Model, s: State, pushed: boolean, root: BasePart)
	s.flinching = false
	model:SetAttribute("Frozen", nil)
	model:SetAttribute("Flinching", nil)
	if pushed then
		-- It has had enough of the light: it comes on through it.
		hooks.sfx("N2MinerAlert", root.Position, { Volume = 1.1, PlaybackSpeed = 0.9 })
	end
end

-- Walking one for Night2/Attention ----------------------------------------------------------------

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
	for _, m in Game.Monster.models() do
		table.insert(list, m)
	end
	rayParams.FilterDescendantsInstances = list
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

-- Walk it to `goal`: straight when the way is clear, else along a path of its own.
local function walk(s: State, model: Model, goal: Vector3, speed: number, t: number)
	local root = model.PrimaryPart :: BasePart
	if speed <= 0 or (flat(goal - root.Position)).Magnitude < 1.5 then
		steer(model, root.Position, 0)
		return
	end
	refreshRays()
	local up = Vector3.new(0, 1.5, 0)
	if workspace:Raycast(root.Position, goal + up - root.Position, rayParams) == nil then
		steer(model, goal, speed)
		return
	end
	local w = s.walk
	if not w then
		w = { path = PathfindingService:CreatePath(AGENT), points = {}, i = 0, nextAt = 0, busy = false, goal = nil }
		s.walk = w
	end
	local wk = w :: Walk
	if not wk.busy and (not wk.goal or (wk.goal - goal).Magnitude > 4 or t >= wk.nextAt) then
		wk.goal = goal
		wk.nextAt = t + 1.5
		wk.busy = true
		local from = root.Position
		task.spawn(function()
			local ok = pcall(function()
				wk.path:ComputeAsync(from, goal)
			end)
			wk.busy = false
			if ok and wk.path.Status == Enum.PathStatus.Success then
				wk.points = wk.path:GetWaypoints()
				wk.i = math.min(2, #wk.points)
			else
				wk.points = {}
				wk.i = 0
			end
		end)
	end
	local wp = wk.points[wk.i]
	if wp and (flat(wp.Position) - flat(root.Position)).Magnitude < 2 then
		wk.i += 1
		wp = wk.points[wk.i]
	end
	steer(model, if wp then wp.Position else goal, speed)
end

-- A cue sound (its `warn` lists, as Minions plays them): from a point, or from a part (it moves
-- with it). `volume` scales it; `maxDistance` is its roll-off.
function Miners.cue(where: Vector3 | BasePart, kind: string, volume: number?, maxDistance: number?)
	local list = (WARN :: any)[kind] or WARN.rustle
	Net.Event:FireAllClients("Sfx", list[rng:NextInteger(1, #list)], where, {
		Volume = (CUE_VOLUME[kind] or 0.9) * WARN.volume * (volume or 1),
		PlaybackSpeed = WARN.pitch * rng:NextNumber(0.92, 1.06),
		RollOffMode = Enum.RollOffMode.InverseTapered,
		RollOffMinDistance = WARN.near,
		RollOffMaxDistance = maxDistance or (WARN.range + 15),
	})
end

-- Standing listening, with someone in earshot (not close: then it's dead still): now and then
-- it shifts, a boot on the rock or its lamp knocking.
local function idleTell(s: State, root: BasePart, t: number)
	if t < s.nextTell then
		return
	end
	local near = math.huge
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			near = math.min(near, (r.Position - root.Position).Magnitude)
		end
	end
	if near > IDLE_TELL_NEAR and near < IDLE_TELL_FAR then
		Miners.cue(root, "rustle", 0.75)
		s.nextTell = t + rand(IDLE_TELL_EVERY)
	else
		s.nextTell = t + 2
	end
end

-- Minions' hold (every tick, before it looks for anyone): true = stands still this tick.
local DEFS: { [string]: { [string]: any } } = {}
local DEF: { [string]: any }
local function hold(model: Model, t: number): boolean
	local s = states[model]
	local root = model.PrimaryPart
	if not s or not root then
		return false
	end
	local dt = math.clamp(t - s.lastT, 0, 0.2)
	s.lastT = t
	local D = DEFS[model:GetAttribute("Minion") :: any] or DEF
	local state = model:GetAttribute("MinionState")

	-- 0. Whom it's after: when it loses them, they got away (see Miners.fleeing).
	if state == "Chase" then
		s.chasing = targetPlayer(model) or s.chasing
	elseif state == "Idle" and s.chasing then
		escapedAt[s.chasing] = t
		s.chasing = nil
		s.lostAt = t
	end

	-- 1. A beam in its eyes.
	local by = if t >= s.immuneUntil then beamedBy(model, root) else nil
	if by then
		s.flinchUntil = t + FLINCH_LINGER
		tactics.caught(model) -- (creeping up on someone: a beam in its face, it's caught)
	end
	if t < s.flinchUntil then
		if not s.flinching then
			startFlinch(model, s, root, by, t)
		end
		s.glare += dt
		s.activeUntil = t + LISTEN_AFTER
		if s.glare < GLARE_MAX then
			return true
		end
		s.glare = 0
		s.immuneUntil = t + IMMUNE
		s.flinchUntil = 0
		endFlinch(model, s, true, root)
	else
		if s.flinching then
			endFlinch(model, s, false, root)
		end
		s.glare = math.max(0, s.glare - dt * 0.5)
	end

	-- 1b. Night2/Attention is walking it somewhere, unless it's on someone (or hurt: it's about
	-- to be). It sees and hears nothing of its own meanwhile: Attention decides when it has you.
	local lease = leases[model]
	if lease and lease.goal then
		if state == "Chase" or state == "Hurt" or state == "Dead" then
			lease.goal = nil
		else
			walk(s, model, lease.goal, lease.speed, t)
			s.activeUntil = math.max(s.activeUntil, t + 2)
			return true
		end
	end

	-- 1c. Its own move on spotting someone (Tactics): falling back to come up behind them, or
	-- bolting. Minions has it again once that's done.
	if tactics.step(model, t) then
		s.activeUntil = math.max(s.activeUntil, t + 2)
		return true
	end

	-- 1d. Lost whoever it was after: it stands a moment, head cocked, listening.
	if state == "Idle" and t - s.lostAt < LOST_LISTEN then
		return true
	end

	-- 2. What it can see this tick: a light from far off, otherwise only what's close.
	local lit = litNear(root.Position, LIT_SIGHT)
	D.sight = if lit then LIT_SIGHT else DARK_SIGHT

	-- 3. How fast: a chase (with a lunge when it's nearly on you), or a rush at a noise.
	local speed = SPEED
	if state == "Chase" then
		s.activeUntil = t + LISTEN_AFTER
		if not s.chased then
			s.chased = true
			local tp = targetPlayer(model)
			if tp then
				tellOnce(
					"chased" .. tp.UserId,
					tp,
					"Half blind: it came for your light. In the dark they hunt by sound.",
					COLD
				)
			end
		end
		if t < s.lungeUntil then
			speed = LUNGE_SPEED
		elseif t >= s.lungeReady then
			local tr = targetRoot(model)
			if tr then
				local d = (tr.Position - root.Position).Magnitude
				if d < LUNGE_RANGE and d > (D.reach or 4) then
					s.lungeUntil = t + LUNGE_TIME
					s.lungeReady = t + LUNGE_GAP
					speed = LUNGE_SPEED
				end
			end
		end
	elseif state == "Hurt" then
		s.activeUntil = t + LISTEN_AFTER
	elseif t < s.heardUntil then
		speed = CHARGE
	end
	D.speed = speed

	-- 4. Listening: nobody close, no light, nothing heard lately: it stands dead still.
	if someoneNear(root.Position, D.sight + 2) or lit then
		s.activeUntil = math.max(s.activeUntil, t + 2)
	end
	if state == "Idle" and t >= s.activeUntil then
		idleTell(s, root, t)
		return true
	end
	return false
end

local function newState(): State
	local t = os.clock()
	return {
		lastT = t,
		flinchUntil = 0,
		flinching = false,
		glare = 0,
		immuneUntil = 0,
		lastCry = 0,
		lungeUntil = 0,
		lungeReady = 0,
		activeUntil = 0,
		heardUntil = 0,
		chased = false,
		chasing = nil,
		lostAt = -math.huge,
		nextTell = t + rand(IDLE_TELL_EVERY),
		walk = nil,
	}
end

-- A noise it heard but won't come for: Minions already sent it walking there, so a whisper of a
-- noise at its own feet (only it can hear) gives it somewhere nearer to go: nowhere.
local function settle(model: Model)
	local root = model.PrimaryPart
	if root and model.Parent and model:GetAttribute("MinionState") == "Idle" then
		Game.Noise.emit(root.Position, 0.4, Miners.SETTLE, nil)
	end
end

-- Definition ---------------------------------------------------------------------------------------

local function pickBody(): string
	nextBody += 1
	return BODIES[nextBody % #BODIES + 1]
end

function Miners.define(game_, h: Hooks)
	Game = game_
	hooks = h
	Tactics.init(game_)
	local opts: any = table.clone(TACTICS)
	opts.walk = function(model: Model, goal: Vector3, speed: number, t: number)
		local s = states[model]
		if s then
			walk(s, model, goal, speed, t)
		end
	end
	opts.cue = function(root: BasePart, kind: string, volume: number?)
		Miners.cue(root, kind, volume)
	end
	-- (Not one Night2/Attention is walking about: it decides when that one has you.)
	opts.skip = function(model: Model): boolean
		return leases[model] ~= nil
	end
	tactics = Tactics.new(opts)
	DEF = {
		build = function(cf: CFrame): Model
			return EnemyRig.build(pickBody(), cf)
		end,
		onSpawn = function(m: Model)
			states[m] = states[m] or newState()
			local hum = m:FindFirstChildOfClass("Humanoid")
			if hum then
				-- (Bare hands and no sense left: they never go up the ladderway after you.)
				hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
			end
			EnemyRig.animate(m, { lookIdle = true })
		end,
		health = 7,
		speed = SPEED,
		wander = 3,
		sight = DARK_SIGHT, -- (hold sets it each tick)
		ownLight = true, -- (...by the light near it: Minions adds nothing for a torch on top)
		hearing = HEARING,
		reach = 4.6,
		damage = 24,
		biteCooldown = 1.35,
		knock = 0.2, -- (down, you can't fight back: now and then, not every other bite)
		knockback = 0.25,
		stagger = 0.4,
		poise = 1.4, -- (the first blow in a while staggers it; the rest it takes and keeps coming)
		finisher = { reach = 2.6, time = 2 },
		shriek = 50, -- a cracked howl: the teacher hears it close by
		drops = { ammo = { 0.45, 2, 4 }, coins = { 0.65, 2, 5 } }, -- (their last pay, and the odd few rounds)
		leash = 100,
		voice = 0.82, -- (deep: Minions plays its sounds lower)
		sounds = { Alert = "N2MinerAlert", Bite = "N2MinerBite", Hit = "N2MinerHit", Die = "N2MinerDie" },
		killTitle = "DRAGGED INTO THE DARK",
		killText = "They'd been down so long. They only wanted your light.",
		feedText = "was dragged into the dark by the lost miners",
		resultText = "Dragged into the dark",
		rewardName = "miner",
		agent = AGENT,
		hold = hold,
		warn = WARN,
		onSpot = tactics.spot, -- (straight in, round behind you, or off into the dark)
		onHurt = tactics.hurt, -- (a gunshot may send it bolting)
		inspect = {
			"His lamp's still lit. How long has he been down here?",
			"The name on his helmet's been scratched off.",
			"Candle grease all down his front. He's been eating them.",
			"His fingernails are worn down to nothing. Digging.",
		},
		-- (Not one Night2/Attention is walking somewhere: it's busy.)
		answersShriek = function(model: Model): boolean
			local l = leases[model]
			return not (l and l.goal)
		end,
		answerRange = ANSWER_RANGE,
		onDeath = function(model: Model, killer: Player?)
			states[model] = nil
			leases[model] = nil
			tactics.clear(model)
			model:SetAttribute("Frozen", nil)
			if killer and hooks.live() then
				hooks.say("minerkill", 150, nil, killer.DisplayName .. " put down a lost miner. Seven hits.", AMBER)
			end
		end,
	}
	-- A wandering one: the same man, out of the dark with nowhere to go back to.
	local roamer = table.clone(DEF)
	roamer.leash = ROAMER_LEASH
	roamer.wander = 0 -- (Minions' idle wander walks back toward where it came out: it stands instead)
	roamer.answerRange = ROAMER_ANSWER
	roamer.inspect = {
		"His boots are worn through. He's been walking for years.",
		"Dust in his mouth, all the way down.",
		"A lamp check on a string round his neck. No number left on it.",
	}
	DEFS[KIND] = DEF
	DEFS[ROAMER] = roamer
	Game.Minions.define(KIND, DEF)
	Game.Minions.define(ROAMER, roamer)

	-- What they hear (Minions does the walking): a noise wakes a listener, and a far one doesn't
	-- send it off across the mine. Something small shrieking wakes the two nearest (Minions sends
	-- those two to look); running from one of them, or from anything, wakes nobody.
	Game.Noise.listen(function(pos: Vector3, radius: number, kind: string, source: Player?)
		if kind == "Phone" or kind == Miners.SETTLE then
			return
		end
		local t = os.clock()
		if kind == "Shriek" then
			Miners.answer(pos, t)
			return
		end
		if source and (kind == "Sprint" or kind == "Walk") and Miners.fleeing(source) then
			return
		end
		for model, s in states do
			local root = model.PrimaryPart
			local l = leases[model]
			if root and model.Parent and model:GetAttribute("MinionState") == "Idle" and not (l and l.goal) then
				local d = (pos - root.Position).Magnitude
				if d < radius * HEARING then
					if d > EAR_REACH then
						task.defer(settle, model)
					else
						s.activeUntil = t + LISTEN_AFTER
						s.heardUntil = t + 6
					end
				end
			end
		end
	end)
end

-- A shriek at `pos`: the ANSWER_MAX nearest standing listeners within their answerRange wake
-- (the same ones Minions sends to look). Never for one of their own howls: a miner's doesn't chain
-- through the rest.
function Miners.answer(pos: Vector3, t: number)
	local near: { { s: State, d: number } } = {}
	for model, s in states do
		local root = model.PrimaryPart
		if root and model.Parent then
			local d = (pos - root.Position).Magnitude
			if d < 1 then
				return -- (its own)
			end
			local l = leases[model]
			local range = (DEFS[model:GetAttribute("Minion") :: any] or DEF).answerRange or ANSWER_RANGE
			if model:GetAttribute("MinionState") == "Idle" and not (l and l.goal) and d > 6 and d < range then
				table.insert(near, { s = s, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i = 1, math.min(ANSWER_MAX, #near) do
		near[i].s.activeUntil = t + LISTEN_AFTER
		near[i].s.heardUntil = t + 6
		near[i].s.lostAt = -math.huge
	end
end

-- Is `p` running from something (or only just got away)? Then their feet wake nothing.
function Miners.fleeing(p: Player): boolean
	if not Game then
		return false
	end
	if Game.Minions.isChased(p) or os.clock() - (escapedAt[p] or -math.huge) < ESCAPE_GRACE then
		return true
	end
	local ok, st, who = pcall(function()
		return Game.Monster.state(), Game.Monster.target()
	end)
	return ok and (st == "Chase" or st == "Hunt") and who == p
end

-- When one of them last lost `p` (nil: never this round).
function Miners.lostAt(p: Player): number?
	return escapedAt[p]
end

-- Night2/Attention's levers ------------------------------------------------------------------------

-- Take one over: it goes where it's driven (Miners.drive), until it's on someone.
function Miners.lease(model: Model): Lease
	local l = leases[model]
	if not l then
		l = { goal = nil, speed = 0 }
		leases[model] = l
	end
	return l :: Lease
end

-- Walk it to `goal` at `speed` (0: stand there); nil: Minions has it again for now.
function Miners.drive(model: Model, goal: Vector3?, speed: number?)
	local l = Miners.lease(model)
	l.goal = goal
	l.speed = speed or 0
end

function Miners.free(model: Model)
	leases[model] = nil
end

function Miners.leased(model: Model): boolean
	return leases[model] ~= nil
end

-- Gone back into the dark (well out of everyone's earshot): off the map, not dead.
function Miners.despawn(model: Model)
	leases[model] = nil
	states[model] = nil
	model:Destroy()
end

-- Every live miner of `kind` (default: both kinds).
function Miners.all(kind: string?): { Model }
	local out = {}
	for model in states do
		if model.Parent and (not kind or model:GetAttribute("Minion") == kind) then
			table.insert(out, model)
		end
	end
	return out
end

function Miners.isFlinching(model: Model): boolean
	local s = states[model]
	return s ~= nil and s.flinching
end

-- How it sees right now: (in the dark, a light from).
function Miners.sight(): (number, number)
	return DARK_SIGHT, LIT_SIGHT
end

-- Spawning -------------------------------------------------------------------------------------------

-- One miner standing at `at` (a world point near the floor), facing `face` (default: anywhere).
-- With `id` it appears once per round. `kind`: Miners.KIND (default) or Miners.ROAMER.
function Miners.spawnAt(at: Vector3, face: Vector3?, id: string?, kind: string?): Model?
	if not Game then
		return nil
	end
	local g = Miners.clearSpot(at, SIZE)
	local a = rng:NextNumber() * math.pi * 2
	local look = unit(flat(face or Vector3.new(math.cos(a), 0, math.sin(a))), Vector3.zAxis)
	local cf = CFrame.lookAt(g, g + look)
	local k = kind or KIND
	return if id then Game.Minions.spawnOnce(id, k, cf) else Game.Minions.spawn(k, cf)
end

local function floorAt(x: number, z: number): Vector3
	return Props.floor(L(x, 8, z), 6) or L(x, 2, z)
end

-- Once, after the map (before Objectives wires the notes): a rescue man's notebook dropped in
-- the chapel passage, short of the door. It says what they are and what the light does to them.
function Miners.build(data: any, root: Instance)
	local parent = root:FindFirstChild("Dressing") or root
	local notes = data and data.Areas and data.Areas.Notes
	if not notes then
		return
	end
	local size = Vector3.new(1, 0.04, 0.75)
	local clear = OverlapParams.new()
	clear.FilterType = Enum.RaycastFilterType.Exclude
	clear.FilterDescendantsInstances = { workspace.Terrain }
	for _, x in { 134, 132.5, 135.5, 131 } do
		local f = Props.floor(L(x, 8, 126.6), 6)
		if f then
			local cf = CFrame.new(f + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0.35, 0)
			if #workspace:GetPartBoundsInBox(cf, Vector3.new(2, 1.2, 2), clear) == 0 then
				local p = Props.part(parent, {
					Name = "Note",
					Size = size,
					CFrame = cf,
					Color = Color3.fromRGB(196, 186, 152),
					Material = Enum.Material.Fabric,
					CanCollide = false,
				})
				table.insert(notes, {
					part = p,
					title = "A rescue man's notebook",
					text = "10th Oct. Found the No. 9 men by the chapel. Alive, God help them. They came to our lamps like moths, but a lamp in the face makes them scream. We locked them in.",
				})
				return
			end
		end
	end
end

function Miners.reset()
	table.clear(states)
	table.clear(leases)
	table.clear(escapedAt)
	table.clear(told)
	nextBody = rng:NextInteger(0, 1)
end

-- Round start: the ones already down here, asleep on their feet. `closedRoute`: the rubble fall
-- that shut one of the tunnels to the Black Pool this round (Areas.RouteBlocks).
function Miners.start(group: number, closedRoute: Model?)
	-- Standing in the Black Pool, up to their knees in it.
	for k = 1, if group >= 3 then 2 else 1 do
		local p = POOL[k]
		Miners.spawnAt(floorAt(p.X, p.Y), nil, "N2Miner:pool" .. k)
	end
	-- On the pool side of this round's cave-in, still trying to dig its way out.
	local blocker = closedRoute and closedRoute:FindFirstChild("Blocker")
	if blocker and blocker:IsA("BasePart") then
		local fwd = unit(flat(blocker.CFrame.LookVector), Vector3.zAxis)
		local f = blocker.Position - Vector3.new(0, 7, 0)
		Miners.spawnAt(f + fwd * 5.5, -fwd, "N2Miner:dig")
	end
end

-- The chapel door's unlocked: they're standing before the altar, backs to the door.
function Miners.chapel(group: number)
	local n = math.clamp(2 + math.floor(group / 2), 2, #CHAPEL)
	local altar = floorAt(ALTAR.X, ALTAR.Y)
	for k = 1, n do
		local p = CHAPEL[k]
		local f = floorAt(p.X, p.Y)
		Miners.spawnAt(f, altar - f, "N2Miner:chapel" .. k)
	end
end

-- The lift room's unlocked: the lift-man never left it. (A beat after the lock, so the door's
-- own creak isn't what turns him round: you are.)
function Miners.lift()
	task.delay(0.2, function()
		if hooks.live() then
			Miners.spawnAt(floorAt(LIFT.at.X, LIFT.at.Y), LIFT.face, "N2Miner:lift")
		end
	end)
end

-- Studio --------------------------------------------------------------------------------------------

function Miners.debugState(): { string }
	local out = {}
	local t = os.clock()
	for model, s in states do
		local root = model.PrimaryPart
		if root and model.Parent then
			table.insert(
				out,
				string.format(
					"%s %s%s%s @%d,%d flinch=%s glare=%.1f immune=%.1f listening=%s",
					model.Name,
					if model:GetAttribute("Minion") == ROAMER then "(wandering) " else "",
					tostring(model:GetAttribute("MinionState")),
					if tactics and tactics.mode(model) then " / " .. tactics.mode(model) else "",
					root.Position.X - O.X,
					root.Position.Z - O.Z,
					tostring(s.flinching),
					s.glare,
					math.max(0, s.immuneUntil - t),
					tostring(model:GetAttribute("MinionState") == "Idle" and t >= s.activeUntil)
				)
			)
		end
	end
	table.sort(out)
	return out
end

return Miners
