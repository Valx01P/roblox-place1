-- ModuleScript → ReplicatedStorage.Shared.Config
-- Every tunable number in the game lives here so balancing never means hunting through logic.

-- (Plain numbers that require nothing: the economy's prices, laid over the game's own at the foot.)
local Economy = require(script.Parent.Economy)
-- (The endgame perks, 2026-12-18: what a player's levels make of a magazine, a count of rounds and
-- the seconds between two shots. It requires nothing.)
local Perks = require(script.Parent.CareerPerks)

local Config = {}

Config.GameName = "Lights Out" -- working title (the Roblox listing carries the real name)
-- Everyone plays as this body (ServerStorage.CreatorStore.Characters.<name>, server/PlayerBody);
-- nil = players keep their own avatars.
Config.PlayerBody = "Player"
-- (The monster, the teacher on every night, has no name: nothing before it shows up says there's anything out there.)

-- Lobby / round flow -------------------------------------------------------
Config.MinPlayersToStart = 1
Config.LobbyCountdown = 10 -- seconds once everyone in the lobby is ready
Config.AutoStartAfter = 45 -- seconds after the first player readies, start even if others aren't ready
Config.IntroTime = 6 -- (fallback only: a night's intro runs Config.introTime(night), below)
-- The black-screen story intro before players gain control (client UI/Scares shows it, server
-- Round waits it out): the night's Story lines one by one, each up long enough to read (it grows
-- with the line's length), then its name, blurb and controls: the card that teaches the game,
-- so it stays up longer than any story line.
Config.IntroLine = { base = 0.63, perChar = 0.027, min = 1.55, max = 2.8 } -- (30% quicker than it was)
Config.IntroNameTime = 7.5
Config.IntroLastHold = 2.5 -- extra seconds the last story line stays up before the night's card
-- The results card + its "next night / back to camp" vote (which ends sooner once it's decided).
Config.ResultsTime = 20
Config.MaxRoundTime = 20 * 60

-- The engine runs "nights": each is its own map (see docs/NIGHTS.md). This game has one, "Career"
-- (shown as Night Shift): night heists from a base camp (docs/CAREER.md). It extends its entry from
-- Shared.Nights.Career. The horror game's Night 1 (Willow Creek Elementary) was first in this list
-- until 2026-12-13, when it moved to its own repository; Career was shown as Night 2 beside it.
-- Optional per-night fields: Place, Story = {lines}, StartBattery, WindEnabled, Controls,
-- OpensWithCutscene (the intro card stays black until the night's opening cutscene takes over,
-- so nobody glimpses the start first; that cutscene's first shot must be black or fadeIn).
Config.Nights = { "Career" }
Config.DefaultNight = "Career"

-- Career mode (docs/CAREER.md): heists from a base camp, the haul sold for coins.
Config.Career = {
	HeistMinutes = 16, -- real minutes from 11 PM to 7 AM on a heist
	StartClock = 23 * 60, -- a heist starts at 11 PM (game minutes since midnight)
	EndClock = 7 * 60, -- and the truck leaves at 7 AM
	DawnNotice = 6 * 60 + 45, -- "quarter to seven"
	DepartDelay = 8, -- seconds from picking a job to the truck pulling out
	-- (The loot bag's slots: Shared.Nights.Career.bagSize, one formula everywhere; the kit takes none.)
}

-- Parties + modes (the lobby's trucks; "tents" in the code: server/Tents) ----------------------
-- Friends get into a truck (up to MaxPartySize); the first one in is its host and picks the night
-- and the mode. A mode's fields are merged over the night's Difficulty for that round
-- (Config.roundDifficulty): Lives = times each survivor can be caught before they're out and
-- spectating.
-- 2026-12-15, the owner: "max players in a single game would be 4 of course". A heist crew was
-- five before that (the 2026-12-11 brief's "alone or with up to 4 friends"): put 5 back in both
-- lines to restore it. The trucks keep their five places to stand, so nothing else has to change.
Config.MaxPartySize = 4 -- the most any night takes: a truck's ceiling, the party server's
Config.NightPartySize = { Career = 4 } -- a heist crew: you and up to 3 friends; any other night 4
function Config.partySize(night: string?): number
	return (night and Config.NightPartySize[night]) or 4
end
Config.TentCountdown = 5 -- seconds from the host's START to leaving
-- Caught with a life left, you stay down, looking at your own body, till you choose to get back
-- up (Space / the button: client Spectate → the "GetUp" request), no sooner than RespawnMin
-- after you fell. Nothing gets you up but you: RespawnDelay 0 (the owner, 2026-12-13: "it doesnt
-- force you to respawn if you have more lives or are alone with no friends to revive you, you can
-- just sit and watch"). A number there is the seconds till you're up on your own (30 for a few
-- hours that day; 7 and no choice before). What ends a night with someone lying there is its own
-- clock, and Career's morning stands everyone up at base (Round.revive).
Config.RespawnMin = 3
Config.RespawnDelay = 0
-- MonsterStunMult scales how long a gun stun holds the teacher (Config.Monster.Stun.Time).
Config.Modes = {
	Easy = { Lives = 3, MonsterStunMult = 1.25 },
	Medium = { Lives = 2, MonsterStunMult = 1 },
	Hard = { Lives = 1, MonsterStunMult = 0.75 },
}
Config.ModeOrder = { "Easy", "Medium", "Hard" }
Config.DefaultMode = "Easy" -- (a truck's mode until its host picks another)

Config.Difficulty = {
	Career = {
		Name = "Night Shift", -- (the career mode: Shared.Nights.Career fills in the rest)
		Title = "Coming soon",
		Locked = true,
		Color = Color3.fromRGB(214, 190, 140),
		Blurb = "Night work.",
		MonsterActivateDelay = 60,
		MonsterPatrolSpeed = 9,
		MonsterChaseSpeed = 18,
		MonsterEnragedBonus = 2,
		MonsterSightRange = 80,
		MonsterHearingMult = 1,
		MonsterLoseTime = 6,
		MonsterRoamsOutside = true,
		BatteryDrainPerSec = 1.2,
		StaminaSeconds = 6,
		CoinMult = 1,
	},
	Night4 = {
		Name = "Camp Sundown", -- (retired 2026-12-11, code in backup/; kept so old saves and ids resolve)
		Title = "Coming soon",
		Locked = true,
		Color = Color3.fromRGB(236, 170, 60),
		Blurb = "Lights out, campers.",
		FusesNeeded = 3,
		GeneratorPulls = 3,
		RescueTime = 120,
		EscapeTime = 60,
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
	},
}

-- Player movement ------------------------------------------------------------
Config.WalkSpeed = 12
Config.RunSpeed = 20
Config.CrouchSpeed = 6.5
Config.WindingSpeed = 5
Config.StaminaRegenDelay = 1.2 -- seconds after sprinting stops before stamina refills
Config.StaminaRegenRate = 0.6 -- fraction of drain speed

-- The dodge roll (2026-12-16, the owner: "okay one other feature that would be cool, is if a
-- player, when they press space to jump, and then they press space again, they go into a dodge
-- roll animation, and they cant be hit in this state and they quickly move forward in whatever
-- direction they were going to complete the dodge"). In the air from a jump, a second press of
-- jump (Space, a pad's A, a phone's jump button) is a roll: a burst along the way you were going
-- (the way you face, standing still), a tucked forward turn everyone sees, and for as long as it
-- lasts nothing lands on you. The client asks ("Dodge") and moves its own body (client/Dodge);
-- the server says yes or no, opens the window and keeps the cooldown (server/Dodge: who may, what
-- a window refuses, `night career dodge`); client/Avatar turns the body. No stamina is spent.
-- `false`: none of it. A second press of jump in the air does nothing, as before: no key is
-- bound, no request is answered, no window ever opens, so every hit lands exactly as it did, and
-- `night career dodge` says it's off.
Config.DodgeRoll = true
-- The roll's key (2026-12-16, the owner, the same day: "oksy, just make the roll mechanic be if
-- you press the tab icon, not if you jump while already in the air, that way you can roll
-- without doing that", then "tab key i mean"). `false` (now): Tab rolls (Dodge.Key), from the
-- ground or in the air, with no jump before it, and from a crouch you're up and over; a phone
-- has a Roll button; a pad has no button to spare and keeps A pressed again in the air. A second
-- press of Space in the air is nothing again. Tab was the key that frees the mouse pointer
-- (client/Controls): that's the key over it now (Dodge.CursorKey).
-- `true`: the roll is the second press of jump in the air (Space, a pad's A, a phone's jump
-- button) and Tab frees the pointer, as it was.
Config.DodgeOnJump = false
-- Rolls chain (2026-12-16, the owner: "also make it so you can spam the dodge rolls, no delay").
-- `true`: nothing to wait for between rolls. The next may start the moment one ends, and a press
-- made while you roll is kept and starts the next as that one ends, so the key pressed over and
-- over is roll after roll with no step between. (Nothing lands on you in a roll, so rolling
-- without a stop is being untouchable for as long: the owner's call.) `false`: Dodge.Cooldown
-- from a roll's end before the next, and a press made during a roll is dropped, as it was.
Config.DodgeSpam = true
-- ...and its numbers, all of them:
Config.Dodge = {
	Time = 0.5, -- seconds a roll lasts: the burst, the turn, and the window nothing lands in
	Speed = 36, -- studs/s along the ground at its fastest (a run is 20)...
	Ease = 0.45, -- ...held for the first of it, then down to a walk's pace over this last share of Time
	Cooldown = 1, -- seconds from a roll's end before the next may start (the server's to say; DodgeSpam: none)
	ChainSlack = 0.2, -- DodgeSpam: seconds before a roll's end the server already takes the ask for the next (the network's jitter)
	Whoosh = 0.16, -- how loud its whoosh is (Sounds.Swing; the bat's is 0.3)...
	WhooshPitch = 0.8, -- ...and its pitch
	Keep = 0.25, -- seconds a second press that came before your feet had left the ground still counts
	Confirm = 0.35, -- seconds your own roll goes on without the server's yes before it stops
	Tap = 0.2, -- seconds since a phone's jump button last asked: a new press of it (the scooter's rule)
	Key = Enum.KeyCode.Tab, -- the roll's key (DodgeOnJump off)
	CursorKey = Enum.KeyCode.Backquote, -- ...and the key that frees the mouse pointer then (it was Tab)
	Duck = 0.85, -- your own view in first person: how deep the body squats and the eye ducks with it (this: about a stud; 0: not at all). No turn
}

-- Where the others are, and a map --------------------------------------------
-- 2026-12-16, the owner: "in brawl mode we should have some indicator where the other players
-- are, same with regular mode, so if a teammate dies we know where to go to pick them up, maybe
-- you can add a mini map or map as well by pressing m that also shows where other players are at
-- too and a mini map hud, some ideas", and the same day: "also make it so you can go to the truck
-- and see a marker for that". Four parts, a switch each; with all four `false` the game is
-- exactly as it was.
--
-- The others' marks (client Career/Crew): in the career mode everyone else in your session has
-- a mark on screen: a small one over their head while they're in view and an arrow at the
-- screen's edge, with how far, while they aren't. The crew's are pale blue; one who's down and
-- can be patched up is a red cross that pulses, with how long they have; one who's dead or out
-- of hearts a grey ×. In a town brawl the others are rivals, and red.
-- `false`: no marks, as it was.
Config.PlayerMarks = true
-- The truck's mark (client Career/Crew): on a job the crew's truck has a mark of the same kind,
-- warm: a small one over it while it's in view and an arrow at the screen's edge, TRUCK and how
-- far, while it isn't. Not at base camp, where the truck is beside you, and not in a town brawl,
-- which has nothing to load. It takes the place of the faint dot the truck had (client
-- UI/Markers, the job's "where to go" marker).
-- `false`: no such mark, and the truck has its faint dot again, as it was.
Config.TruckMark = true
-- The minimap (client Career/Map): a small map in the screen's top left corner, north at the
-- top: the town's roads and the buildings' outlines, you (an arrow, the way you look), the
-- others and the truck. A click or a tap on it opens the big one. Nothing of what a job is
-- about finding out is on it: no loot, nobody who lives, guards, patrols or hunts there.
-- `false`: no minimap, the corner as it was.
Config.MiniMap = true
-- Where the minimap stands (2026-12-17, the owner: "move the minimap to the bottom right, move
-- the p and n buttons to be to the left of it or somethin"). true: on a keyboard-and-mouse
-- screen it's in the screen's bottom right corner, the MUSIC (N) and MENU (P) chips to its left
-- (level with its top where a full hotbar leaves no room on its foot), over the speedometer or
-- a pack's gauge while one shows, and the bag's column on that edge ends above it: client UI/Corner has who
-- stands where. The list of keys takes the top left corner (under a brawl's board). A touch
-- screen keeps it top left: its own buttons have that corner.
-- `false`: top left again, under Roblox's own buttons (under or beside a brawl's board), the
-- keys under it and the chips in the bottom right corner, exactly as it was.
Config.MiniMapCorner = true
-- The big map (client Career/Map): M (a pad's View button, a tap on the minimap; a MAP chip in
-- its corner on a touch screen when the minimap's off) opens the same map large, in the middle
-- of the screen, with the roads' names; the same again shuts it. You go on moving under it.
-- M was the police music's key (client Career/Heat): that's N while this is on.
-- `false`: no big map and no key for it, and M is the police music's again.
Config.BigMap = true

-- The hotbar's pages (client UI/Hotbar), 2026-12-17, the owner: "it'd be cool if there was instead
-- of a switch page button, a page forward and back". true: two chips at the bar's end, BACK (Z)
-- and NEXT (Q), each a key and a click: one page back, one page on, round past either end.
-- `false`: the one PAGE chip and Q, forward only, as it was (and Z is nothing's key on foot).
Config.HotbarPageBack = true

-- The controls, on screen ----------------------------------------------------
-- 2026-12-16, the owner: "also ensure all the game controls are shown below the map on the top
-- left, so players know them, so players wont miss the tab to dodge roll, and stuff like that, it
-- shouldn't just be before they start a game with friends in the lobby or whatever, so it
-- shouldnt show where it says night shift either, since it'll just be on the top left of the
-- screen below the mini map".
-- Client UI/KeyList: the controls in small quiet text, two columns, in the screen's top left
-- corner under the minimap, the whole time you play: in the lobby (under its status line), at
-- base camp, on a job and in a town brawl. Its rows follow what you're doing (on foot, driving,
-- on the scooter, in the helicopter) and say a pad's buttons on a pad; a phone has none (its
-- buttons are on the screen). The list is one table, KeyList.KEYS: every new key is added there.
-- `false`: no list in play; the lobby has its own few grey lines of controls again (UI/Lobby)
-- and the intro card says the mode's controls under its name again (UI/Scares), as they were.
Config.ControlsList = true

-- Flashlight -----------------------------------------------------------------
Config.BatteryMax = 100
Config.WindRatePerSec = 10 -- battery % gained per second while holding B (loud: batteries beat it)
Config.LowBatteryFlicker = 15
Config.FlashlightRange = 60
-- Another player's torch as you see it: one shadowed cone plus a short shadowless spill (your
-- own uses a layered rig, see Avatar). Roblox lights don't dim with distance, so a bright
-- narrow cone hits far walls as hard as near ones and blows out pale paint.
Config.FlashlightAngle = 70
Config.FlashlightBrightness = 1.9

-- Noise radii (studs) the monster can hear, before the difficulty multiplier --
Config.Noise = {
	Walk = 14,
	Sprint = 45,
	Wind = 28,
	Slap = 55,
	Locker = 22,
}

-- Monster -----------------------------------------------------------------------
Config.Monster = {
	KillDistance = 4.5,
	CatchSeenHideDistance = 30, -- if it watched you hide within this range it will drag you out
	FieldOfView = 140, -- degrees
	CloseSenseDistance = 7, -- always notices un-hidden players this close
	-- Mid-chase, out of sight, it follows the sound of you running (chaseByEar) only this close
	-- (x MonsterHearingMult): a sprint carries farther than this to anything idle (Noise.Sprint),
	-- but fleeing isn't a beacon. Get this far ahead and round a corner, and you can lose it.
	EarChaseReach = 32,
	FlashlightSightMult = 1.6, -- your flashlight makes you visible from farther away
	CrouchSightMult = 0.6,
	BushRevealDistance = 9,
	VoiceRange = 90,
	VoiceCooldown = { 5, 10 },
	InvestigateLookTime = 4,
	RepathInterval = 0.35,
	-- Shot (server/Gun → Monster's shot): he can't be hurt or killed, but rounds in him add up.
	-- Each hit adds its gun's StunHit (Config.Guns; ×HeadMult on the head); Threshold of it within
	-- Window seconds and he's Stunned (reels back, dazed) for Time × the night's MonsterStunTime
	-- override × the mode's MonsterStunMult. Once he's back up he's immune for Immunity seconds:
	-- hits then only flinch him. A hit that doesn't stun flinches him: his pace drops to FlinchSlow
	-- for FlinchTime (at most once per FlinchGap, FlinchGapImmune while immune), and he comes for
	-- the shooter. A friend in his grip tears free on a hit (once per GripCooldown).
	Stun = {
		Time = 4, -- seconds on a Medium night (Easy 5, Hard 3)
		Threshold = 2, -- two pistol hits...
		Window = 5, -- ...within 5 s
		HeadMult = 1.5,
		Immunity = 16, -- seconds after he's back up
		GripCooldown = 18, -- seconds between grip breaks by a shot
		StaggerDistance = 3.5, -- the blow knocks him back this far...
		StaggerTime = 0.7, -- ...over this long, stumbling backwards
		DazedAwareness = 0.4, -- everyone's awareness meter drops to at most this: he lost track
		FlinchTime = 0.35,
		FlinchSlow = 0.3,
		FlinchGap = 1.2,
		FlinchGapImmune = 2.5,
	},
	-- Shot DOWN (Monster's shot): every round that lands adds its gun's StunHit (×Stun.HeadMult on
	-- the head), stunned or not; Threshold of it within Window seconds and he falls (TeacherRig's
	-- collapse) and lies there Time seconds. He's never killed: he gets up (RiseTime) and goes to
	-- look where the shots came from, and can't be put down again for Immunity seconds after.
	Down = {
		Threshold = 6, -- six pistol hits (four or five in the head; about twenty from the rifle)...
		Window = 30, -- ...within 30 s
		Time = 30,
		RiseTime = 1.6,
		Immunity = 30,
	},
	-- On fire (napalm, any fire: Monster's burn): he can't burn, but he's alight Time seconds after
	-- the last of the flames, at Slow × his pace, and screams with the pain (ScreamLength seconds of
	-- the clip) as he catches light, at most once per ScreamGap. Kept in the flames DownAfter
	-- seconds (within DownWindow; a lick is Config.Flame.TeacherGap of it: three napalm globs on
	-- him) he goes down for DownTime: half a gun's Down. Down.Immunity after.
	Burn = {
		Time = 4,
		Slow = 0.72,
		ScreamLength = 1.4,
		ScreamGap = 6,
		DownAfter = 0.75, -- (three licks: three globs on him within DownWindow)
		DownWindow = 4,
		DownTime = 15,
	},
	-- Pacing (Monster profile `pacing`; Career's teacher has it): a tension/breather rhythm so a search
	-- isn't harassment. When an encounter ends (he lost you, you got off his ground, he was
	-- stunned, you tore free, someone was caught) everyone involved, plus anyone within Group
	-- studs, gets a Breather (seconds, random in the range): his rounds keep to the far side of his
	-- ground, away from them (the FarShare of his points farthest from them, none whose straight
	-- line passes within PassBy of them) and never drift toward them. After it, the chance that a
	-- round drifts toward a survivor ramps from DriftMin to DriftMax over Ramp seconds (from when
	-- he wakes, too, with StartCalm). A drift heads for a point DriftNear studs from them, not onto
	-- them. A quiet noise (radius × hearing < QuietNoise) within RecheckRadius of a spot he finished
	-- checking less than RecheckTime ago is ignored, and a hidden survivor isn't drifted toward.
	-- Hunts, louder noises and sightings work as always: a breather is a lull, not blindness.
	Pacing = {
		Breather = { 40, 70 },
		DriftMin = 0.1,
		DriftMax = 0.45, -- (every profile without pacing always uses this)
		Ramp = 100,
		Group = 45,
		FarShare = 0.4,
		PassBy = 24,
		DriftNear = { 14, 55 },
		RecheckRadius = 26,
		RecheckTime = 30,
		QuietNoise = 30,
		StartCalm = true,
	},
}

-- Last-chance escapes when a monster catches you (night profiles with grabEscape; server/Struggle).
Config.Struggle = {
	MashPresses = 10, -- grabbed in the open: mash Space (tap / gamepad A) this many times...
	MashTime = 2.8, -- ...within this many seconds and you tear free (a full bar always does)
	LockerButtons = 4, -- dragged out of a hiding place: click each button as it pops up
	LockerWindow = 0.9, -- seconds to hit each one (the first gets LockerFirst: you're still reeling)
	LockerFirst = 1.4,
	StunTime = 3.6, -- how long the monster reels after you break free (a real head start)
	Grace = 6, -- seconds before anything can grab you again
	Cooldown = 30, -- caught again this soon after getting away: no struggle, it just kills
}

-- The teacher, on every night (each night adds its own: server TeacherRig.lines). Low, slow and
-- menacing (the voice is pitched down: TeacherRig.attributes VoicePitch / VoiceDeep / VoiceGrit).
-- Never a giggle.
Config.MonsterLines = {
	Patrol = {
		"You can't hide forever.",
		"I can hear you.",
		"You think you're safe?",
		"I'm so happy you came.",
		"I can smell your fear.",
		"I know every hiding place.",
		"It's so quiet without you screaming.",
		"I can hear your heart.",
		"Come out, come out.",
		"Don't make me look for you.",
	},
	Investigate = {
		"I can hear you.",
		"Was that you?",
		"I know you're in here.",
		"Breathe louder. I dare you.",
		"Closer... closer...",
	},
	Chase = {
		"THERE YOU ARE.",
		"RUN. IT'S BETTER WHEN YOU RUN.",
		"YOU CAN'T OUTRUN ME.",
		"I SEE YOU.",
		"NOWHERE TO GO.",
		"YOU'RE MINE.",
	},
	Lost = {
		"You can't hide forever.",
		"You think you're safe?",
		"I'll wait. I have all night.",
		"Hide. It won't save you.",
		"I'll find you. I always do.",
	},
	Kill = {
		"YOUR ORGANS ARE MINE.",
		"NOW YOU WON'T EVER ESCAPE.",
		"NO ONE CAN HEAR YOU SCREAM.",
		"SHHH. IT'S OVER.",
		"YOU'RE NEVER LEAVING.",
	},
	Called = { -- it heard something loud: the phone, an engine, a job done
		"NOBODY IS COMING FOR YOU.",
		"I HEARD THAT.",
		"THERE YOU ARE.",
	},
	Escaped = { -- someone tore free of its grip (server/Struggle)
		"Run. I'll catch you again.",
		"You can't run forever.",
		"That only makes me hungrier.",
	},
}

-- Economy ------------------------------------------------------------------------
-- The currency is dollars: every amount a player reads goes through Config.money ("$1,250").
-- (Internally it's still "Coins": the leaderstat, Data's save, the attributes.)
function Config.money(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	s = (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
	return (if n < 0 then "-$" else "$") .. s
end

-- A count that isn't money, written the same way: 8400 → "8,400" (rounds in bulk).
function Config.thousands(n: number): string
	return (string.gsub(Config.money(math.abs(n)), "^%$", ""))
end

-- A normal start (2026-12-14, the owner: "ideally when a player starts, they really only have the
-- flashlight and 200 bucks, so they can buy a bat"). A player with no record yet starts with the
-- flashlight and $200, and no bat: the store sells one (Shared.Nights.Career's GEAR; server
-- Data.load marks it CareerLost_Bat, the record's own word for a bat that isn't theirs, so it is
-- saved as not theirs till they buy it). A bat that isn't theirs is off the hotbar everywhere, the
-- lobby too (Config.itemCount). A record that already exists keeps what it has: nobody's bat is
-- taken. `false`: a new player starts with the flashlight, the bat and $60, as before, and a bat
-- lost on a job is still in their hands in the lobby.
Config.BareStart = true
Config.StartingCoins = if Config.BareStart then 200 else 60
-- The three testing switches (2026-12-14, the owner: "add a flag for our testing here, that gives
-- us everything unlocked with infinite ammo, and then a flag that gives us 100k in money, and then
-- a flag that starts the game normally, which is the toggle with the everything unlocked"). They
-- touch only a tester: anyone in Studio, and the game's owner on a live server. Everyone else
-- always plays the game as it is.
--   TestUnlock = true, TestCoins = 100000   testing: everything in hand, endless rounds, $100,000
--   TestUnlock = false, TestCoins = 0       the game as it is, for a tester too (as it stands)
--   TestUnlock = false, TestCoins = 100000  a new player's empty kit with money to try the store
-- 2026-12-16, the owner: "now that we're done testing the game, just set it up so i have the
-- default starting player configs, and none of the unlocks so i can start testing the game if
-- it's balanced and fair on my own, so start and set my stuff like a regular player, and of course
-- save whatever i buy and whatnot, i'll be testing this for a bit and i dont want my progress
-- overwritten". So all of them are off, and stay off in what is pushed: the owner is a regular
-- player with a record of their own, in Studio and live. Two things keep that record theirs:
--   * Config.TestNeverSaved, below: a session these switches handed anything to is never written
--     to the data store, so turning one on again can't put test money in a real record.
--   * A test window doesn't need them: `night career econ tester` (Studio's debug hook) makes
--     that one session a tester's, with the kit, the money and the health bar below.
-- "a flag that gives us 100k in money": a tester starts a session with at least this (10000 till
-- 2026-12-14; 100000 till 2026-12-16). 0 = off: the coins are the record's, or
-- Config.StartingCoins. (TestCoinsHook: what `night career econ tester` hands a test window.)
Config.TestCoins = 0
Config.TestCoinsHook = 100000
-- "everything unlocked with infinite ammo": a tester holds every weapon from the start of each
-- session: every gun and perk with full rounds, and all of Career's gear (every tool brought,
-- every pack full), and no gun of theirs runs out of rounds or needs a reload (Config.endless).
-- Server Data.testUnlock. What they hadn't really bought isn't written to their save.
-- `false` is "a flag that starts the game normally": nothing is handed out, and a tester has what
-- their record says, like anyone. (true till 2026-12-16.)
Config.TestUnlock = false
-- 2026-12-16, the owner: "i dont want my progress overwritten". A session that TestUnlock or
-- TestCoins handed anything to is never saved: the record is read (what's really theirs is still
-- in their hands) and never written, so test money and whatever it bought stay out of it. Before,
-- such a session was saved with the test coins in it. `false`: saved, as it was. (Server Data.load.)
Config.TestNeverSaved = true
-- The owner's fresh start, once (2026-12-16: "start and set my stuff like a regular player ...
-- none of the unlocks"). Their record from the testing days holds test money and what it bought.
-- The first time the game's owner joins a session that is saved, a record written before this
-- change (one with no `SavedAt`: every save since writes it) is copied to a key of its own in the
-- data store ("u<id>_before_fresh_start") and they start as a new player: Config.StartingCoins,
-- the flashlight, nothing bought. Their settings and Robux receipts are kept. It can happen once
-- only: the record they then build has `SavedAt` and is never touched again, whatever this says.
-- Nobody else's record is read by it. `false`: the owner keeps their old record. (Server Data.load.)
Config.OwnerFreshStart = true
-- 2026-12-15, the owner: "for the purpose of testing, give me like 100 hp, just give me like 5
-- hearts showing visibly, and then a +95x". Hearts are lives (the HUD's, bottom left): with
-- TestUnlock on, a tester starts each job with this many, where the difficulty's (3, 2 or 1) and
-- the Second chance upgrade's (one more a level) would give fewer (server Career/Upgrades.lives).
-- The HUD draws five and writes the rest as a number (client UI/HUD: HEARTS_SHOWN). 0: a tester's
-- lives are the game's own, like anyone's. Never read with TestUnlock off.
-- (Not what they meant, the same day: "when i said 95 hearts, I THOUGHT THAT WAS THE HP". With
-- Shared.Economy's LIVES_MODE_CAP on, as it is, this is not read either: a tester has the truck's
-- mode's hearts, 3, 2 or 1, and TestHealth below is what they asked for. With that switch off
-- this is a tester's lives again, exactly as above.)
Config.TestLives = 100
-- 2026-12-15, the owner: "i thought the hearts were the hp, as i dont see a healthbar for us, in
-- any case i was referring to give us a hugge healthbar so i dont die instantly". With TestUnlock
-- on, a tester's body in Career has this much health where a body has 100: every fresh body, full
-- (the start of a session, getting back up, each morning at base), and the Health upgrade's 25 a
-- level goes on top of it (server Career/Upgrades.applyHealth). The HUD's health bar shows it
-- (client UI/HUD: HEALTH_BAR). What a bar this size keeps off: a fall, fire and a bite are plain
-- numbers and it swallows twenty times as many; a blast or a beam takes its share of whatever
-- bar there is, so those are as they were; an arrest and a monster's catch aren't health at all.
-- The police's and the guards' rounds were never health either (two put a body down, whatever
-- its bar): on a tester's bar each costs 50 health instead, forty to a bar of 2000 (server
-- Career/Wounds: TEST_BAR_ROUNDS, a switch of its own).
-- A regular player, and everyone in a town brawl, has the body's 100 and the upgrade, as ever.
-- 0 or nil: a tester's health is the game's own, like anyone's. Never read with TestUnlock off.
Config.TestHealth = 2000
-- With TestUnlock off, in Studio: the session starts from an EMPTY record, as a brand-new player's
-- does (the flashlight and Config.StartingCoins, or TestCoins if that's more), and none of it is
-- saved: the tester's real record is neither read nor written. Without this a Studio session of the
-- published place (with API access on) would load the tester's own save, which is nobody's first
-- day; a local file has no data store at all, and is always this. `false`: with TestUnlock off a
-- Studio session loads and saves the tester's own record, as a live server does (to try a
-- purchase coming back next session). Never read on a live server, nor with TestUnlock on.
-- (true till 2026-12-16. Off for the owner's long play, "save whatever i buy": a Studio session of
-- the place on Roblox, with Studio Access to API Services on, reads and writes their record. A
-- local file still has no data store, and says so on the screen: Config.SaveNotice.)
Config.TestFresh = false
-- 2026-12-16, the owner: "ensure what you unlock and whatever persists even once you leave the
-- game ... should be easy to track". A session that isn't being saved says so once, on the
-- screen, as the player arrives: a local Studio file (no data store), a record that couldn't be
-- read, a tester's session (TestNeverSaved). A saved session says nothing; in Studio the Output
-- window has a line either way ("[Data] ..."). `false`: no words on the screen.
Config.SaveNotice = true
-- ...and these Career perks at these levels, unless they own more (2026-12-14, the owner: "since
-- im play testing, give me the car unlocked perk by default": Hotwiring, a parked car starts with
-- no keys). Not written to their save either. {} = none.
-- (Rider, 2026-12-15: riding a moped, Shared.Nights.Career's MOPEDS. What's bought is a tester's by
-- default; with that switch off there's no such perk and this names nothing.)
Config.TestCareerPerks = { Hotwire = 1, Rider = 1 }
-- 2026-12-17, the owner: "since im testing now with no friends, can you make it so i can enter
-- brawl mode still so i can see the weapons and test it out", then "just make it a testing flag
-- or something so in the future it's easy to switch to". A tester who starts the town brawl with
-- nobody else in it has targets to shoot at: three block figures by them that every weapon and
-- turret takes as a rival, that come back when they fall and keep up as the tester moves, and
-- whose falls never end the match (Shared.Nights.Career's BRAWL.Practice has the numbers; server
-- Career/Brawl's practice). A tester as the switches above mean it: anyone in Studio, the game's
-- owner on a live server. It hands out nothing and touches no record, so unlike those it can stay
-- on in what is pushed. `false`: a brawl on your own is the empty town, as it was. (Starting the
-- brawl alone never needed a flag: the board's TOWN BRAWL card asks for nobody else.)
Config.TestBrawlTargets = true
Config.Rewards = {
	Participate = 5, -- (Round: a night that ends in a results card; a Career session has none)
	Escape = 25, -- (Nights.escape)
}

-- The teacher ("Murphy") --------------------------------------------------------------------------
-- 2026-12-15, the owner, getting the game ready to publish for a test with friends: "you can
-- probably just remove murphy entirely from the game, he's rare anyways, and he probably wouldn't
-- pass a check, leave all the other monsters tho". `false`: he is not in the game. A job has no
-- monster of the engine's (server/Monster.spawn is handed a profile with `none`: no body is
-- built, parked or woken), Career/Monsters never rolls for him and calls nothing out in his name,
-- and the lobby keeps no still copy of him for the old jumpscare (server/Map: no
-- ReplicatedStorage.LobbyWatcher). Every other creature, the big one included, is as it was. His
-- model is out of assets/CreatorStore.rbxm as well (Monsters.Teacher; the last file that holds it
-- is in backup/creatorstore/), so `true` needs that model put back first: then he is exactly as
-- he was (Career/Monsters' header: rare, after midnight, passive till hurt).
Config.Teacher = false

-- The store's order -------------------------------------------------------------------------------
-- 2026-12-17, the owner: "another thing a player mentioned to me is in the computer, the price of
-- items should be listed from smallest to greatest, which is a good idea", "for all the gear,
-- weapons, whatever". Each list at the truck's computer (client Career/Session's store) runs
-- from its cheapest row to its dearest: UPGRADES by a row's first level (a perk's gear by its
-- own price), GEAR by its price (a pack's for what comes in packs), WEAPONS as one list of the
-- guns, the gun lights and the rows of rounds (a row of rounds by one box's price, so the rounds
-- and the lights come before the guns), PRANKS by their cheapest pack. Two of a price keep the
-- lists' own order. The place a row has never changes
-- while the computer is on, whatever is bought: a row doesn't move from under a second click.
-- Only what the store shows is ordered: the lists themselves, the hotbar and every save are as
-- they were. `false`: every list in its own order, as it was (upgrades as Shared.Nights.Career
-- lists them, a perk's gear after what it needs, gear and guns as their lists run, the gun
-- lights after the guns and the rounds after those).
Config.StoreByPrice = true

-- Trolls ------------------------------------------------------------------------------------------
-- 2026-12-15, the owner: "also in the game lobby, remove the slap, scare and fart, those are
-- vestigial" (they came with the horror game this one was split from). `false`: the three pranks
-- are out of the game as played. Config.Shop is empty, so nothing built from it exists: no square
-- for them on the hotbar (the lobby's or a job's), no buy card (UI/Confirm), no PRANKS section at
-- the truck's computer (client Career/Session), no hotbar item to hold, nothing for server/Trolls
-- to sell or use. The rows below are kept as Config.Pranks. A save that holds charges keeps them,
-- untouched and unused: server/Data's keptTrolls writes back what it read, as it does for the
-- horror game's Bigfoot. The Robux coin packs (Config.CoinPacks, server/Trolls.processReceipt)
-- are not pranks and are not touched by this. `true`: the pranks exactly as they were.
Config.LobbyPranks = false
-- Three consumable trolls bought with coins. They sit on the hotbar past the divider, owned or
-- not (keys 1-9): pick one, click to use it, and each use spends a charge (a miss doesn't).
-- Picking or using one with no charges left asks to buy a pack (UI/Confirm: no shop window).
-- Charges are saved with your coins (server/Data) in the "Troll_<Id>" player attribute;
-- server/Trolls checks every price, range, cooldown and spam limit. They work in the lobby too,
-- on friends in the same place as you (lobby with lobby, survivors with survivors).
--   Name      the hotbar label (Plural: when it isn't Name .. "S")    Title  its full name
--   Description  the buy confirm's line about it
--   Packs     { Count = charges, Price = coins }: the confirm offers the biggest you can afford
--   Cooldown  seconds between uses    Range     studs to the friend (Slap, Jumpscare)
Config.Shop = {
	{
		Id = "Slap",
		Name = "SLAP",
		Title = "Slap",
		Icon = "🖐️",
		Description = "Slap a friend clean off their feet. It's loud.",
		Hint = "Click: slap the friend ahead",
		Packs = { { Count = 1, Price = 8 }, { Count = 3, Price = 20 } },
		Cooldown = 1.2,
		Range = 9,
		Force = 90, -- horizontal knock
		Lift = 40,
		Ragdoll = 1.8, -- seconds limp
	},
	{
		Id = "Jumpscare",
		Name = "SCARE",
		Title = "Jumpscare",
		Icon = "😱",
		Description = "Flash a screaming face on a friend's screen. Only they see it.",
		Hint = "Click: scare the friend you're facing",
		Packs = { { Count = 1, Price = 12 }, { Count = 3, Price = 30 } },
		Cooldown = 6,
		Range = 22, -- and you need a clear line of sight
		Duration = 1.6,
		VictimGrace = 15, -- the same friend can't be scared again this soon, by anyone
	},
	{
		Id = "Fart",
		Name = "FART",
		Title = "Fart",
		Icon = "💨",
		Description = "A long, loud fart. In the dark, it carries.",
		Hint = "Click: fart. It carries",
		Packs = { { Count = 1, Price = 6 }, { Count = 3, Price = 15 } },
		Cooldown = 5,
		Noise = 400, -- studs heard (minions too); in a round the monster also rushes to the spot
	},
}
Config.Pranks = Config.Shop -- (the rows, whatever the switch says)
if not Config.LobbyPranks then
	Config.Shop = {}
end
Config.TrollMaxCharges = 99 -- per troll (a troll's own MaxCharges, if lower, caps it)

-- A troll's charge cap (its MaxCharges, else Config.TrollMaxCharges).
function Config.trollMax(troll: any): number
	return math.min(Config.TrollMaxCharges, troll.MaxCharges or Config.TrollMaxCharges)
end

-- Can `troll` be used (and does its square show) right now? One with a `Night` only alive in a
-- round of that night; one with `MinPlayers` only with that many alive. `night`: the round's
-- night id (gameState "Mode"), `inRound`: you're alive in it, `alive`: how many are.
function Config.trollAvailable(troll: any, night: string?, inRound: boolean, alive: number): boolean
	if troll.Night and (night ~= troll.Night or not inRound) then
		return false
	end
	return alive >= (troll.MinPlayers or 0)
end

function Config.trollAttr(id: string): string
	return "Troll_" .. id
end

-- "SLAPS" (a troll's Plural, else its Name + "S").
function Config.trollPlural(troll: any): string
	return troll.Plural or (troll.Name .. "S")
end

-- "1 SLAP", "3 SLAPS".
function Config.trollCount(troll: any, n: number): string
	return string.format("%d %s", n, if n == 1 then troll.Name else Config.trollPlural(troll))
end

-- Gear --------------------------------------------------------------------------------------------
-- Bought once with coins and yours for good: "Gear_<Id>" = true, saved with your coins
-- (server/Data). Not yet yours, a gun waits dim past the hotbar's divider with its price, and
-- picking it asks to buy it (UI/Confirm). Owned, it's a regular hotbar item (Config.ItemOrder,
-- right after the bat). The pistol feeds from a pocket of rounds (Config.AmmoAttr, saved too):
-- boxes of them turn up in the nights' containers (server/Search `{ ammo = n }`), and clicking
-- it empty offers to buy more (Config.AmmoPack). server/Gun checks every shot.
--   Damage     minion health per hit (a bat hit is 1); HeadDamage when the ray hits a "Head"
--   StunHit    how much one hit on the teacher counts toward stunning him (Config.Monster.Stun)
--   Noise      studs heard (the teacher and minions): every shot gives you away
--   Force/Lift the knock a friend takes (no harm done, like the bat: they ragdoll)
--   Length     the held model's longest side, studs (server/Gun scales the Creator Store one)
--   Sound      Sounds key of the shot; SoundEnd cuts the clip after its first shot (seconds)
--   Kick       camera kick per shot, degrees (client/Gun)
--   Volume     the shot's loudness (its clip's own level differs)
--   Cooldown   the least seconds between two shots: tap as fast as you like down to it (the server
--              holds you to it, less a little slack: Config.serverGap)
--   Hold       seconds between shots while the button stays down: every gun keeps firing
--              by itself (UI/Hotbar). None: its Cooldown if it's Auto, else Config.holdGap's rule
--   Unlimited  never uses rounds · Auto: full auto (held down, it fires at its Cooldown)
--   Mag        rounds a magazine holds: that many shots, then it's changed (R, or the click on an
--              empty one) from the pocket, Reload seconds with nothing fired. What's in it is
--              the player attr Config.magAttr (Config.magRounds); the pocket's count includes it
--   Description  the buy confirm's line about it
Config.AmmoAttr = "Ammo" -- the pistol's rounds: nil when you have none
Config.MaxAmmo = 40
Config.AmmoBox = 6 -- rounds in each box found
Config.AmmoPack = { Count = 12, Price = 30 } -- the box of rounds an empty pistol offers
-- What a creature leaves when a survivor kills it (Minions' per-kind `drops`): it falls out this
-- many seconds after the body does, at the killer's side of it.
Config.DropDelay = 0.6
Config.Guns = {
	Pistol = {
		Id = "Pistol",
		Name = "PISTOL",
		Title = "9mm Pistol",
		Icon = "🔫",
		Description = "A 9mm sidearm, yours to keep. Comes with 12 rounds. Loud.",
		Hint = "Click: shoot · hold: keeps firing · R: reload · loud: it carries",
		Price = 120,
		Rounds = 12, -- comes loaded with these
		-- (2026-12-13, the owner: "r for reloading your gun ... in the real game, there would be a
		-- reload". A tester's endless pistol never needs one: Config.endless.)
		Mag = 12,
		Reload = 1.4,
		Cooldown = 0.1, -- (as fast as you can tap: 0.15 lost every other click of a fast hand)
		-- (Held down: as a fast hand taps it, nearly eight a second, so nobody has to hammer the
		-- button. 0.24, four a second, till 2026-12-13. The AK's still nine, and never runs dry.)
		Hold = 0.13,
		Range = 150,
		Damage = 2,
		HeadDamage = 4, -- (twice a body shot: a cap or hair on the head counts, server/Gun)
		StunHit = 1, -- two hits stun the teacher
		Noise = 260,
		Force = 42,
		Lift = 22,
		Length = 1.0,
		Sound = "PistolShot",
		SoundEnd = 1.6,
		Volume = 1,
		Kick = 2.4,
	},
	-- (Still "Rifle" inside: saves, the Creator Store model and its icon all go by that.)
	Rifle = {
		Id = "Rifle",
		Name = "AK-47",
		Title = "AK-47",
		Icon = "🎯",
		Description = "Full auto, never runs dry, yours to keep. Everything hears it.",
		Hint = "Hold click: full auto · never runs out · LOUD",
		Price = 400,
		Rounds = 0,
		Unlimited = true,
		Auto = true,
		Cooldown = 0.11,
		Range = 200,
		Damage = 1,
		HeadDamage = 2,
		StunHit = 0.3, -- seven hits (under a second of fire on target)
		Noise = 420,
		Force = 40,
		Lift = 20,
		Length = 3.2,
		Sound = "RifleShot",
		SoundEnd = 0.9,
		Volume = 0.5, -- (nine a second: each one quieter; a third down from 0.75 on request)
		Kick = 1.5,
	},
	-- The flamethrower (server/Flame, client/Flame; 2026-12-13: a stream again, its own item. For a
	-- day this id was the napalm launcher, which is NapalmLauncher below now: server/Data gives
	-- whoever owned "Flamethrower" before the split both). Held down (Auto: a tick every Cooldown)
	-- it sprays a stream of fire from the nozzle down the aim, Range studs at the most and stopped
	-- by the first solid thing. Every creature in it takes Config.Flame.StreamDamage a tick and
	-- catches fire, the teacher is licked (Config.Monster.Burn), people go down as if shot, a car
	-- takes StreamCarDamage a tick, and the floor where it lands is left burning (a fire patch,
	-- Config.Flame). Never runs dry; never hurts a player. Flame: true routes "Use" to
	-- server/Flame (no Lob: the stream, Flame.fire). OwnLight: its pilot flame lights it.
	Flamethrower = {
		Id = "Flamethrower",
		Name = "FLAMER",
		Title = "Flamethrower",
		Icon = "🔥",
		Description = "Hold the trigger and it sprays fire a few strides ahead. Whatever's in it burns, "
			.. "and the ground where it lands, a minute. Never runs dry.",
		Hint = "Hold click: spray fire · short reach · sets things alight",
		Price = 350,
		Rounds = 0,
		Unlimited = true,
		Auto = true,
		Flame = true,
		OwnLight = true,
		Cooldown = 0.1, -- (a tick of the stream: ten a second while it's held)
		Range = 30, -- studs the stream reaches
		StreamCarDamage = 2, -- a tick on a car (Gun.carHit: 20 a second; a few seconds and it goes up)
		Damage = 0, -- (Config.Flame.StreamDamage instead)
		HeadDamage = 0,
		StunHit = 0, -- (fire doesn't stun him: it burns him down, Config.Monster.Burn)
		Noise = 140, -- where you stand (at most every Config.Flame.NoiseGap)
		Force = 0,
		Lift = 0,
		Length = 3.4,
		Sound = "FlameLoop", -- (the stream's roar, looped while it's on)
		SoundEnd = 0,
		Volume = 0.6,
		Kick = 0,
	},
	-- The napalm launcher (2026-12-13: its own item; for a day before it went by "Flamethrower";
	-- server/Flame, client/Flame). Each click (held: every Cooldown) lobs a
	-- glob of burning napalm from the nozzle down the aim at GlobSpeed, falling at GlobGravity: aimed
	-- level it carries ~45 studs and drops, aimed high it comes down far off (~220 studs at 45°),
	-- like a mortar; from the air it falls on what's below. Where it bursts: a fire patch on the
	-- floor under it (Config.Flame), and whatever's within GlobRadius alight (creatures take
	-- GlobDamage first; a car struck GlobCarDamage). Never runs dry; never hurts a player.
	-- Flame: true routes "Use" to server/Flame; Lob: the napalm (Flame.lob). OwnLight: its pilot
	-- flame lights it (no gun light); PilotDrop: how far under the bore that flame sits (a fat barrel).
	-- (No picture yet, so no Config.IconImages entry: the hotbar shows its emoji.)
	NapalmLauncher = {
		Id = "NapalmLauncher",
		Name = "NAPALM",
		Title = "Napalm launcher",
		Icon = "☄️",
		Description = "Lobs burning napalm. Aim high and it comes down far off. Whatever it lands on "
			.. "burns, and the ground with it, a minute. Never runs dry.",
		Hint = "Click: lob napalm · hold: keeps lobbing · aim high to reach far",
		Price = 500,
		Rounds = 0,
		Unlimited = true,
		Auto = true,
		Flame = true,
		Lob = true,
		OwnLight = true,
		PilotDrop = 0.27,
		Cooldown = 0.28, -- (about three and a half a second, held)
		Range = 200, -- (over the shoulder, how far the aim looks for what's under the crosshair)
		GlobSpeed = 110, -- studs/s out of the nozzle (plus yours, flying on 100% oxygen)
		GlobGravity = 55, -- studs/s² (the world's is 196: lobbed, it carries)
		GlobLife = 10, -- s in the air at the most
		GlobRadius = 5, -- studs round the burst that catch (Flame.igniteNear)
		GlobDamage = 1, -- to a creature (and Career's teacher) caught in it, before the burn
		GlobCarDamage = 8, -- (Gun.carHit: a dead engine at once, a few and it goes up)
		Damage = 0, -- (GlobDamage instead)
		HeadDamage = 0,
		StunHit = 0, -- (fire doesn't stun him: it burns him down, Config.Monster.Burn)
		Noise = 120, -- where it bursts (a third of it where it's fired)
		Force = 0,
		Lift = 0,
		Length = 3.1,
		Sound = "FlameLoop", -- (the glob's hiss in the air)
		SoundEnd = 0,
		Volume = 0.6,
		Kick = 1.4,
	},
	-- The minigun (Career only: Only = "Career", Config.gearOnSale / itemInReach). Held down it
	-- winds up for SpinUp seconds (a rising whir, no rounds), then each tick (Cooldown) fires
	-- Pellets rounds, each up to Spread° off the look, at low Damage: the pistol's hits (creatures,
	-- the teacher, people, cars, glass). Its own belt (AmmoAttr, at most Belt rounds; server Gun:
	-- full again at every job's start, Career/Arms). Heavy: Slow × your pace with it in your hands,
	-- FireSlow while it turns (client/Gun → Controls.weight). Heard (Noise) every NoiseGap seconds.
	Minigun = {
		Id = "Minigun",
		Name = "MINIGUN",
		Title = "Minigun",
		Icon = "🔫",
		Description = "Six barrels on a motor. Hold to spin it up, then nothing stands in front of it. "
			.. "Heavy: you walk slow with it. A full belt every job. Heard across town.",
		Hint = "Hold click: spin up, then fire · heavy · LOUD",
		Price = 1800,
		Only = "Career",
		Rounds = 1200,
		Belt = 1200,
		AmmoAttr = "MinigunBelt",
		Auto = true,
		SpinUp = 0.6,
		Pellets = 2,
		Spread = 4.5,
		Cooldown = 0.07,
		Range = 180,
		Damage = 0.4,
		HeadDamage = 0.8,
		StunHit = 0.12,
		Noise = 560,
		NoiseGap = 0.25,
		Force = 16,
		Lift = 8,
		Length = 3.4,
		Slow = 0.72,
		FireSlow = 0.45,
		Sound = "RifleShot",
		SoundEnd = 0.3,
		Volume = 0.32,
		Pitch = 1.2,
		Kick = 0.45,
	},
	-- The fire staff (Career only). A click throws a bolt of fire from its head to the crosshair
	-- (Range, BoltSpeed studs/s; server Career/Arms through Gun.bolt, every client draws it): where
	-- it lands 1-3 fire patches (Config.Flame), creatures and the teacher within BoltRadius take
	-- BoltDamage and catch fire, people there are hit as by a round, a car takes BoltCarDamage.
	-- Every pane on its way breaks. Never hurts a player. OwnLight: its coal glows (no gun light).
	-- (2026-12-13: Range 120 → 3000, BoltSpeed 150 → 240. It flies straight, so the range was all
	-- that stopped it: now it reaches the ground from the oxygen's ceiling at any slant and crosses
	-- the town end to end, 12.5 s in the air at the very most. Career/Arms stops it at the town's
	-- edge, Shared.Nights.Career.fireReach.)
	FireStaff = {
		Id = "FireStaff",
		Name = "FIRE STAFF",
		Title = "Fire staff",
		Icon = "🔥",
		-- (On a job the building a bolt lands on loses a bite: Career/Arms BITE_*, Career/Demolish.)
		Description = "Old wood, black with soot, a coal in its claws. Each strike throws a bolt of fire: "
			.. "the ground burns a minute where it lands, glass in its way breaks, and on a job the house it "
			.. "strikes comes apart a piece at a time.",
		Hint = "Click: a bolt of fire · hold: keeps throwing · sets things alight, tears houses apart",
		Price = 1200,
		Only = "Career",
		Rounds = 0,
		Unlimited = true,
		Bolt = true,
		OwnLight = true,
		Cooldown = 0.15, -- (a click, a bolt: spam it)
		Hold = 0.2, -- (held down: five bolts a second)
		Range = 3000,
		BoltSpeed = 240,
		BoltRadius = 4,
		BoltDamage = 2,
		BoltCarDamage = 10,
		Damage = 0, -- (BoltDamage instead)
		HeadDamage = 0,
		StunHit = 0,
		Noise = 110, -- (where it lands; a third of it where it's thrown)
		Force = 26,
		Lift = 12,
		Length = 4.3,
		Sound = "FlameLoop",
		SoundEnd = 0,
		Volume = 0.6,
		Kick = 1.2,
	},
}
-- 2026-12-15, the owner: "i think the laser rifle has a higher fire rate the the minigun, but i
-- like the laser rifle firerate, so increase the miniguns firerate to higher and more direction,
-- bigger spread", then "i meant the laser minigun should be faster than the laser rifle" and
-- "likewise the regular minigun should be faster than the ak47". (The laser minigun's own row
-- and switch: Shared.Nights.Career's LASER_MINIGUN_FAST.)
-- Held down, a gun fires on the first frame its Cooldown is up (UI/Hotbar), so at 60 frames a
-- second the AK-47's 0.11 s is a round every 7 frames, 8.6 a second, and the minigun's 0.07 was a
-- tick every 5, 12 a second: hardly quicker to the eye and the ear, for all that a tick is two
-- rounds. MINIGUN_FAST: its ticks come every Cooldown here (3 frames at 60: 20 a second, 25 at
-- the most on a faster screen; two rounds each still, so 40 to 50 rounds a second where it was 24
-- to 29), and each round goes up to Spread degrees off the look (4.5 as built: a round up to 6
-- studs off the crosshair at 50, where it was 4). What a round does, the spin-up, the weight and
-- the noise are as they were. And it holds as many seconds of that as it did: a belt of 2,000
-- (1,200) in drums of 500 (AmmoMag: Economy's AMMO gives it that in place of its own 300).
-- false: the row above, untouched.
local MINIGUN_FAST = true
if MINIGUN_FAST then
	local m = Config.Guns.Minigun
	m.Cooldown = 0.04
	m.Spread = 7
	m.Rounds = 2000
	m.Belt = 2000
	m.AmmoMag = 500
end
-- The hotbar's order (and the Career board's WEAPONS, and what Data saves).
Config.Gear = {
	Config.Guns.Pistol,
	Config.Guns.Rifle,
	Config.Guns.Flamethrower,
	Config.Guns.NapalmLauncher,
	Config.Guns.Minigun,
	Config.Guns.FireStaff,
}

-- The fire (server/Flame): the flamethrower's, the napalm launcher's, and every other fire's. A
-- minion caught takes StreamDamage the first time (and every tick it's in the flamethrower's
-- stream, a cone of ConeAngle either side of the aim) and catches fire: it burns BurnTime seconds
-- at BurnDps (refreshed while it's in the flames). The teacher catches fire instead, a lick at most
-- every TeacherGap seconds a burner (Config.Monster.Burn: slowed, then down a while; never killed).
-- Where the stream lands or a glob bursts, a fire PATCH burns PatchLife seconds (dying out over
-- PatchFade), lit like the super flashlight (PatchRange, PatchBrightness); a new one within
-- PatchMerge studs of another just keeps that one going; at most PatchCap at once (the one longest
-- left alone goes out). A patch sets any minion within PatchRadius alight. Nothing here hurts a
-- player. (The fire staff's bolts and the molotovs light patches too, through Flame.patch: PatchCap
-- went 24 → 36 for them.)
-- A POOL of fire is one big patch (Flame.spill's opts.radius: the ground an oxygen fireball leaves
-- burning), its flames standing on a ring of spots round the middle; at most PoolCap of the PatchCap
-- are pools.
Config.Flame = {
	ConeAngle = 14, -- the stream's, degrees either side of the aim (Flame.fire)
	StreamDamage = 0.4,
	BurnTime = 6,
	BurnDps = 0.6,
	TeacherGap = 0.25,
	PatchLife = 60,
	PatchFade = 4,
	PatchRange = 50,
	PatchBrightness = 2,
	PatchMerge = 5,
	PatchCap = 36,
	PatchRadius = 3.5,
	PoolCap = 16, -- (each is about two patches' worth of flames for a client to draw)
	NoiseGap = 0.5, -- (a Noise every this many seconds while it's going, not every tick)
}

function Config.gearAttr(id: string): string
	return "Gear_" .. id
end

-- Perks -------------------------------------------------------------------------------------------
-- Upgrades bought once with coins and yours for good, like the guns: "Gear_<Id>" = true, saved
-- with them (server/Data, the same Gear record). Nothing to hold, so no hotbar square once
-- yours; till then a dim one past the divider with its price, and picking it asks (UI/Confirm,
-- "BuyPerk"; server/Gun.buyPerk checks it).
--   GunLight    a light under the barrel of any gun you hold: F steps it full → low → off
--               (Config.GunLightLow below). It's your flashlight as far as anything out there can
--               tell (FlashlightOn, the same battery).
--   SuperLight  a far brighter bulb: the flashlight (and the gun light) reaches over twice as far,
--               wider, and what freezes in a beam freezes from further off.
Config.Perks = {
	{
		Id = "GunLight",
		Name = "GUN LIGHT",
		Title = "gun light",
		Icon = "🔦",
		Description = "A light under the barrel of any gun you hold. Same battery. F: full, low, off.",
		Price = 90,
	},
	{
		Id = "SuperLight",
		Name = "SUPER LIGHT",
		Title = "super flashlight",
		Icon = "💡",
		Description = "A far brighter bulb: lights over twice as far, and wider. The gun light too.",
		Price = 150,
	},
}
Config.PerkById = {} :: { [string]: any }
for _, perk in Config.Perks do
	Config.PerkById[perk.Id] = perk
end
-- The super flashlight, against the plain one: range, cone angle, brightness.
-- (`Near`: the wide close-in layer's own boost, kept small so pale walls don't blow out.)
Config.SuperLight = { Range = 2, Angle = 1.3, Brightness = 1.9, Near = 1.25 }
-- The gun light's low setting (2026-12-13: the super bulb under an AK washed rooms out). L with a
-- lit gun in hand steps full → low → off (UI/Hotbar: F is the view's with a weapon out); low is the player attribute "GunLightLow"
-- (server/Gun.setLight), kept while the light's off or the gun's put away. Low is the plain bulb,
-- never the super one, at this share of its brightness and reach (client/Avatar, for you and for
-- everyone watching), and the super bulb's extra reach is off with it (Config.lightReach).
Config.GunLightLow = { Brightness = 0.5, Range = 0.75 }
-- 2026-12-14, the owner: "i feel like my flashlight is too bright inside sometimes, does it not
-- have a toggle between high and medium". It didn't: only the gun light stepped. Now F steps
-- whatever light you carry (the flashlight in your hand, the headlamp, the gun light) high →
-- medium → off, and medium is the setting above for all three: the plain bulb at half its
-- brightness and three quarters of its reach, whatever bulb you own. One setting for the three
-- (the same "GunLightLow" attribute, kept under its old name), so a light turned down stays
-- down when you change what's in your hands. A click with the flashlight in hand is still on /
-- off, at the setting it was left at. false: only the gun light steps, as it did.
Config.LightSteps = true

function Config.ownsPerk(player: Instance, id: string): boolean
	return player:GetAttribute(Config.gearAttr(id)) == true
end

-- Is `item` a gun with the gun light under its barrel?
function Config.gunLight(player: Instance, item: string?): boolean
	local gun = item and Config.Guns[item]
	return gun ~= nil and not gun.OwnLight and Config.ownsPerk(player, "GunLight")
end

-- Is the light in their hands (default: whatever they hold) a gun light turned down low?
function Config.gunLightLow(player: Instance, item: string?): boolean
	local held = item or player:GetAttribute("Equipped") or "Flashlight"
	if player:GetAttribute("GunLightLow") ~= true then
		return false
	end
	-- (Config.LightSteps: any light they carry, not the gun light alone)
	return if Config.LightSteps then Config.lightSource(player, held) else Config.gunLight(player, held)
end

-- Does their light shine from Career's headlamp (the Headlamp upgrade: "CareerHeadlamp", set only
-- while a career session runs) with `item` in hand? Anything but the flashlight, or a gun with
-- its gun light: those shine themselves.
function Config.headlamp(player: Instance, item: string?): boolean
	local held = item or player:GetAttribute("Equipped") or "Flashlight"
	return player:GetAttribute("CareerHeadlamp") == true and held ~= "Flashlight" and not Config.gunLight(player, held)
end

-- Can `item` (default: whatever's in their hands) shine? The flashlight, a gun with the gun light,
-- or anything at all under the headlamp, empty hands too (Config.Hands). (The flashlight only while
-- it's on you: on a Career job one left at base, dropped or lost is out of reach, Config.itemInReach,
-- and your hands are empty: server/Items.equip.)
function Config.lightSource(player: Instance, item: string?): boolean
	local held = item or player:GetAttribute("Equipped") or "Flashlight"
	if held == "Flashlight" then
		local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
		if Config.itemInReach(player, "Flashlight", state and state:GetAttribute("Mode")) then
			return true
		end
	end
	return Config.gunLight(player, held) or player:GetAttribute("CareerHeadlamp") == true
end

-- How far their light reaches, against the plain flashlight (the super flashlight's Range).
function Config.lightReach(player: Instance): number
	if Config.gunLightLow(player) then
		return 1 -- (a gun light turned down low: the plain bulb's reach, whatever bulb you own)
	end
	return if Config.ownsPerk(player, "SuperLight") then Config.SuperLight.Range else 1
end

-- Robux → cash (2026-12-15, the owner: "if they dont have the in-game funds, maybe we can give
-- them the option to buy it in robux for a fair amount, bullets, guns, upgrades, and wahtever
-- else"). Wherever an order is refused for lack of cash, the refusal itself offers the smallest
-- pack below that covers what's missing: the lobby's "Not enough cash." card (client UI/Confirm)
-- gets a GET button beside OK, and the truck computer's till (client Career/Session) turns its
-- dimmed ORDER into GET CASH with the pack under "N short". A click on it (a key never opens a
-- Robux prompt) is the request "GetCoins": server/Trolls remembers the order, opens Roblox's own
-- purchase prompt, and when the receipt lands (Trolls.processReceipt: once for a PurchaseId, the
-- id kept in the player's record) the cash is theirs and the order is placed again if it still
-- can be; if not, they simply have the cash.
-- Nothing is on sale, and nothing about Robux shows anywhere, until a pack has a real Developer
-- Product id: only the game's owner can make one (Creator Hub → the experience → Monetization →
-- Developer Products), so every ProductId here is 0 till they paste theirs in. The price in Robux
-- is never written here: it's read from Roblox (MarketplaceService:GetProductInfo, server/Trolls)
-- and published as GameState attributes CoinPack1.., so what a player is shown is what Roblox
-- will charge. `Suggested` is what to set there, and is shown to nobody (Studio's stand-in sale,
-- `night career econ "robux sale"`, borrows it to draw the offer with no product).
-- The packs, smallest first (Config.coinOffer takes the first that covers). Sized for Shared.
-- Economy's ladder (a job pays about $1,500 new, $6,000 mid game, $25,000 geared):
--   $2,500     25 Robux   $100 a Robux   a pistol, the first tools, the second heart, any box of rounds
--   $6,000     49         $122           the axe, the scooter: a mid-game job
--   $15,000    99         $152           the flamethrower, the third heart, a long way up the upgrades
--   $40,000   249         $161           the lance, the napalm launcher, the fire staff, the fourth heart
--   $90,000   499         $180           any one energy gun up to the Tesla gun, the rotor pack, the fifth heart
--   $200,000  999         $200           any one thing in the game (the dearest is $180,000): eight geared jobs
-- A bigger pack is a better rate, twice the smallest's at the top and no more. The whole top of
-- the ladder (the arsenal, both flying packs) is about $950,000: five of the biggest, nobody's
-- pocket change; everything a player can ever own is about $1,400,000.
-- (Till 2026-12-15 this was two packs on the old scale, 100 and 300 coins, with nothing offering them.)
-- `false`: no offer anywhere, whatever the ids say. (A receipt is still honoured while a pack has
-- an id: Roblox may send one from before the switch was turned.)
Config.RobuxOffers = true
Config.CoinPacks = {
	{ ProductId = 0, Coins = 2500, Name = "2,500 Cash", Suggested = 25 },
	{ ProductId = 0, Coins = 6000, Name = "6,000 Cash", Suggested = 49 },
	{ ProductId = 0, Coins = 15000, Name = "15,000 Cash", Suggested = 99 },
	{ ProductId = 0, Coins = 40000, Name = "40,000 Cash", Suggested = 249 },
	{ ProductId = 0, Coins = 90000, Name = "90,000 Cash", Suggested = 499 },
	{ ProductId = 0, Coins = 200000, Name = "200,000 Cash", Suggested = 999 },
}

-- The pack to offer someone `short` dollars short: the smallest on sale that covers it, its price
-- in Robux as Roblox gave it, and its place in Config.CoinPacks. Nil when nothing's on sale (no
-- product id, the price not read yet, RobuxOffers off) or nothing covers it.
function Config.coinOffer(short: number): (any?, number?, number?)
	-- (Config.RobuxBuy, below: each thing has its own Robux button, and no pack of cash is offered.)
	if not Config.RobuxOffers or Config.RobuxBuy or short <= 0 then
		return nil, nil, nil
	end
	local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
	if not state then
		return nil, nil, nil
	end
	for i, pack in Config.CoinPacks do
		local robux = state:GetAttribute("CoinPack" .. i)
		if typeof(robux) == "number" and pack.Coins >= short then
			return pack, robux, i
		end
	end
	return nil, nil, nil
end

-- Robux for the thing itself (2026-12-15, the owner: "there should be a button on the website to buy
-- with either robux or cash, if you press enter and have enough cash it buys it, otherwise gives you
-- the buy with roblox option, but you could also just click a button to buy for the cash or with
-- roblox"). Every thing the store sells has two buttons, side by side, at the truck computer's till
-- (client Career/Session) and on the lobby's buy card (client UI/Confirm): its cash price, and its
-- price in Robux (Shared.Economy's ROBUX: a number a thing).
--   the cash button    buys for cash as it always did; short, "Not enough cash." and nothing more
--   the Robux button   opens Roblox's purchase prompt for that thing (the request "RobuxBuy", kind,
--                      id: server/Trolls.robuxBuy)
--   Enter, E on the card, a gamepad's A   with enough cash, the cash button; without, the Robux one
-- The order is written into the player's saved record as the prompt opens (server/Data's `Orders`:
-- the product's id to the thing and its cash price), so the receipt delivers it whenever it comes,
-- in this session or the next: by the store's own granting code and for no cash (Career/Upgrades.
-- gift). A thing that can't be delivered any more (it's theirs already, maxed, not sold) is paid
-- out as its cash price; a receipt with no order on record as that price's cash (Economy.
-- robuxCash: its floor in Shared.Economy's RobuxPoints).
-- With this on, the pack of cash above is offered nowhere (its code stays; a pack's receipt is
-- still honoured). `false`: the game as it was: one button, and the pack of cash where an order
-- stops for lack of it.
Config.RobuxBuy = true
-- One Developer Product a PRICE, not a thing: every thing whose Robux price is 199 is bought with
-- the 199 product, and the order on record says which thing it was. Six prices, the owner's
-- ("there should only be about 7 different prices", then "let's add a 12 tier, and push
-- everything down a tier, so 3.99 will be the max price for anything", and on 2026-12-16
-- "instead of making the most expensive items in the game cost 399, make them cost 299, and
-- everything goes down a tier"): Shared.Economy's RobuxPoints says which a thing costs. The 399
-- row is kept for Economy.ROBUX_TOP_299 switched off; while it's on nothing costs 399 and that
-- row needs no product. And on 2026-12-17, "max for anything 99 robux" (Economy.ROBUX_TOP_99):
-- four prices now, 12, 24, 49 and 99, so only those four rows need a product; the 199, 299 and
-- 399 rows are kept for that switch turned off.
-- A thing is on Robux sale once the row for its price has a ProductId and Roblox has given that
-- product's price (server/Trolls reads it with GetProductInfo and publishes it as the GameState
-- attribute RobuxPrice_<Robux>): the price a player is shown is Roblox's, never the number here.
-- Only the game's owner can make a product (Creator Hub -> the experience -> Monetization ->
-- Developer Products): one for each row, priced at its `Robux`, its id pasted here. Every id is 0
-- till then. (`night career econ "robux prices"` lists every thing's price in Robux and says which
-- have no row or no product.)
Config.RobuxProducts = {
	{ Robux = 12, ProductId = 0 },
	{ Robux = 24, ProductId = 0 },
	{ Robux = 49, ProductId = 0 },
	{ Robux = 99, ProductId = 0 },
	{ Robux = 199, ProductId = 0 },
	{ Robux = 299, ProductId = 0 },
	{ Robux = 399, ProductId = 0 },
}
-- In Studio only (RunService:IsStudio() on the server), and only for a row with no ProductId: the
-- Robux buttons show at the row's own `Robux`, and a click is a stand-in purchase: no prompt and no
-- Robux, the order going straight through the real receipt code (server/Trolls.processReceipt), so
-- the whole of it can be tried in test mode before any product exists. A live server never does
-- this: there a thing with no product behind it has no Robux button, and the request is refused.
-- `false`: Studio is as a live server is.
Config.RobuxStudioStandIn = true

-- The row of Config.RobuxProducts for a price in Robux, or nil.
function Config.robuxProduct(robux: number): any
	for _, row in Config.RobuxProducts do
		if row.Robux == robux then
			return row
		end
	end
	return nil
end

-- Item pictures: assets/icons/<Id>.png uploaded as Images (ids also in assets/icons/asset_ids.json), keyed by item id
-- ("Ammo" = the box of rounds). The hotbar shows these in place of an item's emoji Icon (one with
-- no picture yet keeps its emoji), and the buy confirm shows them too (no emoji there: an item
-- with no picture just has none). (Text lines keep the emoji.)
Config.IconImages = {
	Ammo = "rbxassetid://94474771060345",
	Bat = "rbxassetid://91923598897844",
	Flamethrower = "rbxassetid://93947027829977",
	GunLight = "rbxassetid://140587860460900",
	SuperLight = "rbxassetid://119918885908014",
	BoathouseKey = "rbxassetid://76214635731645",
	Candle = "rbxassetid://131680603438692",
	Caps = "rbxassetid://91197054675039",
	CarBattery = "rbxassetid://110856097988733",
	-- Career's gear (Shared.Nights.Career.Gear: "Career" .. its id; the axe and grenades are also
	-- their hotbar items' ids).
	CareerAxe = "rbxassetid://130845956818164",
	CareerBlowtorch = "rbxassetid://97831559198267",
	CareerGrenade = "rbxassetid://93544531574570",
	CareerLockpick = "rbxassetid://118669729870482",
	CareerWindowCutter = "rbxassetid://133026273177145",
	CareerZipTie = "rbxassetid://84698724710318",
	CareerMedkit = "rbxassetid://125384672495089",
	CareerArmor = "rbxassetid://136226458489383",
	CareerCrowbar = "rbxassetid://117663159699026", -- (the same crowbar the horror game's Night 1 had)
	CareerSmokeBomb = "rbxassetid://72215701325299",
	-- (the base computer's upgrades: "Career" .. the upgrade's id)
	CareerSpeed = "rbxassetid://137793263059399",
	CareerBag = "rbxassetid://122274500850849",
	CareerStamina = "rbxassetid://98439423160299",
	CareerLives = "rbxassetid://108403917768798",
	CareerQuiet = "rbxassetid://82532582212577",
	CareerHealth = "rbxassetid://90250574033776",
	CareerRegen = "rbxassetid://88571243358266",
	CareerHeadlamp = "rbxassetid://93221583661832",
	CareerHeavy = "rbxassetid://113446491948437",
	CareerHotwire = "rbxassetid://102069940833689",
	CareerJump = "rbxassetid://78157019081697",
	CareerSpotter = "rbxassetid://90339076320745",
	CareerLocksmith = "rbxassetid://78860288459344",
	CareerRider = "rbxassetid://99429165684143",
	CareerDropBoxes = "rbxassetid://93331028810679",
	-- (Career's heavy weapons and the rest of its gear)
	Minigun = "rbxassetid://93263502954275",
	FireStaff = "rbxassetid://80156111687758",
	CareerMolotov = "rbxassetid://137561558150294",
	CareerSpellBook = "rbxassetid://84317626481182",
	CareerNebulaTonic = "rbxassetid://81654785273219",
	-- (keep keys with no picture yet out rather than "": an empty string would blank the square)
	CareerOxygen = "rbxassetid://76568794870845",
	CareerScooter = "rbxassetid://118842395609847",
	CareerHacker = "rbxassetid://79828992690605",
	CareerSkimmer = "rbxassetid://75659505542061",
	ClawHammer = "rbxassetid://88539172089830",
	Crowbar = "rbxassetid://117663159699026",
	Cutters = "rbxassetid://72768278545072",
	Dynamite = "rbxassetid://90206177959506",
	FanBelt = "rbxassetid://71121366370294",
	Fart = "rbxassetid://114456054740126",
	Flashlight = "rbxassetid://133619987559119",
	FuelCan = "rbxassetid://128426987718613",
	Fuse = "rbxassetid://83584019594011",
	FuseWire = "rbxassetid://104846286152326",
	GasCan = "rbxassetid://110098651497329",
	InfirmaryKey = "rbxassetid://88322677693908",
	Jack = "rbxassetid://135212780421982",
	JerryCan = "rbxassetid://94979984113775",
	Jumpscare = "rbxassetid://129819007962897",
	Key_Boiler = "rbxassetid://99909703544161",
	Key_Chapel = "rbxassetid://104442984030754",
	Key_Janitor = "rbxassetid://99149959149442",
	Key_Lift = "rbxassetid://138405640674873",
	Key_Locker = "rbxassetid://128086157787129",
	Key_Magazine = "rbxassetid://128168456301862",
	Key_Principal = "rbxassetid://138938293977096",
	Key_Reliquary = "rbxassetid://111506738193351",
	Key_Tomb = "rbxassetid://132786369196622",
	Key_Vestry = "rbxassetid://87224466068301",
	Ladder = "rbxassetid://97375730726624",
	OfficeKey = "rbxassetid://121229908812714",
	Pistol = "rbxassetid://95874534701863",
	Rifle = "rbxassetid://84009510095734",
	SaltPouch = "rbxassetid://92425257374882",
	SigilStone = "rbxassetid://111296386381448",
	Slap = "rbxassetid://107874461882024",
	SparkPlug = "rbxassetid://134150386601945",
	Tinderbox = "rbxassetid://76564808299847",
	TruckKeys = "rbxassetid://106532725574769",
} :: { [string]: string }
-- (2026-12-18, the endgame perks, Shared.CareerPerks: no new picture was uploaded for them. Four
-- borrow one that's already up and says the same thing; the other two, Quick hands and Hair
-- trigger, have none, so the store shows their name in the picture's place, as it does for any
-- row without one.)
Config.IconImages.CareerVitality = Config.IconImages.CareerHealth
Config.IconImages.CareerPlating = Config.IconImages.CareerArmor
Config.IconImages.CareerPouches = Config.IconImages.Ammo
Config.IconImages.CareerMultishot = Config.IconImages.Minigun

-- Hotbar --------------------------------------------------------------------------
-- Slots 1-2 are always the flashlight and the bat, then the pistol and the rifle while you own
-- them (Gear); carried items fill the slots after them in this order, as many as you carry (no
-- empty squares, no limit). Past a divider: the trolls, any gun not yet yours and any perk not
-- yet yours, the ones to buy dim with a price (UI/Hotbar). `Equipped` (player attribute) names
-- the item in your hands, or Config.Hands (below) with nothing in them.
Config.Items = {
	Flashlight = {
		Icon = "🔦",
		Name = "LIGHT",
		Hint = if Config.LightSteps
			then "Click: light on/off · F: high, medium, off · Hold B: wind it up"
			else "Click / F: light on/off · Hold B: wind it up",
	},
	Bat = { Icon = "🏏", Name = "BAT", Hint = "Click: swing" },
	Cutters = { Icon = "✂️", Name = "CUTTERS", Hint = "Bring them to the chained gate" },
	Fuse = { Icon = "⚡", Name = "FUSE", Hint = "Slot them into the boiler room fuse box" },
	-- Found in bags and boxes on every night: eaten, it patches you up (server/Items, SnackHeal).
	Snack = {
		Icon = "🍫",
		Name = "CANDY BAR",
		Hint = "Click: eat it (heals, and your wind back)",
		Use = true,
		Cooldown = 1.2,
	},
}
Config.SnackHeal = 40 -- health a candy bar gives back (of 100)
Config.ItemOrder = {
	"Flashlight",
	"Bat",
	"Pistol",
	"Rifle",
	"Flamethrower",
	"NapalmLauncher",
	"Minigun",
	"FireStaff",
	"Snack",
	"Cutters",
	"Fuse",
}
-- The guns are hotbar items while owned (Gear = the attribute is "Gear_<Id>", not "Inv_"). Only:
-- a night's own gun (Career's minigun and fire staff), in reach only in a round of that night.
for _, gun in Config.Gear do
	Config.Items[gun.Id] = {
		Icon = gun.Icon,
		Name = gun.Name,
		Hint = gun.Hint,
		Attr = Config.gearAttr(gun.Id),
		Use = true,
		Cooldown = gun.Cooldown,
		Gear = true,
		Only = gun.Only,
	}
end
-- The perks too (owned: `has` works), but never in ItemOrder: nothing to hold, so never equipped.
for _, perk in Config.Perks do
	Config.Items[perk.Id] = {
		Icon = perk.Icon,
		Name = perk.Name,
		Hint = perk.Description,
		Attr = Config.gearAttr(perk.Id),
		Perk = true,
	}
end
-- The trolls (Config.Shop) are hotbar items too; UI/Hotbar puts them past the divider.
for _, troll in Config.Shop do
	Config.Items[troll.Id] = {
		Icon = troll.Icon,
		Name = troll.Name,
		Hint = troll.Hint,
		Attr = Config.trollAttr(troll.Id),
		Use = true,
		Swing = troll.Id == "Slap",
		Cooldown = 0.4, -- a click debounce: each troll's own cooldown is server/Trolls' business
		Troll = true,
	}
	table.insert(Config.ItemOrder, troll.Id)
end
-- Nothing in your hands: what `Equipped` says then. Not an item (no Config.Items entry, no square
-- of its own): the key of the square you're on puts what you hold away (UI/Hotbar), and with
-- nothing left to hold, not even a flashlight, your hands are empty by themselves (server/Items).
-- No light from the hand then: only the headlamp's, if you wear one (Config.lightSource).
Config.Hands = "Hands"
-- With nothing in them the click is a punch (2026-12-13, the owner: "i can knock people out bare
-- handed but it takes 3 hits, instead of the 1 a bat could do, you can break windows bare handed
-- also, monsters and other enemies take little damage from punches though"). Every number of it
-- (server/Items `punch` lands it; UI/Hotbar and client/Avatar throw it):
Config.Punch = {
	Cooldown = 0.3, -- the least seconds between two punches (the bat's 0.2)
	Hold = 0.45, -- ...and between two while the button stays down (the bat's 0.36)
	Range = 5.5, -- studs it reaches (the bat's 7.5)
	Land = 0.1, -- seconds from the click to the blow (the bat's 0.12)
	Swing = 0.3, -- seconds the arm's jab takes (client/Avatar)
	Whoosh = 0.14, -- the swing's whoosh, this loud (the bat's 0.3)
	-- People (server/Bystanders.punch; a friend the same): this many punches on one of them knock
	-- them out as one bat blow would, each within Window seconds of the one before or the count
	-- starts again. The ones before only make them flinch.
	KnockOut = 3,
	Window = 8,
	-- Creatures and the teacher: this share of the bat's damage (of its 1; of the nitrogen's 3)...
	Damage = 0.2,
	Flinch = 0.25, -- ...and of its knock and its stagger, along the ground: a flinch, never a throw
	-- Glass: this many punches are one bat blow on a pane (a house window takes one blow, a
	-- storefront's two).
	Glass = 1,
	Noise = 0.5, -- a punch that lands is this share as loud as the bat's blow (the one that knocks out: all of it)
}
Config.BatCooldown = 0.2 -- (spam it: every click swings)
Config.BatHold = 0.36 -- (held down: the next swing as this one finishes)
Config.BatRange = 7.5
Config.BatForce = 48
Config.BatRagdollTime = 1.6

-- How fast what's in your hands goes ---------------------------------------------------------------
-- A weapon is a gun (anything in Config.Guns, whenever it was added), the bat, your bare hands
-- (Config.Hands: Config.Punch's Cooldown and Hold), or a night's own
-- item that swings (Items .Swing: Career's axe; not a troll). Each can be tapped as fast as you
-- like down to its Cooldown, and held down (the mouse button, R2, the touch Use button) it
-- keeps going by itself every Hold seconds (UI/Hotbar). With no Hold of its own: its Cooldown if
-- it's a full-auto gun (.Auto), else twice its Cooldown and HoldMin at the least. The server holds
-- each to serverGap: its Cooldown less UseSlack (the network bunches clicks up a little), and
-- never under 60% of it.
Config.UseSlack = 0.12
Config.HoldMin = 0.25

-- Does `gun` (a Config.Guns entry) never use rounds in `player`'s hands? Its own Unlimited; or,
-- playtesting (Config.TestUnlock: server Data.testUnlock sets the player's attr TestAmmo), any gun
-- that feeds from the pocket: the pistol. A belt-fed gun (AmmoAttr) keeps to its belt.
-- 2026-12-14, the owner: "give me infinite ammo for each of the new guns", "i also dont want a
-- reload for the guns". ARSENAL_ENDLESS: playtesting, the arsenal's guns (a row with .Arsenal:
-- the Tesla gun, the prism laser, the caster, the lance, the rocket and plasma bomb launchers, the
-- laser minigun and rifle) never run out either, and so have no cell to change: no magazine, no
-- reload, a shot every Cooldown (and Charge). false: they keep to their cells, as they did.
local ARSENAL_ENDLESS = true
function Config.endless(player: Instance, gun: any): boolean
	-- (Career's town brawl, Shared.Nights.Career's PVP: every gun in a fighter's hands, belt-fed or
	-- not. No rounds, no magazine, no reload. The attribute is server Career/Brawl's, Brawl.Attr.)
	if player:GetAttribute("Brawl") == true then
		return true
	end
	if gun.Unlimited == true then
		return true
	elseif player:GetAttribute("TestAmmo") ~= true then
		return false
	end
	-- (Economy.AMMO: every gun uses rounds now, so every gun in a tester's hands is endless, the
	-- owner's "everything unlocked with infinite ammo": the minigun too, which kept to its belt
	-- before. ARSENAL_ENDLESS off still holds the arsenal's guns to their cells.)
	-- (TestEndless: a row that's endless in a tester's hands whatever ARSENAL_ENDLESS says, Career's
	-- orbital strike controller.)
	if gun.TestEndless == true then
		return true
	end
	if Economy.AMMO then
		return gun.Arsenal == nil or ARSENAL_ENDLESS
	end
	return not gun.AmmoAttr or (ARSENAL_ENDLESS and gun.Arsenal ~= nil)
end

-- Is `gun`'s magazine changed by R, or by the click on an empty one, in `player`'s hands? Any gun
-- with a magazine; but not one that has it only by Economy.AMMO (MagNew: the AK-47, the fire guns,
-- the minigun, the staff, the laser minigun) while it never runs out in these hands (a tester's, a
-- fighter's in the town brawl): to them it's the gun it always was, and R stays whatever else's.
function Config.reloadable(player: Instance, gun: any): boolean
	return typeof(gun.Mag) == "number" and not (gun.MagNew == true and Config.endless(player, gun))
end

-- The store's next order of rounds for `gun` (Economy.AMMO: its row's Box and Cap, Economy.arm): how
-- many, and for how much: a box, or what's left under the most it carries for its share of the
-- box's price. Nil, nil when it's full (or nothing's sold for it). One formula for the server
-- (Career/Upgrades.buyAmmo) and the store's row (client Career/Session).
function Config.ammoOffer(player: Instance, gun: any): (number?, number?)
	local box = gun.Box
	if typeof(box) ~= "table" or typeof(gun.Cap) ~= "number" then
		return nil, nil
	end
	local v = player:GetAttribute(gun.AmmoAttr or Config.AmmoAttr)
	local n = math.min(box.Count, Config.carries(player, gun) - (if typeof(v) == "number" then v else 0))
	if n <= 0 then
		return nil, nil
	end
	return n, math.max(1, math.ceil(box.Price * n / box.Count))
end

-- Rounds in bulk (Shared.Economy's BULK_ROUNDS, which needs its AMMO): is it on.
function Config.bulkRounds(): boolean
	return Economy.AMMO == true and Economy.BULK_ROUNDS == true
end

-- The truck's reserve of `gun`'s rounds (Config.bulkRounds): the player attribute that counts it
-- (nil when there's none; server/Gun fills the gun from it, server/Data saves it), and the count.
function Config.reserveAttr(gun: any): string
	return "Reserve_" .. gun.Id
end

function Config.reserve(player: Instance, gun: any): number
	local v = player:GetAttribute(Config.reserveAttr(gun))
	return if typeof(v) == "number" then math.max(0, math.floor(v)) else 0
end

-- The most of `gun`'s rounds the reserve holds (Economy.ReserveBoxes boxes).
function Config.reserveMax(gun: any): number
	local box = gun.Box
	return if typeof(box) == "table" then box.Count * Economy.ReserveBoxes else 0
end

-- Config.bulkRounds: the store's order of rounds for `gun` at the amount `mult` (one of Economy.
-- Bulk's: 1, 10, 100; nil is 1): how many are paid for, how many more come free, and the price
-- (the box's times `mult`). It all goes to the truck's reserve, so a box is always whole. Nil, nil,
-- nil when `mult` is no step, nothing's sold for the gun, or the reserve hasn't the room. One
-- formula for the server (Career/Upgrades.buyAmmo, server/Gun.buyAmmo), the store's row (client
-- Career/Session) and the lobby's card (client UI/Confirm).
function Config.bulkOffer(player: Instance, gun: any, mult: any): (number?, number?, number?)
	local box = gun.Box
	local step = Economy.bulkStep(mult)
	if typeof(box) ~= "table" or not step then
		return nil, nil, nil
	end
	local n = box.Count * step.Mult
	local free = math.floor(n * step.Free)
	if Config.reserve(player, gun) + n + free > Config.reserveMax(gun) then
		return nil, nil, nil
	end
	return n, free, box.Price * step.Mult
end

-- A gun with a magazine (.Mag): the player attr that holds what's in it. Nil till its first shot:
-- it comes full.
function Config.magAttr(gun: any): string
	return "Mag_" .. gun.Id
end

-- What `gun`'s magazine holds in `player`'s hands, and the most of its rounds they carry (its
-- Cap; nil for a row with none): the row's own, and more with the endgame perk for it (Shared.
-- CareerPerks' Ammo, "Deep pockets"). One formula for server/Gun, server/Data and the store.
function Config.magSize(player: Instance, gun: any): number
	return Perks.rounds(player, gun.Mag)
end

function Config.carries(player: Instance, gun: any): number?
	return if typeof(gun.Cap) == "number" then Perks.rounds(player, gun.Cap) else nil
end

-- Rounds in `gun`'s magazine in `player`'s hands: never more than the magazine holds or the pocket
-- has (the pocket's count includes them). Nil for a gun without one, and for one that never runs
-- out in these hands (Config.endless): nothing to change.
function Config.magRounds(player: Instance, gun: any): number?
	if typeof(gun.Mag) ~= "number" or Config.endless(player, gun) then
		return nil
	end
	local pocket = player:GetAttribute(gun.AmmoAttr or Config.AmmoAttr)
	local v = player:GetAttribute(Config.magAttr(gun))
	local size = Config.magSize(player, gun)
	return math.clamp(
		if typeof(v) == "number" then v else size,
		0,
		math.min(size, if typeof(pocket) == "number" then pocket else 0)
	)
end

function Config.isWeapon(item: string?): boolean
	if not item then
		return false
	elseif item == "Bat" or item == Config.Hands or Config.Guns[item] then
		return true
	end
	local info = Config.Items[item]
	return info ~= nil and info.Swing == true and not info.Troll
end

-- The least seconds between two uses of `item` (a tap as fast as you can).
-- `player` (2026-12-18, Shared.CareerPerks' Rate, "Hair trigger"): whose hands it's in. A gun's
-- gap is shorter with that perk; given nobody, and for anything that isn't a gun, the row's own.
function Config.useGap(item: string, player: Instance?): number
	if item == "Bat" then
		return Config.BatCooldown
	elseif item == Config.Hands then
		return Config.Punch.Cooldown
	end
	local gun = Config.Guns[item]
	local info = Config.Items[item]
	local gap = (gun and gun.Cooldown) or (info and info.Cooldown)
	gap = if typeof(gap) == "number" then gap else 0.5
	return if gun and player then Perks.gap(player, gap) else gap
end

-- Seconds between uses while it's held down; nil for anything that isn't a weapon (it doesn't repeat).
function Config.holdGap(item: string, player: Instance?): number?
	if not Config.isWeapon(item) then
		return nil
	end
	local gap = Config.useGap(item, player)
	local gun = Config.Guns[item]
	local info = Config.Items[item]
	local hold = if item == "Bat"
		then Config.BatHold
		elseif item == Config.Hands then Config.Punch.Hold
		else (gun and gun.Hold) or (info and info.Hold)
	if typeof(hold) == "number" then
		return math.max(gap, if gun and player then Perks.gap(player, hold) else hold)
	elseif gun and gun.Auto then
		return gap
	end
	return math.max(gap * 2, if gun and player then Perks.gap(player, Config.HoldMin) else Config.HoldMin)
end

-- What the server holds `item` to (server/Gun, server/Items): a weapon's Cooldown less the slack;
-- anything else its Cooldown as it is.
function Config.serverGap(item: string, player: Instance?): number
	local gap = Config.useGap(item, player)
	if not Config.isWeapon(item) then
		return gap
	end
	return math.max(gap - Config.UseSlack, gap * 0.6)
end

-- Tags used to share map pieces with clients -----------------------------------
Config.Tags = {
	Locker = "HideLocker",
	Bush = "HideBush",
	FlickerLight = "FlickerLight",
	SchoolLight = "SchoolLight",
}

-- Inventory ------------------------------------------------------------------------------
-- How many of `item` a player carries. The two oldest items keep their original attributes; every
-- other carried item lives in a generic "Inv_<Item>" attribute (a number, or true for 1).
local LEGACY_ATTR = { Cutters = "HasCutters", Fuse = "Fuses" }

function Config.itemAttr(item: string): string
	local info = Config.Items[item]
	return LEGACY_ATTR[item] or (info and info.Attr) or ("Inv_" .. item)
end

function Config.itemCount(player: Instance, item: string): number
	if item == "Flashlight" or item == "Bat" then
		-- (Config.BareStart: the bat is bought. One that isn't theirs, never bought or lost on a job,
		-- is in nobody's hands: Shared.Nights.Career's lostAttr, which Config can't require.)
		if item == "Bat" and Config.BareStart and player:GetAttribute("CareerLost_Bat") == true then
			return 0
		end
		return 1
	end
	local v = player:GetAttribute(Config.itemAttr(item))
	if v == true then
		return 1
	elseif typeof(v) == "number" then
		return v
	end
	return 0
end

function Config.has(player: Instance, item: string): boolean
	return Config.itemCount(player, item) > 0
end

-- 2026-12-16, the owner: "ensure in the spawn, you only have the flashlight and bat, no other loot
-- in your inventory, like before you enter a game with friends". In the lobby the hotbar holds the
-- flashlight and the bat (a bat that's theirs: Config.BareStart) and nothing else: no gun or perk
-- they own, and no square to buy one. What they own is on them again at base camp, where the store
-- is. `false`: the lobby's hotbar as it was, every gun and perk they own and a square to buy each
-- of the others (server/Gun.buy, buyPerk).
Config.LobbyBare = true
function Config.lobbyBare(player: Instance): boolean
	if not Config.LobbyBare then
		return false
	end
	local status = player:GetAttribute("Status")
	return status == nil or status == "Lobby"
end
-- Is `item` kept off `player` because they're in the lobby? (UI/Hotbar and server/Items.)
function Config.lobbyBars(player: Instance, item: string): boolean
	return item ~= "Flashlight" and item ~= "Bat" and Config.lobbyBare(player)
end

-- A night's own item (Items[id].Only = that night's id: Career's axe and grenades) is in reach
-- only in a round of that night, never in the lobby; one with a bring toggle (Items[id].Kit = a
-- player attribute, false = left at base) only while it's brought. Everything else always is.
-- In a round of a night with its own rule (Config.ReachRules[night]: Shared.Nights.<id>.inReach,
-- Career's loadout) that rule decides first: Career's flashlight, bat and guns carry a Kit too,
-- but only Career's rule reads it (left at base, dropped or lost on a job): a night without a rule
-- is as it ever was.
-- `mode` = GameState's Mode. (UI/Hotbar and server/Items check it beside Config.has.)
Config.ReachRules = {} :: { [string]: (Instance, string) -> boolean? }
function Config.itemInReach(player: Instance, item: string, mode: string?): boolean
	local info = Config.Items[item]
	if not info then
		return false
	end
	local status = player:GetAttribute("Status")
	local inRound = status ~= nil and status ~= "Lobby"
	if info.Only and (mode ~= info.Only or not inRound) then
		return false
	end
	local rule = if mode and inRound then Config.ReachRules[mode] else nil
	if rule then
		local ok, r = pcall(rule, player, item)
		if ok and typeof(r) == "boolean" then
			return r
		end
	end
	return not (info.Kit and info.Only) or player:GetAttribute(info.Kit) ~= false
end

-- Can `item` (a gun or a perk) be bought where `player` is? A night's own (Items[id].Only: Career's
-- minigun and fire staff) only in a round of that night; anything else anywhere. (UI/Hotbar's
-- squares to buy and server/Gun.buy ask it.)
function Config.gearOnSale(player: Instance, item: string, mode: string?): boolean
	if Config.lobbyBare(player) then
		return false -- (nothing's sold in the lobby: the store is at base camp)
	end
	local info = Config.Items[item]
	if not info or not info.Only then
		return true
	end
	local status = player:GetAttribute("Status")
	return mode == info.Only and status ~= nil and status ~= "Lobby"
end

-- Per-night config ------------------------------------------------------------------------
-- ReplicatedStorage.Shared.Nights.<NightId> (optional) returns
--   { Difficulty = {...}, Items = { [id] = {Icon, Name, Hint, Use?, Swing?, Attr?} }, ItemOrder = {...} }
-- Difficulty fields override the placeholder above; Items join the hotbar (after the game's own).
-- These modules must NOT require Config (it requires them).
local nightsFolder = script.Parent:FindFirstChild("Nights")
for _, night in Config.Nights do
	local mod = nightsFolder and nightsFolder:FindFirstChild(night)
	if not mod or not mod:IsA("ModuleScript") then
		continue
	end
	local ok, data = pcall(require, mod)
	if not ok or typeof(data) ~= "table" then
		warn("[Config] night config failed:", night, data)
		continue
	end
	local d = Config.Difficulty[night] or {}
	for k, v in data.Difficulty or {} do
		d[k] = v
	end
	Config.Difficulty[night] = d
	for id, info in data.Items or {} do
		Config.Items[id] = info
	end
	-- (a night's bring toggles on the game's own items, and its rule for what's in reach)
	for id, attr in data.KitItems or {} do
		local info = Config.Items[id]
		if info and info.Kit == nil then
			info.Kit = attr
		end
	end
	if typeof(data.inReach) == "function" then
		Config.ReachRules[night] = data.inReach
	end
	for _, id in data.ItemOrder or {} do
		if not table.find(Config.ItemOrder, id) then
			table.insert(Config.ItemOrder, id)
		end
	end
	-- (A night's own guns, GunRows: rows as Config.Guns' above, Career's ARSENAL. From here on they
	-- are the game's guns in every way: sold, saved and handed to a tester with Config.Gear, hotbar
	-- items as the loop over Config.Gear above makes them: where the night's ItemOrder has them,
	-- else after everything else in the order.)
	for _, gun in data.GunRows or {} do
		if typeof(gun) == "table" and typeof(gun.Id) == "string" and not Config.Guns[gun.Id] then
			Config.Guns[gun.Id] = gun
			-- (A row's After: the gun it stands behind among the guns and on the hotbar, Career's
			-- shotgun behind the AK-47. None, or no such gun: after everything else, as ever.)
			local behind = if typeof(gun.After) == "string" then Config.Guns[gun.After] else nil
			local gearAt = if behind then table.find(Config.Gear, behind) else nil
			local orderAt = if behind then table.find(Config.ItemOrder, behind.Id) else nil
			if gearAt then
				table.insert(Config.Gear, gearAt + 1, gun)
			else
				table.insert(Config.Gear, gun)
			end
			Config.Items[gun.Id] = {
				Icon = gun.Icon,
				Name = gun.Name,
				Hint = gun.Hint,
				Attr = Config.gearAttr(gun.Id),
				Use = true,
				Cooldown = gun.Cooldown,
				Gear = true,
				Only = gun.Only,
				Kit = (data.KitItems or {})[gun.Id],
			}
			if not table.find(Config.ItemOrder, gun.Id) then
				if orderAt then
					table.insert(Config.ItemOrder, orderAt + 1, gun.Id)
				else
					table.insert(Config.ItemOrder, gun.Id)
				end
			end
		end
	end
end

-- The town brawl's own guns (Shared.CareerBrawlGuns' BRAWL_AIR_GUNS, 2026-12-16; none with it off).
-- Guns to fire, hold and show on the hotbar (its last squares), and nothing else: NOT in
-- Config.Gear, so never sold, saved, handed to a tester or armed by the economy below. Whose they
-- are ("Gear_<Id>") is server Career/BrawlGuns', for as long as a brawl has you.
for _, gun in require(script.Parent.CareerBrawlGuns).Rows do
	if not Config.Guns[gun.Id] then
		Config.Guns[gun.Id] = gun
		Config.Items[gun.Id] = {
			Icon = gun.Icon,
			Name = gun.Name,
			Hint = gun.Hint,
			Attr = Config.gearAttr(gun.Id),
			Use = true,
			Cooldown = gun.Cooldown,
			Gear = true,
			Only = gun.Only,
		}
		table.insert(Config.ItemOrder, gun.Id)
	end
end

-- The town brawl's weird guns (Shared.CareerBrawlWeird's BRAWL_WEIRD_GUNS, 2026-12-17; none with it
-- off): rows as the brawl's own guns' above, on the same terms. Whose they are is server
-- Career/BrawlWeird's.
for _, gun in require(script.Parent.CareerBrawlWeird).Rows do
	if not Config.Guns[gun.Id] then
		Config.Guns[gun.Id] = gun
		Config.Items[gun.Id] = {
			Icon = gun.Icon,
			Name = gun.Name,
			Hint = gun.Hint,
			Attr = Config.gearAttr(gun.Id),
			Use = true,
			Cooldown = gun.Cooldown,
			Gear = true,
			Only = gun.Only,
		}
		table.insert(Config.ItemOrder, gun.Id)
	end
end

-- The town brawl's lightning gun (Shared.BrawlBolt's BRAWL_BOLT, 2026-12-17; no row with it off).
-- As the brawl's own guns above: a gun to fire, hold and show on the hotbar, and nothing else: NOT
-- in Config.Gear. Whose it is ("Gear_BrawlBolt") is server Career/BrawlBolt's, for as long as a
-- brawl has you.
for _, gun in require(script.Parent.BrawlBolt).Rows do
	if not Config.Guns[gun.Id] then
		Config.Guns[gun.Id] = gun
		Config.Items[gun.Id] = {
			Icon = gun.Icon,
			Name = gun.Name,
			Hint = gun.Hint,
			Attr = Config.gearAttr(gun.Id),
			Use = true,
			Cooldown = gun.Cooldown,
			Gear = true,
			Only = gun.Only,
		}
		table.insert(Config.ItemOrder, gun.Id)
	end
end

-- The town brawl's cheeseburger gun (Shared.BrawlBurger's BRAWL_BURGER, 2026-12-17; no row with it
-- off).
-- As the brawl's own guns above: a gun to fire, hold and show on the hotbar, and nothing else: NOT
-- in Config.Gear. Whose it is ("Gear_BrawlBurger") is server Career/BrawlBurger's, for as long as a
-- brawl has you.
for _, gun in require(script.Parent.BrawlBurger).Rows do
	if not Config.Guns[gun.Id] then
		Config.Guns[gun.Id] = gun
		Config.Items[gun.Id] = {
			Icon = gun.Icon,
			Name = gun.Name,
			Hint = gun.Hint,
			Attr = Config.gearAttr(gun.Id),
			Use = true,
			Cooldown = gun.Cooldown,
			Gear = true,
			Only = gun.Only,
		}
		table.insert(Config.ItemOrder, gun.Id)
	end
end

-- The town brawl's nuke (Shared.BrawlNuke's BRAWL_NUKE, 2026-12-17): one square on a fighter's
-- hotbar, and the one that stands in its place once it's used. No gun: a thing to click, as the
-- turrets' squares below. On nobody else, never saved; none with the switch off (its lists are
-- empty).
do
	local BrawlNuke = require(script.Parent.BrawlNuke)
	for _, id in BrawlNuke.ItemOrder do
		Config.Items[id] = BrawlNuke.Items[id]
		table.insert(Config.ItemOrder, id)
	end
end

-- The town brawl's turrets (Shared.BrawlTurrets, 2026-12-16): four squares on a fighter's hotbar,
-- last in it, on nobody else and never saved. None with BRAWL_TURRETS off (its lists are empty).
do
	local BrawlTurrets = require(script.Parent.BrawlTurrets)
	for _, id in BrawlTurrets.ItemOrder do
		Config.Items[id] = BrawlTurrets.Items[id]
		table.insert(Config.ItemOrder, id)
	end
end

-- The economy (Shared.Economy, 2026-12-14) ---------------------------------------------------------
-- Its prices over the game's own, now that every gun is in (a night's too): each gun's and each
-- gun light's Price, each prank's Packs. Every row keeps its old number as `Was`. Economy.PRICES
-- off: nothing changes. (Career's gear and upgrades take theirs in Shared.Nights.Career, which
-- can't require Config.)
Economy.priced(Config.Gear, Economy.Prices.Guns)
Economy.priced(Config.Perks, Economy.Prices.Perks)
Economy.pranks(Config.Shop)
-- ...and its rounds (Economy.AMMO, Economy.arm: every gun a magazine and a reserve that's bought, a
-- box sized by its rate of fire). The pocket holds what the pistol carries now, and the box an
-- empty pistol offers in the lobby is the store's (40 rounds, and 12 for $30, above). Economy.AMMO
-- off: no row is touched.
Config.Economy = Economy
if Economy.AMMO then
	for _, gun in Config.Gear do
		local hold = Config.holdGap(gun.Id)
		local gap = if hold and hold < 60 then hold else Config.useGap(gun.Id) -- (the Tesla gun never repeats)
		Economy.arm(gun, gap + (if typeof(gun.Charge) == "number" then gun.Charge else 0))
		if Config.Items[gun.Id] then
			Config.Items[gun.Id].Hint = gun.Hint
		end
	end
	Config.MaxAmmo = Config.Guns.Pistol.Cap
	Config.AmmoPack = { Count = Config.Guns.Pistol.Box.Count, Price = Config.Guns.Pistol.Box.Price }
end

-- Robux orders (Config.RobuxBuy, above) ------------------------------------------------------------
-- (Shared.Nights.Career's rows, for its upgrades and gear: it can't require Config, Config can it.)
local Career: any = nil
do
	local mod = nightsFolder and nightsFolder:FindFirstChild("Career")
	if mod and mod:IsA("ModuleScript") then
		local ok, data = pcall(require, mod)
		Career = if ok and typeof(data) == "table" then data else nil
	end
end

-- Shared.Economy's REVIVE_FEE: what getting back up costs `player` right now, and which paid
-- revive of the job that would be (1: the first). Nil, nil unless they're out of hearts on a job:
-- down, with no heart left and nothing to get up on, in a Career job that's still running and no
-- town brawl. Read from replicated attributes (Status, Lives, Respawning, and CareerRevives: the
-- revives they've paid for this job, server Career/Revive), so the down screen's two buttons
-- (client Spectate) and the server's answer are one rule.
function Config.reviveFee(player: Instance): (number?, number?)
	local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
	if
		not Economy.REVIVE_FEE
		or not state
		or state:GetAttribute("Mode") ~= "Career"
		or state:GetAttribute("Phase") ~= "Playing"
		or state:GetAttribute("CareerPhase") ~= "Heist"
		or state:GetAttribute("CareerBrawl") == true
		or player:GetAttribute("Status") ~= "Dead"
		or player:GetAttribute("Respawning") == true
		or (tonumber(player:GetAttribute("Lives")) or 0) > 0
	then
		return nil, nil
	end
	local nth = math.max(0, math.floor(tonumber(player:GetAttribute("CareerRevives")) or 0)) + 1
	return Economy.reviveFee(nth), nth
end

-- What Robux would buy of a thing right now, for `player`: the same order the cash button places,
-- as the record keeps it ({ Kind, Id, Level?, Count?, Cash, Robux }), or nil when there's nothing
-- to order: it's theirs, maxed, locked or full, or it isn't sold where they are.
--   "Upgrade", id   its next level (Level), at that level's price
--   "Gear", id      a tool, the ability, the flashlight or the bat once lost; a consumable's pack,
--                   or what's left under its cap for its share of the price (Count)
--   "Gun", id       the gun, with the rounds it comes with
--   "Perk", id      a gun light
--   "Ammo", id      a box of that gun's rounds, or what's left under what it carries (Count); no
--                   id: the pistol's. Config.bulkRounds: `mult` boxes of them (Mult: 1, 10 or 100,
--                   Economy.Bulk) for the truck's reserve, Count the rounds paid for and the free
--                   ones together
--   "Revive"        Shared.Economy's REVIVE_FEE: back on their feet, out of hearts on a job
--                   (Config.reviveFee: Cash the fee, Level which paid revive of the job it is)
-- `Cash` is what that order costs in cash, `Robux` its price in Robux by Shared.Economy (its
-- RobuxPoints, from that cash price; what a player is shown is Config.robuxOffer's). Read from the
-- player's replicated attributes, so the client's buttons and the server's answer are one rule.
function Config.robuxOrder(player: Instance, kind: any, id: any, mult: any?): { [string]: any }?
	local key: string? = if typeof(id) == "string" then id else nil
	local cash: number? = nil
	local level: number? = nil
	local count: number? = nil
	local times: number? = nil
	if kind == "Upgrade" and Career and key then
		for _, u in Career.Upgrades do
			if u.id == key then
				local lv = tonumber(player:GetAttribute(Career.upgradeAttr(u.id))) or 0
				cash, level = u.prices[lv + 1], lv + 1
			end
		end
	elseif kind == "Gear" and Career and key then
		local g = Career.GearById[key]
		if not g then
			return nil
		end
		local owned = Career.owns(player, g.id)
		if not owned and Career.gearNeeds(player, g.id) then
			return nil -- (sold only to the skilled: the store's LOCKED)
		end
		if g.kind == "consumable" then
			-- (server Career/Upgrades.offer's sum: a pack, or what's left under the cap for its share)
			local pack = g.pack or 1
			local n = math.min(pack, (g.cap or math.huge) - Career.count(player, g.id))
			if n > 0 then
				cash, count = math.ceil(g.price * n / pack), n
			end
		elseif not owned then
			cash = g.price
		end
	elseif kind == "Gun" and key then
		local gun = Config.Guns[key]
		local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
		if
			gun
			and player:GetAttribute(Config.gearAttr(gun.Id)) ~= true
			and Config.gearOnSale(player, gun.Id, state and state:GetAttribute("Mode"))
		then
			cash = gun.Price
		end
	elseif kind == "Perk" and key then
		local perk = Config.PerkById[key]
		-- (Config.LobbyBare: nothing's sold in the lobby, a perk no more than a gun.)
		if perk and player:GetAttribute(Config.gearAttr(perk.Id)) ~= true and not Config.lobbyBare(player) then
			cash = perk.Price
		end
	elseif kind == "Ammo" then
		local gun = Config.Guns[key or "Pistol"]
		if not gun then
			return nil
		end
		key = gun.Id
		if Economy.AMMO then
			local n, price = nil, nil
			if player:GetAttribute(Config.gearAttr(gun.Id)) == true and typeof(gun.Box) == "table" then
				if Config.bulkRounds() then
					local paid, free, sum = Config.bulkOffer(player, gun, mult)
					if paid and free and sum then
						n, price, times = paid + free, sum, if typeof(mult) == "number" then mult else 1
					end
				else
					n, price = Config.ammoOffer(player, gun)
				end
			end
			if n and price then
				cash, count = price, n
			end
		elseif gun.Id == "Pistol" then
			local pack = Config.AmmoPack
			local have = player:GetAttribute(Config.AmmoAttr)
			if (if typeof(have) == "number" then have else 0) + pack.Count <= Config.MaxAmmo then
				cash, count = pack.Price, pack.Count
			end
		end
	elseif kind == "Revive" then
		-- (no id of its own: the one thing of its kind. Level: the nth paid revive of the job, so a
		-- receipt that comes after another revive was paid for is for a fee that's gone)
		key = "Revive"
		cash, level = Config.reviveFee(player)
	end
	if not key or typeof(cash) ~= "number" or cash <= 0 then
		return nil
	end
	-- (More boxes than one: by the rule from what they cost together, never a price written for the
	-- one box.)
	local robux = if times and times > 1 then Economy.robuxFor(cash) else Economy.robux(kind, key, level, cash)
	return { Kind = kind, Id = key, Level = level, Count = count, Mult = times, Cash = cash, Robux = robux }
end

-- The same, where it's on Robux sale: the order, and the price in Robux to show (the product's
-- own, as Roblox gave it: GameState RobuxPrice_<Robux>, server/Trolls; in Studio with Config.
-- RobuxStudioStandIn and no product, the row's own). Nil, nil with Config.RobuxBuy off, with
-- nothing to order, and for a price with no product behind it.
function Config.robuxOffer(player: Instance, kind: any, id: any, mult: any?): ({ [string]: any }?, number?)
	if not Config.RobuxBuy then
		return nil, nil
	end
	local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
	local order = if state then Config.robuxOrder(player, kind, id, mult) else nil
	local shown = if order and state then state:GetAttribute("RobuxPrice_" .. order.Robux) else nil
	if not order or typeof(shown) ~= "number" then
		return nil, nil
	end
	return order, shown
end

function Config.getDifficulty(mode: string?)
	return Config.Difficulty[mode or Config.DefaultNight] or Config.Difficulty[Config.DefaultNight]
end

-- How long each of `night`'s story lines stays up before the next joins it (seconds).
function Config.introLineTimes(night: string?): { number }
	local d = Config.getDifficulty(night)
	local lines = d.Story or { d.Blurb or "" }
	local k = Config.IntroLine
	local out = {}
	for i, line in lines do
		out[i] = math.clamp(k.base + #tostring(line) * k.perChar, k.min, k.max)
	end
	if #out > 0 then
		out[#out] += d.IntroLastHold or Config.IntroLastHold -- (a beat on the last line before the card)
	end
	return out
end

-- How long `night`'s card (name, blurb, controls) stays up: its own IntroNameTime, else the default.
function Config.introNameTime(night: string?): number
	return Config.getDifficulty(night).IntroNameTime or Config.IntroNameTime
end

-- The whole intro: every story line, then the night card.
function Config.introTime(night: string?): number
	local t = Config.introNameTime(night)
	for _, secs in Config.introLineTimes(night) do
		t += secs
	end
	return t
end

function Config.isPlayable(night: any): boolean
	local d = Config.Difficulty[night]
	return d ~= nil and not d.Locked
end

function Config.getMode(mode: string?)
	return Config.Modes[mode or Config.DefaultMode] or Config.Modes[Config.DefaultMode]
end

-- The difficulty table a round runs with: a fresh copy of the night's, with the mode's fields
-- merged over it (Mode = its id). A copy, so a night tweaking its table mid-round never leaks
-- into the next one.
function Config.roundDifficulty(night: string?, mode: string?)
	local d = table.clone(Config.getDifficulty(night))
	local id = if mode and Config.Modes[mode] then mode else Config.DefaultMode
	for k, v in Config.Modes[id] do
		d[k] = v
	end
	d.Mode = id
	return d
end

return Config
