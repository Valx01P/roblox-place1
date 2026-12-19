-- ModuleScript → Server.Nights.Career.Helicopter
-- The police helicopter, for Career/CopTiers (its helper, as CopTiers is Cops': not one of
-- Career/init's parts). 2026-12-14, the owner: "they also have a police helicopter that will
-- shine a light on you, so your location is always revealed unless you take it down, even if
-- you're in a car or something, so if players want to keep fighting the cops, they'll get their
-- action, the helicopter just reveals your location, they dont attack you".
--
-- It's called once the response reaches the elite (CopTiers.tier() >= HELI_TIER) with someone
-- wanted. 2026-12-14, the owner: "maybe, like level 4, the helicopter appears": HELI_TIER 4, where
-- it first came with the Super SWAT (HELI_TIER = 3: as it did, and the elite's unlock again needs
-- one shot down: CopTiers.tier). HELI_DELAY seconds later it's in the air HELI_FROM studs off,
-- and flies in. Over the
-- wanted it circles (HELI_ORBIT studs round them, HELI_HEIGHT up), its searchlight on one of them
-- (each of several in turn, HELI_SWITCH seconds).
-- While it's on station:
--   the police know where every wanted player is, in a house, in a car, anywhere. Every
--   HELI_KNOW seconds: their wanted time is kept up (Cops' spotted: it can't run out), their
--   last-known spot is where they are, a strong unit too far off gets back in and drives to them
--   (as Cops' intel has it do, as often as the road takes it HELI_ROAD studs nearer; from where
--   the road ends its officers walk), every officer after one of them walks to where they ARE,
--   not where he last saw them, an officer at the scene with nobody to go after is sent after the
--   nearest of them, and with nobody on their way to anyone another car is sent (HELI_SEND). It
--   tells them where; it's still an officer's own eyes that let him fire.
--   the one in its light is lit (attr CareerSpotlit: to an officer's eyes as one with a torch on,
--   Cops' sightRange).
--   It never attacks: nothing it does in the air hurts anyone (its wreck coming down can).
--   (The plain one, that is. The gunship, below, is the one that fires.)
-- A player's weapons bring it down (server/Gun's carTarget, as a police car takes them: HELI_HP of
-- them; a round is its gun's Damage × Vehicles.Wreck.GunMult, a fire bolt 10, a glob of napalm 8,
-- the flamethrower 2 a tick). It smokes from half, and at nothing spins down (HELI_FALL seconds)
-- and goes up where it lands (HELI_CRASH_CLEAR: open ground, picked as it's hit, the nearest
-- with room for it): a blast and a fire that are the police's own (CopTiers.blast,
-- Flame's opts.police: they hurt a player who's under it, no officer and no car of theirs, and
-- tell nobody where anyone is), and the wreck left there. From then the police know only what
-- their own eyes tell them, and the wanted time runs out as it always did. Another is called
-- HELI_AGAIN seconds after one goes down, if the response is still at HELI_TIER and someone is
-- still being hunted (lose them in that time and none comes until they're seen again): HELI_MAX
-- in a night. With nobody being hunted for HELI_LEAVE seconds it flies off (and comes back the
-- same way).
-- The gunship (HELI_GUNSHIP). 2026-12-14, the owner: "at level 5 the helicopter appears, but maybe
-- it also tries shooting at you, so maybe the police copter on the roof is one of the gun
-- variants". From tier GUNSHIP_TIER the helicopter that comes is armed: a stub wing each side
-- with a gun pod under it. It's the spotter in everything above, and it fires at whoever its
-- light is on. A plain one in the air when the response gets there turns away, and the gunship is
-- called GUNSHIP_RELIEF seconds later (not counted as one shot down).
--   A pass: every GUNSHIP_GAP (+ up to GUNSHIP_JITTER) seconds on station, the first one
--   GUNSHIP_FIRST seconds after it arrives. First the tell, GUNSHIP_TELL seconds: two red sight
--   lines from its pods to the ground where they stand NOW, that patch lit red and tightening,
--   its searchlight gone red, a tone that climbs (client Career/Energy's "gunTell"; no text). The
--   mark doesn't follow them.
--   Then GUNSHIP_BOLTS red bolts, GUNSHIP_EACH seconds apart, walked along GUNSHIP_LINE studs of
--   ground through the mark, away from the helicopter. A bolt ends on the first solid thing in its
--   way (a roof, a car, a tree: nothing passes through), and burns GUNSHIP_SHARE of their max
--   health off a player on foot within GUNSHIP_NEAR studs of where it ended, at their feet's
--   height. Nobody else and nothing else is touched: no officer, no police car, no bystander, no
--   glass. "accuracy however doesnt improve among cops": someone who keeps walking is out from
--   under it before the first bolt (a walk is 12 studs a second: 19 studs in the tell).
--   It holds its fire, and looks again GUNSHIP_LOOK seconds later, at someone in a seat or with
--   anything between its pods and them.
-- HELI_GUNSHIP = false: the helicopter at every tier is the plain one, which never fires.
-- The body is built here from parts (no store asset): the hull, canopy and cowl ellipsoids
-- (SpecialMesh spheres, as LootLooks' Kit), the boom, skids and mast cylinders. The clients spin
-- its rotors and swing its lamp (client Career/Helicopter): `Rotor`, `TailRotor` and `Lamp` hang
-- off the body on Motor6Ds for that; `LightHead` (the shadow-casting SpotLight: a light reaches
-- 60 studs, so it rides down the beam to within reach of the ground) and `Spot` (the beam's far
-- end) are loose parts the clients place every frame, and this file ten times a second.
-- build(at, opts): opts.guns adds the gunship's pods, `GunPodL` and `GunPodR`, the model's own
-- children, each with an Attachment `Muzzle` at its barrels' end that looks the way the body
-- does. build(at) is the plain one, as it always was.
-- Its sound is a stand-in: the generator's diesel loop pitched up, and the light hum for a
-- turbine's whine. (A real rotor loop would be better: the lead's to pick.)
--
--   Helicopter.ON                    its switch (HELICOPTER), for CopTiers
--   Helicopter.TIER                  the tier it first comes with (HELI_TIER)
--   Helicopter.bind(kit)             Cops' helpers, as CopTiers has them
--   Helicopter.start() · clear()     a heist's start / end
--   Helicopter.up() -> boolean       on station: the police know where the wanted are
--   Helicopter.downed() -> number    shot down tonight
--   Helicopter.hurry(seconds)        the next is called that soon at the latest
--   Helicopter.model() -> Model?     the one in the air (or falling)
--   Helicopter.debug(d)              career heli [call | here | hit <n> | shoot <gun> | down | off |
--                                    gunship | gunhere | pass]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: the gunship's bolt takes nothing off someone mid-roll)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
-- 2026-12-18: the ground units act on its light (Career/Pursuit: its own file, switch,
-- SPOTLIGHT_PURSUIT, and numbers). Its hooks here: `know` (a unit it has running for its car is
-- left to it; its own word after this file's), bind, the debug word `heli light`.
local Pursuit = require(script.Parent.Pursuit)

local Server = script.Parent.Parent.Parent

local Helicopter = {}

-- Tunables ---------------------------------------------------------------------------------------------

-- 2026-12-14: the helicopter (the header). false: none comes; the tiers are as they are.
local HELICOPTER = true
-- What a player's weapons must take off it (a cruiser is 100, the SWAT's SUV its multiple). As a
-- car takes them, a round is its gun's Damage × 4: seventy-five of the AK's (eight seconds of it,
-- every round landing), thirty-eight of the pistol's (three magazines and more), a hundred and
-- eighty-eight of the minigun's pellets (seven seconds), thirty fire bolts. It's 55 studs up and
-- moving, so count on twice that.
local HELI_TIER = 4 -- the response's tier it first comes with (3: with the Super SWAT, as it first did)
local HELI_HP = 300
local HELI_DELAY = 10 -- seconds from the call to its being in the air
local HELI_FROM = 520 -- studs off it starts from (about six seconds' flight)
local HELI_HEIGHT = 55 -- studs over whoever it's on
local HELI_ORBIT = 30 -- radius of its circle over them
local HELI_CRUISE = 20 -- studs/s round the circle (a lap in nine seconds)
local HELI_SPEED = 95 -- studs/s at the most: coming in, and after a car
local HELI_KNOW = 0.5 -- seconds between its words to the ground
local HELI_REACH = 220 -- studs from the wanted an idle officer is sent after them from (Cops' REDEPLOY)
local HELI_ROAD = 60 -- studs nearer the road must take a strong unit for it to drive on (else its officers walk)
local HELI_SEND = 25 -- seconds between cars sent, while nobody's on their way to anyone
local HELI_SWITCH = 12 -- seconds its light stays on one of several
local HELI_AGAIN = 150 -- seconds after one's shot down before the next is called
local HELI_MAX = 3 -- a night
local HELI_LEAVE = 45 -- seconds with nobody wanted before it flies off
local HELI_FALL = 3.4 -- seconds from the last hit to the ground
-- Its coming, its being hit and its going down, said on the game's notify bar: off. 2026-12-14,
-- the owner: "i dont want that text popup ... or any in general of that style". Its rotors, its
-- light on you and its fall say it. true: the three lines are back (as they were till this).
local HELI_ANNOUNCE = false
-- 2026-12-14, the owner: "ideally when the helicopter crashes, it crashes on the ground, not falls
-- on an object". Where it comes down is picked before it falls: the nearest open ground to where
-- it was hit (the terrain itself: a street, a yard, a field; never a roof, a car, a tree, a fence
-- or water) with room for the wreck, and it's steered there, over what's between rather than
-- through it. false: ahead of it a way, onto whatever is under that (as it was before this).
local HELI_CRASH_CLEAR = true
local HELI_CRASH_SEEK = 98 -- studs round where it was hit that it looks, nearest first (none: as with false)
local HELI_CRASH_ROOM = 13 -- studs round the spot that must be ground and nothing else (the wreck's half-length)
local HELI_CRASH_SLOPE = 3 -- studs that ground may rise or fall across it
local HELI_CRASH_GLIDE = 45 -- studs/s it makes toward a spot further off (that much longer in the air)
-- 2026-12-14: the gunship (the header). false: the helicopter never fires, at any tier.
local HELI_GUNSHIP = true
local GUNSHIP_TIER = 5 -- the response's tier from which the helicopter that comes is armed
local GUNSHIP_RELIEF = 4 -- seconds after a plain one turns away that the gunship's called
local GUNSHIP_FIRST = 6 -- seconds on station before its first pass
local GUNSHIP_GAP = 9 -- seconds from one burst's end to the next tell...
local GUNSHIP_JITTER = 4 -- ...and up to this many more
local GUNSHIP_LOOK = 1.5 -- seconds before it looks again at someone it can't fire on (a roof, a seat)
local GUNSHIP_TELL = 1.6 -- seconds its sights are on the ground before the burst
local GUNSHIP_BOLTS = 10 -- a burst
local GUNSHIP_EACH = 0.12 -- seconds between them
local GUNSHIP_LINE = 16 -- studs of ground the burst walks, the mark at its middle
local GUNSHIP_SPREAD = 0.7 -- studs a bolt may fall off that line
local GUNSHIP_NEAR = 3 -- studs from where a bolt ends that it burns a player on foot
local GUNSHIP_SHARE = 0.04 -- of their max health, a bolt

local TAG = "CareerPoliceHeli"
local BLACK = Color3.fromRGB(22, 24, 30)
local WHITE = Color3.fromRGB(176, 180, 186) -- (a grey white: a true one glares under its own lights)
local CHARCOAL = Color3.fromRGB(34, 36, 38)
local STEEL = Color3.fromRGB(70, 74, 80)
local GLASS = Color3.fromRGB(28, 40, 52)
local BEAM = Color3.fromRGB(226, 236, 255)
local GUN_RED = Color3.fromRGB(255, 36, 30) -- (the gunship's lenses: the laser guns' red)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- (built in)
local FIRE = "rbxasset://textures/particles/fire_main.dds"

-- State ----------------------------------------------------------------------------------------------

type Craft = {
	model: Model,
	root: BasePart,
	lamp: BasePart,
	head: BasePart,
	spot: BasePart,
	move: AlignPosition,
	turn: AlignOrientation,
	state: string, -- "In" | "On" | "Out" | "Fall" | "Show"
	hp: number,
	target: Player?,
	switchAt: number,
	centre: Vector3,
	angle: number,
	nextKnow: number,
	nextSend: number,
	idleSince: number?,
	since: number,
	by: Player?, -- (who brought it down)
	fall: any?,
	guns: boolean, -- (the gunship)
	pods: { Attachment }, -- (its muzzles)
	nextPass: number,
	pass: any?, -- (the pass it's on: { mark, along, at, n })
}

local K: any = nil
local GunMod: any = nil -- (server/Gun: its carTarget, and career heli shoot's carHit)
local craft: Craft? = nil
local folder: Folder? = nil
local sent, down = 0, 0
local callAt: number? = nil
local againAt = 0
local arrivedIn: number? = nil -- (the last one's seconds from the call to on station: career heli)
local lastWreck: string? = nil -- (where the last one came to rest, and on what: career heli)
local calledAt = 0
local conn: RBXScriptConnection? = nil
local night = 0
local rng = Random.new()
local leaving: { Craft } = {} -- (plain ones relieved by the gunship, on their way out)
local relieving = false -- (...and the gunship called in one's place isn't up yet)
local fired = { passes = 0, bolts = 0, caught = 0, hp = 0, held = 0 } -- (career heli: the gunship's)

Helicopter.ON = HELICOPTER
Helicopter.TIER = HELI_TIER
Helicopter.TAG = TAG

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function say(text: string)
	if HELI_ANNOUNCE and K then
		K.notify(text)
	end
end

-- The body -------------------------------------------------------------------------------------------

local ALONG_Z = CFrame.Angles(0, math.rad(90), 0) -- (a cylinder's axis is its X: this lays it fore and aft)
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- (...and this stands it up)

-- Forward is the body's -Z; every offset below is in its frame. opts.guns: the gunship's pods.
local function build(at: CFrame, opts: { guns: boolean? }?): Craft
	local m = Instance.new("Model")
	m.Name = "PoliceHelicopter"
	local root = Instance.new("Part")
	root.Name = "Body"
	root.Size = Vector3.new(6, 5, 10)
	root.Transparency = 1
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = at
	root.Parent = m
	m.PrimaryPart = root

	local function add(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
		shape: Enum.PartType?,
		onto: BasePart?,
		loose: boolean?
	): Part
		local base = onto or root
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Shape = shape or Enum.PartType.Block
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.CanTouch = false
		p.Massless = true
		p.CFrame = base.CFrame * offset
		if not loose then
			local w = Instance.new("WeldConstraint")
			w.Part0 = base
			w.Part1 = p
			w.Parent = p
		end
		p.Parent = m
		return p
	end
	local function round(p: Part): Part
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	-- (A part that turns on the body: the clients turn its Motor6D.)
	local function hinge(name: string, p: Part, offset: CFrame)
		local j = Instance.new("Motor6D")
		j.Name = name
		j.Part0 = root
		j.Part1 = p
		j.C0 = offset
		j.Parent = root
	end
	-- (A bar between two points of the body's frame.)
	local function bar(name: string, a: Vector3, b: Vector3, thick: number, color: Color3)
		local mid = (a + b) / 2
		add(
			name,
			Vector3.new(thick, thick, (b - a).Magnitude),
			CFrame.lookAt(mid, b),
			color,
			Enum.Material.Metal,
			Enum.PartType.Block
		)
	end
	local metal, cyl = Enum.Material.Metal, Enum.PartType.Cylinder

	-- The hull: one long drop, a white band round its waist, the canopy over its nose.
	round(add("Hull", Vector3.new(7.2, 6.4, 13.4), CFrame.new(0, 0, -0.4), BLACK))
	round(add("Band", Vector3.new(7.36, 1.5, 13.6), CFrame.new(0, -0.7, -0.4), WHITE))
	local canopy =
		round(add("Canopy", Vector3.new(6.5, 4.7, 6.6), CFrame.new(0, 0.85, -4.3), GLASS, Enum.Material.Glass))
	canopy.Transparency = 0.25
	canopy.Reflectance = 0.2
	round(add("Belly", Vector3.new(5.2, 2.2, 9), CFrame.new(0, -2.3, -0.2), CHARCOAL))
	-- The engine: a cowl on its back, two exhausts, the mast.
	local cowl = round(add("Cowl", Vector3.new(4.1, 2.7, 8.6), CFrame.new(0, 3.05, 1.7), CHARCOAL))
	for _, x in { -0.95, 0.95 } do
		add("Exhaust", Vector3.new(1.3, 0.7, 0.7), CFrame.new(x, 3.25, 5.9) * ALONG_Z, STEEL, metal, cyl)
	end
	add("Mast", Vector3.new(1.9, 0.8, 0.8), CFrame.new(0, 4.9, 0.6) * UPRIGHT, STEEL, metal, cyl)
	-- The boom: three lengths, each thinner, up to the fin.
	add("Boom", Vector3.new(6.4, 2.5, 2.5), CFrame.new(0, 0.75, 8) * ALONG_Z, BLACK, nil, cyl)
	add("Boom", Vector3.new(6.2, 1.85, 1.85), CFrame.new(0, 1.0, 13.5) * ALONG_Z, BLACK, nil, cyl)
	add("Boom", Vector3.new(5.6, 1.3, 1.3), CFrame.new(0, 1.25, 18.8) * ALONG_Z, BLACK, nil, cyl)
	add("BoomBand", Vector3.new(1.1, 1.92, 1.92), CFrame.new(0, 1.0, 15.6) * ALONG_Z, WHITE, nil, cyl)
	add("Fin", Vector3.new(0.3, 4.8, 2.4), CFrame.new(0, 3.2, 21.3) * CFrame.Angles(math.rad(-24), 0, 0), BLACK)
	add("FinTip", Vector3.new(0.32, 0.9, 2.1), CFrame.new(0, 5.25, 22.25) * CFrame.Angles(math.rad(-24), 0, 0), WHITE)
	add("Keel", Vector3.new(0.26, 1.7, 1.3), CFrame.new(0, 0.35, 21.5) * CFrame.Angles(math.rad(26), 0, 0), BLACK)
	add("Tailplane", Vector3.new(5.4, 0.22, 1.5), CFrame.new(0, 1.3, 18.3), BLACK)
	for _, x in { -2.7, 2.7 } do
		add("Tailplate", Vector3.new(0.2, 1.3, 1.6), CFrame.new(x, 1.3, 18.3), WHITE)
	end
	-- POLICE down both sides of the boom.
	for _, side in { -1, 1 } do
		local sign = add("Sign", Vector3.new(0.05, 1.5, 5.4), CFrame.new(side * 1.3, 1.0, 10.6), WHITE)
		sign.Transparency = 1
		sign.CanQuery = false
		local gui = Instance.new("SurfaceGui")
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.Parent = sign
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Text = "POLICE"
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = WHITE
		text.Parent = gui
	end
	-- The skids.
	for _, x in { -3.1, 3.1 } do
		add("Skid", Vector3.new(11.4, 0.5, 0.5), CFrame.new(x, -4.5, -0.4) * ALONG_Z, STEEL, metal, cyl)
		add(
			"SkidToe",
			Vector3.new(1.8, 0.5, 0.5),
			CFrame.new(x, -4.05, -6.8) * CFrame.Angles(math.rad(32), 0, 0) * ALONG_Z,
			STEEL,
			metal,
			cyl
		)
		for _, z in { -3.4, 2.8 } do
			bar("Strut", Vector3.new(x * 0.62, -2.5, z), Vector3.new(x, -4.5, z), 0.36, STEEL)
		end
	end
	-- The main rotor: a hub, four blades, and the blur of them.
	local hub =
		add("Rotor", Vector3.new(0.7, 1.9, 1.9), CFrame.new(0, 6.05, 0.6) * UPRIGHT, STEEL, metal, cyl, nil, true)
	hinge("RotorSpin", hub, CFrame.new(0, 6.05, 0.6) * UPRIGHT)
	-- (The hub's own frame is stood up: its X is the body's up.)
	add("Blade", Vector3.new(0.12, 1.15, 33), CFrame.new(0.2, 0, 0), CHARCOAL, nil, nil, hub)
	add("Blade", Vector3.new(0.12, 33, 1.15), CFrame.new(0.2, 0, 0), CHARCOAL, nil, nil, hub)
	local disc =
		add("Disc", Vector3.new(0.08, 33.6, 33.6), CFrame.new(0.2, 0, 0), Color3.fromRGB(8, 8, 10), nil, cyl, hub)
	disc.Transparency = 0.88
	disc.CastShadow = false
	disc.CanQuery = false -- (the blur's no target: a round has to find the body, the boom or a blade)
	-- The tail rotor, on the fin's left.
	local tail = add("TailRotor", Vector3.new(0.6, 0.7, 0.7), CFrame.new(0.75, 3.7, 21.5), STEEL, metal, cyl, nil, true)
	hinge("TailSpin", tail, CFrame.new(0.75, 3.7, 21.5))
	add("Blade", Vector3.new(0.08, 4.7, 0.45), CFrame.new(0.2, 0, 0), CHARCOAL, nil, nil, tail)
	add("Blade", Vector3.new(0.08, 0.45, 4.7), CFrame.new(0.2, 0, 0), CHARCOAL, nil, nil, tail)
	local tdisc =
		add("Disc", Vector3.new(0.06, 4.9, 4.9), CFrame.new(0.2, 0, 0), Color3.fromRGB(8, 8, 10), nil, cyl, tail)
	tdisc.Transparency = 0.86
	tdisc.CastShadow = false
	tdisc.CanQuery = false
	-- The searchlight, slung under the nose: a ball it turns on, the lamp, its lens.
	round(add("LampMount", Vector3.new(1.5, 1.5, 1.5), CFrame.new(0, -3.3, -4.3), CHARCOAL))
	local lamp = add("Lamp", Vector3.new(1, 1, 1), CFrame.new(0, -4.3, -4.3), CHARCOAL, nil, nil, nil, true)
	lamp.Transparency = 1
	lamp.CanQuery = false
	hinge("Gimbal", lamp, CFrame.new(0, -4.3, -4.3))
	add("LampCan", Vector3.new(1.7, 1.6, 1.6), ALONG_Z, CHARCOAL, metal, cyl, lamp)
	local lens = add(
		"Lens",
		Vector3.new(0.14, 1.36, 1.36),
		CFrame.new(0, 0, -0.86) * ALONG_Z,
		BEAM,
		Enum.Material.Neon,
		cyl,
		lamp
	)
	lens.CastShadow = false
	local a0 = Instance.new("Attachment")
	a0.Name = "A0"
	a0.Position = Vector3.new(0, 0, -1)
	a0.Parent = lamp
	-- The gunship's (opts.guns): a stub wing each side, a gun pod slung under its end. The pods are
	-- the model's own children, their frames the body's: a pod's Muzzle looks where the nose does.
	local pods: { Attachment } = {}
	if opts and opts.guns then
		for _, side in { -1, 1 } do
			add("Pylon", Vector3.new(3.4, 0.36, 2.2), CFrame.new(side * 4.9, -1.1, -0.6), STEEL, metal)
			local pod = round(
				add(
					if side < 0 then "GunPodL" else "GunPodR",
					Vector3.new(1.7, 1.7, 5.4),
					CFrame.new(side * 6.3, -1.75, -0.6),
					BLACK
				)
			)
			add("PodBand", Vector3.new(0.6, 1.56, 1.56), CFrame.new(0, 0, 0.7) * ALONG_Z, WHITE, nil, cyl, pod)
			for i = 0, 2 do
				local a = math.rad(90 + i * 120)
				add(
					"PodBarrel",
					Vector3.new(2.2, 0.24, 0.24),
					CFrame.new(math.cos(a) * 0.3, math.sin(a) * 0.3, -3) * ALONG_Z,
					STEEL,
					metal,
					cyl,
					pod
				)
			end
			local eye = add(
				"PodLens",
				Vector3.new(0.12, 0.7, 0.7),
				CFrame.new(0, 0, -2.55) * ALONG_Z,
				GUN_RED,
				Enum.Material.Neon,
				cyl,
				pod
			)
			eye.CastShadow = false
			local glint = Instance.new("PointLight")
			glint.Color = GUN_RED
			glint.Range = 8
			glint.Brightness = 1.2
			glint.Shadows = false
			glint.Parent = eye
			local muzzle = Instance.new("Attachment")
			muzzle.Name = "Muzzle"
			muzzle.Position = Vector3.new(0, 0, -4.15)
			muzzle.Parent = pod
			table.insert(pods, muzzle)
		end
		m:SetAttribute("Gunship", true)
	end
	-- Its lights: red to port, green to starboard, a white strobe on the fin, a red beacon below.
	local function light(name: string, where: Vector3, color: Color3)
		local p = round(add(name, Vector3.new(0.5, 0.5, 0.5), CFrame.new(where), color, Enum.Material.Neon))
		p.CastShadow = false
		p.CanQuery = false
		local l = Instance.new("PointLight")
		l.Color = color
		l.Range = 12
		l.Brightness = 1.4
		l.Parent = p
	end
	light("NavPort", Vector3.new(-3.66, -0.4, -1.4), Color3.fromRGB(255, 40, 40))
	light("NavStarboard", Vector3.new(3.66, -0.4, -1.4), Color3.fromRGB(40, 255, 90))
	light("Strobe", Vector3.new(0, 5.9, 22.6), Color3.fromRGB(255, 255, 255))
	light("Beacon", Vector3.new(0, -3.5, 1.6), Color3.fromRGB(255, 40, 40))
	-- Smoke off the engine, once it's hurt; fire, as it falls.
	local smoke = Instance.new("ParticleEmitter")
	smoke.Name = "Smoke"
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(Color3.fromRGB(40, 40, 40), Color3.fromRGB(90, 90, 90))
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 9) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(2.2, 3.4)
	smoke.Rate = 22
	smoke.Speed = NumberRange.new(4, 8)
	smoke.SpreadAngle = Vector2.new(25, 25)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Enabled = false
	smoke.Parent = cowl
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Fire"
	fire.Texture = FIRE
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 90, 30))
	fire.LightEmission = 0.8
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3.5), NumberSequenceKeypoint.new(1, 0.6) })
	fire.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	fire.Lifetime = NumberRange.new(0.5, 0.9)
	fire.Rate = 60
	fire.Speed = NumberRange.new(3, 7)
	fire.SpreadAngle = Vector2.new(40, 40)
	fire.Enabled = false
	fire.Parent = cowl
	-- The light itself (the header): the head rides down the beam, the spot is its far end.
	local function loose(name: string): Part
		local p = add(name, Vector3.new(1, 1, 1), CFrame.new(0, -30, 0), BEAM, nil, nil, nil, true)
		p.Transparency = 1
		p.Anchored = true
		p.CanQuery = false
		p.CastShadow = false
		return p
	end
	local head = loose("LightHead")
	local spotlight = Instance.new("SpotLight")
	spotlight.Name = "Searchlight"
	spotlight.Face = Enum.NormalId.Front
	spotlight.Range = 60
	spotlight.Angle = 26
	spotlight.Brightness = 9
	spotlight.Color = BEAM
	spotlight.Shadows = true
	spotlight.Parent = head
	local spot = loose("Spot")
	local a1 = Instance.new("Attachment")
	a1.Name = "A1"
	a1.Parent = spot
	-- (The shaft: a wide faint one and a narrow brighter one inside it, so its edge is soft.)
	for _, shaft in { { 1.5, 21, 0.72, 0.9, 0.97 }, { 0.8, 9, 0.6, 0.86, 0.96 } } do
		local beam = Instance.new("Beam")
		beam.Name = "Shaft"
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.FaceCamera = true
		beam.Width0 = shaft[1]
		beam.Width1 = shaft[2]
		beam.Color = ColorSequence.new(BEAM)
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, shaft[3]),
			NumberSequenceKeypoint.new(0.6, shaft[4]),
			NumberSequenceKeypoint.new(1, shaft[5]),
		})
		beam.Segments = 1
		beam.Parent = lamp
	end
	-- Its engine (stand-ins: the header).
	local function loop(name: string, id: string, volume: number, speed: number, far: number)
		local s = Instance.new("Sound")
		s.Name = name
		s.SoundId = id
		s.Looped = true
		s.Volume = volume
		s.PlaybackSpeed = speed
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 45
		s.RollOffMaxDistance = far
		s.Parent = root
		s:Play()
	end
	-- 2026-12-14, the owner: "make the helicopter less noisy, like 50% less noisy". Both loops at
	-- HELI_LOUD of what they were (1: as loud as it was, the rotors 1.6 and the turbine 0.35).
	-- The number's Shared.Nights.Career's Chopper.Loud, which the client's own setting of these
	-- loops goes by too (Career/Chopper: the one that's flown).
	local shared = require(ReplicatedStorage.Shared.Nights.Career)
	local HELI_LOUD = if shared.Chopper and typeof(shared.Chopper.Loud) == "number" then shared.Chopper.Loud else 0.5
	loop("Rotors", Sounds.GeneratorRun, 1.6 * HELI_LOUD, 1.75, 520)
	loop("Turbine", Sounds.MinigunSpin, 0.35 * HELI_LOUD, 2.4, 260)
	-- Its flight: held where this file says, turned the way it says. Nothing it touches stops it.
	local att = Instance.new("Attachment")
	att.Name = "Flight"
	att.Parent = root
	local move = Instance.new("AlignPosition")
	move.Mode = Enum.PositionAlignmentMode.OneAttachment
	move.Attachment0 = att
	move.ApplyAtCenterOfMass = true
	move.MaxForce = 1e9
	move.MaxVelocity = HELI_SPEED
	move.Responsiveness = 9
	move.Position = at.Position
	move.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = att
	turn.MaxTorque = 1e9
	turn.MaxAngularVelocity = 2.4
	turn.Responsiveness = 12
	turn.CFrame = at.Rotation
	turn.Parent = root

	m:SetAttribute("Hp", HELI_HP)
	m:SetAttribute("MaxHp", HELI_HP)
	local target = Instance.new("ObjectValue")
	target.Name = "Target"
	target.Parent = m
	CollectionService:AddTag(m, TAG)
	return {
		model = m,
		root = root,
		lamp = lamp,
		head = head,
		spot = spot,
		move = move,
		turn = turn,
		state = "In",
		hp = HELI_HP,
		target = nil,
		switchAt = 0,
		centre = at.Position,
		angle = 0,
		nextKnow = 0,
		nextSend = 0,
		idleSince = nil,
		since = 0,
		by = nil,
		fall = nil,
		guns = #pods > 0,
		pods = pods,
		nextPass = 0,
		pass = nil,
	}
end
Helicopter.build = build -- (the body, for Career/Chopper: the station's own helicopter, on its roof)

-- Flight ---------------------------------------------------------------------------------------------

-- Whoever the police are after now: wanted, and their wanted time not run out (Cops' heat: while
-- it's on station it can't; once it's down they can lose them, and then no other comes for them
-- until an officer's eyes find them again).
local function wantedList(): { Player }
	local list = {}
	if not K then
		return list
	end
	for _, p in K.survivors() do
		-- (K.spared: someone down, whom the heavy tiers leave where they lie. CopTiers' HEAVY_NO_ARREST.)
		if K.wanted[p] and K.hot(p) and K.isAlive(p) and K.rootOf(p) and not (K.spared and K.spared(p)) then
			table.insert(list, p)
		end
	end
	return list
end

local function home(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "CareerPoliceAir"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local function setLit(who: Player?)
	if not K then
		return
	end
	-- (Every player, not the survivors alone: one shot down in its light isn't left lit.)
	for _, p in game:GetService("Players"):GetPlayers() do
		local on = p == who
		if (p:GetAttribute("CareerSpotlit") == true) ~= on then
			p:SetAttribute("CareerSpotlit", if on then true else nil)
		end
	end
end

-- The lamp's light on `at` (the clients do this every frame, more smoothly: client Career/Helicopter).
local function shine(c: Craft, at: Vector3?)
	local from = c.lamp.Position
	local to = at or (from + c.root.CFrame.LookVector * 30 - Vector3.new(0, 40, 0))
	local off = to - from
	local dist = math.max(off.Magnitude, 1)
	local dir = off / dist
	c.head.CFrame = CFrame.lookAt(to - dir * math.min(dist, 46), to)
	c.spot.CFrame = CFrame.new(to)
end

local function remove(c: Craft)
	if craft == c then
		craft = nil
	end
	setLit(nil)
	c.model:Destroy()
end

-- One into the air, over `near` (HELI_FROM off, from a way at random), on its way in. From
-- GUNSHIP_TIER it's the gunship (`armed`: career heli's, whatever the tier).
local function launch(t: number, show: CFrame?, armed: boolean?)
	if craft then
		return
	end
	relieving = false
	local guns = HELI_GUNSHIP and (if armed ~= nil then armed else K.tier() >= GUNSHIP_TIER)
	local list = wantedList()
	local first = list[1]
	local r = first and K.rootOf(first)
	local over = if r then r.Position else Vector3.new(0, 10, 0)
	local a = rng:NextNumber(0, math.pi * 2)
	local from = over + Vector3.new(math.cos(a), 0, math.sin(a)) * HELI_FROM + Vector3.new(0, HELI_HEIGHT + 25, 0)
	local at = show or CFrame.lookAt(from, Vector3.new(over.X, from.Y, over.Z))
	local c = build(at, if guns then { guns = true } else nil)
	c.model.Parent = home()
	pcall(function()
		c.root:SetNetworkOwner(nil)
	end)
	c.centre = over
	c.angle = a
	c.since = t
	c.state = if show then "Show" else "In"
	shine(c, nil)
	craft = c
	sent += 1
end

-- The police's word from the air: where every wanted player is (the header).
local function know(c: Craft, t: number)
	local lit = c.target
	local litAt: Vector3? = nil
	local list: { { who: Player, at: Vector3 } } = {}
	for _, p in wantedList() do
		local r = K.rootOf(p)
		K.spotted(p)
		K.known[p] = { pos = r.Position, t = t } -- (Cops' last-known spot: where a car sent now drives to)
		table.insert(list, { who = p, at = r.Position })
		if p == lit then
			litAt = r.Position
		end
	end
	-- (The nearest of them to `from`, within `reach`.)
	local function nearest(from: Vector3, reach: number): (Player?, Vector3?, number)
		local best, bestAt, bestD = nil, nil, reach
		for _, w in list do
			local d = flat(w.at - from).Magnitude
			if d < bestD then
				best, bestAt, bestD = w.who, w.at, d
			end
		end
		return best, bestAt, bestD
	end
	-- The units at a scene. A strong one (the SWAT and up: Cops' intel sends only those on) with
	-- nobody near them and nobody in sight gets back in and drives to them, as often as the road
	-- takes it HELI_ROAD studs nearer (Cops' REDEPLOYS doesn't count against news this fresh). Where
	-- the road gets it no nearer, its officers walk (`afoot`: the rest of the way, however far).
	local coming = false
	for _, u in K.units do
		if u.state ~= "Scene" then
			if u.state == "Wait" or u.state == "Drive" then
				coming = true
			end
			continue
		end
		u.searchUntil = math.max(u.searchUntil, t + 40)
		u.afoot = nil
		if Pursuit.taken(u) then
			coming = true -- (SPOTLIGHT_PURSUIT: running for its car, after the one in the light)
			continue
		end
		local car = u.car
		if not u.strong or not car or not car.Parent then
			continue
		end
		local who, whoAt, whoD = nearest(car:GetPivot().Position, math.huge)
		if not who or not whoAt then
			continue
		end
		local chasing, close = false, false
		for _, o in u.officers do
			if K.canTask(o) then
				if o.state == "Pursue" then
					chasing = true
				end
				if flat(o.root.Position - whoAt).Magnitude < HELI_REACH then
					close = true
				end
			end
		end
		local road = (typeof(K.roadPoint) == "function" and K.roadPoint(whoAt)) or whoAt
		local gain = whoD - flat(road - whoAt).Magnitude
		if not chasing and not close and gain > HELI_ROAD then
			if not u.redeployTo then
				for _, o in u.officers do
					if K.canTask(o) and o.state ~= "Return" then
						K.setState(o, "Return")
					end
				end
			end
			u.redeployTo = whoAt
			u.redeploys = 0
			coming = true
		else
			u.afoot = true
			if u.redeployTo then
				-- (They've come back this way, or it's as near as the road goes: no drive, out again.)
				u.redeployTo = nil
				for _, o in u.officers do
					if K.canTask(o) and o.state == "Return" then
						o.target = who
						o.lastSeenPos = whoAt
						K.setState(o, "Hunt")
					end
				end
			end
		end
	end
	-- The officers. One after a wanted player walks to where they are; one at a scene with nobody
	-- to go after is sent after the nearest of them.
	for _, o in K.officers do
		if not K.canTask(o) or o.post then
			continue
		end
		local p = o.target
		if p and K.wanted[p] and (o.state == "Pursue" or o.state == "Hunt" or o.state == "Look") then
			local r = K.rootOf(p)
			if r then
				o.lastSeenPos = r.Position
				o.sweep = nil
				coming = true
			end
		elseif not p and (o.state == "Walk" or o.state == "Look") then
			local best, bestAt = nearest(o.root.Position, if o.unit and o.unit.afoot then math.huge else HELI_REACH)
			if best and bestAt then
				o.target = best
				o.lastSeenPos = bestAt
				K.setState(o, "Hunt")
				coming = true
			end
		end
	end
	-- (Nobody on their way to anyone, on foot or on the road: another car, to the one in its light.)
	if coming then
		c.nextSend = t + HELI_SEND
	elseif litAt and lit and t >= c.nextSend then
		c.nextSend = t + HELI_SEND
		K.dispatch(litAt, "backup", lit)
	end
	-- (SPOTLIGHT_PURSUIT: what the units do about the one in its light. Career/Pursuit.)
	local ok, err = pcall(Pursuit.know, lit, litAt, t, c)
	if not ok then
		warn("[Helicopter] pursuit: " .. tostring(err))
	end
end

-- The gunship's guns -----------------------------------------------------------------------------------

local gunParams = RaycastParams.new()
gunParams.FilterType = Enum.RaycastFilterType.Exclude
gunParams.IgnoreWater = true

-- Where a bolt from `from` toward `to` ends: on the first solid thing in its way that's nobody's
-- body and nothing of the helicopter's (a roof, a car, a tree, the ground just past `to`).
local function boltEnd(from: Vector3, to: Vector3): Vector3
	local list = table.clone(K.bodies())
	table.insert(list, home())
	gunParams.FilterDescendantsInstances = list
	local off = to - from
	if off.Magnitude < 0.1 then
		return to
	end
	local r = workspace:Raycast(from, off.Unit * (off.Magnitude + 6), gunParams)
	return if r then r.Position else to
end

-- A bolt that ended at `at`: what it takes off each player on foot beside it. True: someone was.
local function burn(at: Vector3): boolean
	local any = false
	for _, p in K.survivors() do
		local r = K.rootOf(p)
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if
			not r
			or not h
			or h.Health <= 0
			or h.SeatPart
			or p:GetAttribute("CareerDowned")
			or not K.isAlive(p)
			or flat(at - r.Position).Magnitude > GUNSHIP_NEAR
			or math.abs(at.Y - (r.Position.Y - 3)) > 4
			or Dodge.refuse(p, "Gunship") -- (mid dodge roll, server/Dodge)
		then
			continue
		end
		local amount = h.MaxHealth * GUNSHIP_SHARE
		fired.caught += 1
		fired.hp += amount
		any = true
		if K.dry and K.dry() then
			continue -- (`career dry on`: counted, not felt, as the officers' rounds are. Career/CopTiers.)
		end
		if amount >= h.Health then
			p:SetAttribute("DeathCause", "Shot from the police helicopter")
		end
		h:TakeDamage(amount)
	end
	return any
end

-- Its fire at the one in its light (the header's pass): the tell, then the burst.
local function gunship(c: Craft, t: number, who: Player?, r: BasePart?)
	local p = c.pass
	if not p then
		if not who or not r or t < c.nextPass then
			return
		end
		local h = who.Character and who.Character:FindFirstChildOfClass("Humanoid")
		local from = c.pods[1].WorldPosition
		if not h or h.SeatPart or (boltEnd(from, r.Position) - r.Position).Magnitude > 6 then
			-- (In a seat, or something over them: it holds its fire.)
			c.nextPass = t + GUNSHIP_LOOK
			fired.held += 1
			return
		end
		local mark = boltEnd(r.Position, r.Position - Vector3.new(0, 4, 0)) -- (the ground they stand on)
		local along = flat(mark - c.root.Position)
		along = if along.Magnitude > 1 then along.Unit else flat(c.root.CFrame.LookVector).Unit
		c.pass = { mark = mark, along = along, at = t + GUNSHIP_TELL, n = 0 }
		fired.passes += 1
		Net.Event:FireAllClients(
			"CareerEnergy",
			"gunTell",
			c.model,
			mark,
			GUNSHIP_TELL,
			GUNSHIP_NEAR,
			GUNSHIP_BOLTS * GUNSHIP_EACH
		)
		return
	end
	while p.n < GUNSHIP_BOLTS and t >= p.at + p.n * GUNSHIP_EACH do
		p.n += 1
		local k = (p.n - (GUNSHIP_BOLTS + 1) / 2) / GUNSHIP_BOLTS
		local to = p.mark
			+ p.along * (k * GUNSHIP_LINE)
			+ Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * GUNSHIP_SPREAD
		local from = c.pods[p.n % #c.pods + 1].WorldPosition
		local at = boltEnd(from, to)
		fired.bolts += 1
		Net.Event:FireAllClients("CareerEnergy", "gunBolt", from, at, burn(at))
	end
	if p.n >= GUNSHIP_BOLTS then
		c.pass = nil
		c.nextPass = t + GUNSHIP_GAP + rng:NextNumber(0, GUNSHIP_JITTER)
	end
end

-- Whose light it's on: the one it has, HELI_SWITCH seconds each when there are several.
local function choose(c: Craft, t: number): Player?
	local list = wantedList()
	if #list == 0 then
		return nil
	end
	local i = if c.target then table.find(list, c.target) else nil
	if i and t < c.switchAt then
		return c.target
	end
	c.switchAt = t + HELI_SWITCH
	return list[(i or 0) % #list + 1]
end

local function fly(c: Craft, to: Vector3, heading: Vector3, bank: number)
	c.move.Position = to
	if heading.Magnitude > 0.01 then
		c.turn.CFrame = CFrame.lookAt(Vector3.zero, heading.Unit) * CFrame.Angles(math.rad(-5), 0, math.rad(bank))
	end
end

-- Open ground (HELI_CRASH_CLEAR). What a ray straight down finds at `at`, from `top`: the ground
-- there if it's the terrain itself (and not water), else nil (a roof, a car, a branch, a fence).
local function groundAt(at: Vector3, top: number, params: RaycastParams): Vector3?
	local hit = workspace:Raycast(Vector3.new(at.X, top, at.Z), Vector3.new(0, -(top + 400), 0), params)
	if hit and hit.Instance == workspace.Terrain and hit.Material ~= Enum.Material.Water then
		return hit.Position
	end
	return nil
end

-- Room for the wreck at `at`: the ground itself all round it (HELI_CRASH_ROOM, about level), and
-- nothing solid standing on it or anyone in it. The spot on the ground, or nil.
local function wreckRoom(at: Vector3, top: number, params: RaycastParams, overlap: OverlapParams): Vector3?
	local mid = groundAt(at, top, params)
	if not mid then
		return nil
	end
	for _, radius in { HELI_CRASH_ROOM, HELI_CRASH_ROOM * 0.5 } do
		for i = 0, 7 do
			local a = i * math.pi / 4 + radius
			local g = groundAt(mid + Vector3.new(math.cos(a), 0, math.sin(a)) * radius, top, params)
			if not g or math.abs(g.Y - mid.Y) > HELI_CRASH_SLOPE then
				return nil
			end
		end
	end
	local box = Vector3.new(HELI_CRASH_ROOM * 2, 16, HELI_CRASH_ROOM * 2)
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(mid + Vector3.new(0, 9, 0)), box, overlap) do
		if
			part.CanCollide
			or part:FindFirstAncestorOfClass("Model") ~= nil and part.Parent:FindFirstChildOfClass("Humanoid")
		then
			return nil
		end
	end
	return mid
end

-- Where it comes down: the nearest open ground to `first` (where it would have fallen anyway),
-- in rings out to HELI_CRASH_SEEK. Nil: none (a town with no room in it), and it falls as it used to.
local function crashSpot(c: Craft, first: Vector3): Vector3?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { c.model, home() }
	params.RespectCanCollide = true
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { c.model, home() }
	local top = c.root.Position.Y + 10
	local here = wreckRoom(first, top, params, overlap)
	if here then
		return here
	end
	for ring = 1, math.floor(HELI_CRASH_SEEK / 14) do
		local radius = ring * 14
		local n = 6 + ring * 2
		local best, bestD = nil, math.huge
		for i = 1, n do
			local a = (i + ring * 0.5) * math.pi * 2 / n
			local spot = wreckRoom(first + Vector3.new(math.cos(a), 0, math.sin(a)) * radius, top, params, overlap)
			if spot then
				local d = flat(spot - c.root.Position).Magnitude -- (of a ring's, the least way to go)
				if d < bestD then
					best, bestD = spot, d
				end
			end
		end
		if best then
			return best
		end
	end
	return nil
end

-- Down: the last hit, by `by`.
local function shotDown(c: Craft, by: Player?, t: number)
	if c.state == "Fall" then
		return
	end
	c.state = "Fall"
	c.by = by
	c.since = t
	down += 1
	againAt = t + HELI_AGAIN
	setLit(nil)
	c.target = nil
	c.model:SetAttribute("Down", true)
	local targetValue = c.model:FindFirstChild("Target")
	if targetValue and targetValue:IsA("ObjectValue") then
		targetValue.Value = nil
	end
	for _, d in c.model:GetDescendants() do
		if d:IsA("ParticleEmitter") then
			d.Enabled = true
		elseif d:IsA("Beam") or d:IsA("SpotLight") then
			d.Enabled = false
		end
	end
	-- (Where it comes down: ahead of it a way, on whatever's under there.)
	local pos = c.root.Position
	local ahead = flat(c.root.AssemblyLinearVelocity)
	ahead = if ahead.Magnitude > 1 then ahead.Unit * 22 else flat(c.root.CFrame.LookVector) * 12
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { c.model, home() }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + ahead, Vector3.new(0, -400, 0), params)
	local land = if hit then hit.Position else pos + ahead - Vector3.new(0, HELI_HEIGHT, 0)
	c.fall = { from = pos, to = land + Vector3.new(0, 4.2, 0), yaw = c.root.CFrame.LookVector, time = HELI_FALL }
	if HELI_CRASH_CLEAR then
		-- (Open ground, picked now: it's steered there, and a spot further off takes longer to reach.)
		local spot = crashSpot(c, pos + ahead)
		if spot then
			c.fall.to = spot + Vector3.new(0, 4.2, 0)
			c.fall.steer = true
			c.fall.time = math.max(HELI_FALL, flat(spot - pos).Magnitude / HELI_CRASH_GLIDE)
		end
	end
	c.move.MaxVelocity = 400
	c.move.Responsiveness = 30
	c.turn.MaxAngularVelocity = 12
	c.turn.Responsiveness = 30
	Net.Event:FireAllClients("Sfx", "CareerClank", pos, { Volume = 1, PlaybackSpeed = 0.5, RollOffMaxDistance = 400 })
	say("The police helicopter is hit and going down.")
end

-- On the ground: the blast, the fire, the wreck.
local function crash(c: Craft)
	c.state = "Wreck"
	c.move.Enabled = false
	c.turn.Enabled = false
	c.root.Anchored = true
	c.root.AssemblyLinearVelocity = Vector3.zero
	c.root.AssemblyAngularVelocity = Vector3.zero
	if HELI_CRASH_CLEAR and c.fall then
		-- (On the spot it was bound for, skids in the dirt: not where the last tick had got it to,
		-- a few studs short and still in the air.)
		c.root.CFrame = CFrame.new(c.fall.to) * c.root.CFrame.Rotation
	end
	local at = c.root.Position - Vector3.new(0, 3, 0)
	for _, d in c.model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon then
				d.Material = Enum.Material.SmoothPlastic
			end
			d.Color = d.Color:Lerp(Color3.fromRGB(12, 12, 12), 0.75)
			if HELI_CRASH_CLEAR and d.Name == "Disc" then
				d.Transparency = 1 -- (the blur of blades that have stopped)
			end
		elseif d:IsA("PointLight") or d:IsA("SurfaceGui") then
			d.Enabled = false
		elseif d:IsA("Sound") then
			d:Stop()
		elseif d:IsA("ParticleEmitter") and d.Name == "Fire" then
			d.Rate = 25
		end
	end
	CollectionService:RemoveTag(c.model, TAG) -- (a wreck takes no more)
	do
		-- (For career heli: what's under its middle, and what else it's come down on or against.)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { c.model, home() }
		params.RespectCanCollide = true
		local under = workspace:Raycast(c.root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0), params)
		local overlap = OverlapParams.new()
		overlap.FilterType = Enum.RaycastFilterType.Exclude
		overlap.FilterDescendantsInstances = { c.model, home() }
		local touching = 0
		for _, part in workspace:GetPartBoundsInBox(c.root.CFrame, Vector3.new(9, 9, 14), overlap) do
			if part.CanCollide then
				touching += 1
			end
		end
		lastWreck = string.format(
			"the last wreck is at %.0f, %.0f, %.0f on %s, %d solid things in its hull's box, %.0f studs from where it was hit",
			c.root.Position.X,
			c.root.Position.Y,
			c.root.Position.Z,
			if not under
				then "nothing"
				elseif under.Instance == workspace.Terrain then "the ground (" .. under.Material.Name .. ")"
				else under.Instance:GetFullName(),
			touching,
			if c.fall then flat(c.root.Position - c.fall.from).Magnitude else 0
		)
	end
	c.model.Name = "PoliceHelicopterWreck"
	if craft == c then
		craft = nil
	end
	-- (The police's own, both: "their weapons dont hurt each other", and an officer burnt by the
	-- shooter's fire would know who to go after, the moment they'd lost them from the air.)
	if typeof(K.blast) == "function" then
		-- (demolish = false: Career/Grenades' POLICE_DEMOLISH is for what they throw and fire.)
		local ok, err = pcall(K.blast, at, { scale = 1.5, demolish = false })
		if not ok then
			warn("[Helicopter] the crash's blast failed: " .. tostring(err))
		end
	end
	local F = K.flame()
	if F and typeof(F.patch) == "function" then
		pcall(F.patch, at, nil, { life = 25, hurt = true, police = true })
	end
	say("The police helicopter is down. They've lost you from the air.")
	local token = night
	task.delay(30, function()
		if token ~= night or not c.model.Parent then
			return
		end
		for _, d in c.model:GetDescendants() do
			if d:IsA("ParticleEmitter") then
				d.Enabled = d.Name == "Smoke"
			end
		end
	end)
end

-- Away: off the way it's heading, its light out, gone 14 s on (tick's "Out").
local function depart(c: Craft, t: number)
	setLit(nil)
	c.state = "Out"
	c.since = t
	local away = flat(c.root.CFrame.LookVector)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
	c.move.MaxVelocity = HELI_SPEED
	fly(c, c.root.Position + away * 1400 + Vector3.new(0, 60, 0), away, 0)
	for _, d in c.model:GetDescendants() do
		if d:IsA("Beam") or d:IsA("SpotLight") then
			d.Enabled = false
		end
	end
end

local function tick(t: number, dt: number)
	if callAt and t >= callAt then
		callAt = nil
		launch(t)
	end
	for i = #leaving, 1, -1 do
		local gone = leaving[i]
		if t - gone.since > 14 or not gone.model.Parent then
			gone.model:Destroy()
			table.remove(leaving, i)
		end
	end
	local c = craft
	-- (The response has got to the gunship's tier with a plain one up: it turns away, and the
	-- gunship's called in its place.)
	if
		c
		and HELI_GUNSHIP
		and not c.guns
		and (c.state == "In" or c.state == "On")
		and K.tier() >= GUNSHIP_TIER
		and not (K.quiet and K.quiet())
	then
		depart(c, t)
		table.insert(leaving, c)
		craft = nil
		callAt = t + GUNSHIP_RELIEF
		calledAt = t
		relieving = true
		return
	end
	if not c then
		-- (Another, when there's cause: the header.)
		-- (K.quiet: CopTiers' TIER_RESET, tier 5 beaten and nobody's called again: nothing's sent.)
		if
			HELICOPTER
			and not callAt
			and down < HELI_MAX
			and t >= againAt
			and K.tier() >= HELI_TIER
			and not (K.quiet and K.quiet())
			and #wantedList() > 0
		then
			callAt = t + HELI_DELAY
			calledAt = t
		end
		return
	end
	if not c.model.Parent then
		craft = nil
		return
	end
	if c.state == "Show" then
		return
	end
	if c.state == "Fall" then
		local f = c.fall
		local k = math.clamp((t - c.since) / f.time, 0, 1)
		local spin = (t - c.since) * (3 + 5 * k)
		if f.steer then
			-- (Across first, down last: over the roofs between it and its spot, not through them.)
			local across = 1 - (1 - k) * (1 - k)
			local to = f.from:Lerp(f.to, across)
			c.move.Position = Vector3.new(to.X, f.from.Y + (f.to.Y - f.from.Y) * k * k, to.Z)
		else
			c.move.Position = f.from:Lerp(f.to, k * k) -- (slow, then fast: it drops)
		end
		c.turn.CFrame = CFrame.lookAt(Vector3.zero, flat(f.yaw))
			* CFrame.Angles(0, spin, 0)
			* CFrame.Angles(math.rad(14 * k), 0, math.rad(24 * k))
		if k >= 1 then
			crash(c)
		end
		return
	end
	if c.state == "Out" then
		if t - c.since > 14 then
			remove(c)
		end
		return
	end
	local who = choose(c, t)
	if who ~= c.target then
		c.target = who
		local value = c.model:FindFirstChild("Target")
		if value and value:IsA("ObjectValue") then
			value.Value = if who then K.rootOf(who) else nil
		end
	end
	local r = who and K.rootOf(who)
	if not r then
		-- (Nobody wanted: it holds its circle a while, then goes.)
		setLit(nil)
		c.idleSince = c.idleSince or t
		if t - c.idleSince > HELI_LEAVE then
			depart(c, t)
			return
		end
	else
		c.idleSince = nil
		c.centre = c.centre:Lerp(r.Position, math.min(1, dt * 2.5))
	end
	c.angle += HELI_CRUISE / HELI_ORBIT * dt
	local out = Vector3.new(math.cos(c.angle), 0, math.sin(c.angle))
	local want = c.centre + out * HELI_ORBIT + Vector3.new(0, HELI_HEIGHT, 0)
	local gap = flat(want - c.root.Position)
	if gap.Magnitude > 45 then
		fly(c, want, gap, 0) -- (a way off yet: straight at it)
	else
		fly(c, want, Vector3.new(-out.Z, 0, out.X), -12) -- (round the circle, leaning in)
	end
	if c.state == "In" and gap.Magnitude < 40 then
		c.state = "On"
		c.nextPass = t + GUNSHIP_FIRST
		arrivedIn = t - calledAt
		say("A police helicopter is over you. They know where you are until it's brought down.")
	end
	if c.state == "On" then
		setLit(who)
		if t >= c.nextKnow then
			c.nextKnow = t + HELI_KNOW
			know(c, t)
		end
		if c.guns then
			gunship(c, t, who, r)
		end
	end
	shine(c, if r then r.Position - Vector3.new(0, 2.5, 0) else nil)
end

-- A player's weapon on it (server/Gun's carTarget: the amount is the weapon's own).
local function hit(model: Model, amount: number, by: Player?)
	local c = craft
	if not c or c.model ~= model or c.state == "Fall" or c.state == "Wreck" or not K then
		return
	end
	local t = K.now()
	c.hp = math.max(0, c.hp - amount)
	model:SetAttribute("Hp", c.hp)
	if by then
		K.want(by, (K.rootOf(by) or c.root).Position) -- (shooting at the police is shooting at the police)
	end
	Net.Event:FireAllClients("Sfx", "CareerClank", c.root.Position, {
		Volume = 0.7,
		PlaybackSpeed = 0.9 + rng:NextNumber(0, 0.4),
		RollOffMaxDistance = 300,
	})
	if c.hp <= HELI_HP / 2 then
		local smoke = c.model:FindFirstChild("Smoke", true)
		if smoke and smoke:IsA("ParticleEmitter") then
			smoke.Enabled = true
		end
	end
	if c.hp <= 0 then
		shotDown(c, by, t)
	end
end

-- The module -----------------------------------------------------------------------------------------

-- On station: the police know where the wanted are.
function Helicopter.up(): boolean
	local c = craft
	return c ~= nil and c.state == "On"
end

function Helicopter.downed(): number
	return down
end

-- The next one's called `seconds` from now at the latest (CopTiers: the elite's first unit comes
-- with one over it), whatever's left of HELI_AGAIN.
function Helicopter.hurry(seconds: number)
	if K then
		againAt = math.min(againAt, K.now() + seconds)
	end
end

function Helicopter.model(): Model?
	local c = craft
	return if c then c.model else nil
end

-- (CopTiers' TIER_RESET.) The police have given the crew up, or their last stand's been beaten:
-- the one in the air flies off now (no HELI_LEAVE seconds of circling first), one that was
-- called isn't sent.
function Helicopter.dismiss()
	callAt = nil
	relieving = false
	local c = craft
	if c and K and (c.state == "In" or c.state == "On") then
		depart(c, K.now())
	end
end

-- How many more can come tonight (HELI_MAX).
function Helicopter.left(): number
	return if HELICOPTER then math.max(HELI_MAX - down, 0) else 0
end

-- Over someone or on its way in to them: nobody's lost the police while it is.
function Helicopter.hunting(): boolean
	local c = craft
	-- (relieving: the gunship's on its way in the plain one's place.)
	return ((c ~= nil and (c.state == "In" or c.state == "On")) or (relieving and callAt ~= nil)) and #wantedList() > 0
end

function Helicopter.bind(kit: any)
	K = kit
	Pursuit.bind(kit)
	local G = kit.game and kit.game()
	GunMod = G and G.Gun
	if not GunMod then
		local ok, g = pcall(require, Server.Gun)
		GunMod = if ok and typeof(g) == "table" then g else nil
	end
	if GunMod and typeof(GunMod.carTarget) == "function" then
		GunMod.carTarget(TAG, hit)
	end
end

function Helicopter.clear()
	night += 1
	craft = nil
	callAt = nil
	againAt = 0
	sent, down = 0, 0
	arrivedIn = nil
	lastWreck = nil
	table.clear(leaving)
	relieving = false
	for k in fired do
		fired[k] = 0
	end
	if K then
		setLit(nil)
	end
	local f = folder
	folder = nil
	if f then
		f:Destroy()
	end
	if conn then
		conn:Disconnect()
		conn = nil
	end
end

function Helicopter.start()
	Helicopter.clear()
	if not HELICOPTER or not K then
		return
	end
	local acc = 0
	conn = RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		local step = acc
		acc = 0
		local ok, err = pcall(tick, K.now(), step)
		if not ok then
			warn("[Helicopter] " .. tostring(err))
		end
	end)
end

-- Night debug (`career heli <what>`):
--   (nothing)   where it is and what it's doing, its hp, how many were sent and shot down tonight
--   call        one now (no waiting for tier 3, the delay or the gap after the last)
--   light       you're wanted and one is called if none is up: its light on you
--   here        one hung 26 studs in front of you, to look at (career heli off to be rid of it)
--   hit <n>     n off it (10), as your own weapon's
--   shoot <gun> that gun's rounds into its hull (pistol, rifle, minigun: each through server/Gun's
--               carHit, as a round of yours that found it is) until it goes down: how many it
--               took, and how long that is of the gun's fire
--   down        all it has left off it: it goes down
--   off         gone, and none called
--   gunship     the gunship called now, whatever the tier (HELI_GUNSHIP)
--   gunhere     the gunship hung 26 studs in front of you, to look at
--   pass        the gunship that's up starts a pass now, at whoever its light is on
function Helicopter.debug(d: { [string]: any })
	if not HELICOPTER then
		return
	end
	d.heli = function(player: Player, arg: any): string
		if not K then
			return "not bound"
		end
		local a = string.lower(tostring(arg or ""))
		local t = K.now()
		local c = craft
		if a == "call" or a == "gunship" then
			if c then
				return "one's up already"
			elseif a == "gunship" and not HELI_GUNSHIP then
				return "HELI_GUNSHIP is off"
			end
			calledAt = t
			launch(t, nil, if a == "gunship" then true else nil)
			return "called: in the air " .. HELI_FROM .. " studs off"
		elseif a == "light" then
			-- (Its light on you: wanted as `career wanted` makes you, and one called if none is up.)
			local r = K.rootOf(player)
			if not r then
				return "no character"
			end
			K.want(player, r.Position)
			if not c then
				calledAt = t
				launch(t, nil, nil)
			end
			return "you're wanted, and one is "
				.. (if c then "up already" else "on its way in: its light finds you in a few seconds")
		elseif a == "here" or a == "gunhere" then
			local r = K.rootOf(player)
			if not r then
				return "no character"
			end
			if c then
				remove(c)
			end
			local at = r.Position + flat(r.CFrame.LookVector).Unit * 26 + Vector3.new(0, 9, 0)
			launch(t, CFrame.lookAt(at, at + r.CFrame.RightVector), a == "gunhere")
			sent -= 1
			return "one hung in front of you"
		elseif a == "pass" then
			if not c or not c.guns or c.state ~= "On" then
				return "no gunship on station"
			end
			c.nextPass = t
			return "a pass now, if its light's on someone it can fire on"
		elseif a == "off" then
			if c then
				remove(c)
			end
			callAt = nil
			againAt = t + 3600
			return "gone, and none called"
		elseif string.sub(a, 1, 5) == "shoot" then
			if not c or c.state == "Fall" then
				return "none up"
			end
			local want = string.match(a, "^shoot%s+(%S+)") or "rifle"
			local gun = nil
			for id, g in Config.Guns do
				if string.lower(tostring(id)) == want then
					gun = g
				end
			end
			local hull = c.model:FindFirstChild("Hull")
			if not gun or not hull or not GunMod or typeof(GunMod.carHit) ~= "function" then
				return "no such gun (pistol, rifle, minigun)"
			end
			local mult = if Vehicles.Wreck and Vehicles.Wreck.GunMult then Vehicles.Wreck.GunMult else 4
			local from = c.hp
			local rounds = 0
			while craft == c and c.state ~= "Fall" and rounds < 5000 do
				rounds += 1
				GunMod.carHit(hull, (gun.Damage or 0) * mult, player)
				if c.hp == from and rounds >= 3 then
					return "its rounds take nothing off it"
				end
			end
			local shots = math.ceil(rounds / (gun.Pellets or 1))
			return string.format(
				"%d rounds of the %s (%g each) took its %g: %.1f s of its fire, every round landing",
				rounds,
				want,
				(gun.Damage or 0) * mult,
				from,
				shots * (gun.Cooldown or 0.2)
			)
		elseif a == "down" or string.sub(a, 1, 3) == "hit" then
			if not c then
				return "none up"
			end
			local n = if a == "down" then c.hp else (tonumber(string.match(a, "[%d%.]+")) or 10)
			hit(c.model, n, player)
			return string.format("hp %g / %d%s", c.hp, HELI_HP, if c.state == "Fall" then ": going down" else "")
		end
		local where = "none up"
		if c then
			local r = K.rootOf(player)
			where = string.format(
				"%s%s, hp %g / %d, %.0f studs up%s, its light on %s",
				if c.guns then "gunship " else "",
				c.state,
				c.hp,
				HELI_HP,
				c.root.Position.Y - (if r then r.Position.Y else 0),
				if r then string.format(", %.0f studs off you", flat(c.root.Position - r.Position).Magnitude) else "",
				if c.target then c.target.Name else "nobody"
			)
		end
		return string.format(
			"%s · sent %d, shot down %d of %d · %s%s",
			where,
			sent,
			down,
			HELI_MAX,
			if callAt
				then string.format("one called, up in %.0f s", callAt - t)
				elseif t < againAt then string.format("the next can be called in %.0f s", againAt - t)
				else "none called",
			if arrivedIn then string.format(" · the last was on station %.0f s after its call", arrivedIn) else ""
		) .. (if lastWreck then " · " .. lastWreck else "") .. (if fired.passes + fired.held > 0
			then string.format(
				" · gunship: %d passes, %d bolts, %d caught someone, %.1f hp taken, held its fire %d times",
				fired.passes,
				fired.bolts,
				fired.caught,
				fired.hp,
				fired.held
			)
			else "")
	end
end

return Helicopter
