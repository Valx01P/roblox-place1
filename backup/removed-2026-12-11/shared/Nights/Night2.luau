-- ModuleScript → ReplicatedStorage.Shared.Nights.Night2
-- Night 2, Widow's Reach Mine. Pure data shared by the server and every client (contract:
-- docs/NIGHTS.md). Must NOT require Config (Config requires this).
--
-- Layout is the only geometry both sides need: the mine's bounds (client grade + sound beds)
-- and the wading zones (slow, noisy water). Everything else lives in Server.Nights.Night2.

local function id(n: number): string
	return "rbxassetid://" .. n
end

local ORIGIN = Vector3.new(4000, 0, 0)

-- Wading zones (world space): the Black Pool basin. Water surface ≈ ORIGIN.Y + 0, floor −2.
local POOL_CENTER = ORIGIN + Vector3.new(66, 0, 106)

return {
	MonsterName = "The Tallow Man",

	Difficulty = {
		Name = "Night 2",
		Title = "Widow's Reach Mine",
		MaxRoundTime = 35 * 60, -- a long night: a good group needs 10-20 minutes, a careful one more
		Locked = false, -- verified end to end in Studio
		Color = Color3.fromRGB(222, 150, 72),
		Blurb = "Nobody's been down the No. 2 shaft in years.",
		Place = "WIDOW'S REACH",
		Story = {
			"You came to look down the old No. 2 shaft. Then the cage dropped.",
			"Four hundred feet down. Your flashlights died in the fall.",
			"The main shaft's ladder is the only way up.",
		},
		Controls = "Click: candle / light · F flashlight · 1-9 items · Shift run · C crouch · E use / hide",
		StartBattery = 0,
		WindEnabled = false,
		NoWindHint = "The crank is rusted solid. Find BATTERIES.",
		DeadLightHint = "Dead. Find BATTERIES. Your candle will do.",
		MonsterActivateDelay = 45, -- seconds after the opening cutscene ends (Objectives.start)…
		MonsterEarlyWake = 15, -- …or any loud noise (boards, cart, wading, a shriek) after this many
		BlastRageTime = 75, -- seconds it hunts enraged after the blast, before it settles to prowling
		MonsterPatrolSpeed = 7.5,
		MonsterChaseSpeed = 17.5,
		MonsterEnragedBonus = 2,
		MonsterSightRange = 55,
		MonsterHearingMult = 1.15,
		MonsterLoseTime = 5,
		-- Its patrol already covers the whole mine (Map.luau). "Outside" is the hiding places
		-- and dead ends: it prowls past those once it's enraged (after the blast), or always
		-- with this on.
		MonsterRoamsOutside = false,
		BatteryDrainPerSec = 2.0,
		StaminaSeconds = 7,
		CoinMult = 1.5,
		-- Night 2 specifics (read by Server.Nights.Night2)
		EscapeTime = 90, -- seconds to climb out once the ladder is whole
		LadderNeeded = 3, -- ladder sections to fix the main-shaft ladderway
		BatteryCharge = 35, -- % per battery picked up
		BatterySpawns = 5, -- batteries lying around per round, +1 per survivor (plus the powder store's; more in containers)
		ContainerBatteries = 5, -- batteries hidden in containers
		CapsNeeded = 1, -- blasting caps to prime the charges (0: no priming step)
		FuseTime = 3, -- plunger pushed → blast
		-- Co-op (see Server.Nights.Night2.Objectives)
		SticksNeeded = 2, -- dynamite to pack into the cave-in…
		SticksNeededGroup = 3, -- …with 3+ survivors (the crate holds 3)
		CartHeaveTime = 1.4, -- two survivors heaving together this long shifts the ore cart
		CartLeverTime = 9, -- solo: levering it with the crowbar instead (loud)
		WedgeTime = 7, -- solo: wedging the ladder's foot with the crowbar (loud)
		LadderKick = 1.1, -- seconds an unbraced ladder holds a climber before it kicks out
		ShareBattery = 20, -- % handed to a friend
	},

	-- Hotbar items (slots after Night 1's). Ids are unique across nights.
	Items = {
		Candle = {
			Icon = "🕯️",
			Name = "CANDLE",
			Hint = "Click: light / pinch out. Gutters when something's near.",
			Use = true,
			Cooldown = 0.8,
		},
		Crowbar = {
			Icon = "🔧",
			Name = "CROWBAR",
			Hint = "Hold E on boards to pry them off. It's loud.",
		},
		Dynamite = {
			Icon = "🧨",
			Name = "DYNAMITE",
			Hint = "Pack it into the CAVE-IN by the main shaft. Then cap, wire, plunger.",
			Use = true,
			Cooldown = 1,
		},
		FuseWire = {
			Icon = "🧵",
			Name = "FUSE WIRE",
			Hint = "Connect it at the charges, run it to the PLUNGER. Takes both hands.",
		},
		Ladder = {
			Icon = "🪜",
			Name = "LADDER",
			Hint = "Bring sections to the foot of the MAIN SHAFT.",
		},
		Caps = {
			Icon = "🥫",
			Name = "BLASTING CAPS",
			Hint = "Press one into the dynamite at the CAVE-IN to prime it.",
		},
		Key_Magazine = {
			Icon = "🗝️",
			Name = "MAGAZINE KEY",
			Hint = "Opens the dynamite cage in the POWDER STORE.",
		},
		Key_Chapel = {
			Icon = "🗝️",
			Name = "CHAPEL KEY",
			Hint = "Opens the miners' chapel, past the Black Pool.",
		},
		Key_Lift = {
			Icon = "🗝️",
			Name = "LIFT ROOM KEY",
			Hint = "Opens the lift room at the foot of the main shaft.",
		},
	},
	ItemOrder = {
		"Candle",
		"Crowbar",
		"Dynamite",
		"Caps",
		"FuseWire",
		"Ladder",
		"Key_Magazine",
		"Key_Chapel",
		"Key_Lift",
	},

	-- Mostly Roblox-licensed ProSoundEffects / APM library audio (all probed: they load).
	Sounds = {
		-- Beds
		N2Rumble = id(9112795571), -- Hollow Rumble 2 (ProSoundEffects) · the mountain's weight
		N2Hum = id(9113731836), -- Cave Presence Constant Eerie Hum 3 (ProSoundEffects)
		N2DripBed = id(9120526794), -- Water Drip Single Drops Into Tin Bucket 5 (ProSoundEffects)
		N2Trickle = id(9120505101), -- Water Cave Trickle Thin Into Small Puddles 4 · at the Black Pool
		N2ShaftWind = id(9114625552), -- Gods Wind Spooky Eerie 3 · down the main shaft
		-- One-shots
		N2Drip = id(9114226496), -- Eerie Drip Crackling Water Drops Echoing 1
		N2Rocks = id(9118693444), -- Rocks Tumble 1
		N2RockDrop = id(9118589474), -- Rock Drops 10 Ft High Onto Rocks Dirt 5
		N2Creak = id(9120829478), -- Wood Creak 1
		N2Splinter = id(9120825850), -- Wood Crack Slow Splintering Crackling 5 · timbers settling
		N2Splash = id(9125703162), -- Mud Puddle Splash Shallow Water Impacts
		N2Wade = id(9120609652), -- Water Wading Walking Through Shallow Pool 2
		-- Candle / items
		N2Match = id(9120930155), -- Wood Matches 1
		N2Snuff = id(9113702967), -- Candles Blow Out Airy Breath Exhale 1
		N2Pry = id(9126239755), -- Wood Crack Thick Splintering Bursts Creaking
		N2Boards = id(9120858323), -- Wood Drop Boards Planks Falling To Ground 5
		N2Crate = id(9120881884), -- Wood Groan Creak Opening Wood Chest 8
		N2LadderFix = id(9120858584), -- Wood Drop Boards Planks Falling To Ground 9
		N2Fuse = id(1841092807), -- Burning Fuse (a) (APM)
		N2Blast = id(9126102254), -- Big Explosion Blast Boom (ProSoundEffects)
		N2Avalanche = id(9113223789), -- Avalanche Rumble Burst Of Rocks 3
		N2Quake = id(9112775181), -- Earthquake Rumble 2
		N2CartScrape = id(9116893799), -- Metal Tank Scrape 3 · the ore cart shifting
		N2CartDrag = id(9116624884), -- Metal Drum Drag 5 · levering it, an inch at a time
		N2CartCrash = id(9116546593), -- Metal Crash 4 · the cart going over
		N2Scrape = id(9116814072), -- Metal Scrape 4 · crowbar on rock
		N2Lever = id(9116260154), -- Lever Two Large Metal Pulls 2 · the plunger, the hooks
		N2Clank = id(9116541944), -- Metal Clanks 2 · wire on the terminals
		N2Rope = id(9118719795), -- Rope Stretch 1 · the ladder straining
		-- The Tallow Man
		N2Click = id(9116202535), -- Knuckle Crack 2 · its joints popping as it crawls
		N2Click2 = id(9116202331), -- Knuckle Crack 1
		N2Chitter = id(9113991859), -- Creature Vocal Spiders Hiss Vocalize Chew 5
		N2Breath = id(9113586144), -- Breath Exhale 17 (pitched way down)
		N2Shriek = id(9125478014), -- Creature Vocal Spider Screech Low To Midrange · caught in a beam
		N2Hiss = id(9113991846), -- Creature Vocal Spider Snarl Hiss Exhale 1
		N2Thud = id(9113480917), -- Body Fall Thud 1 · dropping off the ceiling
		-- The blindlings
		N2BlindShriek = id(9113991185), -- Creature Vocal Spider Hiss Squawk 4 · it's found you
		N2BlindHit = id(9113991080), -- Creature Vocal Spider Hiss Squawk 1 · the bat lands
		N2BlindBite = id(9119559518), -- Squishy Bone Cracks 5
		N2BlindDie = id(9119560180), -- Squishy Bone Cracks 10
		-- The lost miners (Server.Nights.Night2.Miners). Not yet probed in Studio: lengths unknown.
		N2MinerAlert = id(9113987788), -- Creature Vocal Huge Groan Spider Screech 2 (ProSoundEffects) · it's onto you
		N2MinerFlinch = id(9125652466), -- Male Scream Short Yelling Bursts Death Cries (ProSoundEffects) · a beam in its eyes
		N2MinerBite = id(9113538757), -- Bone Cracks 4 (ProSoundEffects) · its claws find you
		N2MinerHit = id(9113542694), -- Bone Cracks 16 (ProSoundEffects) · the bat lands
		N2MinerDie = id(9125652949), -- Male Scream Short Yelling Bursts Death Cries, another take (ProSoundEffects)
		-- The bats (Server.Nights.Night2.Bats). Not yet probed in Studio: lengths unknown.
		N2BatRoost = id(9125387342), -- Bat Noises Constant Chittering Clicking Chirping (ProSoundEffects) · roost loop (client)
		N2BatWake = id(9125386815), -- Bat Noises Bursts Of Wings Flapping Fast Away (ProSoundEffects) · the roost bursts
		N2BatSwarm = id(9125387511), -- Bat Noises Constant Small Group Whining Call (ProSoundEffects) · with the burst
		N2BatAlert = id(9117006438), -- Mouse Vocal 3 (ProSoundEffects) · one has you
		N2BatBite = id(9117009309), -- Mouse Vocal 33 (ProSoundEffects) · a nip
		N2BatHit = id(9113992528), -- Creature Wings 1 (ProSoundEffects) · batted out of the air
		N2BatDie = id(9117008870), -- Mouse Vocal 28 (ProSoundEffects)
	},

	Layout = {
		Origin = ORIGIN,
		-- The whole mine (client grade, beds). World space, axis-aligned.
		Min = ORIGIN + Vector3.new(-300, -30, -250),
		Max = ORIGIN + Vector3.new(300, 150, 250),
		-- Wading zones: { center, radius (xz), top y }. Only the Black Pool for now.
		Water = {
			{ Center = POOL_CENTER, Radius = 29, Top = ORIGIN.Y + 0.4 },
		},
		Pool = POOL_CENTER,
		Shaft = ORIGIN + Vector3.new(196, 0, -2),
		-- Bad air (Server.Nights.Night2.Hazards): a candle won't burn in these. { Center, Radius
		-- (xz), Mouth (where the warning is) }. The client shrinks the flame as you go in.
		BadAir = {
			-- the Warrens dead end where a miner's satchel lies ("IT WAS ON THE CEILING")
			{
				Center = ORIGIN + Vector3.new(-66, 2, -92),
				Radius = 9,
				Mouth = ORIGIN + Vector3.new(-72.7, 2, -97.2),
				Sign = "BAD AIR",
			},
			-- the grotto's low end
			{
				Center = ORIGIN + Vector3.new(110, 2, -78),
				Radius = 7,
				Mouth = ORIGIN + Vector3.new(113.5, 2, -73.1),
				Sign = "BAD AIR\nKEEP OUT",
			},
		},
	},
}
