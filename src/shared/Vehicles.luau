-- ModuleScript → ReplicatedStorage.Shared.Vehicles
-- Pure data for the free-roam car (Server.Vehicles.FreeCar / Client.Vehicles.FreeCar): tuning,
-- surfaces, noise radii, lights and sound ids. Must NOT require Config (nights' shared data
-- doesn't either). Units: studs, seconds, radians.

local function id(n: number): string
	return "rbxassetid://" .. n
end

-- What gives way to a car, or is run down by it, takes nothing off the car (2026-12-14, the owner:
-- "if you hit a light pole or sign or male box or trashcan with your car ... it should do no
-- damage to the car", "fences included", "and monsters too, no damage, and whatever other small
-- objects you can run thru"). Read as Vehicles.Wreck.SoftWear by server Vehicles/FreeCar and
-- Career/Ram, which have the list. true: as it was till then, every number below as written
-- (Knock[kind].hp and perSpeed, Knock.WallWear on a fence, Body and Hurl on a creature, a crash
-- into a fence as into any wall, and into the big one at 40 mph the car goes up).
local SOFT_WEAR = false

-- A car breaks a bench as it breaks a sign (2026-12-18, the owner: "the car should break benches
-- as well"). The park's benches are street furniture to Career/Ram, kind "Bench"
-- (Neighborhood's bench builder tags them, Parts.breakable): met at Knock.Speed or more on a job
-- the bench is knocked over and thrown ahead of the car in one piece, cars drive through it
-- where it lies, it costs the car Knock.Bench.slow of its speed and no wear, it is heard as
-- something light, and it stands again at 7 AM. Read as Vehicles.Wreck.Knock.Bench (nil when
-- off) by Neighborhood and Career/Ram. false: a bench is scenery again, a wall to a car.
local BENCHES_BREAK = true

-- A car into something light is heard at half what it was (2026-12-14, the owner: "the car crash
-- shound effect should be like cut by half when we hit like a pole or sign or mailbox or something
-- light, obv if we go into a building than that's different and we'd probably want the full sound
-- effect"). Light is what takes nothing off a car, Career/Ram's list (its isSoft): street furniture
-- (a lamp post, a sign, a mailbox, a bin), a fence, a hedge, the little things on a lot. Read as
-- Vehicles.Wreck.LightCrash, a share of the volume, by server Vehicles/FreeCar and the client's
-- (the car's own crash and knock), and by Career/Ram (the thing's own crunch as it goes down, a
-- fence's splintering). A building's wall, a tree, a rock, a car: as loud as ever. false: all of
-- it as loud as it was (the share is 1).
local QUIET_LIGHT_CRASH = true

-- A car's crash is heard at half (2026-12-18, the owner: "the sound effect for the crash should
-- be 50% quieter"). The car's own two impact sounds, wherever they're played from (the client's
-- Vehicles/FreeCar: "Crash", the hard hit, which is also the bang as a car goes up, and "Bump",
-- its knock or scrape), for every FreeCar: the crew's car, a stolen one, a moped, a brawl's. It
-- multiplies with QUIET_LIGHT_CRASH above, so a sign or a fence is heard at a quarter of what it
-- was before either. What the thing hit sounds like (a prop's crunch, a wall splintering,
-- glass) and a hard landing are as they were. And a car against a car is heard once a hit:
-- pressed together they were a crash every frame, 10 clips on top of each other for each car in
-- one ram (server Vehicles/FreeCar's resolvePairs, now once in its IMPACT_GAP a car, as every
-- other crash was). Read as Vehicles.Wreck.CrashVol, a share of the volume. false: as loud and
-- as often as it was (the share is 1).
local CRASH_HALF = true

-- A car that's gone into a building can always back out of it (2026-12-14, the owner: "if i crash
-- into a building, ideally i want it so i can back up, i dont see why i would be stuck
-- sometimes"). It was stuck three ways, all seen in Studio: what the hit brought down round it
-- (a wall's chunks still in the air, a door's planks, a porch roof, a bookshelf: solid to a car
-- under 6 mph, and a wall's chunks at any speed, which cost it a crash's wear besides); a wheel
-- under a piece of it ("a ledge too tall", which stopped the car like a wall and cost a crash);
-- and, from a standstill inside, the house's own walls and the bin it had thrown, which are a wall
-- at a crawl. Read as Vehicles.Wreck.Knock.BackOut by server Vehicles/FreeCar (it asks the night
-- at any speed, and of a ledge under a wheel) and Career/Ram, which has the rules (its header).
-- false: as it was (asked at 6 mph or more only, and never of a ledge).
local BACK_OUT = true

-- A car breaks into a building cleanly (2026-12-14, the owner: "when i try to drive my car into a
-- house, sometimes it doesnt break in as cleanly as i expect and some pieces remain, im guessing
-- the foundation, but still, i want a nicer breaking experience, like by breaking i mean smashing
-- into a home with my car"). Seen in Studio: the bite took a wall's long bands whole (a 28 stud
-- board toppled onto the lawn) or left one standing knee high across the gap with the car gone
-- through it; and the floor, 1.4 studs up, was a coin's toss: a wheel climbed it, or was a hair
-- short and the car went through the foundation instead, sunk to its sills in the room (into the
-- basement, where the house has one). Now the hole is the car's own shape (Career/Demolish's
-- punch: Knock.HoleSide wider than the car each side, from under it to Knock.HoleTop over its
-- roof), a wall band in it is cut and only that stretch goes, to pieces thrown the car's way at
-- its speed, with whatever else is in it: a window, the bed behind the wall, loot (knocked on);
-- a shop front's mullions and the panes beside the one it broke go the same way; and a
-- building's floor is never gone through: the body rides over its edge and a wheel climbs it
-- (Knock.FloorLift more than it could). Career/Ram's header has the rules, and what's kept.
-- Read as Vehicles.Wreck.Knock.CleanBreak by Career/Ram (the punch, the floor, the window, the
-- shop front, loot) and Career/Demolish (what's a piece: a store's bed, a wall's low band on a
-- building that stands off the grid, a long low table); server Vehicles/FreeCar does the floor
-- when Ram asks it to (onFloor), and reads it twice itself. smashAhead: a house's own window, met
-- at 40 mph or more, no longer blows a car with someone at the wheel, which it did on its way out
-- of a house it had gone through (a storefront's pane still does). stepCar: a wheel going up
-- something in a building the car broke into, the floor or a fallen piece lying on it, is no hard
-- landing (it cost what a drop does, 5 to 16 hp a time). false: the bite, the floor, the window
-- and the landing as they were.
local CLEAN_BREAK = true

-- A person in a car's way is run down, not a wall (2026-12-14; found testing the clean break
-- above, and the same on the street). A player in a car's way always was: the car's through them,
-- they're knocked flat, and it costs the car Wreck.Body + speed × BodyPerSpeed (3 or 4 hp) and a
-- tenth of its speed. A night's bystander (a resident, a clerk, someone on the pavement) was
-- knocked flat or killed the same way, but their body was a wall to the car first: it stopped
-- dead against the homeowner in the room it had just broken into (5 rams of 22), took a crash's
-- wear for it (14 to 50 hp seen, at 17 to 53 studs/s) on top of the 3 or 4, and at 40 mph, which
-- CAR_QUICK's car is doing in 1.6 s, it went up on them like on a wall (seen at 58 studs/s,
-- against a guard on a lawn). Read as Vehicles.Wreck.RunDown by server Vehicles/FreeCar
-- (isIgnorable): a bystander on their feet is no wall to a car going over 9 studs/s (7 mph: what
-- knocks them flat), so the car goes on through and they're run down by the rule that was
-- always there. Slower, they're a wall still. And one who's down, knocked out where a car left
-- them, is driven over at any speed till they get up, as a dead one always was: lying against the
-- car that had run them down, they held it where it stood (seen in Studio: a homeowner lying at
-- the tail of a car that had gone through the house, which backed 1.6 studs in 6 s on the pedal;
-- a knocked-out guard laid behind the tail at a floor's height held it 3 times of 3, 0.7 to 1.5
-- studs in 4 s, and is backed over now, 38 studs in the same 4 s, 3 of 3). false: as it was.
local RUN_DOWN = true

-- A quicker car (2026-12-14, the owner: "i feel like the car should accelerate and reach top speed
-- at least twice as fast, right now its so slow, i can barely reach 40mph with it haha", "like i
-- should be able to reach 60mph in the car"). It topped out at 62 studs/s, 46 on the speedo, and
-- took 4.7 s and 155 studs of clear road to pass 40 mph, 6.7 s to be within a twentieth of its top
-- (Studio, a standing start on the long road). Now: 90 studs/s flat out (67 mph), off the line
-- twice as hard (Accel 35 for 17) and held longer (AccelFade: the pull fades with the fourth power
-- of the speed, not its square), so 40 mph comes in about 1.6 s, 60 in about 2.8 and a twentieth
-- off its top in half the time it took (3.3 s); and brakes to match (65 for 40: from flat out it
-- stops in 62 studs, where it took 48 from its old top; from 62 studs/s it now takes 30).
-- Steering, reverse, the handbrake and every speed the game reads off a car (what blows it at 40
-- mph, what breaks a wall, what knocks someone down) are as they were, in studs/s.
-- And what carries the car's body is a stiff spring, not a rigid align (Car.Follow, FreeCar/Rig):
-- a rigid one moves a body no faster than about 72 studs/s, 54 on the speedo, whatever the sim
-- says (seen in Studio: the sim at 86, the body at 72 and falling behind). So the body has a real
-- velocity now, and shoves what's loose in its way.
-- false: the old numbers, 62 / 17 / square / 40, and the rigid align.
local CAR_QUICK = true

-- A car loses health only to a player's attack on it (2026-12-17, the owner: "also make it so the
-- car doesn't take any damage, like the brown car, it should only take damage if a player
-- purposely hits it, and if they do, the explosion wont kill them"). What still takes health off
-- a car, and blows it at none: a player's round, bolt, beam or rocket that strikes it, the bat and
-- the axe swung on it, the flamethrower's stream held on it, a napalm glob, a fire bolt or a
-- molotov that bursts on it (and the fire that leaves on it or under it, for as long as it burns
-- there), a blast of something a player threw or fired that went off within Wreck.AimedGap studs
-- of its body or after the thrown thing had knocked against it, a town brawl's weapons on it.
-- What takes nothing now and can't blow it: a crash at any speed, into a wall, a prop, a person,
-- a creature or another car, by the one driving or the one driven into; a scrape, a hard landing,
-- glass driven through; a creature throwing it; a round fired at whoever's sat in it (it still
-- stops the round); a blast that wasn't aimed at it (a car, a pump or a helicopter going up
-- beside it, a grenade that went off further away); fire on the ground it didn't get from a
-- weapon on it (a wreck's burning fuel, a fire spreading). Read as Vehicles.Wreck.OnlyAttacks by
-- server Vehicles/FreeCar (every car that wears: wear, and what blew one), Career/Wrecks (the
-- blasts and the fire; the rusty old cars too), Career/BrawlGarage (a brawl's car and moped),
-- Career/Wounds and Career/Cops. `night career carlog` prints what a car last took and what it
-- was spared. false: all of it as it was (every number in Wreck below as written: a crash wears
-- a car and at 40 mph blows it, a blast within BlastFar and any fire under it count, a round at
-- a rider costs the car 4 hp).
local ONLY_ATTACKS = true

-- A car driven hard into another car hurts that car (2026-12-18, the owner: "ensure that the
-- brown car we're driving, if it crashes hard into another car it does that other car damage,
-- and that other car can explode, any of the other cars in the game, tho the brown car we have
-- still takes no damage"). ONLY_ATTACKS above made every crash free for both cars. With this on,
-- a car with a player at its wheel (or one they jumped out of) that goes Knock.RamHard studs/s
-- or more into another car is that player's attack on the car it hit: the car hit takes a
-- crash's wear for the speed, as a weapon's (its bar shows, and out of health it goes up by its
-- own rules: a parked car, a stolen one, a moped, a police car, a rusty old one). The car that
-- did the ramming takes nothing, as ONLY_ATTACKS has it, and nothing comes off the crew's own
-- car (tag "CareerCar") or a car somebody is sat in, whoever rams it. Slower than RamHard, a
-- bump is a bump: nothing off either. Read as Vehicles.Wreck.Knock.RamHurts by server
-- Vehicles/FreeCar (car against car: resolvePairs) and Career/Ram (its hit on a police
-- car and on a rusty old one, which are no FreeCars). `night career ramcar` tries it.
-- false: no crash takes anything off any car, as ONLY_ATTACKS left it (a police car still takes
-- a crash's wear from 13 studs/s, as it did).
local RAM_HURTS_CARS = true

-- A car going up never kills a player (2026-12-17, the owner, of a car a player has attacked:
-- "and if they do, the explosion wont kill them"). Whoever blew it, and wherever they are, sat in
-- it or stood beside it: they're thrown, knocked flat and lose the health they lost before, but
-- never the last of it, so never a life.
-- Creatures, the police, residents, glass and safes take the blast as they did. Read as
-- Vehicles.Wreck.NoKill by server Vehicles/FreeCar (a wreck's riders) and Career/Grenades (the
-- blast of a thing that says it's a car: Career/Wrecks' cars, old cars and burnt police cars).
-- false: as it was (a rider or someone close who was hurt already dies of it: "BURNED", "Caught
-- in a blast").
local BLAST_NEVER_KILLS = true

-- The same in a town brawl, where a car going up is part of the fight: off, so a brawl is as it
-- was. There a car's blast is the brawl's own to count (Shared.Brawl.Blast.Grenade: 100 off a
-- rival within 3 studs of it, falling to nothing at its rim, 26 studs out, × 0.4 behind a wall),
-- it fells a rival who has no more than that left (a kill for whoever blew the car) and does
-- nothing to the one who blew it (server/Harm's BRAWL_SPARES_OWN). true: it takes a rival down
-- to their last health and never fells them. Read as Vehicles.Wreck.NoKillBrawl by Career/
-- Grenades (handed to Career/Brawl's blast) and server Vehicles/FreeCar (a rider who's a
-- fighter).
local BLAST_NEVER_KILLS_IN_BRAWL = false

-- A car is as fast off the road as on it (2026-12-18, the owner: "the car should drive as fast
-- as it does off road as it does on road"). Grass, dirt, leaves, a lot's paving, a pavement: every
-- ground's top speed is asphalt's (it was 0.55 to 0.95 of it by Surfaces below: 54 studs/s on
-- grass where the road gave 90), reverse with it, and under power no ground holds it back, so it
-- gets there as fast as on the road. What a ground still is: its grip (grass slides more, and
-- turns a little wider), its drag once you lift off, its sound and its ride; and shallow water
-- still slows it (Water.ShallowMult). Read as Vehicles.Car.OffroadAsRoad by server
-- Vehicles/FreeCar (spawn) for every FreeCar that handles as a car: the crew's, one stolen off a
-- drive, a police car a player has driven off, a brawl's. The moped (its own handling, Career/
-- Moped) and the scooter (the client's) are as they were, and so is a police car the police
-- drive (no FreeCar). false: each ground's own top speed, as it was.
local OFFROAD_AS_ROAD = true

-- Reverse is twice as fast (2026-12-18, the owner: "backup speed should be faster"). 30 studs/s
-- flat out backwards (22 mph on the speedo) where it was 15, and it pulls away backwards about
-- twice as hard (22 studs/s² for 10), so it's near its top in the same two seconds. Braking,
-- and S while rolling forward, are as they were. The moped's reverse is its own (Career's
-- Moped.Tune). false: 15 and 10, as it was.
local REVERSE_FAST = true

-- Slightly sharper turns (2026-12-18, the owner: "you should be able to take slightly sharper
-- turns, if possible"). The wheels' full lock is 45° for 40 and fades a little later and a
-- little more steeply with speed (SteerFalloff 29 for 27, SteerFade 2.2 for the square), so the
-- car turns about a sixth tighter at a crawl and at half speed, a fifth in between, and next to
-- no tighter flat out, where a sharper wheel would be a twitchy one. Measured in Studio on the
-- road, the circle's radius before and after: 14.0 and 11.7 studs at a crawl, 24.1 and 19.1 at
-- 20 studs/s, 83 and 72 at 54, 200 and 192 at 90. How fast the wheel turns is as it was. The
-- moped's steering is its own. false: 40°, 27 and the square, as it was.
local SHARPER_TURNS = true

local Vehicles = {}

-- Driving ---------------------------------------------------------------------------------------
Vehicles.Car = {
	-- (MaxSpeed, Accel, AccelFade, Brake: the switch at the top of this file, CAR_QUICK.)
	MaxSpeed = if CAR_QUICK then 90 else 62, -- top speed on asphalt (FreeCar.spawn opts.maxSpeed)
	ReverseSpeed = if REVERSE_FAST then 30 else 15, -- (the switch at the top of this file)
	Accel = if CAR_QUICK then 35 else 17, -- from rest; it fades toward the surface's top speed...
	AccelFade = if CAR_QUICK then 4 else 2, -- ...by 1 - (speed / top) ^ this (reverse: the square)
	ReverseAccel = if REVERSE_FAST then 22 else 10,
	Brake = if CAR_QUICK then 65 else 40, -- S while rolling forward (or W while rolling back)
	-- What carries the body to where the sim has the car (FreeCar/Rig's AlignPosition): a spring
	-- this responsive, since a rigid one tops out at about 72 studs/s. nil: rigid, as it was.
	Follow = if CAR_QUICK then 200 else nil,
	Handbrake = 19, -- LEFT SHIFT (pad A): locks the back wheels, slows and lets the tail slide
	Coast = 3.5, -- rolling friction with nothing pressed (plus the surface's own drag)
	EngineBrake = 2.5, -- extra when the engine's running and you lift off
	OverCapDrag = 1.7, -- /s: how fast you bleed down to a slower surface's top speed
	-- (SteerLock, SteerFalloff, SteerFade: the switch at the top of this file, SHARPER_TURNS.)
	SteerLock = math.rad(if SHARPER_TURNS then 45 else 40), -- full lock at a crawl
	SteerFalloff = if SHARPER_TURNS then 29 else 27, -- studs/s where the lock has halved (steering weakens with speed)
	SteerFade = if SHARPER_TURNS then 2.2 else nil, -- ...by 1 / (1 + (speed / SteerFalloff) ^ this); nil: the square
	OffroadAsRoad = OFFROAD_AS_ROAD, -- (the switch at the top of this file)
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
	-- Getting out is at any speed. Rolling, it's a jump: you land beside your door going the car's
	-- way, and the car rolls on by itself (FreeCar's bail). Speeds in studs/s (the speedo's mph is
	-- × SpeedScale: 20 is 15 mph, 45 is 34).
	Bail = {
		StepOut = 4, -- slower than this it's a door opened: you're stood beside it, as ever
		Carry = 0.85, -- of the car's velocity you keep...
		Out = 7, -- ...plus this much away from the door...
		Hop = 12, -- ...and up
		TumbleSpeed = 20, -- faster than you can run (Config.RunSpeed): you land rolling (Items.ragdoll)...
		Tumble = 1, -- ...for this long (s), and TumblePerSpeed more a stud/s over, TumbleMax at most
		TumblePerSpeed = 0.03,
		TumbleMax = 2.2,
		HurtSpeed = 45, -- past this the road takes skin: HurtPerSpeed of your max health a stud/s over,
		HurtPerSpeed = 0.006, -- HurtMax at most, never your last health (at 62: a tenth; from 65, HurtMax)
		HurtMax = 0.12,
		Clear = 1.5, -- s your own car can't knock you down, landing beside it
		-- A car left at explode speed or more goes up on what it hits next at this much of that speed
		-- (40 mph: 24), having slowed on the way there.
		BlowShare = 0.6,
	},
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

-- Headlight layers (lights don't fade with distance, so it's faked with a wide shadowless pool
-- near the bumper and one shadowed cone down the road):
-- { name, angle, range, brightness, shadows, one? }. one = true: a single light at the middle of
-- the nose, not one a side.
-- Three lights a car, the far one 80 studs (2026-12-13). It was six (a Near, a 90-stud Mid and a
-- shadowed 150-stud Throw a side), and driving, the road lit up a square at a time with hard
-- straight edges (the lead: "its like applying tile by tile"): past its per-pixel reach the
-- engine lights the world in blocks, and relights them a few a frame behind a light that moves.
-- Fewer, shorter lights leave it far less to relight, and most of the beam inside what's drawn
-- per pixel.
Vehicles.HeadLayers = {
	{ "Near", 120, 28, 1.8, false },
	{ "Far", 50, 80, 6, true, true },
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
	SoftWear = SOFT_WEAR, -- (the switch at the top of this file)
	RunDown = RUN_DOWN, -- (the switch at the top of this file)
	LightCrash = if QUIET_LIGHT_CRASH then 0.5 else 1, -- (the switch at the top of this file)
	CrashVol = if CRASH_HALF then 0.5 else 1, -- (the switch at the top of this file)
	-- (The three switches at the top of this file: ONLY_ATTACKS, BLAST_NEVER_KILLS and the brawl's.)
	OnlyAttacks = ONLY_ATTACKS,
	NoKill = BLAST_NEVER_KILLS,
	NoKillBrawl = BLAST_NEVER_KILLS_IN_BRAWL,
	-- OnlyAttacks: a blast is aimed at a car when what a player threw or fired went off this many
	-- studs or less from the car's body (or had knocked against the car on its way: Career/
	-- Grenades), and a bottle of fire is on a car when it broke that near it.
	AimedGap = 3,
	-- OnlyAttacks: the weapons whose hit leaves a car alight (server/Gun.carHit's `what`). Fire on
	-- or under a car burns it only while it's alight by one of these (Career/Wrecks).
	Lights = { Stream = true, Glob = true, FireBolt = true, Molotov = true },
	Molotov = 8, -- a bottle breaking on a car: this off it (a napalm glob's), and it's alight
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
	-- What gives when a car's driven into it (FreeCar.onKnock; the breaking is Career/Ram's). Speeds
	-- in studs/s (the speedo's mph is × SpeedScale). What gives is no crash into something solid: it
	-- can't blow the car, whatever the speed.
	Knock = {
		-- Street furniture: going Speed or more (6 mph, glass's) it's knocked down. `slow` of the
		-- car's speed is gone, and hp + speed × perSpeed off it (a lamp post at 40 studs/s: 8).
		Speed = 8,
		Lamp = { slow = 0.4, hp = 4, perSpeed = 0.1 },
		Mailbox = { slow = 0.1, hp = 1, perSpeed = 0.03 },
		Sign = { slow = 0.1, hp = 1, perSpeed = 0.03 },
		Bin = { slow = 0.06, hp = 0.5, perSpeed = 0.02 },
		-- (A drum and a crate, loose as a bin is: Career/Ram's LOOSE_CLUTTER.)
		Barrel = { slow = 0.08, hp = 0.5, perSpeed = 0.02 },
		Crate = { slow = 0.1, hp = 1, perSpeed = 0.03 },
		-- (A park bench: the switch at the top of this file, BENCHES_BREAK.)
		Bench = if BENCHES_BREAK then { slow = 0.15, hp = 1, perSpeed = 0.03 } else nil,
		-- A building: going Wall or more (6 mph, as the furniture) the part it met breaks (a bite out
		-- of it, Career/Demolish) and the car's through, "like going through butter" (the lead,
		-- 2026-12-13: in one side of a house and out the other). WallSlow of the speed is gone and
		-- WallWear hp, a hit; WallFelt or more into the face it's heard and felt as a crash. The
		-- bite, from Wall up to WallFast (37 mph): the car's half width + Reach studs round where it
		-- met, Parts pieces at the most, flung Force as hard as a fireball flings them, from Back
		-- studs behind the wall (so: inward). What a bite leaves standing in the way is passed
		-- through too, and solid again Ghost s later, once the car's GhostClear studs clear of it.
		-- (Till that day: 10 mph into the face, 55% of the speed and a crash's wear a wall, and a
		-- piece that didn't give was a wall: it went in and stopped.)
		Wall = 8,
		WallFast = 50,
		WallInto = 2, -- (studs/s against the face, at the least: under it the car's sliding along it)
		WallSlow = 0.05,
		WallWear = 1,
		WallFelt = 13,
		Reach = { 2.5, 4.5 },
		Parts = { 18, 40 },
		Force = { 0.45, 1.1 },
		Back = 1.5,
		Again = 0.2, -- s before the same car bites again (grinding along a wall, it chews steadily)
		Bites = 4, -- of Demolish's a hit, at the most: the pieces are shared out between them
		Ghost = 3,
		GhostClear = 12,
		-- A clean break (the switch at the top of this file, CLEAN_BREAK; Career/Ram's header).
		CleanBreak = CLEAN_BREAK,
		HoleSide = 1, -- studs the hole's wider than the car, each side
		HoleTop = 2.2, -- ...and higher than its roof (the floor inside is 1.4 up from the lawn, 1.6 at the most)
		HoleUnder = 0.3, -- ...and lower than its wheels
		HoleParts = 120, -- parts a hit's punches take at the most (a band cut is one; a bed is 31)
		HoleBites = 8, -- punches a hit, at the most (Bites: a bite's are 4)
		FloorLift = 0.8, -- studs over what a wheel climbs (Car.MaxStep) that a building's floor may be
		LootCarry = 1.2, -- of the car's speed: how fast loot in its way is knocked on
		-- Backing out (the switch at the top of this file; Career/Ram's header). A car that's
		-- broken into a building is in it till it's BackClear studs from where it last went
		-- through any of it.
		BackOut = BACK_OUT,
		BackClear = 25,
		-- A fuel pump (Career/Pumps): Pump or more (8 mph) and it goes up, there and then.
		Pump = 10.7,
		-- Car against car (FreeCar's own, at Car.CrashSpeed closing or more): both take a crash's
		-- wear for the closing speed, RamMin at the least, and the one that was run into (the other
		-- brought RamShare of the closing speed or more) goes up if that's all it had left, or its
		-- engine was dead already. A police car (not a FreeCar: its own hp) takes the same.
		RamMin = 6,
		RamShare = 0.25,
		-- (The switch at the top of this file, RAM_HURTS_CARS: a player's car going RamHard studs/s
		-- or more into another car, 20 on the speedo, is their attack on it.)
		RamHurts = RAM_HURTS_CARS,
		RamHard = 27,
	},
	ChainDelay = { 0.15, 0.35 }, -- s from a blast to the car beside it going up (Career/Wrecks)
	-- Players' weapons (FreeCar.weaponHit): past the hp it goes up; on a dead engine, at once.
	GunMult = 4, -- a bullet: the gun's Damage × this
	Bat = 12, -- a bat swing
	-- (OnlyAttacks: of the next four, only a blast aimed at the car, AimedGap above, and only fire
	-- a player's weapon put on it. NoKill: the rider's share stops at the last of their health.)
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
