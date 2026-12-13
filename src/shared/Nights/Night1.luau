-- ModuleScript → ReplicatedStorage.Shared.Nights.Night1
-- Night 1, Willow Creek Elementary. Pure data shared by the server and every client (contract:
-- docs/NIGHTS.md), merged over Config.Difficulty.Night1. Must NOT require Config (Config
-- requires this).

local function id(n: number): string
	return "rbxassetid://" .. n
end

return {
	Difficulty = {
		Blurb = "Just a shortcut through the woods.",
		Story = {
			"June 12. A shortcut through Willow Creek. Then a tree.",
			"The car's dead. No signal. Through the trees: an old school.",
			"Somewhere, a child is counting. There are no children out here.",
		},
		Controls = "Click / F light · 1-9 items · Shift run · C crouch · E use / search / hide",
		-- A bigger night: the woods take a while. (Round.luau reads this per night.)
		MaxRoundTime = 35 * 60,
		RescueTime = 100,
		-- Night 1 specifics (read by Server.Objectives / Server.Nights.Night1)
		FusesNeeded = 4, -- the fuse box has four slots
		FusesInContainers = 4, -- fuses hidden in drawers, lockers and boxes...
		FusesInOpen = 1, -- ...plus one left lying about (and maybe a spare in the boiler room)
		ChokeCatchSolo = 0.45, -- chance a pull catches with nobody on the choke (alone)
		ChokeCatchGroup = 0.25, -- ...and with friends who could be holding it
		HatchSoloTime = 7, -- seconds to heave the cellar hatch open alone (loud)
		HatchTeamTime = 1.2, -- two survivors heaving together
		KidSight = 40,
		-- Once it's awake (you went into the school) it isn't just the school's any more: it
		-- walks the yard and the woods too, drifting toward wherever you are.
		MonsterRoamsOutside = true,
		-- What the crash broke (Server.Nights.Night1.Car rolls them each round, out of a flat
		-- TYRE, a snapped FAN BELT, an empty TANK and a dead BATTERY). The mode overrides it.
		CarDamages = 2,
	},

	Items = {
		Key_Janitor = {
			Icon = "🔑",
			Name = "PIKE'S KEYS",
			Hint = "Opens the MAINTENANCE shed in the schoolyard.",
		},
		Key_Boiler = {
			Icon = "🗝️",
			Name = "BOILER KEY",
			Hint = "Opens the BOILER ROOM, off the main corridor.",
		},
		Key_Principal = {
			Icon = "🔑",
			Name = "PRINCIPAL'S KEY",
			Hint = "Opens the PRINCIPAL'S OFFICE, where the phone is.",
		},
		-- The car route (Server.Nights.Night1.Car).
		Jack = {
			Icon = "🛠️",
			Name = "CAR JACK",
			Hint = "Hold E at the car's flat front tire.",
		},
		FanBelt = {
			Icon = "➰",
			Name = "FAN BELT",
			Hint = "Hold E at the car's open hood.",
		},
		GasCan = {
			Icon = "⛽",
			Name = "GAS CAN",
			Hint = "Hold E at the car's fuel cap (back, driver's side).",
		},
		CarBattery = {
			Icon = "🔋",
			Name = "CAR BATTERY",
			Hint = "Hold E at the car's battery (under the hood, driver's side).",
		},
	},
	ItemOrder = { "Key_Janitor", "Key_Boiler", "Key_Principal", "Jack", "FanBelt", "GasCan", "CarBattery" },

	-- Sounds (all diegetic one-shots / positional loops; no music).
	Sounds = {
		N1KidAlert = id(9125438052), -- Child Scream Nightmare Distant Grating Shriek (ProSoundEffects) · a kid spots you / comes out
		N1KidBite = id(9114771792), -- Hand Slap Claps 3 (ProSoundEffects) · small hands grabbing
		N1KidHit = id(135076986499326), -- Bone break · the bat connects
		N1KidDie = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects) · it drops: silent at once, no scream over the body
		N1SwingCreak = id(9119684068), -- Swing Set Back And Forth 2 (ProSoundEffects)
		N1HatchCreak = id(9126263691), -- Wood Groan Creak Opening Wood Chest Coffin 1 (ProSoundEffects)
		N1Creek = id(9113996155), -- Creek Night Water Flowing Softly 1 (ProSoundEffects) · positional loop
		N1Paper = id(9125723307), -- Paper Movement Handling Grabs Flips (ProSoundEffects) · reading a note
		N1DoorBang = id(1837829565), -- HIT-Door Slam 02 (APM) · a door thrown open
		-- The car (ProSoundEffects vehicle recordings).
		N1CarCrank = id(9125346576), -- 1988 Chevy Pickup Rough Start Turn Off · a try that dies
		N1CarStart = id(9125350177), -- 2003 Dodge Ram Truck Start... Long Idle · it catches
		N1CarIdle = id(9112988114), -- 1988 Chevy Pickup Truck Idle 1 · engine loop (pitched up with speed)
		N1CarRoad = id(9112887000), -- Tires Constant On Bridge 1 · rolling loop
		N1CarDoor = id(9113204879), -- Audi Car Door 1 · getting in
		N1CarHood = id(9112981962), -- 1986 Cadillac De Ville Trunk 1 · bonnet / boot
		N1CarClick = id(107192247803311), -- Impala Dead Battery Starter Click · a flat battery
		N1CarPour = id(9120578500), -- Water Runs On Metal 3 (ProSoundEffects) · fuel into the tank
		N1Skid = id(9119186275), -- Skids Tire Screeches On Dirt Pavement 4 (ProSoundEffects) · the opening
		N1Crash = id(9116546593), -- Metal Crash 4 (ProSoundEffects) · ...and the tree
		N1Steam = id(4772620521), -- Steam Hiss · a snapped belt's smoke, a tyre going down (pitched)
		N1Hazard = id(155953872), -- Hazard Lights (ticking relay) · the opening's dying battery
		N1Drip = id(9126182087), -- Water Drip Distant Single Splattering Drops (ProSoundEffects) · gas from a holed tank
		-- The car radio (Server/Client Nights.Night1.Radio): its clicks, the dial, the dead air,
		-- and the oldies station (licensed library tracks).
		N1RadioClick = id(9117158538), -- Old Radio Click On Off Tuning Buzz 1 (ProSoundEffects)
		N1RadioTune = id(9118028337), -- Radio Tuning 1 (ProSoundEffects)
		N1RadioStatic = id(6648328129), -- static (52 s loop)
		N1RadioChatter = id(9125774208), -- Police Radio Line Feed Radio Voices Static 1 (ProSoundEffects)
		N1Song1 = id(108438494676606), -- Radio Serenade At Midnight (DistroKid)
		N1Song2 = id(83083776301955), -- Coffee After Midnight (DistroKid)
		N1Song3 = id(97476318292530), -- When We Danced in '34 (DistroKid)
		N1Song4 = id(82940500401384), -- The Laste Evening Transmission (DistroKid)
		N1Song5 = id(97945540700031), -- Radio Memories (DistroKid)
		-- The hunters' woods and the wrecked school (Server Nights.Night1.Hazards).
		N1TrapSnap = id(9116736647), -- Metal Lid Drop Hard Lid Close Drops 7 (ProSoundEffects) · jaws shut
		N1Crow = id(9118066302), -- Raven 6 (ProSoundEffects) · a crow croaks in the dark
		N1Crow2 = id(9118066673), -- Raven 8 (ProSoundEffects)
		N1CrowBurst = id(9125738421), -- Pigeon Surges Sudden Bursts Of Birds Flying (ProSoundEffects)
		N1Cans = id(9117853226), -- Pot Rattle 2 (ProSoundEffects) · a tin-can alarm line
		N1Glass = id(9118763010), -- Safety Glass 1 (ProSoundEffects) · glass underfoot (short slices)
		-- The night's other enemies (Server Nights.Night1.Enemies).
		N1RatAlert = id(9118055004), -- Rat Squeaks 10 (ProSoundEffects) · a rat spots you / bolts from a beam
		N1RatBite = id(9118058682), -- Rat Squeaks 22 (ProSoundEffects) · a bite
		N1RatHit = id(9113525391), -- Body Impact 1 (ProSoundEffects) · the bat connects
		N1RatDie = id(9118059660), -- Rat Squeaks 29 (ProSoundEffects)
		N1RatSkitter = id(9126280858), -- Wood Skitter Scraping Dried Palm Frond (ProSoundEffects) · claws, before a pack comes out
		N1CreepHiss = id(9113989919), -- Creature Vocal Spider Hiss Exhale 1 (ProSoundEffects) · the hall thing sees you / is lit
		N1CreepSlash = id(9113453649), -- Blade Scrape Slide Metal Bar Against Knife 5 (ProSoundEffects) · its blade fingers
		N1CreepHit = id(9116484222), -- Meat Chop Big Meaty Impacts 5 (ProSoundEffects) · the bat connects
		N1CreepDie = id(9113987655), -- Creature Vocal Huge Groan Spider Screech 1 (ProSoundEffects)
		N1GrinShriek = id(9125474863), -- Creature Screech Pterodactyl Vocals Screams (ProSoundEffects) · the woods thing spots you
		N1GrinBite = id(9125475729), -- Creature Vocal Spider Growl Belch Hiss Snarl (ProSoundEffects) · it strikes
		N1GrinHit = id(9113542363), -- Bone Cracks 10 (ProSoundEffects) · the bat connects
		N1GrinDie = id(9113988323), -- Creature Vocal Pterodactyl Death Shriek 5 (ProSoundEffects)
		-- The cave creeps (Server Nights.Night1.Creeps; the cut mine night's miner sounds).
		N1CaveAlert = id(9113987788), -- Creature Vocal Huge Groan Spider Screech 2 (ProSoundEffects) · it's onto you
		N1CaveBite = id(9113538757), -- Bone Cracks 4 (ProSoundEffects) · its claws find you
		N1CaveHit = id(9113542694), -- Bone Cracks 16 (ProSoundEffects) · the bat lands
		N1CaveDie = id(9125652949), -- Male Scream Short Yelling Bursts Death Cries (ProSoundEffects)
		-- The big one in the woods (Server Nights.Night1.Bigfoot; the cut camp night's sounds).
		N1BigfootRoar = id(9120047949), -- Tiger Roars 6 (ProSoundEffects) · it has seen you / it calls them
		N1BigfootRear = id(9114630281), -- Goliath Vocal Deep Growling Voice 46 · a light in its eyes
		N1BigfootCharge = id(9116302511), -- Lion Roar Short Blast Attack Angry Sharp 4 · it comes
		N1BigfootHuff = id(9112863325), -- Rumble Breath Growl 2 (ProSoundEffects) · winded / turning
		N1BigfootMaul = id(9125629454), -- Lion Roar Short Attack Lunge Jumping Fightin · its blow
		N1BigfootHurt = id(9120038597), -- Tiger Growls 2 (ProSoundEffects) · a bat hit
		N1BigfootDie = id(9125628981), -- Lion Roar Painful Bellows Cries Whines Gargl · down for good
		N1BigfootThud = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects) · it hits something / someone
		N1TreeCrack = id(9126239755), -- Wood Crack Thick Splintering Bursts Creaking (ProSoundEffects) · a charge into a tree
	},

	-- Map layout the client needs too (Woods.luau builds from it).
	Layout = {
		Creek = {
			Vector3.new(-760, 0, 380),
			Vector3.new(-560, 0, 425),
			Vector3.new(-420, 0, 452),
			Vector3.new(-330, 0, 470),
			Vector3.new(-240, 0, 505),
			Vector3.new(-150, 0, 560),
			Vector3.new(-80, 0, 625),
			Vector3.new(-10, 0, 760),
		},
		World = 680,
	},
}
