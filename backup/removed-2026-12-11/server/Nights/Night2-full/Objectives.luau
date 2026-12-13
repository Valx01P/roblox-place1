-- ModuleScript → Server.Nights.Night2.Objectives
-- Night 2's round: the stages, pickups, searching, items and the escape. Built for a group:
-- every stage has jobs in different corners of the mine, three obstacles want two people at once
-- (each has a slower, louder way to do it alone), and the keys and tools are hidden afresh every
-- round in toolboxes, lockers, chests, bags and crates (Game.Search; Areas.luau builds them).
--
--   0 WayOut    THE WAY UP        get to the MAIN SHAFT (east along the main drift): the obvious
--                                 way out. It's caved in, the ore cart off its rails before it;
--                                 Tom's chalk on the wall says what it'll take (powder in the
--                                 nailed-up store, the bar in the Warrens, the cage key at camp)
--   1 Supplies  CANDLELIGHT       split up: the miner's CROWBAR (the Warrens maze, follow the chalk)
--                                 and the MAGAZINE KEY (somewhere in the miners' camp)
--   2 Store     THREE JOBS        pry open the POWDER STORE and unlock the dynamite CAGE; shift the
--                                 derailed ORE CART off the shaft drift (two heave together; alone,
--                                 lever it with the crowbar, 9 s of screaming metal); find the FUSE
--                                 WIRE (the Black Pool's island, the fungus grotto or the chapel,
--                                 whose key is in the boarded-up foreman's office) and the CAPS:
--                                 the shot-firer's log at the junction says where both are
--   3 Charges   CAVE-IN           pack the dynamite (2 sticks; 3 with 3+ survivors), then connect the
--                                 fuse wire and walk it back to the PLUNGER. The runner's hands are
--                                 full (no light), so someone lights their way
--   4 Blast     FIRE IN THE HOLE  the plunger's pushed: everyone clear (kills close, floors you nearer)
--   5 Ladder    THE SHAFT, then   bring 3 ladder sections: two lie around the mine, one's in the LIFT
--               BRACE AND CLIMB   ROOM in the shaft yard (its key: the chapel, grotto or yard). Then
--                                 one survivor BRACES its foot (holds E) while another climbs and
--                                 HOOKS it at the top. Unbraced, it kicks the climber off. Alone:
--                                 wedge its foot with the crowbar (7 s, loud)
--   6 Escape    CLIMB             the shaft is coming down; everyone up to the old adit
--
-- Every round re-rolls what's in each container, which of two tunnels to the Black Pool has
-- caved in, where the teacher starts (init.luau), which three of five nest sites hold
-- blindlings, and where the loose ladder sections and batteries lie. Cutscenes: the opening,
-- the teacher's first reveal, the blast and the climb.
-- Nothing's asked for before the characters could know they need it (docs/NIGHTS.md): the cave-in
-- is found, not announced; where the wire and caps are comes from the shot-firer's log, the
-- lift room's keys from the notice on its door (`known`).
-- Protecting each other: the teacher freezes in a flashlight beam (Lurker.luau), and light is
-- scarce, so G on a friend lights their candle from yours or hands them some of your battery.
-- Running through it all: candles (it snuffs them, sprinting blows them out), the Black Pool
-- (slow, loud wading), the foreman's office (boarded; the chapel key, spare caps, batteries) and
-- the mine itself (Hazards.luau: loose roof, rotten boards over a flooded sump, bad air, old
-- tin-can alarms), all of it telegraphed, none of it quiet.
-- Blindlings (Blindlings.luau, two bat hits) nest in two Warrens dead ends and come out for the
-- noisy jobs: sealed in the office, under the ore cart, and swarming the shaft after the blast,
-- so whoever braces or levers needs friends with bats. Their shriek brings the teacher.
-- The lost miners (Miners.luau, seven bat hits: half blind, drawn to a light, flinch from a beam
-- in the face) stand listening in the Black Pool and at this round's cave-in, kneel at the
-- chapel altar when its door is unlocked, and wait in the lift room. Bats (Bats.luau, one hit)
-- roost in the roof of the Teeth and the camp: noise or a beam wakes a roost and it swarms.
-- The noise you make carries (Attention.luau): wandering miners come out of the dark to listen.
-- Boxes of rounds lie about the mine (Caches.luau); what the dead drop never sinks (Minions dryNear).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Bats = require(script.Parent.Bats)
local Attention = require(script.Parent.Attention)
local Beam = require(script.Parent.Beam)
local Blindlings = require(script.Parent.Blindlings)
local Caches = require(script.Parent.Caches)
local Hazards = require(script.Parent.Hazards)
local Map = require(script.Parent.Map)
local Miners = require(script.Parent.Miners)
local Props = require(script.Parent.Props)
local Safe = require(script.Parent.Safe)

local Objectives = {}

local Game
local data: Map.Data
local root: Folder
local roundFolder: Folder
local token = 0
local diff: { [string]: any } = Shared.Difficulty

Objectives.stage = "None"
Objectives.patrol = {} :: { Vector3 }
-- Its "outside" rounds (Monster profile outsidePatrol: joins once it's enraged): the front of
-- every hiding place it can get to. Live, like `patrol`: each gate's list joins as it opens.
Objectives.outside = {} :: { Vector3 }
Objectives.look = {} :: { [Player]: { dir: Vector3, t: number } }
Objectives.lanterns = {} :: { any }

-- Round state
local found = { Crowbar = false, Wire = false, Magazine = false, Chapel = false, Lift = false, Caps = false }
-- What they've found out (so the HUD only asks for what they'd know to look for): the cave-in
-- (and Tom's chalk by it), the shot-firer's log (where the caps and wire are), the notice on the
-- lift room (its keys).
local known = { caveIn = false, shotlog = false, liftKeys = false }
local CAVEIN_SEEN = 16 -- this close to the ore cart (or 22 to the rock face itself)
local SHOTLOG = "The shot-firer's log"
local LIFT_NOTICE = "A notice on the lift room"
local opened: { [string]: boolean } = {}
local gates: { [string]: boolean } = {} -- parts of the mine the monster's patrol reaches now
local cartMoved = false
local packed = 0
local needSticks = 2
local needCaps = 1 -- blasting caps to prime the charges (diff.CapsNeeded; 0 skips the step)
local primed = false
local pushed = false
local blasted = false
local laddersFixed = 0
local wedged = false
local hooked = false
local escaping = false
-- The fuse wire, from the charges back to the plunger: points laid on the floor behind whoever
-- carries the spool. Dropped (death, or swapping to another item), the spool waits at the end.
type Run =
	{ carrier: Player?, points: { Vector3 }, length: number, connected: boolean, folder: Folder?, warned: boolean }
local run: Run = { carrier = nil, points = {}, length = 0, connected = false, folder = nil, warned = false }

-- Per survivor
local sprintFor: { [Player]: number } = {}
local splashAt: { [Player]: number } = {}
-- Once per player per place per round: a thought on getting somewhere (see placeThoughts).
local thoughtsHad: { [Player]: { [string]: boolean } } = {}
local chapelHeard = false -- (the shuffling behind the chapel door, once a round)
local toldBattery: { [Player]: boolean } = {}
local knockUntil: { [Player]: number } = {}
local holding: { [Player]: { prompt: ProximityPrompt, t: number, ended: number? } } = {}
local heaving: { [Player]: number } = {} -- holding "Heave" on the ore cart since
local bracing: { [Player]: number } = {} -- holding the ladder's foot since
local climbing: { [Player]: number } = {} -- seconds up an unsecured ladder
local saidAt: { [string]: number } = {} -- throttled hints
local lanternInfo: { [any]: { flames: { BasePart }, lit: boolean, glass: Color3? } } = {}
local homeParent: { [Instance]: Instance? } = {}

-- What a dead (or departed) survivor dropped: shown on the HUD's side line and marked until
-- someone picks it up. { model, what (HUD name), who (whose body) }.
local dropped: { { model: Model, what: string, who: string } } = {}
local drawnAt = -1e9 -- the last loud job that brought the teacher over (drawMonster)

local holdMonster = false -- Studio: debug.hold keeps it asleep
-- Before it wakes: a loud enough noise (after `from`) wakes it early.
local earlyWake: { from: number, wake: () -> () }? = nil
local WAKE_RADIUS = 50 -- boards, the cart, wading, a bat on a friend, a shriek, a rockfall
-- Studio: a pretend second survivor (debug.ghost) for testing the two-person obstacles solo.
local ghost = { heave = 0, brace = false }

-- Searching (Game.Search): containers by tag (Areas.luau), the keyed doors, this round's dice.
local boxes: { [string]: { any } } = {}
local doors: { [string]: any } = {}
local rng = Random.new()
local routeClosed = "-"
Objectives.monsterSpawn = nil :: Vector3?

local AMBER = Color3.fromRGB(255, 196, 120)
local COLD = Color3.fromRGB(170, 200, 255)
local RED = Color3.fromRGB(236, 206, 190) -- (an alarm: warm off-white, never a red shout)
local PAPER = Color3.fromRGB(226, 214, 180)
local BRASS = Color3.fromRGB(176, 140, 64)
local REWARD = {
	Crowbar = 6,
	Wire = 6,
	Boards = 6,
	Cart = 6,
	Plant = 4,
	Run = 6,
	Ladder = 4,
	Brace = 6,
	Hook = 6,
	Battery = 2,
	Share = 3,
	Key = 4,
	Cage = 4,
}

local ESCAPE_TEXT = "Out through the old adit. The stars have never looked so bright."
local WAYOUT_TEXT = "Get to the MAIN SHAFT: its ladder goes up to the old adit. East, along the main drift."

local advance: () -> ()

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function sfx(name: string, pos: Vector3, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, pos, props)
end

local function notify(p: Player?, text: string, color: Color3?)
	Game.Nights.notify(p, text, color)
end

local where: (stage: string) -> { any } -- (the HUD markers: with the stage text below)
local sideText: (stage: string) -> string? -- (the HUD's second line)
local goalFor: (stage: string) -> (string?, string?) -- (the HUD's short goal + its thought)

local function setSide(side: string?)
	local gs = Net.gameState()
	if gs:GetAttribute("SideObjective") ~= side then
		gs:SetAttribute("SideObjective", side)
	end
end

local function setStage(id: string, text: string, title: string?)
	Objectives.stage = id
	local ok, list = pcall(where, id)
	if not ok then
		warn("[Night2] markers:", list)
	end
	Game.Nights.setStage(id, text, title, if ok then list else {})
	local okGoal, goal, thought = pcall(goalFor, id)
	Game.Nights.setGoal(if okGoal then goal else nil, if okGoal then thought else nil)
	local okSide, side = pcall(sideText, id)
	setSide(if okSide then side else nil)
end

local function rootOf(p: Player): BasePart?
	return Game.Survivors.root(p)
end

local function alive(p: Player): boolean
	return Game.Survivors.isAlive(p)
end

local function count(p: Player, item: string): number
	return Config.itemCount(p, item)
end

local function addPatrol(list: { Vector3 }?)
	for _, pt in list or {} do
		table.insert(Objectives.patrol, pt)
	end
end

-- A locked-off part of the mine is open now: its patrol points join its rounds, and the hiding
-- places in there join its "outside" prowl (Map.gateOf names them).
local function openGate(name: string)
	if gates[name] then
		return
	end
	gates[name] = true
	addPatrol(data.Patrol[name])
	for _, pt in (data.Patrol.Outside or {})[name] or {} do
		table.insert(Objectives.outside, pt)
	end
end

local function monsterPos(): Vector3?
	local _, _, mr = Game.Monster.parts()
	return mr and mr.Position
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function newPrompt(parent: Instance, action: string, object: string, hold: number, dist: number?): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = dist or 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = parent
	return prompt
end

local function notifyOthers(p: Player, text: string, color: Color3?)
	for _, q in Game.Survivors.alivePlayers() do
		if q ~= p then
			notify(q, text, color)
		end
	end
end

-- A hint at most every `gap` seconds per key.
local function say(key: string, gap: number, p: Player?, text: string, color: Color3?)
	local t = os.clock()
	if t - (saidAt[key] or -1e9) < gap then
		return
	end
	saidAt[key] = t
	notify(p, text, color)
end

-- A loud job just finished (boards torn off, the cart going over, a ladder section hammered
-- home): the teacher comes to see, from most of the mine away. It doesn't break off a chase,
-- and a beam in its face still holds it. The worker hears about it, so they know to move. Not
-- from the far end of the mine, and not twice inside DRAW_GAP: two jobs finished back to back
-- shouldn't drag it over twice (its own hearing still catches anything close).
local DRAW_REACH = 240
local DRAW_GAP = 22
local function drawMonster(at: Vector3, p: Player?)
	local st = Game.Monster.state()
	if st ~= "Patrol" and st ~= "Search" and st ~= "Investigate" then
		return
	end
	local mp = monsterPos()
	if mp and ((mp - at).Magnitude < 8 or (mp - at).Magnitude > DRAW_REACH) then
		return
	end
	local t = os.clock()
	if t - drawnAt < DRAW_GAP then
		return
	end
	drawnAt = t
	-- A little short of the spot: it comes to listen, not straight to where you're standing.
	local jitter = Vector3.new(rand(-3, 3), 0, rand(-3, 3))
	Game.Monster.investigate(at + jitter)
	if p then
		say("drawn" .. p.UserId, 25, p, "That carried. Something will come to look.", COLD)
	end
end

-- Survivors still in it right now: the dead can't heave, brace or swing a bat, so a lone
-- survivor gets the solo hints and the solo-sized swarms. (Round-start sizing, in reset, counts
-- everyone who came down.)
local function groupSize(): number
	return math.max(1, #Game.Survivors.alivePlayers())
end

-- Blindlings let out by a job: `n` for a solo survivor, more for a group. Each event's batch
-- appears once per round (`id`), and the dead stay where they fell.
local function release(id: string, points: { Vector3 }, solo: number, group: number, text: string?, delay: number?)
	local n = if groupSize() > 1 then group else solo
	local my = token
	task.delay(delay or 0.6, function()
		if my ~= token or Objectives.stage == "None" then
			return
		end
		Blindlings.spawn(points, n, 2.5, id)
		if text then
			notify(nil, text, RED)
		end
	end)
end

-- Holding a prompt with a tool: noise when it starts and every `every` seconds while it lasts.
-- The server times the hold itself (heldFor), with a little slack for latency.
local function beginHold(p: Player, prompt: ProximityPrompt, at: Vector3, radius: number, sound: string, every: number?)
	local h = { prompt = prompt, t = os.clock(), ended = nil :: number? }
	holding[p] = h
	sfx(sound, at, { Volume = 1.1 })
	Game.Noise.emit(at, radius, "Pry", p)
	if every then
		local my = token
		task.spawn(function()
			while true do
				task.wait(every)
				if my ~= token or holding[p] ~= h or h.ended or not alive(p) then
					return
				end
				sfx(sound, at, { Volume = 1.1, PlaybackSpeed = rand(0.9, 1.1) })
				Game.Noise.emit(at, radius, "Pry", p)
			end
		end)
	end
end

local function endHold(p: Player, prompt: ProximityPrompt)
	local h = holding[p]
	if h and h.prompt == prompt and not h.ended then
		h.ended = os.clock()
	end
end

local function heldFor(p: Player, prompt: ProximityPrompt): number
	local h = holding[p]
	if not h or h.prompt ~= prompt then
		return 0
	end
	return (h.ended or os.clock()) - h.t
end

-- Light ------------------------------------------------------------------------------------------

-- The candle's light and flame are drawn by each client from `CandleLit` (client/Nights/Night2).
local function setCandle(p: Player, lit: boolean)
	p:SetAttribute("CandleLit", lit)
end

local function snuff(p: Player, why: string?)
	if not p:GetAttribute("CandleLit") then
		return
	end
	setCandle(p, false)
	sprintFor[p] = 0
	local r = rootOf(p)
	if r then
		sfx("N2Snuff", r.Position, { Volume = 0.7 })
	end
	Net.Event:FireClient(p, "N2Snuffed", why)
	if why == "cold" then
		notify(
			p,
			if p:GetAttribute("Hidden")
				then "Your candle dies by itself. It's right outside."
				else "Your candle gutters out. Something cold is close...",
			COLD
		)
	elseif why == "sprint" then
		notify(p, "Running blew your candle out. Click to relight.", AMBER)
	elseif why == "air" then
		notify(p, "Bad air: your flame shrinks blue and dies.", COLD)
	end
	-- A friend nearby with a flame can light it again, quietly (not for the dead).
	if r and why ~= "cold" and why ~= "kill" and why ~= "air" and p:GetAttribute("Status") == "Alive" then
		for _, q in Game.Survivors.alivePlayers() do
			local qr = rootOf(q)
			if q ~= p and qr and q:GetAttribute("CandleLit") and (qr.Position - r.Position).Magnitude < 24 then
				say(
					"relight" .. q.UserId,
					20,
					q,
					p.DisplayName .. "'s candle went out. Stand close and press G to relight it.",
					AMBER
				)
				break
			end
		end
	end
end
Objectives.snuff = snuff

local function setLantern(lan: any, on: boolean)
	local info = lanternInfo[lan]
	if not info or not lan.light then
		return
	end
	lan.lit = on
	lan.light.Enabled = on
	if lan.glow then
		lan.glow.Enabled = on
	end
	for _, f in info.flames do
		f.Transparency = if on then 0 else 1
	end
	if lan.glass and info.glass then
		lan.glass.Color = if on then info.glass else Color3.fromRGB(40, 36, 30)
	end
end

local function snuffLantern(lan: any)
	if not lan.lit then
		return
	end
	setLantern(lan, false)
	sfx("N2Snuff", lan.pos, { Volume = 0.55, PlaybackSpeed = 0.8 })
	local my = token
	local function relight()
		if my ~= token or lan.lit then
			return
		end
		local mp = monsterPos()
		if mp and (mp - lan.pos).Magnitude < 40 then
			task.delay(20, relight)
			return
		end
		-- Nobody lights them. They just... come back.
		setLantern(lan, true)
	end
	task.delay(rand(40, 75), relight)
end
Objectives.snuffLantern = snuffLantern

-- Knockdown (the blast, a ladder kicking out) ---------------------------------------------------
-- Same limp-ragdoll as the bat (pose joints off, sockets on), but with Night 2's own client cue
-- (Items.ragdoll's card says "SLAPPED by...").
local function knockdown(victim: Player, impulse: Vector3, duration: number, text: string)
	local c = victim.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 or victim:GetAttribute("Hidden") or victim:GetAttribute("Ragdoll") then
		return
	end
	local t = os.clock()
	if (knockUntil[victim] or 0) > t then
		return
	end
	knockUntil[victim] = t + duration + 0.6
	victim:SetAttribute("Ragdoll", true)
	local disabled, temp = {}, {}
	for _, j in c:GetDescendants() do
		if
			(j:IsA("AnimationConstraint") or j:IsA("Motor6D"))
			and j.Enabled
			and j.Name ~= "Root"
			and j.Name ~= "RootJoint"
		then
			if j:IsA("Motor6D") and j.Part0 and j.Part1 then
				local a0 = j.Part0:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
				local a1 = j.Part1:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
				if not a0 or not a1 then
					continue
				end
				local s = Instance.new("BallSocketConstraint")
				s.Name = "N2Ragdoll"
				s.Attachment0 = a0
				s.Attachment1 = a1
				s.LimitsEnabled = true
				s.UpperAngle = 70
				s.Parent = j.Part1
				table.insert(temp, s)
			end
			j.Enabled = false
			table.insert(disabled, j)
		end
	end
	Net.Event:FireClient(victim, "N2Knock", impulse, duration, text)
	task.delay(duration, function()
		for _, j in disabled do
			if j.Parent then
				j.Enabled = true
			end
		end
		for _, s in temp do
			s:Destroy()
		end
		if victim.Parent then
			victim:SetAttribute("Ragdoll", false)
		end
	end)
end

-- Pickups ----------------------------------------------------------------------------------------

local function pickup(model: Model, primary: BasePart, action: string, object: string, fn: (Player) -> boolean?): Model
	model.PrimaryPart = primary
	model.Parent = roundFolder
	local prompt = newPrompt(primary, action, object, 0, 7)
	local my = token
	local taken = false
	prompt.Triggered:Connect(function(p)
		if taken or my ~= token or not alive(p) or not model.Parent then
			return
		end
		if fn(p) == false then
			return
		end
		taken = true
		model:Destroy()
		-- (the stage line, its markers and the "dropped" side line all count what's lying about)
		task.defer(advance)
	end)
	return model
end

local C = Props.C

local function crowbarModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "Crowbar"
	local base = cf * CFrame.new(0, 0.14, 0)
	local iron = Color3.fromRGB(66, 44, 36)
	local shaft = Props.part(m, {
		Name = "Shaft",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(3.4, 0.22, 0.22),
		CFrame = base,
		Color = iron,
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Hook",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9, 0.22, 0.22),
		CFrame = base * CFrame.new(1.9, 0, 0.3) * CFrame.Angles(0, math.rad(-60), 0),
		Color = iron,
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Claw",
		Size = Vector3.new(0.45, 0.08, 0.3),
		CFrame = base * CFrame.new(2.15, 0, 0.72) * CFrame.Angles(0, math.rad(-105), 0),
		Color = Color3.fromRGB(80, 60, 50),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Tip",
		Size = Vector3.new(0.4, 0.08, 0.28),
		CFrame = base * CFrame.new(-1.85, 0.03, 0) * CFrame.Angles(0, 0, math.rad(12)),
		Color = Color3.fromRGB(80, 60, 50),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	return m, shaft
end

local function batteryModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "Battery"
	local base = cf * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.new(0, 0.27, 0)
	local body = Props.part(m, {
		Name = "Body",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.05, 0.52, 0.52),
		CFrame = base,
		Color = Color3.fromRGB(30, 30, 32),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Band",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.42, 0.53, 0.53),
		CFrame = base * CFrame.new(0.22, 0, 0),
		Color = Color3.fromRGB(196, 140, 40),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local top = Props.part(m, {
		Name = "Top",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 0.2, 0.2),
		CFrame = base * CFrame.new(0.57, 0, 0),
		Color = Color3.fromRGB(232, 206, 150),
		Material = Enum.Material.Neon,
		CanCollide = false,
		CastShadow = false,
	})
	-- A faint glint so a sweep of candlelight can find it.
	local glint = Instance.new("PointLight")
	glint.Range = 3.5
	glint.Brightness = 0.35
	glint.Color = Color3.fromRGB(255, 226, 170)
	glint.Shadows = false
	glint.Parent = top
	return m, body
end

local function ladderModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "LadderSection"
	local base = cf * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.new(0, 0.18, 0)
	local main: BasePart? = nil
	for _, s in { -1.1, 1.1 } do
		local rail = Props.part(m, {
			Name = "Rail",
			Size = Vector3.new(0.3, 0.3, 7.6),
			CFrame = base * CFrame.new(s, 0, 0) * CFrame.Angles(0, math.rad(rand(-2, 2)), 0),
			Color = C.Timber,
			CanCollide = false,
		})
		main = main or rail
	end
	for i = 0, 5 do
		Props.part(m, {
			Name = "Rung",
			Size = Vector3.new(2.5, 0.2, 0.28),
			CFrame = base * CFrame.new(0, 0.06, -3.2 + i * 1.3) * CFrame.Angles(0, math.rad(rand(-4, 4)), 0),
			Color = C.TimberDark,
			CanCollide = false,
		})
	end
	Props.part(m, {
		Name = "Rope",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 0.42, 0.42),
		CFrame = base * CFrame.new(1.1, 0, 2.6),
		Color = C.Rope,
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	return m, main :: BasePart
end

local function dynamiteModel(cf: CFrame, n: number?): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "Dynamite"
	local base = cf * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.new(0, 0.2, 0)
	local main: BasePart? = nil
	for i = 1, n or 1 do
		local stick = Props.part(m, {
			Name = "Stick",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.6, 0.36, 0.36),
			CFrame = base * CFrame.new(0, 0, (i - 1) * 0.38),
			Color = Color3.fromRGB(176, 40, 30),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		main = main or stick
	end
	return m, main :: BasePart
end

-- A wooden drum wound with black fuse wire, a loose end trailing.
local function spoolModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "FuseWire"
	local base = cf * CFrame.Angles(0, math.random() * 6.28, 0) * CFrame.new(0, 0.55, 0)
	local drum = Props.part(m, {
		Name = "Drum",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9, 0.85, 0.85),
		CFrame = base,
		Color = Color3.fromRGB(46, 40, 34),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	for _, x in { -0.5, 0.5 } do
		Props.part(m, {
			Name = "Flange",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, 1.1, 1.1),
			CFrame = base * CFrame.new(x, 0, 0),
			Color = C.Timber,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	Props.part(m, {
		Name = "End",
		Size = Vector3.new(0.06, 0.06, 1.4),
		CFrame = base * CFrame.new(0.2, -0.42, 0.9) * CFrame.Angles(math.rad(-18), 0, 0),
		Color = Color3.fromRGB(40, 34, 28),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	return m, drum
end

local function spawnCrowbar(cf: CFrame): Model
	local m, main = crowbarModel(cf)
	return pickup(m, main, "Take", "Crowbar", function(p)
		Game.Items.give(p, "Crowbar")
		local r = rootOf(p)
		if r then
			sfx("N2Scrape", r.Position, { Volume = 0.3, PlaybackSpeed = 1.5 })
		end
		if not found.Crowbar then
			found.Crowbar = true
			Game.Round.reward(p, REWARD.Crowbar, "Crowbar")
			Game.Nights.feed(p.DisplayName .. " found the miner's crowbar.")
			notify(p, "The miner's crowbar: shifts boards, carts, anything stuck. Loudly.", AMBER)
			notifyOthers(p, p.DisplayName .. " has the CROWBAR.", AMBER)
			advance()
		end
	end)
end

local setRunAttrs: () -> ()

-- `resume`: a spool dropped partway through the run; whoever picks it up carries on from here.
local function spawnSpool(cf: CFrame, resume: boolean): Model
	local m, main = spoolModel(cf)
	return pickup(m, main, if resume then "Pick up" else "Take", "Fuse wire", function(p)
		if count(p, "FuseWire") > 0 then
			return false
		end
		Game.Items.give(p, "FuseWire")
		local r = rootOf(p)
		if r then
			sfx("N2Clank", r.Position, { Volume = 0.25, PlaybackSpeed = 1.5 })
		end
		if resume and not run.connected and not run.carrier then
			run.carrier = p
			Game.Items.equip(p, "FuseWire")
			setRunAttrs()
			notify(p, "Wire in hand. Walk it back to the PLUNGER.", AMBER)
			notifyOthers(p, p.DisplayName .. " has the fuse wire again.", AMBER)
			advance()
			return true
		end
		if not found.Wire then
			found.Wire = true
			Game.Round.reward(p, REWARD.Wire, "Fuse wire")
			Game.Nights.feed(p.DisplayName .. " found the fuse wire.")
			notifyOthers(p, p.DisplayName .. " has the FUSE WIRE.", AMBER)
			advance()
		end
		notify(p, "Fuse wire: from the cave-in charges back to the PLUNGER.", AMBER)
		return true
	end)
end

local function spawnBattery(cf: CFrame): Model
	local m, main = batteryModel(cf)
	return pickup(m, main, "Take", "Battery", function(p)
		local b = p:GetAttribute("Battery") or 0
		if b >= Config.BatteryMax - 1 then
			notify(p, "Flashlight's full. Leave it for someone else.", AMBER)
			return false
		end
		p:SetAttribute("Battery", math.min(Config.BatteryMax, b + diff.BatteryCharge))
		Game.Round.reward(p, REWARD.Battery, "Battery")
		local r = rootOf(p)
		if r then
			sfx("N2Click2", r.Position, { Volume = 0.5, PlaybackSpeed = 1.6 })
		end
		if not toldBattery[p] then
			toldBattery[p] = true
			notify(p, "Battery! Press 1 for your flashlight.", AMBER)
		else
			notify(p, "Battery +" .. diff.BatteryCharge .. "%", AMBER)
		end
		return true
	end)
end

local function spawnLadder(cf: CFrame): Model
	local m, main = ladderModel(cf)
	return pickup(m, main, "Take", "Ladder section", function(p)
		Game.Items.give(p, "Ladder")
		local r = rootOf(p)
		if r then
			sfx("N2Boards", r.Position, { Volume = 0.4, PlaybackSpeed = 1.3 })
		end
		local need = diff.LadderNeeded - laddersFixed
		notify(
			p,
			if blasted
				then string.format("Ladder section (%d carried, %d needed at the shaft).", count(p, "Ladder"), need)
				else "Old ladder section. Worth hanging onto.",
			AMBER
		)
		task.defer(advance)
		return true
	end)
end

local function spawnDynamite(cf: CFrame, n: number): Model
	local m, main = dynamiteModel(cf, n)
	m:SetAttribute("Sticks", n)
	return pickup(m, main, "Take", "Dynamite", function(p)
		Game.Items.give(p, "Dynamite", n)
		local r = rootOf(p)
		if r then
			sfx("N2Crate", r.Position, { Volume = 0.35, PlaybackSpeed = 1.4 })
		end
		notify(p, "Dynamite: for the cave-in past the ore cart.", RED)
		advance()
		return true
	end)
end

local KEYS = { "Key_Magazine", "Key_Chapel", "Key_Lift" }
local KEY_NAME = { Key_Magazine = "Magazine key", Key_Chapel = "Chapel key", Key_Lift = "Lift room key" }

local function keyModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "Key"
	local ring = Props.part(m, {
		Name = "Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 0.55, 0.55),
		CFrame = cf * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = BRASS,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Shank",
		Size = Vector3.new(0.1, 0.1, 0.9),
		CFrame = cf * CFrame.new(0, 0.06, -0.7),
		Color = BRASS,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Bit",
		Size = Vector3.new(0.25, 0.1, 0.22),
		CFrame = cf * CFrame.new(0.12, 0.06, -1.05),
		Color = BRASS,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	return m, ring
end

local function spawnKey(cf: CFrame, item: string): Model
	local m, main = keyModel(cf)
	return pickup(m, main, "Take", KEY_NAME[item] or "Key", function(p)
		Game.Items.give(p, item)
		sfx("KeyJingle", main.Position, { Volume = 0.5 })
		notify(p, (KEY_NAME[item] or "A key") .. ".", AMBER)
		return true
	end)
end

-- The tin of blasting caps (dropped where its carrier died).
local function capsModel(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "BlastingCaps"
	local tin = Props.part(m, {
		Name = "Tin",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.5, 1.1, 1.1),
		CFrame = cf * CFrame.new(0, 0.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(150, 60, 44),
		Material = Enum.Material.CorrodedMetal,
		CanCollide = false,
	})
	Props.part(m, {
		Name = "Lid",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.1, 1.16, 1.16),
		CFrame = cf * CFrame.new(0, 0.53, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = BRASS,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	return m, tin
end

local function spawnCaps(cf: CFrame): Model
	local m, main = capsModel(cf)
	return pickup(m, main, "Take", "Blasting caps", function(p)
		Game.Items.give(p, "Caps")
		sfx("KeyJingle", main.Position, { Volume = 0.3, PlaybackSpeed = 0.7 })
		notify(p, "Blasting caps: one primes the dynamite at the cave-in.", RED)
		advance()
		return true
	end)
end

local function spawnCoins(points: { Vector3 }, n: number)
	local pool = table.clone(points)
	for _ = 1, math.min(n, #pool) do
		local pos = table.remove(pool, math.random(1, #pool)) :: Vector3
		-- An old coin lying in the dirt (nothing hovers down here).
		local ground = Props.floor(pos, 1) or (pos - Vector3.new(0, 1.4, 0))
		local coin = Instance.new("Part")
		coin.Name = "Coin"
		coin.Shape = Enum.PartType.Cylinder
		coin.Size = Vector3.new(0.16, 1.1, 1.1)
		coin.CFrame = CFrame.new(ground + Vector3.new(0, 0.07, 0))
			* CFrame.Angles(math.random() * 0.2, math.random() * 6, math.rad(90))
		coin.Color = Color3.fromRGB(214, 170, 60)
		coin.Material = Enum.Material.Foil
		coin.Reflectance = 0.15
		coin.Anchored = true
		coin.CanCollide = false
		coin.Parent = roundFolder
		CollectionService:AddTag(coin, "Coin")
		local taken = false
		coin.Touched:Connect(function(hit)
			if taken then
				return
			end
			local p = Players:GetPlayerFromCharacter(hit.Parent)
			if p and alive(p) then
				taken = true
				coin:Destroy()
				Game.Round.reward(p, Config.Rewards.Coin, "Coin")
			end
		end)
	end
end

-- Stage text -------------------------------------------------------------------------------------

local function sticksCarried(): number
	local n = 0
	for _, p in Game.Survivors.alivePlayers() do
		n += count(p, "Dynamite")
	end
	return n
end

-- Sticks still in the crate, and sticks lying where someone dropped them.
local function crateLeft(): number
	local n = 0
	for _, st in data.DynamiteCrate.sticks do
		if st.Transparency < 1 then
			n += 1
		end
	end
	return n
end

local function sticksLoose(): number
	local n = 0
	for _, c in roundFolder:GetChildren() do
		if c.Name == "Dynamite" and c:IsA("Model") then
			n += c:GetAttribute("Sticks") or 1
		end
	end
	return n
end

-- Sticks someone still has to fetch (from the crate or off the floor) before the charges can
-- be packed: counted against what's packed and carried, so a group that took one stick of
-- three isn't told it's done.
local function sticksToFetch(): number
	return math.max(0, needSticks - packed - sticksCarried())
end

-- The dynamite job is still open (and there's somewhere left to get sticks from).
local function fetchingSticks(): boolean
	return sticksToFetch() > 0 and (not opened.Store or not opened.Cage or crateLeft() > 0 or sticksLoose() > 0)
end

local function anyoneHas(item: string): boolean
	for _, p in Game.Survivors.alivePlayers() do
		if count(p, item) > 0 then
			return true
		end
	end
	return false
end

-- The charges still want a blasting cap pressed into them.
local function needPrime(): boolean
	return needCaps > 0 and not primed
end

local function suppliesText(): string
	if not found.Crowbar and not found.Magazine then
		return "To blast the cave-in: CROWBAR (WARRENS, follow the chalk), MAGAZINE KEY (CAMP)."
	elseif not found.Crowbar then
		return "Still missing: the CROWBAR, deep in the WARRENS. Follow the chalk arrows."
	end
	return "Still missing: the MAGAZINE KEY. Search the MINERS' CAMP lockers and chests."
end

-- The Store stage's jobs still to do: { short line, where it is }.
local function storeJobs(): { { string } }
	local jobs = {}
	if fetchingSticks() then
		if not opened.Store then
			table.insert(jobs, { "pry open the POWDER STORE", "" })
		elseif not opened.Cage then
			table.insert(jobs, { "unlock the dynamite CAGE", "" })
		elseif crateLeft() > 0 then
			table.insert(jobs, { "take the DYNAMITE", " from the powder store" })
		elseif sticksLoose() > 0 then
			table.insert(jobs, { "pick up the dropped DYNAMITE", "" })
		end
	end
	if not cartMoved then
		table.insert(jobs, { "shift the ORE CART", "" })
	end
	if not found.Wire then
		table.insert(jobs, {
			"find the FUSE WIRE",
			if known.shotlog then " (pool island, grotto or chapel)" else " (the shot-firer's log, JUNCTION)",
		})
	end
	if needPrime() and not found.Caps then
		table.insert(jobs, {
			"find the BLASTING CAPS",
			if known.shotlog then " (junction or foreman's office)" else " (the shot-firer's box, JUNCTION)",
		})
	end
	return jobs
end

local JOB_TITLE = { "ONE JOB LEFT", "TWO JOBS", "THREE JOBS", "FOUR JOBS" }

local function storeTitle(): string
	return JOB_TITLE[#storeJobs()] or "SPLIT UP"
end

-- Kept to two lines: the jobs that are left, with detail once there are fewer of them.
local function storeText(): string
	local jobs = storeJobs()
	if #jobs >= 3 then
		local list = {}
		for _, j in jobs do
			table.insert(list, j[1])
		end
		return "Split up: " .. table.concat(list, ", ") .. "."
	elseif #jobs == 2 then
		return "Still to do: " .. jobs[1][1] .. jobs[1][2] .. "; " .. jobs[2][1] .. jobs[2][2] .. "."
	elseif fetchingSticks() then
		return if not opened.Store
			then "Pry open the POWDER STORE (crowbar), then its cage (MAGAZINE KEY)."
			elseif not opened.Cage then "Unlock the dynamite CAGE in the powder store (MAGAZINE KEY)."
			elseif crateLeft() > 0 then string.format(
				"Take the DYNAMITE from the powder store's cage (%d more stick%s).",
				sticksToFetch(),
				if sticksToFetch() == 1 then "" else "s"
			)
			else "Pick up the dropped DYNAMITE and take it to the cave-in."
	elseif not cartMoved then
		return "Shift the ORE CART: two heave together, or lever it alone with the CROWBAR."
	elseif not found.Wire then
		if not known.shotlog then
			return "Find FUSE WIRE. The shot-firer's log by his box at the JUNCTION says where it's kept."
		end
		return if opened.Chapel
			then "Find the FUSE WIRE: Black Pool island, fungus grotto or chapel."
			else "Find the FUSE WIRE: Black Pool island, grotto or chapel (key: foreman's office)."
	elseif needPrime() and not found.Caps then
		if not known.shotlog then
			return "Find BLASTING CAPS: try the shot-firer's box at the JUNCTION, and read his log."
		end
		return if opened.Office
			then "Find the BLASTING CAPS: JUNCTION shot-firer's box or the FOREMAN'S OFFICE."
			else "Find the BLASTING CAPS: JUNCTION shot-firer's box or the boarded FOREMAN'S OFFICE."
	end
	return "Take the dynamite and fuse wire to the cave-in past the ore cart."
end

local function chargesText(): string
	if packed < needSticks then
		return string.format(
			"Pack DYNAMITE into the cave-in (%d/%d). Then %s",
			packed,
			needSticks,
			if needPrime()
				then "PRIME it with a BLASTING CAP, run the FUSE WIRE back."
				else "run the FUSE WIRE to the PLUNGER."
		)
	elseif needPrime() then
		if anyoneHas("Caps") then
			return "PRIME the charges: press a BLASTING CAP into the dynamite."
		end
		return "The charges need a BLASTING CAP. Bring the dropped tin to the cave-in."
	elseif run.connected then
		return "Wired up. Everyone CLEAR of the cave-in, then push the PLUNGER."
	elseif run.carrier then
		if groupSize() <= 1 then
			return "Walk the wire to the PLUNGER by the junction. Hands full: no light."
		end
		return run.carrier.DisplayName .. " is running the wire to the PLUNGER. Light their way."
	elseif #run.points > 0 then
		return "The spool was dropped. Pick it up, keep walking to the PLUNGER."
	end
	return "Charges ready. Connect the FUSE WIRE, walk it to the PLUNGER by the junction."
end

local function liftTaken(): boolean
	for _, c in boxes.LiftRoom or {} do
		if c.searched then
			return true
		end
	end
	return false
end

local function ladderText(): string
	if laddersFixed < diff.LadderNeeded then
		local loose, carried = 0, 0
		for _, c in roundFolder:GetChildren() do
			if c.Name == "LadderSection" then
				loose += 1
			end
		end
		for _, q in Game.Survivors.alivePlayers() do
			carried += count(q, "Ladder")
		end
		local bits = {}
		if carried > 0 then
			table.insert(bits, string.format("%d being carried", carried))
		end
		if loose > 0 then
			table.insert(bits, if loose == 1 then "one's loose in the mine" else loose .. " loose in the mine")
		end
		if not liftTaken() then
			table.insert(
				bits,
				if opened.Lift
					then "one's in the lift room locker"
					elseif found.Lift then "one's in the LIFT ROOM (you have its key)"
					elseif known.liftKeys then "one's in the locked LIFT ROOM (keys: yard, grotto or chapel)"
					else "there's a notice on the yard's LIFT ROOM"
			)
		end
		return string.format(
			"Bring LADDER sections to the shaft (%d/%d)%s",
			laddersFixed,
			diff.LadderNeeded,
			if #bits > 0 then ": " .. table.concat(bits, ", ") .. "." else "."
		)
	elseif wedged then
		return "Ladder's wedged. Climb up and HOOK it at the top."
	end
	return "Brace the ladder (hold E) while a friend climbs and HOOKS it. Alone? Wedge it (crowbar)."
end

local function ladderTitle(): string
	return if laddersFixed < diff.LadderNeeded then "THE SHAFT" else "BRACE AND CLIMB"
end

-- The HUD's short goal (top left) for a stage as it stands, and the thought that comes with it.
function goalFor(id: string): (string?, string?)
	if id == "WayOut" then
		return "Get to the main shaft (east)",
			"The way we came in is gone. The main shaft's ladder goes up to the old adit."
	elseif id == "Supplies" then
		if not found.Crowbar and not found.Magazine then
			return "Crowbar (warrens) · magazine key (miners' camp)",
				"Rock to the roof. We'll have to blast it: a crowbar from the warrens, the magazine key from the camp."
		elseif not found.Crowbar then
			return "Find the crowbar (warrens: follow the chalk)",
				"Still need that crowbar. The chalk arrows lead into the warrens."
		end
		return "Find the magazine key (miners' camp)", "The magazine key. Somewhere in the miners' camp lockers."
	elseif id == "Store" then
		local jobs = storeJobs()
		if #jobs >= 2 then
			local list = {}
			for _, j in jobs do
				table.insert(list, string.lower(j[1]))
			end
			return "To do: " .. table.concat(list, ", "),
				if groupSize() > 1 then "Too much for one. We should split up." else "One thing at a time."
		elseif fetchingSticks() then
			if not opened.Store then
				return "Pry open the powder store (crowbar)", "The powder store's nailed shut. The crowbar will do it."
			elseif not opened.Cage then
				return "Unlock the dynamite cage (magazine key)", "The dynamite's caged. The magazine key should fit."
			elseif crateLeft() > 0 then
				return string.format("Take the dynamite (%d/%d)", needSticks - sticksToFetch(), needSticks),
					"Careful with these."
			end
			return "Pick up the dropped dynamite", "Somebody dropped the dynamite. Pick it up."
		elseif not cartMoved then
			return "Move the ore cart (two push, or a crowbar)",
				"An ore cart in the way. Two of us could heave it, or the crowbar could lever it."
		elseif not found.Wire then
			if known.shotlog then
				return "Fuse wire: pool island, grotto or chapel",
					"The log says the fuse wire's on the pool island, in the grotto, or the chapel."
			end
			return "Fuse wire: read the log at the junction",
				"Fuse wire. The shot-firer kept a log by his box at the junction."
		elseif needPrime() and not found.Caps then
			if known.shotlog then
				return "Blasting caps: junction or foreman's office", "The charges need blasting caps."
			end
			return "Blasting caps: the junction", "The charges need blasting caps."
		end
		return "Take the dynamite and wire to the cave-in", "That's everything. To the cave-in."
	elseif id == "Charges" then
		if packed < needSticks then
			return string.format("Dynamite into the cave-in (%d/%d)", packed, needSticks), "Pack it in tight."
		elseif needPrime() then
			if anyoneHas("Caps") then
				return "Prime the charges (a blasting cap)", "Now a blasting cap in the charge."
			end
			return "Bring the blasting caps to the cave-in", "The charges need a blasting cap."
		elseif run.connected then
			return "Get clear, then push the plunger", "It's wired. Everyone back, then the plunger."
		elseif run.carrier then
			return if groupSize() <= 1
				then "Walk the wire to the plunger (junction)"
				else "Light the way: the wire to the plunger",
				"Run the wire back to the plunger by the junction."
		elseif #run.points > 0 then
			return "Pick up the dropped spool", "The spool's down. Pick it up and keep going."
		end
		return "Connect the fuse wire, walk it to the plunger", "Charges set. Now the wire, back to the plunger."
	elseif id == "Blast" then
		return "Get clear of the cave-in", "Fire in the hole."
	elseif id == "Ladder" then
		if laddersFixed < diff.LadderNeeded then
			local hint = ""
			if not liftTaken() then
				hint = if opened.Lift
					then " · one in the lift room locker"
					elseif found.Lift then " · one in the lift room (you have its key)"
					elseif known.liftKeys then " · lift room keys: yard, grotto or chapel"
					else " · a notice on the lift room"
			end
			return string.format("Ladder sections to the shaft (%d/%d)%s", laddersFixed, diff.LadderNeeded, hint),
				"The blast brought the shaft's ladder down. We need sections to rebuild it."
		elseif wedged then
			return "Climb up and hook the ladder", "It's wedged. Up, and hook it at the top."
		end
		return "Brace the ladder while a friend climbs (alone: wedge it)",
			"Someone has to hold it while the other climbs."
	elseif id == "Escape" then
		return "Climb to the old adit", "It's hooked. Climb!"
	end
	return nil, nil
end

-- The middle of everyone still in it (nil: nobody).
local function groupMiddle(): Vector3?
	local sum, n = Vector3.zero, 0
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			sum += r.Position
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

local function posOf(v: any): Vector3?
	if typeof(v) == "Vector3" then
		return v
	elseif typeof(v) == "CFrame" then
		return v.Position
	elseif typeof(v) == "Instance" then
		if v:IsA("BasePart") then
			return v.Position
		elseif v:IsA("Model") then
			return v:GetPivot().Position
		end
	end
	return nil
end

-- A job that could be in one of a few places gets ONE marker: the place still worth a look
-- (one of its containers unsearched) nearest the group. `places`: { marker target }.
local function bestPlace(places: { any }, list: { any }?): any
	local open: { any } = {}
	if list then
		-- keep only places with something unsearched near them (each container → its nearest place)
		local keep: { [number]: boolean } = {}
		for _, c in list do
			if not c.searched then
				local bi, bd = nil, math.huge
				for i, pl in places do
					local pp = posOf(pl)
					if pp then
						local d = (pp - c.part.Position).Magnitude
						if d < bd then
							bi, bd = i, d
						end
					end
				end
				if bi then
					keep[bi] = true
				end
			end
		end
		for i, pl in places do
			if keep[i] then
				table.insert(open, pl)
			end
		end
	end
	if #open == 0 then
		open = places
	end
	local mid = groupMiddle()
	if not mid or #open <= 1 then
		return open[1]
	end
	local best, bestD = open[1], math.huge
	for _, pl in open do
		local pp = posOf(pl)
		if pp and (pp - mid).Magnitude < bestD then
			best, bestD = pl, (pp - mid).Magnitude
		end
	end
	return best
end

-- Something a survivor dropped that's still needed (and still lying there).
local function droppedNeeded(d: { model: Model, what: string, who: string }): boolean
	if not d.model.Parent or escaping then
		return false
	end
	local n = d.model.Name
	if n == "Crowbar" then
		return not hooked and not wedged
	elseif n == "Dynamite" then
		return not blasted and packed < needSticks
	elseif n == "BlastingCaps" then
		return needPrime() and not blasted
	elseif n == "FuseWire" then
		return not run.connected and not blasted
	elseif n == "LadderSection" then
		return laddersFixed < diff.LadderNeeded
	elseif d.what == "Magazine key" then
		return not opened.Cage
	elseif d.what == "Chapel key" then
		return not opened.Chapel and not found.Wire
	elseif d.what == "Lift room key" then
		return not opened.Lift and not liftTaken()
	end
	return true
end

local MAX_MARKERS = 5

-- Where the HUD markers point (Nights.setMarkers), mirroring the stage text: the PLACE to go,
-- never the loot hidden there (the Warrens' mouth, not the crowbar at the end of the chalk).
-- One marker per job (a job with a few possible places marks the nearest one still worth a
-- look), plus up to two things a dead friend dropped; never more than MAX_MARKERS.
function where(stage: string): { any }
	local out: { any } = {}
	local up = Vector3.new(0, 3, 0)
	local function add(v: any)
		if v ~= nil and #out < MAX_MARKERS then
			table.insert(out, v)
		end
	end
	-- What was dropped first: it's what's holding a job up.
	local shown = 0
	for _, d in dropped do
		if shown < 2 and droppedNeeded(d) then
			add(d.model)
			shown += 1
		end
	end
	local P = data.Places
	if stage == "WayOut" then
		add(data.Cart.position + Vector3.new(0, 4, 0))
	elseif stage == "Supplies" then
		if not found.Crowbar then
			add(P.WarrensMouth and P.WarrensMouth + up)
		end
		if not found.Magazine then
			add(P.Camp and P.Camp + up)
		end
	elseif stage == "Store" then
		if fetchingSticks() then
			if not opened.Store then
				add(data.StoreBoards.position)
			elseif not opened.Cage then
				add(data.Areas.Cage.door)
			elseif crateLeft() > 0 then
				add(data.DynamiteCrate.position + up)
			end
		end
		if not cartMoved then
			add(data.Cart.position + Vector3.new(0, 4, 0))
		end
		if not found.Wire and not known.shotlog then
			add(P.ShotFirer and P.ShotFirer + up) -- (his log says where)
		elseif not found.Wire then
			add(bestPlace({
				data.WireSpot.Position + up,
				P.Grotto and P.Grotto + up,
				if opened.Chapel or anyoneHas("Key_Chapel")
					then P.Chapel and P.Chapel + up
					else data.Areas.Doors.Chapel.door,
			}, boxes.Wire))
		end
		if needPrime() and not found.Caps and not known.shotlog then
			add(P.ShotFirer and P.ShotFirer + up)
		elseif needPrime() and not found.Caps then
			add(bestPlace({
				P.ShotFirer and P.ShotFirer + up,
				if opened.Office then P.Office and P.Office + up else data.OfficeBoards.position,
			}, boxes.Caps))
		end
	elseif stage == "Charges" then
		if not run.carrier and not run.connected and #run.points > 0 then
			add(roundFolder:FindFirstChild("FuseWire")) -- the spool, where the runner let go
		end
		add(if run.carrier or run.connected then data.Plunger.position + up else data.CaveIn.face)
		if needPrime() and not anyoneHas("Caps") then
			add(roundFolder:FindFirstChild("BlastingCaps")) -- the dropped tin
		end
	elseif stage == "Ladder" then
		if laddersFixed < diff.LadderNeeded then
			add(data.Ladder.base)
			if not liftTaken() then
				add(data.Areas.Doors.Lift.door)
			end
		else
			add(if wedged then data.Ladder.hook.Parent else data.Ladder.base)
		end
	elseif stage == "Escape" then
		table.clear(out)
		add(data.Ladder.zone)
	end
	-- (dupes: the dropped tin can be both)
	local seen, uniq = {}, {}
	for _, v in out do
		if not seen[v] then
			seen[v] = true
			table.insert(uniq, v)
		end
	end
	return uniq
end

-- The HUD's second line: what's lying where somebody fell (or left), else a hint that's worth
-- knowing at this point (the optional office, who's running the wire).
function sideText(stage: string): string?
	if stage == "None" or stage == "Escape" or stage == "Blast" or stage == "WayOut" then
		return nil
	end
	local byWho: { [string]: { string } } = {}
	local order = {}
	for _, d in dropped do
		if droppedNeeded(d) then
			if not byWho[d.who] then
				byWho[d.who] = {}
				table.insert(order, d.who)
			end
			if not table.find(byWho[d.who], d.what) then
				table.insert(byWho[d.who], d.what)
			end
		end
	end
	if #order > 0 then
		local who = order[1]
		local list = byWho[who]
		return string.format(
			"Lying where %s fell: %s%s",
			who,
			string.lower(table.concat(list, ", ")),
			if #order > 1 then " (and more)" else "."
		)
	end
	if
		stage == "Store"
		and found.Crowbar
		and known.shotlog
		and not opened.Office
		and (not found.Wire or (needPrime() and not found.Caps))
	then
		return "The foreman's office is boarded up (crowbar): the chapel key and spare caps."
	end
	return nil
end

-- Works out the stage (and its text) from what's been done. The Blast and Escape stages are set
-- directly; everything else follows from here.
function advance()
	local st = Objectives.stage
	if st == "None" or st == "Blast" or st == "Escape" then
		return
	end
	if blasted then
		setStage("Ladder", ladderText(), ladderTitle())
	elseif not known.caveIn then
		setStage("WayOut", WAYOUT_TEXT, "THE WAY UP")
	elseif not (found.Crowbar and found.Magazine) then
		setStage("Supplies", suppliesText(), "CANDLELIGHT")
	elseif #storeJobs() > 0 then
		setStage("Store", storeText(), storeTitle())
	else
		setStage("Charges", chargesText(), "CAVE-IN")
	end
end

-- Boards ------------------------------------------------------------------------------------------

local function resetBoards(b: Map.Boards)
	for _, pl in b.planks do
		pl.part.Anchored = true
		pl.part.CanCollide = true
		pl.part.CFrame = pl.home
		pl.part.AssemblyLinearVelocity = Vector3.zero
	end
	b.blocker.Parent = homeParent[b.blocker]
	b.prompt.Enabled = true
end

local function openBoards(b: Map.Boards, by: Player?)
	if opened[b.name] then
		return
	end
	opened[b.name] = true
	openGate(b.name) -- its rounds (and its hiding places) now take in what's behind the boards
	b.prompt.Enabled = false
	b.blocker.Parent = nil
	local my = token
	for _, pl in b.planks do
		local part = pl.part
		local out = flat(pl.home.Position - b.position)
		out = if out.Magnitude > 0.05 then out.Unit else Vector3.zAxis
		part.Anchored = false
		part.AssemblyLinearVelocity = out * rand(6, 14) + Vector3.new(rand(-3, 3), rand(3, 9), rand(-3, 3))
		part.AssemblyAngularVelocity = Vector3.new(rand(-6, 6), rand(-6, 6), rand(-6, 6))
		task.delay(4, function()
			if my == token and part.Parent then
				part.Anchored = true
				part.CanCollide = false
			end
		end)
	end
	sfx("N2Boards", b.position, { Volume = 1.4 })
	sfx("N2Splinter", b.position, { Volume = 1.2 })
	Game.Noise.emit(b.position, 95, "Boards")
	drawMonster(b.position, by)
end

-- The ore cart -------------------------------------------------------------------------------------

local function resetCart()
	local cart = data.Cart
	Game.Motion.snap(cart.model, cart.home)
	if cart.ore then
		cart.ore.Transparency = 0
	end
	cart.blocker.Parent = homeParent[cart.blocker]
	cart.prompt.Enabled = true
end

local function moveCart(by: { Player })
	if cartMoved then
		return
	end
	cartMoved = true
	local cart = data.Cart
	cart.prompt.Enabled = false
	cart.blocker.Parent = nil
	table.clear(heaving)
	sfx("N2CartScrape", cart.position, { Volume = 1.5 })
	Game.Noise.emit(cart.position, 90, "Cart")
	openGate("Cart")
	drawMonster(cart.position, by[1])
	local my = token
	-- Tipped on each client (server/Motion), so the heavy cart doesn't stutter over.
	Game.Motion.move(cart.model, cart.tipped, 1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.spawn(function()
		task.wait(1.2)
		if my ~= token then
			return
		end
		if cart.ore then
			cart.ore.Transparency = 1
		end
		Props.rubble(roundFolder, cart.position + Vector3.new(2, 0, 2.5), 7, 2.2, 0.9)
		sfx("N2CartCrash", cart.position, { Volume = 1.6 })
		sfx("N2Rocks", cart.position, { Volume = 1.1 })
		release("cart", { cart.position + Vector3.new(3, 0, 1) }, 1, 2, "Something boils out of the spilled ore.")
	end)
	local names = {}
	for _, p in by do
		table.insert(names, p.DisplayName)
		Game.Round.reward(p, REWARD.Cart, "Ore cart")
	end
	Game.Nights.feed((if #names > 0 then table.concat(names, " and ") else "Someone") .. " tipped the ore cart over.")
	notify(nil, "The ore cart crashes over. The way to the cave-in is clear.", AMBER)
	advance()
end

-- Two (or more) pairs of hands on it at once, for long enough.
local function tickCart()
	if cartMoved or next(heaving) == nil then
		return
	end
	-- (a Studio ghost partner counts as a second pair of hands)
	local who, starts = {}, {}
	for p, began in heaving do
		local r = rootOf(p)
		if not alive(p) or not r or (r.Position - data.Cart.position).Magnitude > 13 then
			heaving[p] = nil
		else
			table.insert(who, p)
			table.insert(starts, began)
		end
	end
	if ghost.heave > 0 and #who > 0 then
		table.insert(starts, ghost.heave)
	end
	if #starts >= 2 then
		table.sort(starts)
		if os.clock() - starts[2] >= diff.CartHeaveTime then
			moveCart(who)
		end
	elseif #who == 1 and os.clock() - starts[1] > 2.4 then
		say(
			"heave" .. who[1].UserId,
			7,
			who[1],
			"Too heavy for one. Get a friend to heave, or lever it with the CROWBAR.",
			AMBER
		)
	end
end

-- Charges, wire and plunger ------------------------------------------------------------------------

local function chargeAt(): Vector3
	return data.CaveIn.face + Vector3.new(1.6, -2.75, 0)
end

local function showCharges()
	local old = roundFolder:FindFirstChild("Charges")
	if old then
		old:Destroy()
	end
	if packed <= 0 or blasted then
		return
	end
	-- Sticks bundled at the foot of the heap, a brass cap for the wire.
	local m = Instance.new("Model")
	m.Name = "Charges"
	local base = CFrame.new(data.CaveIn.face + Vector3.new(1.3, -2.1, 0)) * CFrame.Angles(0, 0, math.rad(70))
	for i = 1, packed do
		Props.part(m, {
			Name = "Stick",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.6, 0.36, 0.36),
			CFrame = base * CFrame.new(0, 0, (i - (packed + 1) / 2) * 0.37),
			Color = Color3.fromRGB(176, 40, 30),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	if not needPrime() then
		-- the blasting cap pressed into the bundle, two leg wires for the fuse wire
		Props.part(m, {
			Name = "Cap",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.4, 0.26, 0.26),
			CFrame = base * CFrame.new(0.95, 0, 0),
			Color = Color3.fromRGB(150, 112, 52),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		for i = -1, 1, 2 do
			Props.part(m, {
				Name = "Leg",
				Size = Vector3.new(0.5, 0.05, 0.05),
				CFrame = base * CFrame.new(1.38, 0, i * 0.06),
				Color = if i < 0 then Color3.fromRGB(160, 40, 34) else Color3.fromRGB(40, 60, 120),
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
	m.Parent = roundFolder
end

local function refreshCaveIn()
	local pr = data.CaveIn.prompt
	local wiring = packed >= needSticks and not needPrime() and not run.connected and #run.points == 0
	pr.Enabled = not (blasted or pushed) and (packed < needSticks or needPrime() or wiring)
	if packed < needSticks then
		pr.ActionText = "Pack dynamite"
		pr.HoldDuration = 1.2
		pr:SetAttribute("N2Need", "Dynamite")
	elseif needPrime() then
		pr.ActionText = "Prime charges"
		pr.HoldDuration = 1.6
		pr:SetAttribute("N2Need", "Caps")
	elseif wiring then
		pr.ActionText = "Connect fuse wire"
		pr.HoldDuration = 1
		pr:SetAttribute("N2Need", "FuseWire")
	end
end

local function pack(p: Player)
	if blasted or pushed or packed >= needSticks then
		return
	end
	local n = math.min(count(p, "Dynamite"), needSticks - packed)
	if n <= 0 or not Game.Items.take(p, "Dynamite", n) then
		return
	end
	packed += n
	showCharges()
	local at = data.CaveIn.face
	sfx("N2Rocks", at, { Volume = 0.5, PlaybackSpeed = 1.4 })
	Game.Noise.emit(at, 30, "Pack", p)
	Game.Round.reward(p, REWARD.Plant * n, "Dynamite")
	Game.Nights.feed(string.format("%s packed dynamite (%d/%d).", p.DisplayName, packed, needSticks))
	if packed >= needSticks and needPrime() then
		notify(
			nil,
			if count(p, "Caps") > 0
				then "Packed. Now PRIME it with a BLASTING CAP."
				else "Packed. It won't fire without a BLASTING CAP.",
			RED
		)
	elseif packed >= needSticks then
		notify(nil, "Packed. Now connect the FUSE WIRE and walk it to the PLUNGER.", RED)
	else
		notify(p, string.format("Packed. %d more stick(s) needed.", needSticks - packed), AMBER)
	end
	refreshCaveIn()
	advance()
end

-- A blasting cap pressed into the packed sticks: careful work, quietly done.
local function prime(p: Player)
	if blasted or pushed or packed < needSticks or not needPrime() then
		return
	end
	if not Game.Items.take(p, "Caps") then
		return
	end
	primed = true
	showCharges()
	sfx("N2Clank", data.CaveIn.face, { Volume = 0.35, PlaybackSpeed = 1.6 })
	Game.Round.reward(p, REWARD.Plant, "Primed")
	Game.Nights.feed(p.DisplayName .. " primed the charges.")
	notify(nil, "Primed. Connect the FUSE WIRE, walk it to the PLUNGER by the junction.", RED)
	refreshCaveIn()
	advance()
end

function setRunAttrs()
	roundFolder:SetAttribute("WireBy", if run.carrier then run.carrier.UserId else 0)
	roundFolder:SetAttribute("WireEnd", run.points[#run.points])
end

local function laySegment(a: Vector3, b: Vector3, index: number)
	local d = b - a
	if d.Magnitude < 0.05 or not run.folder then
		return
	end
	Props.part(run.folder, {
		Name = "Wire" .. index,
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(d.Magnitude + 0.05, 0.08, 0.08),
		CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(42, 36, 30),
		Material = Enum.Material.Fabric,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

local function addPoint(at: Vector3)
	local last = run.points[#run.points]
	table.insert(run.points, at)
	if last then
		run.length += (at - last).Magnitude
		laySegment(last, at, #run.points)
	end
end

local function startRun(p: Player)
	if
		run.connected
		or run.carrier
		or #run.points > 0
		or packed < needSticks
		or needPrime()
		or count(p, "FuseWire") == 0
	then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "FuseWireRun"
	folder.Parent = roundFolder
	run.folder = folder
	run.points = {}
	run.length = 0
	run.warned = false
	addPoint(chargeAt())
	run.carrier = p
	Game.Items.equip(p, "FuseWire")
	setRunAttrs()
	sfx("N2Clank", data.CaveIn.face, { Volume = 0.7 })
	notify(p, "Wire's on. Walk it to the PLUNGER by the junction. Hands full: no light.", AMBER)
	notifyOthers(p, p.DisplayName .. " is running the fuse wire. Light their way.", AMBER)
	refreshCaveIn()
	advance()
end

-- The carrier let go (died, or put the spool down to hold something else).
local function dropSpool(at: Vector3?, text: string?)
	local p = run.carrier
	run.carrier = nil
	if p then
		Game.Items.take(p, "FuseWire")
		if text then
			notify(p, text, AMBER)
		end
	end
	if at then
		addPoint(at)
	end
	local last = run.points[#run.points]
	if last and not run.connected then
		spawnSpool(CFrame.new(last), true)
	end
	setRunAttrs()
	advance()
end

local function tickRun()
	local p = run.carrier
	if not p then
		return
	end
	local r = rootOf(p)
	if not alive(p) or not r then
		dropSpool(nil)
		return
	end
	local foot = Props.floor(r.Position, 1) or (r.Position - Vector3.new(0, 3, 0))
	if Game.Items.equipped(p) ~= "FuseWire" or count(p, "FuseWire") == 0 then
		dropSpool(foot, "Spool down. Pick it up to carry on.")
		return
	end
	local pts = run.points
	-- Walking back along it takes up the slack.
	while #pts >= 2 and (foot - pts[#pts - 1]).Magnitude < 2.2 do
		local seg = run.folder and run.folder:FindFirstChild("Wire" .. #pts)
		if seg then
			seg:Destroy()
		end
		run.length -= (pts[#pts] - pts[#pts - 1]).Magnitude
		table.remove(pts)
	end
	local d = (foot - pts[#pts]).Magnitude
	if d >= 3 then
		if run.length + d > 150 then
			if not run.warned then
				run.warned = true
				notify(p, "Spool's run dry. Walk back along the wire for slack.", AMBER)
			end
		else
			addPoint(foot)
		end
	end
	setRunAttrs()
end

local function connectWire(p: Player)
	local pl = data.Plunger
	addPoint(pl.terminal)
	run.connected = true
	run.carrier = nil
	Game.Items.take(p, "FuseWire")
	setRunAttrs()
	sfx("N2Clank", pl.terminal, { Volume = 0.9 })
	Game.Round.reward(p, REWARD.Run, "Wired up")
	Game.Nights.feed(p.DisplayName .. " wired up the plunger.")
	pl.prompt.ActionText = "Push the plunger"
	pl.prompt.HoldDuration = 0.8
	pl.prompt:SetAttribute("N2Need", nil)
	notify(nil, "Wired up. Everyone CLEAR of the cave-in, then push the PLUNGER.", RED)
	advance()
end

local function resetPlunger()
	local pl = data.Plunger
	for _, mv in pl.moving do
		mv.part.CFrame = mv.home
	end
	pl.prompt.Enabled = true
	pl.prompt.ActionText = "Connect fuse wire"
	pl.prompt.HoldDuration = 1
	pl.prompt:SetAttribute("N2Need", "FuseWire")
end

-- Ladder ------------------------------------------------------------------------------------------

local function showLadder(n: number)
	for i, s in data.Ladder.sections do
		for _, p in s:GetChildren() do
			if p:IsA("BasePart") then
				p.Transparency = if i <= n then (p:GetAttribute("Home") or 0) else 1
			end
		end
	end
end

local function ladderSecure(): boolean
	if wedged or hooked or ghost.brace then
		return true
	end
	for p in bracing do
		if alive(p) then
			return true
		end
	end
	return false
end

local function refreshLadder()
	local lp, hook = data.Ladder.prompt, data.Ladder.hook
	if hooked or escaping then
		lp.Enabled = false
		hook.Enabled = false
	elseif laddersFixed < diff.LadderNeeded then
		lp.Enabled = true
		lp.ActionText = "Fix ladder"
		lp.HoldDuration = 1.5
		lp:SetAttribute("N2Need", "Ladder")
		lp:SetAttribute("N2AltEquip", nil)
		hook.Enabled = false
	elseif not wedged then
		-- Bracing = holding E for as long as they climb.
		lp.Enabled = true
		lp.ActionText = "Brace the ladder"
		lp.HoldDuration = 40
		lp:SetAttribute("N2Need", nil)
		lp:SetAttribute("N2AltEquip", "Crowbar")
		lp:SetAttribute("N2AltAction", "Wedge it (crowbar)")
		lp:SetAttribute("N2AltHold", diff.WedgeTime)
		hook.Enabled = true
	else
		lp.Enabled = false
		hook.Enabled = true
	end
end

-- Stages ----------------------------------------------------------------------------------------

local function startEscape()
	if escaping then
		return
	end
	escaping = true
	data.Ladder.truss.Parent = data.Ladder.zone.Parent
	refreshLadder()
	setStage("Escape", "It's hooked! CLIMB to the old adit before the shaft comes down!", "CLIMB")
	local shaft = Shared.Layout.Shaft
	sfx("N2Quake", shaft + Vector3.new(0, 20, 0), { Volume = 1.6 })
	Net.Event:FireAllClients("N2Quake", 1.2)
	Game.Monster.setEnraged(true)
	Game.Monster.hunt(data.Ladder.base)
	local my = token
	-- Out once you reach the adit.
	task.spawn(function()
		while my == token and escaping do
			for _, p in Game.Survivors.alivePlayers() do
				local r = rootOf(p)
				if r then
					local z = data.Ladder.zone
					local lp = z.CFrame:PointToObjectSpace(r.Position)
					if
						math.abs(lp.X) < z.Size.X / 2
						and math.abs(lp.Y) < z.Size.Y / 2
						and math.abs(lp.Z) < z.Size.Z / 2
					then
						Game.Nights.escape(p, data.Ladder.top, ESCAPE_TEXT, "N2ShaftWind")
					end
				end
			end
			task.wait(0.2)
		end
	end)
	-- The countdown; the shaft shakes harder as it runs out.
	task.spawn(function()
		local remaining = diff.EscapeTime
		while remaining > 0 and my == token do
			Game.Nights.setTimer(remaining, true)
			if remaining % 15 == 0 or remaining <= 10 then
				Net.Event:FireAllClients("N2Quake", if remaining <= 10 then 1 else 0.5)
				sfx("N2RockDrop", shaft + Vector3.new(rand(-6, 6), rand(10, 40), rand(-6, 6)), { Volume = 1.2 })
			end
			task.wait(1)
			remaining -= 1
		end
		if my ~= token then
			return
		end
		Game.Nights.setTimer(0)
		escaping = false
		-- Nobody gets back up from this (or their death card would promise a respawn).
		Game.Round.lastCall()
		sfx("N2Avalanche", shaft + Vector3.new(0, 10, 0), { Volume = 3 })
		Net.Event:FireAllClients("N2Quake", 2.5)
		for _, p in Game.Survivors.alivePlayers() do
			Game.Nights.feed(p.DisplayName .. " was buried alive in Widow's Reach.")
			Game.Survivors.ripApart(p)
		end
		task.delay(1.5, function()
			if my == token then
				Game.Round.checkEnd(true)
			end
		end)
	end)
end

local function fixLadder(p: Player)
	local have = count(p, "Ladder")
	local need = diff.LadderNeeded - laddersFixed
	if have <= 0 or need <= 0 then
		return
	end
	local n = math.min(have, need)
	Game.Items.take(p, "Ladder", n)
	laddersFixed += n
	showLadder(laddersFixed)
	Game.Round.reward(p, REWARD.Ladder * n, "Ladder")
	sfx("N2LadderFix", data.Ladder.base, { Volume = 1.2 })
	Game.Noise.emit(data.Ladder.base, 50, "Ladder", p)
	drawMonster(data.Ladder.base, p)
	if laddersFixed >= diff.LadderNeeded then
		Game.Nights.feed(p.DisplayName .. " fixed the ladderway.")
		-- Climbable now, but it won't stay put on its own.
		data.Ladder.truss.Parent = data.Ladder.zone.Parent
		notify(
			nil,
			if groupSize() > 1
				then "Ladder's whole but it rocks. One BRACES its foot while another climbs."
				else "Ladder's whole but it rocks. Wedge its foot with the CROWBAR, then climb.",
			AMBER
		)
	else
		Game.Nights.feed(
			string.format("%s fixed a ladder section (%d/%d).", p.DisplayName, laddersFixed, diff.LadderNeeded)
		)
	end
	refreshLadder()
	advance()
end

local function wedge(p: Player)
	if wedged or hooked or laddersFixed < diff.LadderNeeded then
		return
	end
	wedged = true
	Game.Items.take(p, "Crowbar")
	local m = crowbarModel(
		CFrame.new(data.Ladder.base + Vector3.new(0.8, -2.7, -1.9)) * CFrame.Angles(math.rad(-28), math.rad(80), 0)
	)
	m.Parent = roundFolder
	sfx("N2Clank", data.Ladder.base, { Volume = 1.1, PlaybackSpeed = 0.8 })
	Game.Noise.emit(data.Ladder.base, 45, "Wedge", p)
	drawMonster(data.Ladder.base, p)
	Game.Round.reward(p, REWARD.Brace, "Wedged the ladder")
	Game.Nights.feed(p.DisplayName .. " wedged the ladder with the crowbar.")
	notify(nil, "Ladder's wedged. Climb up and HOOK it at the top.", AMBER)
	refreshLadder()
	advance()
end

-- Short-lived lights for a cutscene (the mine is otherwise too dark to frame anything), gone
-- after `life` seconds. A `fade` light dims to nothing over that time (fire, a flash).
type CutLight = { at: Vector3, color: Color3, range: number, brightness: number, fade: boolean? }
local function cutLights(list: { CutLight }, life: number)
	local made = {}
	for i, c in list do
		local holder = Props.part(roundFolder, {
			Name = "CutLight" .. i,
			Size = Vector3.new(0.3, 0.3, 0.3),
			CFrame = CFrame.new(c.at),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
		})
		holder:SetAttribute("Floating", true)
		local l = Instance.new("PointLight")
		l.Color = c.color
		l.Range = c.range
		l.Brightness = c.brightness
		l.Shadows = false
		l.Parent = holder
		CollectionService:AddTag(holder, Game.Nights.CUTSCENE_ONLY) -- (a skipped opening clears it)
		if c.fade then
			TweenService:Create(l, TweenInfo.new(life * 0.8, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		end
		table.insert(made, holder)
	end
	task.delay(life, function()
		for _, h in made do
			h:Destroy()
		end
	end)
end

local function hookLadder(p: Player)
	if hooked or laddersFixed < diff.LadderNeeded then
		return
	end
	hooked = true
	local at = data.Ladder.hook.Parent :: BasePart
	sfx("N2Lever", at.Position, { Volume = 1 })
	sfx("N2Clank", at.Position, { Volume = 1.1 })
	Game.Round.reward(p, REWARD.Hook, "Hooked the ladder")
	for q in bracing do
		if q ~= p and alive(q) then
			Game.Round.reward(q, REWARD.Brace, "Braced the ladder")
		end
	end
	table.clear(bracing)
	Game.Nights.feed(p.DisplayName .. " hooked the ladder to the adit.")
	local col = data.Ladder.column
	local top = Vector3.new(col.X, data.Ladder.topY, col.Z)
	setStage("Escape", "It's hooked!", "CLIMB")
	-- Cold light down the shaft from the adit, so the climb can be seen at all.
	local DIM = Color3.fromRGB(140, 160, 200)
	cutLights({
		{ at = col + Vector3.new(2.5, 10, 2.5), color = DIM, range = 24, brightness = 0.9 },
		{ at = col + Vector3.new(2.5, 24, 2.5), color = DIM, range = 24, brightness = 0.9 },
		{ at = top + Vector3.new(2, 3, 3), color = DIM, range = 22, brightness = 1 },
	}, 7.5)
	local len = Game.Nights.cutscene({
		{
			from = CFrame.lookAt(col + Vector3.new(5, 2, 5), col + Vector3.new(0, 20, 0)),
			to = CFrame.lookAt(col + Vector3.new(4, 5, 4), top),
			time = 3.4,
			fov = 58,
			text = "The ladder holds. For now.",
			sound = "N2Rope",
		},
		{
			from = CFrame.lookAt(top + Vector3.new(3, 3, 4), col),
			to = CFrame.lookAt(top + Vector3.new(2.5, 2, 3.5), col + Vector3.new(0, 6, 0)),
			time = 3,
			fov = 66,
			shake = 0.035,
			text = "Then the shaft starts to come down. CLIMB.",
			sound = "N2Quake",
		},
	})
	local my = token
	task.delay(len, function()
		if my == token then
			startEscape()
		end
	end)
end

-- Anyone up an unsecured ladder for long gets thrown off it.
local function tickLadder(dt: number)
	if hooked or laddersFixed < diff.LadderNeeded then
		table.clear(climbing)
		return
	end
	local col = data.Ladder.column
	for p in bracing do
		local r = rootOf(p)
		if not alive(p) or not r or (r.Position - data.Ladder.base).Magnitude > 11 or r.Position.Y > col.Y + 7 then
			bracing[p] = nil
		end
	end
	local secure = ladderSecure()
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		local up = false
		if r then
			local rel = r.Position - col
			up = math.abs(rel.X) < 3.5
				and rel.Z > -2
				and rel.Z < 4.5
				and rel.Y > 8
				and r.Position.Y < data.Ladder.topY - 0.5
		end
		if not up then
			climbing[p] = nil
			continue
		end
		climbing[p] = (climbing[p] or 0) + dt
		if secure or climbing[p] < diff.LadderKick then
			continue
		end
		climbing[p] = nil
		local at = (r :: BasePart).Position
		sfx("N2Creak", at, { Volume = 1.4, PlaybackSpeed = 0.8 })
		sfx("N2Rope", at, { Volume = 0.8, PlaybackSpeed = 1.3 })
		Game.Noise.emit(at, 50, "Ladder", p)
		knockdown(p, Vector3.new(0, 10, 24), 2.2, "The ladder kicks out from under you!")
		notify(
			p,
			if groupSize() > 1
				then "It kicked out! Someone must BRACE its foot (hold E) while you climb."
				else "It kicked out! Wedge its foot with the CROWBAR first.",
			RED
		)
	end
end

local function blast()
	if blasted then
		return
	end
	blasted = true
	local ci = data.CaveIn
	local at = ci.face + Vector3.new(2, 0, 0)
	ci.blocker.Parent = nil
	refreshCaveIn()
	for _, name in { "Charges", "FuseWireRun" } do
		local old = roundFolder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	run.folder = nil
	Game.Nights.setTimer(0)
	sfx("N2Blast", at, { Volume = 3, RollOffMaxDistance = 900 })
	sfx("N2Avalanche", at + Vector3.new(8, 0, 0), { Volume = 2.2 })
	Net.Event:FireAllClients("N2Blast", at)
	Game.Noise.emit(at, 700, "Blast")
	-- The rubble goes everywhere, then settles.
	local my = token
	for _, pr in ci.parts do
		local part = pr.part
		local away = part.Position - at
		away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
		part.Anchored = false
		part.CanCollide = true
		part.AssemblyLinearVelocity = (away + Vector3.new(0.6, 0.5, 0)).Unit * rand(28, 64)
		part.AssemblyAngularVelocity = Vector3.new(rand(-10, 10), rand(-10, 10), rand(-10, 10))
		task.delay(rand(3.5, 4.5), function()
			if my == token and part.Parent then
				part.Anchored = true
				part.CanCollide = false
			end
		end)
	end
	local floored: { { p: Player, push: Vector3 } } = {}
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			local off = r.Position - at
			local d = off.Magnitude
			if d < 9 and not p:GetAttribute("Hidden") then
				Game.Nights.feed(p.DisplayName .. " didn't get clear of the blast.")
				Game.Survivors.ripApart(p, at)
			elseif d < 26 then
				local away = flat(off)
				away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
				table.insert(floored, { p = p, push = away * (66 - d * 1.6) * 0.35 + Vector3.new(0, 12, 0) })
			end
		end
	end
	openGate("Shaft")
	-- The shaft was full of them: they're there when the dust clears (the cutscene shows them).
	local group = groupSize()
	release(
		"shaft",
		data.Nests.Shaft,
		2,
		math.min(5, 2 + math.floor(group / 2)),
		if group > 1 then "Blindlings in the shaft! Cover whoever braces the ladder." else "Blindlings in the shaft!",
		0.2
	)
	local shaft = Shared.Layout.Shaft + Vector3.new(0, 2, 0)
	-- The blast's own fire for the first shot; a little cold light leaking down the shaft from
	-- the adit for the rest (it's how they'd see the way up at all).
	local DIM = Color3.fromRGB(140, 160, 200)
	cutLights({
		{
			at = at + Vector3.new(-7, 1, 0),
			color = Color3.fromRGB(255, 140, 60),
			range = 36,
			brightness = 5,
			fade = true,
		},
		{ at = shaft + Vector3.new(0, 22, -4), color = DIM, range = 30, brightness = 0.9 },
		{ at = shaft + Vector3.new(0, 44, -6), color = DIM, range = 30, brightness = 0.8 },
		{ at = shaft + Vector3.new(0, 7, 3), color = DIM, range = 18, brightness = 0.5 },
	}, 11)
	local len = Game.Nights.cutscene({
		{
			from = CFrame.lookAt(at + Vector3.new(-24, 2.5, 4), at + Vector3.new(0, 2, 0)),
			to = CFrame.lookAt(at + Vector3.new(-19, 2.2, 3), at + Vector3.new(2, 2, 0)),
			time = 3,
			fov = 62,
			shake = 0.06,
			text = "The cave-in comes apart.",
		},
		{
			from = CFrame.lookAt(shaft + Vector3.new(-10, 2, 8), shaft + Vector3.new(0, 30, -4)),
			to = CFrame.lookAt(shaft + Vector3.new(-8, 2, 6), shaft + Vector3.new(0, 60, -6)),
			time = 4,
			fov = 56,
			shake = 0.01,
			text = "Beyond: the main shaft. Far above, the old adit. The ladder's rotted through.",
			sound = "N2ShaftWind",
			volume = 0.6,
		},
		{
			from = CFrame.lookAt(shaft + Vector3.new(9, 2.5, -9), shaft + Vector3.new(0, 0.5, 5)),
			to = CFrame.lookAt(shaft + Vector3.new(7, 2.2, -7), shaft + Vector3.new(0, 0.5, 6)),
			time = 2.8,
			fov = 50,
			text = "And the shaft was not empty.",
			sound = "N2BlindShriek",
		},
	})
	-- Everything down here heard that. It hunts (enraged: faster, smelling out whoever's
	-- nearest) for a while, then settles into checking every hiding place on its rounds, and
	-- now and then wanders over to listen near one of you: never safe again, but a long
	-- ladder hunt isn't a straight chase. It's enraged for good once the shaft comes down.
	task.delay(1.5, function()
		if my == token and Game.Monster.state() ~= "Inactive" then
			Game.Monster.hunt(at)
		end
	end)
	task.delay(1.5 + (diff.BlastRageTime or 75), function()
		if my ~= token or escaping or hooked then
			return
		end
		diff.MonsterRoamsOutside = true
		Game.Monster.setEnraged(false)
		while my == token and not escaping do
			task.wait(rand(38, 55))
			if my ~= token or escaping or Game.Monster.state() ~= "Patrol" then
				continue
			end
			local open = {}
			for _, q in Game.Survivors.alivePlayers() do
				if not q:GetAttribute("Hidden") and rootOf(q) then
					table.insert(open, q)
				end
			end
			local q = open[math.random(1, math.max(1, #open))]
			local r = q and rootOf(q)
			if r then
				Game.Monster.investigate(r.Position + Vector3.new(rand(-4, 4), 0, rand(-4, 4)))
			end
		end
	end)
	task.delay(len + 0.4, function()
		if my ~= token then
			return
		end
		for _, f in floored do
			if alive(f.p) then
				knockdown(f.p, f.push, 2.2, "The blast floors you. Your ears ring.")
			end
		end
		if escaping or hooked then
			return
		end
		notify(nil, "The MAIN SHAFT is open. Something heard that.", RED)
		setStage("Ladder", ladderText(), ladderTitle())
	end)
end

local function pushPlunger(p: Player)
	if pushed or blasted or not run.connected then
		return
	end
	pushed = true
	local pl = data.Plunger
	pl.prompt.Enabled = false
	for _, mv in pl.moving do
		mv.part.CFrame = mv.home * CFrame.new(0, -1.1, 0)
	end
	sfx("N2Lever", pl.position, { Volume = 1.2 })
	-- The wire fizzes all the way to the charges.
	local charges = roundFolder:FindFirstChild("Charges")
	local cap = charges and charges:FindFirstChild("Cap")
	if cap then
		local hiss = Instance.new("Sound")
		hiss.Name = "Fuse"
		hiss.SoundId = Shared.Sounds.N2Fuse
		hiss.Looped = true
		hiss.Volume = 1
		hiss.RollOffMaxDistance = 90
		hiss.Parent = cap
		hiss:Play()
		local fx = Instance.new("ParticleEmitter")
		fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		fx.Color = ColorSequence.new(Color3.fromRGB(255, 210, 130), Color3.fromRGB(255, 120, 40))
		fx.LightEmission = 1
		fx.Size = NumberSequence.new(0.18, 0)
		fx.Lifetime = NumberRange.new(0.2, 0.5)
		fx.Speed = NumberRange.new(3, 7)
		fx.SpreadAngle = Vector2.new(60, 60)
		fx.Rate = 60
		fx.Acceleration = Vector3.new(0, -20, 0)
		fx.Parent = cap
		local glow = Instance.new("PointLight")
		glow.Color = Color3.fromRGB(255, 160, 70)
		glow.Range = 9
		glow.Brightness = 1.4
		glow:SetAttribute("Flicker", 0.8)
		CollectionService:AddTag(glow, "FlameLight")
		glow.Parent = cap
	end
	Game.Nights.feed(p.DisplayName .. " pushed the plunger.")
	notify(nil, "FIRE IN THE HOLE!", RED)
	setStage("Blast", "Get CLEAR of the cave-in!", "FIRE IN THE HOLE")
	local my = token
	task.spawn(function()
		local remaining = diff.FuseTime or 3
		while remaining > 0 and my == token do
			Game.Nights.setTimer(remaining, true)
			task.wait(1)
			remaining -= 1
		end
		if my == token then
			blast()
		end
	end)
end

-- Sharing light ------------------------------------------------------------------------------------
-- A prompt on every survivor (G: F is the flashlight key): a friend with a lit candle lights
-- theirs from it, or one with battery to spare hands some over. Clients only show it when
-- there's something to share.

local function share(helper: Player, target: Player)
	if helper == target or not alive(helper) or not alive(target) or Objectives.stage == "None" then
		return
	end
	local hr, tr = rootOf(helper), rootOf(target)
	if not hr or not tr or (hr.Position - tr.Position).Magnitude > 10 or target:GetAttribute("Hidden") then
		return
	end
	if
		helper:GetAttribute("CandleLit")
		and count(helper, "Candle") > 0
		and count(target, "Candle") > 0
		and not target:GetAttribute("CandleLit")
	then
		local mp = monsterPos()
		if mp and (mp - tr.Position).Magnitude < 16 then
			notify(helper, "The flame won't take. It's too cold here.", COLD)
			return
		end
		if Hazards.inBadAir(tr.Position) then
			notify(helper, "The flame won't take. The air's bad here.", COLD)
			return
		end
		setCandle(target, true)
		sprintFor[target] = 0
		sfx("N2Match", tr.Position, { Volume = 0.3, PlaybackSpeed = 1.6 })
		notify(target, helper.DisplayName .. " lights your candle from theirs.", AMBER)
		notify(helper, "You light " .. target.DisplayName .. "'s candle.", AMBER)
		Game.Round.reward(helper, REWARD.Share, "Shared light")
		return
	end
	local hb, tb = helper:GetAttribute("Battery") or 0, target:GetAttribute("Battery") or 0
	local give = math.floor(math.min(diff.ShareBattery or 20, hb - 10, Config.BatteryMax - tb))
	if hb >= 30 and give >= 5 then
		helper:SetAttribute("Battery", hb - give)
		target:SetAttribute("Battery", tb + give)
		sfx("N2Click2", tr.Position, { Volume = 0.45, PlaybackSpeed = 1.7 })
		notify(target, string.format("%s hands you some battery (+%d%%).", helper.DisplayName, give), AMBER)
		notify(helper, string.format("You hand %s %d%% of your battery.", target.DisplayName, give), AMBER)
		Game.Round.reward(helper, REWARD.Share, "Shared battery")
		return
	end
	notify(helper, "Nothing to share right now.", AMBER)
end

local function addSharePrompt(p: Player)
	local r = rootOf(p)
	if not r then
		return
	end
	local old = r:FindFirstChild("N2Share")
	if old then
		old:Destroy()
	end
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "N2Share"
	pr.ActionText = "Share light"
	pr.ObjectText = p.DisplayName
	pr.HoldDuration = 0.6
	pr.MaxActivationDistance = 7
	pr.RequiresLineOfSight = false
	pr.KeyboardKeyCode = Enum.KeyCode.G
	pr.GamepadKeyCode = Enum.KeyCode.DPadDown
	pr.UIOffset = Vector2.new(0, -40)
	pr:SetAttribute("N2Share", p.UserId)
	pr.Parent = r
	pr.Triggered:Connect(function(helper)
		share(helper, p)
	end)
end

-- Item use ------------------------------------------------------------------------------------------

local function useCandle(p: Player)
	local r = rootOf(p)
	if not r then
		return
	end
	if p:GetAttribute("CandleLit") then
		setCandle(p, false)
		sfx("N2Snuff", r.Position, { Volume = 0.5 })
		return
	end
	local mp = monsterPos()
	if mp and (mp - r.Position).Magnitude < 16 then
		sfx("N2Match", r.Position, { Volume = 0.6, PlaybackSpeed = 1.3 })
		notify(p, "The match won't catch. Something is breathing on it.", COLD)
		return
	end
	if Hazards.inBadAir(r.Position) then
		sfx("N2Match", r.Position, { Volume = 0.5, PlaybackSpeed = 1.5 })
		notify(p, "The match flares blue and dies. Bad air: get out first.", COLD)
		return
	end
	setCandle(p, true)
	sprintFor[p] = 0
	sfx("N2Match", r.Position, { Volume = 0.8 })
	Game.Noise.emit(r.Position, 18, "Match", p)
end

local function useDynamite(p: Player)
	local r = rootOf(p)
	if not r then
		return
	end
	if blasted then
		notify(p, "The way's already open. Keep it.", AMBER)
	elseif pushed then
		notify(p, "It's about to go. RUN!", RED)
	elseif (r.Position - data.CaveIn.face).Magnitude < 14 then
		if packed < needSticks then
			pack(p)
		else
			notify(p, "Plenty packed already. Hang onto it.", AMBER)
		end
	else
		notify(p, "Not here: the cave-in by the MAIN SHAFT.", AMBER)
	end
end

local function useCaps(p: Player)
	local r = rootOf(p)
	if not r then
		return
	end
	if not needPrime() or blasted then
		notify(p, "Already primed. Keep the spares away.", AMBER)
	elseif (r.Position - data.CaveIn.face).Magnitude < 14 then
		if packed < needSticks then
			notify(p, "Pack the DYNAMITE first. The cap goes in last.", AMBER)
		else
			prime(p)
		end
	else
		notify(p, "Prime the packed dynamite at the CAVE-IN by the main shaft.", AMBER)
	end
end

-- Held props ------------------------------------------------------------------------------------------

local function propCandle(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -1.0, -0.1) else CFrame.new(0, -0.22, -0.12)
	local _, part = Game.Items.prop(character, "Candle", hand, grip * Game.Items.UP)
	local tin = Color3.fromRGB(62, 58, 54)
	local wax = Color3.fromRGB(214, 200, 170)
	local cyl = Enum.PartType.Cylinder
	part("Dish", Vector3.new(0.06, 0.62, 0.62), CFrame.new(-0.04, 0, 0), tin, Enum.Material.CorrodedMetal, cyl)
	part("Ring", Vector3.new(0.05, 0.24, 0.09), CFrame.new(-0.02, 0, 0.36), tin, Enum.Material.CorrodedMetal)
	part("Wax", Vector3.new(0.5, 0.2, 0.2), CFrame.new(0.24, 0, 0), wax, Enum.Material.SmoothPlastic, cyl)
	part("Puddle", Vector3.new(0.05, 0.3, 0.3), CFrame.new(0.01, 0, 0.02), wax, Enum.Material.SmoothPlastic, cyl)
	part(
		"Wick",
		Vector3.new(0.08, 0.025, 0.025),
		CFrame.new(0.52, 0, 0),
		Color3.fromRGB(20, 18, 16),
		Enum.Material.Fabric
	)
	local flame = part(
		"Flame",
		Vector3.new(0.2, 0.085, 0.085),
		CFrame.new(0.63, 0, 0),
		Color3.fromRGB(255, 140, 50),
		Enum.Material.Neon
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = flame
	local light = Instance.new("PointLight")
	light.Name = "CandleLight"
	light:SetAttribute("Manual", true)
	light.Color = Color3.fromRGB(255, 166, 88)
	light.Range = 16
	light.Brightness = 1.6
	light.Shadows = false
	light.Enabled = false
	light.Parent = flame
	-- the short warm core around the hand (client/Nights/Night2 drives both)
	local glow = Instance.new("PointLight")
	glow.Name = "CandleGlow"
	glow:SetAttribute("Manual", true)
	glow.Color = light.Color
	glow.Range = 7
	glow.Brightness = 0.6
	glow.Shadows = false
	glow.Enabled = false
	glow.Parent = flame
end

local function propCrowbar(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)
	local _, part = Game.Items.prop(character, "Crowbar", hand, grip * Game.Items.UP)
	local iron = Color3.fromRGB(66, 44, 36)
	part(
		"Shaft",
		Vector3.new(3, 0.2, 0.2),
		CFrame.new(0.8, 0, 0),
		iron,
		Enum.Material.CorrodedMetal,
		Enum.PartType.Cylinder
	)
	part(
		"Hook",
		Vector3.new(0.75, 0.2, 0.2),
		CFrame.new(2.45, 0, 0.25) * CFrame.Angles(0, math.rad(-55), 0),
		iron,
		Enum.Material.CorrodedMetal,
		Enum.PartType.Cylinder
	)
	part(
		"Claw",
		Vector3.new(0.4, 0.07, 0.26),
		CFrame.new(2.7, 0, 0.6) * CFrame.Angles(0, math.rad(-100), 0),
		Color3.fromRGB(80, 60, 50),
		Enum.Material.Metal
	)
end

local function propDynamite(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -1.0, 0) else CFrame.new(0, -0.28, 0)
	local _, part = Game.Items.prop(character, "Dynamite", hand, grip * Game.Items.UP)
	part(
		"Stick",
		Vector3.new(1.4, 0.34, 0.34),
		CFrame.new(0.3, 0, 0),
		Color3.fromRGB(176, 40, 30),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	part(
		"Paper",
		Vector3.new(0.5, 0.35, 0.35),
		CFrame.new(0.3, 0, 0),
		Color3.fromRGB(200, 186, 150),
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	part(
		"Wick",
		Vector3.new(0.45, 0.05, 0.05),
		CFrame.new(1.15, 0, 0.05) * CFrame.Angles(0, math.rad(-20), 0),
		Color3.fromRGB(60, 56, 50),
		Enum.Material.Fabric
	)
end

local function propLadder(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -1.0, 0) else CFrame.new(0, -0.3, 0)
	local _, part = Game.Items.prop(character, "Ladder", hand, grip * Game.Items.UP)
	for _, s in { -0.55, 0.55 } do
		part("Rail", Vector3.new(3.2, 0.16, 0.16), CFrame.new(0.9, 0, s), C.Timber, Enum.Material.Wood)
	end
	for i = 0, 2 do
		part("Rung", Vector3.new(0.12, 0.1, 1.2), CFrame.new(0.1 + i * 1.0, 0, 0), C.TimberDark, Enum.Material.Wood)
	end
end

local function propSpool(character: Model, hand: BasePart, isR6: boolean)
	local grip = if isR6 then CFrame.new(0, -1.0, -0.2) else CFrame.new(0, -0.3, -0.2)
	local _, part = Game.Items.prop(character, "FuseWire", hand, grip * Game.Items.UP)
	local cyl = Enum.PartType.Cylinder
	local axis = CFrame.Angles(0, math.rad(90), 0)
	part(
		"Drum",
		Vector3.new(0.6, 0.62, 0.62),
		CFrame.new(0.15, 0, 0) * axis,
		Color3.fromRGB(46, 40, 34),
		Enum.Material.Fabric,
		cyl
	)
	for _, z in { -0.33, 0.33 } do
		part("Flange", Vector3.new(0.08, 0.82, 0.82), CFrame.new(0.15, 0, z) * axis, C.Timber, Enum.Material.Wood, cyl)
	end
end

-- Prompts ------------------------------------------------------------------------------------------
-- The server's prompt text is the "you have what it takes" version, and N2Need / N2Equip /
-- N2AltEquip attributes say what that is. Clients show "Inspect" (no hold) while you don't, or the
-- alternative action while you hold the alt tool (client/Nights/Night2). The server re-checks
-- everything, and times tool holds itself.

local function wireBoards(b: Map.Boards, office: boolean)
	b.prompt.ActionText = "Pry open"
	b.prompt.HoldDuration = 3.2
	b.prompt:SetAttribute("N2Equip", "Crowbar")
	b.prompt.PromptButtonHoldBegan:Connect(function(p)
		if Game.Items.equipped(p) == "Crowbar" and alive(p) and not opened[b.name] then
			beginHold(p, b.prompt, b.position, 60, "N2Pry")
		end
	end)
	b.prompt.PromptButtonHoldEnded:Connect(function(p)
		endHold(p, b.prompt)
	end)
	b.prompt.Triggered:Connect(function(p)
		if not alive(p) or opened[b.name] or Objectives.stage == "None" then
			return
		end
		if Game.Items.equipped(p) ~= "Crowbar" then
			notify(
				p,
				if count(p, "Crowbar") > 0
					then "Hold your CROWBAR (it's on your hotbar)."
					else "Nailed shut. You need something to pry it.",
				AMBER
			)
			return
		end
		if heldFor(p, b.prompt) < 2.4 then
			return
		end
		openBoards(b, p)
		Game.Round.reward(p, REWARD.Boards, "Pried open")
		if office then
			Game.Nights.feed(p.DisplayName .. " pried open the foreman's office.")
			release("office", { data.Nests.Office }, 1, 2, "Pale things skitter out of the foreman's office.")
		else
			Game.Nights.feed(p.DisplayName .. " pried open the powder store.")
			advance()
		end
	end)
end

local function wireCart()
	local cart = data.Cart
	local pr = cart.prompt
	pr:SetAttribute("N2AltEquip", "Crowbar")
	pr:SetAttribute("N2AltAction", "Lever it over")
	pr:SetAttribute("N2AltHold", diff.CartLeverTime)
	pr.PromptButtonHoldBegan:Connect(function(p)
		if not alive(p) or cartMoved or Objectives.stage == "None" then
			return
		end
		if Game.Items.equipped(p) == "Crowbar" then
			beginHold(p, pr, cart.position, 75, "N2CartDrag", 2.6)
		else
			heaving[p] = os.clock()
			sfx("N2Rocks", cart.position, { Volume = 0.5, PlaybackSpeed = 0.8 })
			if next(heaving, next(heaving)) ~= nil then
				sfx("N2CartScrape", cart.position, { Volume = 0.8, PlaybackSpeed = 0.75 })
			end
		end
	end)
	pr.PromptButtonHoldEnded:Connect(function(p)
		heaving[p] = nil
		endHold(p, pr)
	end)
	pr.Triggered:Connect(function(p)
		if cartMoved or not alive(p) or Objectives.stage == "None" then
			return
		end
		if Game.Items.equipped(p) == "Crowbar" then
			if heldFor(p, pr) >= diff.CartLeverTime - 1.2 then
				moveCart({ p })
			end
		else
			heaving[p] = nil
		end
	end)
end

local function wirePrompts()
	wireBoards(data.StoreBoards, false)
	wireBoards(data.OfficeBoards, true)
	wireCart()

	local crate = data.DynamiteCrate
	crate.prompt.Triggered:Connect(function(p)
		if not alive(p) or Objectives.stage == "None" then
			return
		end
		local stick: BasePart? = nil
		for _, s in crate.sticks do
			if s.Transparency < 1 then
				stick = s
				break
			end
		end
		if not stick then
			notify(p, "Empty. Nothing left but sawdust.", AMBER)
			return
		end
		stick.Transparency = 1
		Game.Items.give(p, "Dynamite")
		sfx("N2Crate", crate.position, { Volume = 0.9 })
		notify(p, string.format("Dynamite (%d carried): for the cave-in past the ore cart.", count(p, "Dynamite")), RED)
		advance()
	end)

	local ci = data.CaveIn
	ci.prompt.Triggered:Connect(function(p)
		if not alive(p) or Objectives.stage == "None" or blasted or pushed then
			return
		end
		if packed < needSticks then
			if count(p, "Dynamite") > 0 then
				pack(p)
			else
				notify(
					p,
					string.format("Solid rock. It'll take dynamite: %d more stick(s).", needSticks - packed),
					AMBER
				)
			end
		elseif needPrime() then
			if count(p, "Caps") > 0 then
				prime(p)
			else
				notify(
					p,
					"Packed, but it needs a BLASTING CAP: shot-firer's box (junction) or foreman's office.",
					AMBER
				)
			end
		elseif count(p, "FuseWire") > 0 then
			startRun(p)
		else
			notify(p, "Packed. Someone bring the FUSE WIRE.", AMBER)
		end
	end)

	local pl = data.Plunger
	pl.prompt.Triggered:Connect(function(p)
		if not alive(p) or Objectives.stage == "None" or blasted or pushed then
			return
		end
		if run.connected then
			pushPlunger(p)
		elseif run.carrier == p then
			connectWire(p)
		elseif count(p, "FuseWire") > 0 then
			notify(
				p,
				if packed < needSticks
					then "Pack the cave-in first, then run the wire back here."
					else "Connect the wire at the charges, then walk it back here.",
				AMBER
			)
		else
			notify(p, "A blasting plunger. It needs FUSE WIRE run back from the charges.", AMBER)
		end
	end)

	local lp = data.Ladder.prompt
	lp.PromptButtonHoldBegan:Connect(function(p)
		if not alive(p) or laddersFixed < diff.LadderNeeded or hooked or wedged then
			return
		end
		if Game.Items.equipped(p) == "Crowbar" then
			beginHold(p, lp, data.Ladder.base, 70, "N2Scrape", 1.8)
		else
			bracing[p] = os.clock()
			sfx("N2Rope", data.Ladder.base, { Volume = 0.5 })
			say("brace" .. p.UserId, 6, p, "Bracing. Keep holding E while they climb.", AMBER)
			say("braced", 10, nil, p.DisplayName .. " is bracing the ladder. CLIMB!", AMBER)
		end
	end)
	lp.PromptButtonHoldEnded:Connect(function(p)
		bracing[p] = nil
		endHold(p, lp)
	end)
	lp.Triggered:Connect(function(p)
		if not alive(p) or Objectives.stage == "None" then
			return
		end
		if laddersFixed < diff.LadderNeeded then
			if count(p, "Ladder") > 0 then
				fixLadder(p)
			else
				notify(
					p,
					string.format(
						"The ladder's rotted through. It needs %d more section(s).",
						diff.LadderNeeded - laddersFixed
					),
					AMBER
				)
			end
		elseif Game.Items.equipped(p) == "Crowbar" then
			if heldFor(p, lp) >= diff.WedgeTime - 1.2 then
				wedge(p)
			end
		else
			bracing[p] = nil
			notify(p, "Your arms give out. Brace again if anyone's climbing.", AMBER)
		end
	end)

	data.Ladder.hook.Triggered:Connect(function(p)
		if alive(p) and Objectives.stage ~= "None" then
			hookLadder(p)
		end
	end)
end

-- Ticking: sprint guttering, wading, the co-op checks ----------------------------------------------

-- Keys and the fuse wire come out of containers: notice whoever's carrying one first.
local FINDS = {
	{ item = "FuseWire", flag = "Wire", reward = "Wire", what = "the FUSE WIRE" },
	{ item = "Key_Magazine", flag = "Magazine", reward = "Key", what = "the MAGAZINE KEY" },
	{ item = "Key_Chapel", flag = "Chapel", reward = "Key", what = "the CHAPEL KEY" },
	{ item = "Key_Lift", flag = "Lift", reward = "Key", what = "the LIFT ROOM KEY" },
	{ item = "Caps", flag = "Caps", reward = "Key", what = "the BLASTING CAPS" },
}
local function checkFinds()
	local any = false
	for _, f in FINDS do
		if not (found :: any)[f.flag] then
			for _, p in Game.Survivors.alivePlayers() do
				if count(p, f.item) > 0 then
					(found :: any)[f.flag] = true
					any = true
					Game.Round.reward(p, REWARD[f.reward], "Found " .. string.lower(f.what))
					Game.Nights.feed(p.DisplayName .. " found " .. f.what .. ".")
					notifyOthers(p, p.DisplayName .. " has " .. f.what .. ".", AMBER)
					break
				end
			end
		end
	end
	if any then
		advance()
	end
end

-- Someone's got as far as the cave-in (the ore cart off its rails before it): the way up is shut,
-- and Tom's chalk on the wall by the cart says what it'll take.
local function findCaveIn(p: Player)
	if known.caveIn then
		return
	end
	known.caveIn = true
	Game.Round.reward(p, REWARD.Key, "Found the main shaft")
	Game.Nights.feed(p.DisplayName .. " found the way to the main shaft caved in.")
	notify(nil, p.DisplayName .. " reached the main shaft drift. Caved in, rock to the roof.", PAPER)
	advance()
	local my = token
	task.delay(1.5, function()
		if my ~= token then
			return
		end
		notify(
			nil,
			"Tom's chalk by the cart: \"NO WAY THROUGH. STORE'S NAILED UP. BAR IN THE WARRENS. MAG KEY AT CAMP.\"",
			PAPER
		)
		task.delay(5, function()
			if my == token then
				notify(
					nil,
					"Blasting it takes caps and fuse wire too. The shot-firer kept his box at the JUNCTION.",
					AMBER
				)
			end
		end)
	end)
end

local function checkCaveIn()
	if known.caveIn then
		return
	end
	local cart, face = data.Cart.position, data.CaveIn.face
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if
			r
			and not p:GetAttribute("InCutscene")
			and (
				(flat(r.Position - cart).Magnitude < CAVEIN_SEEN and math.abs(r.Position.Y - cart.Y) < 10)
				or (r.Position - face).Magnitude < 22
			)
		then
			findCaveIn(p)
			return
		end
	end
end

local ladderRefresh = 0
-- Arriving somewhere -----------------------------------------------------------------------------------
-- A thought, once per player per place per round, on getting to one of the mine's places: what
-- the place is like, and (once more, when it's the place for what you're after) what's worth
-- searching there now (the magazine key's in the camp, the crowbar down the warrens' chalk...). And once a round, whoever comes up to the
-- chapel door before it's unlocked hears something shuffling about behind it.
local function placeThought(p: Player, place: string, text: string?)
	if not text then
		return
	end
	local had = thoughtsHad[p]
	if not had then
		had = {}
		thoughtsHad[p] = had
	end
	if not had[place] then
		had[place] = true
		Net.Event:FireClient(p, "Thought", text)
	end
end

local function wireHere(): boolean
	return Objectives.stage == "Store" and not found.Wire and known.shotlog
end

local PLACE_RANGE: { [string]: number } = {
	Camp = 20,
	WarrensMouth = 9,
	Junction = 12,
	Store = 12,
	Pool = 22,
	Grotto = 18,
	Office = 10,
	Yard = 18,
	Teeth = 18,
}

-- What you think arriving at `place` now, and which thought that is: a place's plain line once,
-- and (separately) its "worth searching" line once, when it's the place for what you're after.
local function placeLine(place: string): (string?, string?)
	local stage = Objectives.stage
	if place == "Camp" then
		if stage == "Supplies" and not found.Magazine then
			return "The miners' camp. Lockers, footlockers, their bags. The magazine key has to be in one of them.",
				"key"
		end
		return "Bunks, a cold stove, plates still on the table. They lived down here, at the end.", "plain"
	elseif place == "WarrensMouth" then
		if stage == "Supplies" and not found.Crowbar then
			return "The warrens. Every tunnel looks the same. Tom's chalk arrows should lead me to the crowbar.",
				"crowbar"
		end
		return "Low tunnels, all alike. I'll keep to the chalk.", "plain"
	elseif place == "Junction" then
		if stage == "Store" and not known.shotlog then
			return "The junction. The shot-firer kept his box here, and his log.", "log"
		end
		return "Four ways off this junction, and every one of them dark.", "plain"
	elseif place == "Store" then
		return "Crates of old powder, all nailed shut. Only the caged one matters.", "plain"
	elseif place == "Pool" then
		if wireHere() then
			return "The Black Pool. If the fuse wire's on the island, I'll have to wade. Slowly.", "wire"
		end
		return "Black water, dead still. Wading through that won't be quiet.", "plain"
	elseif place == "Grotto" then
		if wireHere() then
			return "The grotto. If the fuse wire's here, it's with the geologist's things.", "wire"
		elseif stage == "Ladder" and known.liftKeys and not found.Lift and not opened.Lift then
			return "The grotto. One of the lift room keys could be down here.", "liftkey"
		end
		return "Pale fungus glowing on the rock. It's almost beautiful down here.", "plain"
	elseif place == "Office" then
		if not found.Chapel and not opened.Chapel then
			return "The foreman's office. If he kept the chapel key, it's in his desk or his files.", "key"
		end
		return "The foreman's office. Sealed from outside, like they wanted something kept in.", "plain"
	elseif place == "Yard" then
		if stage == "Ladder" and not liftTaken() and not opened.Lift then
			if found.Lift then
				return "The lift room's here. I have its key.", "haskey"
			end
			return "The shaft yard, and the lift room. Locked. Its keys could be anywhere down here.", "locked"
		end
		return "Lift gear rusted solid. Nobody's worked this yard in years.", "plain"
	elseif place == "Teeth" then
		return "Rock hanging low like teeth. Something's rustling up there in the dark. I'll keep my light off the roof.",
			"plain"
	end
	return nil, nil
end

local function placeThoughts(p: Player, pos: Vector3)
	if Objectives.stage == "None" or p:GetAttribute("InCutscene") then
		return
	end
	for place, range in PLACE_RANGE do
		local at = data.Places[place]
		if at and (at - pos).Magnitude < range then
			local text, which = placeLine(place)
			if text and which then
				placeThought(p, place .. ":" .. which, text)
			end
		end
	end
	-- The chapel door, still locked: something in there, moving about.
	local cd = data.Areas.Doors.Chapel
	if not chapelHeard and not opened.Chapel and cd and (cd.door.Position - pos).Magnitude < 9 then
		chapelHeard = true
		sfx("N2Scrape", cd.door.Position, { Volume = 0.55, PlaybackSpeed = 0.6, RollOffMaxDistance = 40 })
		task.delay(1.6, function()
			if cd.door.Parent then
				sfx("MonsterStep", cd.door.Position, { Volume = 0.5, PlaybackSpeed = 0.7, RollOffMaxDistance = 36 })
			end
		end)
		placeThought(p, "ChapelDoor", "Something's moving behind this door. Slow. Shuffling.")
	end
end

local function tickPlayers(dt: number)
	checkFinds()
	checkCaveIn()
	-- The stage line counts things lying about / carried, and the markers pick the nearest place
	-- worth a look: keep them current (cheap, ~1 Hz; Nights only rebuilds markers that changed).
	ladderRefresh += dt
	if ladderRefresh > 1 then
		ladderRefresh = 0
		advance()
	end
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if not r then
			continue
		end
		-- Running with a candle blows it out.
		if p:GetAttribute("CandleLit") and Game.Items.equipped(p) == "Candle" and p:GetAttribute("Sprinting") then
			sprintFor[p] = (sprintFor[p] or 0) + dt
			if sprintFor[p] > 3.5 then
				snuff(p, "sprint")
			end
		else
			sprintFor[p] = math.max(0, (sprintFor[p] or 0) - dt * 0.5)
		end
		placeThoughts(p, r.Position)
		-- Wading carries.
		local v = r.AssemblyLinearVelocity
		if Map.inWater(r.Position) and Vector3.new(v.X, 0, v.Z).Magnitude > 2 and not p:GetAttribute("Hidden") then
			local t = os.clock()
			if t - (splashAt[p] or 0) > 0.5 then
				splashAt[p] = t
				local radius = if p:GetAttribute("Sprinting") then 85 elseif p:GetAttribute("Crouching") then 30 else 55
				Game.Noise.emit(r.Position, radius, "Splash", p)
			end
		end
	end
	tickCart()
	tickRun()
	tickLadder(dt)
	Hazards.tick(dt)
end

-- Searching -----------------------------------------------------------------------------------------

local LORE = {
	"A photo of the No. 9 crew, fourteen men. A thumb of wax over every face.",
	"Dozens of candle stubs, burned to nothing. They smell of fat, not wax.",
	"A pay packet, never opened. Dated 3rd October.",
	"A rosary, its beads glued together with drips of tallow.",
	"Pencilled: 'He can't stand electric light. Keep your flashlight for his face.'",
	"A tin of spent matches. AMOS scratched into the lid, over and over.",
	"A child's drawing: a very tall man in a shirt and tie at the bottom of the shaft. Smiling.",
	"Chalked names on a slate. All but the last crossed out.",
	"Lamp check No. 112. Men hung theirs on the board coming up. Nobody hung this one.",
	"A rail-man's union card: Thomas Hale. TOM scratched beside it.",
	"Half a pasty, hard as stone. Something chewed the wax paper, not the pasty.",
	"Shot-firer's chit: 'Caps signed out: 6. Returned: 0.' The rest is tallow.",
	"Fool's gold, worn smooth in someone's pocket.",
	"A tin cup marked W. PRICE. Old tallow in the bottom, with toothmarks.",
	"Thirteen lamp checks on a wire loop. The fourteenth hook is bent straight.",
	"A hymn-book page. Every 'light' is scratched out.",
	"Tom, on a fag packet: 'Tins on wires across the ways. If they rattle and it isn't you, hide.'",
	"An empty canary cage, its door wired shut from outside.",
	"Chalk on a slate: 'DON'T RUN UNDER THE BAD ROOF. NOISE BRINGS IT DOWN.'",
	"A pay slip. Deductions: candles, 4d. Candles, 4d. Candles, 4d. Candles...",
	"Tom, shaky: 'Something stood up in the Black Pool when I splashed. It wore Price's boots.'",
	"Chalk on a slate: 'BATS IN THE BIG CAVERN. SHINE A LAMP AT THEM AND THEY COME DOWN.'",
}

local function wireSearch()
	local S = Game.Search
	for _, c in data.Areas.Containers do
		-- Every search makes a noise: lockers and crates bang, carts grind, bags barely rustle.
		local lab = string.lower(c.label)
		local noise = c.noise
			or (
				if string.find(lab, "locker")
						or string.find(lab, "cabinet")
						or string.find(lab, "crate")
					then 18
					elseif string.find(lab, "bag") or string.find(lab, "satchel") or string.find(lab, "sack") then 10
					else 13
			)
		local handle = S.container(
			c.part,
			{ group = "Night2", label = c.label, time = c.time, noise = noise, lid = c.lid, lidOpen = c.lidOpen }
		)
		for tag in c.tags do
			local list = boxes[tag]
			if not list then
				list = {}
				boxes[tag] = list
			end
			table.insert(list, handle)
		end
	end
	for _, n in data.Areas.Notes do
		local pr = newPrompt(n.part, "Read", n.title, 0, 6)
		pr.Triggered:Connect(function(p)
			if alive(p) then
				sfx("Rummage", n.part.Position, { Volume = 0.2, PlaybackSpeed = 1.5 })
				notify(p, n.title .. ': "' .. n.text .. '"', PAPER)
				-- (What it tells them: the HUD can ask for it now.)
				if n.title == SHOTLOG and not known.shotlog and Objectives.stage ~= "None" then
					known.shotlog = true
					notifyOthers(p, p.DisplayName .. " read the shot-firer's log: where the caps and wire are.", AMBER)
					advance()
				elseif n.title == LIFT_NOTICE and not known.liftKeys and Objectives.stage ~= "None" then
					known.liftKeys = true
					advance()
				end
			end
		end)
	end
	local ad = data.Areas.Doors
	doors.Chapel = S.door(ad.Chapel.door, ad.Chapel.hinge, {
		group = "Night2",
		key = "Key_Chapel",
		label = ad.Chapel.label,
		angle = ad.Chapel.angle,
		lockedText = "Locked: CHAPEL. The foreman kept the key.",
		onUnlock = function(p: Player)
			if Objectives.stage == "None" then
				return
			end
			opened.Chapel = true
			openGate("Chapel")
			Game.Round.reward(p, REWARD.Key, "Unlocked the chapel")
			Game.Nights.feed(p.DisplayName .. " unlocked the miners' chapel.")
			-- The No. 9 men they locked in here, still standing before the keeper's candles.
			Miners.chapel(groupSize())
			notify(p, "Every altar candle is lit. Figures stand before it. None of them turns round.", COLD)
			notifyOthers(p, p.DisplayName .. " opened the CHAPEL, east of the Black Pool.", AMBER)
			advance()
		end,
	})
	doors.Lift = S.door(ad.Lift.door, ad.Lift.hinge, {
		group = "Night2",
		key = "Key_Lift",
		label = ad.Lift.label,
		angle = ad.Lift.angle,
		lockedText = "Locked. LIFT CONTROL: AUTHORISED MEN ONLY.",
		onUnlock = function(p: Player)
			if Objectives.stage == "None" then
				return
			end
			opened.Lift = true
			-- The lift-man never left his levers.
			Miners.lift()
			-- The locker can only be searched once the door is open (its prompt reaches
			-- through the hut wall otherwise).
			for _, c in boxes.LiftRoom or {} do
				c.prompt.Enabled = not c.searched
			end
			Game.Round.reward(p, REWARD.Key, "Unlocked the lift room")
			Game.Nights.feed(p.DisplayName .. " unlocked the lift room.")
			notifyOthers(p, p.DisplayName .. " opened the LIFT ROOM in the shaft yard.", AMBER)
			advance()
		end,
	})
	local cage = data.Areas.Cage
	doors.Cage = S.door(cage.door, cage.hinge, {
		group = "Night2",
		key = "Key_Magazine",
		label = cage.label,
		angle = cage.angle,
		oneWay = true,
		lockedText = "Padlocked dynamite cage. It needs the MAGAZINE KEY.",
		onUnlock = function(p: Player)
			if Objectives.stage == "None" then
				return
			end
			opened.Cage = true
			data.DynamiteCrate.prompt.Enabled = true
			Game.Round.reward(p, REWARD.Cage, "Unlocked the magazine")
			Game.Nights.feed(p.DisplayName .. " unlocked the dynamite cage.")
			notify(p, "The cage swings open. The DYNAMITE crate's inside.", RED)
			advance()
		end,
	})
end

-- This round's loot: the keys and the wire in one of a few likely places each, then batteries,
-- loose change, notes and the odd nest of something scattered through everything else.
local function fillLoot(group: number)
	local S = Game.Search
	S.fillAmong(boxes.Camp or {}, {
		{
			item = "Key_Magazine",
			text = "The MAGAZINE KEY. Opens the dynamite cage in the powder store.",
		},
	}, rng)
	S.fillAmong(boxes.Office or {}, {
		{ item = "Key_Chapel", text = "The CHAPEL key. The chapel's east of the Black Pool." },
	}, rng)
	S.fillAmong(boxes.Wire or {}, {
		{
			item = "FuseWire",
			text = "FUSE WIRE: from the cave-in charges back to the PLUNGER.",
		},
	}, rng)
	if needCaps > 0 then
		-- the shot-firer's box at the junction, the junction crate, or the foreman's office
		S.fillAmong(boxes.Caps or {}, {
			{
				item = "Caps",
				text = "BLASTING CAPS. Press one into the dynamite so the plunger fires it.",
			},
		}, rng)
	end
	S.fillAmong(boxes.Lift or {}, {
		{ item = "Key_Lift", text = "The LIFT CONTROL key. The lift room's in the yard past the main shaft." },
	}, rng)
	for _, c in boxes.LiftRoom or {} do
		c.prompt.Enabled = false -- until the lift room door is unlocked (see doors.Lift)
	end
	S.fillAmong(boxes.LiftRoom or {}, {
		{
			item = "Ladder",
			text = "A sound LADDER section. Take it to the shaft.",
			fn = function()
				advance()
			end,
		},
	}, rng)
	local loot = {}
	for _ = 1, (diff.ContainerBatteries or 5) + math.floor(group / 2) do
		table.insert(loot, {
			battery = diff.BatteryCharge,
			text = "A good battery. Press 1 for your flashlight.",
		})
	end
	for _ = 1, 8 do
		table.insert(loot, { coins = 2 })
	end
	for _ = 1, 3 do -- (the miners' lunch tins and pockets)
		table.insert(loot, { item = "Snack", text = Game.Nights.snackLine(rng) })
	end
	-- (One fewer than before the lost miners and the bats came down here.)
	for _ = 1, if group >= 3 then 3 else 2 do
		table.insert(loot, { minion = "Blindling", text = "Something pale uncurls from inside and SCREAMS!" })
	end
	local lore = table.clone(LORE)
	for _ = 1, math.min(10, #LORE) do
		table.insert(loot, { text = table.remove(lore, rng:NextInteger(1, #lore)) })
	end
	S.fill("Night2", loot, rng)
end

-- Cutscenes ------------------------------------------------------------------------------------------

-- The opening (~28 s, after the story card): where you are and why, what's left of the cage,
-- the candles, Tom's chalk on the wall, and the way to the main shaft. (What's waiting down
-- here isn't shown, and nothing says how to survive it: that's the night's to teach.) Each scene gets its own short-lived light, layered (a short bright core inside a
-- dim wide spill) because local lights don't fall off with distance; nothing sits under Terrain.
local function opening()
	local O = Shared.Layout.Origin
	local function L(x: number, y: number, z: number): Vector3
		return O + Vector3.new(x, y, z)
	end
	local WARM = Color3.fromRGB(255, 170, 96)
	local wreck = (Props.floor(L(-226, 6, -2), 4) or L(-226, 2, -2)) + Vector3.new(0, 1.5, 0)
	local spawnAt = data.Places.Landing + Vector3.new(0, 3, 0)
	local sum, n = Vector3.zero, 0
	for _, p in Game.Survivors.alivePlayers() do
		local r = rootOf(p)
		if r then
			sum += r.Position
			n += 1
		end
	end
	if n > 0 then
		spawnAt = sum / n
	end
	-- The main drift running east out of the landing, into the dark.
	local driftEye = (Props.floor(L(-206, 4, 1), 4) or L(-206, 2, 1)) + Vector3.new(0, 4.2, 0)
	local driftEnd = (Props.floor(L(-150, 4, 0), 4) or L(-150, 2, 0)) + Vector3.new(0, 3.4, 0)

	local life = 40
	cutLights({
		-- what's left of the cage, at the edge of the candlelight
		{ at = wreck + Vector3.new(4, 3.5, 3), color = WARM, range = 8, brightness = 0.9 },
		{ at = wreck + Vector3.new(6, 6, 5), color = WARM, range = 22, brightness = 0.32 },
	}, life)

	local shots: { { [string]: any } } = {
		{
			black = true,
			from = CFrame.lookAt(wreck + Vector3.new(10, 4.5, 9), wreck),
			time = 3.6,
			sound = "N2Rumble",
			volume = 0.8,
			text = "Widow's Reach, No. 9 level. Nobody's been this deep since the flood of 1931.",
		},
		{
			fadeIn = true,
			from = CFrame.lookAt(wreck + Vector3.new(-2, 14.5, -2), wreck), -- up the old shaft
			to = CFrame.lookAt(wreck + Vector3.new(8, 5, 8), wreck - Vector3.new(0, 0.5, 0)),
			time = 6.5,
			fov = 55,
			sound = "N2Splinter",
			volume = 0.7,
			text = "What's left of the cage. The shaft above is choked with rock: no way back up.",
		},
		{
			from = CFrame.lookAt(spawnAt + Vector3.new(6, 0.8, -4), spawnAt),
			to = CFrame.lookAt(spawnAt + Vector3.new(4.2, 0.6, -2.8), spawnAt),
			time = 5.5,
			fov = 60,
			sound = "N2Match",
			volume = 0.5,
			text = "Lamp-room candles. All the light you have now.",
		},
		{
			from = CFrame.lookAt(driftEye, driftEnd),
			to = CFrame.lookAt(driftEye + Vector3.new(4, -0.3, 0), driftEnd),
			time = 6,
			fov = 58,
			sound = "N2Drip",
			volume = 0.5,
			text = "The main shaft's ladder goes up to the old adit. East, along the main drift.",
			-- (No glimpse of what's down here: the night shows its hand later, in its own time.)
			fadeOut = true,
		},
	}
	return Game.Nights.cutscene(shots, { skippable = true })
end

-- His first reveal: he turns his head toward you.
local function reveal(): number
	local m = Game.Monster.model()
	local _, _, mr = Game.Monster.parts()
	if not m or not mr then
		return 0
	end
	local head = m:FindFirstChild("Head") :: BasePart?
	local at = mr.Position
	local look = if head then head.Position else at + Vector3.new(0, 2, 0)
	local eye = (Props.floor(at, 2) or at) + Vector3.new(-7, 2.4, 5)
	return Game.Nights.cutscene({
		{
			from = CFrame.lookAt(eye, look),
			to = CFrame.lookAt(eye + Vector3.new(1.2, 0.4, -1), look),
			time = 3.2,
			fov = 46,
			toFov = 38,
			focus = head,
			text = "He was down here the whole time.",
			sound = "N2Breath",
			shake = 0.008,
		},
		{
			from = CFrame.lookAt(eye + Vector3.new(2, -0.8, -2), at),
			time = 2.6,
			fov = 36,
			focus = head,
			text = "He can smell your candles.",
			sound = "N2Breath",
			shake = 0.015,
			fadeOut = true,
		},
	})
end

-- Contract -----------------------------------------------------------------------------------------

function Objectives.init(game_, mapData: Map.Data, nightRoot: Folder)
	Game = game_
	data = mapData
	root = nightRoot
	roundFolder = Instance.new("Folder")
	roundFolder.Name = "Round"
	roundFolder.Parent = root

	for _, lan in data.Lanterns do
		table.insert(Objectives.lanterns, lan)
		if lan.light and lan.flame then
			local flames = {}
			local holder = lan.flame.Parent
			if holder then
				for _, f in holder:GetChildren() do
					if f:IsA("BasePart") and f.Name == "Flame" then
						table.insert(flames, f)
					end
				end
			end
			lanternInfo[lan] = { flames = flames, lit = lan.lit, glass = lan.glass and lan.glass.Color }
		end
	end
	for _, b in { data.StoreBoards.blocker, data.OfficeBoards.blocker, data.CaveIn.blocker, data.Cart.blocker } do
		homeParent[b] = b.Parent
	end
	for _, m in data.Areas.RouteBlocks do
		homeParent[m] = m.Parent
	end

	-- Where each survivor is looking (the beam test needs the camera, not the body).
	local look = Instance.new("RemoteEvent")
	look.Name = "N2Look"
	look.Parent = root
	look.OnServerEvent:Connect(function(p, dir)
		if typeof(dir) == "Vector3" and dir.Magnitude > 0.5 and dir.Magnitude < 1.5 then
			Objectives.look[p] = { dir = dir.Unit, t = os.clock() }
		end
	end)
	-- A racket before it's awake wakes it early (Objectives.start sets earlyWake).
	Game.Noise.listen(function(_, radius: number, kind: string)
		local w = earlyWake
		if w and radius >= WAKE_RADIUS and kind ~= "Phone" and os.clock() >= w.from then
			w.wake()
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		Objectives.look[p] = nil
		sprintFor[p] = nil
		splashAt[p] = nil
		holding[p] = nil
		toldBattery[p] = nil
		knockUntil[p] = nil
		heaving[p] = nil
		bracing[p] = nil
		climbing[p] = nil
		if run.carrier == p then
			dropSpool(nil)
		end
	end)

	Blindlings.define(Game)
	Blindlings.onDeath = function(_, killer: Player?)
		if killer and Objectives.stage ~= "None" then
			say(
				"blindkill",
				120,
				nil,
				killer.DisplayName .. " clubbed a blindling. Two hits. Their shrieks carry.",
				AMBER
			)
		end
	end
	-- The lost miners and the bats (before the notes are wired: the miners leave one).
	local function live(): boolean
		return Objectives.stage ~= "None"
	end
	Beam.init(Game, Objectives.look)
	Miners.define(Game, { notify = notify, say = say, sfx = sfx, live = live })
	Miners.build(data, root)
	Bats.define(Game, { notify = notify, sfx = sfx, live = live, group = groupSize })
	Bats.build(root)
	Game.Items.registerUse("Candle", useCandle)
	Game.Items.registerUse("Dynamite", useDynamite)
	Game.Items.registerUse("Caps", useCaps)
	Game.Items.registerProp("Candle", propCandle)
	Game.Items.registerProp("Crowbar", propCrowbar)
	Game.Items.registerProp("Dynamite", propDynamite)
	Game.Items.registerProp("FuseWire", propSpool)
	Game.Items.registerProp("Ladder", propLadder)
	wirePrompts()
	wireSearch()
	Safe.build(Game, root) -- the foreman's combination safe (an optional side-puzzle)
	Hazards.init(Game, {
		sfx = sfx,
		notify = notify,
		say = say,
		snuff = snuff,
		knockdown = knockdown,
		live = function(): boolean
			return Objectives.stage ~= "None"
		end,
	})
	-- The noise you make carries (wandering miners come to listen), and rounds lying out (last:
	-- every prompt they keep clear of is in place now).
	Attention.build(Game, {
		stage = function(): string
			return Objectives.stage
		end,
		patrol = function(): { Vector3 }
			return Objectives.patrol
		end,
		blasted = function(): boolean
			return blasted
		end,
		hides = data.Lockers,
	}, Objectives.debug)
	Caches.build(Game, data, root)
end

function Objectives.reset(difficulty)
	token += 1
	diff = difficulty
	earlyWake = nil
	drawnAt = -1e9
	table.clear(dropped)
	roundFolder:ClearAllChildren()
	for k in found do
		(found :: any)[k] = false
	end
	for k in known do
		(known :: any)[k] = false
	end
	cartMoved, pushed, blasted, wedged, hooked, escaping = false, false, false, false, false, false
	packed, laddersFixed = 0, 0
	run.carrier, run.points, run.length, run.connected, run.folder, run.warned = nil, {}, 0, false, nil, false
	setRunAttrs()
	table.clear(thoughtsHad)
	chapelHeard = false
	for _, t in { opened, toldBattery, sprintFor, holding, heaving, bracing, climbing, saidAt } do
		table.clear(t)
	end
	ghost.heave, ghost.brace = 0, false
	local group = math.max(1, #Game.Nights.participants())
	needSticks = if group >= 3 then diff.SticksNeededGroup or 3 else diff.SticksNeeded or 2

	needCaps = diff.CapsNeeded or 1
	primed = false
	table.clear(Objectives.patrol)
	table.clear(Objectives.outside)
	table.clear(gates)
	addPatrol(data.Patrol.Base)
	openGate("Open")

	resetBoards(data.StoreBoards)
	resetBoards(data.OfficeBoards)
	resetCart()
	local ci = data.CaveIn
	for _, pr in ci.parts do
		pr.part.Anchored = true
		pr.part.CanCollide = false
		pr.part.CFrame = pr.home
		pr.part.AssemblyLinearVelocity = Vector3.zero
	end
	ci.blocker.Parent = homeParent[ci.blocker]
	refreshCaveIn()
	resetPlunger()
	showLadder(0)
	data.Ladder.truss.Parent = nil
	refreshLadder()
	-- The crate holds just enough, behind the magazine cage.
	for i, s in data.DynamiteCrate.sticks do
		s.Transparency = if i <= needSticks then 0 else 1
	end
	data.DynamiteCrate.prompt.Enabled = false

	-- Searching: every container shut and emptied, the doors locked, then this round's dice.
	Game.Search.reset("Night2")
	rng = Random.new()
	-- The foreman's safe first: it's a Night2 container too, so the general deal would otherwise
	-- drop something of its own in there and crowd out the pay book.
	Safe.reset(rng)
	fillLoot(group)
	if Game.Gun then
		-- (Last: a box or two of rounds in whatever's still empty.)
		Game.Gun.scatter(Game.Search.containers("Night2"))
	end
	Caches.reset() -- (and a few boxes lying out, on their own dice)
	Hazards.reset(rng)
	Miners.reset()
	Attention.reset()
	Bats.reset(group)
	-- One of the two tunnels to the Black Pool has fallen in this time.
	local blocks = data.Areas.RouteBlocks
	local closed = rng:NextInteger(1, #blocks)
	for i, m in blocks do
		m.Parent = if i == closed then homeParent[m] else nil
	end
	routeClosed = blocks[closed].Name
	for lan, info in lanternInfo do
		setLantern(lan, info.lit)
	end

	-- This round's pickups.
	spawnCrowbar(data.CrowbarSpot)
	local spots = table.clone(data.BatterySpots)
	-- (one more per survivor: everyone's flashlight drinks its own battery)
	for _ = 1, math.min((diff.BatterySpawns or 5) + group, #spots) do
		spawnBattery(table.remove(spots, math.random(1, #spots)) :: CFrame)
	end
	spawnBattery(data.StoreBattery)
	-- Ladder sections: one per zone, from different corners of the mine (and one more in the
	-- lift room's locker).
	local byZone: { [string]: { CFrame } } = {}
	local zones = {}
	for _, s in data.LadderSpots do
		if not byZone[s.zone] then
			byZone[s.zone] = {}
			table.insert(zones, s.zone)
		end
		table.insert(byZone[s.zone], s.cf)
	end
	for _ = 1, math.min(math.max(1, diff.LadderNeeded - 1), #zones) do
		local z = table.remove(zones, rng:NextInteger(1, #zones)) :: string
		local list = byZone[z]
		spawnLadder(list[rng:NextInteger(1, #list)])
	end
	spawnCoins(data.CoinSpots, 16)

	for _, p in Game.Survivors.alivePlayers() do
		Game.Items.give(p, "Candle")
		Game.Items.equip(p, "Candle")
		setCandle(p, true)
		addSharePrompt(p)
	end
	setStage("WayOut", WAYOUT_TEXT, "THE WAY UP")
end

function Objectives.start()
	local my = token
	local group = groupSize()
	-- Round loads a character for anyone who had none only after reset handed out the candles
	-- and the share prompts (on the old root): give them theirs now.
	for _, p in Game.Survivors.alivePlayers() do
		if count(p, "Candle") == 0 then
			Game.Items.give(p, "Candle")
			Game.Items.equip(p, "Candle")
			setCandle(p, true)
		end
		local r = rootOf(p)
		if r and not r:FindFirstChild("N2Share") then
			addSharePrompt(p)
		end
	end
	-- Three of the five nest sites are occupied this round, asleep until something wakes them.
	local sites = table.clone(data.Nests.Sites)
	for i = 1, math.min(3, #sites) do
		local at = table.remove(sites, rng:NextInteger(1, #sites)) :: Vector3
		Blindlings.spawn({ at }, if group >= 3 or i == 1 then 2 else 1, 2.5, "nest" .. i .. "_")
	end
	-- The lost miners already down here (the Black Pool, this round's cave-in), and the roosts.
	local closedRoute: Model? = nil
	for _, m in data.Areas.RouteBlocks do
		if m.Parent then
			closedRoute = m
		end
	end
	Miners.start(group, closedRoute)
	Bats.start()
	local intro = opening()
	if group > 1 then
		task.delay(intro + 6, function()
			if my == token then
				notify(nil, "Press G on a friend to share your candle flame or battery.", AMBER)
			end
		end)
	end
	-- It wakes a while after the opening ends (long enough to light up and look around), or
	-- sooner if someone makes a real racket down here (see the Noise listener in init).
	local woke = false
	local function wake()
		if my ~= token or woke or holdMonster then
			return
		end
		woke = true
		earlyWake = nil
		Game.Monster.activate()
		-- Somewhere far off, something wakes up.
		local mp = monsterPos()
		if mp then
			sfx("N2Breath", mp, { Volume = 1.8, PlaybackSpeed = 0.4, RollOffMaxDistance = 600 })
		end
		local shown = reveal()
		task.delay(shown + 1, function()
			if my == token then
				notify(nil, "Someone's awake.", COLD)
			end
		end)
	end
	earlyWake = { from = os.clock() + intro + (diff.MonsterEarlyWake or 15), wake = wake }
	task.delay(intro + (diff.MonsterActivateDelay or 30), wake)
	task.spawn(function()
		local last = os.clock()
		while my == token do
			task.wait(0.25)
			local t = os.clock()
			local ok, err = pcall(tickPlayers, t - last)
			last = t
			if not ok then
				warn("[Night2] tick:", err)
			end
		end
	end)
end

function Objectives.stop()
	token += 1
	escaping = false
	earlyWake = nil
	table.clear(dropped)
	Hazards.stop()
	Bats.stop()
	Attention.stop()
	Caches.stop()
	Objectives.stage = "None"
	Game.Nights.setTimer(0)
	Game.Nights.setMarkers(nil)
	setSide(nil)
	run.carrier = nil
	setRunAttrs()
	for _, name in { "Charges", "FuseWireRun" } do
		local old = roundFolder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	for _, p in Players:GetPlayers() do
		p:SetAttribute("CandleLit", nil)
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local pr = hrp and hrp:FindFirstChild("N2Share")
		if pr then
			pr:Destroy()
		end
	end
end

-- Where a caught survivor gets back up (Night.respawns → Round's safeSpawn, which takes the
-- one point this hands it): somewhere already open, well away from the teacher and any
-- live blindling, as close as that allows to whoever's still in it (alone: to the job at hand).
function Objectives.respawns(): { CFrame }
	local list: { CFrame } = {}
	for _, r in data.Respawns or {} do
		if r.gate == nil or gates[r.gate] then
			table.insert(list, r.cf)
		end
	end
	if #list == 0 then
		return data.Spawns
	end
	local mp = monsterPos()
	local mid = groupMiddle()
	if not mid and Objectives.stage ~= "None" then
		local ok, marks = pcall(where, Objectives.stage)
		mid = if ok and marks[1] ~= nil then posOf(marks[1]) else nil
	end
	local pale: { Vector3 } = {}
	local folder = workspace:FindFirstChild("Minions")
	for _, m in if folder then folder:GetChildren() else {} do
		local mr = m:IsA("Model") and m.PrimaryPart
		if mr and m:GetAttribute("MinionState") ~= "Dead" then
			table.insert(pale, mr.Position)
		end
	end
	local best, bestScore = list[1], -math.huge
	for _, cf in list do
		local p = cf.Position
		local dm = if mp then (mp - p).Magnitude else 500
		local score = if mid then -(mid - p).Magnitude else dm * 0.2
		if dm < 70 then
			score -= 2000 - dm * 10
		end
		for _, b in pale do
			if (b - p).Magnitude < 30 then
				score -= 500
			end
		end
		if score > bestScore then
			best, bestScore = cf, score
		end
	end
	return { best }
end

-- Back on their feet after a caught (lives left): a fresh candle, lit, and the share prompt on
-- the new character (the old one went with the body).
function Objectives.onPlayerRespawned(player: Player)
	sprintFor[player] = 0
	splashAt[player] = nil
	knockUntil[player] = nil
	if count(player, "Candle") == 0 then
		Game.Items.give(player, "Candle")
	end
	Game.Items.equip(player, "Candle")
	setCandle(player, true)
	local r = rootOf(player)
	if r and not r:FindFirstChild("N2Share") then
		addSharePrompt(player)
	end
end

-- A survivor died: everything they carried falls where they did.
function Objectives.onPlayerDied(player: Player, position: Vector3?)
	local crow, dyn, lad = count(player, "Crowbar"), count(player, "Dynamite"), count(player, "Ladder")
	local wire, caps = count(player, "FuseWire"), count(player, "Caps")
	local running = run.carrier == player
	local keys = {}
	for _, k in KEYS do
		if count(player, k) > 0 then
			table.insert(keys, k)
		end
	end
	-- (Coming back with a life to spare, they keep what they had: Round.isRespawning. Only a wire
	-- they were running out goes down where they fell: nobody walks it on from the floor.)
	local keeps = Game.Round.isRespawning(player)
	for _, item in
		{
			"Candle",
			"Crowbar",
			"Dynamite",
			"Caps",
			"FuseWire",
			"Ladder",
			"Key_Magazine",
			"Key_Chapel",
			"Key_Lift",
		}
	do
		if not keeps or (running and item == "FuseWire") then
			player:SetAttribute(Config.itemAttr(item), nil)
		end
	end
	player:SetAttribute("CandleLit", false)
	for _, t in { heaving, bracing, climbing, holding } do
		t[player] = nil
	end
	if Objectives.stage == "None" then
		if running then
			run.carrier = nil
		end
		return
	end
	-- On the rock under them: a long cast for someone caught high up the shaft's ladder (a short
	-- one finds nothing and the things would hang in the air, out of reach for good), and the
	-- nearest known floor if even that misses.
	local ground: Vector3? = nil
	if position then
		ground = Props.floor(position, 3)
		if not ground then
			local hit = Props.cast(position + Vector3.new(0, 1, 0), Vector3.new(0, -400, 0))
			ground = hit and hit.Position
		end
		if not ground then
			local best, bestD = nil, math.huge
			for _, v in data.Places do
				local d = (v - position).Magnitude
				if d < bestD then
					best, bestD = v, d
				end
			end
			ground = best
		end
	end
	if running then
		dropSpool(ground)
		notify(nil, player.DisplayName .. " dropped the fuse wire. Someone pick it up.", AMBER)
		wire = 0
	end
	if not ground or keeps then
		return
	end
	local who = player.DisplayName
	local function keep(m: Model, what: string)
		table.insert(dropped, { model = m, what = what, who = who })
	end
	local at = CFrame.new(ground + Vector3.new(0, 0.05, 0))
	if crow > 0 then
		keep(spawnCrowbar(at * CFrame.new(0, 0, 1.5)), "Crowbar")
		notify(nil, who .. " dropped the crowbar.", AMBER)
	end
	if dyn > 0 then
		keep(spawnDynamite(at * CFrame.new(1.5, 0, 0), dyn), "Dynamite")
		notify(nil, who .. " dropped the dynamite.", AMBER)
	end
	if wire > 0 then
		keep(spawnSpool(at * CFrame.new(-1.5, 0, 1.5), false), "Fuse wire")
		notify(nil, who .. " dropped the fuse wire.", AMBER)
	end
	for i = 1, lad do
		keep(spawnLadder(at * CFrame.new(-1.5 * i, 0, -1)), "Ladder section")
	end
	if caps > 0 and needPrime() then
		keep(spawnCaps(at * CFrame.new(0, 0, -1.8)), "Blasting caps")
		notify(nil, who .. " dropped the blasting caps.", AMBER)
	end
	for i, k in keys do
		keep(spawnKey(at * CFrame.new(1.2 * i, 0, 1.6) * CFrame.Angles(0, i, 0), k), KEY_NAME[k] or "Key")
		notify(nil, who .. " dropped the " .. string.lower(KEY_NAME[k] or "key") .. ".", AMBER)
	end
	task.defer(advance)
end

-- Studio helpers (GigglesDebug "night") -------------------------------------------------------------

local function tp(p: Player, at: Vector3)
	local c = p.Character
	if c then
		c:PivotTo(CFrame.new(at + Vector3.new(0, 3.2, 0)))
	end
end

local ORDER = { "Supplies", "Store", "Charges", "Blast", "Ladder", "Brace", "Escape" }

local function skipTo(p: Player, stage: string)
	if stage == "WayOut" then
		return Objectives.stage
	end
	local idx = table.find(ORDER, stage) or 1
	-- (Everything they'd have found out by then.)
	known.caveIn = true
	if idx >= 2 then
		known.shotlog = true
	end
	if idx >= 5 then
		known.liftKeys = true
	end
	if idx == 1 then
		advance()
	end
	if idx >= 2 then
		if count(p, "Crowbar") == 0 then
			Game.Items.give(p, "Crowbar")
		end
		found.Crowbar = true
		found.Magazine = true
	end
	if idx >= 3 then
		if not found.Wire then
			found.Wire = true
			Game.Items.give(p, "FuseWire")
		end
		if not opened.Cage then
			doors.Cage.set(true)
			opened.Cage = true
			data.DynamiteCrate.prompt.Enabled = true
		end
	end
	if idx == 2 then
		advance()
		tp(p, data.Cart.position + Vector3.new(-9, 0, -3))
	end
	if idx >= 3 then
		openBoards(data.StoreBoards)
		moveCart({ p })
	end
	if idx >= 3 and needPrime() and not found.Caps then
		found.Caps = true
		Game.Items.give(p, "Caps")
	end
	if idx == 3 then
		Game.Items.give(p, "Dynamite", needSticks)
		Game.Items.equip(p, "Dynamite")
		advance()
		tp(p, data.CaveIn.face + Vector3.new(-6, -2, 0))
	elseif idx == 4 then
		if packed < needSticks then
			Game.Items.give(p, "Dynamite", needSticks - packed)
			pack(p)
		end
		if needPrime() then
			if count(p, "Caps") == 0 then
				Game.Items.give(p, "Caps")
			end
			prime(p)
		end
		if not run.connected then
			if count(p, "FuseWire") == 0 then
				Game.Items.give(p, "FuseWire")
			end
			startRun(p)
			connectWire(p)
		end
		tp(p, data.Plunger.position + Vector3.new(-2, 0, 0))
		pushPlunger(p)
	elseif idx >= 5 then
		if not blasted then
			blast()
		end
		tp(p, data.Ladder.base)
	end
	if idx == 5 then
		Game.Items.give(p, "Ladder", diff.LadderNeeded - laddersFixed)
	elseif idx >= 6 then
		Game.Items.give(p, "Ladder", diff.LadderNeeded - laddersFixed)
		fixLadder(p)
	end
	if idx == 7 then
		hookLadder(p)
	end
	return Objectives.stage
end

Objectives.debug = {
	stage = skipTo,
	-- "night", "cavein": as if someone just reached the cave-in (Tom's chalk, the Supplies stage).
	cavein = function(p)
		findCaveIn(p)
		return { known = known }
	end,
	-- "night", "known": what they've found out (the HUD asks only for that).
	known = function(_, what)
		if typeof(what) == "string" and (known :: any)[what] ~= nil then
			(known :: any)[what] = true
			advance()
		end
		return known
	end,
	-- "night", "caches": the places rounds can lie out, and this round's boxes.
	caches = function()
		return Caches.debug()
	end,
	-- "night", "safe" → code and where its clue is; "night", "safe", "open" → spring it.
	safe = function(p, what)
		if what == "open" then
			Safe.open(p)
		end
		return Safe.debug()
	end,
	store = function(p)
		return skipTo(p, "Store")
	end,
	charges = function(p)
		return skipTo(p, "Charges")
	end,
	blast = function(p)
		return skipTo(p, "Blast")
	end,
	boom = function()
		blast()
		return Objectives.stage
	end,
	ladders = function(p)
		return skipTo(p, "Ladder")
	end,
	fix = function(p)
		return skipTo(p, "Brace")
	end,
	escape = function(p)
		if not escaping then
			skipTo(p, "Escape")
		end
		tp(p, data.Ladder.zone.Position - Vector3.new(0, 3, 0))
		return "escaping"
	end,
	-- Single steps, each as `p`.
	cart = function(p)
		moveCart({ p })
		return Objectives.stage
	end,
	pry = function()
		openBoards(data.StoreBoards)
		advance()
		return Objectives.stage
	end,
	-- The blasting caps in your pocket; "prime" presses one in (once the sticks are packed).
	caps = function(p)
		Game.Items.give(p, "Caps")
		return count(p, "Caps")
	end,
	prime = function(p)
		if count(p, "Caps") == 0 then
			Game.Items.give(p, "Caps")
		end
		prime(p)
		return if needPrime() then "not primed (pack first?)" else "primed"
	end,
	-- What the HUD markers point at for this stage (or `stage`).
	markers = function(_, stage)
		return where(stage or Objectives.stage)
	end,
	-- The hiding places: how many, how many Hides.luau added, and the candidate spots that
	-- didn't fit (Studio prints those at build).
	hides = function()
		local r = data.HideReport
		local areas: { [string]: number } = {}
		for _, sp in data.Lockers do
			local a = sp.Model:GetAttribute("Area") or "built-in"
			areas[a] = (areas[a] or 0) + 1
		end
		return { total = r and r.total, new = r and r.new, skipped = r and r.skipped, byArea = areas }
	end,
	-- Pretend you just did something loud here: does it come and look?
	draw = function(p)
		local r = rootOf(p)
		if r then
			drawMonster(r.Position, p)
		end
		return Game.Monster.state()
	end,
	-- The patrol right now: base + opened gates, and the hiding places it prowls when enraged.
	gates = function()
		local open = {}
		for g in gates do
			table.insert(open, g)
		end
		table.sort(open)
		return {
			gates = table.concat(open, ","),
			patrol = #Objectives.patrol,
			outside = #Objectives.outside,
			enraged = Game.Monster.isEnraged(),
		}
	end,
	wire = function(p)
		startRun(p)
		return run.carrier and run.carrier.Name or "no run"
	end,
	connect = function(p)
		if run.carrier == p then
			connectWire(p)
		end
		return run.connected
	end,
	plunger = function(p)
		pushPlunger(p)
		return Objectives.stage
	end,
	wedge = function(p)
		wedge(p)
		return wedged
	end,
	hook = function(p)
		hookLadder(p)
		return Objectives.stage
	end,
	-- Blindlings `n` (default 1) a little way in front of you.
	blind = function(p, n)
		local r = rootOf(p)
		if not r then
			return 0
		end
		local at = r.Position + flat(r.CFrame.LookVector) * 10
		return #Blindlings.spawn({ at }, tonumber(n) or 1, 1.5)
	end,
	-- A pretend partner: "heave" starts heaving the cart with you now, "brace" holds the ladder,
	-- "off" clears both.
	ghost = function(_, what)
		if what == "heave" then
			ghost.heave = os.clock()
		elseif what == "brace" then
			ghost.brace = true
		else
			ghost.heave, ghost.brace = 0, false
		end
		return ghost
	end,
	-- What the co-op state looks like right now.
	state = function()
		local braced = {}
		for q in bracing do
			table.insert(braced, q.Name)
		end
		local heave = {}
		for q in heaving do
			table.insert(heave, q.Name)
		end
		return {
			stage = Objectives.stage,
			found = string.format(
				"crowbar=%s magazine=%s wire=%s chapel=%s lift=%s caps=%s",
				tostring(found.Crowbar),
				tostring(found.Magazine),
				tostring(found.Wire),
				tostring(found.Chapel),
				tostring(found.Lift),
				tostring(found.Caps)
			),
			opened = string.format(
				"store=%s cage=%s chapel=%s lift=%s route=%s",
				tostring(opened.Store == true),
				tostring(opened.Cage == true),
				tostring(opened.Chapel == true),
				tostring(opened.Lift == true),
				routeClosed
			),
			store = opened.Store == true,
			cart = cartMoved,
			heaving = table.concat(heave, ","),
			packed = string.format("%d/%d", packed, needSticks),
			primed = if needCaps > 0 then primed else "n/a",
			run = string.format(
				"carrier=%s points=%d len=%.1f connected=%s",
				run.carrier and run.carrier.Name or "-",
				#run.points,
				run.length,
				tostring(run.connected)
			),
			pushed = pushed,
			blasted = blasted,
			ladder = string.format(
				"%d/%d wedged=%s hooked=%s braced=%s",
				laddersFixed,
				diff.LadderNeeded,
				tostring(wedged),
				tostring(hooked),
				table.concat(braced, ",")
			),
		}
	end,
	-- Every key (and the fuse wire) in your pockets.
	keys = function(p)
		for _, k in KEYS do
			Game.Items.give(p, k)
		end
		return true
	end,
	-- Where this round hid things: container label -> contents.
	loot = function()
		local out = {}
		for _, c in Game.Search.containers("Night2") do
			local what = c.contents
			local s = if not what
				then (if c.searched then "(searched)" else "-")
				elseif what.item then what.item
				elseif what.battery then "battery"
				elseif what.coins then "coins"
				elseif what.minion then "MINION"
				else "note"
			table.insert(out, string.format("%s @ %d,%d: %s", c.label, c.part.Position.X - 4000, c.part.Position.Z, s))
		end
		table.sort(out)
		return { route = routeClosed, spawn = Objectives.monsterSpawn, items = out }
	end,
	-- The container hiding `item` this round (or the nearest unsearched one with "minion").
	lootAt = function(_, item)
		for _, c in Game.Search.containers("Night2") do
			local what = c.contents
			if what and (what.item == item or (item == "minion" and what.minion)) then
				return c.part.Position
			end
		end
		return nil
	end,
	-- Minions hold still for `secs` (default 600): for touring the mine.
	calm = function(_, secs)
		Game.Minions.pauseFor(tonumber(secs) or 600)
		return true
	end,
	-- Play one of the cutscenes: "opening" | "reveal".
	cut = function(_, which)
		return if which == "reveal" then reveal() else opening()
	end,
	door = function(_, which)
		local d = doors[which or "Chapel"]
		if d then
			d.locked = false
			d.set(not d.open)
			return d.open
		end
		return nil
	end,
	battery = function(p)
		p:SetAttribute("Battery", math.min(Config.BatteryMax, (p:GetAttribute("Battery") or 0) + diff.BatteryCharge))
		return p:GetAttribute("Battery")
	end,
	tp = function(p, place)
		local at = data.Places[place or "Landing"]
		if place == "Cart" then
			at = data.Cart.position + Vector3.new(-6, 0, -3)
		elseif place == "Plunger" then
			at = data.Plunger.position + Vector3.new(-2.5, 0, 1.5)
		elseif place == "Face" then
			at = data.CaveIn.face + Vector3.new(-5, -3, 0)
		elseif place == "LadderBase" then
			at = data.Ladder.base - Vector3.new(0, 3, 0)
		elseif place == "WireSpot" then
			at = data.WireSpot.Position + Vector3.new(2, 0, 0)
		elseif place == "LiftRoom" then
			at = data.Areas.Doors.Lift.door.Position + Vector3.new(0, -3, 4)
		elseif place == "ChapelDoor" then
			at = data.Areas.Doors.Chapel.door.Position + Vector3.new(-4, -3, 0)
		elseif place == "Cage" then
			at = data.Areas.Cage.door.Position + Vector3.new(-3, -3, 0)
		end
		if at then
			tp(p, at)
		end
		return at
	end,
	-- "night places": the arrival thoughts each survivor has had this round (placeThoughts);
	-- "night places reset" forgets them (and the chapel door's shuffling) to hear them again.
	places = function(_, what)
		if what == "reset" then
			table.clear(thoughtsHad)
			chapelHeard = false
			return "forgotten"
		end
		local out: { [string]: { string } } = {}
		for p, had in thoughtsHad do
			local list = {}
			for k in had do
				table.insert(list, k)
			end
			table.sort(list)
			out[p.Name] = list
		end
		return { had = out, chapelHeard = chapelHeard }
	end,
	-- "night clutter": the mine's kickable clutter (Night2/Props.clutter), each one's kind and
	-- how far it's been knocked from home.
	clutter = function()
		local out = {}
		for _, m in CollectionService:GetTagged("LooseProp") do
			local home = m:GetAttribute("Home")
			if m:IsA("Model") and m:IsDescendantOf(root) and typeof(home) == "CFrame" then
				local at = m:GetPivot().Position
				table.insert(
					out,
					string.format(
						"%s @%d,%d moved %.1f",
						m.Name,
						at.X - Shared.Layout.Origin.X,
						at.Z - Shared.Layout.Origin.Z,
						(at - home.Position).Magnitude
					)
				)
			end
		end
		table.sort(out)
		return out
	end,
	where = function()
		local out: { [string]: any } = table.clone(data.Places)
		out.CaveInFace = data.CaveIn.face
		out.LadderBase = data.Ladder.base
		out.StoreBoards = data.StoreBoards.position
		out.Cart = data.Cart.position
		out.Plunger = data.Plunger.position
		out.Stage = Objectives.stage
		return out
	end,
	-- The monster, right here (a few studs in front).
	summon = function(p)
		local r = rootOf(p)
		local m = Game.Monster.model()
		if r and m then
			local at = r.Position + flat(r.CFrame.LookVector) * 18
			m:PivotTo(CFrame.lookAt(at, Vector3.new(r.Position.X, at.Y, r.Position.Z)))
		end
		return Game.Monster.state()
	end,
	-- Freeze the monster (Inactive) `dist` studs in front of you, facing you (for looking at it).
	park = function(p, dist)
		local r = rootOf(p)
		local m = Game.Monster.model()
		local _, hum = Game.Monster.parts()
		if r and m and hum then
			Game.Monster.setState("Inactive")
			Game.Monster.setGoal(nil)
			hum.WalkSpeed = 0
			local at = r.Position + flat(r.CFrame.LookVector) * (tonumber(dist) or 12)
			m:PivotTo(CFrame.lookAt(at, Vector3.new(r.Position.X, at.Y, r.Position.Z)))
		end
		return Game.Monster.state()
	end,
	-- Keep it asleep where it is (true), or let it go (false).
	hold = function(_, on)
		holdMonster = on ~= false
		if holdMonster then
			Game.Monster.setState("Inactive")
			Game.Monster.setGoal(nil)
		else
			Game.Monster.startPatrol()
		end
		return Game.Monster.state()
	end,
	-- Set its state directly (Frozen / Chase poses etc.), or back to patrolling.
	pose = function(_, state)
		if state == "Patrol" then
			Game.Monster.startPatrol()
		else
			Game.Monster.setState(state or "Inactive")
		end
		return Game.Monster.state()
	end,
	knock = function(p)
		knockdown(p, Vector3.new(30, 25, 0), 2.4, "The blast throws you off your feet!")
		return true
	end,
	snuff = function(p)
		snuff(p, "cold")
		return p:GetAttribute("CandleLit")
	end,
	-- The mine's hazards: "roof" cracks the nearest loose slab, "tins" rattles the nearest wire,
	-- anything else lists what's live this round.
	hazard = function(p, what)
		return Hazards.debug(p, what)
	end,
	-- Where you'd get back up if caught right now.
	respawn = function()
		local cf = Objectives.respawns()[1]
		return cf and tostring(cf.Position - Shared.Layout.Origin)
	end,
}

return Objectives
