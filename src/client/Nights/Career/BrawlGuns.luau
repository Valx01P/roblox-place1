-- ModuleScript → Client.Nights.Career.BrawlGuns
-- The town brawl's own guns on your side (the switch, the rows and every number:
-- Shared.CareerBrawlGuns; what a shot does: server Career/BrawlGuns). Inert with the switch off,
-- and nothing is made until one of them is fired in a brawl.
--   • Your click (client/Gun's Gun.onArsenalFor, after it has sent the shot): the muzzle's flash,
--     the shot's sound and the kick, at once. What flies is drawn off the server's word, yours as
--     everybody's: so a round, a shell or a bolt is seen where it truly went.
--   • The server's events (kind Shared.CareerBrawlGuns.Event; listed in server Career/BrawlGuns),
--     each weapon in its own colour (Shared's Colors), bright enough to read across town by night
--     or by day (neon parts and trails, not only light):
--       the flak cannon     red: a lit shell with a trail down its line, then its burst: smoke, a
--                           fireball, shrapnel, a shell of light out to its reach, a flash, a thump
--       the scatter gun     green: every round a streak crossing the sky at RoundSpeed (one in
--                           four of them white-hot), a spark where it struck
--       the nova            violet: a shell bursting off the shooter and a streak down every
--                           bolt's line to where the server's cast ended it
--       the seeker          cyan: an orb with a wake, turned after its target here by the server's
--                           own steering (Shared's `turn`), then its burst and an arc of lightning
--                           to each rival it jumped to
--       the napalm minigun  orange: its barrels turning (the held model's Motor6D), every round a
--                           burning streak with a tail of flame, a lick of fire where it lands;
--                           the patches it leaves and whoever it set alight burn till the server's
--                           time for them is up. With Shared's NAPALM_MG_BLASTS every round
--                           is a ball of burning napalm that bursts where it ends as the
--                           launcher's glob does (a swell of flame, fire, gobs of it thrown out,
--                           smoke, a flash), and the fire it leaves stands as wide as the
--                           launcher's patch
--       the super laser     magenta (Shared's BRAWL_SUPER_LASER): one beam a shooter, drawn here
--                           every frame, not off an event: a white-hot core in two sheaths of
--                           its colour, glints streaming along it, bulges racing down it, a
--                           bulb at the muzzle, and where it ends on something a flare, sparks,
--                           smoke and light; whoever it crosses sparks. It swells from a thread
--                           over the row's WindUp and collapses the moment it's let go.
--                           YOUR OWN is drawn from your own gun to what your crosshair is on, this
--                           frame, for as long as the button is down (UI/Hotbar's isHeld), and you
--                           tell the server where it's pointed ("Drive" { career = "BrawlLaser",
--                           at }) and the moment it's up ({ off = true }). ANYBODY ELSE'S is drawn
--                           from their gun as you see it towards the point the server has for it
--                           (their attributes, Shared's LaserOn and LaserAt), swung smoothly to it.
--       the spiral laser minigun   gold (Shared's BRAWL_SPIRAL_LASER): the super laser's beam in
--                           everything but its look, and drawn by the same code: on, aimed and
--                           let go as that is, yours by your own aim and anybody else's by their
--                           attributes (Shared's LaserGun says which of the two guns a beam is).
--                           Where the super laser has its tubes this has its three strands: thick
--                           ribbons of gold with white-hot middles that leave the gun's three
--                           barrels thin, swell as they open out round the aim line and wind
--                           round it to where the line ends, sparks off the end of each. The whole
--                           twist turns with the barrels by the server's clock (Shared's
--                           spiralSpin), so what's drawn is where the server's own twist is; it
--                           screws out from the gun as it comes on, and whoever a strand crosses
--                           sparks. One unseen part a beam carries every strand (Beams between
--                           marks that never move on it): a frame moves that part and each
--                           strand's last stretch, nothing else.
--       the giant laser     blue (Shared's BRAWL_GIANT_LASER). THE CHARGE, drawn every frame at the
--                           gun of whoever has Shared's GiantCharge attribute (the server's time
--                           their charge began): a white-hot ball in a blue halo that grows over
--                           the row's ChargeUp, glints falling into it, sparks off it faster and
--                           faster, a light that grows with it, and a whine that climbs from a low
--                           hum; it dies away when the attribute goes (with a fizzle, when the
--                           server says the charge was lost). YOUR OWN is smaller, and you have a
--                           bar under your crosshair: CHARGING and how far along, FIRING, COOLING
--                           till the next can begin, CHARGE LOST.
--                           THE BEAM, off the server's word ("giant": its line): a funnel of
--                           light from the gun opening to its full width at the row's Flare, and
--                           from there three tubes the beam's whole length (a white-hot core, the
--                           colour, a faint glow out to the edge that hurts), bulges racing down
--                           them, glints streaming along, a flare, sparks and smoke where it ends
--                           on the ground, a crack and a boom heard right across town and a roar
--                           beside it wherever you stand along it. It swells in the row's Swell,
--                           stands for its Lasts and collapses over its Fade. It doesn't follow
--                           the gun: it's where it was fired. What it wrecks is the server's
--                           (Career/Demolish, Career/Ram: drawn as they always are).
--                           HELD ON (Shared's GIANT_SUSTAINED: the server's word has the seconds
--                           it's on for). The same beam, and now it is the gun's: every frame it
--                           leaves the gun as you see it. YOUR OWN goes to what your crosshair is
--                           on (the ground there, or its range), you tell the server where it's
--                           pointed ("Drive" { career = "BrawlGiant", at }), and by your eye (first
--                           person and over the shoulder) it's drawn thin enough to see through
--                           (GIANT.mine): you look down it for five seconds and have to see what
--                           it's on. From the cinematic view's far lens it's whole, as anybody's
--                           (`near`, asked every frame: the view key works while it's on).
--                           ANYBODY ELSE'S is swung to where the server has its far end (their
--                           attribute, Shared's GiantAt). It breathes while it's on, whoever's in
--                           it sparks, and it dies away at its time or at the server's word that
--                           it's off ("giantOff"). A FRESH PRESS of your
--                           button while yours is on ends it: one made after the button has been
--                           seen up since the beam came on (UI/Hotbar's isHeld, each frame), so
--                           not the button still down from the charge; the server's told ({ stop =
--                           true }) and yours dies away at once. Your bar: FIRING, the seconds
--                           left, CLICK TO STOP. A clone ring's clones hold a copy each
--                           (Shared.BrawlClones' `twins`), turned to where yours ends.
-- How far they reach is the server's measure of the town (Shared's BRAWL_GUN_REACH: the GameState
-- attribute Shared's ReachAttr, set on the rows here by Shared's `reach`). A far round is drawn
-- arriving no later than the row's RoundTime (faster, and its streak as much longer); a nova's
-- bolts, a shell and an orb fly at the rows' own far greater speeds.
-- Cheap by construction: everything seen or heard is one of a fixed number of instances made once
-- and used again (CAPS below), parked far overhead between uses and moved in one
-- workspace:BulkMoveTo a frame. With every pool in use a new effect is simply not drawn. Nothing is
-- made per shot, the frame's step runs only while something is in the air or burning, and the
-- lot (the folder workspace.BrawlGunsFx) is destroyed when the brawl ends or the server says
-- "clear". The sounds are the game's own (Shared.Sounds), pitched: no new asset.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local BG = require(ReplicatedStorage.Shared.CareerBrawlGuns)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a wearer's clones fire these too)
local Gun = require(script.Parent.Parent.Parent.Gun)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: what a round leaves in the air)

local BrawlGuns = {}

local FOLDER = "BrawlGunsFx"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local AWAY = CFrame.new(0, 30000, 0) -- where a pooled part waits between uses
local LATE = 0.6 -- seconds past its time a shell or an orb is kept for the server's word, then dropped
local QUIET = 0.2 -- seconds after a napalm minigun's last tick that its roar stops and its barrels slow
local SPIN = 30 -- radians a second its barrels turn at, firing
local NOVA_CLEAR, NOVA_CLEAR_MINE = 3, 10 -- studs from a nova's middle that its bolts are first drawn: anybody's, yours
-- Shared's BRAWL_GUN_REACH (every gun reaches across the town, and what flies is far faster):
-- studs long a nova's bolt is drawn (at ten times the speed, ten times as long; with Shared's
-- BRAWL_ROUND_SPEED, at three times the speed, three times as long)
local NOVA_TAIL = if BG.Slow then 15 elseif BG.Far then 50 else 5
-- With BRAWL_ROUND_SPEED a bolt is drawn for its first NOVA_SEEN studs and no farther (it hits
-- as far as it ever did: that's the server's sum). A bolt is 0.3 studs thick, a quarter of a
-- pixel by then, and sixty of them in the air for the whole town's width at 600 studs/s would be
-- 1,400 a fighter. This way it's the 430 it was.
local NOVA_SEEN = 900
-- ...and the shell or the orb drawn here can be a frame or a hitch of the network behind the
-- server's when its word comes that it has burst, which at these speeds is many studs short of
-- where. So it flies on to there and bursts on arrival: when it's more than CATCH studs short,
-- and less than CATCH_MOST seconds of flight (farther than that it's simply ended, as it always
-- was).
local CATCH, CATCH_MOST = 6, 0.4
local NEON = Enum.Material.Neon
local C = BG.Colors
local ROW: { [string]: any } = BG.Row
-- (client/Gun's OWN_SHOT_ORIGIN, 2026-12-17: your own shots are drawn from your own gun as you
-- hold it in the frame they're first drawn, not from where the server has you.)
local OWN_ORIGIN: boolean = Gun.OwnShotOrigin == true

local MORE = BG.Far or BG.Faster < 1
local SLOW = BG.Slow == true
-- (The clone ring, Shared.BrawlClones: each of four fighters' clones holds a beam, a glow, a giant
-- beam of its own beside its wearer's.)
local TWINS = if Clones.On then 4 * Clones.Count else 0
-- How many of each there can be at once (four fighters firing one of these each fit inside them).
local CAPS: { [string]: number } = {
	-- (More of some with Shared's BRAWL_GUN_RATE or BRAWL_GUN_REACH, MORE: more are fired, and
	-- what flies the whole town is in the air longer. Nothing is made till it's needed.)
	-- (And more again with Shared's BRAWL_ROUND_SPEED, SLOW: a round is in the air, or drawn in
	-- it, two or three times as long.)
	tracer = if SLOW then 400 elseif MORE then 192 else 128, -- the scatter gun's rounds in the air
	bolt = if SLOW then 1920 elseif MORE then 640 else 320, -- the nova's
	ember = 72, -- the napalm minigun's
	glob = if SLOW then 72 else 40, -- ...and its blasts in the air (Shared's NAPALM_MG_BLASTS)
	swell = 14, -- a blast's swell of flame
	bed = 44, -- the fire a blast leaves, the launcher's patch wide (the server keeps to 10 a fighter)
	shell = if SLOW then 200 elseif MORE then 48 else 20,
	orb = if SLOW then 144 elseif MORE then 56 else 40,
	ball = 10, -- a burst's shell of light
	light = 10,
	arc = 4,
	patch = 36, -- fire left burning (the server keeps to 8 a fighter)
	burn = 6, -- fighters alight
	roar = 5, -- napalm miniguns heard at once
	laser = 8 + TWINS, -- super lasers on at once (a beam a shooter)
	spiral = 5 + TWINS, -- ...and spiral laser miniguns (Shared's BRAWL_SPIRAL_LASER)
	giant = 4 + TWINS, -- the giant laser's beams out at once (Shared's BRAWL_GIANT_LASER: a fighter's are eight seconds apart)...
	charge = 6 + TWINS, -- ...and fighters charging one
}
-- The sounds: Shared.Sounds' key, how many voices take turns, the level, the pitch (low to high),
-- the clip's first seconds only (`cut`: the gun clips hold several shots), how far it carries.
local VOICES: { [string]: any } = {
	FlakFire = { sound = "PistolShot", n = 3, volume = 0.3, low = 0.62, high = 0.72, cut = 1.6, far = 260 },
	FlakBurst = { sound = "CareerBlast", n = 4, volume = 0.3, low = 1.8, high = 2.2, far = 320 },
	Scatter = { sound = "RifleShot", n = 4, volume = 0.15, low = 1.35, high = 1.5, cut = 0.3, far = 220 },
	Nova = { sound = "TeslaCrack", n = 3, volume = 0.36, low = 1.0, high = 1.2, far = 240 },
	NovaOut = { sound = "Swing", n = 3, volume = 0.26, low = 0.55, high = 0.65, far = 200 },
	SeekFire = { sound = "Swing", n = 3, volume = 0.28, low = 1.25, high = 1.45, far = 180 },
	SeekBurst = { sound = "TeslaCrack", n = 4, volume = 0.34, low = 1.9, high = 2.3, far = 240 },
	NapalmPop = { sound = "RifleShot", n = 4, volume = 0.09, low = 0.72, high = 0.82, cut = 0.3, far = 200 },
	-- (A blast's whoomph: the launcher's own, quieter, there being fourteen of them a second.)
	NapalmBurst = { sound = "Swing", n = 4, volume = 0.2, low = 0.4, high = 0.47, far = 220 },
	-- (The super laser reaching its full size, and going out.)
	LaserFire = { sound = "TeslaCrack", n = 3, volume = 0.42, low = 0.5, high = 0.6, far = 360 },
	LaserOut = { sound = "Swing", n = 3, volume = 0.2, low = 0.75, high = 0.9, far = 240 },
	-- (...and the spiral laser minigun's three beams coming on, and going out.)
	SpiralFire = { sound = "TeslaCrack", n = 3, volume = 0.4, low = 0.8, high = 0.95, far = 360 },
	SpiralOut = { sound = "Swing", n = 3, volume = 0.2, low = 1.0, high = 1.2, far = 240 },
	-- (The giant laser going off, heard right across town (`near`: studs it's at its full level
	-- within), and a charge of it lost.)
	GiantFire = { sound = "TeslaCrack", n = 2, volume = 0.9, low = 0.3, high = 0.36, far = 2400, near = 160 },
	GiantBoom = { sound = "CareerBlast", n = 2, volume = 0.75, low = 0.5, high = 0.58, far = 2400, near = 160 },
	GiantLost = { sound = "Swing", n = 2, volume = 0.3, low = 0.36, high = 0.44, far = 220 },
	GiantOut = { sound = "Swing", n = 2, volume = 0.5, low = 0.3, high = 0.36, far = 900 }, -- (one held on, going out)
}
-- A blast of the napalm minigun's (Shared's NAPALM_MG_BLASTS), thinned so a stream of them from
-- every fighter at once stays cheap: all of it (the swell, the gobs, the smoke) for one every
-- BLAST_FULL seconds and the fire alone for the ones between; a flash of light and a whoomph no
-- more often than BLAST_LIGHT and BLAST_HEARD; and at most BED_LIT of the fires they leave carry
-- a light of their own.
local BLAST_FULL = 0.045
local BLAST_LIGHT = 0.1
local BLAST_HEARD = 0.14
local BED_LIT = 6
local BLAST_SWELL = { 0.6, 2.5, 0.3 } -- its swell of flame: studs out at first, at the last, seconds (the launcher's)
local ROAR = { sound = "FlameLoop", volume = 0.3, speed = 0.9, far = 200 } -- (a napalm minigun firing)
-- The super laser's beam (Shared's BRAWL_SUPER_LASER).
local LASER = {
	core = 0.9, -- studs across: its white-hot middle...
	sheath = 1.9, -- ...the colour round that...
	aura = 3.4, -- ...and the faint glow round both
	flow = 2.6, -- the ribbon of glints that streams along it
	-- Your own leaves the gun a few studs from your eye and runs away down your look: you see it
	-- end on, and at its full size it's a wall of colour over whoever it's on. So it's this much
	-- of it (the core, the sheath, the ribbon: in first person, over the shoulder), with no aura
	-- and no bloom at the muzzle; where it ends is drawn whole, as anybody's.
	own = 0.36,
	ownBehind = 0.6,
	thread = 0.1, -- × while it winds up, at first
	out = 0.1, -- seconds it takes to collapse once it's let go
	longest = 2040, -- studs a part may be long (a beam past that keeps its ribbon and its end)
	pulses = 3, -- the bulges racing down it...
	pulseSpeed = 420, -- ...studs a second...
	pulseSpan = 150, -- ...and how far apart they start over
	turn = 24, -- how fast somebody else's swings to where the server has it pointed (a second)
	sparks = 0.07, -- seconds between two sparks off someone it's crossing
	tap = 0.25, -- seconds yours stays on after a click that wasn't a held button (a key, a pad)
	echo = 0.6, -- seconds after yours goes out that the server's word of it is not drawn as another
	skip = 0.5, -- seconds between two looks for who's about (what it never stops on)
	hum = { sound = "TeslaHum", volume = 0.5, mine = 0.28, low = 0.9, high = 2.3, far = 420 },
	sear = { sound = "FlameLoop", volume = 0.4, speed = 1.7, far = 260 },
	fire = "LaserFire", -- (VOICES: it reaches its full size, it goes out)
	gone = "LaserOut",
}
-- The spiral laser minigun's beams (Shared's BRAWL_SPIRAL_LASER): what the super laser's look goes
-- by (above), for this one, and its strands'.
local SPIRAL = {
	core = 0.9, -- (the bulb at its muzzle and the flare where it ends: sized as the super laser's)
	sheath = 1.9,
	aura = 3.4,
	flow = 2.2, -- the ribbon of glints down the middle of the twist
	own = 0.3, -- × your own: every strand's thickness, in first person (you look down the twist)...
	ownBehind = 0.6, -- ...and over the shoulder
	thread = 0.1,
	out = 0.1,
	per = 3, -- Beams to a turn of a strand (each a smooth third of a turn)
	segments = 8, -- ...each drawn in this many straight pieces
	white = 0.26, -- × a strand's thickness: its white-hot middle
	hum = { sound = "TeslaHum", volume = 0.5, mine = 0.28, low = 1.3, high = 2.9, far = 420 },
	sear = { sound = "FlameLoop", volume = 0.4, speed = 2.1, far = 260 },
	fire = "SpiralFire",
	gone = "SpiralOut",
}
-- The giant laser (Shared's BRAWL_GIANT_LASER): its charge and its beam.
local GIANT = {
	core = 0.42, -- × the beam's width across: its white-hot middle...
	sheath = 0.74, -- ...the colour round that...
	aura = 1, -- ...and the faint glow out to the edge that hurts
	flow = 1.08, -- the ribbon of glints that streams along it
	bulb = 0.2, -- the ball of light at the gun (anybody else's: yours would be all you saw)
	thread = 0.12, -- × as it comes on, at first
	longest = 2040, -- studs a part may be long
	pulseSpeed = 1100, -- the bulges racing down it: studs a second...
	pulseSpan = 420, -- ...and how far apart they start over
	gunNear = 14, -- studs: the funnel leaves the gun as you see it, if that's this near where the server has it
	hum = { sound = "TeslaHum", volume = 0.95, mine = 0.6, far = 900 },
	sear = { sound = "FlameLoop", volume = 0.8, speed = 0.55, far = 900 },
	humSpeed = 0.52,
	-- The charge.
	ball = { 0.5, 3.4 }, -- studs across the ball at the muzzle: as the charge begins, full
	ballMine = { 0.2, 0.7 }, -- ...your own (a couple of studs from your eye)
	halo = 2.3, -- × the ball: the halo round it...
	haloMine = 1.7, -- ...and round your own
	well = { 4, 11 }, -- studs across the shell its glints fall in from
	wellMine = { 1.6, 4 },
	gather = 0.32, -- seconds a glint takes to fall in
	out = 0.14, -- seconds it takes to die away
	whine = { sound = "TeslaHum", volume = 0.75, mine = 0.42, low = 0.5, high = 3.1, far = 460 },
	-- Held on (Shared's GIANT_SUSTAINED).
	turn = 24, -- how fast somebody else's swings to where the server has its far end (a second)
	sparks = 0.12, -- seconds between two sparks off someone it's on
	breath = 0.06, -- × its width: how far it swells and sinks while it's on...
	breathSpeed = 7, -- ...radians a second
	-- How clear each of its tubes is (and the round head on each): as it's made, and YOUR OWN while
	-- it's held on, which you look down the middle of for its five seconds: a haze you see the
	-- town and whoever's in it through, not a white disc over your crosshair.
	clear = { core = 0, sheath = 0.56, aura = 0.82, pulse = 0.25 },
	mine = { core = 0.35, sheath = 0.88, aura = 0.95, pulse = 0.93, thin = 0.22 }, -- (thin: × its white middle's width)
}
local LASER_STEP = "BrawlGunsLaser" -- (the render step that draws them, after the camera and the bodies)
local GIANT_STEP = "BrawlGunsGiant" -- (...and the giant laser's charges and beams)

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
-- Everything that's been made, while there's anything: { folder, host, pools, rigs, voices, and
-- what's in use: streaks, shells, orbs, balls, lights, arcs, patches, burns, roars, spins }. nil
-- between brawls.
local fx: any = nil
local conn: RBXScriptConnection? = nil
local spinConns: { RBXScriptConnection } = {}
local laserBound = false
local giantBound = false -- (the giant laser's own render step is bound)
local giantGui: any = nil -- (...your own bar under the crosshair: { gui, holder, word, fill })
local giantUpTold: any = nil -- (Shared's CHARGE_BY_BUTTON: the charge, by when it began, whose button the server's been told came up)
local giantUi: any = nil -- (...and what it's showing once the charge is over: { firedAt, lasts?, total? } or { lostAt })
local laserSkipAt = -10
local laserBodies: { BasePart } = {} -- (every body but yours: who a beam can cross)
local myLaserAt = -10 -- (when your own beam was last on)
local ctx: any = nil
local spheres: { [number]: { Vector3 } } = {}
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- client/Avatar's cinematic view (client/CineView, 2026-12-17: "so we can see the lasers we're
-- shooting"): the frame is drawn from a lens far off to one side, so nothing of yours is by your
-- eye and your own beam, flash and charge are drawn whole, as anybody's. False with its switch off.
local function farView(): boolean
	local A = ctx and ctx.Avatar
	return A ~= nil and A.isCinematic ~= nil and A.isCinematic() == true
end

-- What things are made of ------------------------------------------------------------------------

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function blend(a: Color3, b: Color3, c: Color3?): ColorSequence
	if c then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(0.4, b),
			ColorSequenceKeypoint.new(1, c),
		})
	end
	return ColorSequence.new(a, b)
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

-- A ribbon behind a part: between two marks across it.
local function trail(part: BasePart, half: number, life: number, color: ColorSequence): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, half, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -half, 0)
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = life
	t.Color = color
	t.Transparency = fade(0.15, 1)
	t.WidthScale = fade(1, 0.2)
	t.LightEmission = 0.8
	t.LightInfluence = 0
	t.FaceCamera = true
	t.MinLength = 0.2
	t.Enabled = false
	t.Parent = part
	return t
end

-- client/Trails' GUN_TRAILS, for a bare streak (a part with no table of its own): its ribbon,
-- made the first time that part flies with one. `farTrail` starts it behind `part` as it leaves
-- from `at`.
local farOf: { [BasePart]: any } = {}
local ROUND_RIBBONS = 4 -- every this many of a scatter volley's rounds has one
local NOVA_RIBBONS = 6 -- ...and of a nova's bolts
local function farTrail(part: BasePart, color: Color3, wide: number, life: number, at: CFrame)
	if not Trails.On then
		return
	end
	local h = farOf[part]
	if not h then
		h = Trails.behind(part, color, wide, life)
		farOf[part] = h
	end
	part.CFrame = at -- (a bare streak is still parked till the step moves it: its ribbon starts here)
	Trails.wake(h)
end

-- Flames standing on a mark: what a patch and a fighter alight are made of.
local function flames(a: Attachment, size: number, rate: number, wide: number): ParticleEmitter
	return emitter(a, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
		Size = fade(size, size * 0.2),
		Transparency = fade(0.1, 1),
		Lifetime = NumberRange.new(0.45, 0.85),
		Speed = NumberRange.new(3, 6.5),
		SpreadAngle = Vector2.new(wide, wide),
		Acceleration = Vector3.new(0, 5, 0),
		Rotation = NumberRange.new(-20, 20),
		LightEmission = 0.9,
		Rate = rate,
		Enabled = false,
	})
end

-- Flames off the whole of a bed (a part: server/Flame's own for a patch, so a fire of the napalm
-- minigun's stands as wide as the launcher's).
local function bedFlames(part: BasePart, rate: number, size: number, life: number): ParticleEmitter
	return emitter(part, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
		Size = fade(size, size * 0.25),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.2, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(life * 0.6, life),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(18, 18),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 5, 0),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
		Rate = rate,
		Enabled = false,
	})
end

local FLASH_MINE, FLASH_THEIRS = fade(0.42, 0), fade(1.4, 0) -- (a muzzle's flash: yours, anybody else's)

-- The pooled things: made when there's none free, up to CAPS of each. (One with a trail is a
-- table with its `part` and `trail`; a bare streak is the part itself.)
local MAKE: { [string]: (s: any) -> any } = {}

function MAKE.tracer(s: any): any
	local p = newPart("Tracer", Vector3.new(0.22, 0.22, 8), C.Tracer, NEON)
	p.Parent = s.folder
	return p
end

function MAKE.bolt(s: any): any
	local p = newPart("Bolt", Vector3.new(0.3, 0.3, 5), C.NovaGlow:Lerp(C.Nova, 0.3), NEON)
	p.Parent = s.folder
	return p
end

function MAKE.ember(s: any): any
	local p = newPart("Ember", Vector3.new(0.46, 0.46, 3.2), C.Napalm:Lerp(C.NapalmDeep, 0.35), NEON)
	local t = trail(p, 0.4, 0.14, blend(C.Napalm, C.NapalmDeep))
	p.Parent = s.folder
	return { part = p, trail = t }
end

-- A blast of the napalm minigun's in the air (Shared's NAPALM_MG_BLASTS): a ball of burning napalm
-- wrapped in its own flames, as the launcher's glob is.
function MAKE.glob(s: any): any
	local p = newPart("Glob", Vector3.new(1.3, 1.3, 1.3), C.Napalm:Lerp(C.NapalmCore, 0.4), NEON, Enum.PartType.Ball)
	local t = trail(p, 0.62, 0.16, blend(C.NapalmCore, C.Napalm, C.NapalmDeep))
	local wrap = emitter(p, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm),
		Size = fade(2.1, 0.7),
		Transparency = fade(0.15, 1),
		Lifetime = NumberRange.new(0.1, 0.2),
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		LockedToPart = true,
		Rate = 36,
		Enabled = false,
	})
	p.Parent = s.folder
	return { part = p, trail = t, wrap = wrap, far = Trails.behind(p, C.Napalm, 3, 0.8) }
end

-- ...its swell of flame as it bursts...
function MAKE.swell(s: any): any
	local p = newPart("Swell", Vector3.one, C.Napalm, NEON, Enum.PartType.Ball)
	p.Parent = s.folder
	return p
end

-- ...and the fire it leaves: a bed the launcher's patch wide with flames off the whole of it, a
-- few tall ones, embers, and a light over it (lit for BED_LIT of them at the most).
function MAKE.bed(s: any): any
	local p = newPart("FireBed", Vector3.new(3.2, 0.6, 3.2), Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	local up = Instance.new("Attachment")
	up.Position = Vector3.new(0, 2.5, 0)
	up.Parent = p
	local light = Instance.new("PointLight")
	light.Color = C.Napalm
	light.Range = 26
	light.Brightness = 1.8
	light.Shadows = false
	light.Enabled = false
	light.Parent = up
	local bed = {
		part = p,
		light = light,
		lit = false,
		fire = bedFlames(p, 24, 2.4, 1.2),
		tongues = bedFlames(p, 7, 3.6, 1.5),
		sparks = emitter(p, {
			Texture = SPARKLE,
			Color = ColorSequence.new(C.NapalmCore),
			Size = fade(0.16, 0.04),
			Lifetime = NumberRange.new(1.2, 2.4),
			Speed = NumberRange.new(3, 7),
			SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, 2, 0),
			Drag = 1,
			Rate = 4,
			Enabled = false,
		}),
	}
	p.Parent = s.folder
	return bed
end

function MAKE.shell(s: any): any
	local p = newPart("Shell", Vector3.new(0.7, 0.7, 0.7), C.Flak, NEON, Enum.PartType.Ball)
	local t = trail(p, 0.32, 0.22, blend(C.FlakCore, C.Flak, Color3.fromRGB(110, 100, 96)))
	p.Parent = s.folder
	return { part = p, trail = t, far = Trails.behind(p, C.Flak) }
end

function MAKE.orb(s: any): any
	local p = newPart("Orb", Vector3.new(1.6, 1.6, 1.6), C.Seeker, NEON, Enum.PartType.Ball)
	local t = trail(p, 0.65, 0.4, blend(C.SeekerCore, C.Seeker))
	local wake = emitter(p, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.SeekerCore),
		Size = fade(0.6, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(0, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 26,
		Enabled = false,
	})
	p.Parent = s.folder
	return { part = p, trail = t, wake = wake, far = Trails.behind(p, C.Seeker, 4, 1.1) }
end

function MAKE.ball(s: any): any
	local p = newPart("Burst", Vector3.one, C.Flak, Enum.Material.ForceField, Enum.PartType.Ball)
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

-- A bolt of lightning in six corners: a core and a glow between each two.
function MAKE.arc(s: any): any
	local atts: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, 6 do
		atts[i] = pin(s, "Arc")
	end
	for i = 1, 5 do
		for _, wide in { false, true } do
			local b = Instance.new("Beam")
			b.Attachment0 = atts[i]
			b.Attachment1 = atts[i + 1]
			b.Color = ColorSequence.new(if wide then C.Seeker else C.SeekerCore)
			b.Width0 = if wide then 1.2 else 0.28
			b.Width1 = b.Width0
			b.Transparency = NumberSequence.new(if wide then 0.7 else 0)
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Brightness = 3
			b.FaceCamera = true
			b.Segments = 1
			b.Enabled = false
			b.Parent = s.host
			table.insert(beams, b)
		end
	end
	return { atts = atts, beams = beams }
end

-- A patch of fire: flames on a mark, and embers off them.
function MAKE.patch(s: any): any
	local a = pin(s, "Patch")
	return {
		att = a,
		fire = flames(a, 2.6, 20, 22),
		sparks = emitter(a, {
			Texture = SPARKLE,
			Color = ColorSequence.new(C.NapalmCore),
			Size = fade(0.22, 0),
			Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(4, 9),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 3, 0),
			Drag = 1,
			Rate = 6,
			Enabled = false,
		}),
	}
end

-- A fighter alight: flames that go where they go.
function MAKE.burn(s: any): any
	local a = pin(s, "Alight")
	return { att = a, fire = flames(a, 2.2, 30, 70) }
end

-- A napalm minigun's roar while it fires.
function MAKE.roar(s: any): any
	local id = Sounds[ROAR.sound]
	local a = pin(s, "Roar")
	local snd = Instance.new("Sound")
	snd.Name = "Roar"
	snd.SoundId = if typeof(id) == "string" then id else ""
	snd.Looped = true
	snd.Volume = ROAR.volume
	snd.PlaybackSpeed = ROAR.speed
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 12
	snd.RollOffMaxDistance = ROAR.far
	snd.Parent = a
	return { att = a, sound = snd }
end

-- A beam's rig: everything a super laser's is made of, parked till it's on, in `white` (its
-- middle) and `color`, with the sounds of `look` (LASER, SPIRAL). `tubes`: with the beam itself,
-- the super laser's three tubes and the bulges down them (the spiral laser minigun has its
-- strands for that: `helix`).
local function laserRig(s: any, white: Color3, color: Color3, look: any, tubes: boolean): any
	local parts: { BasePart } = {} -- (every part of it: parked together when it's put away)
	local function tube(name: string, c: Color3, clear: number): Part
		local p = newPart(name, Vector3.one, c, NEON, Enum.PartType.Cylinder)
		p.Transparency = clear
		p.Parent = s.folder
		table.insert(parts, p)
		return p
	end
	local function orb(name: string, c: Color3, clear: number): Part
		local p = newPart(name, Vector3.one, c, NEON, Enum.PartType.Ball)
		p.Transparency = clear
		p.Parent = s.folder
		table.insert(parts, p)
		return p
	end
	local function loop(def: any, on: Attachment): Sound
		local id = Sounds[def.sound]
		local snd = Instance.new("Sound")
		snd.Name = def.sound
		snd.SoundId = if typeof(id) == "string" then id else ""
		snd.Looped = true
		snd.Volume = def.volume
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 14
		snd.RollOffMaxDistance = def.far
		snd.Parent = on
		return snd
	end
	local from = pin(s, "LaserFrom")
	local to = pin(s, "LaserTo")
	local flow = Instance.new("Beam")
	flow.Name = "LaserFlow"
	flow.Attachment0 = from
	flow.Attachment1 = to
	flow.Texture = SPARKLE
	flow.TextureMode = Enum.TextureMode.Wrap
	flow.TextureLength = 7
	flow.TextureSpeed = 9
	flow.Color = blend(white, color)
	flow.Transparency = NumberSequence.new(0.1)
	flow.LightEmission = 1
	flow.LightInfluence = 0
	flow.FaceCamera = true
	flow.Segments = 1
	flow.Enabled = false
	flow.Parent = s.host
	local function light(on: Attachment, range: number, bright: number): PointLight
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = range
		l.Brightness = bright
		l.Shadows = false
		l.Enabled = false
		l.Parent = on
		return l
	end
	local pulses = {}
	if tubes then
		for i = 1, LASER.pulses do
			pulses[i] = tube("LaserPulse", white, 0.25)
		end
	end
	return {
		parts = parts,
		core = if tubes then tube("LaserCore", white, 0) else nil,
		sheath = if tubes then tube("LaserSheath", color, 0.6) else nil,
		aura = if tubes then tube("LaserAura", color, 0.87) else nil,
		pulses = pulses,
		bulb = orb("LaserBulb", white, 0),
		bloom = orb("LaserBloom", color, 0.6),
		flare = orb("LaserFlare", white, 0),
		flareBloom = orb("LaserFlareBloom", color, 0.62),
		from = from,
		to = to,
		flow = flow,
		fromLight = light(from, 16, 2),
		toLight = light(to, 24, 3),
		-- (Winding up: glints gathering at the muzzle.)
		charge = emitter(from, {
			Texture = SPARKLE,
			Color = blend(white, color),
			Size = fade(0.5, 0),
			Lifetime = NumberRange.new(0.12, 0.25),
			Speed = NumberRange.new(3, 9),
			SpreadAngle = Vector2.new(180, 180),
			Rate = 60,
			Enabled = false,
		}),
		-- (Where it ends on something: sparks thrown off, and what it's burning smoking.)
		sparks = emitter(to, {
			Texture = SPARKLE,
			Color = blend(white, color),
			Size = fade(0.9, 0),
			Lifetime = NumberRange.new(0.2, 0.5),
			Speed = NumberRange.new(18, 42),
			SpreadAngle = Vector2.new(180, 180),
			Drag = 3,
			Acceleration = Vector3.new(0, -30, 0),
			Rate = 70,
			Enabled = false,
		}),
		smoke = emitter(to, {
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(52, 44, 52)),
			Size = fade(1.4, 5),
			Transparency = fade(0.5, 1),
			Lifetime = NumberRange.new(0.8, 1.5),
			Speed = NumberRange.new(2, 5),
			SpreadAngle = Vector2.new(60, 60),
			Acceleration = Vector3.new(0, 4, 0),
			LightEmission = 0,
			LightInfluence = 1,
			Rate = 10,
			Enabled = false,
		}),
		hum = loop(look.hum, from),
		sear = loop(look.sear, to),
	}
end

function MAKE.laser(s: any): any
	return laserRig(s, C.LaserCore, C.Laser, LASER, true)
end

-- A mark's frame at `pos` with its X down `way`: what a Beam bends along (out of its first mark
-- down that mark's X, into its second down that one's).
local function bent(pos: Vector3, way: Vector3): CFrame
	local x = way.Unit
	local y = x:Cross(Vector3.zAxis)
	return CFrame.fromMatrix(pos, x, if y.Magnitude > 0.001 then y.Unit else Vector3.yAxis)
end

-- The spiral laser minigun's twist (Shared's BRAWL_SPIRAL_LASER; its shape is Shared's
-- spiralNode): one unseen part, put at the muzzle and turned every frame, and on it each strand
-- from the gun to the far end of the row's Range as Beams between marks that never move: SPIRAL.per
-- of them a turn, each bent by where the strand is going at its two ends, a ribbon of the colour
-- and a white-hot one down its middle. A strand is as long as it's drawn by how many of its Beams
-- are on, and one more (`tip`) from the last of those to where it ends.
local function helix(s: any, row: any): any
	local sp = row.Spiral
	local part = newPart("SpiralTwist", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
	part.Transparency = 1
	part.Parent = s.folder
	local per = SPIRAL.per
	local count = math.max(1, math.ceil(BG.spiralTurns(sp, row.Range) * per))
	local function ribbon(a0: Attachment, a1: Attachment, white: boolean): Beam
		local b = Instance.new("Beam")
		b.Name = if white then "StrandCore" else "Strand"
		b.Attachment0 = a0
		b.Attachment1 = a1
		b.Color = ColorSequence.new(if white then C.SpiralCore else C.Spiral)
		b.Transparency = NumberSequence.new(if white then 0 else 0.08)
		-- (The colour laid over what's behind it, not only added to it: gold against a day's sky
		-- as against the night; its middle all light.)
		b.LightEmission = if white then 1 else 0.35
		b.LightInfluence = 0
		b.Brightness = if white then 2 else 2.2
		b.ZOffset = if white then 0.1 else 0
		b.FaceCamera = true
		b.Segments = SPIRAL.segments
		b.Enabled = false
		b.Parent = part
		return b
	end
	local strands = table.create(sp.Beams)
	for i = 0, sp.Beams - 1 do
		local nodes: { Attachment } = table.create(count + 1)
		local pull: { number } = table.create(count + 1) -- (how far a Beam is bent out of each mark)
		local wide: { number } = table.create(count + 1) -- (how thick the strand is there)
		for j = 0, count do
			local pos, way, d = BG.spiralNode(sp, i, j / per)
			local a = Instance.new("Attachment")
			a.Name = "Twist"
			a.CFrame = bent(pos, way)
			a.Parent = part
			nodes[j + 1] = a
			pull[j + 1] = way.Magnitude / (3 * per)
			wide[j + 1] = sp.Thick * BG.spiralRadius(sp, d) / sp.Radius
		end
		local glow: { Beam } = table.create(count)
		local white: { Beam } = table.create(count)
		for j = 1, count do
			for _, hot in { false, true } do
				local b = ribbon(nodes[j], nodes[j + 1], hot)
				b.CurveSize0 = pull[j]
				b.CurveSize1 = pull[j + 1]
				if hot then
					white[j] = b
				else
					glow[j] = b
				end
			end
		end
		local tip = Instance.new("Attachment")
		tip.Name = "TwistEnd"
		tip.Parent = part
		strands[i + 1] = {
			nodes = nodes,
			pull = pull,
			wide = wide,
			glow = glow,
			white = white,
			tip = tip,
			tipGlow = ribbon(nodes[1], tip, false),
			tipWhite = ribbon(nodes[1], tip, true),
			-- (Where a strand ends on something: sparks thrown off.)
			sparks = emitter(tip, {
				Texture = SPARKLE,
				Color = blend(C.SpiralCore, C.Spiral),
				Size = fade(0.8, 0),
				Lifetime = NumberRange.new(0.2, 0.45),
				Speed = NumberRange.new(16, 38),
				SpreadAngle = Vector2.new(180, 180),
				Drag = 3,
				Acceleration = Vector3.new(0, -30, 0),
				Rate = 45,
				Enabled = false,
			}),
		}
	end
	return { part = part, strands = strands, count = count, cut = 0, scale = -1 }
end

-- ...every strand `scale` of its thickness (your own is thinner: SPIRAL.own). Only when that changes.
local function helixScale(h: any, scale: number)
	if h.scale == scale then
		return
	end
	h.scale = scale
	for _, st in h.strands do
		for j = 1, h.count do
			local w0, w1 = st.wide[j] * scale, st.wide[j + 1] * scale
			st.glow[j].Width0 = w0
			st.glow[j].Width1 = w1
			st.white[j].Width0 = w0 * SPIRAL.white
			st.white[j].Width1 = w1 * SPIRAL.white
		end
	end
end

-- ...put away: nothing of it on.
local function helixOff(h: any)
	for _, st in h.strands do
		for j = 1, h.cut do
			st.glow[j].Enabled = false
			st.white[j].Enabled = false
		end
		st.tipGlow.Enabled = false
		st.tipWhite.Enabled = false
		st.tipGlow.Attachment0 = st.nodes[1]
		st.tipWhite.Attachment0 = st.nodes[1]
		st.sparks.Enabled = false
	end
	h.cut = 0
	h.part.CFrame = AWAY
end

-- ...drawn from `from` down `dir` for `len` studs, `spin` turns round (Shared's spiralSpin).
-- `sparks`: its strands end on something.
local function helixDraw(h: any, sp: any, from: Vector3, dir: Vector3, len: number, spin: number, sparks: boolean)
	h.part.CFrame = (BG.aimFrame(dir) + from) * CFrame.Angles(0, 0, -spin * 2 * math.pi)
	local per = SPIRAL.per
	local u = BG.spiralTurns(sp, len)
	local whole = math.clamp(math.floor(u * per), 0, h.count - 1) -- (whole Beams of a strand before its end)
	if whole ~= h.cut then
		for _, st in h.strands do
			for j = math.min(whole, h.cut) + 1, math.max(whole, h.cut) do
				st.glow[j].Enabled = j <= whole
				st.white[j].Enabled = j <= whole
			end
			st.tipGlow.Attachment0 = st.nodes[whole + 1]
			st.tipWhite.Attachment0 = st.nodes[whole + 1]
		end
		h.cut = whole
	end
	local rest = u - whole / per -- (turns from the last mark to its end)
	for i, st in h.strands do
		local pos, way, d = BG.spiralNode(sp, i - 1, u)
		st.tip.CFrame = bent(pos, way)
		local pull0 = st.pull[whole + 1] * rest * per
		local pull1 = way.Magnitude / 3 * rest
		local w0 = st.wide[whole + 1] * h.scale
		local w1 = sp.Thick * BG.spiralRadius(sp, d) / sp.Radius * h.scale
		local on = rest > 0.001
		st.tipGlow.CurveSize0 = pull0
		st.tipGlow.CurveSize1 = pull1
		st.tipGlow.Width0 = w0
		st.tipGlow.Width1 = w1
		st.tipGlow.Enabled = on
		st.tipWhite.CurveSize0 = pull0
		st.tipWhite.CurveSize1 = pull1
		st.tipWhite.Width0 = w0 * SPIRAL.white
		st.tipWhite.Width1 = w1 * SPIRAL.white
		st.tipWhite.Enabled = on
		st.sparks.Enabled = sparks
	end
end

function MAKE.spiral(s: any): any
	local r = laserRig(s, C.SpiralCore, C.Spiral, SPIRAL, false)
	r.helix = helix(s, ROW.BrawlSpiral)
	return r
end

-- The giant laser's beam (Shared's BRAWL_GIANT_LASER): the super laser's rig in its own colours,
-- its three tubes far fatter, and a funnel of three ribbons from the gun to where they begin.
function MAKE.giant(s: any): any
	local r = laserRig(s, C.GiantCore, C.Giant, GIANT, true)
	r.sheath.Transparency = 0.56
	r.aura.Transparency = 0.82
	-- (Where the tubes begin, a round head on each: seen from the gun, down the beam, that's what
	-- there is of it to see, and from the side it's where the funnel becomes the beam.)
	r.heads = {}
	for _, def in
		{
			{ "GiantHead", C.GiantCore, 0, GIANT.core },
			{ "GiantHeadSheath", C.Giant, 0.56, GIANT.sheath },
			{ "GiantHeadAura", C.Giant, 0.82, GIANT.aura },
		}
	do
		local p = newPart(def[1], Vector3.one, def[2], NEON, Enum.PartType.Ball)
		p.Transparency = def[3]
		p.Parent = s.folder
		table.insert(r.parts, p)
		table.insert(r.heads, { part = p, share = def[4] })
	end
	r.mouth = pin(s, "GiantMouth") -- (where it has opened out: the tubes begin)
	r.near = pin(s, "GiantNear") -- (the point of it nearest whoever's listening)
	r.flow.Attachment0 = r.mouth
	r.flow.TextureLength = 46
	r.flow.TextureSpeed = 7
	r.flow.Transparency = NumberSequence.new(0.35)
	r.hum.Parent = r.near
	r.hum.RollOffMinDistance = 70
	r.hum.PlaybackSpeed = GIANT.humSpeed
	r.sear.Parent = r.near
	r.sear.RollOffMinDistance = 70
	r.sear.PlaybackSpeed = GIANT.sear.speed
	r.fromLight.Range = 60
	r.toLight.Range = 60
	r.sparks.Size = fade(3.2, 0)
	r.sparks.Speed = NumberRange.new(40, 110)
	r.sparks.Lifetime = NumberRange.new(0.4, 0.9)
	r.sparks.Rate = 120
	r.smoke.Size = fade(6, 18)
	r.smoke.Rate = 16
	local function ribbon(name: string, color: Color3, clear: number, lit: number, z: number): Beam
		local b = Instance.new("Beam")
		b.Name = name
		b.Attachment0 = r.from
		b.Attachment1 = r.mouth
		b.Color = ColorSequence.new(color)
		b.Transparency = NumberSequence.new(clear)
		b.LightEmission = lit
		b.LightInfluence = 0
		b.Brightness = 2
		b.FaceCamera = true
		b.Segments = 1
		b.ZOffset = z
		b.Enabled = false
		b.Parent = s.host
		return b
	end
	-- (The coloured ones not all additive: on a day sky an additive blue is white.)
	r.cone = {
		{ beam = ribbon("GiantConeAura", C.Giant, 0.8, 0.4, 0), share = GIANT.aura },
		{ beam = ribbon("GiantConeSheath", C.Giant, 0.45, 0.4, 0.1), share = GIANT.sheath },
		{ beam = ribbon("GiantConeCore", C.GiantCore, 0.05, 1, 0.2), share = GIANT.core },
	}
	return r
end

-- A giant laser charging: a ball at the muzzle in a halo, glints falling into it from an unseen
-- shell round it, a light, and its whine.
function MAKE.charge(s: any): any
	local ball = newPart("GiantCharge", Vector3.one, C.GiantCore, NEON, Enum.PartType.Ball)
	local halo = newPart("GiantChargeHalo", Vector3.one, C.Giant, NEON, Enum.PartType.Ball)
	halo.Transparency = 0.7
	local well = newPart("GiantChargeWell", Vector3.one, C.Giant, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
	well.Transparency = 1
	local glints = emitter(well, {
		Texture = SPARKLE,
		Color = blend(C.Giant, C.GiantCore),
		Size = fade(0.2, 0.55),
		Lifetime = NumberRange.new(GIANT.gather),
		Speed = NumberRange.new(6),
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		LockedToPart = true,
		Rate = 30,
		Enabled = false,
	})
	for _, p in { ball, halo, well } do
		p.Parent = s.folder
	end
	local att = pin(s, "GiantChargeAt")
	local light = Instance.new("PointLight")
	light.Color = C.Giant
	light.Shadows = false
	light.Enabled = false
	light.Parent = att
	local id = Sounds[GIANT.whine.sound]
	local whine = Instance.new("Sound")
	whine.Name = "GiantWhine"
	whine.SoundId = if typeof(id) == "string" then id else ""
	whine.Looped = true
	whine.Volume = 0
	whine.RollOffMode = Enum.RollOffMode.InverseTapered
	whine.RollOffMinDistance = 26
	whine.RollOffMaxDistance = GIANT.whine.far
	whine.Parent = att
	return {
		parts = { ball, halo, well },
		ball = ball,
		halo = halo,
		well = well,
		glints = glints,
		att = att,
		light = light,
		whine = whine,
	}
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
					Size = fade(1.4, 0),
					Lifetime = NumberRange.new(0.04, 0.1),
					Speed = NumberRange.new(8, 22),
					SpreadAngle = Vector2.new(24, 24),
				}),
			}
		end,
	},
	Spark = {
		n = 10,
		make = function(s: any): any
			local a = pin(s, "Spark")
			return {
				att = a,
				sparks = emitter(a, {
					Texture = SPARKLE,
					Size = fade(0.55, 0),
					Lifetime = NumberRange.new(0.12, 0.3),
					Speed = NumberRange.new(8, 22),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 4,
				}),
			}
		end,
	},
	-- (A lick of fire where a napalm round lands.)
	Lick = {
		n = 8,
		make = function(s: any): any
			local a = pin(s, "Lick")
			return {
				att = a,
				fire = emitter(a, {
					Texture = FIRE,
					Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
					Size = fade(1.9, 0.3),
					Transparency = fade(0.1, 1),
					Lifetime = NumberRange.new(0.18, 0.36),
					Speed = NumberRange.new(4, 12),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
					LightEmission = 0.9,
				}),
			}
		end,
	},
	-- (A blast of the napalm minigun's going off, Shared's NAPALM_MG_BLASTS: the launcher's burst.)
	Blast = {
		n = 12,
		make = function(s: any): any
			local a = pin(s, "NapalmBlast")
			return {
				att = a,
				fire = emitter(a, {
					Texture = FIRE,
					Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
					Size = fade(2.6, 0.5),
					Transparency = fade(0.05, 1),
					Lifetime = NumberRange.new(0.3, 0.7),
					Speed = NumberRange.new(5, 12),
					SpreadAngle = Vector2.new(75, 75),
					Acceleration = Vector3.new(0, 9, 0),
					Drag = 2.5,
					RotSpeed = NumberRange.new(-120, 120),
					Rotation = NumberRange.new(0, 360),
				}),
				-- (Burning gobs of it thrown out, falling back.)
				gobs = emitter(a, {
					Texture = FIRE,
					Color = blend(C.Napalm, C.NapalmDeep),
					Size = fade(0.8, 0.3),
					Transparency = fade(0.1, 0.9),
					Lifetime = NumberRange.new(0.6, 1.1),
					Speed = NumberRange.new(12, 22),
					SpreadAngle = Vector2.new(60, 60),
					Acceleration = Vector3.new(0, -workspace.Gravity * 0.35, 0),
					Drag = 0.6,
				}),
				smoke = emitter(a, {
					Texture = SMOKE,
					Color = ColorSequence.new(Color3.fromRGB(44, 40, 38)),
					Size = fade(1.5, 5.5),
					Transparency = fade(0.45, 1),
					Lifetime = NumberRange.new(1.2, 2.2),
					Speed = NumberRange.new(1.5, 4),
					SpreadAngle = Vector2.new(50, 50),
					Acceleration = Vector3.new(0, 3, 0),
					Drag = 1.2,
					LightEmission = 0,
					LightInfluence = 1,
				}),
			}
		end,
	},
	Flak = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "FlakBurst")
			return {
				att = a,
				smoke = emitter(a, {
					Texture = SMOKE,
					Color = blend(Color3.fromRGB(150, 140, 136), Color3.fromRGB(64, 60, 60)),
					Size = fade(3, 8.5),
					Transparency = fade(0.3, 1),
					Lifetime = NumberRange.new(0.7, 1.3),
					Speed = NumberRange.new(3, 9),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 2,
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-40, 40),
					LightEmission = 0.15,
					LightInfluence = 0.25,
				}),
				fire = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.FlakCore, C.Flak),
					Size = fade(5.5, 1),
					Lifetime = NumberRange.new(0.12, 0.22),
					Speed = NumberRange.new(2, 9),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
				}),
				shrapnel = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.FlakCore, C.Flak),
					Size = fade(0.45, 0),
					Lifetime = NumberRange.new(0.35, 0.7),
					Speed = NumberRange.new(35, 70),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 2.5,
					Acceleration = Vector3.new(0, -30, 0),
				}),
			}
		end,
	},
	Seek = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "SeekBurst")
			return {
				att = a,
				ring = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.SeekerCore, C.Seeker),
					Size = fade(0.85, 0),
					Lifetime = NumberRange.new(0.25, 0.5),
					Speed = NumberRange.new(14, 26),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 3,
				}),
				core = emitter(a, {
					Texture = SPARKLE,
					Color = ColorSequence.new(C.SeekerCore),
					Size = fade(4.5, 0),
					Lifetime = NumberRange.new(0.1, 0.18),
					Speed = NumberRange.new(0, 2),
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
		streaks = {},
		shells = {},
		orbs = {},
		balls = {},
		lights = {},
		arcs = {},
		patches = {}, -- the server's id → { patch, untilT }
		burns = {}, -- a fighter's root → { burn, untilT }
		roars = {}, -- a shooter (or "nobody") → { roar, last }
		spins = {}, -- a shooter → { motor, angle, speed, last }
		lasers = {}, -- a shooter → their super laser's beam (the section of that name)
		charges = {}, -- a shooter → their giant laser's charge (the section of that name)...
		giants = {}, -- ...and the giant beams that are out
		tracers = 0,
		lit = 0, -- (how many of the napalm minigun's fires carry a light: BED_LIT at the most)
		blastAt = -1, -- (when a blast last got all of its look, its light, its sound)
		blastLit = -1,
		blastHeard = -1,
	}
	return fx
end

-- Everything gone: the brawl's over (or the server dropped what was in the air).
local function shut()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	for _, c in spinConns do
		c:Disconnect()
	end
	table.clear(spinConns)
	if laserBound then
		laserBound = false
		RunService:UnbindFromRenderStep(LASER_STEP)
	end
	if giantBound then
		giantBound = false
		RunService:UnbindFromRenderStep(GIANT_STEP)
	end
	giantUi = nil
	if giantGui then
		giantGui.holder.Visible = false
	end
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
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

-- Effects ----------------------------------------------------------------------------------------

local step: (dt: number) -> ()

local function wake()
	if not conn then
		conn = RunService.RenderStepped:Connect(function(dt)
			step(dt)
		end)
	end
end

local function sound(s: any, name: string, at: Vector3)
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
		snd.RollOffMinDistance = def.near or 14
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
	voice.sound.PlaybackSpeed = rng:NextNumber(def.low, def.high)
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

-- A shell of light out from `at`: `r0` studs to `r1` over `life`, fading as it goes.
-- (`pool`, `clear`: which pooled ball and how clear it is at first: a burst's shell of light, or
-- "swell", a napalm blast's swell of flame.)
local function ball(
	s: any,
	at: Vector3,
	color: Color3,
	r0: number,
	r1: number,
	life: number,
	pool: string?,
	clear: number?
)
	local from = pool or "ball"
	local p = take(s, from)
	if not p then
		return
	end
	local c0 = clear or 0.1
	p.Color = color
	p.Size = Vector3.one * (r0 * 2)
	p.Transparency = c0
	p.CFrame = CFrame.new(at)
	table.insert(s.balls, { part = p, t0 = os.clock(), life = life, r0 = r0, r1 = r1, pool = from, clear = c0 })
	wake()
end

-- The corners of arc `a` laid from `from` to `to`, each off the line a little.
local function lay(a: any, from: Vector3, to: Vector3)
	local d = to - from
	local len = d.Magnitude
	local dir = if len > 0.01 then d / len else Vector3.yAxis
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local up = side:Cross(dir).Unit
	local n = #a.atts
	for i, att in a.atts do
		local p = from + d * ((i - 1) / (n - 1))
		if i > 1 and i < n then
			local turn = rng:NextNumber(0, math.pi * 2)
			p += (side * math.cos(turn) + up * math.sin(turn)) * rng:NextNumber(0.3, 1) * math.min(len * 0.08, 3)
		end
		att.WorldPosition = p
	end
end

local function arc(s: any, from: Vector3, to: Vector3)
	local a = take(s, "arc")
	if not a then
		return
	end
	lay(a, from, to)
	for _, b in a.beams do
		b.Enabled = true
	end
	table.insert(s.arcs, { arc = a, t0 = os.clock(), life = 0.2, from = from, to = to, again = false })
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
	land: ((s: any, at: Vector3) -> ())?
): BasePart?
	local item = take(s, pool)
	if not item then
		return nil
	end
	local part: BasePart = if typeof(item) == "Instance" then item else item.part
	local rot = facing(dir)
	if BG.Far and typeof(item) == "Instance" and math.abs(part.Size.Z - tail) > 0.01 then
		-- (Shared's BRAWL_GUN_REACH: a bare streak is as long as it's drawn fast.)
		part.Size = Vector3.new(part.Size.X, part.Size.Y, tail)
	end
	if typeof(item) ~= "Instance" then
		part.CFrame = rot + from
		item.trail:Clear()
		item.trail.Enabled = true
		if item.wrap then
			item.wrap.Enabled = true
		end
		Trails.wake(item.far)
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
	return part
end

-- A player's minigun `id` firing: its barrels turning (the held model's Motor6D, Shared's Spin),
-- for QUIET seconds past the last word of it. `turns`: not freely at SPIN but this many turns a
-- second by the server's clock (the spiral laser minigun's: its barrels where its twist is).
local function barrels(s: any, shooter: any, id: string, turns: number?)
	local now = os.clock()
	local c = if typeof(shooter) == "Instance" and shooter:IsA("Player") then shooter.Character else nil
	local held = c and c:FindFirstChild("Held" .. id)
	local motor = held and held:FindFirstChild(BG.Spin, true)
	if motor and motor:IsA("Motor6D") then
		local spin = s.spins[shooter]
		if not spin then
			spin = { angle = 0, speed = 0 }
			s.spins[shooter] = spin
		end
		spin.motor = motor
		spin.last = now
		spin.turns = turns
		if #spinConns == 0 then
			-- (A Motor6D's Transform only counts set before physics, and is set again after it over
			-- whatever else posed the body this frame: client Career/Packs' rotor.)
			table.insert(
				spinConns,
				RunService.Stepped:Connect(function(_, dt)
					local live = fx
					local t = os.clock()
					for who, k2 in if live then live.spins else {} do
						local firing = t - k2.last < QUIET
						local want = if not firing then 0 elseif k2.turns then k2.turns * math.pi * 2 else SPIN
						k2.speed += (want - k2.speed) * math.min(1, dt * 6)
						if not k2.motor.Parent or (want == 0 and k2.speed < 0.4) then
							live.spins[who] = nil
						else
							if firing and k2.turns then
								-- (Where the twist is: the server's clock. Shared's spiralSpin.)
								k2.speed = want
								k2.angle = (workspace:GetServerTimeNow() * k2.turns % 1) * math.pi * 2
							else
								k2.angle = (k2.angle + k2.speed * dt) % (math.pi * 2)
							end
							k2.motor.Transform = CFrame.Angles(k2.angle, 0, 0)
						end
					end
					if not live or not next(live.spins) then
						for _, c2 in spinConns do
							c2:Disconnect()
						end
						table.clear(spinConns)
					end
				end)
			)
			table.insert(
				spinConns,
				RunService.Heartbeat:Connect(function()
					for _, k2 in if fx then fx.spins else {} do
						if k2.motor.Parent then
							k2.motor.Transform = CFrame.Angles(k2.angle, 0, 0)
						end
					end
				end)
			)
		end
	end
end

-- A napalm minigun firing at `at`: its roar kept going, and (a player's) its barrels turning.
local function roar(s: any, shooter: any, at: Vector3)
	local key = if typeof(shooter) == "Instance" then shooter else "nobody"
	local now = os.clock()
	local k = s.roars[key]
	if not k then
		local r = take(s, "roar")
		if r then
			k = { roar = r }
			s.roars[key] = k
		end
	end
	if k then
		k.last = now
		k.roar.att.WorldPosition = at
		if not k.roar.sound.IsPlaying then
			k.roar.sound:Play()
		end
	end
	barrels(s, shooter, ROW.BrawlNapalm.Id)
	wake()
end

-- A shot leaving a muzzle at `at` down `dir`: its flash and its sound (your own: on the click;
-- anybody else's: when the server says).
local function shotFx(s: any, id: string, at: Vector3, dir: Vector3, shooter: any)
	local color, n, range, bright, life = C.Tracer, 5, 10, 2.5, 0.05
	if id == "BrawlFlak" then
		color, n, range, bright, life = C.Flak, 9, 16, 4, 0.08
		sound(s, "FlakFire", at)
	elseif id == "BrawlScatter" then
		sound(s, "Scatter", at)
	elseif id == "BrawlNova" then
		color, n, range, bright, life = C.NovaGlow, 8, 14, 3, 0.1
		sound(s, "Nova", at)
		sound(s, "NovaOut", at)
	elseif id == "BrawlSeeker" then
		color, n, range, bright, life = C.Seeker, 7, 12, 3, 0.08
		sound(s, "SeekFire", at)
	elseif id == "BrawlNapalm" then
		color, n, range, bright, life = C.Napalm, 5, 12, 3, 0.05
		sound(s, "NapalmPop", at)
		roar(s, shooter, at)
	end
	local r = rig(s, "Muzzle")
	-- (An attachment's emitter throws along its +Y: turned down the barrel.)
	r.att.WorldCFrame = (facing(dir) + at) * CFrame.Angles(-math.pi / 2, 0, 0)
	r.flash.Color = ColorSequence.new(color)
	-- (Your own is a couple of studs from your eye: small, or it hides who you're aiming at.)
	local mine = shooter == player and not farView()
	r.flash.Size = if mine then FLASH_MINE else FLASH_THEIRS
	r.flash:Emit(if mine then math.min(n, 3) else n)
	flash(s, at, color, range, bright, life)
end

local function endShell(s: any, id: number)
	local k = s.shells[id]
	if k then
		s.shells[id] = nil
		k.shell.trail.Enabled = false
		Trails.rest(k.shell.far)
		k.shell.part.CFrame = AWAY
		give(s, "shell", k.shell)
	end
end

local function endOrb(s: any, id: number)
	local k = s.orbs[id]
	if k then
		s.orbs[id] = nil
		k.orb.trail.Enabled = false
		k.orb.wake.Enabled = false
		Trails.rest(k.orb.far)
		k.orb.part.CFrame = AWAY
		give(s, "orb", k.orb)
	end
end

local function endPatch(s: any, id: number)
	local k = s.patches[id]
	if k then
		s.patches[id] = nil
		k.patch.fire.Enabled = false
		k.patch.sparks.Enabled = false
		if k.pool == "bed" then
			-- (A blast's fire, Shared's NAPALM_MG_BLASTS: its flames die away where they stand, and
			-- the bed is taken up once they have.)
			local bed = k.patch
			bed.tongues.Enabled = false
			if bed.lit then
				bed.lit = false
				bed.light.Enabled = false
				s.lit -= 1
			end
			local folder = s.folder
			task.delay(1.6, function()
				if fx == s and folder.Parent then
					bed.part.CFrame = AWAY
					give(s, "bed", bed)
				end
			end)
			return
		end
		give(s, "patch", k.patch)
	end
end

local function endBurn(s: any, root: any)
	local k = s.burns[root]
	if k then
		s.burns[root] = nil
		k.burn.fire.Enabled = false
		give(s, "burn", k.burn)
	end
end

-- The super laser --------------------------------------------------------------------------------
-- (Shared's BRAWL_SUPER_LASER. One beam a shooter, in fx.lasers by who it's fired by:
-- { rig, pool, row, look, mine, t0, lit, outAt, fedAt, sawHeld, sentAt, sparkAt, dir, lastDir,
-- lastLen, lastOn, phase }. `mine`: drawn by your own aim while your button's down; otherwise by
-- the attributes the server keeps on its shooter. The spiral laser minigun's beam (Shared's
-- BRAWL_SPIRAL_LASER) is one of these too: `row` is which gun's, `look` LASER or SPIRAL, `pool`
-- the rig's.)

local laserParams = RaycastParams.new()
laserParams.FilterType = Enum.RaycastFilterType.Exclude
laserParams.RespectCanCollide = true
laserParams.IgnoreWater = true

-- Who's about, looked for every LASER.skip seconds: what a beam never stops on (every body, the
-- turrets, the creatures, the fire, these effects) and the bodies one can cross.
local function laserLook(now: number)
	if now - laserSkipAt < LASER.skip then
		return
	end
	laserSkipAt = now
	local skip: { Instance } = {}
	table.clear(laserBodies)
	local function body(m: Instance?)
		if not m then
			return
		end
		table.insert(skip, m)
		local root = m:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(laserBodies, root)
		end
	end
	for _, p in Players:GetPlayers() do
		body(p.Character)
		-- (What they're sat on, a moped's saddle: no wall to their own beam, as on the server.)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		local seat = h and h.SeatPart
		local ride = if seat and seat:GetAttribute("GunSeat") then seat:FindFirstAncestorOfClass("Model") else nil
		if ride then
			table.insert(skip, ride)
		end
	end
	for _, m in CollectionService:GetTagged("BrawlStandIn") do
		body(m)
	end
	for _, name in { "Minions", "Flames", "BrawlTurrets", FOLDER } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	laserParams.FilterDescendantsInstances = skip
end

-- `shooter`'s beam put away. (`twin`: that copy of it alone, a clone ring's clone's; without one,
-- the beam and every copy of it.)
local function laserEnd(s: any, shooter: any, twin: any?)
	local k = twin or s.lasers[shooter]
	if not k then
		return
	end
	if not twin then
		s.lasers[shooter] = nil
		for _, t in k.twins or {} do
			laserEnd(s, shooter, t)
		end
	end
	local r = k.rig
	for _, p in r.parts do
		p.CFrame = AWAY
	end
	if r.helix then
		helixOff(r.helix)
	end
	r.flow.Enabled = false
	r.fromLight.Enabled = false
	r.toLight.Enabled = false
	r.charge.Enabled = false
	r.sparks.Enabled = false
	r.smoke.Enabled = false
	r.hum:Stop()
	r.sear:Stop()
	give(s, k.pool, r)
end

-- Beam `k` let go: it collapses over LASER.out, and is then put away.
local function laserOut(s: any, k: any, now: number)
	if k.outAt then
		return
	end
	k.outAt = now
	k.rig.charge.Enabled = false
	k.rig.sparks.Enabled = false
	k.rig.smoke.Enabled = false
	if k.lit and k.at then
		sound(s, k.look.gone, k.at)
	end
end

local laserStep: (dt: number) -> ()

-- `shooter`'s beam of gun `row` comes on, `age` seconds into its wind-up. `mine`: by your own aim.
-- (One beam a shooter: the other gun's, still going out, is put away.)
local function laserOn(s: any, shooter: Player, mine: boolean, age: number, row: any): any?
	local k = s.lasers[shooter]
	if k and k.row ~= row then
		laserEnd(s, shooter)
		k = nil
	end
	if not k then
		local pool = if row.Spiral then "spiral" else "laser"
		local r = take(s, pool)
		if not r then
			return nil
		end
		k = {
			rig = r,
			pool = pool,
			row = row,
			look = if row.Spiral then SPIRAL else LASER,
			phase = rng:NextNumber(0, 6),
		}
		s.lasers[shooter] = k
	end
	local now = os.clock()
	k.mine = mine
	k.t0 = now - age
	k.lit = false
	k.outAt = nil
	k.fedAt = now
	k.sawHeld = false
	k.sentAt = -10
	k.sparkAt = -10
	k.dir = nil
	if not laserBound then
		laserBound = true
		-- (After the camera, client Avatar's own step (Camera + 10) and a ride's (Camera + 12): the
		-- gun is where this frame shows it, so the beam leaves its muzzle and not where it was.)
		RunService:BindToRenderStep(LASER_STEP, Enum.RenderPriority.Camera.Value + 14, function(dt: number)
			laserStep(dt)
		end)
	end
	return k
end

-- Your own beam this frame, from your gun at `muzzle`: nil once it's let go (the server's told).
-- Else where it ends and on what: what your crosshair is on. Every so often the server's told
-- where it's pointed: the first body it crosses, or where it ends.
local function laserMine(s: any, k: any, head: BasePart, muzzle: Vector3, now: number): (Vector3?, any)
	local row = k.row
	local hotbar = ctx and ctx.Hotbar
	local held = hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true
	if held then
		k.sawHeld = true
	end
	local cam = workspace.CurrentCamera
	local c = head.Parent
	local h = c and c:FindFirstChildOfClass("Humanoid")
	-- (Held: for as long as the button is down and its clicks keep going out, UI/Hotbar's. A click
	-- that wasn't a held button, a key or a pad's: a moment.)
	local still = cam ~= nil
		and h ~= nil
		and h.Health > 0
		and player:GetAttribute("Equipped") == row.Id
		and (if k.sawHeld then held and now - k.fedAt <= row.Linger + 0.15 else now - k.fedAt <= LASER.tap)
	myLaserAt = now
	if not still or not cam then
		laserOut(s, k, now)
		Net.Request:FireServer("Drive", { career = "BrawlLaser", off = true })
		return nil, nil
	end
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	-- (The camera's line from where it passes your head, in first person and over the shoulder
	-- alike: where server/Gun starts a shot.)
	local start = origin + look * math.max(0, (head.Position - origin):Dot(look))
	local stop, hit = BG.beamEnd(start, look, row.Range, laserParams, row.SeeThrough)
	if now - k.sentAt >= row.AimEvery then
		k.sentAt = now
		local at = stop
		local d = stop - muzzle
		local len = d.Magnitude
		if len > 0.5 then
			local dir = d / len
			local nearest = math.huge
			-- (The spiral laser minigun's: anyone its strands can reach round the line.)
			local reach = row.Width + (if row.Spiral then row.Spiral.Radius else 0)
			for _, root in laserBodies do
				if root.Parent and root.Parent ~= c then
					local off, on = BG.beamNear(muzzle, dir, len, root.CFrame)
					if off and on and off <= reach then
						local along = (on - muzzle).Magnitude
						if along < nearest then
							nearest, at = along, on
						end
					end
				end
			end
		end
		Net.Request:FireServer("Drive", { career = "BrawlLaser", at = at })
	end
	return stop, hit
end

-- Somebody's beam this frame, from their gun at `muzzle` as you see it, swung towards the point
-- the server has for it: nil once the server says it's off. (Yours too, when the server fired it:
-- the debug command.)
local function laserTheirs(s: any, k: any, shooter: Player, muzzle: Vector3, dt: number, now: number): (Vector3?, any)
	local row = k.row
	local at = shooter:GetAttribute(BG.LaserAt)
	if shooter:GetAttribute(BG.LaserOn) == nil or typeof(at) ~= "Vector3" then
		laserOut(s, k, now)
		return nil, nil
	end
	local want = at - muzzle
	if want.Magnitude > 1 then
		want = want.Unit
		if not k.dir or k.dir:Dot(want) < 0.5 then
			k.dir = want
		else
			k.dir = k.dir:Lerp(want, 1 - math.exp(-dt * LASER.turn)).Unit
		end
	end
	if not k.dir then
		return nil, nil
	end
	return BG.beamEnd(muzzle, k.dir, row.Range, laserParams, row.SeeThrough)
end

local LASER_GHOST = 0.16 -- seconds between the lines a held beam leaves where it was (GUN_TRAILS)
local LASER_GHOST_LIFE = 0.6 -- ...and how long each hangs

-- Beam `k` drawn from `from` to `to` (`on`: it ends on something). `own`: it's yours by your own
-- aim, and this much of its size (LASER.own); nil for anybody else's.
local function laserDraw(s: any, k: any, from: Vector3, to: Vector3, on: boolean, own: number?, now: number)
	local row = k.row
	local look = k.look
	local color: Color3 = if row.Spiral then C.Spiral else C.Laser
	local r = k.rig
	local d = to - from
	local len = math.max(d.Magnitude, 0.1)
	local dir = d / len
	-- (How wound up it is, and how far gone once it's let go.)
	local w = math.clamp((now - k.t0) / math.max(row.WindUp, 0.01), 0, 1)
	local size = look.thread + (1 - look.thread) * w * w * w
	local left = 1
	if k.outAt then
		left = math.max(0, 1 - (now - k.outAt) / look.out)
		size *= left
	end
	local live = not k.outAt
	if Trails.On and live and w >= 1 and now - (k.ghostAt or 0) >= LASER_GHOST then
		-- (client/Trails' GUN_TRAILS: where the beam was a moment ago, a few times a second. As
		-- it's swung it leaves a fan of them behind it.)
		k.ghostAt = now
		Trails.shot(from, to, color, LASER_GHOST_LIFE)
	end
	if w >= 1 and live and not k.lit then
		-- (It reaches its full size: a crack, a flash, a swell off the muzzle.)
		k.lit = true
		sound(s, look.fire, from)
		flash(s, from, color, 34, 6, 0.2)
		if not own then
			ball(s, from, color, 0.8, 4, 0.22)
		end
	end
	local flick = 1 + 0.07 * math.sin(now * 61 + k.phase) + 0.04 * math.sin(now * 147 + k.phase * 2)
	local wide = size * flick * (own or 1)
	if r.helix then
		-- (The spiral laser minigun's: no tubes. Its three strands, as thick as they are and
		-- screwing out from the gun as it comes on; drawn back to it as it's let go.)
		helixScale(r.helix, own or 1)
		helixDraw(
			r.helix,
			row.Spiral,
			from,
			dir,
			math.max(len * w * w * left, 0.2),
			BG.spiralSpin(row.Spiral, workspace:GetServerTimeNow()),
			on and k.lit and live
		)
	else
		local rot = facing(dir) * CFrame.Angles(0, math.pi / 2, 0) -- (a cylinder's axis, its X, down the beam)
		local long = math.min(len, LASER.longest)
		local mid = rot + (from + dir * (long * 0.5))
		r.core.Size = Vector3.new(long, LASER.core * wide, LASER.core * wide)
		r.core.CFrame = mid
		r.sheath.Size = Vector3.new(long, LASER.sheath * wide, LASER.sheath * wide)
		r.sheath.CFrame = mid
		r.aura.Size = Vector3.new(long, LASER.aura * wide, LASER.aura * wide)
		r.aura.CFrame = if own then AWAY else mid
		local span = math.min(LASER.pulseSpan, long)
		for i, p in r.pulses do
			if k.lit and live and span > 12 then
				local along = ((now - k.t0) * LASER.pulseSpeed + (i - 1) * span / #r.pulses) % span
				local fat = LASER.sheath * wide * (1.05 + 0.4 * math.sin(math.pi * along / span))
				p.Size = Vector3.new(2.4, fat, fat)
				p.CFrame = rot + (from + dir * along)
			else
				p.CFrame = AWAY
			end
		end
	end
	r.from.WorldPosition = from
	r.to.WorldPosition = to
	r.flow.Width0 = look.flow * wide
	r.flow.Width1 = look.flow * wide
	r.flow.Enabled = true
	r.bulb.Size = Vector3.one * (look.core * 1.5 * wide)
	r.bulb.CFrame = CFrame.new(from)
	r.bloom.Size = Vector3.one * (look.sheath * 1.5 * wide)
	r.bloom.CFrame = if own then AWAY else CFrame.new(from)
	r.fromLight.Brightness = 2 * size
	r.fromLight.Enabled = true
	r.charge.Enabled = live and not k.lit
	-- (Where it ends on something. Its end is far from your eye whoever's it is: full size.)
	local burning = on and k.lit
	if burning then
		local swell = size * flick * (1 + 0.15 * math.sin(now * 37 + k.phase))
		local at = CFrame.new(to - dir * 0.3)
		r.flare.Size = Vector3.one * (look.core * 2.6 * swell)
		r.flare.CFrame = at
		r.flareBloom.Size = Vector3.one * (look.aura * 1.5 * swell)
		r.flareBloom.CFrame = at
		r.toLight.Brightness = 3 * size
	else
		r.flare.CFrame = AWAY
		r.flareBloom.CFrame = AWAY
	end
	r.toLight.Enabled = burning
	r.sparks.Enabled = burning and live
	r.smoke.Enabled = burning and live
	if k.twin then
		return -- (a clone ring's clone's copy: its wearer's is the one that's heard)
	end
	if burning and live then
		if not r.sear.IsPlaying then
			r.sear.PlaybackSpeed = look.sear.speed
			r.sear:Play()
		end
	elseif r.sear.IsPlaying then
		r.sear:Stop()
	end
	if not r.hum.IsPlaying then
		r.hum:Play()
	end
	r.hum.PlaybackSpeed = look.hum.low
		+ (look.hum.high - look.hum.low) * w
		+ (if k.lit then 0.06 * math.sin(now * 9 + k.phase) else 0)
	r.hum.Volume = (if k.mine then look.hum.mine else look.hum.volume) * (0.35 + 0.65 * size)
end

-- Every frame while a beam is on (its own render step: laserOn).
function laserStep(dt: number)
	local s = fx
	if not s or not next(s.lasers) then
		if laserBound then
			laserBound = false
			RunService:UnbindFromRenderStep(LASER_STEP)
		end
		return
	end
	local now = os.clock()
	local on = running()
	laserLook(now)
	for shooter, k in s.lasers do
		local row = k.row
		local c = shooter.Character
		local head = c and c:FindFirstChild("Head")
		if
			not on
			or not shooter.Parent
			or not (head and head:IsA("BasePart"))
			or (k.outAt and now - k.outAt >= k.look.out)
		then
			laserEnd(s, shooter)
			continue
		end
		local muzzle: Vector3 = Gun.muzzleOf(shooter, row.Id) or head.Position
		local to: Vector3? = nil
		local hit: any = nil
		if not k.outAt then
			if k.mine then
				to, hit = laserMine(s, k, head, muzzle, now)
			else
				to, hit = laserTheirs(s, k, shooter, muzzle, dt, now)
			end
		end
		if to then
			local d = to - muzzle
			-- (Its end is behind the muzzle: the barrel's through a wall. A stub, then.)
			if d.Magnitude < 0.6 then
				to = muzzle + (if d.Magnitude > 0.01 then d.Unit else head.CFrame.LookVector) * 0.6
				d = to - muzzle
			end
			k.lastDir, k.lastLen, k.lastOn = d.Unit, d.Magnitude, hit ~= nil
		elseif k.lastDir then
			to = muzzle + k.lastDir * k.lastLen -- (going out: down the line it had)
		else
			laserEnd(s, shooter)
			continue
		end
		k.at = muzzle
		local own: number? = nil
		if k.mine and not farView() then
			own = if ctx and ctx.Avatar and ctx.Avatar.isShoulderView() then k.look.ownBehind else k.look.own
		end
		laserDraw(s, k, muzzle, to :: Vector3, k.lastOn == true, own, now)
		-- (A clone ring's clones hold one each: the same beam from each clone's gun, turned to the
		-- point this one is aimed through as the server turns theirs. Shared.BrawlClones.)
		local function make(): any?
			return take(s, k.pool)
		end
		local function done(t: any)
			laserEnd(s, shooter, t)
		end
		for _, t in Clones.twins(k, shooter, make, done) do
			local from = muzzle + t.twin
			if not (k.outAt and t.way) then
				local want = Clones.turned(from, k.lastDir, shooter:GetAttribute(BG.LaserAt))
				local near = t.way ~= nil and t.way:Dot(want) > 0.5
				t.way = if near then t.way:Lerp(want, 1 - math.exp(-dt * LASER.turn)).Unit else want
			end
			local stop, wall = BG.beamEnd(from, t.way, row.Range, laserParams, row.SeeThrough)
			laserDraw(s, t, from, stop, wall ~= nil, nil, now)
		end
		if k.mine then
			Gun.drawnFrom(row.Id, muzzle)
		end
		local sp = row.Spiral
		if sp and not k.outAt then
			barrels(s, shooter, row.Id, sp.Spin) -- (the spiral laser minigun's: turning with its twist)
		end
		-- (Whoever it's crossing sparks. The spiral laser minigun's: whoever one of its strands
		-- has crossed since the last look, by the server's own measure.)
		if k.lit and not k.outAt and now - k.sparkAt >= LASER.sparks then
			local swept = if sp then sp.Spin * math.min(now - k.sparkAt, 0.1) else 0
			local spin = if sp then BG.spiralSpin(sp, workspace:GetServerTimeNow()) else 0
			k.sparkAt = now
			local n = 0
			for _, root in laserBodies do
				if n >= 3 then
					break
				end
				if root.Parent and root.Parent ~= c then
					local off: number?
					if sp then
						off = BG.spiralNear(sp, muzzle, k.lastDir, k.lastLen, spin, swept, root.CFrame)
					else
						off = BG.beamNear(muzzle, k.lastDir, k.lastLen, root.CFrame)
					end
					if off and off <= row.Width then
						n += 1
						spark(s, root.Position, if sp then C.Spiral else C.Laser, 5)
					end
				end
			end
		end
	end
end

-- A player's LaserOn attribute came on (the server's word that their beam is on): drawn by it,
-- unless it's yours and you're drawing it by your own aim already.
local function laserTold(p: Player)
	-- (Which of the two guns' it is: Shared's LaserGun, with the spiral laser minigun there.)
	local gun = p:GetAttribute(BG.LaserGun)
	local row = (if type(gun) == "string" then ROW[gun] else nil) or ROW.BrawlLaser
	local told = p:GetAttribute(BG.LaserOn)
	if not row or not row.Beam or typeof(told) ~= "number" or not running() then
		return -- (off: its beam sees so itself, the next frame)
	end
	local s = state()
	local k = s.lasers[p]
	if k and not k.outAt and k.row == row then
		return
	end
	if p == player and os.clock() - myLaserAt < LASER.echo then
		return -- (yours, just let go: the server's word of it trails your own by a moment)
	end
	laserOn(s, p, false, math.clamp(workspace:GetServerTimeNow() - told, 0, row.WindUp), row)
end

-- The giant laser ---------------------------------------------------------------------------------
-- (Shared's BRAWL_GIANT_LASER. fx.charges: a shooter → { rig, since (the server's time the charge
-- began), outAt, phase, sparkAt }; fx.giants: the beams that are out, each { rig, row, mine, from,
-- dir, len, to, mouth, mouthWide, long, rot, ground, t0, phase }. Both drawn in a render step of
-- their own, bound while there's either, or your own bar is up. A beam held on, Shared's
-- GIANT_SUSTAINED, has besides: held, lasts (the seconds it's on: less once it's told off), shooter
-- (the Player it's turned with: nil, the debug command's stand-ins', which stay where they were
-- put), aimed (yours, by your own aim), apex (the gun), up, stopped, sentAt, sparkAt, twins.)

local giantStep: (dt: number) -> ()
local GIANT_LOST = 0.7 -- seconds CHARGE LOST stays up

local function giantBind()
	if not giantBound then
		giantBound = true
		-- (After the camera and the bodies, as the super laser's: the gun is where this frame shows it.)
		RunService:BindToRenderStep(GIANT_STEP, Enum.RenderPriority.Camera.Value + 14, function(dt: number)
			giantStep(dt)
		end)
	end
end

-- Your own bar: made the first time it's needed. Nil with nowhere to put it.
local function giantBar(): any
	if giantGui and giantGui.gui.Parent then
		return giantGui
	end
	local into = player:FindFirstChildOfClass("PlayerGui")
	if not into then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "BrawlGiantCharge"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	local holder = Instance.new("Frame")
	holder.Name = "Bar"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0.5, 46)
	holder.Size = UDim2.fromOffset(220, 30)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = gui
	local word = Instance.new("TextLabel")
	word.Name = "Word"
	word.Size = UDim2.new(1, 0, 0, 18)
	word.BackgroundTransparency = 1
	word.Font = Enum.Font.Oswald
	word.TextSize = 17
	word.TextColor3 = C.GiantCore
	word.TextStrokeTransparency = 0.4
	word.Text = ""
	word.Parent = holder
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(0, 22)
	track.Size = UDim2.new(1, 0, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(12, 16, 28)
	track.BackgroundTransparency = 0.35
	track.BorderSizePixel = 0
	track.Parent = holder
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = C.Giant
	fill.BorderSizePixel = 0
	fill.Parent = track
	gui.Parent = into
	giantGui = { gui = gui, holder = holder, word = word, fill = fill }
	return giantGui
end

local function giantBarOff()
	giantUi = nil
	if giantGui then
		giantGui.holder.Visible = false
	end
end

-- Your own bar this frame: how far along your charge is, then FIRING, then COOLING till the next
-- can begin; CHARGE LOST for a moment when it was. False once there's nothing to show.
local function giantBarDraw(s: any, now: number): boolean
	local row = ROW.BrawlGiant
	local k = s and s.charges[player]
	local text: string? = nil
	local share = 0
	local color = C.Giant
	if row and k and not k.outAt then
		-- (Shared's CHARGE_BY_BUTTON: the button holds the charge, so the server's told when it
		-- comes up, once a charge: once it has stayed up ChargeGrace seconds, Shared's
		-- CHARGE_UP_GRACE. The clicks themselves may come unevenly: a hitch loses nothing.)
		if BG.ChargeByButton and giantUpTold ~= k.since then
			local hotbar = ctx and ctx.Hotbar
			local held = hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true
			local grace = hotbar ~= nil and typeof(hotbar.upFor) == "function" and hotbar.upFor() < BG.ChargeGrace
			if not (held or grace) then
				giantUpTold = k.since
				Net.Request:FireServer("Drive", { career = "BrawlGiant", up = true })
			end
		end
		share = math.clamp((workspace:GetServerTimeNow() - k.since) / row.ChargeUp, 0, 1)
		text = string.format("CHARGING  %d%%", math.floor(share * 100))
		color = C.Giant:Lerp(C.GiantCore, share * share)
		giantUi = nil
	elseif row and giantUi and giantUi.firedAt then
		local t = now - giantUi.firedAt
		local lasts: number = giantUi.lasts or row.Lasts -- (held on, Shared's GIANT_SUSTAINED: its seconds)
		if t < lasts and giantUi.total then
			-- (...the seconds it has left, the bar running down with them, and how to end it.)
			text = string.format("FIRING  %.1fs  ·  CLICK TO STOP", lasts - t)
			share, color = 1 - t / giantUi.total, C.GiantCore
		elseif t < lasts then
			text, share, color = "FIRING", 1, C.GiantCore
		elseif t < lasts + row.Rest then
			text, share = "COOLING", 1 - (t - lasts) / row.Rest
			color = Color3.fromRGB(110, 124, 150)
		end
	elseif giantUi and giantUi.lostAt and now - giantUi.lostAt < GIANT_LOST then
		text, color = "CHARGE LOST", Color3.fromRGB(255, 110, 96)
	end
	if not text then
		giantBarOff()
		return false
	end
	local bar = giantBar()
	if not bar then
		return false
	end
	bar.word.Text = text
	bar.word.TextColor3 = if share > 0 then C.GiantCore else color
	bar.fill.Size = UDim2.fromScale(share, 1)
	bar.fill.BackgroundColor3 = color
	bar.holder.Visible = true
	return true
end

-- `shooter`'s charge put away. (`twin`: that copy of it alone, a clone ring's clone's; without
-- one, the charge and every copy of it.)
local function chargeEnd(s: any, shooter: any, twin: any?)
	local k = twin or s.charges[shooter]
	if not k then
		return
	end
	if not twin then
		s.charges[shooter] = nil
		for _, t in k.twins or {} do
			chargeEnd(s, shooter, t)
		end
	end
	local r = k.rig
	for _, p in r.parts do
		p.CFrame = AWAY
	end
	r.glints.Enabled = false
	r.light.Enabled = false
	r.whine:Stop()
	give(s, "charge", r)
end

-- Charge `k` this frame, at `shooter`'s gun as you see it: as big, as bright and as shrill as it's
-- far along (`server`: the server's time now).
local function chargeDraw(s: any, k: any, shooter: Player, row: any, server: number, now: number)
	local r = k.rig
	local muzzle = Gun.muzzleOf(shooter, row.Id)
	if not muzzle then
		-- (Not in their hand as you see them: nothing to hang it on.)
		for _, p in r.parts do
			p.CFrame = AWAY
		end
		r.glints.Enabled = false
		r.light.Enabled = false
		if r.whine.IsPlaying then
			r.whine:Stop()
		end
		return
	end
	local mine = shooter == player and not k.twin and not farView()
	if k.twin then
		muzzle += k.twin -- (a clone ring's clone's copy: at the clone's gun, as anybody else's looks)
	end
	local p = math.clamp((server - k.since) / row.ChargeUp, 0, 1)
	local left = if k.outAt then math.max(0, 1 - (now - k.outAt) / GIANT.out) else 1
	local size = if mine then GIANT.ballMine else GIANT.ball
	local well = if mine then GIANT.wellMine else GIANT.well
	local wobble = 1 + (0.05 + 0.1 * p) * math.sin(now * (22 + 50 * p) + k.phase)
	local across = (size[1] + (size[2] - size[1]) * p * p) * wobble * left
	local at = CFrame.new(muzzle)
	r.ball.Size = Vector3.one * across
	r.ball.CFrame = at
	r.halo.Size = Vector3.one * (across * (if mine then GIANT.haloMine else GIANT.halo))
	r.halo.CFrame = at
	local shell = well[1] + (well[2] - well[1]) * p
	r.well.Size = Vector3.one * shell
	r.well.CFrame = at
	r.glints.Speed = NumberRange.new(shell / 2 / GIANT.gather)
	r.glints.Rate = 20 + 110 * p
	r.glints.Enabled = left >= 1
	r.att.WorldPosition = muzzle
	r.light.Range = 8 + 38 * p
	r.light.Brightness = (1 + 6 * p) * left
	r.light.Enabled = true
	if not r.whine.IsPlaying and not k.twin then
		r.whine:Play() -- (a copy's makes no sound: its wearer's is the one that's heard)
	end
	r.whine.PlaybackSpeed = GIANT.whine.low + (GIANT.whine.high - GIANT.whine.low) * p
	r.whine.Volume = (if mine then GIANT.whine.mine else GIANT.whine.volume) * (0.25 + 0.75 * p) * left
	if left >= 1 and now - k.sparkAt >= 0.55 - 0.45 * p then
		k.sparkAt = now
		spark(s, muzzle, C.Giant, 3 + math.floor(5 * p))
	end
end

-- A player's GiantCharge attribute changed (the server's word of their charge): it begins, or
-- it's over (it dies away: the beam's own word, or a lost charge's, says which).
local function giantTold(p: Player)
	local row = ROW.BrawlGiant
	local since = p:GetAttribute(BG.GiantCharge)
	if typeof(since) ~= "number" then
		local k = fx and fx.charges[p]
		if k and not k.outAt then
			k.outAt = os.clock()
		end
		return
	end
	if not row or not running() then
		return
	end
	local s = state()
	local k = s.charges[p]
	if not k then
		local r = take(s, "charge")
		if not r then
			return
		end
		k = { rig = r, phase = rng:NextNumber(0, 6), sparkAt = 0 }
		s.charges[p] = k
	end
	k.since = since
	k.outAt = nil
	giantBind()
end

-- A charge of `shooter`'s was lost: it fizzles.
local function onGiantLost(shooter: any)
	local s = fx
	local row = ROW.BrawlGiant
	if not s or not row or typeof(shooter) ~= "Instance" or not shooter:IsA("Player") then
		return
	end
	local at = Gun.muzzleOf(shooter, row.Id)
	if at then
		sound(s, "GiantLost", at)
		spark(s, at, C.Giant, 8)
	end
	if shooter == player then
		-- (Its attribute may be a moment behind this word: your bar says so now.)
		local k = s.charges[player]
		if k and not k.outAt then
			k.outAt = os.clock()
		end
		giantUi = { lostAt = os.clock() }
		giantBind()
	end
end

-- A rig of the giant laser's as it's handed out to a beam held on (Shared's GIANT_SUSTAINED):
-- `thin`: your own, by your eye (first person and over the shoulder): thin enough to see through,
-- and no funnel (onGiant's). Not in the cinematic view: whole there, as anybody's.
local function giantRigOn(r: any, thin: boolean)
	local clear = if thin then GIANT.mine else GIANT.clear
	r.core.Transparency = clear.core
	r.sheath.Transparency = clear.sheath
	r.aura.Transparency = clear.aura
	for i, h in r.heads do
		h.part.Transparency = if i == 1 then clear.core elseif i == 2 then clear.sheath else clear.aura
	end
	for _, p in r.pulses do
		p.Transparency = clear.pulse
	end
	for _, c in r.cone do
		c.beam.Enabled = not thin
	end
	r.fromLight.Enabled = true
end

-- A clone ring's clone's copy of a held beam put away (`t`: Shared.BrawlClones' `twins`).
local function giantTwinEnd(s: any, t: any)
	local r = t.rig
	giantRigOn(r, false) -- (as it was made, for whoever has it next)
	for _, p in r.parts do
		p.CFrame = AWAY
	end
	for _, c in r.cone do
		c.beam.Enabled = false
	end
	r.flow.Enabled = false
	r.fromLight.Enabled = false
	r.toLight.Enabled = false
	r.sparks.Enabled = false
	r.smoke.Enabled = false
	give(s, "giant", r)
end

-- Beam `i` of fx.giants put away.
local function giantEnd(s: any, i: number)
	local k = s.giants[i]
	s.giants[i] = s.giants[#s.giants]
	s.giants[#s.giants] = nil
	for _, t in rawget(k, "twins") or {} do
		giantTwinEnd(s, t) -- (a clone ring's clones' copies of one held on, with it)
	end
	local r = k.rig
	if k.held then
		giantRigOn(r, false) -- (as it was made, for whoever has it next)
	end
	for _, p in r.parts do
		p.CFrame = AWAY
	end
	for _, c in r.cone do
		c.beam.Enabled = false
	end
	r.flow.Enabled = false
	r.fromLight.Enabled = false
	r.toLight.Enabled = false
	r.sparks.Enabled = false
	r.smoke.Enabled = false
	r.hum:Stop()
	r.sear:Stop()
	give(s, "giant", r)
end

-- Beam `k` this frame: how wide it is now (swelling, standing, collapsing), its bulges, its
-- sounds beside whoever's listening. Where it is was set when it went off: it doesn't move.
local function giantDraw(k: any, now: number)
	local row = k.row
	local r = k.rig
	local t = now - k.t0
	local swell = math.clamp(t / row.Swell, 0, 1)
	local size = GIANT.thread + (1 - GIANT.thread) * (1 - (1 - swell) ^ 3)
	local lasts: number = k.lasts or row.Lasts -- (held on, Shared's GIANT_SUSTAINED: its own seconds)
	local live = t <= lasts
	if not live then
		size *= math.max(0, 1 - (t - lasts) / row.Fade)
	end
	local flick = 1 + 0.05 * math.sin(now * 53 + k.phase) + 0.03 * math.sin(now * 131 + k.phase * 2)
	if k.held then
		flick += GIANT.breath * math.sin(now * GIANT.breathSpeed + k.phase) -- (...and it breathes)
	end
	local scale = size * flick
	local wide = row.Width * 2 * scale -- (studs across, where it's at its full width)
	if k.long > 0 then
		r.core.Size = Vector3.new(k.long, GIANT.core * wide, GIANT.core * wide)
		r.sheath.Size = Vector3.new(k.long, GIANT.sheath * wide, GIANT.sheath * wide)
		r.aura.Size = Vector3.new(k.long, GIANT.aura * wide, GIANT.aura * wide)
		local span = math.min(GIANT.pulseSpan, k.long)
		for i, p in r.pulses do
			if live and span > 30 then
				local along = (t * GIANT.pulseSpeed + (i - 1) * span / #r.pulses) % span
				local fat = GIANT.sheath * wide * (1.04 + 0.1 * math.sin(math.pi * along / span))
				p.Size = Vector3.new(5, fat, fat)
				p.CFrame = k.rot + (k.mouth + k.dir * along)
			else
				p.CFrame = AWAY
			end
		end
		r.flow.Width0 = GIANT.flow * wide
		r.flow.Width1 = GIANT.flow * wide
	end
	for _, c in r.cone do
		c.beam.Width0 = row.Start * 2 * scale * c.share
		c.beam.Width1 = k.mouthWide * scale * c.share
	end
	for _, h in r.heads do
		h.part.Size = Vector3.one * (k.mouthWide * scale * h.share)
	end
	if not k.near then
		r.bulb.Size = Vector3.one * (GIANT.bulb * wide)
		r.bloom.Size = Vector3.one * (GIANT.bulb * 1.7 * wide)
	end
	r.fromLight.Brightness = 8 * size
	if k.ground then
		r.flare.Size = Vector3.one * (GIANT.core * 1.5 * wide)
		r.flareBloom.Size = Vector3.one * (1.2 * wide)
		r.toLight.Brightness = 8 * size
		r.sparks.Enabled = live
		r.smoke.Enabled = live
	end
	local cam = workspace.CurrentCamera
	if cam then
		r.near.WorldPosition = k.from + k.dir * math.clamp((cam.CFrame.Position - k.from):Dot(k.dir), 0, k.len)
	end
	r.hum.Volume = (if k.mine then GIANT.hum.mine else GIANT.hum.volume) * size * k.loud
	r.sear.Volume = GIANT.sear.volume * size * k.loud
end

-- The server's word that a giant laser went off: its line from `from` to `to` (`muzzle`: where
-- the server has the gun). The funnel leaves the gun as you see it; YOUR OWN leaves your own gun
-- as you hold it in this frame, whole (client/Gun's OWN_SHOT_ORIGIN). `seconds`: it's held on that
-- long (Shared's GIANT_SUSTAINED), and it's the gun's from the next frame on (giantHeld); `own`:
-- on the server's own line, the debug command's: yours too is drawn as anybody else's then.
local function onGiant(shooter: any, from: any, to: any, muzzle: any, seconds: any, own: any)
	local row = ROW.BrawlGiant
	if not row or typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local s = state()
	local mine = shooter == player and own ~= true
	-- (A clone ring's clone's. Your own clones' look as your own does, a step from your eye, and
	-- are no shot of your hand's: no kick, no bar, and from where the server has them.)
	local clone = Clones.firing(shooter)
	local theirs = typeof(shooter) == "Instance" and shooter:IsA("Player")
	if theirs then
		chargeEnd(s, shooter)
	end
	local r = take(s, "giant")
	if not r then
		return
	end
	local near = mine and not farView() -- (by your eye: no funnel, no bulb. The cinematic view: whole)
	local ground = (to - from).Magnitude < row.Range - 2
	local apex: Vector3 = if typeof(muzzle) == "Vector3" then muzzle else from
	local start: Vector3 = from
	local seen = if theirs then Gun.muzzleOf(shooter, row.Id) else nil
	if mine and not clone then
		if OWN_ORIGIN and seen then
			apex, start = seen, seen
		end
		Gun.drawnFrom(row.Id, apex)
	elseif seen and (seen - apex).Magnitude <= GIANT.gunNear then
		apex = seen
	end
	local d = to - start
	local len = math.max(d.Magnitude, 1)
	local dir = if d.Magnitude > 0.01 then d.Unit else Vector3.zAxis
	local flare = math.min(row.Flare, len)
	local now = os.clock()
	local k = {
		rig = r,
		row = row,
		mine = mine,
		near = near,
		from = start,
		dir = dir,
		len = len,
		to = to,
		mouth = start + dir * flare,
		mouthWide = BG.giantRadius(row, flare) * 2,
		long = math.min(len - flare, GIANT.longest),
		rot = facing(dir) * CFrame.Angles(0, math.pi / 2, 0), -- (a cylinder's axis, its X, down the beam)
		ground = ground,
		t0 = now,
		phase = rng:NextNumber(0, 6),
		loud = Clones.loud(), -- (a clone ring's clone's: quieter)
	}
	if k.long < 1 then
		k.long = 0
	end
	table.insert(s.giants, k)
	if BG.GiantSustained and type(seconds) == "number" then
		k.held, k.lasts = true, seconds
		k.shooter = if theirs then shooter else nil
		k.aimed = mine and not clone -- (yours: by your own aim; by your eye, thin enough to see through)
		k.apex = apex
		k.sentAt, k.sparkAt = -10, now
		giantRigOn(r, k.aimed and near)
	end
	-- What never changes while it's out: where everything is.
	r.from.WorldPosition = apex
	r.mouth.WorldPosition = k.mouth
	r.to.WorldPosition = to
	r.near.WorldPosition = apex
	local mid = k.rot + (k.mouth + dir * (k.long * 0.5))
	for _, tube in { r.core, r.sheath, r.aura } do
		tube.CFrame = if k.long > 0 then mid else AWAY
	end
	-- (The funnel is three flat ribbons that turn to face whoever's looking: from the side, a cone.
	-- Down its own length they're nothing but a fan, so your own has none: from behind the gun the
	-- heads and the tubes past them are the beam.)
	for _, c in r.cone do
		c.beam.Enabled = not near
	end
	for _, h in r.heads do
		h.part.CFrame = CFrame.new(k.mouth)
	end
	r.flow.Enabled = k.long > 0
	r.bulb.CFrame = if near then AWAY else CFrame.new(apex)
	r.bloom.CFrame = if near then AWAY else CFrame.new(apex)
	r.flare.CFrame = if ground then CFrame.new(to) else AWAY
	r.flareBloom.CFrame = if ground then CFrame.new(to) else AWAY
	r.fromLight.Enabled = true
	r.toLight.Enabled = ground
	r.hum.Volume = 0
	r.sear.Volume = 0
	r.hum:Play()
	r.sear:Play()
	sound(s, "GiantFire", apex)
	sound(s, "GiantBoom", apex)
	flash(s, apex, C.Giant, 60, 8, 0.4)
	if not near then
		ball(s, apex, C.Giant, 2, 16, 0.3)
	end
	-- (Whoever's in it as it goes off sparks.)
	laserLook(now)
	local c = if theirs then shooter.Character else nil
	local n = 0
	for _, root in laserBodies do
		if n >= 6 then
			break
		end
		if root.Parent and root.Parent ~= c then
			local off, on = BG.beamNear(start, dir, len, root.CFrame)
			if off and on and off <= BG.giantRadius(row, (on - start).Magnitude) then
				n += 1
				spark(s, root.Position, C.Giant, 14)
			end
		end
	end
	if mine and not clone then
		giantUi = { firedAt = now }
		if k.held then
			giantUi.lasts, giantUi.total = k.lasts, k.lasts
		end
		Gun.kick(row)
	end
	giantDraw(k, now)
	giantBind()
end

-- The giant laser held on (Shared's GIANT_SUSTAINED) -------------------------------------------------

-- (The ground and nothing else: what the server's own line ends on.)
local giantGround = RaycastParams.new()
giantGround.FilterType = Enum.RaycastFilterType.Include
giantGround.IgnoreWater = true
giantGround.FilterDescendantsInstances = { workspace.Terrain }

-- Where a line from `from` down `dir` ends as the server's does: on the ground (true), or at the
-- row's Range.
local function giantReach(row: any, from: Vector3, dir: Vector3): (Vector3, boolean)
	local hit = workspace:Raycast(from, dir * row.Range, giantGround)
	if hit then
		return hit.Position, true
	end
	return from + dir * row.Range, false
end

-- Held beam `k` (or a clone's copy of one) put where it is this frame: from the gun at k.apex to
-- k.to. (What onGiant sets once, for a beam that stays where it was fired.)
local function giantPut(k: any)
	local row = k.row
	local r = k.rig
	local d = k.to - k.apex
	local len = math.max(d.Magnitude, 1)
	local dir: Vector3 = if d.Magnitude > 0.01 then d.Unit else k.dir
	local flare = math.min(row.Flare, len)
	k.from, k.dir, k.len = k.apex, dir, len
	k.mouth = k.apex + dir * flare
	k.mouthWide = BG.giantRadius(row, flare) * 2
	k.long = math.min(len - flare, GIANT.longest)
	if k.long < 1 then
		k.long = 0
	end
	k.rot = facing(dir) * CFrame.Angles(0, math.pi / 2, 0) -- (a cylinder's axis, its X, down the beam)
	r.from.WorldPosition = k.apex
	r.mouth.WorldPosition = k.mouth
	r.to.WorldPosition = k.to
	local mid = if k.long > 0 then k.rot + (k.mouth + dir * (k.long * 0.5)) else AWAY
	r.core.CFrame = mid
	r.sheath.CFrame = mid
	r.aura.CFrame = mid
	if k.long <= 0 then
		for _, p in r.pulses do
			p.CFrame = AWAY
		end
	end
	for _, h in r.heads do
		h.part.CFrame = CFrame.new(k.mouth)
	end
	r.flow.Enabled = k.long > 0
	local gun = if k.near then AWAY else CFrame.new(k.apex)
	r.bulb.CFrame = gun
	r.bloom.CFrame = gun
	local ends = if k.ground then CFrame.new(k.to) else AWAY
	r.flare.CFrame = ends
	r.flareBloom.CFrame = ends
	r.toLight.Enabled = k.ground
	if not k.ground then
		r.sparks.Enabled = false
		r.smoke.Enabled = false
	end
end

-- Your own held beam `k` (or your clone's copy of it), drawn by your eye: its white middle and the
-- round head on that brought down to GIANT.mine.thin of their width. You look down it: a bright
-- thread where your crosshair is, in a haze as wide as the beam is.
local function giantThin(k: any)
	local r = k.rig
	local thin = GIANT.mine.thin
	local size = r.core.Size
	r.core.Size = Vector3.new(size.X, size.Y * thin, size.Z * thin)
	local head = r.heads[1].part
	head.Size = head.Size * thin
end

-- Your own held beam `k` ends at a fresh press of your button: it dies away from now, your bar
-- goes to COOLING, and the server's told (its Rest begins then).
local function giantStop(k: any, now: number)
	if k.stopped then
		return
	end
	k.stopped = true
	k.lasts = math.min(k.lasts, now - k.t0)
	if giantUi and giantUi.lasts then
		giantUi.lasts = math.min(giantUi.lasts, now - giantUi.firedAt)
	end
	Net.Request:FireServer("Drive", { career = "BrawlGiant", stop = true })
end

-- A fresh press of your button with your own beam `k` held on. One sooner than the row's Lose
-- after it came on is the charge's own (a charge kept up by tapping: its next tap): not a stop,
-- and the button counts as down again.
local function giantPress(k: any, now: number)
	if now - k.t0 < k.row.Lose then
		k.up = false
		return
	end
	giantStop(k, now)
end

-- client/Gun's hook: your click with the giant laser out (a held button's, every tenth of a
-- second, or a fresh press's). With your beam held on, a fresh one ends it: the button has been
-- seen up since the beam came on (giantHeld looks every frame), or isn't down at all (a key's or
-- a pad's click, which is always a press of its own).
local function giantClick()
	local s = fx
	if not s or not BG.GiantSustained then
		return
	end
	local hotbar = ctx and ctx.Hotbar
	local down = hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true
	local now = os.clock()
	for _, k in s.giants do
		if k.aimed and not k.stopped and now - k.t0 < k.lasts and (k.up or not down) then
			giantPress(k, now)
		end
	end
end

-- Held beam `k` this frame: where the gun is and where it's pointed now, and then it's drawn as
-- any (giantDraw), with a copy of it at each of a clone ring's clones. Whoever's in it sparks.
local function giantHeld(s: any, k: any, dt: number, now: number)
	local row = k.row
	local shooter: Player? = k.shooter
	local live = now - k.t0 < k.lasts
	local c = shooter and shooter.Character
	local head = c and c:FindFirstChild("Head")
	if shooter and not (shooter.Parent and head and head:IsA("BasePart")) then
		k.lasts = math.min(k.lasts, now - k.t0) -- (gone: it dies away where it was)
		live = false
		shooter = nil
	end
	-- (Yours, and the view key pressed while it's on: by your eye it's thin and has no funnel; from
	-- the cinematic view's far lens it's whole, as anybody's. onGiant's `near`, asked again.)
	local byEye = k.mine and not farView()
	if byEye ~= k.near then
		k.near = byEye
		giantRigOn(k.rig, k.aimed and byEye)
		for _, t in rawget(k, "twins") or {} do
			giantRigOn(t.rig, k.aimed and byEye)
		end
	end
	if shooter and head and head:IsA("BasePart") then
		local cam = workspace.CurrentCamera
		k.apex = Gun.muzzleOf(shooter, row.Id) or head.Position
		if not live then
			k.to = k.apex + k.dir * k.len -- (dying away: down the line it had)
		elseif k.aimed and cam then
			-- Yours: to what your crosshair is on (the camera's line from where it passes your head,
			-- as a shot's), and the server's told where that is, a point far down it.
			local look = cam.CFrame.LookVector
			local origin = cam.CFrame.Position
			local start = origin + look * math.max(0, (head.Position - origin):Dot(look))
			k.to, k.ground = giantReach(row, start, look)
			if now - k.sentAt >= row.AimEvery then
				k.sentAt = now
				Net.Request:FireServer("Drive", { career = "BrawlGiant", at = start + look * row.Range })
			end
			-- (Your button: seen up, and then down again, is a fresh press.)
			local hotbar = ctx and ctx.Hotbar
			if not (hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true) then
				k.up = true
			elseif k.up and not k.stopped then
				giantPress(k, now)
			end
			Gun.drawnFrom(row.Id, k.apex)
		else
			-- Somebody else's (and yours, on the server's own line): swung to where the server has
			-- its far end.
			local at = shooter:GetAttribute(BG.GiantAt)
			local want: Vector3 = (if typeof(at) == "Vector3" then at else k.to) - k.apex
			if want.Magnitude > 1 then
				want = want.Unit
				k.dir = if k.dir:Dot(want) < 0.5 then want else k.dir:Lerp(want, 1 - math.exp(-dt * GIANT.turn)).Unit
			end
			k.to, k.ground = giantReach(row, k.apex, k.dir)
		end
		giantPut(k)
	end
	giantDraw(k, now)
	if k.aimed and k.near then
		giantThin(k)
	end
	if shooter then
		-- (A clone ring's clones hold one each: the same beam from each clone's gun, turned to where
		-- this one ends as the server turns theirs. Shared.BrawlClones.)
		local function make(): any?
			local r = take(s, "giant")
			if r then
				giantRigOn(r, k.aimed and k.near)
			end
			return r
		end
		local function done(t: any)
			giantTwinEnd(s, t)
		end
		for _, t in Clones.twins(k, shooter, make, done) do
			t.apex = k.apex + t.twin
			if live or not t.way then
				local want = Clones.turned(t.apex, k.dir, k.to)
				local near = t.way ~= nil and t.way:Dot(want) > 0.5
				t.way = if near then t.way:Lerp(want, 1 - math.exp(-dt * GIANT.turn)).Unit else want
			end
			t.to, t.ground = giantReach(row, t.apex, t.way)
			giantPut(t)
			giantDraw(t, now)
			if k.aimed and k.near then
				giantThin(t)
			end
		end
	end
	if live and now - k.sparkAt >= GIANT.sparks then
		k.sparkAt = now
		laserLook(now)
		local n = 0
		for _, root in laserBodies do
			if n >= 4 then
				break
			end
			if root.Parent and root.Parent ~= c then
				local off, on = BG.beamNear(k.from, k.dir, k.len, root.CFrame)
				if off and on and off <= BG.giantRadius(row, (on - k.from).Magnitude) then
					n += 1
					spark(s, root.Position, C.Giant, 6)
				end
			end
		end
	elseif not live and not k.outSaid then
		k.outSaid = true
		sound(s, "GiantOut", k.apex or k.from)
	end
end

-- The server's word that `shooter`'s held beam is off (its time, a fresh click, another weapon
-- out, its fighter down): it dies away from now.
local function onGiantOff(shooter: any)
	local s = fx
	if not s then
		return
	end
	local now = os.clock()
	local whose = if typeof(shooter) == "Instance" and shooter:IsA("Player") then shooter else nil
	for _, k in s.giants do
		if k.held and k.shooter == whose then
			k.lasts = math.min(k.lasts, now - k.t0)
		end
	end
	if whose == player and giantUi and giantUi.lasts then
		giantUi.lasts = math.min(giantUi.lasts, now - giantUi.firedAt)
	end
end

-- Every frame while there's a charge, a beam or your own bar (its own render step: giantBind).
function giantStep(dt: number)
	local s = fx
	local now = os.clock()
	local busy = false
	local row = ROW.BrawlGiant
	if s and row and running() then
		local server = workspace:GetServerTimeNow()
		for shooter, k in s.charges do
			if not shooter.Parent or (k.outAt and now - k.outAt >= GIANT.out) then
				chargeEnd(s, shooter)
			else
				busy = true
				chargeDraw(s, k, shooter, row, server, now)
				-- (A clone ring's clones charge with it: the same glow at each clone's gun.)
				local function make(): any?
					return take(s, "charge")
				end
				local function done(t: any)
					chargeEnd(s, shooter, t)
				end
				for _, t in Clones.twins(k, shooter, make, done) do
					chargeDraw(s, t, shooter, row, server, now)
				end
			end
		end
		for i = #s.giants, 1, -1 do
			local k = s.giants[i]
			if now - k.t0 >= (k.lasts or row.Lasts) + row.Fade then
				giantEnd(s, i)
			elseif k.held then
				busy = true
				giantHeld(s, k, dt, now) -- (Shared's GIANT_SUSTAINED: it's the gun's, wherever that points)
			else
				busy = true
				giantDraw(k, now)
			end
		end
		if giantBarDraw(s, now) then
			busy = true
		end
	else
		giantBarOff()
	end
	if not busy and giantBound then
		giantBound = false
		RunService:UnbindFromRenderStep(GIANT_STEP)
	end
end

-- Every frame, while there's anything -------------------------------------------------------------

-- A shell's burst, and an orb's with its arcs on to whoever it jumped to.
local function flakBurst(s: any, at: Vector3)
	local row = ROW.BrawlFlak
	local r = rig(s, "Flak")
	r.att.WorldPosition = at
	r.smoke:Emit(6)
	r.fire:Emit(5)
	r.shrapnel:Emit(18)
	ball(s, at, C.Flak, 1.5, row.Radius * 0.85, 0.26)
	flash(s, at, C.Flak, 36, 6, 0.22)
	sound(s, "FlakBurst", at)
end

local function seekBurst(s: any, at: Vector3, arcs: any)
	local row = ROW.BrawlSeeker
	local r = rig(s, "Seek")
	r.att.WorldPosition = at
	r.ring:Emit(18)
	r.core:Emit(3)
	ball(s, at, C.Seeker, 1, row.Radius, 0.24)
	flash(s, at, C.Seeker, 26, 5, 0.2)
	sound(s, "SeekBurst", at)
	if type(arcs) == "table" then
		for i, to in arcs do
			if i > CAPS.arc or typeof(to) ~= "Vector3" then
				break
			end
			arc(s, at, to)
			spark(s, to, C.Seeker, 10)
		end
	end
end

function step(dt: number)
	local s = fx
	if not s then
		return
	end
	local now = os.clock()
	local n = 0
	table.clear(movedParts)
	table.clear(movedTo)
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
				if k.item.wrap then
					k.item.wrap.Enabled = false
				end
				Trails.rest(k.item.far)
			else
				Trails.rest(farOf[k.part])
			end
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
	for id, k in s.shells do
		local t = now - k.t0
		if k.endLen and k.vel.Magnitude * t >= k.endLen then
			endShell(s, id) -- (CATCH: it has got to where the server burst it)
			flakBurst(s, k.endAt)
		elseif t > k.life + LATE then
			endShell(s, id)
		else
			n += 1
			movedParts[n] = k.shell.part
			local at = k.from + k.vel * math.min(t, k.life)
			if k.lead and t < k.blend then
				at += k.lead * (1 - t / k.blend) -- (OWN_ORIGIN: yours, sliding onto the server's path)
			end
			movedTo[n] = CFrame.new(at)
		end
	end
	for id, k in s.orbs do
		if k.endAt then
			-- (CATCH: straight to where the server burst it, and its burst on arrival.)
			local to = k.endAt - k.pos
			local go = k.speed * dt
			if to.Magnitude <= go then
				endOrb(s, id)
				seekBurst(s, k.endAt, k.endArcs)
			else
				k.pos += to.Unit * go
				n += 1
				movedParts[n] = k.orb.part
				movedTo[n] = CFrame.new(k.pos)
			end
		elseif now - k.t0 > k.life + LATE then
			endOrb(s, id)
		else
			local target: BasePart? = k.target
			if target and target.Parent then
				local want = target.Position - k.pos
				if want.Magnitude > 0.5 then
					k.dir = BG.turn(k.dir, want.Unit, k.turn * dt)
				end
			end
			if now - k.t0 < k.life then
				k.pos += k.dir * (k.speed * dt)
			end
			n += 1
			movedParts[n] = k.orb.part
			if k.lead and now - k.t0 < k.blend then
				-- (OWN_ORIGIN: yours, sliding onto the server's path)
				movedTo[n] = CFrame.new(k.pos + k.lead * (1 - (now - k.t0) / k.blend))
			else
				movedTo[n] = CFrame.new(k.pos)
			end
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local balls = s.balls
	for i = #balls, 1, -1 do
		local k = balls[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.part.CFrame = AWAY
			give(s, k.pool, k.part)
			balls[i] = balls[#balls]
			balls[#balls] = nil
		else
			local r = k.r0 + (k.r1 - k.r0) * (1 - (1 - a) * (1 - a))
			k.part.Size = Vector3.one * (r * 2)
			k.part.Transparency = k.clear + (1 - k.clear) * a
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
	local arcs = s.arcs
	for i = #arcs, 1, -1 do
		local k = arcs[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			for _, b in k.arc.beams do
				b.Enabled = false
			end
			give(s, "arc", k.arc)
			arcs[i] = arcs[#arcs]
			arcs[#arcs] = nil
		elseif a >= 0.5 and not k.again then
			k.again = true
			lay(k.arc, k.from, k.to) -- (struck again along a new path: lightning's flicker)
		end
	end
	for id, k in s.patches do
		if now >= k.untilT then
			endPatch(s, id)
		end
	end
	for root, k in s.burns do
		if now >= k.untilT or not root.Parent then
			endBurn(s, root)
		else
			k.burn.att.WorldPosition = root.Position
		end
	end
	local loud = false
	for _, k in s.roars do
		if k.roar.sound.IsPlaying then
			if now - k.last > QUIET then
				k.roar.sound:Stop()
			else
				loud = true
			end
		end
	end
	if
		conn
		and not loud
		and #streaks == 0
		and #balls == 0
		and #lights == 0
		and #arcs == 0
		and not next(s.shells)
		and not next(s.orbs)
		and not next(s.patches)
		and not next(s.burns)
	then
		conn:Disconnect()
		conn = nil
	end
end

-- The server's word ------------------------------------------------------------------------------

local function isPart(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("BasePart")
end

-- client/Gun's OWN_SHOT_ORIGIN, for something of YOURS that flies (a shell, an orb) and that the
-- server has leaving from `from` at `speed`: it's drawn leaving your own muzzle instead, as you
-- hold the gun in this frame. Returns how far that is from the server's start (to be added to
-- where the server's path has it, fading to nothing) and the seconds it fades over: it closes on
-- the true path at a quarter of its speed, in a tenth to half a second, so it bursts where the
-- server says. Nil for anybody else's, with the switch off or with no gun in your hand.
local function ownLead(id: string, shooter: any, from: Vector3, speed: number): (Vector3?, number?)
	if shooter ~= player then
		return nil, nil
	end
	local muzzle = Gun.muzzleOf(player, id)
	if not (OWN_ORIGIN and muzzle) then
		Gun.drawnFrom(id, from)
		return nil, nil
	end
	Gun.drawnFrom(id, muzzle)
	local lead = muzzle - from
	return lead, math.clamp(lead.Magnitude / math.max(speed * 0.25, 1), 0.1, 0.5)
end

local function onFlak(id: any, shooter: any, from: any, vel: any, life: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" or type(life) ~= "number" then
		return
	end
	local s = state()
	if shooter ~= player and vel.Magnitude > 1 then
		shotFx(s, "BrawlFlak", from, vel.Unit, shooter)
	end
	endShell(s, id)
	local shell = take(s, "shell")
	if not shell then
		return
	end
	local lead, slide = ownLead("BrawlFlak", shooter, from, vel.Magnitude)
	shell.part.CFrame = CFrame.new(from + (lead or Vector3.zero))
	shell.trail:Clear()
	shell.trail.Enabled = true
	Trails.wake(shell.far)
	s.shells[id] = { shell = shell, from = from, vel = vel, t0 = os.clock(), life = life, lead = lead, blend = slide }
	wake()
end

local function onFlakEnd(id: any, at: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	local k = s.shells[id]
	if BG.Far and k and not k.endLen then
		local speed = k.vel.Magnitude
		local gone = speed * math.min(os.clock() - k.t0, k.life)
		local full = if speed > 1 then (at - k.from):Dot(k.vel) / speed else 0
		if full - gone > CATCH and full - gone < speed * CATCH_MOST then
			k.endLen, k.endAt = full, at
			k.life = math.max(k.life, full / speed)
			return
		end
	end
	endShell(s, id)
	flakBurst(s, at)
end

-- Where a round of the scatter gun's ended: a spark, hot if it was on someone.
local function sparkBody(s: any, at: Vector3)
	spark(s, at, C.TracerHot, 6)
end

local function sparkWall(s: any, at: Vector3)
	spark(s, at, C.Tracer, 4)
end

-- ...and one of the napalm minigun's: a lick of fire.
local function lick(s: any, at: Vector3)
	local r = rig(s, "Lick")
	r.att.WorldPosition = at
	r.fire:Emit(4)
end

-- ...or, with Shared's NAPALM_MG_BLASTS, a blast going off as the launcher's glob does: a swell
-- of flame, fire, gobs of it thrown out and smoke, a flash and a whoomph (thinned: BLAST_FULL).
local function burstAt(s: any, at: Vector3)
	local now = os.clock()
	local r = rig(s, "Blast")
	r.att.WorldPosition = at
	if now - s.blastAt < BLAST_FULL then
		r.fire:Emit(5)
		return
	end
	s.blastAt = now
	r.fire:Emit(10)
	r.gobs:Emit(5)
	r.smoke:Emit(2)
	ball(s, at, C.Napalm, BLAST_SWELL[1], BLAST_SWELL[2], BLAST_SWELL[3], "swell", 0.3)
	if now - s.blastLit >= BLAST_LIGHT then
		s.blastLit = now
		flash(s, at, C.Napalm, 26, 4, 0.35)
	end
	if now - s.blastHeard >= BLAST_HEARD then
		s.blastHeard = now
		sound(s, "NapalmBurst", at)
	end
end

-- Rounds drawn from a muzzle to where each ended (the scatter gun's, the napalm minigun's).
local function onRounds(id: string, pool: string, tail: number, shooter: any, muzzle: any, ends: any, bodies: any)
	if typeof(muzzle) ~= "Vector3" or type(ends) ~= "table" then
		return
	end
	local s = state()
	local row = ROW[id]
	local from = muzzle
	if shooter == player then
		from = Gun.muzzleOf(player, id) or muzzle -- (yours: from the gun as you're holding it)
		Gun.drawnFrom(id, from)
	end
	local flesh = if type(bodies) == "number" then bodies else 0
	local fiery = id == "BrawlNapalm"
	local first: Vector3? = nil
	for i, to in ends do
		if i > 16 or typeof(to) ~= "Vector3" then
			break
		end
		local d = to - from
		local len = d.Magnitude
		if len > 2 then
			local dir = d / len
			first = first or dir
			-- (Shared's BRAWL_GUN_REACH: a far one is drawn faster, to arrive no later than
			-- the row's RoundTime, and a bare streak as much longer.)
			local speed = row.RoundSpeed
			local long = tail
			if row.RoundTime and len > speed * row.RoundTime then
				speed = len / row.RoundTime
				long = tail * speed / row.RoundSpeed
			end
			local land = nil
			if fiery then
				land = if len >= row.Range - 3 then nil elseif row.Blast then burstAt else lick
			elseif bit32.btest(flesh, bit32.lshift(1, i - 1)) then
				land = sparkBody
			elseif len < row.Range - 3 then
				land = sparkWall
			end
			local p = streak(s, pool, from, dir, len, speed, long, land)
			if not p then
				break
			end
			if not fiery then
				s.tracers += 1
				p.Color = if s.tracers % 4 == 0 then C.TracerHot else C.Tracer
				if i % ROUND_RIBBONS == 1 then
					farTrail(p, C.Tracer, 3, 0.7, facing(dir) + from) -- (client/Trails' GUN_TRAILS: behind two of a volley's eight)
				end
			end
		end
	end
	if shooter ~= player and first then
		shotFx(s, id, from, first, shooter)
	end
	wake()
end

local function onNova(shooter: any, centre: any, turn: any, lens: any)
	local row = ROW.BrawlNova
	local n = row.Bolts
	local far = row.Far == true -- (Shared's BRAWL_GUN_REACH: two bytes a bolt, whole studs)
	if
		typeof(centre) ~= "Vector3"
		or typeof(turn) ~= "CFrame"
		or typeof(lens) ~= "buffer"
		or buffer.len(lens) < (if far then n * 2 else n)
	then
		return
	end
	local s = state()
	-- (Your own leaves from the middle of you, where your eye is: its bolts are first drawn well
	-- clear of your head and it has no shell of light, or every nova would white out your view.)
	local mine = shooter == player
	if mine then
		-- (client/Gun's OWN_SHOT_ORIGIN: from the middle of you as you are in this frame, not
		-- where the server had you.)
		local c = player.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if OWN_ORIGIN and root and root:IsA("BasePart") then
			centre = root.Position
		end
		Gun.drawnFrom(row.Id, centre, true)
	end
	local near = mine and not farView() -- (the cinematic view: its shell of light and all, as anybody's)
	local clear = if near then NOVA_CLEAR_MINE else NOVA_CLEAR
	if near then
		flash(s, centre, C.NovaGlow, 20, 2, 0.2)
	else
		if not mine then
			shotFx(s, row.Id, centre, Vector3.yAxis, shooter) -- (yours flashed and sounded on the click)
		end
		ball(s, centre, C.NovaGlow, 1, 11, 0.3)
		flash(s, centre, C.NovaGlow, 32, 5, 0.25)
	end
	local lines = spheres[n]
	if not lines then
		lines = BG.sphere(n)
		spheres[n] = lines
	end
	local sparks = 0
	local function wall(s2: any, at: Vector3)
		spark(s2, at, C.NovaGlow, 5)
	end
	for i = 1, n do
		local len = if far then buffer.readu16(lens, (i - 1) * 2) else buffer.readu8(lens, i - 1) / 2
		if len > clear + 2 then
			-- (One that stopped on a wall sparks there: ten of them at the most.)
			local land = nil
			if len < row.Reach - 1 and sparks < 10 then
				sparks += 1
				land = wall
			end
			local dir = turn:VectorToWorldSpace(lines[i])
			local seen = len - clear
			if SLOW and seen > NOVA_SEEN then
				seen, land = NOVA_SEEN, nil -- (drawn no farther: see NOVA_SEEN)
			end
			local bolt = streak(s, "bolt", centre + dir * clear, dir, seen, row.Speed, NOVA_TAIL, land)
			if not bolt then
				break
			end
			if i % NOVA_RIBBONS == 1 then
				farTrail(bolt, C.Nova, 3, 0.7, facing(dir) + (centre + dir * clear)) -- (client/Trails' GUN_TRAILS: behind ten of its sixty)
			end
		end
	end
	wake()
end

local function onSeek(id: any, shooter: any, from: any, way: any, life: any, target: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(way) ~= "Vector3" or type(life) ~= "number" then
		return
	end
	local s = state()
	local row = ROW.BrawlSeeker
	if shooter ~= player then
		shotFx(s, row.Id, from, way, shooter)
	end
	endOrb(s, id)
	local orb = take(s, "orb")
	if not orb then
		return
	end
	local lead, slide = ownLead(row.Id, shooter, from, row.Speed)
	orb.part.CFrame = CFrame.new(from + (lead or Vector3.zero))
	orb.trail:Clear()
	orb.trail.Enabled = true
	orb.wake.Enabled = true
	Trails.wake(orb.far)
	s.orbs[id] = {
		orb = orb,
		pos = from,
		dir = way,
		lead = lead,
		blend = slide,
		t0 = os.clock(),
		life = life,
		speed = row.Speed,
		turn = math.rad(row.Turn),
		target = if isPart(target) then target else nil,
	}
	wake()
end

local function onSeekAim(id: any, at: any, _way: any, target: any)
	local s = fx
	local k = s and s.orbs[id]
	if k then
		k.target = if isPart(target) then target else nil
		if typeof(at) == "Vector3" then
			k.pos = k.pos:Lerp(at, 0.35) -- (towards where the server has it, gently)
		end
	end
end

local function onSeekEnd(id: any, at: any, arcs: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	local k = s.orbs[id]
	if BG.Far and k and not k.endAt then
		local gap = (at - k.pos).Magnitude
		if gap > CATCH and gap < k.speed * CATCH_MOST then
			k.endAt, k.endArcs = at, arcs
			return
		end
	end
	endOrb(s, id)
	seekBurst(s, at, arcs)
end

local function onPatch(id: any, at: any, seconds: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" or type(seconds) ~= "number" then
		return
	end
	local s = state()
	local k = s.patches[id]
	if not k and ROW.BrawlNapalm.Blast then
		-- (A blast's fire, Shared's NAPALM_MG_BLASTS: a bed the launcher's patch wide.)
		local bed = take(s, "bed")
		if not bed then
			return
		end
		bed.part.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		bed.fire.Enabled = true
		bed.tongues.Enabled = true
		bed.sparks.Enabled = true
		if s.lit < BED_LIT then
			s.lit += 1
			bed.lit = true
			bed.light.Enabled = true
		end
		k = { patch = bed, pool = "bed" }
		s.patches[id] = k
	elseif not k then
		local p = take(s, "patch")
		if not p then
			return
		end
		p.att.WorldPosition = at
		p.fire.Enabled = true
		p.sparks.Enabled = true
		k = { patch = p }
		s.patches[id] = k
	end
	k.untilT = os.clock() + seconds
	wake()
end

local function onAlight(root: any, seconds: any)
	if not isPart(root) or type(seconds) ~= "number" then
		return
	end
	local s = state()
	local k = s.burns[root]
	if not k then
		local b = take(s, "burn")
		if not b then
			return
		end
		b.att.WorldPosition = root.Position
		b.fire.Enabled = true
		k = { burn = b }
		s.burns[root] = k
	end
	k.untilT = os.clock() + seconds
	wake()
end

-- client/Gun's hook: your click with one of these out, the shot already sent.
local function fired(gun: any, muzzle: Vector3, _origin: Vector3, look: Vector3, _empty: boolean)
	if not running() then
		return
	end
	if gun.ChargeUp then
		giantClick() -- (Shared's GIANT_SUSTAINED: a fresh press while your beam is on ends it)
		return -- (the giant laser: a held button's click. Its charge is drawn off the server's word.)
	end
	if gun.Beam then
		-- (The super laser: a held button's click. Its beam comes on, or is kept on; it's drawn
		-- every frame from here on, not off this.)
		local s = state()
		local k = s.lasers[player]
		local row = ROW[gun.Id] or gun
		if not (k and k.mine and not k.outAt and k.row == row) then
			k = laserOn(s, player, true, 0, row)
		end
		if k then
			k.fedAt = os.clock()
		end
		Gun.kick(gun)
		return
	end
	shotFx(state(), gun.Id, muzzle, look, player)
	Gun.kick(gun)
end

function BrawlGuns.init(context: any)
	if inited or not BG.On then
		return
	end
	inited = true
	ctx = context
	if BG.Far then
		-- (Shared's BRAWL_GUN_REACH: how far every gun reaches, as the server measured the town.)
		local function far()
			BG.reach(gs:GetAttribute(BG.ReachAttr))
		end
		far()
		gs:GetAttributeChangedSignal(BG.ReachAttr):Connect(far)
	end
	if BG.SuperLaser or BG.SpiralLaser then
		local function watch(p: Player)
			p:GetAttributeChangedSignal(BG.LaserOn):Connect(function()
				laserTold(p)
			end)
		end
		for _, p in Players:GetPlayers() do
			watch(p)
		end
		Players.PlayerAdded:Connect(watch)
	end
	if BG.GiantLaser then
		local function watch(p: Player)
			p:GetAttributeChangedSignal(BG.GiantCharge):Connect(function()
				giantTold(p)
			end)
			giantTold(p)
		end
		for _, p in Players:GetPlayers() do
			watch(p)
		end
		Players.PlayerAdded:Connect(watch)
	end
	for _, row in BG.Rows do
		Gun.onArsenalFor[row.Arsenal] = fired
	end
	local told: (what: any, a: any, b: any, c: any, d: any, e: any, f: any) -> ()
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if kind ~= BG.Event then
			return
		end
		if what == "gap" then
			-- (Studio, the server's debug `career brawlguns gap`: where your own shots were drawn from.)
			local lines = Gun.gaps(a == true)
			print(
				"[Career/BrawlGuns] your own shots, own origin "
					.. tostring(OWN_ORIGIN)
					.. ": "
					.. (if #lines > 0 then table.concat(lines, " | ") else "none drawn")
			)
			return
		end
		-- client/Gun's OWN_SHOT_ORIGIN: the word of something of YOURS leaving (b: the shooter; a
		-- round's, a) is drawn in this frame's render step, from the gun as it's held then; and
		-- whatever comes in behind it this frame waits its turn (a shell's end after the shell).
		local mine = (what == "scatter" or what == "napalm" or what == "nova" or what == "giant") and a == player
			or (what == "flak" or what == "seek") and b == player
		if OWN_ORIGIN and (mine or Gun.lateWaiting()) then
			Gun.late(function()
				told(what, a, b, c, d, e, f)
			end)
			return
		end
		told(what, a, b, c, d, e, f)
	end)
	function told(what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if what == "clear" then
			shut()
			return
		elseif not running() then
			return -- (a word that came in after the brawl ended: nothing's drawn for it)
		end
		if what == "flak" then
			onFlak(a, b, c, d, e)
		elseif what == "flakEnd" then
			onFlakEnd(a, b)
		elseif what == "scatter" then
			onRounds("BrawlScatter", "tracer", 8, a, b, c, d)
		elseif what == "napalm" then
			if ROW.BrawlNapalm.Blast then
				onRounds("BrawlNapalm", "glob", 1.3, a, b, c, d) -- (Shared's NAPALM_MG_BLASTS)
			else
				onRounds("BrawlNapalm", "ember", 3.2, a, b, c, d)
			end
		elseif what == "nova" then
			onNova(a, b, c, d)
		elseif what == "spark" then
			if typeof(a) == "Vector3" then
				spark(state(), a, C.Nova, 12)
			end
		elseif what == "seek" then
			onSeek(a, b, c, d, e, f)
		elseif what == "seekAim" then
			onSeekAim(a, b, c, d)
		elseif what == "seekEnd" then
			onSeekEnd(a, b, c)
		elseif what == "patch" then
			onPatch(a, b, c)
		elseif what == "patchEnd" then
			if fx and type(a) == "number" then
				endPatch(fx, a)
			end
		elseif what == "alight" then
			onAlight(a, b)
		elseif what == "giant" then
			onGiant(a, b, c, d, e, f)
		elseif what == "giantOff" then
			onGiantOff(a)
		elseif what == "giantLost" then
			onGiantLost(a)
		end
	end
	local function check()
		if not running() then
			shut()
		end
	end
	gs:GetAttributeChangedSignal("CareerBrawl"):Connect(check)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(check)
end

return BrawlGuns
