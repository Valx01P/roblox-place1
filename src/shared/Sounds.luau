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
	-- Night 1's rain (client Rain), once someone is inside the school.
	RainLeaves = id(9112854438), -- Rain On Leaves 1 (ProSoundEffects) · outdoors
	RainRoof = id(9112853653), -- Rain Hitting Roof 2 (ProSoundEffects) · indoors, muffled
	RainSplatter = id(9112857764), -- Rain Splatty Asphalt And Wood Roof 2 · under the roof holes

	-- Music: only the final Escape run (client Music). None at rest, none when he spots you.
	ChaseMusic = id(80586845389169), -- Horror Chase (DistrokidOfficial) · starts at its 24 s build
	ChaseHit = id(9041752524), -- Eyes Scream Horror Hit (APMOfficial) · (unused: no spotted sting)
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
	-- Lobby omens (client LobbyOmens): something out past the tents.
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
