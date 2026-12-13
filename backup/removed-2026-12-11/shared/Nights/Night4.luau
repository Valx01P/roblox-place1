-- ModuleScript → ReplicatedStorage.Shared.Nights.Night4
-- Night 4, Camp Sundown: pure data (no requires). Merged into Config / Sounds at boot; the
-- server map (Server.Nights.Night4) and the client (Client.Nights.Night4) both read `Layout`.
--
-- Summer of '68: a boy called Eli Hartley swam out to the island at Camp Sundown after lights out
-- and never swam back. The lifeguard on the dock that night was Walt Pruitt, who also wore the
-- camp's papier-mache sun head and was SUNNY at every campfire. He blew his whistle three times.
-- Nobody came. The camp closed the next summer; Walt never left. Fifty-odd years on, four friends
-- get a letter: Camp Sundown is reopening, counselors wanted, report to the lodge by sundown.
-- Signed W. Pruitt, Director. They take Dad's station wagon (patched up after Willow Creek).
--
-- Night-local coordinates: world = Origin + local. North is +Z (toward Night 1 and the lobby).

local O = Vector3.new(0, 0, -4000) -- Nights.ORIGINS.Night4
local GROUND = 2 -- the terrain walking surface almost everywhere (fill top 0, see World)

local function id(n: number): string
	return "rbxassetid://" .. n
end

local function v2(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- Local box (min/max are WORLD Vector3s, like Night 3's Layout boxes).
local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
	return { min = O + Vector3.new(x0, y0, z0), max = O + Vector3.new(x1, y1, z1) }
end

return {
	Difficulty = {
		Name = "Night 2", -- (the id stays "Night4": saves and the code go by it)
		Title = "Camp Sundown",
		MaxRoundTime = 40 * 60, -- the biggest night: a long drive, then the whole camp
		Locked = false,
		Color = Color3.fromRGB(236, 170, 60),
		Blurb = "Camp Sundown is open again.",
		Place = "CAMP SUNDOWN",
		Story = {
			"Camp Sundown is reopening. Counselors wanted. Report by sundown.",
			"Dad's old wagon. The lake road. Nobody's driven it in years.",
			"Nine miles to go, and the sun's already behind the ridge.",
		},
		Controls = "WASD drive · E in/out, hide · Click / F light · hold B wind · 1-9 items · Shift run · C crouch",
		MonsterActivateDelay = 40,
		MonsterPatrolSpeed = 9,
		MonsterChaseSpeed = 18,
		MonsterEnragedBonus = 3,
		MonsterSightRange = 85,
		MonsterHearingMult = 1.1,
		MonsterLoseTime = 7,
		MonsterRoamsOutside = true,
		BatteryDrainPerSec = 1.5,
		StaminaSeconds = 6.5,
		CoinMult = 3,
		-- Camp rules (the PA): a new one every RuleGap seconds (min..max), in force RuleTime seconds.
		RuleGap = { 55, 85 },
		RuleTime = 75,
		RuleFirstDelay = 25, -- after the reveal
		BuddyRadius = 45, -- "buddy system": no friend this close...
		BuddyTime = 14, -- ...for this long and he comes to stalk you
		LightsOutRange = 260, -- a lit torch outdoors is seen from this far while "lights out" holds
		SwimHeard = 700, -- a splash anywhere on the lake carries this far while "no swimming" holds
		-- Objectives
		FusesNeeded = 3,
		ChokeSlip = 7, -- solo: a wedged generator choke slips after this long
		GarageLift = 2.6, -- seconds of lifting the garage door together
		GarageSoloJacks = 4, -- solo: this many jacks with the trolley jack
		WinchHold = 9, -- seconds of winching the fallen tree clear
		CordPulls = 3, -- the motorboat
		SwimSlow = 0.55, -- swimming speed vs walking
	},

	Items = {
		TruckKeys = {
			Icon = "🔑",
			Name = "TRUCK KEYS",
			Hint = "The camp truck in the maintenance garage",
		},
		JerryCan = {
			Icon = "⛽",
			Name = "GAS CAN",
			Hint = "Half full. Something out here still runs on it",
		},
		OfficeKey = {
			Icon = "🗝️",
			Name = "OFFICE KEY",
			Hint = "Opens the director's office, upstairs in his house",
		},
		InfirmaryKey = {
			Icon = "🗝️",
			Name = "CABINET KEY",
			Hint = "Opens the infirmary's medicine cabinet",
		},
		BoathouseKey = {
			Icon = "🗝️",
			Name = "BOATHOUSE KEY",
			Hint = "Opens the boathouse on the beach",
		},
	},
	ItemOrder = { "TruckKeys", "JerryCan", "OfficeKey", "InfirmaryKey", "BoathouseKey" },

	-- Free Creator Store audio (mostly the Roblox-licensed ProSoundEffects / APM libraries).
	Sounds = {
		-- Beds
		N4Lake = id(9120572579), -- Water Lap Small Waves 2 (ProSoundEffects)
		N4Squelch = id(9125703162), -- Mud Puddle Splash Shallow Water Impacts (Sunny's wet boots)
		N4LakeShore = id(9120582087), -- Water Slosh Lake Shore 2 (ProSoundEffects)
		N4Frogs = id(9112762863), -- Crickets And Frogs 1 (ProSoundEffects)
		N4Creek = id(9113996155), -- Creek Night Water Flowing Softly 1 (ProSoundEffects)
		N4Wasps = id(9113752989), -- Central Core Hive Buzzing Insect Swarm 1 (ProSoundEffects)
		N4Buzz = id(9114505206), -- Fly Buzz Irritating 2 (ProSoundEffects)
		N4Static = id(6648328129), -- radio static (52 s loop) · the car radio between stations
		N4PACrackle = id(9113733793), -- Cb Radio Broadcast 8 (ProSoundEffects) · the PA warming up
		N4Swim = id(9120588904), -- Water Splashing Swimming Stroke 1 (ProSoundEffects) · while swimming
		N4TruckIdle = id(9112988114), -- 1988 Chevy Pickup Truck Idle 1 (ProSoundEffects)
		N4Outboard = id(9112786418), -- Gas Powered Cart 1 (ProSoundEffects) · the motorboat, looped
		N4Generator = id(6989262222), -- Diesel Generator · the lodge's generator once it runs
		-- Radio (the car's: the one place with music, and it's faint)
		N4Song1 = id(108438494676606), -- Radio Serenade At Midnight (DistroKid)
		N4Song2 = id(83083776301955), -- Coffee After Midnight (DistroKid)
		N4Song3 = id(97476318292530), -- When We Danced in '34 (DistroKid)
		N4Song4 = id(82940500401384), -- The Laste Evening Transmission (DistroKid)
		N4RadioClick = id(9117158538), -- Old Radio Click On Off Tuning Buzz 1 (ProSoundEffects)
		N4RadioTune = id(9118028337), -- Radio Tuning 1 (ProSoundEffects)
		-- One-shots
		N4Whistle = id(9117261163), -- Pealess Whistle Referee Fox 40 4 (ProSoundEffects) · one short blast
		N4WhistleLong = id(9118114334), -- Referee Whistle Interior Gymnasium 1 (ProSoundEffects)
		N4Feedback = id(9116916661), -- Microphone Feedback Long Nasty Squeals 1 (ProSoundEffects)
		N4Loon = id(115266909543512), -- Loon Call
		N4Howl = id(9120790529), -- Wolf Howl Two Versions 1 (ProSoundEffects) · far off in the woods
		N4Bark = id(9113956187), -- Coyotes Gruff Barking 13 (ProSoundEffects) · the camp dogs
		N4Bark2 = id(9113954868), -- Coyotes Gruff Barking 4 (ProSoundEffects)
		N4Growl = id(9120788137), -- Wolf Growl 3 (ProSoundEffects)
		N4DogBite = id(9120788992), -- Wolf Growls 3 (ProSoundEffects)
		N4DogYelp = id(9113950627), -- Coyote Barks Howls Cries Echo 7 (ProSoundEffects)
		N4Rat = id(9118058248), -- Rat Squeaks 18 (ProSoundEffects)
		N4RatDie = id(9118059660), -- Rat Squeaks 29 (ProSoundEffects)
		N4TreeCrack = id(9126239755), -- Wood Crack Thick Splintering Bursts Creaking (ProSoundEffects)
		N4TreeFall = id(9114221795), -- Earthquake Debris 3 (ProSoundEffects) · a pine coming down
		N4Splash = id(9120585252), -- Water Splash Big Water Splash Dive In 1 (ProSoundEffects)
		N4Twig = id(9120966676), -- Wood Stick Break 15 (ProSoundEffects) · a dry branch underfoot
		N4Cans = id(9117853226), -- Pot Rattle 2 (ProSoundEffects) · a tin-can line
		N4Glass = id(9118763010), -- Safety Glass 1 (ProSoundEffects) · glass underfoot
		N4Creak = id(9120829478), -- Wood Creak 1 (ProSoundEffects) · a board taking your weight
		N4Splinter = id(9120825850), -- Wood Crack Slow Splintering Crackling 5 · ...and giving way
		N4Thud = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects)
		N4Winch = id(9113766302), -- Chain Winch 2 (ProSoundEffects)
		N4Cord = id(136132917853307), -- Generator start up (pull cord)
		N4TruckCrank = id(9125346576), -- 1988 Chevy Pickup Rough Start Turn Off · a try that dies
		N4TruckStart = id(9125350177), -- 2003 Dodge Ram Truck Start · it catches
		N4Pour = id(9120578500), -- Water Runs On Metal 3 (ProSoundEffects) · gas into a tank
		N4Chain = id(9125434606), -- Chain-Link Fence Impacts Hits Metal Rattle (ProSoundEffects)
		N4RollDoor = id(9114436861), -- Fire Door With Chain Rattling 3 (ProSoundEffects) · the garage door
		N4Breaker = id(9119727134), -- Switch Impact On Flip Up Large Metal 2 (ProSoundEffects)
		N4Dial = id(9116785204), -- Metal Ratchet Small Ratchet Clicks 13 (ProSoundEffects) · a safe dial
		N4SafeOpen = id(9116580704), -- Metal Desk Drawer 4 (ProSoundEffects)
		N4Paper = id(9125723307), -- Paper Movement Handling Grabs Flips (ProSoundEffects)
		N4Hook = id(9116541944), -- Metal Clanks 2 (ProSoundEffects) · the boat hook on metal
		N4Skid = id(9119186275), -- Skids Tire Screeches On Dirt Pavement 4 (ProSoundEffects)
		N4Crash = id(9116546593), -- Metal Crash 4 (ProSoundEffects)
		N4TireHiss = id(4772620521), -- Steam Hiss · a slashed tyre going down
		N4Breath = id(9113586144), -- Breath Exhale 17 (ProSoundEffects) · behind the papier-mache head
		-- The thing in the deep woods past the Forest Service wreck (server/Nights/Night4/Bigfoot).
		N4BigfootRoar = id(9120047949), -- Tiger Roars 6 (ProSoundEffects) · it has seen you
		N4BigfootRear = id(9114630281), -- Goliath Vocal Deep Growling Voice 46 · a light in its eyes
		N4BigfootCharge = id(9116302511), -- Lion Roar Short Blast Attack Angry Sharp 4 · it comes
		N4BigfootHuff = id(9112863325), -- Rumble Breath Growl 2 (ProSoundEffects) · winded / turning
		N4BigfootBreath = id(9116300504), -- Lion Roar Growl Exhale Low Rumble Breath 1 · close, unseen
		N4BigfootMaul = id(9125629454), -- Lion Roar Short Attack Lunge Jumping Fightin · its blow
		N4BigfootHurt = id(9120038597), -- Tiger Growls 2 (ProSoundEffects) · a bat hit
		N4BigfootDie = id(9125628981), -- Lion Roar Painful Bellows Cries Whines Gargl · down for good
		-- The director's lawn gnomes (server/Nights/Night4/Gnomes): ceramic, not cartoon.
		N4GnomeWobble = id(9113560118), -- Bowl Wobble Impacts Ceramic Table 1 · one has noticed you
		N4GnomeBite = id(9125466463), -- Creature Bite Pterodactyl Crunch Flying Bug · at the ankle
		N4GnomeHit = id(9113560108), -- Bowl Wobble Impacts Ceramic Table 2 · a bat hit, chipped
		N4GnomeBreak = id(9117859288), -- Pottery Breaks 4 (ProSoundEffects) · smashed
		N4GnomeScrape = id(9113807250), -- Cinder Block Slide On Stone Surface Course 4 · moving
	},

	-- Map layout shared by server and client. Positions are night-LOCAL (x, z) unless they are
	-- boxes (world, like Night 3's). y is the terrain surface (GROUND) unless stated.
	Layout = {
		Origin = O,
		Ground = GROUND,
		Half = 2400, -- the night owns local x, z in [-2400, 2400]
		Water = 0, -- lake / creek surface (world y)

		-- Roads: polylines of local (x, z). kind "Asphalt" (Route 9, the county road: broken
		-- blacktop) or "Dirt" (logging roads). half = half-width in studs.
		Roads = {
			Route9 = {
				kind = "Asphalt",
				half = 11,
				points = {
					v2(1950, 2390),
					v2(1905, 2150),
					v2(1830, 1820),
					v2(1720, 1520),
					v2(1610, 1260),
					v2(1490, 980),
					v2(1330, 730),
					v2(1190, 420),
					v2(1060, 150),
					v2(930, -90),
					v2(800, -260),
					v2(700, -344), -- the washed-out bridge's east end
				},
			},
			FrontRoad = {
				kind = "Asphalt",
				half = 9,
				points = { v2(642, -385), v2(520, -460), v2(400, -515), v2(300, -548), v2(200, -566) },
			},
			Logging = {
				kind = "Dirt",
				half = 8,
				points = { v2(1330, 730), v2(1180, 800), v2(1000, 860), v2(805, 885) },
			},
			LoggingWest = {
				kind = "Dirt",
				half = 8,
				points = { v2(735, 898), v2(560, 950), v2(380, 1010) },
			},
			TowerRoad = {
				kind = "Dirt",
				half = 7,
				points = {
					v2(380, 1010),
					v2(230, 1180),
					v2(120, 1330),
					v2(-120, 1440),
					v2(-380, 1470),
					v2(-660, 1440),
					v2(-860, 1452),
					v2(-1100, 1455),
					v2(-1340, 1380),
					v2(-1490, 1160),
					v2(-1460, 900),
					v2(-1320, 660),
				},
			},
			TowerSpur = {
				kind = "Dirt",
				half = 5,
				points = { v2(120, 1330), v2(50, 1420), v2(-6, 1468) },
			},
			Cutoff = {
				kind = "Dirt",
				half = 7,
				points = {
					v2(380, 1010),
					v2(150, 950),
					v2(-150, 880),
					v2(-480, 820),
					v2(-820, 770),
					v2(-1100, 720),
					v2(-1320, 660),
				},
			},
			CampRoad = {
				kind = "Dirt",
				half = 8,
				points = {
					v2(-1320, 660),
					v2(-1470, 420),
					v2(-1530, 150),
					v2(-1500, -120),
					v2(-1400, -330),
					v2(-1260, -450),
					v2(-1150, -495), -- the back gate
					v2(-1040, -535),
					v2(-930, -555), -- where the tree comes down
					v2(-830, -575),
					v2(-760, -590), -- the back lot
				},
			},
			County = {
				kind = "Asphalt",
				half = 9,
				points = {
					v2(-1320, 660),
					v2(-1600, 640),
					v2(-1880, 605),
					v2(-2050, 592), -- the county gate
					v2(-2250, 582),
					v2(-2392, 576),
				},
			},
			-- Inside the camp: the maintenance garage's drive down to the back lot.
			CampDrive = {
				kind = "Dirt",
				half = 6,
				points = { v2(-720, -468), v2(-722, -530), v2(-745, -575), v2(-760, -592) },
			},
		},

		-- Sundown Creek: from the north edge down into the lake (half-width, local x/z). Route 9
		-- and the logging road cross it on bridges; it walls the camp off on the east.
		Creek = {
			half = 20,
			points = {
				v2(660, 2400),
				v2(690, 2050),
				v2(740, 1700),
				v2(790, 1350),
				v2(770, 892),
				v2(735, 500),
				v2(720, 120),
				v2(690, -180),
				v2(671, -365),
				v2(630, -620),
				v2(590, -880),
				v2(560, -1130),
			},
		},

		-- Lakes: centre (local), radii (x, z), deepest point (world y of the bed).
		Lakes = {
			Sundown = { c = v2(-250, -1500), r = v2(1250, 540), bed = -24 },
			Mirror = { c = v2(-1050, 1230), r = v2(320, 180), bed = -20 },
		},
		Island = { c = v2(-330, -1250), r = 38 }, -- in Lake Sundown: Eli's memorial

		-- Rock ridges walling the camp in (only the back gate gets a car through).
		Ridges = {
			North = { a = v2(-1185, -235), b = v2(655, -235) },
			West = { a = v2(-1185, -235), b = v2(-1185, -1200), gap = { -462, -528 } }, -- gap: z range
		},
		-- The camp pocket (local x0, z0, x1, z1): flat ground, no hills, nothing planted on paths.
		CampArea = { -1150, -1000, 640, -260 },

		-- Places along the roads. pos = centre (local x, z); face = which way the front faces
		-- (a unit Vector2, toward its road); size = footprint (x, z extents before turning).
		Stops = {
			Start = { pos = v2(1898, 2118), face = v2(-0.24, -0.97) }, -- the wagon, pointing down Route 9
			Gas = { pos = v2(1640, 1180), face = v2(-0.919, 0.394), size = v2(76, 64) },
			Motel = { pos = v2(952, 96), face = v2(0.879, -0.476), size = v2(96, 64) },
			JunctionA = { pos = v2(1330, 730) },
			ForkB = { pos = v2(380, 1010) },
			ForkC = { pos = v2(-1320, 660) },
			Tower = { pos = v2(-34, 1500), size = v2(50, 50) },
			RV = { pos = v2(-980, 1535), face = v2(0, -1), size = v2(170, 80) },
			BoatRamp = { a = v2(-990, 1452), b = v2(-990, 1392) }, -- into Mirror Lake (drive in!)
			WashedBridge = { a = v2(700, -344), b = v2(642, -385) },
			TimberBridge = { a = v2(805, 885), b = v2(735, 898) },
			BackGate = { pos = v2(-1150, -495) },
			CountyGate = { pos = v2(-2050, 592) },
			Cutoff = { pos = v2(-930, -555) }, -- the tree he drops across the back road
			-- One of these is blocked every round (Objectives picks): a pine down on the tower road
			-- past the fire tower, or a jackknifed logging truck on the cutoff road.
			TowerBlock = { pos = v2(-520, 1458) },
			CutoffBlock = { pos = v2(-480, 820) },
			Exit = { pos = v2(-2380, 576) }, -- where the county road leaves the map: out
		},

		-- Camp Sundown (local). face: front direction. size: footprint before turning.
		Camp = {
			BackLot = { pos = v2(-760, -600), size = v2(70, 50) },
			Garage = { pos = v2(-720, -450), face = v2(0, -1), size = v2(44, 28) },
			Director = { pos = v2(-500, -395), face = v2(0, -1), size = v2(38, 30) },
			Lodge = { pos = v2(-250, -540), face = v2(0, -1), size = v2(66, 42) },
			Parade = { pos = v2(-250, -660), size = v2(60, 50) },
			Mess = { pos = v2(-20, -520), face = v2(0, -1), size = v2(56, 32) },
			-- Colour-war cabins (the banners inside give the safe's combination).
			Cabins = {
				{ team = "Red", name = "RED HAWKS", pos = v2(80, -385), color = Color3.fromRGB(150, 44, 38) },
				{ team = "Blue", name = "BLUE OTTERS", pos = v2(150, -385), color = Color3.fromRGB(46, 76, 140) },
				{ team = "Green", name = "GREEN PINES", pos = v2(220, -385), color = Color3.fromRGB(52, 110, 60) },
				{ team = "Gold", name = "GOLD SUNS", pos = v2(290, -385), color = Color3.fromRGB(196, 150, 40) },
			},
			CabinFace = v2(0, -1),
			CabinSize = v2(22, 16),
			Counselors = {
				{ name = "COUNSELORS (A)", pos = v2(110, -465) },
				{ name = "COUNSELORS (B)", pos = v2(260, -465) },
			},
			Infirmary = { pos = v2(180, -650), face = v2(0, -1), size = v2(30, 20) },
			Barn = { pos = v2(-560, -730), face = v2(1, 0), size = v2(36, 28) },
			Archery = { pos = v2(-900, -790), size = v2(70, 60) },
			Boathouse = { pos = v2(-110, -985), face = v2(0, -1), size = v2(28, 40) }, -- half over the water
			MainDock = { a = v2(-40, -958), b = v2(-40, -1050) },
			SwimDock = { a = v2(-220, -960), b = v2(-220, -1010), raft = v2(-220, -1040) },
			Chapel = { pos = v2(280, -905), face = v2(0, -1), size = v2(60, 50) }, -- Vespers Point
			Beach = { x0 = -330, z0 = -1000, x1 = 20, z1 = -945 },
			EastLot = { pos = v2(330, -610), size = v2(50, 40) },
			Latrines = { v2(20, -425), v2(355, -450), v2(-420, -650) },
			-- PA horn speakers on poles (the rules come out of these).
			PA = { v2(-232, -682), v2(190, -430), v2(-150, -940), v2(-745, -565), v2(-20, -585), v2(-520, -700) },
			RangerStation = { pos = v2(-250, -2095), face = v2(0, 1), size = v2(40, 30) }, -- across the lake
			RangerDock = { a = v2(-250, -2052), b = v2(-250, -2010) },
		},

		-- Client areas (world boxes).
		Region = box(-2400, -40, -2400, 2400, 300, 2400),
		CampBox = box(-1150, -40, -1060, 650, 200, -250),
		LakeBox = box(-1500, -40, -2045, 1000, 60, -960),
	},
}
