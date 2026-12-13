-- ModuleScript → ReplicatedStorage.Shared.Vehicles
-- Pure data for the free-roam car (Server.Vehicles.FreeCar / Client.Vehicles.FreeCar): tuning,
-- surfaces, noise radii, lights and sound ids. Must NOT require Config (nights' shared data
-- doesn't either). Units: studs, seconds, radians.

local function id(n: number): string
	return "rbxassetid://" .. n
end

local Vehicles = {}

-- Driving ---------------------------------------------------------------------------------------
Vehicles.Car = {
	MaxSpeed = 62, -- top speed on asphalt (FreeCar.spawn opts.maxSpeed)
	ReverseSpeed = 15,
	Accel = 17, -- from rest; it fades toward the surface's top speed
	ReverseAccel = 10,
	Brake = 40, -- S while rolling forward (or W while rolling back)
	Handbrake = 19, -- LEFT SHIFT (pad A): locks the back wheels, slows and lets the tail slide
	Coast = 3.5, -- rolling friction with nothing pressed (plus the surface's own drag)
	EngineBrake = 2.5, -- extra when the engine's running and you lift off
	OverCapDrag = 1.7, -- /s: how fast you bleed down to a slower surface's top speed
	SteerLock = math.rad(40), -- full lock at a crawl: a ~14-stud turning radius
	SteerFalloff = 27, -- studs/s where the lock has halved (steering weakens with speed)
	SteerRate = 4.5, -- how fast the wheel turns toward the input (per second, of full lock)
	SteerReturn = 7, -- ...and back to centre
	DriftYaw = 1.5, -- handbrake: how much more the tail swings round
	DriftGrip = 0.2, -- handbrake: sideways grip multiplier
	AirGravity = 110, -- falling (arcade: lighter than the world's 196)
	SlopeGravity = 28, -- pull down a hill (studs/s² at a vertical wall)
	ClimbAngle = math.rad(26), -- traction starts to go above this...
	SlideAngle = math.rad(38), -- ...and is gone here: it slides back down
	HoldAngle = math.rad(17), -- parked on a gentler slope than this, it stays put
	MaxStep = 1.4, -- a wheel rolls up a ledge this tall; taller blocks it
	StepHeight = 1.2, -- the obstacle box starts this far up (lower parts roll under the body)
	WallHeight = 2.6, -- terrain lower than this is ground to climb, not a wall
	SuspUp = 2.2, -- wheel probes start this far above the wheel...
	SuspDown = 2.6, -- ...and reach this far below it
	AirGap = 0.35, -- clear of the ground by more than this = airborne (no grip, no steering)
	MaxFall = 150,
	LaunchMax = 30, -- most upward speed a ramp can throw it
	LandSoft = 10, -- touchdown speeds: a bump...
	LandHard = 24, -- ...and the hard landing jolt
	CrashSpeed = 13, -- hitting something faster than this (into it) is a crash, slower a scrape
	Bounce = 0.28, -- how much of a crash comes back as a bounce
	Skin = 0.06,
	PitchRate = 12, -- how fast the body settles onto the ground's slope (per second)
	BoardSpeed = 7, -- get in only below this speed
	ExitSpeed = 10, -- get out only below this speed (unless it's sinking)
	-- The springy body: heave / pitch / roll on top of the ground's slope.
	Bob = {
		HeaveK = 150,
		HeaveZeta = 0.3,
		TiltK = 105,
		TiltZeta = 0.4,
		PitchPerAccel = 0.0024, -- squat under power, dive under brakes
		RollPerAccel = 0.0017, -- lean out of a corner
		MaxPitch = 0.075,
		MaxRoll = 0.065,
		LandKick = 0.02, -- heave velocity per stud/s of touchdown speed
		CrashKick = 0.006,
	},
}

-- Water: deep = the car body's floor under the surface by more than SinkDepth.
Vehicles.Water = {
	Shallow = 0.35, -- water this deep over the ground just slows you and splashes
	ShallowMult = 0.45, -- top speed in shallow water
	ShallowDrag = 5,
	SinkDepth = 1.5,
	FloatDepth = 2.4, -- floating: the pivot sits this far under the surface (roof above water)
	FloatTime = 1.3, -- it floats this long...
	SinkSpeed = 3.2, -- ...then goes down this fast
	DrownAt = 2.7, -- seconds after the splash: whoever's still inside drowns
	RespawnDelay = 4.5, -- after it settles on the bottom: back at a respawn point
	Card = "YOU DROVE INTO THE LAKE.",
	CardText = "The water came in faster than the doors would open.",
	Feed = "drove into the lake", -- the driver
	FeedPassenger = "went into the lake with the car",
	Cause = "Drowned in the lake",
}

-- Fuel use per second (a full tank is 1): idling, and flat out.
Vehicles.Fuel = { Idle = 1 / 1800, Full = 1 / 420 }

-- What the monster hears (Game.Noise.emit radii, times the car's noiseScale).
Vehicles.Noise = {
	Idle = 60,
	Drive = 110,
	Horn = 250,
	Crash = 150,
	Scrape = 45,
	Crank = 90,
	Splash = 120,
	Period = 1, -- seconds between engine noises
}

-- Headlights on: the car is easy to spot (FreeCar.sightMult, for a monster profile's sightRange).
Vehicles.LightsSightMult = 2

-- Surfaces (by Enum.Material name): top speed multiplier, sideways grip (/s), drag (studs/s²),
-- which tyre sound, and how rough the ride is (camera bob).
Vehicles.Surfaces = {
	Asphalt = { speed = 1, grip = 9, drag = 0, sound = "Road", rough = 0.25 },
	Pavement = { speed = 1, grip = 9, drag = 0, sound = "Road", rough = 0.3 },
	Concrete = { speed = 0.95, grip = 8.5, drag = 0.3, sound = "Road", rough = 0.3 },
	Cobblestone = { speed = 0.75, grip = 7, drag = 1.5, sound = "Gravel", rough = 0.8 },
	Brick = { speed = 0.85, grip = 7.5, drag = 0.8, sound = "Road", rough = 0.55 },
	Slate = { speed = 0.75, grip = 6.5, drag = 1.5, sound = "Gravel", rough = 0.7 },
	Rock = { speed = 0.7, grip = 6.5, drag = 1.8, sound = "Gravel", rough = 0.85 },
	Basalt = { speed = 0.7, grip = 6.5, drag = 1.8, sound = "Gravel", rough = 0.85 },
	Limestone = { speed = 0.75, grip = 6.5, drag = 1.5, sound = "Gravel", rough = 0.7 },
	Sandstone = { speed = 0.75, grip = 6.5, drag = 1.5, sound = "Gravel", rough = 0.7 },
	Ground = { speed = 0.62, grip = 5.5, drag = 3, sound = "Gravel", rough = 0.7 },
	Grass = { speed = 0.6, grip = 5, drag = 3.5, sound = "Grass", rough = 0.6 },
	LeafyGrass = { speed = 0.55, grip = 4.8, drag = 4, sound = "Grass", rough = 0.65 },
	Mud = { speed = 0.4, grip = 3, drag = 7, sound = "Mud", rough = 0.9 },
	Sand = { speed = 0.5, grip = 3.5, drag = 5.5, sound = "Gravel", rough = 0.6 },
	Snow = { speed = 0.5, grip = 3.2, drag = 4.5, sound = "Gravel", rough = 0.5 },
	Ice = { speed = 0.9, grip = 1.2, drag = 0.5, sound = "Road", rough = 0.2 },
	Glacier = { speed = 0.9, grip = 1.4, drag = 0.5, sound = "Road", rough = 0.2 },
	Salt = { speed = 0.6, grip = 4, drag = 3, sound = "Gravel", rough = 0.6 },
	Wood = { speed = 0.85, grip = 7.5, drag = 0.8, sound = "Road", rough = 0.5 },
	WoodPlanks = { speed = 0.85, grip = 7.5, drag = 0.8, sound = "Road", rough = 0.55 },
	CorrodedMetal = { speed = 0.85, grip = 7, drag = 0.8, sound = "Road", rough = 0.45 },
	DiamondPlate = { speed = 0.9, grip = 7.5, drag = 0.5, sound = "Road", rough = 0.4 },
	Water = { speed = 0.45, grip = 3, drag = 5, sound = "Water", rough = 0.5 },
	Default = { speed = 0.9, grip = 8, drag = 0.6, sound = "Road", rough = 0.35 }, -- parts: plastic, metal...
}

-- Headlight layers, like Night 1's wagon (lights don't fade with distance, so it's faked with a
-- wide shadowless pool near the bumper, a mid cone and a narrow shadowed throw down the road):
-- { name, angle, range, brightness, shadows }.
Vehicles.HeadLayers = {
	{ "Near", 120, 28, 1.8, false },
	{ "Mid", 60, 90, 2.4, false },
	{ "Throw", 34, 150, 3.6, true },
}
Vehicles.HeadColor = Color3.fromRGB(255, 232, 196)

-- The HUD's speedo: studs/s × SpeedScale, in SpeedUnit.
Vehicles.SpeedScale = 0.75
Vehicles.SpeedUnit = "MPH"

-- Wear and wrecks (server/Vehicles/FreeCar, for cars given hp: FreeCar.setDamage / opts.hp).
-- Damage in hp (Career's car has 100). A crash: (impact - CrashFree) × CrashMult, impact being how
-- hard it went in head on (studs/s). Going explodeSpeed or more (Career: 40 mph) into something
-- solid, at least HeadOn of it head on, and it goes up instead.
Vehicles.Wreck = {
	CrashFree = 9,
	CrashMult = 1.15, -- (20 studs/s into a wall ≈ 13; 35 ≈ 30)
	Body = 2, -- a person or a creature run down: Body + speed × BodyPerSpeed
	BodyPerSpeed = 0.06,
	Glass = 1, -- through a window (under explodeSpeed)
	Hurl = 20, -- into Bigfoot / the teacher, and thrown
	Scrape = 0.4, -- a hard scrape along something
	LandFree = 22, -- a landing harder than this...
	LandMult = 1.2, -- ...per stud/s over
	SmokeBelow = 0.35, -- a thin plume from the bonnet under this much hp left
	WreckDrag = 0.7, -- /s: out of hp, how fast it rolls to a stop
	HeadOn = 0.4, -- of explodeSpeed: a glancing hit at speed doesn't blow it
	-- Players' weapons (FreeCar.weaponHit): past the hp it goes up; on a dead engine, at once.
	GunMult = 4, -- a bullet: the gun's Damage × this
	Bat = 12, -- a bat swing
	BlastNear = 9, -- a grenade (or another car going up) this close: it goes up
	BlastFar = 20, -- ...out to here, BlastHp × how close
	BlastHp = 70,
	Fire = 4, -- hp a second while it burns (Career/Wrecks)
	RiderShare = 0.7, -- of a rider's max health when it goes up (it kills only the already hurt)
	Card = "BURNED",
	CardText = "The car went up with you in it.",
	Feed = "went up with the car",
	Cause = "Burned in a wreck",
	DeadText = "The engine's gone. It won't start again.",
	NoStartText = "It won't turn over. The engine's done.",
}

-- Sounds (Roblox-licensed ProSoundEffects, plus Night 1's car). The client plays them itself,
-- positional on the car.
Vehicles.Sounds = {
	Idle = id(9112988114), -- 1988 Chevy Pickup Truck Idle 1 · engine loop, pitched up with speed (Night 1)
	Start = id(9125350177), -- 2003 Dodge Ram Truck Start... Long Idle · it catches (Night 1)
	CrankFail = id(9125346576), -- 1988 Chevy Pickup Rough Start Turn Off · a try that dies / a stall
	Road = id(9112887000), -- Tires Constant On Bridge 1 · rolling on hard ground (Night 1)
	Gravel = id(9126157444), -- Vehicle Gravel Tires Crunch Constant Over Rocks · dirt, gravel, mud
	Water = id(9120392288), -- Vehicle Pass By Through Water 1 · ploughing through the shallows
	Skid = id(9119186275), -- Skids Tire Screeches On Dirt Pavement 4 · handbrake / sliding (Night 1)
	Door = id(9113204879), -- Audi Car Door Movement Opening Closing 1 (Night 1)
	Horn = id(9125658932), -- Mercedes-Benz 280 SL Horn Short Long Honks
	Crash = id(9118708982), -- Ronking Car Crash 1 · a hard hit
	Bump = id(9120388507), -- Vehicle Panel Impact 10 · a knock, a scrape
	Land = id(9126155907), -- Vehicle Bottom Out Undercarriage Scrape Bump · hard landing
	Splash = id(9116327022), -- Logs And Boards Splash Thrown In Water 10 · into the lake
	SplashSmall = id(9125703162), -- Mud Puddle Splash Shallow Water Impacts
	Bubbles = id(9125337823), -- Bubbles Big Deep Bloop Swells Slow Pass Bys · going under
	Gurgle = id(9125410132), -- Bubbles Suds Slushy Gurgly Water · the cabin flooding
	Underwater = id(9120348019), -- Underwater Movement · heard from inside as it sinks
	Thud = id(9113480917), -- Body Fall Thud 1 · somebody knocked flying
	Rattle = id(9114138854), -- Door Knob Panicky Handling 10 · it's locked
}

-- Clips cut short: the first `fraction` of the clip only, faded out over its last 0.15 s.
Vehicles.SoundCut = {
	Crash = 0.5, -- (the full clip's tail of falling debris ran on far too long)
}

return Vehicles
