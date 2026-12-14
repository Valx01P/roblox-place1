-- Sound asset ids (free Creator Store audio, mostly the Roblox-licensed ProSoundEffects/APM
-- libraries). Empty strings are skipped silently, so the game still runs without any of them.
-- Monster dialogue uses Roblox's built-in text-to-speech instead of audio assets.

local function id(n: number): string
	return "rbxassetid://" .. n
end

local Sounds = {
	-- Beds / loops
	Ambience = id(9112764023), -- Crickets Canyon 2 (ProSoundEffects) · woods night bed
	WoodsWind = id(9116258071), -- Leaves Rustle Wind Blowing Through Trees 1 (ProSoundEffects)
	SchoolDrone = id(9125400975), -- Body Interior Big Rumbly Presence Low Drone (ProSoundEffects) · room tone
	LightHum = id(4227579935), -- Fluorescent Light Hum (loop) · inside once the power is on
	GeneratorRun = id(6989262222), -- Diesel Generator · positional loop at the generator

	-- No music. (The rain and the chase music were the horror game's, and went with it.)
	Heartbeat = id(9043365842), -- HEARTBEAT 02 96BPM (APMOfficial)

	-- Stingers / scares
	Scream = id(84864462000645), -- Demon Monster (Scream) · catch + jumpscare troll
	Sting = id(9047014561), -- Beautiful Horror - Stinger 3 (APMOfficial) · (unused: no stingers)

	-- Trolls
	Slap = id(9114771792), -- Hand Slap Claps 3 (ProSoundEffects)
	Swing = id(123796710194563), -- Whoosh Swinging Sound
	Fart = id(137644960996530), -- Whoopee Cushion Big (DailySoundsFX) · the Fart troll

	-- The guns (client/Gun, server/Gun). The shots are multi-shot clips: Config.Guns' SoundEnd plays
	-- only the first one (a PlaybackRegion).
	PistolShot = id(9114696948), -- Gun Blank Ammunition 101 (ProSoundEffects) · .50 single shot, heavy, 3.4 s
	RifleShot = id(9114551147), -- Galil Assault Rifle 2 (ProSoundEffects) · close, echo, quick decay (full auto)
	GunDry = id(9117396530), -- Pistol Handling 1 (ProSoundEffects) · handling click, 1.0 s: the dry fire
	-- The flamethrower (client/Flame, server/Flame). Stand-ins until real fire audio is picked:
	-- the steam hiss pitched down reads as the gas roaring out, and as a patch burning, softer.
	FlameLoop = id(4772620521), -- Steam Hiss (pitched ~0.55) · the stream, looped while it fires
	FlameCrackle = id(4772620521), -- Steam Hiss (pitched ~0.35, quiet) · a burning patch, looped
	MinigunSpin = id(4227579935), -- Fluorescent Light Hum (loop), pitched up · STAND-IN: the minigun's motor winding up (TODO a real spin-up)
	AmmoBox = id(9113577601), -- Box Of Bullets 8 (ProSoundEffects) · picking up a box of rounds, 1.2 s
	-- The police's Tesla gun (client Career/Energy). STAND-INS, the game has no electric sound yet
	-- (TODO a real arc crack and a coil whine): a branch cracking, pitched up, is the bolt; the
	-- fluorescent hum, pitched up and rising, is the coil charging and the hum of being held.
	TeslaCrack = id(9119231607), -- Small Branch Break Cracks Snaps 1, 0.9 s (pitched 1.5 to 2.2)
	TeslaHum = id(4227579935), -- Fluorescent Light Hum (loop), pitched 1.6 to 3.4

	-- Objectives / interaction
	Generator = id(136132917853307), -- Generator start up (pull-cord attempt)
	Gate = id(9125434606), -- Chain-link fence impacts, metal rattle (chain cut)
	Fuse = id(9114543680), -- Fuse Box Switch Clicks (ProSoundEffects)
	Siren = id(9112871822), -- Siren Composite 1 (ProSoundEffects) · rescue van
	Van = id(9112945231), -- 1964 Cadillac 2 (ProSoundEffects) · driving off on escape
	Crank = id(9118047781), -- Ratchet Wrench Gear Winding 3 · winding the flashlight
	Click = id(9119717523), -- Switch Click On Or Off Toggle Button 2 · flashlight switch
	Coin = "", -- removed (user: no arcade coin chime); empty = silently skipped
	PhoneRing = id(9117304268), -- Phone Ring 1920s Hand Crank Rattly Buzz 1 (ProSoundEffects)
	Locker = id(9126003568), -- Steel Lockers Opens Closes Bigger Slam (ProSoundEffects)

	-- Monster
	MonsterStep = id(140594308250996), -- Stone Footstep 5 (SFX) · each foot plant, pitched down
	MonsterBreath = id(9113586144), -- Breath Exhale 17 (ProSoundEffects) · him, close; play it pitched down
	MonsterGrowl = id(9114628818), -- Goliath Vocal Deep Growling Voice 22 (ProSoundEffects) · him, waking

	-- Searching, keys, locks (server/Search)
	Rummage = id(9120189346), -- Tool Box Rummage Searching Through 3 (ProSoundEffects)
	Pickup = id(9113837941), -- Cloth Rustle 5 (ProSoundEffects) · picking something up, diegetic
	KeyJingle = id(9116176803), -- Keys Jingle 1 (ProSoundEffects)
	SnackWrapper = id(9117409728), -- Plastic Bag Handling Crunchy Cellophane 7 (ProSoundEffects) · a candy bar opened
	SnackEat = id(9113138343), -- Apple Chew 1 (ProSoundEffects) · ...and eaten
	LockRattle = id(9114138854), -- Door Knob Panicky Handling 10 (ProSoundEffects) · it's locked
	Unlock = id(9116324156), -- Lock Unlock Door 10 (ProSoundEffects)
	CutsceneBoom = id(9125484367), -- Deep Hits Big Reverberant Booms Rumbling (ProSoundEffects)

	-- Random one-shots (World ambience scheduler)
	Thunder = id(236328669), -- ThunderFarDist4 · after a lightning flash (client Atmosphere)
	Owl = id(9117181540), -- Owl Hooting Reverberant Several 1 (ProSoundEffects)
	Drip = id(9126190654), -- Water Drips Into Filled Bowl, cave (ProSoundEffects)
	Bang = id(109093251834527), -- Distant metal banging
	PropBump = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects) · kicked clutter, played soft + high
	DoorCreak = id(9120839010), -- Wood Door Creak Squeak 2 (ProSoundEffects)
	-- Something stepping through the brush (the cave creeps' cues: Server.Nights.Career.Creeps).
	LeafStep = id(9114518233), -- Foliage Movement 1 (ProSoundEffects) · a step through the brush
	TwigSnap = id(9119232904), -- Small Branch Break Cracks Snaps 8 (ProSoundEffects)

	-- Something in the brush (server/Minions `warn` cues, from the creature's own body): heard
	-- before it's close enough to see you. All ProSoundEffects foley, short one-shots.
	StalkRustle1 = id(9114518260), -- Foliage Movement 2 (Light Rustle, Small Branch), 2.5 s · far off
	StalkRustle2 = id(9114518389), -- Foliage Movement 3 (Light Rustle, Small Branch), 1.9 s
	StalkRustle3 = id(9114518386), -- Foliage Movement 4 (Light Rustle, Small Branch), 1.5 s
	StalkRustle4 = id(9114518395), -- Foliage Movement 5 (Light Rustle, Small Branch), 2.1 s
	StalkStep1 = id(9120062559), -- Tip Toe Of Object Onto Grass 1 (slow footsteps / light brush), 1.0 s · nearer
	StalkStep2 = id(9120062717), -- Tip Toe Of Object Onto Grass 3, 2.4 s
	StalkStep3 = id(9120062862), -- Tip Toe Of Object Onto Grass 7, 2.3 s
	StalkStep4 = id(9120062994), -- Tip Toe Of Object Onto Grass 9, 2.1 s
	StalkBrush1 = id(9114576368), -- Giant Leaves 4 (Crunchy Rustle and Movement of Foliage), 1.7 s · close
	StalkBrush2 = id(9114576364), -- Giant Leaves 5 (Crunchy Rustle and Movement of Foliage), 1.5 s
	StalkBrush3 = id(9114576507), -- Giant Leaves 8 (Crunchy Rustle and Movement of Foliage), 2.2 s
	StalkCrack1 = id(9119231607), -- Small Branch Break Cracks Snaps 1, 0.9 s · a branch underfoot
	StalkCrack2 = id(9119231816), -- Small Branch Break Cracks Snaps 2, 1.0 s
	StalkCrack3 = id(9113581974), -- Branch Snap Wood Stick Crack Various Sizes 3, 0.7 s
	StalkCrack4 = id(9113582136), -- Branch Snap Wood Stick Crack Various Sizes 4, 1.1 s
	StalkCrash1 = id(9114518077), -- Foliage Movement 1 (Bursting Through Thick Hedge, Branches Snapping), 1.7 s · running
	StalkCrash2 = id(9114518070), -- Foliage Movement 2 (Bursting Through Thick Hedge...), 2.0 s
	StalkCrash3 = id(9120258724), -- Tree Branches Breaking Snapping Cracking 1, 0.9 s

	-- The creatures' sounds. These were the horror game's Night 1 sounds (Shared.Nights.Night1), which
	-- moved to its own repository on 2026-12-13; the names keep their N1 prefix because the engine
	-- (Minions, Bystanders) and Career's creatures (Server.Nights.Career.Creatures, Creeps, Bigfoot,
	-- SpellBook) play them by these names. The ids and names are unchanged.
	N1DoorBang = id(1837829565), -- HIT-Door Slam 02 (APM) · a door thrown open
	N1RatHit = id(9113525391), -- Body Impact 1 (ProSoundEffects) · the bat connects
	N1RatSkitter = id(9126280858), -- Wood Skitter Scraping Dried Palm Frond (ProSoundEffects) · claws, before a pack comes out
	-- The hall thing (Career's creeper).
	N1CreepHiss = id(9113989919), -- Creature Vocal Spider Hiss Exhale 1 (ProSoundEffects) · the hall thing sees you / is lit
	N1CreepSlash = id(9113453649), -- Blade Scrape Slide Metal Bar Against Knife 5 (ProSoundEffects) · its blade fingers
	N1CreepHit = id(9116484222), -- Meat Chop Big Meaty Impacts 5 (ProSoundEffects) · the bat connects
	N1CreepDie = id(9113987655), -- Creature Vocal Huge Groan Spider Screech 1 (ProSoundEffects)
	-- The woods thing (Career's grinner).
	N1GrinShriek = id(9125474863), -- Creature Screech Pterodactyl Vocals Screams (ProSoundEffects) · the woods thing spots you
	N1GrinBite = id(9125475729), -- Creature Vocal Spider Growl Belch Hiss Snarl (ProSoundEffects) · it strikes
	N1GrinHit = id(9113542363), -- Bone Cracks 10 (ProSoundEffects) · the bat connects
	N1GrinDie = id(9113988323), -- Creature Vocal Pterodactyl Death Shriek 5 (ProSoundEffects)
	-- The cave creeps (Server.Nights.Career.Creeps).
	N1CaveAlert = id(9113987788), -- Creature Vocal Huge Groan Spider Screech 2 (ProSoundEffects) · it's onto you
	N1CaveBite = id(9113538757), -- Bone Cracks 4 (ProSoundEffects) · its claws find you
	N1CaveHit = id(9113542694), -- Bone Cracks 16 (ProSoundEffects) · the bat lands
	N1CaveDie = id(9125652949), -- Male Scream Short Yelling Bursts Death Cries (ProSoundEffects)
	-- The big one in the woods (Server.Nights.Career.Bigfoot and Creatures).
	N1BigfootRoar = id(9120047949), -- Tiger Roars 6 (ProSoundEffects) · it has seen you / it calls them
	N1BigfootRear = id(9114630281), -- Goliath Vocal Deep Growling Voice 46 · a light in its eyes
	N1BigfootCharge = id(9116302511), -- Lion Roar Short Blast Attack Angry Sharp 4 · it comes
	N1BigfootHuff = id(9112863325), -- Rumble Breath Growl 2 (ProSoundEffects) · winded / turning
	N1BigfootMaul = id(9125629454), -- Lion Roar Short Attack Lunge Jumping Fightin · its blow
	N1BigfootHurt = id(9120038597), -- Tiger Growls 2 (ProSoundEffects) · a bat hit
	N1BigfootDie = id(9125628981), -- Lion Roar Painful Bellows Cries Whines Gargl · down for good
	N1BigfootThud = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects) · it hits something / someone
	N1TreeCrack = id(9126239755), -- Wood Crack Thick Splintering Bursts Creaking (ProSoundEffects) · a charge into a tree
}

-- Night configs (Shared.Nights.<id>) add their own sounds as `Sounds = { Name = "rbxassetid://..." }`.
local nights = script.Parent:FindFirstChild("Nights")
if nights then
	for _, mod in nights:GetChildren() do
		if mod:IsA("ModuleScript") then
			local ok, data = pcall(require, mod)
			if ok and typeof(data) == "table" and typeof(data.Sounds) == "table" then
				for name, sid in data.Sounds do
					Sounds[name] = sid
				end
			end
		end
	end
end

return Sounds
