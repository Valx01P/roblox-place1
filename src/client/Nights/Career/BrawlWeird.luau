-- ModuleScript → Client.Nights.Career.BrawlWeird
-- The town brawl's weird guns on your side (the switch, the rows and every number:
-- Shared.CareerBrawlWeird; what a shot does: server Career/BrawlWeird). Inert with the switch
-- off, and nothing is made until one of them is fired in a brawl.
--   • Your click (client/Gun's Gun.onArsenalFor, after it has sent the shot): the muzzle's flash,
--     the shot's sound and the kick at once, for the three that fire as fast as they're clicked
--     (the swerve gun, the ricochet laser, the popper). Those with a pace of their own (a row's
--     Pace) or a charge (its Charge) flash when the server says the shot went: it alone knows
--     which click that was.
--   • What flies is drawn off the server's word (kind Shared.CareerBrawlWeird.Event; listed in
--     server Career/BrawlWeird), yours as everybody's, so it is seen where it truly went.
--   • Where a shot leaves from. 2026-12-17, the owner: "when im flying super fast, sometimes my
--     shots come from a position i just left, which looks buggy". The server's word says where
--     the shot began as the server had the shooter; here it is drawn leaving the muzzle of that
--     shooter's gun as THIS screen has it at that moment (client/Gun.muzzleOf: your own hands
--     where you are now; anybody else's where you see them), and what flies comes onto its true
--     path over OFF_TIME. A beam's first leg and a line's near end start at that muzzle too.
--   • Each weapon in its own colour (Shared's Colors), bright enough to read across town:
--       the swerve gun      gold: a bolt with a ribbon behind it that shows the bend
--       the ricochet laser  rose: a thick beam in legs, a flash at every bounce
--       the popper          lime: an orb with a wake; a shell of light where each bursts
--       the disc launcher   teal: a disc sixteen studs across, flat as a plate thrown (Shared's
--                           DISC_FLAT; face on without it), two bars turning in it, a ribbon
--                           as wide as it is behind it
--       the trail gun       purple: a line drawn across the sky that stays, sparks running
--                           down it, fading in its last seconds
--       the geyser          magenta: the bolt down, a shell of light where it lands, forty
--                           streaks up off the surface
--       the swarm           sapphire: eight heads, each leaving a long ribbon that hangs
--       the fuse orb        white: a massive orb that swells, beats faster and ticks as its five
--                           seconds run down, then a blast and its shots, each with a tail
--       the ring laser      scarlet: a giant ring face on to its way, a thick bright tube round a
--                           clear dark hole, swelling and shrinking as it flies by the very sum
--                           the server tests (Shared's ringRadius) and brightening as it swells
--       the triangle laser  amethyst: a flat triangle of three bright bars round a clear hole, face
--                           on to its way, small at the muzzle and bigger the further it has
--                           flown by the very sum the server tests (Shared's triRadius), each
--                           turned a little on from the last so a stream of them winds
--       the laser cubes     green: a glowing cube with a white middle that flies out and stops,
--                           a thin beam out of each face while it waits; set off, it flares,
--                           its beams thicken and brighten and it spins by the very sum the
--                           server tests (Shared's cubeTurn, on the clock the server and every
--                           client share), a fan of light behind each beam as it sweeps
--       the homing launcher amber: a rocket on a tongue of flame, a long ribbon of pale smoke
--                           behind it that shows every turn it made, a blast where it bursts
--       the plasma bomb     indigo round hot pink: plasma gathering at the muzzle for the five
--                           seconds of the charge, sparks drawn into it, a hum that climbs; a giant
--                           ball that flies out, hovers and bursts; four dozen small ones thrown
--                           out of the burst to hang through that sky, each a shell of light and a
--                           crack when it goes off, the waves rippling out from the middle by the
--                           very sum the server tests (Shared's fieldAt, on the clock the server
--                           and every client share)
--   • Your own charge on your own screen: a bar under the crosshair that fills over the five
--     seconds, says so if the charge is lost, and counts down the wait before the next.
--   • The second input (the popper's orbs burst, the cube gun's cubes spin): the keys in Shared's
--     Pop, bound only while one of those two is in your hand in a brawl; a press asks the server.
--     Its line in the list of controls (UI/KeyList) is Shared's KeyRow, shown only while a brawl
--     is on.
-- Cheap by construction: everything seen or heard is one of a fixed number of instances made once
-- and used again (CAPS below), parked far overhead between uses and moved in one
-- workspace:BulkMoveTo a frame. With a pool in use a new effect is simply not drawn. Nothing is
-- made per shot, the frame's step runs only while something is out, and the lot (the folder
-- workspace.BrawlWeirdFx) is destroyed when the brawl ends or the server says "clear". The
-- sounds are the game's own (Shared.Sounds), pitched: no new asset.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local W = require(ReplicatedStorage.Shared.CareerBrawlWeird)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a wearer's clones fire these too)
local Gun = require(script.Parent.Parent.Parent.Gun)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: what a round leaves in the air)

local BrawlWeird = {}

local FOLDER = "BrawlWeirdFx"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- (the engine's own puff, as SPARKLE is its spark)
local AWAY = CFrame.new(0, 30000, 0) -- where a pooled part waits between uses
local LATE = 0.6 -- seconds past its time a thing is kept for the server's word, then dropped
local OFF_TIME = 0.3 -- seconds a thing takes to come from the muzzle on this screen onto its true path
local OFF_MOST = 60 -- studs: a muzzle further than this from where the server had the shot isn't used
local LINE_FADE = 4 -- the last seconds of a line's minute, in which it fades
local NEON = Enum.Material.Neon
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder
local AXES = { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis }
local STREAK_LONG = 22 -- studs: one of the geyser's rounds
local SHARD_LONG = 12 -- ...and one of a fuse orb's shots
-- With Shared's BRAWL_ROUND_SPEED each of those is drawn for its first STREAK_SEEN studs and no
-- farther (it hits as far as it ever did: that's the server's sum). They're a stud thick, under
-- a pixel by then, and at half the speed twice as many would be in the air for the town's width.
local STREAK_SEEN = 1200
local METER = "BrawlWeirdCharge" -- (the ScreenGui: your own charge)
local RING_HANDLE = 4 / 3 -- a half circle as one curve: its two handles this many radii long
local RING_SEGMENTS = 24
local POP_ACTION = "BrawlWeirdPop"
local C = W.Colors
local ROW: { [string]: any } = W.Row

-- A fighter's Live of row `id` (`was`: what it is with nothing laid over the rows), and how many
-- of them have ended and are resting `rest` seconds where they are (Shared's BRAWL_ROUND_SPEED and
-- client/Trails' GUN_TRAILS: more are in the air, and a ribbon hangs longer), for four fighters.
local function live(id: string, was: number): number
	local row = ROW[id]
	return 4 * (if row and row.Live then row.Live else was)
end
local function ended(id: string, rest: number, was: number): number
	local row = ROW[id]
	if not row or not (W.Slow or W.Quick or Trails.On) then
		return was
	end
	return math.max(was, 4 * math.ceil(rest / (row.Pace or row.Cooldown)) + 8)
end

-- How many of each there can be at once (four fighters firing one of these each fit inside them).
local CAPS: { [string]: number } = {
	ring = live("BrawlRing", 48) + 4, -- (48 a fighter)
	tri = live("BrawlTri", 52) + 4, -- the triangle laser's (52 a fighter)
	-- (12 a fighter; with Shared's BRAWL_CUBES_MINUTE, the whole brawl's ceiling)
	cube = if ROW.BrawlCube and ROW.BrawlCube.MostAll then ROW.BrawlCube.MostAll + 8 else 52,
	-- the swerve gun's rounds in the air (54 a fighter, and those just ended)
	round = live("BrawlSwerve", 54) + ended("BrawlSwerve", 0.95, 34),
	-- the swarm's heads (80 a fighter, and those whose ribbons still hang)
	head = live("BrawlSwarm", 80) + 72,
	rocket = live("BrawlRocket", 24) + 28, -- (24 a fighter, and those whose smoke still hangs)
	orb = live("BrawlPopper", 44) + ended("BrawlPopper", 0.95, 20), -- the popper's (44 a fighter)
	disc = live("BrawlDisc", 20) + 4, -- (20 a fighter)
	line = 48, -- the trail gun's (the server keeps to 48 in all)
	leg = 40, -- a beam's leg: the ricochet laser's, the geyser's bolt
	-- the geyser's rounds (40 a fan, a fan every 0.3 s from each fighter; with Shared's
	-- BRAWL_WEIRD_RATE twice as often, each drawn STREAK_SEEN studs: 360 a fighter)
	streak = if W.Quick then 1480 else 880,
	shard = if W.Quick then 640 else 440, -- a fuse orb's shots (36 an orb)
	fuse = 4 * (if ROW.BrawlFuse then ROW.BrawlFuse.Live else 4), -- (4 a fighter)
	plasma = if Clones.On then 12 else 8, -- the plasma bomb's giant ball (2 a fighter; 3 with a clone ring's clones')
	bomb = 780, -- ...and its small ones (64 a field, 3 fields a fighter)
	charge = if Clones.On then 6 + 4 * Clones.Count else 6, -- a plasma bomb charging at a muzzle (and at a clone's)
	ball = 120, -- a burst's shell of light
	light = 14,
}
-- The sounds: Shared.Sounds' key, how many voices take turns, the level, the pitch (low to high),
-- the clip's first seconds only (`cut`), how far it carries.
local VOICES: { [string]: any } = {
	SwerveFire = { sound = "RifleShot", n = 4, volume = 0.12, low = 1.7, high = 1.9, cut = 0.25, far = 220 },
	RicoFire = { sound = "TeslaCrack", n = 4, volume = 0.2, low = 2.4, high = 2.8, far = 240 },
	RicoBounce = { sound = "TeslaCrack", n = 3, volume = 0.14, low = 3.0, high = 3.4, far = 220 },
	OrbFire = { sound = "Swing", n = 4, volume = 0.2, low = 1.6, high = 1.8, far = 180 },
	OrbBurst = { sound = "CareerBlast", n = 5, volume = 0.24, low = 2.3, high = 2.7, far = 320 },
	DiscFire = { sound = "Swing", n = 3, volume = 0.32, low = 0.45, high = 0.52, far = 240 },
	DiscHit = { sound = "TeslaCrack", n = 3, volume = 0.3, low = 1.2, high = 1.4, far = 260 },
	LineFire = { sound = "Swing", n = 3, volume = 0.22, low = 2.1, high = 2.4, far = 200 },
	LineBurn = { sound = "TeslaCrack", n = 2, volume = 0.14, low = 2.6, high = 3.0, far = 160 },
	GeyserFire = { sound = "PistolShot", n = 3, volume = 0.22, low = 1.25, high = 1.4, cut = 1.2, far = 260 },
	GeyserBurst = { sound = "TeslaCrack", n = 3, volume = 0.28, low = 0.9, high = 1.1, far = 280 },
	SwarmFire = { sound = "TeslaCrack", n = 3, volume = 0.28, low = 0.7, high = 0.8, far = 260 },
	SwarmOut = { sound = "Swing", n = 3, volume = 0.24, low = 0.8, high = 0.9, far = 220 },
	FuseFire = { sound = "PistolShot", n = 2, volume = 0.24, low = 0.42, high = 0.48, cut = 2.0, far = 280 },
	FuseTick = { sound = "Click", n = 4, volume = 0.16, low = 1, high = 1, far = 220 },
	FuseBlow = { sound = "CareerBlast", n = 3, volume = 0.4, low = 0.75, high = 0.9, far = 520 },
	RingFire = { sound = "TeslaCrack", n = 4, volume = 0.15, low = 1.45, high = 1.7, far = 240 },
	RingHit = { sound = "TeslaCrack", n = 3, volume = 0.26, low = 0.95, high = 1.1, far = 260 },
	TriFire = { sound = "TeslaCrack", n = 4, volume = 0.13, low = 2.0, high = 2.3, far = 240 },
	TriHit = { sound = "TeslaCrack", n = 3, volume = 0.24, low = 1.5, high = 1.7, far = 260 },
	CubeFire = { sound = "Swing", n = 3, volume = 0.26, low = 0.7, high = 0.8, far = 200 },
	CubeSet = { sound = "Click", n = 4, volume = 0.22, low = 0.7, high = 0.8, far = 180 },
	CubeOn = { sound = "TeslaCrack", n = 4, volume = 0.3, low = 0.55, high = 0.65, far = 320 },
	CubeZap = { sound = "TeslaCrack", n = 3, volume = 0.2, low = 1.9, high = 2.2, far = 220 },
	CubeEnd = { sound = "CareerBlast", n = 3, volume = 0.16, low = 2.8, high = 3.2, far = 220 },
	RocketFire = { sound = "FlameLoop", n = 4, volume = 0.3, low = 1.3, high = 1.5, cut = 0.6, far = 260 },
	RocketOut = { sound = "Swing", n = 3, volume = 0.24, low = 0.55, high = 0.65, far = 220 },
	RocketBlast = { sound = "CareerBlast", n = 5, volume = 0.3, low = 1.25, high = 1.5, far = 420 },
	PlasmaFire = { sound = "PistolShot", n = 2, volume = 0.32, low = 0.32, high = 0.38, cut = 2.2, far = 420 },
	PlasmaOut = { sound = "Swing", n = 2, volume = 0.4, low = 0.3, high = 0.36, far = 320 },
	PlasmaTick = { sound = "TeslaCrack", n = 3, volume = 0.24, low = 1, high = 1, far = 420 },
	PlasmaBlow = { sound = "CareerBlast", n = 3, volume = 0.55, low = 0.5, high = 0.6, far = 1400 },
	PlasmaPop = { sound = "CareerBlast", n = 6, volume = 0.2, low = 1.7, high = 2.3, far = 460 },
	PlasmaLost = { sound = "Click", n = 2, volume = 0.22, low = 0.5, high = 0.6, far = 140 },
}
-- A muzzle's flash by gun: its colour, how many sparks, the light's reach and level and how long,
-- and what's heard.
local SHOTS: { [string]: any } = {
	BrawlSwerve = { C.Swerve, 5, 10, 2.5, 0.05, { "SwerveFire" } },
	BrawlRicochet = { C.Ricochet, 6, 12, 3, 0.06, { "RicoFire" } },
	BrawlPopper = { C.Popper, 6, 12, 3, 0.06, { "OrbFire" } },
	BrawlDisc = { C.Disc, 10, 18, 4, 0.1, { "DiscFire" } },
	BrawlTrail = { C.Trail, 7, 12, 3, 0.08, { "LineFire" } },
	BrawlGeyser = { C.Geyser, 8, 14, 3.5, 0.08, { "GeyserFire" } },
	BrawlSwarm = { C.Swarm, 10, 18, 4, 0.12, { "SwarmFire", "SwarmOut" } },
	BrawlFuse = { C.Fuse, 10, 18, 4, 0.12, { "FuseFire" } },
	BrawlRing = { C.Ring, 6, 12, 3, 0.06, { "RingFire" } },
	BrawlCube = { C.Cube, 8, 14, 3.5, 0.08, { "CubeFire" } },
	BrawlTri = { C.Tri, 6, 12, 3, 0.06, { "TriFire" } },
	BrawlRocket = { C.Rocket, 9, 16, 4, 0.1, { "RocketFire", "RocketOut" } },
	BrawlPlasma = { C.PlasmaCore, 14, 26, 6, 0.2, { "PlasmaFire", "PlasmaOut" } },
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
local controls: any = nil -- (client Controls, from the night's ctx: is a panel up, is the pointer free)
-- Everything that's been made, while there's anything: the folder, the host part, the pools and
-- what's in use. nil between brawls.
local fx: any = nil
local conn: RunService.RBXScriptConnection? = nil
local popBound = false
local lattices: { [string]: { Vector3 } } = {}
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- client/Avatar's cinematic view (client/CineView, 2026-12-17): the frame is drawn from a lens far
-- off to one side, so nothing of yours is by your eye and your own flash and charge are drawn
-- whole, as anybody's. False with its switch off.
local avatar: any = nil
local hotbar: any = nil -- (UI/Hotbar, from the night's ctx: is the use button down. Shared's CHARGE_BY_BUTTON)
local function farView(): boolean
	return avatar ~= nil and avatar.isCinematic ~= nil and avatar.isCinematic() == true
end

-- What things are made of ------------------------------------------------------------------------

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CFrame = AWAY
	return p
end

-- A particle emitter that only ever bursts (Rate 0) unless told otherwise.
local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightEmission = 1
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function pin(s: any, name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = s.host
	return a
end

-- A ribbon behind a part, between two marks `half` either side of its middle along `axis`. With
-- `flat`, a ribbon lying as those two marks do (seen from its side, not turned to the camera).
local function trail(
	part: BasePart,
	axis: Vector3,
	half: number,
	life: number,
	color: ColorSequence,
	flat: boolean?
): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = axis * half
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = axis * -half
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = life
	t.Color = color
	t.Transparency = fade(0.1, 1)
	t.WidthScale = fade(1, 0.25)
	t.LightEmission = 0.8
	t.LightInfluence = 0
	t.FaceCamera = not flat
	t.MinLength = 0.2
	t.Enabled = false
	t.Parent = part
	return t
end

-- How much of a wide band of colour is added to what's behind it (the rest is laid over it): the
-- coloured part of a line, a ring, a triangle or a cube's beam. Low, so that each keeps its own
-- colour against a bright sky and where many cross: at 1 a noon sky turned every one of them
-- white, and four dozen cubes' beams turned the whole picture white (seen 2026-12-17). Their pale
-- middles stay at CORE_EMIT.
local GLOW_EMIT = 0.3
local CORE_EMIT = 0.9

-- A band of light between two marks: a beam's leg, a line that hangs.
local function band(
	s: any,
	a0: Attachment,
	a1: Attachment,
	color: Color3,
	width: number,
	see: number,
	emit: number
): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Color = ColorSequence.new(color)
	b.Width0 = width
	b.Width1 = width
	b.Transparency = NumberSequence.new(see)
	b.LightEmission = emit
	b.LightInfluence = 0
	-- (A coloured band no brighter than its colour: at 2 the trail's purple came out pink.)
	b.Brightness = if emit < 0.5 then 1.15 else 2
	b.FaceCamera = true
	b.Segments = 1
	b.Enabled = false
	b.Parent = s.host
	return b
end

local FLASH_MINE, FLASH_THEIRS = fade(0.42, 0), fade(1.5, 0) -- (a muzzle's flash: yours, anybody else's)

-- client/Trails' GUN_TRAILS. FAR_LIFE: how long a round's ribbon hangs behind it (and how long
-- one that has ended rests where it is before it's pooled again, for its ribbon to fade there).
-- `farTrail`: a ribbon behind a streak's part (a geyser's round, a fuse orb's shot), made the
-- first time that part flies with one. One in GEYSER_RIBBONS of a fan's rounds has one (three of
-- a fan's forty with Shared's BRAWL_WEIRD_RATE, eight without: twice the fans, so four geysers at
-- once keep under half of client/Trails' ribbons), one in SHARD_RIBBONS of an orb's shots, and
-- every RING_RIBBONS-th ring or triangle.
local FAR_LIFE = 0.9
local GEYSER_RIBBONS = if W.Quick then 14 else 5
local SHARD_RIBBONS = 4
local RING_RIBBONS = 2
local farOf: { [BasePart]: any } = {}
local function farTrail(part: BasePart, color: Color3, wide: number, life: number)
	if not Trails.On then
		return
	end
	local h = farOf[part]
	if not h then
		h = Trails.behind(part, color, wide, life)
		farOf[part] = h
	end
	Trails.wake(h)
end

-- The pooled things: made when there's none free, up to CAPS of each.
local MAKE: { [string]: (s: any) -> any } = {}

function MAKE.round(s: any): any
	local p = newPart("Round", Vector3.new(0.9, 0.9, 5), C.Swerve, NEON)
	local t = trail(p, Vector3.yAxis, 1.1, 0.45, ColorSequence.new(C.Swerve))
	t.LightEmission = 0.6
	p.Parent = s.folder
	return {
		part = p,
		trails = { t },
		rest = if Trails.On then FAR_LIFE else 0.45,
		far = Trails.behind(p, C.Swerve, 4, FAR_LIFE),
	}
end

function MAKE.head(s: any): any
	local p = newPart("Head", Vector3.new(1.5, 1.5, 1.5), C.SwarmCore, NEON, BALL)
	local wide = trail(p, Vector3.yAxis, 1.0, 1.3, ColorSequence.new(C.Swarm))
	wide.Transparency = fade(0.3, 1)
	local core = trail(p, Vector3.yAxis, 0.32, 1.3, ColorSequence.new(C.SwarmCore, C.Swarm))
	core.Transparency = fade(0, 1)
	p.Parent = s.folder
	return { part = p, trails = { wide, core }, rest = 1.3 }
end

-- A rocket: its hot body, a tongue of flame, and a wide ribbon of smoke from its tail that
-- spreads as it hangs (laid over what's behind it, not added: smoke, by day and by night).
function MAKE.rocket(s: any): any
	local p = newPart("Rocket", Vector3.new(2, 2, 8), C.Rocket, NEON)
	-- (The flame amber to ember and added to what's behind it, the smoke lit as the place is: a
	-- cream flame and smoke at full white were one white plank across a night sky. Seen by night
	-- and by day, 2026-12-17.)
	local flame = trail(p, Vector3.yAxis, 1.5, 0.2, ColorSequence.new(C.Rocket, Color3.fromRGB(255, 70, 10)))
	flame.LightEmission = 1
	local smoke = trail(p, Vector3.yAxis, 3.4, 1.6, ColorSequence.new(C.RocketSmoke, Color3.fromRGB(150, 152, 160)))
	smoke.LightEmission = 0
	smoke.LightInfluence = 1
	smoke.Transparency = fade(0, 1)
	smoke.WidthScale = fade(1, 3)
	smoke.Texture = SMOKE -- (puffs along it: smoke, not a band of light)
	smoke.TextureMode = Enum.TextureMode.Wrap
	smoke.TextureLength = 18
	for _, t in { flame, smoke } do
		-- (from its tail, not its middle)
		local a0, a1 = t.Attachment0 :: Attachment, t.Attachment1 :: Attachment
		a0.Position += Vector3.new(0, 0, 4)
		a1.Position += Vector3.new(0, 0, 4)
	end
	p.Parent = s.folder
	return { part = p, trails = { flame, smoke }, rest = 1.6 }
end

function MAKE.orb(s: any): any
	local p = newPart("Orb", Vector3.new(2.6, 2.6, 2.6), C.Popper, NEON, BALL)
	local t = trail(p, Vector3.yAxis, 1.1, 0.3, ColorSequence.new(C.Popper))
	t.LightEmission = 0.6
	local wake = emitter(p, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.Popper),
		Size = fade(0.9, 0),
		Lifetime = NumberRange.new(0.3, 0.55),
		Speed = NumberRange.new(0, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 18,
		Enabled = false,
	})
	p.Parent = s.folder
	return {
		part = p,
		trails = { t },
		wake = wake,
		rest = if Trails.On then FAR_LIFE else 0.28,
		far = Trails.behind(p, C.Popper, 4, FAR_LIFE),
	}
end

-- A disc: its face (a flat cylinder, its axis up with Shared's DISC_FLAT and down its way
-- without), a white middle, a pale rim under it (behind it), two bars that turn in it, and a
-- ribbon behind (two, crossed, when it's face on: flat, the one along its way has no width).
function MAKE.disc(s: any): any
	local wide: number = (ROW.BrawlDisc and ROW.BrawlDisc.Radius or 8) * 2
	local face = newPart("Disc", Vector3.new(0.4, wide, wide), C.Disc, NEON, CYL)
	face.Transparency = 0.4
	local core = newPart("DiscCore", Vector3.new(0.6, wide * 0.36, wide * 0.36), C.DiscCore, NEON, CYL)
	local rim = newPart("DiscRim", Vector3.new(0.2, wide * 1.12, wide * 1.12), C.Disc, NEON, CYL)
	rim.Transparency = 0.8
	local bars = {
		newPart("DiscBar", Vector3.new(wide * 0.98, 0.5, 0.7), C.DiscCore, NEON),
		newPart("DiscBar", Vector3.new(wide * 0.98, 0.5, 0.7), C.DiscCore, NEON),
	}
	local color = ColorSequence.new(C.DiscCore, C.Disc)
	local trails = {
		trail(face, Vector3.yAxis, wide * 0.5, 0.45, color, true),
		trail(face, Vector3.zAxis, wide * 0.5, 0.45, color, true),
	}
	for _, t in trails do
		t.Transparency = fade(0.45, 1)
		t.WidthScale = fade(1, 0.6)
	end
	for _, p in { face, core, rim, bars[1], bars[2] } do
		p.Parent = s.folder
	end
	return { face = face, core = core, rim = rim, bars = bars, trails = trails }
end

-- A line that hangs: a bright core, a wide glow, and sparks running down it.
function MAKE.line(s: any): any
	local a0, a1 = pin(s, "Line"), pin(s, "Line")
	local core = band(s, a0, a1, C.TrailCore, 0.8, 0, CORE_EMIT)
	local glow = band(s, a0, a1, C.Trail, 3.6, 0.45, GLOW_EMIT)
	local run = band(s, a0, a1, C.Trail, 5.2, 0.2, GLOW_EMIT)
	run.Texture = SPARKLE
	run.TextureMode = Enum.TextureMode.Wrap
	run.TextureLength = 16
	run.TextureSpeed = 0.7
	return { a0 = a0, a1 = a1, beams = { core, glow, run }, see = { 0, 0.45, 0.2 } }
end

-- A beam's leg: a white-hot core in a wide glow.
function MAKE.leg(s: any): any
	local a0, a1 = pin(s, "Leg"), pin(s, "Leg")
	return {
		a0 = a0,
		a1 = a1,
		core = band(s, a0, a1, C.RicochetCore, 1.1, 0, CORE_EMIT),
		glow = band(s, a0, a1, C.Ricochet, 3.6, 0.4, GLOW_EMIT),
	}
end

function MAKE.streak(s: any): any
	local p = newPart("Streak", Vector3.new(0.75, 0.75, STREAK_LONG), C.Geyser, NEON)
	p.Parent = s.folder
	return p
end

function MAKE.shard(s: any): any
	local p = newPart("Shard", Vector3.new(1.3, 1.3, SHARD_LONG), C.FuseHot, NEON)
	local t = trail(p, Vector3.yAxis, 1.0, 0.32, ColorSequence.new(C.FuseHot, C.FuseDeep))
	p.Parent = s.folder
	return { part = p, trail = t }
end

-- The fuse orb: a white-hot middle, a pale shell round it, a shimmer round that, a light, motes.
function MAKE.fuse(s: any): any
	local core = newPart("FuseCore", Vector3.one, C.FuseHot, NEON, BALL)
	local shell = newPart("FuseShell", Vector3.one, C.FuseDeep, NEON, BALL)
	shell.Transparency = 0.55
	local halo = newPart("FuseHalo", Vector3.one, C.Fuse, Enum.Material.ForceField, BALL)
	local light = Instance.new("PointLight")
	light.Color = C.Fuse
	light.Shadows = false
	light.Enabled = false
	light.Parent = core
	local motes = emitter(core, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.FuseHot, C.FuseDeep),
		Size = fade(1.8, 0),
		Lifetime = NumberRange.new(0.4, 0.8),
		Speed = NumberRange.new(10, 24),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 26,
		Enabled = false,
	})
	for _, p in { core, shell, halo } do
		p.Parent = s.folder
	end
	return { core = core, shell = shell, halo = halo, light = light, motes = motes }
end

-- The plasma bomb's giant ball: the fuse orb's parts in plasma's colours, with more coming off it.
function MAKE.plasma(s: any): any
	local core = newPart("PlasmaCore", Vector3.one, C.PlasmaHot, NEON, BALL)
	local shell = newPart("PlasmaShell", Vector3.one, C.Plasma, NEON, BALL)
	shell.Transparency = 0.5
	local halo = newPart("PlasmaHalo", Vector3.one, C.PlasmaCore, Enum.Material.ForceField, BALL)
	local light = Instance.new("PointLight")
	light.Color = C.Plasma
	light.Shadows = false
	light.Enabled = false
	light.Parent = core
	local motes = emitter(core, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.PlasmaCore, C.Plasma),
		Size = fade(3.4, 0),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(18, 44),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 44,
		Enabled = false,
	})
	for _, p in { core, shell, halo } do
		p.Parent = s.folder
	end
	return { core = core, shell = shell, halo = halo, light = light, motes = motes }
end

-- One of its small bombs: a hot pink ball in a shimmer of indigo, a ribbon behind it while it's
-- thrown.
function MAKE.bomb(s: any): any
	local row = ROW.BrawlPlasma
	local wide: number = if row then row.BombSize else 7
	local p = newPart("PlasmaBomb", Vector3.one * wide, C.PlasmaCore, NEON, BALL)
	local t = trail(p, Vector3.yAxis, wide * 0.4, 0.35, ColorSequence.new(C.PlasmaCore, C.Plasma))
	local glow = emitter(p, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.Plasma, C.PlasmaCore),
		Size = fade(wide * 2.2, 0),
		Lifetime = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(0, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		LightEmission = 0.7,
		LockedToPart = true,
		Rate = 5,
		Enabled = false,
	})
	p.Parent = s.folder
	return { part = p, trail = t, glow = glow }
end

-- A plasma bomb charging at a muzzle: a ball that grows, sparks drawn into it from all round (an
-- unseen shell they start on), a light, and the hum (the Tesla gun's coil, climbing).
local PULL = fade(1.3, 0.3) -- (the sparks' size; your own charge's, by your eye)
local PULL_MINE = fade(0.3, 0.08)
function MAKE.charge(s: any): any
	local core = newPart("Charge", Vector3.one, C.PlasmaCore, NEON, BALL)
	local shell = newPart("ChargeShell", Vector3.one * 10, C.Plasma, NEON, BALL)
	shell.Transparency = 1
	local pull = emitter(shell, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.Plasma, C.PlasmaCore),
		Size = PULL,
		Lifetime = NumberRange.new(0.36, 0.4),
		Speed = NumberRange.new(12, 12),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		LockedToPart = true,
		Enabled = false,
	})
	local light = Instance.new("PointLight")
	light.Color = C.Plasma
	light.Shadows = false
	light.Enabled = false
	light.Parent = core
	local hum = Instance.new("Sound")
	hum.Name = "ChargeHum"
	hum.SoundId = if typeof(Sounds.TeslaHum) == "string" then Sounds.TeslaHum else ""
	hum.Looped = true
	hum.Volume = 0.1
	hum.RollOffMode = Enum.RollOffMode.InverseTapered
	hum.RollOffMinDistance = 12
	hum.RollOffMaxDistance = 300
	hum.Parent = core
	core.Parent = s.folder
	shell.Parent = s.folder
	return { core = core, shell = shell, pull = pull, light = light, hum = hum }
end

-- A ring: a hub (its face square to its way) with a mark either side of it, and between the two
-- marks a half circle over and a half circle under, twice: a white-hot core in a thick tube. Its
-- size is set by `ringShape`.
function MAKE.ring(s: any): any
	local hub = newPart("Ring", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
	hub.Transparency = 1
	local turned = CFrame.Angles(0, 0, math.pi / 2) -- (a mark's own X up the hub's Y: the way a curve leaves it)
	local a0 = Instance.new("Attachment")
	a0.CFrame = CFrame.new(1, 0, 0) * turned
	a0.Parent = hub
	local a1 = Instance.new("Attachment")
	a1.CFrame = CFrame.new(-1, 0, 0) * turned
	a1.Parent = hub
	local tube: number = if ROW.BrawlRing then ROW.BrawlRing.Tube else 5
	local function half(color: Color3, width: number, see: number, emit: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(color)
		b.Width0 = width
		b.Width1 = width
		b.Transparency = NumberSequence.new(see)
		b.LightEmission = emit
		b.LightInfluence = 0
		b.Brightness = 1.4
		b.FaceCamera = true
		b.Segments = RING_SEGMENTS
		b.Enabled = false
		b.Parent = hub
		return b
	end
	local item = {
		hub = hub,
		a0 = a0,
		a1 = a1,
		over = { half(C.Ring, tube, 0, GLOW_EMIT), half(C.RingCore, tube * 0.24, 0.2, CORE_EMIT) },
		under = { half(C.Ring, tube, 0, GLOW_EMIT), half(C.RingCore, tube * 0.24, 0.2, CORE_EMIT) },
		far = Trails.behind(hub, C.Ring, 3, FAR_LIFE), -- (behind its middle: the line it flew)
	}
	hub.Parent = s.folder
	return item
end

-- A triangle: a hub (its face square to its way, turned as that triangle is) with a mark at each
-- corner and a bar between each two, twice: a pale core in a thick bar. Its size is set by
-- `triShape`.
function MAKE.tri(s: any): any
	local hub = newPart("Tri", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
	hub.Transparency = 1
	local marks: { Attachment } = {}
	for i = 1, 3 do
		local a = Instance.new("Attachment")
		a.Position = W.TriCorners[i]
		a.Parent = hub
		marks[i] = a
	end
	local function bar(i: number, color: Color3, see: number, bright: number, emit: number): Beam
		local b = Instance.new("Beam")
		b.Attachment0 = marks[i]
		b.Attachment1 = marks[i % 3 + 1]
		b.Color = ColorSequence.new(color)
		b.Transparency = NumberSequence.new(see)
		b.LightEmission = emit
		b.LightInfluence = 0
		b.Brightness = bright
		b.FaceCamera = true
		b.Segments = 1
		b.Enabled = false
		b.Parent = hub
		return b
	end
	local glows: { Beam } = {}
	local cores: { Beam } = {}
	for i = 1, 3 do
		glows[i] = bar(i, C.Tri, 0, 1.1, GLOW_EMIT)
		cores[i] = bar(i, C.TriCore, 0.3, 1.2, CORE_EMIT)
	end
	hub.Parent = s.folder
	return {
		hub = hub,
		marks = marks,
		glows = glows,
		cores = cores,
		wide = 0,
		far = Trails.behind(hub, C.Tri, 3, FAR_LIFE), -- (behind its middle: the line it flew)
	}
end

-- A cube: its shell and its white middle, a beam (a core in a glow) from its middle out of each
-- face to that beam's end, a fan of light behind each of the four that swing fastest, a light.
-- How it shows is `cubeLook`'s.
function MAKE.cube(s: any): any
	local row = ROW.BrawlCube
	local side: number = if row then row.Size else 4.5
	local reach: number = if row then row.Reach else 180
	local shell = newPart("Cube", Vector3.one * side, C.Cube, NEON)
	local core = newPart("CubeCore", Vector3.one * (side * 0.5), C.CubeCore, NEON)
	local centre = Instance.new("Attachment")
	centre.Parent = shell
	local light = Instance.new("PointLight")
	light.Color = C.Cube
	light.Brightness = 3
	light.Range = 30
	light.Shadows = false
	light.Enabled = false
	light.Parent = shell
	local cores: { Beam } = {}
	local glows: { Beam } = {}
	local fans: { Trail } = {}
	for i, axis in AXES do
		local tip = Instance.new("Attachment")
		tip.Position = axis * reach
		tip.Parent = shell
		local function beam(color: Color3, emit: number): Beam
			local b = Instance.new("Beam")
			b.Attachment0 = centre
			b.Attachment1 = tip
			b.Color = ColorSequence.new(color)
			b.LightEmission = emit
			b.LightInfluence = 0
			b.FaceCamera = true
			b.Segments = 1
			b.Enabled = false
			b.Parent = shell
			return b
		end
		cores[i] = beam(C.CubeBeam, 0.6)
		glows[i] = beam(C.Cube, GLOW_EMIT)
		if axis.Y == 0 then
			local t = Instance.new("Trail")
			t.Attachment0 = centre
			t.Attachment1 = tip
			t.Lifetime = 0.08
			t.Color = ColorSequence.new(C.Cube)
			t.Transparency = fade(0.88, 1)
			t.LightEmission = GLOW_EMIT
			t.LightInfluence = 0
			t.FaceCamera = false
			t.Enabled = false
			t.Parent = shell
			table.insert(fans, t)
		end
	end
	shell.Parent = s.folder
	core.Parent = s.folder
	return {
		shell = shell,
		core = core,
		light = light,
		cores = cores,
		glows = glows,
		fans = fans,
		look = "off",
		near = 1,
	}
end

function MAKE.ball(s: any): any
	local p = newPart("Burst", Vector3.one, C.Popper, NEON, BALL)
	p.Parent = s.folder
	return p
end

function MAKE.light(s: any): any
	local a = pin(s, "Flash")
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Enabled = false
	light.Parent = a
	return { att = a, light = light }
end

-- What only ever bursts where it's put: a few of each, used in turn.
local RIGS: { [string]: { n: number, make: (s: any) -> any } } = {
	Muzzle = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "Muzzle")
			return {
				att = a,
				flash = emitter(a, {
					Texture = SPARKLE,
					Size = fade(1.5, 0),
					Lifetime = NumberRange.new(0.04, 0.1),
					Speed = NumberRange.new(8, 22),
					SpreadAngle = Vector2.new(24, 24),
				}),
			}
		end,
	},
	Spark = {
		n = 14,
		make = function(s: any): any
			local a = pin(s, "Spark")
			return {
				att = a,
				sparks = emitter(a, {
					Texture = SPARKLE,
					Size = fade(0.7, 0),
					Lifetime = NumberRange.new(0.14, 0.34),
					Speed = NumberRange.new(10, 26),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 4,
				}),
			}
		end,
	},
	-- (Something bursting: a ring of sparks thrown out and a white middle.)
	Burst = {
		n = 12,
		make = function(s: any): any
			local a = pin(s, "Burst")
			return {
				att = a,
				ring = emitter(a, {
					Texture = SPARKLE,
					Size = fade(1.1, 0),
					Lifetime = NumberRange.new(0.3, 0.6),
					Speed = NumberRange.new(18, 40),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 3,
				}),
				core = emitter(a, {
					Texture = SPARKLE,
					Size = fade(6, 0),
					Lifetime = NumberRange.new(0.1, 0.2),
					Speed = NumberRange.new(0, 2),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
				}),
			}
		end,
	},
	-- (The fuse orb going up: more of it, further, and what's left hanging a moment.)
	Blast = {
		n = 3,
		make = function(s: any): any
			local a = pin(s, "Blast")
			return {
				att = a,
				ring = emitter(a, {
					Texture = SPARKLE,
					Color = ColorSequence.new(C.FuseHot, C.FuseDeep),
					Size = fade(2.4, 0),
					Lifetime = NumberRange.new(0.5, 1.1),
					Speed = NumberRange.new(40, 110),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 2.5,
				}),
				core = emitter(a, {
					Texture = SPARKLE,
					Color = ColorSequence.new(C.FuseHot),
					Size = fade(22, 0),
					Lifetime = NumberRange.new(0.14, 0.26),
					Speed = NumberRange.new(0, 3),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
				}),
			}
		end,
	},
}

-- State ------------------------------------------------------------------------------------------

local function state(): any
	if fx then
		return fx
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace
	-- (Everything that isn't a part of its own hangs off this one: marks set by WorldPosition.)
	local host = newPart("Host", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
	host.Transparency = 1
	host.CFrame = CFrame.identity
	host.Parent = folder
	fx = {
		folder = folder,
		host = host,
		pools = {},
		rigs = {},
		voices = {},
		homers = {}, -- the server's id → a round or a head in the air
		orbs = {},
		discs = {},
		lines = {},
		fuses = {},
		rings = {},
		cubes = {},
		fields = {}, -- the plasma bombs' small ones, by their giant ball's id
		charges = {}, -- plasma bombs charging, by the server's id
		mine = nil, -- (your own charge's id)
		readyAt = nil, -- (the shared clock's time your next charge can begin)
		waitFor = 1,
		lostAt = nil,
		meter = nil, -- (the bar on your screen)
		cubeLights = 0,
		frame = 0,
		streaks = {},
		legs = {},
		balls = {},
		lights = {},
		resting = {}, -- what has ended and waits for its ribbon to fade before it's used again
	}
	return fx
end

-- Everything gone: the brawl's over (or the server dropped what was out).
local function shut()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
		if s.meter then
			s.meter.gui:Destroy()
		end
	end
	table.clear(farOf)
end

local function take(s: any, name: string): any?
	local pool = s.pools[name]
	if not pool then
		pool = { free = {}, made = 0 }
		s.pools[name] = pool
	end
	local n = #pool.free
	if n > 0 then
		local x = pool.free[n]
		pool.free[n] = nil
		return x
	end
	if pool.made >= CAPS[name] then
		return nil
	end
	pool.made += 1
	return MAKE[name](s)
end

local function give(s: any, name: string, x: any)
	table.insert(s.pools[name].free, x)
end

local function rig(s: any, name: string): any
	local r = s.rigs[name]
	if not r then
		r = { list = {}, at = 0 }
		s.rigs[name] = r
	end
	local def = RIGS[name]
	r.at = r.at % def.n + 1
	local x = r.list[r.at]
	if not x then
		x = def.make(s)
		r.list[r.at] = x
	end
	return x
end

-- A frame facing down `dir`, at the origin (add a point to put it there).
local function facing(dir: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, dir, if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
end

local function lattice(kind: string, n: number, half: number?): { Vector3 }
	local key = kind .. n .. ":" .. (half or 0)
	local list = lattices[key]
	if not list then
		list = if kind == "cone" then W.cone(n, half or 30) else W.sphere(n)
		lattices[key] = list
	end
	return list
end

-- Where a shot of `shooter`'s gun `id` leaves from on this screen: that gun's muzzle as it's held
-- here and now; where the server had it (`from`) for a shooter with no body here, or one whose
-- body is nowhere near that.
local function leaves(shooter: any, id: string, from: Vector3): Vector3
	if typeof(shooter) == "Instance" and shooter:IsA("Player") then
		local at = Gun.muzzleOf(shooter, id)
		if at and (at - from).Magnitude <= OFF_MOST then
			return at
		end
	end
	return from
end

-- How far off its true place thing `k` is still drawn, `now`: all of `k.off` as it leaves the
-- muzzle, none OFF_TIME later.
local function offset(k: any, now: number): Vector3
	local off: Vector3? = k.off
	if not off then
		return Vector3.zero
	end
	local a = (now - k.t0) / OFF_TIME
	if a >= 1 then
		k.off = nil
		return Vector3.zero
	end
	return off * ((1 - a) * (1 - a))
end

-- Effects ----------------------------------------------------------------------------------------

local step: (dt: number) -> ()

local function wake()
	if not conn then
		conn = RunService.RenderStepped:Connect(function(dt)
			step(dt)
		end)
	end
end

local function sound(s: any, name: string, at: Vector3, pitch: number?)
	local loud = Clones.loud() -- (a clone ring's clone's shot: quieter, or of a fast gun nothing)
	if loud <= 0 then
		return
	end
	local def = VOICES[name]
	local v = s.voices[name]
	if not v then
		v = { list = {}, at = 0 }
		s.voices[name] = v
	end
	v.at = v.at % def.n + 1
	local voice = v.list[v.at]
	if not voice then
		local id = Sounds[def.sound]
		if typeof(id) ~= "string" or id == "" then
			return
		end
		local a = pin(s, name)
		local snd = Instance.new("Sound")
		snd.Name = name
		snd.SoundId = id
		snd.Volume = def.volume
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 14
		snd.RollOffMaxDistance = def.far
		if def.cut then
			snd.PlaybackRegionsEnabled = true
			snd.PlaybackRegion = NumberRange.new(0, def.cut)
		end
		snd.Parent = a
		voice = { att = a, sound = snd }
		v.list[v.at] = voice
	end
	voice.att.WorldPosition = at
	voice.sound.Volume = def.volume * loud
	voice.sound.PlaybackSpeed = pitch or rng:NextNumber(def.low, def.high)
	voice.sound:Play()
end

local function spark(s: any, at: Vector3, color: Color3, n: number)
	local r = rig(s, "Spark")
	r.att.WorldPosition = at
	r.sparks.Color = ColorSequence.new(color)
	r.sparks:Emit(n)
end

local function flash(s: any, at: Vector3, color: Color3, range: number, bright: number, life: number)
	local l = take(s, "light")
	if not l then
		return
	end
	l.att.WorldPosition = at
	l.light.Color = color
	l.light.Range = range
	l.light.Brightness = bright
	l.light.Enabled = true
	table.insert(s.lights, { rig = l, t0 = os.clock(), life = life, bright = bright })
	wake()
end

-- A ball of light out from `at`: `r0` studs to `r1` over `life`, fading as it goes from `see`
-- (0: solid; 0.35 unless told).
local function ball(s: any, at: Vector3, color: Color3, r0: number, r1: number, life: number, see: number?)
	local p = take(s, "ball")
	if not p then
		return
	end
	local from = see or 0.35
	p.Color = color
	p.Size = Vector3.one * (r0 * 2)
	p.Transparency = from
	p.CFrame = CFrame.new(at)
	table.insert(s.balls, { part = p, t0 = os.clock(), life = life, r0 = r0, r1 = r1, see = from })
	wake()
end

-- Something bursting at `at`: sparks thrown out, a white middle, a shell of light to `reach`.
local function burst(s: any, at: Vector3, color: Color3, core: Color3, reach: number, n: number)
	local r = rig(s, "Burst")
	r.att.WorldPosition = at
	r.ring.Color = ColorSequence.new(core, color)
	r.core.Color = ColorSequence.new(core)
	r.ring:Emit(n)
	r.core:Emit(2)
	ball(s, at, color, reach * 0.25, reach, 0.28)
	flash(s, at, color, math.min(reach * 2.2, 60), 5, 0.2)
end

-- A beam's leg from `a` to `b`, gone in `life`.
local function leg(s: any, a: Vector3, b: Vector3, core: Color3, glow: Color3, wide: number, life: number)
	local l = take(s, "leg")
	if not l then
		return
	end
	l.a0.WorldPosition = a
	l.a1.WorldPosition = b
	l.core.Color = ColorSequence.new(core)
	l.glow.Color = ColorSequence.new(glow)
	l.core.Width0, l.core.Width1 = wide * 0.3, wide * 0.3
	l.glow.Width0, l.glow.Width1 = wide, wide
	l.core.Transparency = NumberSequence.new(0)
	l.glow.Transparency = NumberSequence.new(0.4)
	l.core.Enabled = true
	l.glow.Enabled = true
	table.insert(s.legs, { leg = l, t0 = os.clock(), life = life })
	wake()
end

-- A streak from `from` down `dir` for `len` studs at `speed`: one of `pool`'s (`tail` studs
-- long), parked again when its head gets there. `land(s, at)`: what it does where it ends.
local function streak(
	s: any,
	pool: string,
	from: Vector3,
	dir: Vector3,
	len: number,
	speed: number,
	tail: number,
	land: ((s: any, at: Vector3) -> ())?,
	far: Color3?
): boolean
	local item = take(s, pool)
	if not item then
		return false
	end
	local part: BasePart = if typeof(item) == "Instance" then item else item.part
	local rot = facing(dir)
	if typeof(item) ~= "Instance" then
		part.CFrame = rot + from
		item.trail:Clear()
		item.trail.Enabled = true
	end
	if far then
		-- (client/Trails' GUN_TRAILS: this one with a ribbon behind it.)
		part.CFrame = rot + from
		farTrail(part, far, 3, 0.7)
	end
	table.insert(s.streaks, {
		item = item,
		part = part,
		pool = pool,
		from = from,
		dir = dir,
		rot = rot,
		len = len,
		t0 = os.clock(),
		speed = speed,
		tail = tail,
		land = land,
	})
	return true
end

-- A shot leaving a muzzle at `at` down `dir`: its flash and its sound.
local function shotFx(s: any, id: string, at: Vector3, dir: Vector3, shooter: any)
	local shot = SHOTS[id]
	if not shot then
		return
	end
	for _, name in shot[6] do
		sound(s, name, at)
	end
	local r = rig(s, "Muzzle")
	-- (An attachment's emitter throws along its +Y: turned down the barrel.)
	r.att.WorldCFrame = (facing(dir) + at) * CFrame.Angles(-math.pi / 2, 0, 0)
	r.flash.Color = ColorSequence.new(shot[1])
	-- (Your own is a couple of studs from your eye: small, or it hides who you're aiming at.)
	-- (your clone's is drawn as anyone's, and in the cinematic view so is yours)
	local mine = shooter == player and not Clones.firing(shooter) and not farView()
	r.flash.Size = if mine then FLASH_MINE else FLASH_THEIRS
	r.flash:Emit(if mine then math.min(shot[2], 3) else shot[2])
	flash(s, at, shot[1], shot[3], shot[4], shot[5])
end

-- The server's word that a shot of `id` went, drawn leaving `start`: anybody else's flashes now;
-- so does your own of a gun with a pace of its own, and kicks (the click couldn't tell which of
-- them the server would take).
local function went(s: any, id: string, shooter: any, start: Vector3, dir: Vector3)
	local row = ROW[id]
	if shooter ~= player or Clones.firing(shooter) then -- (your clone's flashes as anyone's does)
		shotFx(s, id, start, dir, shooter)
	elseif row and (row.Pace or row.Charge) then
		shotFx(s, id, start, dir, shooter)
		Gun.kick(row)
	end
end

-- What has ended and has a ribbon: out of sight where it is, its ribbon left to fade, then back
-- to its pool.
local function rest(s: any, pool: string, item: any, at: Vector3?)
	if at then
		item.part.CFrame = CFrame.new(at)
	end
	item.part.Transparency = 1
	for _, t in item.trails do
		t.Enabled = false
	end
	if item.wake then
		item.wake.Enabled = false
	end
	Trails.rest(item.far)
	table.insert(s.resting, { item = item, pool = pool, untilT = os.clock() + item.rest + 0.05 })
	wake()
end

-- ...and one of them going out again.
local function rouse(item: any, at: CFrame)
	item.part.Transparency = 0
	item.part.CFrame = at
	for _, t in item.trails do
		t:Clear()
		t.Enabled = true
	end
	if item.wake then
		item.wake.Enabled = true
	end
	Trails.wake(item.far)
end

local function endHomer(s: any, id: number, at: Vector3?)
	local k = s.homers[id]
	if k then
		s.homers[id] = nil
		rest(s, k.pool, k.item, at)
	end
end

local function endOrb(s: any, id: number)
	local k = s.orbs[id]
	if k then
		s.orbs[id] = nil
		rest(s, "orb", k.item, nil)
	end
end

local function endDisc(s: any, id: number)
	local k = s.discs[id]
	if k then
		s.discs[id] = nil
		local d = k.item
		for _, t in d.trails do
			t.Enabled = false
		end
		for _, p in { d.face, d.core, d.rim, d.bars[1], d.bars[2] } do
			p.CFrame = AWAY
		end
		give(s, "disc", d)
	end
end

local function endLine(s: any, id: number)
	local k = s.lines[id]
	if k then
		s.lines[id] = nil
		for _, b in k.item.beams do
			b.Enabled = false
		end
		give(s, "line", k.item)
	end
end

local function endFuse(s: any, id: number)
	local k = s.fuses[id]
	if k then
		s.fuses[id] = nil
		local f = k.item
		f.light.Enabled = false
		f.motes.Enabled = false
		for _, p in { f.core, f.shell, f.halo } do
			p.CFrame = AWAY
		end
		give(s, k.pool, f)
	end
end

local function endRing(s: any, id: number)
	local k = s.rings[id]
	if k then
		s.rings[id] = nil
		local item = k.item
		if k.tri then
			for i = 1, 3 do
				item.glows[i].Enabled = false
				item.cores[i].Enabled = false
			end
		else
			for i = 1, 2 do
				item.over[i].Enabled = false
				item.under[i].Enabled = false
			end
		end
		Trails.rest(item.far)
		item.hub.CFrame = AWAY
		give(s, if k.tri then "tri" else "ring", item)
	end
end

-- How wide a cube's beams are drawn: in full from CUBE_FULL studs off, and narrower the nearer
-- the eye is to the cube, down to CUBE_LEAST of that beside it. (Measured 2026-12-17 with a
-- fighter's twelve spinning within 30 studs of the eye: the beams at their full width cost 9 ms
-- a frame, nearly all of it filling the screen, and washed the picture out. What a beam hits is
-- the server's sum either way.)
local CUBE_FULL = 70
local CUBE_LEAST = 0.3
local CUBE_LIGHTS = 12 -- cubes lit by a light of their own at once: the rest glow without one

local function cubeNear(pos: Vector3): number
	local camera = workspace.CurrentCamera
	if not camera then
		return 1
	end
	return math.clamp((camera.CFrame.Position - pos).Magnitude / CUBE_FULL, CUBE_LEAST, 1)
end

local function cubeWide(item: any, near: number)
	local on = item.look == "on"
	item.near = near
	for i = 1, 6 do
		local c: Beam, g: Beam = item.cores[i], item.glows[i]
		c.Width0, c.Width1 = (if on then 1.5 else 0.6) * near, (if on then 1 else 0.45) * near
		g.Width0, g.Width1 = (if on then 4.4 else 2) * near, (if on then 3 else 1.4) * near
	end
end

-- How a cube shows. "off": on its way, no beams. "placed": at rest, a thin dim beam out of each
-- face. "on": set off, the beams thick and bright, the fans behind them, the cube and its light up.
local function cubeLook(s: any, item: any, look: string, near: number)
	local lit = look ~= "off"
	local on = look == "on"
	item.look = look
	for i = 1, 6 do
		local c: Beam, g: Beam = item.cores[i], item.glows[i]
		c.Enabled = lit
		g.Enabled = lit
		if lit then
			c.Brightness = if on then 1.25 else 1
			g.Brightness = if on then 1.15 else 1
			c.Transparency = NumberSequence.new(if on then 0 else 0.3)
			g.Transparency = NumberSequence.new(if on then 0.45 else 0.75)
		end
	end
	if lit then
		cubeWide(item, near)
	end
	for _, t in item.fans do
		if not on then
			t:Clear()
		end
		t.Enabled = on
	end
	-- (Its light: while it spins, and only CUBE_LIGHTS of them at once.)
	local light = on and (item.light.Enabled or s.cubeLights < CUBE_LIGHTS)
	if light ~= item.light.Enabled then
		s.cubeLights += if light then 1 else -1
		item.light.Enabled = light
	end
	item.shell.Transparency = if on then 0.05 else 0.35
end

local function endCube(s: any, id: number)
	local k = s.cubes[id]
	if k then
		s.cubes[id] = nil
		cubeLook(s, k.item, "off", 1)
		k.item.shell.CFrame = AWAY
		k.item.core.CFrame = AWAY
		give(s, "cube", k.item)
	end
end

-- Ring `id` as it is `age` seconds after it was fired: its two marks out to the tube's circle
-- (Shared's ringRadius, the sum the server tests), the half circles' handles with them, and the
-- tube brighter the wider it is.
local function ringShape(item: any, row: any, age: number, id: number)
	local r: number = W.ringRadius(row, age, id)
	local handle = r * RING_HANDLE
	item.a0.Position = Vector3.new(r, 0, 0)
	item.a1.Position = Vector3.new(-r, 0, 0)
	local bright = 1.15 + 0.3 * (r - row.Radius) / row.Swing
	for i = 1, 2 do
		local over, under = item.over[i], item.under[i]
		over.CurveSize0, over.CurveSize1 = handle, -handle
		under.CurveSize0, under.CurveSize1 = -handle, handle
	end
	item.over[1].Brightness = bright
	item.under[1].Brightness = bright
end

-- A triangle when it has flown `dist` studs: its three marks out to its corners (Shared's
-- triRadius, the sum the server tests), and its bars as thick as that size makes them.
local function triShape(item: any, row: any, dist: number)
	local r: number = W.triRadius(row, dist)
	for i = 1, 3 do
		item.marks[i].Position = W.TriCorners[i] * r
	end
	local wide: number = W.triBar(row, r)
	if math.abs(wide - item.wide) > 0.15 then
		item.wide = wide
		for i = 1, 3 do
			local g: Beam, c: Beam = item.glows[i], item.cores[i]
			g.Width0, g.Width1 = wide, wide
			c.Width0, c.Width1 = wide * 0.22, wide * 0.22
		end
	end
end

-- The plasma bomb ---------------------------------------------------------------------------------

-- A small bomb going off at `at`: a shell of light out to its blast's reach, sparks, and (`loud`)
-- a flash and its crack.
local function plasmaPop(s: any, row: any, at: Vector3, loud: boolean)
	local r = rig(s, "Burst")
	r.att.WorldPosition = at
	r.ring.Color = ColorSequence.new(C.PlasmaHot, C.PlasmaCore)
	r.core.Color = ColorSequence.new(C.PlasmaHot)
	r.ring:Emit(9)
	r.core:Emit(1)
	ball(s, at, C.Plasma, row.BombRadius * 0.25, row.BombRadius, 0.3, 0.3)
	if loud then
		ball(s, at, C.PlasmaCore, row.BombRadius * 0.1, row.BombRadius * 0.5, 0.22, 0.1)
		flash(s, at, C.PlasmaCore, 50, 5, 0.2)
		sound(s, "PlasmaPop", at)
	end
end

-- Small bomb `i` of field `f` goes off at `at` on the shared clock: seen and heard, gone from
-- its place, and due back when it has formed again.
local function fieldPop(s: any, f: any, i: number, at: number, loud: boolean)
	f.ready[i] = at + f.row.Reform
	table.insert(f.backI, i)
	table.insert(f.backT, f.ready[i])
	local item = f.items[i]
	if item then
		item.part.CFrame = AWAY
		item.glow.Enabled = false
	end
	plasmaPop(s, f.row, f.pos[i], loud)
end

-- Field `id` over. `finale`: every small bomb of it still whole goes off as it ends.
local function endField(s: any, id: number, finale: boolean)
	local f = s.fields[id]
	if not f then
		return
	end
	s.fields[id] = nil
	local now = workspace:GetServerTimeNow()
	local loud = 0
	for i, item in f.items do
		if finale and now >= f.ready[i] then
			loud += 1
			plasmaPop(s, f.row, f.pos[i], loud <= 5)
		end
		item.part.CFrame = AWAY
		item.glow.Enabled = false
		item.trail.Enabled = false
		give(s, "bomb", item)
	end
end

-- (`twin`: that copy of it alone, a clone ring's clone's; without one, the charge and its copies.)
local function endCharge(s: any, id: number, twin: any?): any
	local c = twin or s.charges[id]
	if not c then
		return nil
	end
	if not twin then
		s.charges[id] = nil
		for _, t in c.twins or {} do
			endCharge(s, id, t)
		end
	end
	local item = if twin then twin.rig else c.item
	item.hum:Stop()
	item.pull.Enabled = false
	item.light.Enabled = false
	item.core.CFrame = AWAY
	item.shell.CFrame = AWAY
	give(s, "charge", item)
	if s.mine == id and not twin then
		s.mine = nil
	end
	return c
end

-- A clone ring's clone's copy of a charge (Shared.BrawlClones' `twins`): the ball as anybody
-- else's looks, to be drawn at the clone's gun. It has no hum: its wearer's is the one heard.
local function chargeTwin(s: any): any?
	local item = take(s, "charge")
	if item then
		item.shell.Size = Vector3.one * 10
		item.pull.Speed = NumberRange.new(12)
		item.pull.Size = PULL
		item.core.Transparency = 0
		item.pull.Enabled = true
		item.light.Enabled = true
	end
	return item
end

-- The bar on your own screen (made the first time it's wanted, gone with everything else).
local function meterOf(s: any): any
	if s.meter then
		return s.meter
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = METER
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 4
	local back = Instance.new("Frame")
	back.Name = "Bar"
	back.AnchorPoint = Vector2.new(0.5, 0)
	back.Position = UDim2.new(0.5, 0, 0.5, 58)
	back.Size = UDim2.fromOffset(230, 9)
	back.BackgroundColor3 = Color3.fromRGB(16, 12, 34)
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Color = C.Plasma
	edge.Thickness = 1.5
	edge.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.PlasmaCore
	fill.BorderSizePixel = 0
	fill.Parent = back
	local label = Instance.new("TextLabel")
	label.Name = "Says"
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0.5, 53)
	label.Size = UDim2.fromOffset(320, 18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = C.PlasmaHot
	label.TextStrokeColor3 = Color3.fromRGB(20, 10, 44)
	label.TextStrokeTransparency = 0.35
	label.Text = ""
	label.Parent = gui
	gui.Parent = player:FindFirstChildOfClass("PlayerGui")
	s.meter = { gui = gui, fill = fill, label = label }
	return s.meter
end

-- Your own charge on your screen: filling while you hold it, a word if it's lost, and with the
-- plasma bomb in your hand the wait before the next. True while there is (or will be) anything
-- to show.
local function meterStep(s: any, now: number): boolean
	local serverNow = workspace:GetServerTimeNow()
	local c = s.mine and s.charges[s.mine]
	local text: string? = nil
	local full, color = 0, C.PlasmaCore
	local keep = false
	if c then
		-- (Shared's CHARGE_BY_BUTTON: the button holds the charge, so the server's told when it
		-- comes up, once a charge: once it has stayed up ChargeGrace seconds, Shared's
		-- CHARGE_UP_GRACE. The clicks themselves may come unevenly: a hitch loses nothing.)
		if
			W.ChargeByButton
			and not c.upTold
			and hotbar
			and not hotbar.isHeld()
			and (typeof(hotbar.upFor) ~= "function" or hotbar.upFor() >= W.ChargeGrace)
		then
			c.upTold = true
			Net.Request:FireServer("Drive", { career = W.Request, up = true })
		end
		full = math.clamp((serverNow - c.when) / c.secs, 0, 1)
		text = if full >= 1
			then "PLASMA BOMB  ·  AWAY"
			else string.format("PLASMA BOMB  ·  %.1f s", (1 - full) * c.secs)
	elseif s.lostAt and now - s.lostAt < 0.9 then
		text = "CHARGE LOST"
		color = Color3.fromRGB(150, 150, 170)
	elseif s.readyAt and serverNow < s.readyAt then
		keep = true -- (shown again the moment the gun is back in hand)
		if player:GetAttribute("Equipped") == "BrawlPlasma" then
			full = 1 - (s.readyAt - serverNow) / s.waitFor
			color = C.Plasma
			text = string.format("RECHARGING  ·  %d s", math.ceil(s.readyAt - serverNow))
		end
	else
		s.readyAt = nil
		s.lostAt = nil
	end
	if text then
		local m = meterOf(s)
		m.gui.Enabled = true
		m.fill.Size = UDim2.fromScale(full, 1)
		m.fill.BackgroundColor3 = color
		m.label.Text = text
	elseif s.meter then
		s.meter.gui.Enabled = false
	end
	return text ~= nil or keep
end

-- Every frame, while there's anything -------------------------------------------------------------

function step(dt: number)
	local s = fx
	if not s then
		return
	end
	local now = os.clock()
	local n = 0
	table.clear(movedParts)
	table.clear(movedTo)

	for id, k in s.homers do
		local age = now - k.t0
		if age > k.life + LATE then
			endHomer(s, id, nil)
			continue
		end
		local target: BasePart? = k.target
		if target and target.Parent and now >= k.turnAt then
			local want = target.Position - k.pos
			if want.Magnitude > 0.5 then
				if k.steer then
					k.dir, k.steer = W.steer(k.dir, want.Unit, k.turn * dt, k.steer)
				else
					k.dir = W.turn(k.dir, want.Unit, k.turn * dt)
				end
			end
		end
		if age < k.life then
			k.pos += k.dir * (k.speed * dt)
		end
		n += 1
		movedParts[n] = k.item.part
		movedTo[n] = facing(k.dir) + (k.pos + offset(k, now))
	end

	for id, k in s.orbs do
		local age = now - k.t0
		if age > k.life then
			-- (Never burst: it goes out.)
			spark(s, k.from + k.dir * k.len, C.Popper, 6)
			endOrb(s, id)
			continue
		end
		n += 1
		movedParts[n] = k.item.part
		movedTo[n] = CFrame.new(k.from + k.dir * math.min(age * k.speed, k.len) + offset(k, now))
	end

	for id, k in s.discs do
		local d = (now - k.t0) * k.speed
		if d >= k.len then
			-- (The end of its way. Short of its whole flight: it broke on something.)
			local at = k.from + k.dir * k.len
			if k.len < k.full - 2 then
				burst(s, at, C.Disc, C.DiscCore, k.wide * 0.6, 26)
				sound(s, "DiscHit", at)
			end
			endDisc(s, id)
			continue
		end
		local at = k.from + k.dir * d + offset(k, now)
		local rot = k.rot + at
		local spin = (now - k.t0) * 9
		local item = k.item
		movedParts[n + 1], movedTo[n + 1] = item.face, rot * k.axle
		movedParts[n + 2], movedTo[n + 2] = item.core, rot * k.axle
		movedParts[n + 3], movedTo[n + 3] = item.rim, rot * k.axle * CFrame.new(-0.4, 0, 0)
		-- (The bars turn in the disc's own face: about its way, or flat about its up.)
		local turn = if k.flat then CFrame.Angles(0, spin, 0) else CFrame.Angles(0, 0, spin)
		local quarter = if k.flat then CFrame.Angles(0, math.pi / 2, 0) else CFrame.Angles(0, 0, math.pi / 2)
		movedParts[n + 4], movedTo[n + 4] = item.bars[1], rot * turn
		movedParts[n + 5], movedTo[n + 5] = item.bars[2], rot * turn * quarter
		n += 5
	end

	for id, k in s.fuses do
		local t = now - k.t0
		local row = k.row
		if t > k.fuse + LATE then
			endFuse(s, id)
			continue
		end
		local a = math.clamp(t / k.fuse, 0, 1)
		local at = k.from + k.dir * W.fuseOut(row, t, k.len) + offset(k, now)
		-- (It beats: once a second at first, seven times a second at its end, a tick a beat. The
		-- plasma bomb's giant ball: three to nine.)
		local was = k.phase
		k.phase += dt * (k.beat + 6 * a * a)
		if math.floor(k.phase) > math.floor(was) then
			sound(s, k.tick, at, 1.1 + 1.5 * a)
		end
		local beat = math.sin(k.phase * math.pi * 2)
		local wide = W.fuseSize(row, t, k.fuse)
		local item = k.item
		item.core.Size = Vector3.one * (wide * (0.56 + 0.12 * a) * (1 + 0.1 * beat))
		item.shell.Size = Vector3.one * (wide * (1 + 0.03 * beat))
		item.halo.Size = Vector3.one * (wide * (1.14 + 0.06 * beat))
		item.shell.Color = k.deep:Lerp(k.hot, a * a)
		item.shell.Transparency = 0.6 - 0.3 * a - 0.1 * beat
		item.light.Brightness = 2 + 5 * a + 1.5 * beat
		item.light.Range = math.min(60, wide * 2.4)
		local cf = CFrame.new(at)
		movedParts[n + 1], movedTo[n + 1] = item.core, cf
		movedParts[n + 2], movedTo[n + 2] = item.shell, cf
		movedParts[n + 3], movedTo[n + 3] = item.halo, cf
		n += 3
	end

	s.frame += 1
	for id, k in s.rings do
		local age = now - k.t0
		local d = age * k.speed
		if d >= k.len then
			-- (The end of its way. Short of its whole flight: its middle met something.)
			if k.len < k.full - 2 then
				local at = k.from + k.dir * k.len
				spark(s, at, k.color, 12)
				flash(s, at, k.color, 30, 4, 0.15)
			end
			endRing(s, id)
			continue
		end
		n += 1
		movedParts[n] = k.item.hub
		movedTo[n] = k.rot + (k.from + k.dir * d + offset(k, now))
		-- (Its size: a ring's every other frame, a triangle's every third, some of them a frame.)
		if k.tri then
			if (id + s.frame) % 3 == 0 then
				triShape(k.item, k.row, d)
			end
		elseif (id + s.frame) % 2 == 0 then
			ringShape(k.item, k.row, age, id)
		end
	end

	if next(s.cubes) then
		-- (The clock the server spins them by: the same moment here as there.)
		local serverNow = workspace:GetServerTimeNow()
		for id, k in s.cubes do
			local age = now - k.t0
			if age > k.gone then
				endCube(s, id)
				continue
			end
			local d = math.min(age * k.speed, k.len)
			k.pos = k.from + k.dir * d + offset(k, now)
			if not k.rested and d >= k.len then
				-- (It has come to rest: its beams come on.)
				k.rested = true
				cubeLook(s, k.item, "placed", cubeNear(k.pos))
				sound(s, "CubeSet", k.pos)
				spark(s, k.pos, C.Cube, 8)
			end
			local spun = if k.spinAt and k.rested then serverNow - k.spinAt else 0
			if spun > 0 and not k.spinning then
				-- (Set off: it flares.)
				k.spinning = true
				cubeLook(s, k.item, "on", cubeNear(k.pos))
				sound(s, "CubeOn", k.pos)
				ball(s, k.pos, C.Cube, 3, 16, 0.3, 0.3)
				flash(s, k.pos, C.Cube, 50, 6, 0.3)
			end
			-- (Its beams' width for where the eye is now: one cube in eight a frame.)
			if k.rested and (id + s.frame) % 8 == 0 then
				local near = cubeNear(k.pos)
				if math.abs(near - k.item.near) > 0.05 then
					cubeWide(k.item, near)
				end
			end
			-- (Shared's BRAWL_CUBES_MINUTE: there can be hundreds. One at rest where it has been
			-- for a second isn't moved again till it's set off.)
			if not (k.row.Minute and k.rested and spun <= 0 and age > k.len / k.speed + 1) then
				local cf = W.cubeTurn(k.row, id, k.base, spun) + k.pos
				movedParts[n + 1], movedTo[n + 1] = k.item.shell, cf
				movedParts[n + 2], movedTo[n + 2] = k.item.core, cf
				n += 2
			end
		end
	end

	local streaks = s.streaks
	for i = #streaks, 1, -1 do
		local k = streaks[i]
		local head = (now - k.t0) * k.speed
		n += 1
		movedParts[n] = k.part
		if head >= k.len then
			movedTo[n] = AWAY
			if k.item ~= k.part then
				k.item.trail.Enabled = false
			end
			Trails.rest(farOf[k.part])
			give(s, k.pool, k.item)
			if k.land then
				k.land(s, k.from + k.dir * k.len)
			end
			streaks[i] = streaks[#streaks]
			streaks[#streaks] = nil
		else
			-- (its middle: half its length behind its head, and never behind where it left from)
			movedTo[n] = k.rot + (k.from + k.dir * math.max(head - k.tail * 0.5, math.min(k.tail, k.len) * 0.5))
		end
	end

	if next(s.fields) or next(s.charges) then
		local serverNow = workspace:GetServerTimeNow()
		for id, f in s.fields do
			local row = f.row
			local t = serverNow - f.when
			if t >= row.Hang then
				endField(s, id, true) -- (its minute's up: what's whole goes off)
				continue
			end
			if not f.placed then
				-- (Thrown out of the burst to their places.)
				local a = math.clamp((now - f.t0) / row.Throw, 0, 1)
				local out = 1 - (1 - a) * (1 - a)
				for i, item in f.items do
					n += 1
					movedParts[n] = item.part
					movedTo[n] = CFrame.new(f.at:Lerp(f.pos[i], out))
				end
				if a >= 1 then
					f.placed = true
					for _, item in f.items do
						item.trail.Enabled = false
					end
				end
				continue
			end
			-- (The waves, by the sum the server keeps: out from the middle, one after another.)
			while f.wave <= f.waves do
				local i = f.order[f.cursor]
				if t < W.fieldAt(row, f.wave, f.ripple[i]) then
					break
				end
				if serverNow >= f.ready[i] then
					fieldPop(s, f, i, serverNow, f.cursor % 4 == 1)
				end
				f.cursor += 1
				if f.cursor > #f.order then
					f.cursor = 1
					f.wave += 1
				end
			end
			-- (Those that have formed again: back in their places.)
			while f.backAt <= #f.backI and serverNow >= f.backT[f.backAt] do
				local i = f.backI[f.backAt]
				f.backAt += 1
				local item = f.items[i]
				if item and serverNow >= f.ready[i] then
					item.glow.Enabled = true
					n += 1
					movedParts[n] = item.part
					movedTo[n] = CFrame.new(f.pos[i])
				end
			end
		end
		for id, c in s.charges do
			local a = (serverNow - c.when) / c.secs
			if a > 1 + 1.5 / c.secs then
				endCharge(s, id) -- (the server never said how it ended)
				continue
			end
			a = math.clamp(a, 0, 1)
			-- (At the muzzle of their gun as this screen has it; where it last was without one.)
			local at: Vector3? = if c.shooter then Gun.muzzleOf(c.shooter, "BrawlPlasma") else nil
			if at then
				c.at = at
			end
			local item = c.item
			local beat = 1 + 0.1 * math.sin(now * (12 + 30 * a))
			-- (Your own is a couple of studs from your eye: small and dim, or it hides who you're
			-- aiming at. `c.near`: by your eye, as it was when the charge began.)
			item.core.Size = Vector3.one * ((if c.near then 0.2 + 0.35 * a else 1.2 + 5.3 * a) * beat)
			item.pull.Rate = if c.near then 8 + 22 * a else 14 + 60 * a
			item.light.Range = 8 + 24 * a
			item.light.Brightness = if c.near then 0.5 + 1.5 * a else 1 + 5 * a
			item.hum.PlaybackSpeed = 1.2 + 2.2 * a
			item.hum.Volume = (if c.mine then 0.5 else 1) * (0.1 + 0.4 * a)
			local cf = CFrame.new(c.at)
			movedParts[n + 1], movedTo[n + 1] = item.core, cf
			movedParts[n + 2], movedTo[n + 2] = item.shell, cf
			n += 2
			-- (A clone ring's clones charge with it: the same ball at each clone's gun.)
			local function make(): any?
				return chargeTwin(s)
			end
			local function done(t: any)
				endCharge(s, id, t)
			end
			for _, t in Clones.twins(c, c.shooter, make, done) do
				local it = t.rig
				it.core.Size = Vector3.one * ((1.2 + 5.3 * a) * beat)
				it.pull.Rate = 14 + 60 * a
				it.light.Range = 8 + 24 * a
				it.light.Brightness = 1 + 5 * a
				local to = cf + t.twin
				movedParts[n + 1], movedTo[n + 1] = it.core, to
				movedParts[n + 2], movedTo[n + 2] = it.shell, to
				n += 2
			end
		end
	end

	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local metered = (s.mine or s.readyAt or s.lostAt) and meterStep(s, now)

	for id, k in s.lines do
		local age = now - k.t0
		local left = k.untilT - now
		if left <= 0 then
			endLine(s, id)
			continue
		end
		if not k.drawn then
			-- (Being drawn: its far end runs out along it; its near end comes off the muzzle.)
			local out = math.min(k.len, age * k.speed)
			k.item.a0.WorldPosition = k.from + offset(k, now)
			k.item.a1.WorldPosition = k.from + k.dir * out
			if out >= k.len and not k.off then
				k.drawn = true
				k.item.a0.WorldPosition = k.from
			end
		end
		if left < k.fade then
			-- (Its last seconds: it thins out, flickering.)
			local a = 1 - left / k.fade
			local flicker = if a > 0.5 and math.floor(now * 14) % 2 == 0 then 0.25 else 0
			for i, b in k.item.beams do
				local see: number = k.item.see[i]
				b.Transparency = NumberSequence.new(math.min(1, see + (1 - see) * a + flicker))
			end
		end
	end

	local resting = s.resting
	for i = #resting, 1, -1 do
		local k = resting[i]
		if now >= k.untilT then
			k.item.part.CFrame = AWAY
			give(s, k.pool, k.item)
			resting[i] = resting[#resting]
			resting[#resting] = nil
		end
	end

	local legs = s.legs
	for i = #legs, 1, -1 do
		local k = legs[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.leg.core.Enabled = false
			k.leg.glow.Enabled = false
			give(s, "leg", k.leg)
			legs[i] = legs[#legs]
			legs[#legs] = nil
		else
			k.leg.core.Transparency = NumberSequence.new(a * a)
			k.leg.glow.Transparency = NumberSequence.new(0.4 + 0.6 * a)
		end
	end

	local balls = s.balls
	for i = #balls, 1, -1 do
		local k = balls[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.part.CFrame = AWAY
			give(s, "ball", k.part)
			balls[i] = balls[#balls]
			balls[#balls] = nil
		else
			local r = k.r0 + (k.r1 - k.r0) * (1 - (1 - a) * (1 - a))
			k.part.Size = Vector3.one * (r * 2)
			k.part.Transparency = k.see + (1 - k.see) * a
		end
	end

	local lights = s.lights
	for i = #lights, 1, -1 do
		local k = lights[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.rig.light.Enabled = false
			give(s, "light", k.rig)
			lights[i] = lights[#lights]
			lights[#lights] = nil
		else
			k.rig.light.Brightness = k.bright * (1 - a)
		end
	end

	if
		conn
		and n == 0
		and #resting == 0
		and #legs == 0
		and #balls == 0
		and #lights == 0
		and not next(s.homers)
		and not next(s.orbs)
		and not next(s.discs)
		and not next(s.fuses)
		and not next(s.rings)
		and not next(s.cubes)
		and not next(s.lines)
		and not next(s.fields)
		and not next(s.charges)
		and not metered
	then
		conn:Disconnect()
		conn = nil
	end
end

-- The server's word ------------------------------------------------------------------------------

local function isPart(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("BasePart")
end

-- A round of the swerve gun's, a head of the swarm's or a rocket into the air.
local function homer(
	s: any,
	id: number,
	pool: string,
	row: any,
	start: Vector3,
	from: Vector3,
	way: Vector3,
	target: any
)
	endHomer(s, id, nil)
	local item = take(s, pool)
	if not item then
		return
	end
	rouse(item, facing(way) + start)
	local now = os.clock()
	s.homers[id] = {
		item = item,
		pool = pool,
		pos = from,
		dir = way,
		speed = row.Speed,
		turn = math.rad(row.Turn),
		steer = if row.Steer then math.rad(row.Steer) else nil, -- (a rocket: what it has left to turn with)
		turnAt = now + (row.Out or 0),
		target = if isPart(target) then target else nil,
		t0 = now,
		life = row.Life,
		off = start - from,
	}
end

local function onSwerve(id: any, shooter: any, from: any, way: any, target: any)
	local row = ROW.BrawlSwerve
	if not row or type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(way) ~= "Vector3" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	homer(s, id, "round", row, start, from, way, target)
	wake()
end

local function onRocket(id: any, shooter: any, from: any, way: any, target: any)
	local row = ROW.BrawlRocket
	if not row or type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(way) ~= "Vector3" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	homer(s, id, "rocket", row, start, from, way, target)
	wake()
end

local function onSwarm(first: any, shooter: any, from: any, ways: any, target: any)
	local row = ROW.BrawlSwarm
	if not row or type(first) ~= "number" or typeof(from) ~= "Vector3" or type(ways) ~= "table" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, Vector3.yAxis)
	if shooter ~= player or Clones.firing(shooter) or farView() then
		ball(s, start, C.Swarm, 1, 9, 0.3, 0.5) -- (your own would white out your view)
	end
	for i, way in ways do
		if i > 16 or typeof(way) ~= "Vector3" then
			break
		end
		homer(s, first + i - 1, "head", row, start, from, way, target)
	end
	wake()
end

local function onAims(list: any)
	local s = fx
	if not s or type(list) ~= "table" then
		return
	end
	for i = 1, #list - 1, 2 do
		local k = s.homers[list[i]]
		if k then
			k.target = if isPart(list[i + 1]) then list[i + 1] else nil
		end
	end
end

local function onEnds(list: any)
	if type(list) ~= "table" then
		return
	end
	local s = state()
	for i = 1, #list - 2, 3 do
		local id, at, onSomeone = list[i], list[i + 1], list[i + 2]
		local k = s.homers[id]
		if k and typeof(at) == "Vector3" and k.pool == "rocket" then
			-- (A rocket always bursts: on someone, on what it struck, or with its fuel spent.)
			local row = ROW.BrawlRocket
			local reach: number = if row then row.Radius else 14
			burst(s, at, C.Rocket, C.RocketCore, reach, if onSomeone then 30 else 18)
			ball(s, at, C.RocketCore, reach * 0.2, reach * 0.6, 0.18, 0.1)
			sound(s, "RocketBlast", at)
			endHomer(s, id, at)
		elseif k and typeof(at) == "Vector3" then
			local heads = k.pool == "head"
			local color = if heads then C.Swarm else C.Swerve
			local core = if heads then C.SwarmCore else C.SwerveCore
			if onSomeone then
				spark(s, at, core, if heads then 16 else 10)
				if heads then
					flash(s, at, color, 20, 4, 0.15)
				end
			else
				spark(s, at, color, if heads then 8 else 4)
			end
			endHomer(s, id, at)
		end
	end
end

local function onRico(shooter: any, points: any, hits: any)
	local row = ROW.BrawlRicochet
	if not row or type(points) ~= "table" or #points < 2 or typeof(points[1]) ~= "Vector3" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, points[1])
	if typeof(points[2]) == "Vector3" and (points[2] - start).Magnitude > 0.5 then
		went(s, row.Id, shooter, start, (points[2] - start).Unit)
	end
	local a = start
	for i = 2, math.min(#points, 8) do
		local b = points[i]
		if typeof(b) ~= "Vector3" then
			break
		end
		leg(s, a, b, C.RicochetCore, C.Ricochet, 3.6, 0.2)
		Trails.shot(a, b, C.Ricochet) -- (GUN_TRAILS: each leg's line hangs after its flash)
		if i < #points then
			-- (A bounce: a flash on the surface, a crack.)
			spark(s, b, C.RicochetCore, 9)
			flash(s, b, C.Ricochet, 18, 4, 0.14)
			if i == 2 then
				sound(s, "RicoBounce", b)
			end
		else
			spark(s, b, C.Ricochet, 5)
		end
		a = b
	end
	if type(hits) == "table" then
		for i, at in hits do
			if i > 8 or typeof(at) ~= "Vector3" then
				break
			end
			spark(s, at, C.RicochetCore, 14)
		end
	end
end

local function onOrb(id: any, shooter: any, from: any, way: any, len: any)
	local row = ROW.BrawlPopper
	if
		not row
		or type(id) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(way) ~= "Vector3"
		or type(len) ~= "number"
	then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endOrb(s, id)
	local item = take(s, "orb")
	if not item then
		return
	end
	rouse(item, CFrame.new(start))
	s.orbs[id] = {
		item = item,
		from = from,
		dir = way,
		len = len,
		speed = row.Speed,
		t0 = os.clock(),
		life = row.Life,
		off = start - from,
	}
	wake()
end

local function orbBurst(s: any, at: Vector3, loud: boolean)
	local row = ROW.BrawlPopper
	burst(s, at, C.Popper, C.PopperCore, if row then row.Radius else 16, 20)
	if loud then
		sound(s, "OrbBurst", at)
	end
end

local function onOrbEnds(list: any)
	if type(list) ~= "table" then
		return
	end
	local s = state()
	for i = 1, #list - 2, 3 do
		local id, at, burstIt = list[i], list[i + 1], list[i + 2]
		if s.orbs[id] and typeof(at) == "Vector3" then
			endOrb(s, id)
			if burstIt then
				orbBurst(s, at, true)
			else
				spark(s, at, C.Popper, 6)
			end
		end
	end
end

local function onPop(_shooter: any, ids: any, ats: any)
	if type(ids) ~= "table" or type(ats) ~= "table" then
		return
	end
	local s = state()
	for i, id in ids do
		local at = ats[i]
		endOrb(s, id)
		if typeof(at) == "Vector3" then
			orbBurst(s, at, i <= 5) -- (five voices: the rest of them are seen)
		end
	end
end

local function onDisc(id: any, shooter: any, from: any, way: any, len: any)
	local row = ROW.BrawlDisc
	if
		not row
		or type(id) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(way) ~= "Vector3"
		or type(len) ~= "number"
	then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endDisc(s, id)
	local item = take(s, "disc")
	if not item then
		return
	end
	local rot = facing(way)
	-- (A cylinder's axis is its X: up for a flat disc, Shared's DISC_FLAT, as a plate thrown,
	-- and down the disc's way for one that's face on.)
	local flat: boolean = W.DiscFlat == true
	local axle = if flat then CFrame.Angles(0, 0, math.pi / 2) else CFrame.Angles(0, math.pi / 2, 0)
	item.face.CFrame = (rot + start) * axle
	for _, t in item.trails do
		t:Clear()
		t.Enabled = true
	end
	s.discs[id] = {
		item = item,
		from = from,
		dir = way,
		rot = rot,
		axle = axle,
		flat = flat,
		len = len,
		full = row.Speed * row.Life,
		wide = row.Radius * 2,
		speed = row.Speed,
		t0 = os.clock(),
		off = start - from,
	}
	wake()
end

local function onLine(id: any, shooter: any, from: any, way: any, len: any, seconds: any)
	local row = ROW.BrawlTrail
	if not row or type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(way) ~= "Vector3" then
		return
	end
	if type(len) ~= "number" or type(seconds) ~= "number" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endLine(s, id)
	local item = take(s, "line")
	if not item then
		return
	end
	item.a0.WorldPosition = start
	item.a1.WorldPosition = start
	for i, b in item.beams do
		b.Transparency = NumberSequence.new(item.see[i])
		b.Enabled = true
	end
	local now = os.clock()
	s.lines[id] = {
		item = item,
		from = from,
		dir = way,
		len = len,
		speed = row.LaySpeed,
		t0 = now,
		untilT = now + seconds,
		fade = math.min(LINE_FADE, seconds * 0.5),
		off = start - from,
		drawn = false,
	}
	wake()
end

local function onLineEnd(id: any)
	local s = fx
	local k = s and s.lines[id]
	if k then
		-- (Put out before its minute: it fades in a moment.)
		k.fade = 0.35
		k.untilT = math.min(k.untilT, os.clock() + 0.35)
	end
end

local function onGeyser(shooter: any, muzzle: any, at: any, turn: any, normal: any, lens: any)
	local row = ROW.BrawlGeyser
	if not row or typeof(muzzle) ~= "Vector3" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, muzzle)
	if (at - start).Magnitude > 0.5 then
		went(s, row.Id, shooter, start, (at - start).Unit)
	end
	leg(s, start, at, C.GeyserCore, C.Geyser, 3, 0.18)
	Trails.shot(start, at, C.Geyser) -- (GUN_TRAILS: the bolt's line hangs after its flash)
	local n: number = row.Bullets
	if
		typeof(turn) ~= "CFrame"
		or typeof(normal) ~= "Vector3"
		or typeof(lens) ~= "buffer"
		or buffer.len(lens) < n * 2
	then
		spark(s, at, C.Geyser, 8) -- (it found no surface, or someone was in its way)
		return
	end
	-- Off the surface: a shell of light, and the fan.
	burst(s, at, C.Geyser, C.GeyserCore, 9, 24)
	sound(s, "GeyserBurst", at)
	local sparks = 0
	local function wall(s2: any, where: Vector3)
		spark(s2, where, C.Geyser, 5)
	end
	for i, dir in W.fanWays(lattice("cone", n, row.Cone), turn, normal) do
		local len = buffer.readu16(lens, (i - 1) * 2)
		if len > 3 then
			-- (One that stopped on something near sparks there: eight of them at the most.)
			local land = nil
			if len < 400 and sparks < 8 then
				sparks += 1
				land = wall
			end
			local far = if Trails.On and i % GEYSER_RIBBONS == 1 then C.Geyser else nil
			if W.Slow and len > STREAK_SEEN then
				len, land = STREAK_SEEN, nil -- (drawn no farther: see STREAK_SEEN)
			end
			if not streak(s, "streak", at, dir, len, row.Speed, STREAK_LONG, land, far) then
				break
			end
		end
	end
	wake()
end

-- A fuse orb, or with `gun` (a row's id) and `secs` (how long until it bursts) the plasma bomb's
-- giant ball.
local function onFuse(id: any, shooter: any, from: any, way: any, len: any, gun: any, secs: any)
	local row = ROW[if type(gun) == "string" then gun else "BrawlFuse"]
	if
		not row
		or type(id) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(way) ~= "Vector3"
		or type(len) ~= "number"
	then
		return
	end
	local giant = row.Bombs ~= nil
	if (gun ~= nil) ~= giant or (giant and type(secs) ~= "number") then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endFuse(s, id)
	local pool = if giant then "plasma" else "fuse"
	local item = take(s, pool)
	if not item then
		return
	end
	item.light.Enabled = true
	item.motes.Enabled = true
	-- (GUN_TRAILS: the line it's thrown out along, to where it will hang.)
	Trails.shot(start, from + way * len, if giant then C.Plasma else C.FuseDeep)
	s.fuses[id] = {
		item = item,
		pool = pool,
		row = row,
		from = from,
		dir = way,
		len = len,
		t0 = os.clock(),
		fuse = if giant then secs else row.Fuse, -- (seconds, all it has)
		deep = if giant then C.Plasma else C.FuseDeep,
		hot = if giant then C.PlasmaCore else C.FuseHot,
		tick = if giant then "PlasmaTick" else "FuseTick",
		beat = if giant then 3 else 1,
		phase = 0,
		off = start - from,
	}
	wake()
end

local function onFuseEnd(id: any, at: any, ways: any, lens: any)
	local row = ROW.BrawlFuse
	if not row or type(id) ~= "number" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	endFuse(s, id)
	if type(ways) ~= "table" or typeof(lens) ~= "buffer" then
		return -- (dropped, not blown)
	end
	-- The blast...
	local r = rig(s, "Blast")
	r.att.WorldPosition = at
	r.ring.Color = ColorSequence.new(C.FuseHot, C.FuseDeep)
	r.core.Color = ColorSequence.new(C.FuseHot)
	r.ring:Emit(60)
	r.core:Emit(3)
	ball(s, at, C.FuseHot, row.SizeEnd * 0.5, row.Radius, 0.45, 0.25)
	ball(s, at, C.FuseDeep, row.SizeEnd * 0.3, row.Radius * 0.7, 0.6, 0.5)
	flash(s, at, C.Fuse, 60, 9, 0.4)
	sound(s, "FuseBlow", at)
	-- ...and its shots, thrown out every way.
	local sparks = 0
	local function wall(s2: any, where: Vector3)
		spark(s2, where, C.FuseHot, 6)
	end
	for i, dir in ways do
		if i > 64 or typeof(dir) ~= "Vector3" or buffer.len(lens) < i * 2 then
			break
		end
		local len = buffer.readu16(lens, (i - 1) * 2)
		if len > 3 then
			local land = nil
			if len < 500 and sparks < 10 then
				sparks += 1
				land = wall
			end
			local far = if Trails.On and i % SHARD_RIBBONS == 1 then C.FuseDeep else nil
			if W.Slow and len > STREAK_SEEN then
				len, land = STREAK_SEEN, nil -- (drawn no farther: see STREAK_SEEN)
			end
			if not streak(s, "shard", at, dir, len, row.ShardSpeed, SHARD_LONG, land, far) then
				break
			end
		end
	end
	wake()
end

-- The plasma bomb's giant ball `id` burst at `at`, `when` on the shared clock: its blast, and the
-- small bombs thrown out to `pos`.
local function onField(id: any, at: any, when: any, pos: any)
	local row = ROW.BrawlPlasma
	if not row or type(id) ~= "number" or typeof(at) ~= "Vector3" or type(when) ~= "number" or type(pos) ~= "table" then
		return
	end
	local s = state()
	endFuse(s, id)
	endField(s, id, false)
	-- The burst...
	local r = rig(s, "Blast")
	r.att.WorldPosition = at
	r.ring.Color = ColorSequence.new(C.PlasmaHot, C.Plasma)
	r.core.Color = ColorSequence.new(C.PlasmaHot)
	r.ring:Emit(70)
	r.core:Emit(3)
	ball(s, at, C.PlasmaHot, row.SizeEnd * 0.5, row.Radius * 0.55, 0.4, 0.05)
	ball(s, at, C.PlasmaCore, row.SizeEnd * 0.5, row.Radius * 0.8, 0.6, 0.3)
	ball(s, at, C.Plasma, row.SizeEnd * 0.5, row.Radius, 0.85, 0.4)
	flash(s, at, C.PlasmaCore, 60, 10, 0.5)
	sound(s, "PlasmaBlow", at)
	-- ...and what it throws out.
	local items, places, ripple, ready, order = {}, {}, {}, {}, {}
	for i = 1, math.min(#pos, row.Bombs) do
		local p = pos[i]
		local item = if typeof(p) == "Vector3" then take(s, "bomb") else nil
		if not item then
			break
		end
		item.part.CFrame = CFrame.new(at)
		item.trail:Clear()
		item.trail.Enabled = true
		item.glow.Enabled = true
		items[i] = item
		places[i] = p
		ripple[i] = (p - at).Magnitude / row.Spread
		ready[i] = when + row.Arm
		order[i] = i
	end
	if #order == 0 then
		return
	end
	table.sort(order, function(a: number, b: number): boolean
		return ripple[a] < ripple[b]
	end)
	s.fields[id] = {
		row = row,
		at = at,
		when = when,
		t0 = os.clock(),
		items = items,
		pos = places,
		ripple = ripple, -- (how far out each hangs, 0 to 1: when in a wave it goes off)
		ready = ready, -- (when each is whole: the shared clock's)
		order = order, -- (nearest the middle first)
		wave = 1,
		cursor = 1,
		waves = W.fieldWaves(row),
		backI = {}, -- (those that went off, in the order they did...)
		backT = {}, -- (...and when each is due back)
		backAt = 1,
		placed = false,
	}
	wake()
end

-- Small bombs set off by someone near: { field, bomb, ... }.
local function onPops(list: any)
	local s = fx
	if not s or type(list) ~= "table" then
		return
	end
	local now = workspace:GetServerTimeNow()
	for k = 1, #list - 1, 2 do
		local f = s.fields[list[k]]
		local i = list[k + 1]
		if f and type(i) == "number" and f.pos[i] then
			fieldPop(s, f, i, now, true)
		end
	end
end

local function onFieldEnd(id: any, finale: any)
	if fx and type(id) == "number" then
		endField(fx, id, finale == true)
	end
end

-- A plasma bomb's charge begun at `at`, `when` on the shared clock, `secs` long.
local function onCharge(id: any, shooter: any, at: any, when: any, secs: any)
	if
		not ROW.BrawlPlasma
		or type(id) ~= "number"
		or typeof(at) ~= "Vector3"
		or type(when) ~= "number"
		or type(secs) ~= "number"
	then
		return
	end
	local s = state()
	endCharge(s, id)
	local item = take(s, "charge")
	if not item then
		return
	end
	local mine = shooter == player
	local near = mine and not farView() -- (by your eye. The cinematic view: as big as anybody's)
	-- (The shell its sparks start on, and the sparks: smaller for your own, which is by your eye.)
	local round = if near then 2.2 else 10
	item.shell.Size = Vector3.one * round
	item.pull.Speed = NumberRange.new(round * 1.2)
	item.pull.Size = if near then PULL_MINE else PULL
	item.core.Transparency = if near then 0.35 else 0
	item.pull.Enabled = true
	item.light.Enabled = true
	item.hum.PlaybackSpeed = 1.2
	item.hum.Volume = 0.1
	item.hum:Play()
	s.charges[id] = {
		item = item,
		shooter = if typeof(shooter) == "Instance" and shooter:IsA("Player") then shooter else nil,
		at = at,
		when = when,
		secs = math.max(secs, 0.1),
		mine = mine,
		near = near,
	}
	if mine then
		s.mine = id
		s.lostAt = nil
	end
	wake()
end

-- ...and over: the ball left (`fired`: then `wait` seconds before your next can begin), or lost.
local function onChargeEnd(id: any, fired: any, wait: any)
	local s = fx
	local c = if s and type(id) == "number" then endCharge(s, id) else nil
	if not c then
		return
	end
	if fired == true then
		if c.mine and type(wait) == "number" and wait > 0 then
			s.readyAt = workspace:GetServerTimeNow() + wait
			s.waitFor = wait
		end
	else
		-- (Lost: it gutters out.)
		spark(s, c.at, C.Plasma, 12)
		sound(s, "PlasmaLost", c.at)
		if c.mine then
			s.lostAt = os.clock()
		end
	end
	wake()
end

-- A ring, or with `gun` (a row's id) that gun's flat shot: a triangle.
local function onRing(id: any, shooter: any, from: any, way: any, len: any, gun: any)
	local row = ROW[if type(gun) == "string" then gun else "BrawlRing"]
	if
		not row
		or type(id) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(way) ~= "Vector3"
		or type(len) ~= "number"
	then
		return
	end
	local tri = row.Shape == "Triangle"
	if (gun ~= nil) ~= tri then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endRing(s, id)
	local item = take(s, if tri then "tri" else "ring")
	if not item then
		return
	end
	local rot: CFrame
	if tri then
		rot = W.faceOn(way, W.triRoll(row, id))
		triShape(item, row, 0)
		for i = 1, 3 do
			item.glows[i].Enabled = true
			item.cores[i].Enabled = true
		end
	else
		rot = facing(way)
		ringShape(item, row, 0, id)
		for i = 1, 2 do
			item.over[i].Enabled = true
			item.under[i].Enabled = true
		end
	end
	item.hub.CFrame = rot + start
	if id % RING_RIBBONS == 0 then
		Trails.wake(item.far)
	end
	s.rings[id] = {
		item = item,
		row = row,
		tri = tri,
		color = if tri then C.Tri else C.Ring,
		from = from,
		dir = way,
		rot = rot,
		len = len,
		full = row.Speed * row.Life,
		speed = row.Speed,
		t0 = os.clock(),
		off = start - from,
	}
	wake()
end

local function onCube(id: any, shooter: any, from: any, way: any, len: any)
	local row = ROW.BrawlCube
	if
		not row
		or type(id) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(way) ~= "Vector3"
		or type(len) ~= "number"
	then
		return
	end
	local s = state()
	local start = leaves(shooter, row.Id, from)
	went(s, row.Id, shooter, start, way)
	endCube(s, id)
	local item = take(s, "cube")
	if not item then
		return
	end
	cubeLook(s, item, "off", 1)
	local base = W.cubeBase(way)
	item.shell.CFrame = base + start
	item.core.CFrame = base + start
	Trails.shot(start, from + way * len, C.Cube) -- (GUN_TRAILS: the line it's thrown out along)
	s.cubes[id] = {
		item = item,
		row = row,
		from = from,
		dir = way,
		len = len,
		speed = row.Speed,
		base = base,
		pos = start,
		t0 = os.clock(),
		-- (the server says when; this is if it never does. Shared's BRAWL_CUBES_MINUTE: a minute.)
		gone = if row.Minute then row.Minute + 2 else len / row.Speed + row.Placed + row.Spins + 2,
		rested = false,
		spinning = false,
		off = start - from,
	}
	wake()
end

-- Cubes set off: each spins from the server's moment for it.
local function onCubesOn(list: any)
	local s = fx
	if not s or type(list) ~= "table" then
		return
	end
	for i = 1, #list - 1, 2 do
		local k = s.cubes[list[i]]
		if k and type(list[i + 1]) == "number" then
			k.spinAt = list[i + 1]
		end
	end
end

-- Cubes gone out (their time, or the cap): a pop where each was.
local function onCubeEnds(list: any)
	local s = fx
	if not s or type(list) ~= "table" then
		return
	end
	for i, id in list do
		local k = s.cubes[id]
		if k then
			spark(s, k.pos, C.Cube, 14)
			ball(s, k.pos, C.Cube, 2, 9, 0.25, 0.35)
			if i <= 3 then
				sound(s, "CubeEnd", k.pos)
			end
			endCube(s, id)
		end
	end
end

-- Something of a colour struck someone: a spark on them, and a sound for those that carry one.
local function onSparks(list: any)
	if type(list) ~= "table" then
		return
	end
	local s = state()
	local heard: { [string]: boolean } = {}
	for i = 1, #list - 1, 2 do
		local at, colour = list[i], list[i + 1]
		if typeof(at) == "Vector3" and type(colour) == "string" then
			spark(s, at, C[colour .. "Core"] or C[colour] or C.FuseHot, 14)
			local voice = if colour == "Disc"
				then "DiscHit"
				elseif colour == "Trail" then "LineBurn"
				elseif colour == "Ring" then "RingHit"
				elseif colour == "Tri" then "TriHit"
				elseif colour == "Cube" then "CubeZap"
				else nil
			if voice and not heard[voice] then
				heard[voice] = true
				sound(s, voice, at)
			end
			if colour == "Disc" then
				flash(s, at, C.Disc, 24, 5, 0.16)
			end
		end
	end
end

-- Your hands --------------------------------------------------------------------------------------

-- client/Gun's hook: your click with one of these out, the shot already sent.
local function fired(gun: any, muzzle: Vector3, _origin: Vector3, look: Vector3, _empty: boolean)
	if not running() or gun.Pace or gun.Charge then
		return -- (one with a pace of its own, or a charge, flashes on the server's word: `went`)
	end
	shotFx(state(), gun.Id, muzzle, look, player)
	Gun.kick(gun)
end

-- Is what's in your hand one of the two the second input sets something off for?
local function setsOff(): boolean
	local held = player:GetAttribute("Equipped")
	return (held == "BrawlPopper" or held == "BrawlCube") and ROW[held] ~= nil
end

-- The second input: a press with the popper or the cube gun in your hand in a brawl asks the
-- server to set yours off (which, it tells by what you hold). Anything else: the key is somebody
-- else's.
local function popInput(_name: string, input: Enum.UserInputState, _object: InputObject): Enum.ContextActionResult
	if input ~= Enum.UserInputState.Begin or not running() or not setsOff() then
		return Enum.ContextActionResult.Pass
	end
	if controls and (controls.isCursorFree() or controls.isMenuOpen()) then
		return Enum.ContextActionResult.Pass -- (a panel's up, or the pointer's free: that click isn't this)
	end
	Net.Request:FireServer("Drive", { career = W.Request, pop = true })
	return Enum.ContextActionResult.Sink
end

-- ...bound only while it could mean something, so the keys are free the rest of the time.
local function bindPop()
	local want = running() and setsOff()
	if want and not popBound then
		popBound = true
		ContextActionService:BindAction(POP_ACTION, popInput, true, table.unpack(W.Pop.Keys))
		ContextActionService:SetTitle(POP_ACTION, "Set off")
		ContextActionService:SetPosition(POP_ACTION, UDim2.new(1, -310, 1, -250))
	elseif not want and popBound then
		popBound = false
		ContextActionService:UnbindAction(POP_ACTION)
	end
end

-- Its line in the list of controls (UI/KeyList holds Shared's KeyRow): there while a brawl is on.
local function listKey()
	if W.SetOff then
		W.KeyRow[2] = if gs:GetAttribute("CareerBrawl") == true then "job" else "never"
	end
end

local HANDLERS: { [string]: (...any) -> () } = {
	swerve = onSwerve,
	swarm = onSwarm,
	rocket = onRocket,
	aims = onAims,
	ends = onEnds,
	rico = onRico,
	orb = onOrb,
	orbEnds = onOrbEnds,
	pop = onPop,
	disc = onDisc,
	line = onLine,
	lineEnd = onLineEnd,
	geyser = onGeyser,
	fuse = onFuse,
	fuseEnd = onFuseEnd,
	field = onField,
	pops = onPops,
	fieldEnd = onFieldEnd,
	charge = onCharge,
	chargeEnd = onChargeEnd,
	ring = onRing,
	cube = onCube,
	cubesOn = onCubesOn,
	cubeEnds = onCubeEnds,
	sparks = onSparks,
}

function BrawlWeird.init(ctx: any)
	if inited or not W.On then
		return
	end
	inited = true
	controls = if type(ctx) == "table" then ctx.Controls else nil
	avatar = if type(ctx) == "table" then ctx.Avatar else nil
	hotbar = if type(ctx) == "table"
			and type(ctx.Hotbar) == "table"
			and type(ctx.Hotbar.isHeld) == "function"
		then ctx.Hotbar
		else nil
	if controls and not (type(controls.isCursorFree) == "function" and type(controls.isMenuOpen) == "function") then
		controls = nil
	end
	for _, row in W.Rows do
		Gun.onArsenalFor[row.Arsenal] = fired
	end
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, ...)
		if kind ~= W.Event then
			return
		end
		if what == "clear" then
			shut()
			return
		elseif not running() then
			return -- (a word that came in after the brawl ended: nothing's drawn for it)
		end
		if what == "discEnd" or what == "ringEnd" then
			local id = ...
			if fx then
				if what == "discEnd" then
					endDisc(fx, id)
				else
					endRing(fx, id)
				end
			end
			return
		end
		local handle = HANDLERS[what]
		if handle then
			handle(...)
		end
	end)
	local function check()
		listKey()
		bindPop()
		if not running() then
			shut()
		end
	end
	gs:GetAttributeChangedSignal("CareerBrawl"):Connect(check)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(check)
	player:GetAttributeChangedSignal("Equipped"):Connect(bindPop)
	check()
end

return BrawlWeird
