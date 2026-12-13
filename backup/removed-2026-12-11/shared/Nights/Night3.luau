-- ModuleScript → ReplicatedStorage.Shared.Nights.Night3
-- Night 3, Blackwick Isle: pure data (no requires). Merged into Config / Sounds at boot; the
-- server map (Server.Nights.Night3) and the client (Client.Nights.Night3) both read `Layout`.
--
-- The Choir of the Last Candle brought you to their island to feed the thing they were calling
-- up from the dark. It came. The Choir is gone. You are still here, tied to a post in their
-- basement, and the candles are burning down.

local O = Vector3.new(-4000, 0, 0) -- Nights.ORIGINS.Night3
local BF = -8 -- basement floor (top surface, world y)
local TF = 16 -- temple floor (top surface, world y)

local function box(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
	return { min = O + Vector3.new(x0, y0, z0), max = O + Vector3.new(x1, y1, z1) }
end

local function id(n: number): string
	return "rbxassetid://" .. n
end

return {
	Difficulty = {
		Name = "Night 3",
		Title = "Blackwick Isle",
		MaxRoundTime = 35 * 60, -- a long night: a good group needs 10-20 minutes, a careful one more
		Locked = false, -- verified end to end in Studio
		Color = Color3.fromRGB(214, 92, 44),
		Blurb = "You were the offering.",
		Place = "BLACKWICK ISLE",
		Story = {
			"Last ferry of summer to Blackwick Isle. The islanders were so kind.",
			"Their Choir poured you something bitter and read your name aloud.",
			"You wake tied to a post under their temple.",
		},
		Controls = "Click / F light · hold B wind · 1-9 items · Shift run · C crouch · E hide · G give item",
		MonsterActivateDelay = 18,
		MonsterPatrolSpeed = 8.5,
		MonsterChaseSpeed = 17.5,
		MonsterEnragedBonus = 2.5,
		MonsterSightRange = 80,
		MonsterHearingMult = 1.15,
		MonsterLoseTime = 7,
		-- (Night 3 fills the profile's outsidePatrol with the island only once the temple doors are
		-- open: until then there is no "outside" for it to roam.)
		MonsterRoamsOutside = true,
		BatteryDrainPerSec = 1.9,
		StaminaSeconds = 6,
		CoinMult = 2.5,
		-- Night 3 objectives
		SigilsNeeded = 3,
		PlanksNeeded = 6,
		CordPulls = 3,
		EscapeTime = 45,
		-- The boat: FuelNeeded cans in the tank. FuelLying lie out at the landmarks, FuelHidden are
		-- dealt into the island's containers, and one more waits in the padlocked locker on the dock.
		FuelNeeded = 4,
		FuelLying = 2,
		FuelHidden = 3,
		-- It's half full of rainwater: BailScoops scoops (hold BailHold seconds each; two people
		-- bailing at once go twice as fast) before the motor will run.
		BailScoops = 10,
		BailHold = 2.2,
		-- Stay hidden this long and it comes to listen at your hiding place (it can't see in).
		HideSenseTime = 40,
		-- The darker the island gets, the faster it moves (studs/s added at 0% candles lit).
		DarkPatrolBonus = 3,
		DarkChaseBonus = 3.5,
	},

	Items = {
		SigilStone = {
			Icon = "🌑",
			Name = "SIGIL",
			Hint = "Set them in the seal behind the altar",
		},
		Tinderbox = {
			Icon = "🔥",
			Name = "TINDER",
			Hint = "Hold E at a dark candle circle to relight it",
		},
		SaltPouch = {
			Icon = "🧂",
			Name = "SALT",
			Hint = "Click: pour a salt ring. He can't cross it",
			Use = true,
			Cooldown = 1.2,
		},
		ClawHammer = {
			Icon = "🔨",
			Name = "HAMMER",
			Hint = "Pry the planks off the temple's main doors",
		},
		FuelCan = {
			Icon = "⛽",
			Name = "FUEL",
			Hint = "Bring it to the boat at the dock",
		},
		SparkPlug = {
			Icon = "🔩",
			Name = "PLUG",
			Hint = "Bring it to the boat's motor",
		},
		Key_Reliquary = {
			Icon = "🗝️",
			Name = "RELIQUARY KEY",
			Hint = "Opens the reliquary cage in the OSSUARY",
		},
		Key_Vestry = {
			Icon = "🗝️",
			Name = "VESTRY KEY",
			Hint = "Opens the vestry, off the west aisle",
		},
		Key_Tomb = {
			Icon = "🗝️",
			Name = "TOMB KEY",
			Hint = "Opens the keeper's tomb in the cliff graveyard",
		},
		Key_Locker = {
			Icon = "🗝️",
			Name = "LOCKER KEY",
			Hint = "Opens the fisherman's locker on the dock",
		},
	},
	ItemOrder = {
		"Tinderbox",
		"SaltPouch",
		"SigilStone",
		"ClawHammer",
		"FuelCan",
		"SparkPlug",
		"Key_Reliquary",
		"Key_Vestry",
		"Key_Tomb",
		"Key_Locker",
	},

	-- Free Creator Store audio (mostly the Roblox-licensed ProSoundEffects / APM libraries).
	Sounds = {
		-- Beds
		N3CryptDrone = id(9114353273), -- Evil Drone Deep Rumbly Mystical Ghostly 2 (ProSoundEffects)
		N3TempleWind = id(9114057104), -- Desert Wind Whistley Light Gusts 1 (ProSoundEffects)
		N3Rain = id(9112858162), -- Rainstorm Heavy Summer Downpour 2 (ProSoundEffects)
		N3RainFar = id(9112857744), -- Rainstorm Distant Summer Rain 1 (ProSoundEffects) · indoors
		N3Surf = id(9126201834), -- Waves Long Rolling In Constantly Heavy Surf (ProSoundEffects)
		N3StormWind = id(9113286969), -- Barstow Wind Light Blustery Low Howl 2 (ProSoundEffects)
		N3Jungle = id(9117114457), -- Night Jungle 7 (ProSoundEffects)
		-- One-shots
		N3Whisper = id(9113588014), -- Breathy Whisper Inhale Exhale Reaction 10 (ProSoundEffects)
		N3Bones = id(189683058), -- Skeleton Bones Rattling
		N3StoneScrape = id(9113807062), -- Cinder Block Slide On Stone Surface Course 2 (ProSoundEffects)
		N3Bell = id(1835336539), -- Death Toll Church Bell (APM) · the fallen bell, far away
		N3ThunderNear = id(95410087861011), -- heavy thunder
		N3Struggle = id(9125407239), -- Bow Stretches Wood Creaking Ripping Tearing (ProSoundEffects)
		N3Sigil = id(9114036511), -- Deep Impacts 7 (ProSoundEffects)
		N3SealOpen = id(9113807632), -- Cinder Block Slide On Stone Surface Course 3 (ProSoundEffects)
		N3Plank = id(9120965080), -- Wood Splinter 1 (ProSoundEffects)
		N3DoorsOpen = id(9114135682), -- Door Creak 1 (ProSoundEffects) · pitched way down
		N3Ignite = id(4510176414), -- Matchstick
		N3Snuff = id(9113702967), -- Candles Blow Out Airy Breath Exhale 1 (ProSoundEffects)
		N3Breath = id(9113702955), -- Candles Blow Out Airy Breath Exhale 2 (ProSoundEffects) · pitched down
		N3Salt = id(9118770347), -- Sand Pour Falling On Cement Shaking Bag 8 (ProSoundEffects)
		N3Cord = id(136132917853307), -- Generator start up (pull cord)
		N3Engine = id(9112786418), -- Gas Powered Cart 1 (ProSoundEffects) · the outboard, looped
		N3Pour = id(9113555949), -- Bottle Pour Water Into Glass (ProSoundEffects) · pitched down
		N3Pickup = id(9113249826), -- Bag Grab Quick 2 (ProSoundEffects)
		N3Winch = id(9113766302), -- Chain Winch 2 (ProSoundEffects)
		N3GrateSlam = id(9116684884), -- Metal Impacts 5 (ProSoundEffects) · the grate slamming down
		-- Hazards (same takes as Night 2's mine)
		N3Creak = id(9120829478), -- Wood Creak 1 · a rotten board taking your weight
		N3Splinter = id(9120825850), -- Wood Crack Slow Splintering Crackling 5 · ...and giving way
		N3Rocks = id(9118693444), -- Rocks Tumble 1 · grit trickling from a loose vault stone
		N3RockDrop = id(9118589474), -- Rock Drops 10 Ft High Onto Rocks Dirt 5 · the stone coming down
		N3Splash = id(9125703162), -- Mud Puddle Splash Shallow Water Impacts · wet stone, the undertow
		-- The husks
		N3HuskShriek = id(9113991080), -- Creature Vocal Spider Hiss Squawk 1 (ProSoundEffects)
		N3HuskBite = id(9113989919), -- Creature Vocal Spider Hiss Exhale 1 (ProSoundEffects)
		N3HuskHit = id(9125475729), -- Creature Vocal Spider Growl Belch Hiss Snarl (ProSoundEffects)
		N3HuskDie = id(9113988191), -- Creature Vocal Pterodactyl Death Shriek 2 (ProSoundEffects)
		N3HuskHum = id(1845929166), -- Monks' Chant (APM) · the hymn, hummed softly by each husk
		-- The living Choir (Cultists) and the temple rats
		N3CultHymn = id(1845929265), -- Chanting Monk C (APM) · murmured by each cultist, looped, pitched down
		N3CultCall = id(9125652466), -- Male Scream Short Yelling Bursts Death Cries (ProSoundEffects) · it saw you
		N3CultClaw = id(9125441917), -- Cloth Rips Tears Scissor Slashes On Material (ProSoundEffects) · claws
		N3CultGrunt = id(9116457892), -- Male Vocal Grunts Coughs Panting 4 (ProSoundEffects) · batted
		N3CultDie = id(9114030411), -- Death Gasp Pained Gasps Short Inhales 12 (ProSoundEffects)
		N3RatSqueak = id(9118055004), -- Rat Squeaks 10 (ProSoundEffects)
		N3RatDie = id(9118058682), -- Rat Squeaks 22 (ProSoundEffects)
		-- The Unlit
		N3Growl = id(9114628818), -- Goliath Vocal Deep Growling Voice 22 (ProSoundEffects)
		N3Rise = id(9114630281), -- Goliath Vocal Deep Growling Voice 46 (ProSoundEffects)
		N3Blink = id(9125404581), -- Boom Pass By Subtle Low End Five Variations (ProSoundEffects)
		N3Shriek = id(9113988323), -- Creature Vocal Pterodactyl Death Shriek 5 (ProSoundEffects)
	},

	-- Map layout shared by server and client (world space).
	Layout = {
		Origin = O,
		BF = BF,
		TF = TF,
		-- Client areas (highest priority first when they overlap).
		Chamber = box(-33, BF - 4, 69, 33, TF - 2.5, 131),
		Stair = box(-7, BF - 4, 130, 7, TF + 0.5, 181),
		Crypt = box(-126, BF - 4, -4, 126, TF - 2.5, 136),
		Temple = box(-63, TF - 3, 37, 63, TF + 40, 193),
		Isle = box(-760, -60, -760, 760, 260, 760),
		-- Rain falls through the temple's collapsed roof here.
		RoofHole = box(-13, TF, 79, 13, TF + 30, 103),
		IslandCenter = O + Vector3.new(0, 0, -10),
		IslandRadius = 310,
	},
}
