-- ModuleScript → Server.Nights.Career.Scooter
-- The electric scooter (docs/CAREER.md): bought gear (Shared.Gear "Scooter", a tool: bought once,
-- saved, in the kit, the bring toggle, droppable), carried folded at your side as the hotbar's
-- CareerScooter (Items.registerProp below).
--
-- On a job, a click with it in hand (server Items' use) unfolds it under your feet and you're on:
-- player attr CareerScooter = true, and the model CareerScooterRide built here, welded under your
-- body so everyone sees it: an alloy deck with grip tape and its battery under it, two small
-- urethane wheels on alloy hubs, the fork, the stem with its folding clamp and height collar,
-- the T-bar and grips with a thumb throttle, the rear brake fender, and a headlight clamped to
-- the stem (two real SpotLights and a lens glow; F / L on the rider's client steps it high →
-- medium → off: player attrs CareerScooterLightLow and CareerScooterLightOff, kept between
-- rides; with the super flashlight, high is the super bulb's: lightMode, setLight). The rider's
-- client drives it (client
-- Career/Scooter: the humanoid at up to TOP studs/s with its own momentum, the jumps, the tricks)
-- and every client poses whoever's on one; everything that hurts is decided here.
--   Click again (or switch to anything else, or drop it) and it folds back into your hands.
-- Folding it away faster than STUMBLE, you stumble off it (knocked down, no harm).
--   Off it at once whenever you can't be on it: into a seat (a car), hidden, grabbed, downed,
-- cuffed, knocked over (Ragdoll), in a cutscene, crawling, at the computer, on 100% oxygen, both
-- hands on something (CarryingHeavy, or anything held: grab something and you hop off for it),
-- dead, a new body, out of the heist (CareerPhase), gone. The bag on your back still works.
--   At base camp too (AT_BASE below, 2026-12-15): ridden round the yard as on a job, and there
-- nothing it does hurts anyone or is heard.
--   The rider's client says what it ran into ("Drive" { career = "Scooter", act, ... }):
--     crash  a wall or a car at CRASH studs/s or more, head on (a creature at CREATURE): thrown
--            over the bars (Items.ragdoll), a little hurt. The creature takes a blow and reels
--            (SCOOTER_KNOCKS; never the big one or the teacher). A whole pane (CareerWindow / CarSmash) at GLASS
--            breaks (Handling.breakWindow) and you go through it, thrown.
--     hit    a person at HIT_SPEED or more: knocked flat (Bystanders.bonk: a resident, a guard,
--            the police all take it as being hit; a player: Items.ragdoll, only with friendly
--            fire on: server/Harm's NO_FRIENDLY_FIRE and RAMS_TOO), and you're thrown.
--     bail   landed far too hard: thrown, a little hurt. (Until 2026-12-13 landing mid-trick
--            too: a trick now holds the rider up until it's round, the client's FLOAT.)
--     trick  Spin | Whip | Flip: player attr CareerScooterTrick = "<kind>:<dir>:<n>", so every
--            client plays it (the tailwhip's deck, a quiet whoosh). Which one is the client's
--            call (since 2026-12-14 Space in the air only: the spin, or off a height the flip
--            first; no whip: shared Nights/Career's SCOOTER_TRICKS_SIMPLE; since 2026-12-15
--            Space again mid-trick is the other one, taking over from the first:
--            SCOOTER_TRICK_CHAIN, and each client blends them as they reach it). Nothing's
--            checked here but the kind and the pace of them (TRICK_EVERY): a trick hurts nobody.
--     light  the headlight's next step: high → medium → off → high.
--     off    folded away (the client's own reasons: water).
--     report the rider's own speedo (asked for by `career scooter speed`: player attr
--            CareerScooterDebug), for the test only.
--   A claimed speed never counts past what the server saw over the last second (CLAIM_SLACK).
-- A throw never kills: it stops at 1 health. Falls still hurt as on foot (server Career/Body: no
-- "Riding" attribute here, so the monsters and the police treat you as on foot, too).
-- Noise (server Noise): the motor's whine by speed (kind "Scooter", WHINE_MIN..WHINE_MAX every
-- NOISE_EVERY); the wheels' share is server Survivors' (a body moving fast: "Sprint"); a throw is
-- "Crash". The headlight draws them like a torch does (kind "CareerLight", as Career/Monsters).
--
-- Studio: `night career scooter` (yours, brought, in your hands) · `career scooter take` ·
-- `career scooter info` · `career scooter bail` (thrown, a test) · `career ride` (on it now,
-- anywhere in a career session: a test) · `career ride off` · `career scooter speed [reset|off]`
-- (mph now, the best of the last second and of the ride, 0 to 50, and the rider's own speedo) ·
-- `career scooter "press jump 0.1 space 0.3 space"` (a test's hand on the rider's Space: "jump"
-- the jump, "air" a wait for the wheels to leave the ground, a number a wait in seconds, "space"
-- a press of Space in the air, "others" the rider's own scooter posed on their screen as
-- everyone else sees it: client Career/Scooter's "ScooterPress").

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Harm = require(script.Parent.Parent.Parent.Harm) -- (who it knocks flat: friendly fire)

local Scooter = {}

local ITEM = "CareerScooter"
local GEAR = "Scooter"
local RIDE = "CareerScooterRide" -- (the model in your character: client Career/Scooter finds it)
local RIDING = "CareerScooter" -- player attr: true while you're on it
local TRICK = "CareerScooterTrick"
local LIGHT_OFF = "CareerScooterLightOff"
local LIGHT_LOW = "CareerScooterLightLow" -- (medium: F's second step)
-- The headlight's three settings (2026-12-13, the owner: "it'd also be nice if the super flash
-- light could apply to our scooter, and we could have two modes, high, medium, and the off ... by
-- pressing f to toggle"). Each light keeps its plain numbers (build's Base* attrs). High is those,
-- or the super bulb's for a rider who owns the super flashlight (Config.SuperLight: brighter, a
-- wider throw, the near pool twice as far; the throw's already at Roblox's 60 studs). Medium is
-- the plain light for the super bulb's owner, and this share of it for anyone else.
local LIGHT_MEDIUM = { brightness = 0.55, range = 0.65 }

local TOP = 67 -- studs/s flat out: 50 mph (client Career/Scooter's TOP; the car's 62)
local CRASH = 45 -- studs/s head on into something solid: thrown (the client's CRASH)
local GLASS = 28 -- ...into a whole pane: through it
local HIT_SPEED = 22 -- ...into a person: they go down, and so do you
local CREATURE = 30 -- ...into a creature (the client's word what="creature")
-- What you ride into takes it too (2026-12-14, the owner: "if i crash into something with my
-- scooter, they should get hit and rag doll a bit, except for big foot or murphy, they are
-- unphased"). A person already did (onHit). A creature now takes a blow of KNOCK_BLOW (a bat's
-- is 1) from where you were: thrown back, reeling, and after you if it lives (Minions.damage).
-- Not the big one, nor anything else too heavy for a scooter (UNFAZED: by the name on the
-- creature's Minion attribute), nor the teacher, who's no Minion at all. false: the creature
-- never felt it, as before.
-- KNOCK_RAGDOLL: and if it lives, it's knocked flat (Minions.floor): limp, thrown at KNOCK_THROW
-- of your speed (KNOCK_SLOW..KNOCK_FAST studs/s), up again KNOCK_DOWN seconds later and after
-- you. false: the blow's own knock back and stagger only, on its feet.
local SCOOTER_KNOCKS = true
local KNOCK_RAGDOLL = true
local KNOCK_BLOW = 1
local KNOCK_REACH = 14
local KNOCK_DOWN = 2.5
local KNOCK_THROW, KNOCK_SLOW, KNOCK_FAST = 0.55, 16, 34
local UNFAZED = { "Bigfoot", "FleshKing" }
local STUMBLE = 38 -- folding it away faster than this, you stumble off
local CLAIM_SLACK = 12 -- studs/s a client's word may run past the best the server saw
local PEAK_FALL = 30 -- studs/s a second: how fast that best is forgotten
local STILL = 5 -- studs/s: under this it's standing (the 0 of `career scooter speed`'s 0 to 50)
local FAST = TOP - 1 -- ...and from this the speedo reads 50
local DEBUG = "CareerScooterDebug" -- player attr: the rider's client reports its speedo (`career scooter speed`)
-- s between two tricks passed on to everyone. (A chain's come 0.3 s apart at the least, the
-- client's CHAIN.gap: with SCOOTER_TRICK_CHAIN a little room for the wire, or the second of two
-- sent 0.3 s apart and arriving 0.24 s apart was dropped and nobody else saw it.)
local TRICK_EVERY = if Shared.ScooterTrickChain then 0.2 else 0.25
local NOISE_EVERY = 0.5
local WHINE_MIN, WHINE_MAX = 14, 42 -- the whine's noise radius, crawling / flat out
local CRASH_NOISE = 60
local LIGHT_EVERY = 8 -- (server Career/Monsters' LIGHT_GAP: a torch on draws them this often)
local LIGHT_NOISE = 85 -- (its LIGHT_NOISE)
local TICK = 0.1
local QUIET = Color3.fromRGB(214, 206, 186)
-- Off it of your own accord (folded, put away for something else, hands taken): at speed, a stumble.
local STEP_OFF = { off = true, ["put away"] = true, ["hands full"] = true }
local BLOCKERS =
	{ "Hidden", "Ragdoll", "CareerDowned", "CareerCuffing", "Grabbed", "Crawling", "InCutscene", "AtComputer" }
-- At base camp (2026-12-15, the owner: "also you should be able to use your scooter at base
-- camp"; shared Nights/Career's SCOOTER_AT_BASE, the one switch: false, as it was, a job only
-- and "Not here. It's for the job."). All that kept it off the yard was `allowed` below: the
-- square's on the hotbar there already, and the rider's client never asked where it was. So the
-- same click, the same ride, jumps and tricks. What's different in the yard (`gentle`):
--   • a throw (a crash, a bail, into someone) takes no health: thrown all the same, and down
--     as long (on a job it's 4 to 15 of it, back at the game's 1 a second);
--   • a crew mate ridden into isn't knocked down: the rider alone comes off, as off a wall;
--   • it makes no noise for anything to hear (the standing rule: nothing comes to base).
-- Off it cleanly (no stumble, whatever the pace) for the yard's own things: E at the job board
-- (its panel's a free cursor), the truck's computer and its stool (AtComputer, the seat: as on
-- a job), the truck leaving (a job's start: Scooter.start, with everyone held still under the
-- black) and the way back to the lobby (no longer Alive in the round). Home at 7 AM it's
-- folded before the fade, as it was (phase "Return").
local AT_BASE = Shared.ScooterAtBase == true

-- The model, in the ground frame under the body (studs; X right, Y up, -Z forward). The client's
-- copy of DECK_TOP is where the feet stand.
local WHEEL_R = 0.24 -- ~135 mm urethane
local AXLE_Y = WHEEL_R
local REAR_Z, FRONT_Z = 0.98, -1.13
local DECK_TOP = 0.332
local PIVOT = Vector3.new(0, 0.5, -1.02) -- the steering axis, where it leaves the fork crown
local RAKE = math.rad(6)
local AXIS = Vector3.new(0, math.cos(RAKE), math.sin(RAKE)) -- up the headtube and the stem
local BAR_W = 1.66
local LAMP_AT = 1.36 -- studs up the stem from PIVOT

local DECK_COL = Color3.fromRGB(62, 66, 72) -- gunmetal anodised alloy
local RAIL_COL = Color3.fromRGB(86, 90, 96)
local TAPE_COL = Color3.fromRGB(34, 34, 36)
local ALLOY = Color3.fromRGB(164, 167, 172) -- brushed
local ALLOY_DARK = Color3.fromRGB(96, 99, 104)
local BLACK = Color3.fromRGB(24, 24, 26)
local RUBBER = Color3.fromRGB(32, 32, 34)
local URETHANE = Color3.fromRGB(38, 38, 42)
local STEEL = Color3.fromRGB(128, 130, 134)
local LENS_OFF = Color3.fromRGB(184, 190, 194)
local LENS_ON = Color3.fromRGB(255, 240, 214)
local SCREEN = Color3.fromRGB(18, 26, 24)

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local CYL = Enum.PartType.Cylinder

type Ride = {
	char: Model,
	hum: Humanoid,
	root: BasePart,
	model: Model,
	mount: Motor6D,
	lights: { Light },
	lens: BasePart?,
	lightOn: boolean?,
	lightMode: string?, -- "high" | "medium" | "off"
	lightSuper: boolean?, -- (the rider's super flashlight, as last applied)
	folded: Model?,
	since: number,
	speed: number,
	peak: number,
	best: number, -- the fastest the server saw it go, this ride (`career scooter speed`)
	stillAt: number?, -- (os.clock() it last stood still: the 0 to 50 runs from it)
	toFast: number?, -- seconds the last run from a standstill took to FAST
	told: { [string]: any }?, -- the rider's last "report" (its speedo), and when
	noiseAt: number,
	lightAt: number,
	trickN: number,
	conns: { RBXScriptConnection },
}

local Game: any = nil
local ctx: any = nil
local inited = false
local rides: { [Player]: Ride } = {}
local anywhere: { [Player]: boolean } = {} -- (`career ride`: a test ride out of a heist)
local lastAct: { [Player]: number } = {}
local lastTrick: { [Player]: number } = {}
local lastSaid: { [Player]: number } = {}
local lastWhat: { [Player]: string } = {}
local heard: { [Player]: number } = {} -- (how many noises each rider's made: `career scooter info`)
local siblings: { [string]: any } = {}

-- Helpers ------------------------------------------------------------------------------------------

local function sibling(name: string): any
	local m = siblings[name]
	if m == nil then
		local mod = script.Parent:FindFirstChild(name)
		local ok, got = pcall(function()
			return if mod then require(mod) :: any else false
		end)
		m = if ok and typeof(got) == "table" then got else false
		siblings[name] = m
	end
	return m or nil
end

local function phase(): string?
	if ctx and typeof(ctx.phase) == "function" then
		local ok, p = pcall(ctx.phase)
		return if ok then p else nil
	end
	return Net.gameState():GetAttribute("CareerPhase")
end

local function inCareer(): boolean
	return Net.gameState():GetAttribute("Mode") == "Career"
end

-- On it allowed here: a heist (or a test ride from `career ride`, anywhere in the session).
-- AT_BASE: and base camp, by the GameState's own word for it (Session.phase reads "Base" with
-- no session on as well: back in the lobby after one, where GameState's CareerPhase is nil).
local function allowed(p: Player): boolean
	if not inCareer() then
		return false
	end
	local ph = phase()
	return ph == "Heist"
		or (AT_BASE and ph == "Base" and Net.gameState():GetAttribute("CareerPhase") == "Base")
		or (anywhere[p] == true and ph ~= nil)
end

-- Off a job with AT_BASE (the yard): a throw takes no health, nobody else is knocked down and
-- nothing hears it.
local function gentle(): boolean
	return AT_BASE and phase() ~= "Heist"
end

local function bodyOf(p: Player): (Model?, Humanoid?, BasePart?)
	local c = p.Character
	if not c then
		return nil, nil, nil
	end
	return c, c:FindFirstChildOfClass("Humanoid"), c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Root to the soles, standing (server Career/Body's).
local function standHeight(h: Humanoid, root: BasePart): number
	if h.RigType == Enum.HumanoidRigType.R6 then
		return root.Size.Y / 2 + 2
	end
	return h.HipHeight + root.Size.Y / 2
end

local function flat(v: Vector3): Vector3?
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 0.05 then f.Unit else nil
end

local function say(p: Player, text: string)
	local t = os.clock()
	if t - (lastSaid[p] or -99) < 2 then
		return
	end
	lastSaid[p] = t
	Net.Event:FireClient(p, "Notify", text, QUIET)
end

local function sfx(name: string, at: Vector3 | BasePart, props: { [string]: any })
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function noise(pos: Vector3, radius: number, kind: string, p: Player?)
	if Game and Game.Noise then
		Game.Noise.emit(pos, radius, kind, p)
		if p then
			heard[p] = (heard[p] or 0) + 1
		end
	end
end

-- Why `p` can't be on it right now (nil: nothing stops it).
local function blocked(p: Player, h: Humanoid, root: BasePart): string?
	if p:GetAttribute("Status") ~= "Alive" then
		return "not alive in the round"
	elseif h.SeatPart or h.Sit or p:GetAttribute("FreeCarSeat") or p:GetAttribute("Riding") then
		return "seated"
	end
	for _, a in BLOCKERS do
		if p:GetAttribute(a) then
			return a
		end
	end
	if root.Anchored then
		return "held still"
	end
	local oxygen = (Shared :: any).oxygenActive
	if typeof(oxygen) == "function" and oxygen(p) then
		return "on oxygen"
	end
	-- (...or a pack that's switched on: Shared.packOn. Start one on the scooter and you're off it.)
	if Shared.packOn(p) then
		return "flying"
	end
	return nil
end

-- Both hands on something (heavy, or anything held: Career/Handling).
local function handsFull(p: Player): boolean
	if p:GetAttribute("CarryingHeavy") == true then
		return true
	end
	local H = sibling("Handling")
	if H and typeof(H.heldBy) == "function" then
		local ok, obj = pcall(H.heldBy, p)
		return ok and obj ~= nil
	end
	return false
end

local function inHand(p: Player): boolean
	local I = Game and Game.Items
	return I ~= nil and I.equipped(p) == ITEM and I.has(p, ITEM)
end

-- Guns on the scooter (2026-12-16, the owner: "also add it so you can shoot guns on a scooter";
-- shared Nights/Career's SCOOTER_GUNS, the one switch: false, as it was, anything but the scooter
-- in your hand folds it). All that took a gun out of a rider's hands was the keeper's "put away"
-- below: the hotbar, the gun's click (client Gun.fire) and the server's shot (Gun.use) never
-- asked about a scooter, and a shot can't meet the scooter (its parts answer no ray, and they're
-- in the shooter's own character, which a shot passes). So: riding, a gun of theirs in hand
-- keeps the ride. Getting on still takes the scooter in hand (`mount`), and the bat, the
-- flashlight and everything else still folds it.
local GUNS = Shared.ScooterGuns == true
local function armed(p: Player): boolean
	local I = Game and Game.Items
	if not GUNS or I == nil or not I.has(p, ITEM) then
		return false
	end
	local held = I.equipped(p)
	return Config.Guns[held] ~= nil and I.has(p, held)
end

local function indoors(pos: Vector3): boolean
	local C = sibling("Creatures")
	if C and typeof(C.refuge) == "function" then
		local ok, yes = pcall(C.refuge, pos)
		return ok and yes == true
	end
	return false
end

-- The model ----------------------------------------------------------------------------------------

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = parent
	return p
end

local function weld(a: BasePart, b: BasePart, c0: CFrame, name: string?): Weld
	local w = Instance.new("Weld")
	w.Name = name or "ScooterWeld"
	w.Part0 = a
	w.Part1 = b
	w.C0 = c0
	w.Parent = b
	return w
end

local function motor(a: BasePart, b: BasePart, c0: CFrame, name: string): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = a
	m.Part1 = b
	m.C0 = c0
	m.C1 = CFrame.identity
	m.Parent = b
	return m
end

-- A frame centred on `c` with its X along `d` (a cylinder's axis).
local function along(c: Vector3, d: Vector3): CFrame
	local x = d.Unit
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.zAxis
	local z = x:Cross(ref).Unit
	return CFrame.fromMatrix(c, x, z:Cross(x), z)
end

-- A box from `p0` to `p1` (its Z along the run) and how long it is.
local function seg(p0: Vector3, p1: Vector3): (CFrame, number)
	local d = p1 - p0
	local up = if math.abs(d.Unit.Y) > 0.95 then Vector3.zAxis else Vector3.yAxis
	return CFrame.lookAt((p0 + p1) / 2, p1, up), d.Magnitude
end

-- One wheel: an alloy hub that stands proud of the urethane on both faces (so the core shows),
-- a cross of spokes on each face (so it's seen to turn) and the axle nut. Spins on its Motor6D
-- (client Career/Scooter turns it).
local function wheel(model: Model, holder: BasePart, holderCF: CFrame, at: Vector3, G: CFrame, name: string)
	local hubCF = G * CFrame.new(at)
	local hub = newPart(model, name .. "Hub", Vector3.new(0.125, 0.33, 0.33), hubCF, ALLOY, METAL, CYL)
	motor(holder, hub, holderCF:Inverse() * CFrame.new(at), "Scooter" .. name .. "Spin")
	local function onHub(
		n: string,
		size: Vector3,
		rel: CFrame,
		color: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	)
		local p = newPart(model, name .. n, size, hubCF * rel, color, mat, shape)
		weld(hub, p, rel)
	end
	onHub("Tyre", Vector3.new(0.11, WHEEL_R * 2, WHEEL_R * 2), CFrame.identity, URETHANE, SMOOTH, CYL)
	onHub("Nut", Vector3.new(0.15, 0.08, 0.08), CFrame.identity, STEEL, METAL, CYL)
	for _, side in { -1, 1 } do
		onHub("SpokeA", Vector3.new(0.01, 0.3, 0.045), CFrame.new(side * 0.067, 0, 0), ALLOY_DARK, METAL)
		onHub("SpokeB", Vector3.new(0.01, 0.045, 0.3), CFrame.new(side * 0.067, 0, 0), ALLOY_DARK, METAL)
	end
end

-- The scooter under a body standing `stand` studs above its soles. Parts are welded to three
-- carriers: Base (on the body's root: the Motor6D ScooterMount), BarRoot (the stem, bar, fork and front wheel: ScooterSteer turns
-- it about the steering axis) and DeckRoot (the deck, the back wheel, the brake: ScooterWhip
-- whips it round the same axis). Marks for the client's pose: HandL / HandR (BarRoot), FootF /
-- FootB (DeckRoot). Returns the model, its mount weld, the headlight's lights and the lens.
local function build(root: BasePart, stand: number): (Model, Motor6D, { Light }, BasePart)
	local model = Instance.new("Model")
	model.Name = RIDE
	local mountC0 = CFrame.new(0, -stand, 0)
	local G = root.CFrame * mountC0
	local Fp = CFrame.fromMatrix(PIVOT, Vector3.xAxis, AXIS)
	local Rot = Fp.Rotation
	local fwd = Fp.LookVector -- (the stem's front)
	local hidden = Vector3.new(0.1, 0.1, 0.1)
	local base = newPart(model, "Base", Vector3.new(0.2, 0.2, 0.2), G, BLACK, SMOOTH)
	base.Transparency = 1
	model.PrimaryPart = base
	-- (A Motor6D, not a weld: every client leans it into the turns and turns the tricks with its
	-- Transform, the body's Root joint by the same: client Career/Scooter.)
	local mount = motor(root, base, mountC0, "ScooterMount")
	local barRoot = newPart(model, "BarRoot", hidden, G * Fp, BLACK, SMOOTH)
	barRoot.Transparency = 1
	motor(base, barRoot, Fp, "ScooterSteer")
	local deckRoot = newPart(model, "DeckRoot", hidden, G * Fp, BLACK, SMOOTH)
	deckRoot.Transparency = 1
	motor(base, deckRoot, Fp, "ScooterWhip")

	local function add(
		holder: BasePart,
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = newPart(model, name, size, G * cf, color, mat, shape)
		weld(holder, p, if holder == base then cf else Fp:Inverse() * cf)
		return p
	end
	local function bar(n: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		return add(barRoot, n, size, cf, color, mat, shape)
	end
	local function deck(n: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		return add(deckRoot, n, size, cf, color, mat, shape)
	end

	-- The deck: an extruded alloy plank with its side rails, the hollow underneath, the battery
	-- slung under it, black grip tape on top, the end cap.
	deck("Deck", Vector3.new(0.44, 0.1, 1.62), CFrame.new(0, 0.27, -0.05), DECK_COL, METAL)
	for _, side in { -1, 1 } do
		deck("Rail", Vector3.new(0.026, 0.11, 1.6), CFrame.new(side * 0.213, 0.272, -0.05), RAIL_COL, METAL)
	end
	deck("Channel", Vector3.new(0.3, 0.03, 1.4), CFrame.new(0, 0.207, -0.05), RAIL_COL, METAL)
	deck("Battery", Vector3.new(0.32, 0.055, 1.18), CFrame.new(0, 0.18, -0.08), BLACK, SMOOTH)
	deck(
		"GripTape",
		Vector3.new(0.39, 0.012, 1.46),
		CFrame.new(0, DECK_TOP - 0.006, -0.06),
		TAPE_COL,
		Enum.Material.Sand
	)
	deck("EndCap", Vector3.new(0.4, 0.09, 0.02), CFrame.new(0, 0.27, 0.765), RAIL_COL, METAL)
	-- The neck up to the headtube, braced underneath; the headtube with its headset cups.
	local cf, len = seg(Vector3.new(0, 0.29, -0.8), Vector3.new(0, 0.52, -1.0))
	deck("Neck", Vector3.new(0.2, 0.12, len), cf, DECK_COL, METAL)
	cf, len = seg(Vector3.new(0, 0.23, -0.76), Vector3.new(0, 0.42, -0.98))
	deck("Gusset", Vector3.new(0.13, 0.07, len), cf, RAIL_COL, METAL)
	deck("Headtube", Vector3.new(0.44, 0.17, 0.17), along(PIVOT + AXIS * 0.2, AXIS), DECK_COL, METAL, CYL)
	deck("CupLow", Vector3.new(0.04, 0.19, 0.19), along(PIVOT, AXIS), BLACK, METAL, CYL)
	deck("CupHigh", Vector3.new(0.04, 0.19, 0.19), along(PIVOT + AXIS * 0.42, AXIS), BLACK, METAL, CYL)
	-- The back: dropouts either side of the wheel, the axle, the brake fender on its hinge.
	for _, side in { -1, 1 } do
		cf, len = seg(Vector3.new(side * 0.095, 0.27, 0.7), Vector3.new(side * 0.095, AXLE_Y, REAR_Z))
		deck("Dropout", Vector3.new(0.04, 0.1, len + 0.08), cf, DECK_COL, METAL)
	end
	deck("RearAxle", Vector3.new(0.27, 0.06, 0.06), CFrame.new(0, AXLE_Y, REAR_Z), STEEL, METAL, CYL)
	deck("FenderHinge", Vector3.new(0.2, 0.07, 0.07), CFrame.new(0, 0.345, 0.75), BLACK, METAL, CYL)
	cf, len = seg(Vector3.new(0, 0.35, 0.75), Vector3.new(0, 0.53, 0.99))
	deck("Fender", Vector3.new(0.17, 0.025, len), cf, BLACK, METAL)
	cf, len = seg(Vector3.new(0, 0.53, 0.99), Vector3.new(0, 0.44, 1.21))
	deck("FenderTail", Vector3.new(0.17, 0.025, len), cf, BLACK, METAL)
	wheel(model, deckRoot, Fp, Vector3.new(0, AXLE_Y, REAR_Z), G, "Rear")

	-- The fork: its crown under the headtube, the legs down to the front axle.
	bar("ForkCrown", Vector3.new(0.28, 0.07, 0.13), CFrame.new(PIVOT - AXIS * 0.05) * Rot, ALLOY_DARK, METAL)
	for _, side in { -1, 1 } do
		cf, len = seg(Vector3.new(side * 0.095, 0.45, -1.03), Vector3.new(side * 0.095, AXLE_Y, FRONT_Z))
		bar("ForkLeg", Vector3.new(0.04, 0.07, len + 0.05), cf, ALLOY_DARK, METAL)
	end
	bar("FrontAxle", Vector3.new(0.27, 0.06, 0.06), CFrame.new(0, AXLE_Y, FRONT_Z), STEEL, METAL, CYL)
	wheel(model, barRoot, Fp, Vector3.new(0, AXLE_Y, FRONT_Z), G, "Front")

	-- The stem: the lower tube, the folding clamp (its block, hinge pin, quick-release lever and
	-- latch ring), the height collar, the upper tube to the bar.
	local barY = math.clamp(stand * 0.95, 2.2, 3.8) -- (the collar's set to the rider's height)
	local barAt = (barY - PIVOT.Y) / AXIS.Y
	local B = PIVOT + AXIS * barAt
	bar("StemLow", Vector3.new(0.63, 0.124, 0.124), along(PIVOT + AXIS * 0.735, AXIS), ALLOY, METAL, CYL)
	bar("FoldClamp", Vector3.new(0.2, 0.22, 0.2), CFrame.new(PIVOT + AXIS * 0.52) * Rot, BLACK, SMOOTH)
	bar("FoldPin", Vector3.new(0.26, 0.05, 0.05), CFrame.new(PIVOT + AXIS * 0.46 + fwd * 0.1), STEEL, METAL, CYL)
	bar(
		"FoldLever",
		Vector3.new(0.04, 0.26, 0.05),
		CFrame.new(PIVOT + AXIS * 0.57 + fwd * 0.12 + Vector3.xAxis * 0.1) * Rot,
		ALLOY_DARK,
		METAL
	)
	bar(
		"FoldKnob",
		Vector3.new(0.07, 0.07, 0.07),
		CFrame.new(PIVOT + AXIS * 0.7 + fwd * 0.12 + Vector3.xAxis * 0.1),
		BLACK,
		SMOOTH,
		Enum.PartType.Ball
	)
	bar("LatchRing", Vector3.new(0.05, 0.15, 0.15), along(PIVOT + AXIS * 0.66, AXIS), ALLOY_DARK, METAL, CYL)
	bar("Collar", Vector3.new(0.09, 0.15, 0.15), along(PIVOT + AXIS * 1.07, AXIS), BLACK, METAL, CYL)
	bar(
		"CollarLever",
		Vector3.new(0.03, 0.12, 0.035),
		CFrame.new(PIVOT + AXIS * 1.07 + fwd * 0.085 + Vector3.xAxis * 0.04) * Rot,
		ALLOY_DARK,
		METAL
	)
	bar(
		"StemHigh",
		Vector3.new(math.max(0.2, barAt - 1.07), 0.11, 0.11),
		along(PIVOT + AXIS * ((1.07 + barAt) / 2), AXIS),
		ALLOY,
		METAL,
		CYL
	)
	-- The T-bar: its clamp and the little display on it, the crossbar, the grips with their
	-- flanges, the bar ends, the thumb throttle by the right grip.
	bar("BarClamp", Vector3.new(0.2, 0.14, 0.15), CFrame.new(B) * Rot, BLACK, SMOOTH)
	bar("Display", Vector3.new(0.14, 0.03, 0.1), CFrame.new(B + Vector3.new(0, 0.085, -0.01)) * Rot, BLACK, SMOOTH)
	bar(
		"Screen",
		Vector3.new(0.11, 0.006, 0.07),
		CFrame.new(B + Vector3.new(0, 0.1, -0.01)) * Rot,
		SCREEN,
		Enum.Material.Glass
	)
	bar("Crossbar", Vector3.new(BAR_W, 0.104, 0.104), CFrame.new(B), ALLOY, METAL, CYL)
	for _, side in { -1, 1 } do
		local gx = side * (BAR_W / 2 - 0.21)
		bar(
			"Grip",
			Vector3.new(0.4, 0.15, 0.15),
			CFrame.new(B + Vector3.new(gx, 0, 0)),
			RUBBER,
			Enum.Material.Fabric,
			CYL
		)
		bar(
			"GripFlange",
			Vector3.new(0.03, 0.18, 0.18),
			CFrame.new(B + Vector3.new(side * (BAR_W / 2 - 0.42), 0, 0)),
			RUBBER,
			SMOOTH,
			CYL
		)
		bar(
			"BarEnd",
			Vector3.new(0.03, 0.135, 0.135),
			CFrame.new(B + Vector3.new(side * (BAR_W / 2 + 0.005), 0, 0)),
			ALLOY_DARK,
			METAL,
			CYL
		)
		local a = Instance.new("Attachment")
		a.Name = if side < 0 then "HandL" else "HandR"
		a.CFrame = Fp:Inverse() * CFrame.new(B + Vector3.new(gx, 0, 0))
		a.Parent = barRoot
	end
	bar(
		"Throttle",
		Vector3.new(0.06, 0.05, 0.09),
		CFrame.new(B + Vector3.new(BAR_W / 2 - 0.46, 0.02, -0.07)),
		BLACK,
		SMOOTH
	)
	-- The headlight: a band round the stem, its bracket, the housing, a bright bezel, the lens;
	-- the lights ride an invisible emitter just ahead of the lens, aimed a touch down the road.
	local S = PIVOT + AXIS * LAMP_AT
	bar("LampBand", Vector3.new(0.08, 0.14, 0.14), along(S, AXIS), BLACK, SMOOTH, CYL)
	bar("LampBracket", Vector3.new(0.05, 0.05, 0.12), CFrame.new(S + fwd * 0.1) * Rot, BLACK, SMOOTH)
	local H = S + fwd * 0.2
	local facing = CFrame.Angles(0, math.pi / 2, 0) -- (a cylinder's axis along the road)
	bar("LampHousing", Vector3.new(0.16, 0.17, 0.17), CFrame.new(H) * facing, BLACK, SMOOTH, CYL)
	bar(
		"LampBezel",
		Vector3.new(0.02, 0.18, 0.18),
		CFrame.new(H + Vector3.new(0, 0, -0.085)) * facing,
		ALLOY,
		METAL,
		CYL
	)
	local lens = bar(
		"LampLens",
		Vector3.new(0.012, 0.145, 0.145),
		CFrame.new(H + Vector3.new(0, 0, -0.093)) * facing,
		LENS_OFF,
		Enum.Material.Glass,
		CYL
	)
	lens.CastShadow = false
	local emitter = bar(
		"LampEmitter",
		Vector3.new(0.05, 0.05, 0.05),
		CFrame.new(H + Vector3.new(0, 0, -0.14)) * CFrame.Angles(math.rad(-4), 0, 0),
		LENS_ON,
		SMOOTH
	)
	emitter.Transparency = 1
	emitter.CastShadow = false
	local lights: { Light } = {}
	-- (Lights don't fade with distance: a wide shadowless pool near the wheel and a narrower
	-- shadowed throw down the road, like the cars' headlights but weaker. Shared.Vehicles.)
	for _, spec in { { "Near", 110, 22, 1.3, false }, { "Throw", 40, 60, 1.9, true } } do
		local s = Instance.new("SpotLight")
		s.Name = spec[1] :: string
		s.Face = Enum.NormalId.Front
		s.Angle = spec[2] :: number
		s.Range = spec[3] :: number
		s.Brightness = spec[4] :: number
		s.Shadows = spec[5] :: boolean
		s.Color = Vehicles.HeadColor
		s.Enabled = false
		s:SetAttribute("BaseAngle", s.Angle)
		s:SetAttribute("BaseRange", s.Range)
		s:SetAttribute("BaseBrightness", s.Brightness)
		s.Parent = emitter
		table.insert(lights, s)
	end
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Range = 3
	glow.Brightness = 0.7
	glow.Color = LENS_ON
	glow.Shadows = false
	glow.Enabled = false
	glow:SetAttribute("BaseBrightness", glow.Brightness)
	glow.Parent = lens
	table.insert(lights, glow)

	-- Where the feet go (on the grip tape: the left foot forward, the right one back and turned
	-- out), in DeckRoot's frame.
	for _, spec in { { "FootF", -0.03, -0.4, 0.15 }, { "FootB", 0.04, 0.4, -0.5 } } do
		local a = Instance.new("Attachment")
		a.Name = spec[1] :: string
		a.CFrame = Fp:Inverse()
			* CFrame.new(spec[2] :: number, DECK_TOP, spec[3] :: number)
			* CFrame.Angles(0, spec[4] :: number, 0)
		a.Parent = deckRoot
	end
	model:SetAttribute("DeckTop", DECK_TOP)
	model:SetAttribute("WheelRadius", WHEEL_R)
	return model, mount, lights, lens
end

-- In your hands, folded: the stem down flat along the deck and through your fist, the bar's
-- grips folded down, carried at your side (client Career/Scooter hangs the arm; package frame:
-- X out from the body, -Z forward). No lights in it (server Items' props light up in the hand).
local function buildFolded(character: Model, hand: BasePart, isR6: boolean)
	local Items = Game and Game.Items
	if not Items or typeof(Items.prop) ~= "function" then
		return
	end
	local old = character:FindFirstChild("Held" .. ITEM)
	if old then
		old:Destroy()
	end
	local grip = if isR6 then CFrame.new(0.12, -1.02, 0) else CFrame.new(0.1, -0.1, 0)
	local _, piece = Items.prop(character, ITEM, hand, grip)
	local pk = CFrame.new(0.08, 0, 0.35) -- (the fist holds the stem a third of the way back)
	local alongZ = CFrame.Angles(0, math.pi / 2, 0)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	local function at(x: number, y: number, z: number): CFrame
		return pk * CFrame.new(x, y, z)
	end
	piece("Stem", Vector3.new(1.5, 0.11, 0.11), at(0, 0, -0.05) * alongZ, ALLOY, METAL, CYL)
	piece("FoldClamp", Vector3.new(0.2, 0.2, 0.22), at(0, -0.05, -0.78), BLACK, SMOOTH)
	piece("Collar", Vector3.new(0.09, 0.15, 0.15), at(0, 0, -0.2) * alongZ, BLACK, METAL, CYL)
	piece("Deck", Vector3.new(0.44, 0.1, 1.62), at(0, -0.19, 0), DECK_COL, METAL)
	piece("GripTape", Vector3.new(0.39, 0.012, 1.46), at(0, -0.134, -0.01), TAPE_COL, Enum.Material.Sand)
	piece("Battery", Vector3.new(0.32, 0.055, 1.18), at(0, -0.27, -0.03), BLACK, SMOOTH)
	piece("Neck", Vector3.new(0.2, 0.14, 0.26), at(0, -0.14, -0.86) * CFrame.Angles(-0.6, 0, 0), DECK_COL, METAL)
	piece("Headtube", Vector3.new(0.34, 0.17, 0.17), at(0, -0.02, -0.98) * upright, DECK_COL, METAL, CYL)
	for _, spec in { { "Front", -1.12 }, { "Rear", 0.98 } } do
		local z = spec[2] :: number
		local n = spec[1] :: string
		piece(n .. "Tyre", Vector3.new(0.11, 0.48, 0.48), at(0, -0.3, z), URETHANE, SMOOTH, CYL)
		piece(n .. "Hub", Vector3.new(0.125, 0.33, 0.33), at(0, -0.3, z), ALLOY, METAL, CYL)
		piece(n .. "Nut", Vector3.new(0.15, 0.08, 0.08), at(0, -0.3, z), STEEL, METAL, CYL)
	end
	for _, side in { -1, 1 } do
		piece("ForkLeg", Vector3.new(0.04, 0.3, 0.07), at(side * 0.095, -0.17, -1.08), ALLOY_DARK, METAL)
		piece("Dropout", Vector3.new(0.04, 0.1, 0.32), at(side * 0.095, -0.25, 0.86), DECK_COL, METAL)
		-- (the grips folded down either side of the stem's end, over the fender)
		piece(
			"Grip",
			Vector3.new(0.4, 0.15, 0.15),
			at(side * 0.17, -0.2, 0.74) * upright,
			RUBBER,
			Enum.Material.Fabric,
			CYL
		)
	end
	piece("Fender", Vector3.new(0.17, 0.025, 0.4), at(0, -0.04, 0.98) * CFrame.Angles(0.15, 0, 0), BLACK, METAL)
	piece("Crossbar", Vector3.new(0.34, 0.1, 0.1), at(0, 0, 0.74), ALLOY, METAL, CYL)
	piece("BarClamp", Vector3.new(0.16, 0.13, 0.15), at(0, 0.02, 0.74), BLACK, SMOOTH)
	-- (the headlight, facing the sky now the stem's folded back)
	piece("LampHousing", Vector3.new(0.16, 0.17, 0.17), at(0, 0.13, 0.2) * upright, BLACK, SMOOTH, CYL)
	piece("LampLens", Vector3.new(0.012, 0.145, 0.145), at(0, 0.215, 0.2) * upright, LENS_OFF, Enum.Material.Glass, CYL)
end

-- The folded one out of sight while you ride it (and back after). Its parts remember how they
-- were seen (attr ScooterAlpha).
local function setFolded(char: Model, show: boolean): Model?
	local held = char:FindFirstChild("Held" .. ITEM)
	if not held then
		return nil
	end
	for _, d in held:GetDescendants() do
		if d:IsA("BasePart") then
			local a = d:GetAttribute("ScooterAlpha")
			if show then
				if typeof(a) == "number" then
					d.Transparency = a
					d:SetAttribute("ScooterAlpha", nil)
				end
			elseif typeof(a) ~= "number" then
				d:SetAttribute("ScooterAlpha", d.Transparency)
				d.Transparency = 1
			end
		end
	end
	return held :: Model
end

-- The headlight's setting, from the rider's two attributes.
local function lightMode(p: Player): string
	if p:GetAttribute(LIGHT_OFF) == true then
		return "off"
	end
	return if p:GetAttribute(LIGHT_LOW) == true then "medium" else "high"
end

-- `mode`: "high" | "medium" | "off". `super`: the rider owns the super flashlight (LIGHT_MEDIUM's
-- note, above, says what each step is then).
local function setLight(r: Ride, mode: string, super: boolean)
	local on = mode ~= "off"
	r.lightOn = on
	r.lightMode = mode
	r.lightSuper = super
	local S = Config.SuperLight
	for _, l in r.lights do
		if l.Parent then
			l.Enabled = on
			local bright = l:GetAttribute("BaseBrightness")
			if on and typeof(bright) == "number" then
				local near = l.Name == "Near"
				local kRange, kAngle, kBright = 1, 1, 1
				if mode == "high" and super then
					kRange = S.Range
					kAngle = if near then 1 else S.Angle -- (the near pool's as wide as it gets)
					kBright = if near then S.Near else S.Brightness
				elseif mode == "medium" and not super then
					kRange, kBright = LIGHT_MEDIUM.range, LIGHT_MEDIUM.brightness
				end
				l.Brightness = bright * kBright
				local range, angle = l:GetAttribute("BaseRange"), l:GetAttribute("BaseAngle")
				if l:IsA("SpotLight") and typeof(range) == "number" and typeof(angle) == "number" then
					l.Range = math.min(60, range * kRange)
					l.Angle = math.min(160, angle * kAngle)
				end
			end
		end
	end
	local lens = r.lens
	if lens and lens.Parent then
		lens.Material = if on then Enum.Material.Neon else Enum.Material.Glass
		lens.Color = if on then LENS_ON else LENS_OFF
	end
end

-- On and off --------------------------------------------------------------------------------------

local function dismount(p: Player, how: string)
	local r = rides[p]
	if not r then
		return
	end
	rides[p] = nil
	anywhere[p] = nil
	lastWhat[p] = "off: " .. how
	for _, c in r.conns do
		c:Disconnect()
	end
	local root = r.root
	local alive = root.Parent ~= nil and r.hum.Parent ~= nil and r.hum.Health > 0
	local vel = if alive then root.AssemblyLinearVelocity else Vector3.zero
	r.model:Destroy()
	if r.char.Parent then
		setFolded(r.char, true)
	end
	if p.Parent then
		p:SetAttribute(RIDING, nil)
		p:SetAttribute(TRICK, nil)
	end
	if STEP_OFF[how] and alive then
		sfx("CareerLever", root, { Volume = 0.3, PlaybackSpeed = 1.3, RollOffMaxDistance = 40 })
		local flatV = Vector3.new(vel.X, 0, vel.Z)
		if flatV.Magnitude > STUMBLE and Game.Items then
			-- (Stepped off at speed: the feet can't keep up.)
			Game.Items.ragdoll(p, flatV * 0.7 + Vector3.new(0, 10, 0), 1.1, "", "Bite")
		end
	end
end

local function dismountAll(how: string)
	for p in table.clone(rides) do
		dismount(p, how)
	end
end

local function mount(p: Player, forced: boolean?): (boolean, string)
	if rides[p] then
		return true, "already on it"
	end
	local c, h, root = bodyOf(p)
	if not c or not h or not root or h.Health <= 0 then
		return false, "no body"
	end
	if not allowed(p) then
		-- (AT_BASE: that leaves the fade home, with nothing to say.)
		if not forced and not AT_BASE then
			say(p, "Not here. It's for the job.")
		end
		return false,
			if AT_BASE
				then "not on a heist or at base (the fade home, or no session: `career ride`)"
				else "not on a heist (career phase Heist first, or `career ride`)"
	end
	local why = blocked(p, h, root)
	if why then
		return false, why
	end
	if handsFull(p) then
		say(p, "Both hands are full.")
		return false, "hands full"
	end
	if not inHand(p) then
		return false, "not in hand"
	end
	if h:GetState() == Enum.HumanoidStateType.Swimming then
		say(p, "Not in the water.")
		return false, "swimming"
	end
	local ok, model, mountWeld, lights, lens = pcall(build, root, standHeight(h, root))
	if not ok then
		warn("[Career/Scooter] build failed:", model)
		return false, "build failed"
	end
	local r: Ride = {
		char = c,
		hum = h,
		root = root,
		model = model,
		mount = mountWeld,
		lights = lights,
		lens = lens,
		lightOn = nil,
		folded = nil,
		since = os.clock(),
		speed = 0,
		peak = 0,
		best = 0,
		stillAt = os.clock(),
		toFast = nil,
		told = nil,
		noiseAt = 0,
		lightAt = os.clock(),
		trickN = 0,
		conns = {},
	}
	model.Parent = c
	rides[p] = r
	lastWhat[p] = "on"
	table.insert(
		r.conns,
		h:GetPropertyChangedSignal("SeatPart"):Connect(function()
			if h.SeatPart then
				dismount(p, "seat")
			end
		end)
	)
	table.insert(
		r.conns,
		h.Died:Connect(function()
			dismount(p, "died")
		end)
	)
	r.folded = setFolded(c, false)
	setLight(r, lightMode(p), Config.ownsPerk(p, "SuperLight"))
	p:SetAttribute(TRICK, nil)
	p:SetAttribute(RIDING, true)
	sfx("CareerLever", root, { Volume = 0.32, PlaybackSpeed = 1.15, RollOffMaxDistance = 40 })
	return true, "on"
end

local function toggle(p: Player)
	if rides[p] then
		dismount(p, "off")
	else
		mount(p)
	end
end

-- Thrown off it at `speed` along `dir`, `hurt` health gone (never the last of it).
local function throwOff(p: Player, r: Ride, speed: number, dir: Vector3, hurt: number, how: string)
	local root, h = r.root, r.hum
	dismount(p, how)
	lastWhat[p] = string.format("%s at %.0f studs/s (%.0f mph)", how, speed, speed * Vehicles.SpeedScale)
	if not root.Parent or not h.Parent or h.Health <= 0 then
		return
	end
	sfx("CareerClank", root.Position, {
		Volume = math.clamp(speed / 70, 0.3, 0.85),
		PlaybackSpeed = 1.1 + math.random() * 0.1,
		RollOffMaxDistance = 90,
	})
	if speed < 14 then
		return -- (barely moving: off it, no tumble)
	end
	sfx("CareerThud", root.Position, { Volume = 0.6, RollOffMaxDistance = 70 })
	local soft = gentle() -- (base camp: no harm in it, and nothing hears it)
	if not soft then
		noise(root.Position, CRASH_NOISE, "Crash", p)
	end
	local amount = if soft then 0 else math.floor(math.min(hurt, h.Health - 1))
	if amount >= 1 then
		h:TakeDamage(amount)
	end
	local way = flat(dir) or flat(root.CFrame.LookVector) or Vector3.new(0, 0, -1)
	local impulse = way * (speed * 0.55) + Vector3.new(0, 14 + speed * 0.22, 0)
	if Game.Items then
		Game.Items.ragdoll(p, impulse, math.clamp(1.2 + speed / 60, 1.3, 2.4), "", "Bite")
	end
end

-- Requests ------------------------------------------------------------------------------------------

local function claimed(r: Ride, v: any): number
	local s = tonumber(v) or 0
	if s ~= s then
		s = 0
	end
	-- (TOP x 1.2, 80.4 studs/s: room for the client's boost, Shift held, BOOST_TOP 80 = 60 mph.)
	return math.clamp(s, 0, math.min(TOP * 1.2, r.peak + CLAIM_SLACK))
end

local function dirOf(v: any, r: Ride): Vector3
	if typeof(v) == "Vector3" and v.Magnitude > 0.1 and v.Magnitude < 2 then
		return v
	end
	return r.root.CFrame.LookVector
end

local function isPane(part: Instance): boolean
	return part:IsA("BasePart")
		and (CollectionService:HasTag(part, "CareerWindow") or CollectionService:HasTag(part, "CarSmash"))
end

-- The creature `part` belongs to takes the scooter's blow (SCOOTER_KNOCKS), unless it's one that
-- doesn't feel it.
local function knockCreature(p: Player, r: Ride, part: any, speed: number)
	local M = Game and Game.Minions
	if typeof(part) ~= "Instance" or not M or typeof(M.damage) ~= "function" then
		return
	end
	local node: Instance? = part
	while node and node ~= workspace do
		local kind = node:IsA("Model") and node:GetAttribute("Minion")
		if typeof(kind) == "string" then
			for _, name in UNFAZED do
				if string.find(kind, name, 1, true) then
					return
				end
			end
			local at = (node :: Model):GetPivot().Position
			if node:GetAttribute("MinionState") ~= "Dead" and (at - r.root.Position).Magnitude <= KNOCK_REACH then
				local from = r.root.Position
				local ok, died = pcall(M.damage, node, from, KNOCK_BLOW, p, { source = "Scooter" })
				if KNOCK_RAGDOLL and ok and not died and typeof(M.floor) == "function" then
					local throw = math.clamp(speed * KNOCK_THROW, KNOCK_SLOW, KNOCK_FAST)
					pcall(M.floor, node, from, p, KNOCK_DOWN, throw)
				end
			end
			return
		end
		node = node.Parent
	end
end

local function onCrash(p: Player, r: Ride, value: any)
	local speed = claimed(r, value.speed)
	local dir = dirOf(value.dir, r)
	local part = value.part
	if typeof(part) == "Instance" and isPane(part) and speed >= GLASS - 4 then
		local pane = part :: BasePart
		local H = sibling("Handling")
		local broken = H and typeof(H.isBroken) == "function" and H.isBroken(pane)
		if not broken and (pane.Position - r.root.Position).Magnitude < 16 + pane.Size.Magnitude / 2 then
			if H and typeof(H.breakWindow) == "function" then
				pcall(H.breakWindow, pane, p, (flat(dir) or dir) * speed * 0.6)
			end
			-- (Ridden at on the ground, the glass starts above the rider's middle: the client
			-- names the window over the wall it met, and lifts itself to the sill, paneAbove and
			-- throughGlass. Not from here: this side sees the rider late, and moving them put
			-- them back a few studs, short of the wall. 2026-12-13)
			throwOff(p, r, speed, dir, math.clamp((speed - 24) * 0.3, 4, 13), "through the glass")
			return
		end
	end
	local least = if value.what == "creature" then CREATURE - 4 else CRASH - 8
	if SCOOTER_KNOCKS and value.what == "creature" and speed >= least then
		knockCreature(p, r, part, speed)
	end
	if speed >= least then
		throwOff(p, r, speed, dir, math.clamp((speed - 30) * 0.32, 4, 15), "crash")
	else
		dismount(p, "bump") -- (slower than that, as far as anyone saw: just off it)
	end
end

local function onHit(p: Player, r: Ride, value: any)
	local speed = claimed(r, value.speed)
	local who = value.who
	local dir = dirOf(value.dir, r)
	if typeof(who) ~= "Instance" or not who:IsA("Model") or speed < HIT_SPEED - 4 then
		return onCrash(p, r, value)
	end
	local root = r.root
	local way = flat(dir) or Vector3.new(0, 0, -1)
	local reach = 12 + speed * 0.12
	local B = Game.Bystanders
	local theirs = B and B.roots()[who]
	local knocked = false
	if theirs and (theirs.Position - root.Position).Magnitude < reach then
		local away = flat(theirs.Position - root.Position) or way
		local impulse = way * (speed * 0.8) + away * 10 + Vector3.new(0, 18 + speed * 0.2, 0)
		knocked = B.bonk(who, root.Position, p, impulse) == true
		if knocked then
			noise(theirs.Position, 50, "Bonk", p)
		end
	else
		local victim = Players:GetPlayerFromCharacter(who)
		local vr = victim
			and victim ~= p
			and victim.Character
			and victim.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- (Not at base camp, `gentle`: the rider alone comes off. Nor with friendly fire off,
		-- server/Harm: a crew mate ridden into stays on their feet.)
		if
			victim
			and vr
			and (vr.Position - root.Position).Magnitude < reach
			and Game.Items
			and not gentle()
			and not Harm.spares(p, victim, "ram")
		then
			local away = flat(vr.Position - root.Position) or way
			local impulse = way * (speed * 0.7) + away * 10 + Vector3.new(0, 18 + speed * 0.2, 0)
			knocked = if Game.Brawl and Game.Brawl.on()
				then Game.Brawl.ram(p, victim, "Scooter") -- (a town brawl: ridden into, it's off their health)
				else Game.Items.ragdoll(victim, impulse, 1.4, p.DisplayName .. "'s scooter", "Car") == true
		end
	end
	throwOff(p, r, speed * 0.75, dir, math.clamp((speed - 20) * 0.2, 3, 9), if knocked then "into someone" else "crash")
end

function Scooter.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Scooter" then
		return nil
	end
	local t = os.clock()
	local act = value.act
	local r = rides[player]
	if act == "light" then
		if t - (lastAct[player] or -99) < 0.25 then
			return true
		end
		lastAct[player] = t
		-- (high → medium → off → high)
		local was = lightMode(player)
		local now = if was == "high" then "medium" elseif was == "medium" then "off" else "high"
		player:SetAttribute(LIGHT_LOW, if now == "medium" then true else nil)
		player:SetAttribute(LIGHT_OFF, if now == "off" then true else nil)
		if r then
			local pitch = if now == "high" then 1.05 elseif now == "medium" then 0.98 else 0.92
			sfx("Click", r.root, { Volume = 0.3, PlaybackSpeed = pitch, RollOffMaxDistance = 30 })
		end
		return true
	end
	if not r then
		return true
	end
	if act == "off" then
		dismount(player, "off")
	elseif act == "trick" then
		local kind = value.kind
		if (kind == "Spin" or kind == "Whip" or kind == "Flip") and t - (lastTrick[player] or -99) >= TRICK_EVERY then
			lastTrick[player] = t
			r.trickN += 1
			player:SetAttribute(TRICK, string.format("%s:%d:%d", kind, if value.dir == -1 then -1 else 1, r.trickN))
		end
	elseif act == "bail" then
		local speed = claimed(r, value.speed)
		local hard = (tonumber(value.fall) or 0) > 70
		throwOff(
			player,
			r,
			math.max(speed, 16),
			dirOf(value.dir, r),
			math.clamp(4 + speed * 0.06 + (if hard then 4 else 0), 4, 12),
			"bail"
		)
	elseif act == "crash" then
		onCrash(player, r, value)
	elseif act == "hit" then
		onHit(player, r, value)
	elseif act == "report" then
		-- (The rider's speedo, asked for by `career scooter speed`: read back there, nothing else.)
		if player:GetAttribute(DEBUG) == true then
			local was = r.told
			local mph = tonumber(value.mph) or 0
			r.told = {
				speed = tonumber(value.speed) or 0,
				real = tonumber(value.real) or 0,
				mph = mph,
				best = math.max(mph, if was then was.best else 0),
				floor = string.sub(tostring(value.floor), 1, 24),
				surf = tonumber(value.surf) or 0,
				throttle = tonumber(value.throttle) or 0,
				t = t,
			}
		end
	end
	return true
end

-- The keeper ----------------------------------------------------------------------------------------

local function keep(r: Ride, p: Player, t: number, dt: number)
	local c, h, root = bodyOf(p)
	local why: string? = nil
	if not c or c ~= r.char or not h or h ~= r.hum or h.Health <= 0 or not root or root ~= r.root then
		why = "a new body"
	elseif r.model.Parent ~= c or r.mount.Parent == nil or r.mount.Part0 ~= root then
		why = "came apart"
	elseif not allowed(p) then
		why = "out of the heist"
	else
		why = blocked(p, h, root)
		if not why and handsFull(p) then
			why = "hands full"
		elseif not why and not inHand(p) and not armed(p) then
			why = "put away"
		end
	end
	if why then
		dismount(p, why)
		return
	end
	local rootPart = root :: BasePart
	local v = rootPart.AssemblyLinearVelocity
	local s = Vector3.new(v.X, 0, v.Z).Magnitude
	r.speed = s
	r.peak = math.max(s, r.peak - dt * PEAK_FALL)
	r.best = math.max(r.best, s)
	if s < STILL then
		r.stillAt = t
	elseif r.stillAt and s >= FAST then
		r.toFast, r.stillAt = t - r.stillAt, nil -- (0 to 50, for `career scooter speed`)
	end
	if s > 4 and t >= r.noiseAt and not gentle() then
		r.noiseAt = t + NOISE_EVERY
		noise(rootPart.Position, WHINE_MIN + (WHINE_MAX - WHINE_MIN) * math.clamp(s / TOP, 0, 1), "Scooter", p)
	end
	local mode = lightMode(p)
	local super = Config.ownsPerk(p, "SuperLight")
	if mode ~= r.lightMode or super ~= r.lightSuper then
		setLight(r, mode, super)
	end
	if mode ~= "off" and t - r.lightAt >= LIGHT_EVERY then
		r.lightAt = t
		if phase() == "Heist" and not indoors(rootPart.Position) then
			noise(rootPart.Position, LIGHT_NOISE, "CareerLight", p)
		end
	end
	local held = (c :: Model):FindFirstChild("Held" .. ITEM)
	if held and held ~= r.folded then
		r.folded = setFolded(c :: Model, false) -- (rebuilt on a late body part: out of sight again)
	end
end

-- Contract ------------------------------------------------------------------------------------------

function Scooter.init(game_: any, _out: any?, context: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	ctx = context
	local items = Game.Items
	if items and items.registerUse then
		items.registerUse(ITEM, function(player: Player, _look: Vector3)
			toggle(player)
		end)
	end
	if items and items.registerProp then
		items.registerProp(ITEM, buildFolded)
	end
	Net.gameState():GetAttributeChangedSignal("CareerPhase"):Connect(function()
		for p in table.clone(rides) do
			if not allowed(p) then
				dismount(p, "out of the heist")
			end
		end
	end)
	-- (AT_BASE: E at the job board in the truck. Its panel frees the cursor, the hotbar's clicks
	-- stop with it and there'd be no folding it: off it first, whatever the pace.)
	local board = AT_BASE and ctx and typeof(ctx.base) == "table" and ctx.base.jobPrompt
	if typeof(board) == "Instance" and board:IsA("ProximityPrompt") then
		board.Triggered:Connect(function(p)
			dismount(p, "the job board")
		end)
	end
	Players.PlayerRemoving:Connect(function(p)
		dismount(p, "gone")
		anywhere[p], lastAct[p], lastTrick[p], lastSaid[p], lastWhat[p], heard[p] = nil, nil, nil, nil, nil, nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < TICK or next(rides) == nil then
			if next(rides) == nil then
				acc = 0
			end
			return
		end
		local span = acc
		acc = 0
		local t = os.clock()
		for p, r in table.clone(rides) do
			local ok, err = pcall(keep, r, p, t, span)
			if not ok then
				warn("[Career/Scooter] keeper:", err)
				dismount(p, "error")
			end
		end
	end)
end

function Scooter.start(_out: any?)
	dismountAll("a new heist")
end

function Scooter.clear()
	dismountAll("7 AM")
end

function Scooter.stop()
	dismountAll("the session's over")
	table.clear(anywhere)
end

function Scooter.rebuild(_out: any?)
	dismountAll("a new town")
end

function Scooter.onPlayerDied(player: Player, _pos: any?)
	dismount(player, "died")
end

function Scooter.onPlayerRespawned(player: Player)
	dismount(player, "a new body")
end

-- Is `player` on one (other parts may ask: server Career/Scooter.riding)?
function Scooter.riding(player: Player): boolean
	return rides[player] ~= nil
end

-- A flyer's body into a creature (Career/Packs): the scooter's blow, by the scooter's rules
-- (SCOOTER_KNOCKS, UNFAZED: knockCreature above), from `from` going `speed`.
function Scooter.knockCreature(p: Player, from: Vector3, part: Instance, speed: number)
	if SCOOTER_KNOCKS and inited then
		knockCreature(p, { root = { Position = from } } :: any, part, speed)
	end
end

-- Studio -------------------------------------------------------------------------------------------

local function info(p: Player): string
	local lines = {}
	local I = Game.Items
	table.insert(
		lines,
		string.format(
			"owned %s · brought %s · in hand %s · light %s",
			tostring(Shared.owns(p, GEAR)),
			tostring(Shared.brings(p, GEAR)),
			tostring(I and I.equipped(p) == ITEM)
				.. (if armed(p) then " (a gun: " .. tostring(I.equipped(p)) .. ", ridden with)" else ""),
			lightMode(p) .. (if Config.ownsPerk(p, "SuperLight") then " (super bulb)" else "")
		)
	)
	local r = rides[p]
	if r then
		table.insert(
			lines,
			string.format(
				"riding %.0fs: %.0f studs/s (%.0f mph), best of the last second %.0f · lights %s · tricks %d",
				os.clock() - r.since,
				r.speed,
				r.speed * Vehicles.SpeedScale,
				r.peak,
				r.lightMode or "off",
				r.trickN
			)
		)
	else
		table.insert(
			lines,
			"not riding"
				.. (
					if allowed(p)
						then ""
						elseif AT_BASE then " (not allowed here: a heist or base camp, or `career ride`)"
						else " (not allowed here: a heist, or `career ride`)"
				)
		)
	end
	table.insert(lines, "last: " .. (lastWhat[p] or "nothing yet"))
	table.insert(
		lines,
		string.format(
			"noises made (the motor, a crash, the light, someone knocked down): %d%s",
			heard[p] or 0,
			if gentle() then " · none here: base camp" else ""
		)
	)
	table.insert(
		lines,
		string.format(
			"top %d studs/s = %.0f mph (the car %d = %.0f) · thrown head on from %d · people from %d · glass from %d · stumble off over %d",
			TOP,
			TOP * Vehicles.SpeedScale,
			Vehicles.Car.MaxSpeed,
			Vehicles.Car.MaxSpeed * Vehicles.SpeedScale,
			CRASH,
			HIT_SPEED,
			GLASS,
			STUMBLE
		)
	)
	table.insert(
		lines,
		if Shared.ScooterTrickChain
			then "keys: click on/off · Space jump, again in the air (pad A) the trick: a spin, or off a height (the ground 3 studs or more below where the wheels stood) a backflip first, once each time off the ground · Space again mid-trick (one going round, or come round in the last quarter of a second): the other one, taking over from the first, 0.3 s after it started at the soonest · F or L light: high, medium, off (pad d-pad right) · mid-trick in the air at a wall: bounce off it · Shift held: up to 60 mph, in a turn a drift · land on a fence rail: grind"
			elseif
				Shared.ScooterTricksSimple
			then "keys: click on/off · Space jump, again in the air (pad A) the trick: a spin, or off a height (the ground 3 studs or more below where the wheels stood) a backflip first, once each time off the ground · F or L light: high, medium, off (pad d-pad right) · mid-trick in the air at a wall: bounce off it · Shift held: up to 60 mph, in a turn a drift · land on a fence rail: grind"
			else "keys: click on/off · Space jump, again in the air spin · in the air Q spin, Z tailwhip, R backflip (pad Y / X / B) · F or L light: high, medium, off (pad d-pad right) · mid-trick in the air at a wall: bounce off it · Shift held: up to 60 mph, in a turn a drift · land on a fence rail: grind"
	)
	return table.concat(lines, "\n")
end

-- `career scooter speed [reset|off]`: how fast it goes, in the speedo's mph (Vehicles.SpeedScale).
-- What the server saw (now, the best of the last second, the best this ride, the last run from a
-- standstill to 50) and the rider's own speedo (asked for from here on: the pace it's asking, the
-- pace the body's doing, the ground under the wheels and what it costs, the throttle). "reset"
-- starts the bests again; "off" stops the reports.
local function speedText(p: Player, how: string?): string
	local function mph(studs: number): number
		return math.floor(studs * Vehicles.SpeedScale + 0.5)
	end
	if how == "off" then
		p:SetAttribute(DEBUG, nil)
		return "speed reports off"
	end
	p:SetAttribute(DEBUG, true)
	local r = rides[p]
	if not r then
		return "not on it (`career ride` first): the rider's speedo reports from now on"
	end
	if how == "reset" then
		r.best, r.peak, r.toFast, r.told = r.speed, r.speed, nil, nil
		r.stillAt = if r.speed < STILL then os.clock() else nil
	end
	local told = r.told
	return string.format(
		"now %d mph (%.1f studs/s) · best of the last second %d mph · best this ride %d mph (%.1f studs/s)"
			.. " · 0 to 50 mph %s · the rider's speedo %s",
		mph(r.speed),
		r.speed,
		mph(r.peak),
		mph(r.best),
		r.best,
		if r.toFast then string.format("in %.1f s", r.toFast) else "not yet (from a standstill)",
		if told
			then string.format(
				"%d mph (asking %.1f, doing %.1f studs/s) on %s ×%.2f, throttle %.2f, %.1f s ago; its best %d mph",
				told.mph,
				told.speed,
				told.real,
				told.floor,
				told.surf,
				told.throttle,
				os.clock() - told.t,
				told.best
			)
			else "not heard from yet (ask again in a second)"
	)
end

function Scooter.debug(d: { [string]: any })
	d.scooter = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "info" then
			return info(player)
		elseif what == "take" then
			dismount(player, "taken")
			player:SetAttribute(Shared.toolAttr(GEAR), nil)
			player:SetAttribute(Shared.kitAttr(GEAR), nil)
			return "scooter taken"
		elseif what == "bail" then
			local r = rides[player]
			if not r then
				return "not on it (`career ride` first)"
			end
			throwOff(player, r, math.max(r.speed, 40), r.root.CFrame.LookVector, 6, "bail (test)")
			return "thrown"
		elseif string.sub(what, 1, 5) == "speed" then
			return speedText(player, string.match(what, "^speed%s+(%a+)"))
		elseif string.sub(what, 1, 5) == "press" then
			-- (The rider's client plays the words: its own Space, timed.)
			if not rides[player] then
				return "not on it (`career ride` first)"
			end
			Net.Event:FireClient(player, "ScooterPress", string.sub(what, 7))
			return "pressing: " .. string.sub(what, 7)
		end
		if not Game.CareerGear then
			return "no Game.CareerGear"
		end
		Game.CareerGear.give(player, GEAR)
		player:SetAttribute(Shared.kitAttr(GEAR), true)
		player:SetAttribute(Shared.outAttr(GEAR), nil)
		if Game.Items then
			Game.Items.equip(player, ITEM)
		end
		return if AT_BASE
			then "the scooter is yours (brought, in your hands): click to ride, on a heist or at base camp, or `career ride`"
			else "the scooter is yours (brought, in your hands): click to ride on a heist, or `career ride`"
	end
	d.ride = function(player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "off" then
			if not rides[player] then
				return "not on it"
			end
			dismount(player, "off")
			return "folded away"
		end
		if not inCareer() or phase() == nil then
			return "not in a career session"
		end
		if not Shared.owns(player, GEAR) and Game.CareerGear then
			Game.CareerGear.give(player, GEAR)
		end
		player:SetAttribute(Shared.kitAttr(GEAR), true)
		player:SetAttribute(Shared.outAttr(GEAR), nil)
		if Game.Items then
			Game.Items.equip(player, ITEM)
		end
		anywhere[player] = true
		local ok, why = mount(player, true)
		if not ok then
			anywhere[player] = nil
			return "can't: " .. why
		end
		return "on it (anywhere this time, a test): click to fold it, or `career ride off`"
	end
end

return Scooter
