-- ModuleScript → Server.Nights.Career.Bigfoot
-- The big one's kill and its numbers, as data: Career/Creatures' "big one" (its brain is Career's
-- own, in that file) reads KILL, TUNE.Medium and REAR_ANIM from here.
--
-- These came from the horror game's Night 1 (server/Nights/Night1/Bigfoot: the big one in the
-- woods, itself brought over from the cut camp night). When the two games were split, 2026-12-13
-- (tag split-base; the horror game is https://github.com/Valx01P/nightmare-survival-simulator),
-- that module's
-- brain, its arrival in the woods and its troll went with Night 1; the three tables Career read
-- stayed here, unchanged.

local Bigfoot = {}

local RAD = math.rad

-- The rear-up (and the call): Roblox's R15 "cheer" (both arms up), slowed and held near the top.
-- Blank it to fall back to a dead stop.
local REAR_ANIM = "rbxassetid://507770677"

-- Its kill (Minions' Finisher sequences). The hold's frame: on the ground under it, -Z toward
-- you; FACES turns you to face it, ON_BACK lays you on your back.
local FACES = CFrame.Angles(0, math.pi, 0)
local ON_BACK = CFrame.Angles(RAD(82), 0, 0)
local HOLD_GRAB = CFrame.new(0, 6.2, -3.4) * FACES -- (off your feet, at its chest)
local HOLD_HIGH = CFrame.new(0, 12.6, -0.6) * FACES * ON_BACK -- (overhead, both arms up)
local HOLD_MID = CFrame.new(0, 9, -1.8) * FACES * CFrame.Angles(RAD(60), 0, 0)
local HOLD_DOWN = CFrame.new(0.6, 0.9, -5.4) * FACES * ON_BACK -- (on your back in the dirt)
local HOLD_DOWN2 = CFrame.new(-0.9, 0.9, -5) * FACES * ON_BACK * CFrame.Angles(0, 0, RAD(24))
local HOLD_FACE = CFrame.new(0, 7.6, -2.4) * FACES -- (up to its face)
local HOLD_WIND = CFrame.new(1.6, 9.4, -0.4) * FACES * CFrame.Angles(RAD(-20), 0, RAD(-15)) -- (back over its shoulder)
local THUD = { "N1BigfootThud", { Volume = 1.5, PlaybackSpeed = 0.6 } }
local KILL = {
	time = 5.4,
	chance = 1, -- (always: its bite that would kill, or its charge)
	reach = 3.6,
	throw = 120, -- (into the trees)
	throwLift = 0.42,
	cam = "eyes",
	sequence = {
		{ t = 0, to = HOLD_GRAB, ease = 0.3, beat = "grab" },
		{
			t = 0.55,
			to = HOLD_HIGH,
			ease = 0.55,
			style = "Back",
			beat = "lift",
			sound = { "N1BigfootRear", { Volume = 1.3, PlaybackSpeed = 0.7 } },
			shake = 0.4,
		},
		{
			t = 1.35,
			to = HOLD_DOWN,
			ease = 0.16,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 1.6, rumble = 0.1, flash = true },
		},
		{
			t = 1.75,
			to = HOLD_HIGH,
			ease = 0.42,
			beat = "lift",
			sound = { "N1BigfootHuff", { Volume = 1.1, PlaybackSpeed = 0.7 } },
		},
		{
			t = 2.3,
			to = HOLD_DOWN2,
			ease = 0.15,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 1.9, rumble = 0.1, flash = true },
		},
		{ t = 2.65, to = HOLD_MID, ease = 0.28, beat = "lift" },
		{
			t = 3.05,
			to = HOLD_DOWN,
			ease = 0.13,
			dir = "In",
			beat = "slam",
			impact = { sound = THUD, shake = 2.3, rumble = 0.15, flash = true },
		},
		{ t = 3.19, sound = { "N1GrinHit", { Volume = 1.1, PlaybackSpeed = 0.8 } } }, -- (something gives)
		{ t = 3.45, to = HOLD_FACE, ease = 0.4, beat = "face" },
		{
			t = 3.95,
			beat = "roar",
			sound = { "N1BigfootRoar", { Volume = 1.8, PlaybackSpeed = 0.62 } },
			shake = 0.9,
			rumble = 1,
		},
		{
			t = 5.05,
			to = HOLD_WIND,
			ease = 0.3,
			beat = "wind",
			sound = { "N1BigfootHuff", { Volume = 1.2, PlaybackSpeed = 0.65 } },
		},
	},
}

local TUNE = {
	Easy = { health = 12, bite = 18, charge = 22, speed = 26, rear = 3.0, immune = 5, gap = { 8, 11 }, cap = 4 },
	Medium = { health = 14, bite = 24, charge = 30, speed = 30, rear = 2.6, immune = 6, gap = { 6, 9 }, cap = 6 },
	Hard = { health = 16, bite = 28, charge = 34, speed = 33, rear = 2.2, immune = 7, gap = { 5, 7 }, cap = 8 },
}

-- (Read-only: Career/Creatures.)
Bigfoot.KILL = KILL
Bigfoot.TUNE = TUNE
Bigfoot.REAR_ANIM = REAR_ANIM

return Bigfoot
