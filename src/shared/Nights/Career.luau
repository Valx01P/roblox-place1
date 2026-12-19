-- ModuleScript → ReplicatedStorage.Shared.Nights.Career
-- The game (shown as Night Shift): career mode, night heists. Pure data (no requires but the
-- prices, Shared.Economy, which requires nothing): merged
-- into Config / Sounds at boot, plus the gear's attribute helpers (A, phase 2: they only read and
-- write player attributes). The contract between its parts is docs/CAREER.md.
--
-- Night-local coordinates: world = Origin + local. Career owns x 3000..5000, z -1000..1000.

local function id(n: number): string
	return "rbxassetid://" .. n
end

-- (The one require: Shared.Economy, plain numbers that require nothing: what the gear and the
-- upgrades below cost now. Each row keeps the price it was written with: Economy.PRICES.)
local Economy = require(script.Parent.Parent.Economy)
-- (And Shared.CareerHaul, as plain: the drop boxes' switch, perk id and price, 2026-12-16.)
local Haul = require(script.Parent.Parent.CareerHaul)
-- (And Shared.CareerDefenses: the spike strips, the police scanner and the insulated vest, 2026-12-18.)
local Defenses = require(script.Parent.Parent.CareerDefenses)
local Perks = require(script.Parent.Parent.CareerPerks) -- (the endgame perks: ENDGAME_PERKS, the ladders)

-- The scooter's tricks, made simple (2026-12-14, the owner: "for the skate board tricks, there
-- shouldn't be all these other commands, its just you press space while you're already up and you
-- do that one trick, no back flips maybe you could make it so you automatically do a backflip if
-- you're jumping from a platform above a certain distance off the ground, because then it would
-- make sense, so it automatically would if you jump and press space, and then after would be the
-- default trick if you press space again"). The one switch for all of it: the keys and the rule
-- (client Career/Scooter: TRICKS_SIMPLE, FLIP_DROP), the words in the shop and on the hotbar
-- below, and the server's `career scooter info`. `false`: as it was, Q / Z / R (the pad's Y / X /
-- B, the touch buttons) spin, whip and flip in the air and Space in the air only spins.
local SCOOTER_TRICKS_SIMPLE = true
-- The scooter's tricks, chained (2026-12-15, the owner: "when i press space while jumped on my
-- scooter, that should count as doing a trick, and any jump i hit while doing that should cause
-- the transition to the other trick"). Space pressed again while a trick's still going round (or
-- has only just come round) goes straight into the other one, the spin into the backflip and the
-- backflip into the spin, from wherever the first has got to; and a press in the first moments
-- off the ground counts, where it used to be lost. The one switch for it (client Career/Scooter:
-- CHAIN), the words in the shop and on the hotbar below and the server's `career scooter info`.
-- It builds on SCOOTER_TRICKS_SIMPLE (off with it). `false`: as it was, a press mid-trick does
-- nothing and the next trick waits for the first to come round.
local SCOOTER_TRICK_CHAIN = true
-- The scooter's boost (2026-12-16, the owner: "also if you press shift while riding the scooter,
-- you should be able to reach 60mph, its like the run for the scooter"). true: Shift held is 60
-- mph at the most where it was 50, and still the drift in a turn (client Career/Scooter: BOOST,
-- BOOST_TOP), and the words on the hotbar below say so. `false`: 50 at the most and Shift only
-- drifts, as it was.
local SCOOTER_BOOST = true
-- (2026-12-17, the owner: "the instruction text should always be one line": the scooter's line
-- on the screen is its first keys only; the tricks are in the list of keys while you ride.)
local SCOOTER_SHIFT = if SCOOTER_BOOST then "Shift: faster" else "Shift: drift"
-- The scooter at base camp (2026-12-15, the owner: "also you should be able to use your scooter at
-- base camp"). Ridden round the yard as on a job: the same square, the same click, the same jumps
-- and tricks. There a throw takes no health, nobody ridden into is knocked down and nothing hears
-- it; E at the job board, the truck's computer, the truck leaving and the way back to the lobby
-- each take you off it first (server Career/Scooter: AT_BASE). The one switch for it. `false`: as
-- it was, on a job only, and at base a click says "Not here. It's for the job."
local SCOOTER_AT_BASE = true
-- Guns on the scooter (2026-12-16, the owner: "also add it so you can shoot guns on a scooter").
-- Riding, pick any gun of yours on the hotbar and the ride goes on: your arms come off the bars
-- and hold it, a click fires it where you're looking, A and D still steer (the scooter no longer
-- turns to follow your view while a gun's out: you look one way and ride another), and Space,
-- the tricks, Shift and the headlight are what they were. The scooter's own square stays lit;
-- pressing it, or the gun's square again, puts your hands back on the bars, and a click then
-- folds it as always. Getting on is as it was: the scooter in your hand and a click. Only guns:
-- the bat, the flashlight and every other thing picked while riding still folds it (server
-- Career/Scooter: GUNS and `armed`, the one rule that let go of it; client Career/Scooter: the
-- steering, the lit square and the pose; client Avatar.rideGun: the arms). The one switch.
-- `false`: as it was, anything but the scooter in your hand folds it under you.
local SCOOTER_GUNS = true
-- The scooter from the first minute (2026-12-18, the owner: "also make it so players start the
-- game with a scooter in their inventory"). true: everyone has the electric scooter, a brand-new
-- player and one whose record never bought it alike: on them at base camp and on a job (its
-- "Bring tonight" box still leaves it at base; the lobby holds the flashlight and the bat only,
-- as ever). It's the game's and not the record's: server Data marks it (the attribute
-- `startAttr`) and never writes it down as bought, so with this off every record is exactly
-- what it was. `false`: the scooter is bought at the truck's computer, as it was.
local SCOOTER_START = true
-- The bat from the first minute (2026-12-18, the owner: "also players should start with the bat
-- for free as well"). true: everyone has the bat, a brand-new player and one whose record never
-- bought it (or lost one) alike, in the lobby, at base camp and on a job; its "Bring tonight" box
-- is still theirs. As the scooter's, it's the game's and not the record's: server Data marks it
-- (`startAttr`) and writes the record as it would have been, so with this off every record is
-- exactly what it was. `false`: a new player buys the bat at the truck's computer (Config.
-- BareStart), as it was.
local BAT_START = true
local SCOOTER_GUN_DESC = if SCOOTER_GUNS then ", and your guns shoot from it" else ""

-- The rotor pack (2026-12-14, the owner: "also another cool thing the player might buy, like the
-- scooter, is a backpack with a helicopter propeller and you can use it to fly like the pure oxygen
-- (minus the fireballs), and also a jetpack, which would be like the upgraded version and lets you
-- sprint in the sky with rocket bursts, you can also crash into homes like you're driving a car
-- with it and whatever else", then "give that to us by default for testing", and of both packs
-- "with both the jetpack and helicopter backpack, you should be able to hold a gun and shoot from
-- the air as well"). A pack is gear like the scooter (a tool: bought once, saved, the bring toggle,
-- droppable, lost on a job like any tool), worn on your back, never in your hands: its hotbar
-- square (or J, a pad's d-pad left) switches it on and off, and what's in your hands stays there
-- (PACKS, packOn and flying below; server Career/Packs and PackLooks, client Career/Packs and
-- Flight). One switch a pack. `false`: that pack doesn't exist: no gear entry (so nothing in the
-- store, nothing a tester is handed, nothing on a back), no hotbar square, no flight.
local ROTOR_PACK = true
-- The jetpack (the same words of the owner's: "and also a jetpack, which would be like the upgraded
-- version and lets you sprint in the sky with rocket bursts, you can also crash into homes like
-- you're driving a car with it and whatever else"). Everything the rotor pack does, faster, and
-- Sprint held in the air lights its two rockets for as long as the tank lasts (PACKS.Jetpack's
-- Boost and Fuel). `false`: no jetpack, as above.
local JETPACK = true
-- And a pack goes through what a car goes through (2026-12-14, the owner: "actually, make it so you
-- can bust thru buildings with the propeller backpack also LOL"). Flown at its Ram studs/s or more
-- into a building, the part you met breaks as it does for a car (server Career/Ram's answers, by
-- way of Ram.knock: Demolish's bite), and so do the things a car knocks down: lamps, mailboxes,
-- signs, bins, barrels, crates, fences, a pane; a person or a creature in the way is knocked flat.
-- What it costs you is PACK_CRASH below. `false`: a pack breaks nothing and knocks nobody: whatever
-- you fly into stops you, as the oxygen's flight always has.
local PACKS_RAM = true
-- The monster mask (2026-12-16, the owner: "also add another wearable item to the game, a monster
-- mask, when you were this, all monsters are passive to you and wont attack unless you attack
-- first, it should only cost like 2k or something, cheap, you can wear it at all times in your
-- inventory like how you attach the jetpack or helicopter, you can give it the card skimmers
-- spot"). Gear like a pack (a tool: bought once, saved, the bring toggle), worn on your face, never
-- in your hands: its hotbar square puts it on and takes it off, and what's in your hands stays
-- there (MASK and maskOn below; server Career/Mask wears it, Career/MaskLooks is what it looks
-- like, client Career/Mask is its square and your own view of it). While it's on, everything out
-- in the dark lets you be until you hurt it (server Career/Creatures, "The monster mask": who
-- lets whom be; server/Minions' "Let be": every kind's sight, trail, bite and call). It stands
-- at the card skimmer's place, in the store's gear list and on the hotbar (SKIMMER_PERK, next,
-- takes the skimmer off both; with that off, the mask's right after it). The one switch.
-- `false`: no mask: no gear entry (so nothing in the store, nothing a tester is handed, nothing
-- on a face), no hotbar square, and every creature goes for everyone as it did.
local MONSTER_MASK = true
-- The card skimmer's a perk, not an item (2026-12-16, the owner, giving the mask its spot: "since
-- i dont like having that as an item, instead that should just be like a perk and if you have it
-- unlocked you can crack credit cards"). The gear "Skimmer" is still what's bought and what's
-- saved (the same id, the same attribute CareerTool_Skimmer and the same saved key: whoever had
-- the skimmer has the perk), at its price and still only for someone with Hacking. But it's an
-- ability now, always on you: no hotbar square, nothing to hold, no "Bring tonight" box, and the
-- store lists it with the upgrades, under Hacking (client Career/Session). With it, a card in
-- your bag that your Hacking level runs is run where you stand, by itself, once you've stood
-- still for HACKING.SkimStill seconds: the same RunTime, chirps and bar as the skimmer's click
-- gave, and moving off or getting hurt stops it as before (server Career/Hacker). No key at
-- all. `false`: the skimmer's the hotbar item it was (sold with the gear, a "Bring tonight" box,
-- held in your hand, a click runs a card), and the monster mask's square comes after it.
local SKIMMER_PERK = true
-- The nitro sneakers (2026-12-16, the owner: "add some sneakers that let you run super fast in
-- the game and jump super fast, like pure nitrogen"). Gear like any other piece (a tool: bought
-- once at the store, saved, kept for good, a "Bring tonight" box), worn on your feet whenever
-- you bring them: no hotbar square, no key, nothing to switch on. While they're on you your
-- legs are the nitrogen's, all night and with no clock on it: you run Tonic.Run times your
-- running speed and jump Tonic.Jump studs (SNEAKERS and sneakersOn below; client Controls is
-- the run and the jump, server Career/Body the landing).
-- Only the legs. None of the rest of a breath: no pane broken by running at it, no round
-- shrugged off, no harder bat, no heavy lifting, no wind saved (a run still spends stamina), no
-- cold cast on the screen, and not its way with a fall (2.5 storeys free and half after): a
-- landing from SNEAKERS.Free studs or less takes nothing, so their own jump never hurts on the
-- flat, and anything higher takes all it would from anybody.
-- With the Running shoes, the Spring heels and a breath of nitrogen it's the nitrogen's own
-- rule, so never slower or lower than any one of them alone. The run: 36 studs/s bare; the
-- shoes' first three levels are counted in and multiplied as a breath counts them (up to 44),
-- and the levels past those add nothing to that (by themselves they top out at 36). The jump:
-- 19 studs, the same as the heels' last level, which adds nothing. A breath on top changes
-- neither number: it brings everything else it does. On the scooter the pace and the jump are
-- the scooter's, as they are with the shoes and the heels. In a town brawl nobody has a pair
-- (the line under the gear entry).
-- The one switch. `false`: no sneakers: no gear entry (so nothing in the store and nothing a
-- tester is handed) and nobody's legs any different. (A record that holds a pair keeps it: the
-- row comes back with the switch. But a save made while it's off doesn't write it out again,
-- as with any gear switched off: turn it off only before anyone has bought one, or for a test.)
local NITRO_SNEAKERS = true

-- The town brawl (2026-12-14, the owner: "also it'd be funny to add a pvp mode, where players can
-- just fight each other on the town map", then "in pvp mode, each player will have access to all
-- the weapons and stuff, each with infinite ammo" and "i also dont want a reload for the guns"). A
-- second card on the truck's job board. The truck leaves as for any job and the town is the town
-- as built, with nobody in it but the crew and nothing to take: no residents, guards, cameras,
-- police, creatures or loot (BRAWL.Skip: the parts a brawl doesn't start). Everyone has every
-- weapon for as long as it lasts (a loan: BRAWL.Leave is what's left at base), no gun runs dry or
-- reloads (Config.endless reads the player attribute BRAWL.Attr) and nothing thrown or used runs
-- out (`spend` below). Every weapon takes its share of a rival's BRAWL.Health (BRAWL.Hit and
-- BRAWL.Blast: the one table of them). At none you lie where you fell for BRAWL.Down seconds, then
-- you're back somewhere out of every rival's sight. First to BRAWL.Kills, or 7 AM, and the truck
-- goes home; nobody earns or loses a thing. The host picks how long it runs (the owner: "also in
-- the brawl mode, you should be able to choose best of how many wins"): it's a free-for-all on
-- kills, so that's the count it goes to, one of BRAWL.Targets, on the card before the start
-- (client Career/Session draws it, server Career/Brawl keeps it; saved nowhere). Server and
-- client Career/Brawl; the rest of it is a line or two in whatever fires each weapon.
-- `false`: none of it exists: one card on the board,
-- the server's part not loaded and the client's returning at once, no attribute set, nothing on
-- screen, and every one of those lines is passed over (Game.Brawl is nil).
local PVP = true
-- 2026-12-16, the owner: "also in brawl mode, players should be able to fight in night or day
-- time, right now it's night by default". The host picks NIGHT or DAY on the brawl's card, beside
-- the count and by the count's rules: theirs alone, everyone at the board reads the same one, kept
-- for the session, saved nowhere, NIGHT to begin with and whenever anything else is asked for
-- (BRAWL.Times; server Career/Brawl's chooseTime, GameState BrawlTime). A day brawl is the same
-- match in daylight, for everyone in it (GameState BrawlDay, from under the fade out to under the
-- fade home): the sun up and a day's sky over the whole town, with farmland past its edge for
-- whoever flies (client Career/Session's sky and fields, and Career/World's DAY grade: no night
-- fog, no dark grade, birds for crickets), and every lamp out of doors put out, its glass plain
-- glass, a shop's sign off (server Career/Brawl's `daylight`; a room's own lights stay as its
-- building has them). It lasts as long as a night one: the job's clock runs as it always does
-- (GameState CareerClock, 11 PM to 7 AM, so whatever goes by the hour is untouched) and is shown
-- twelve hours on, 11 AM to 7 PM (BRAWL.DayShift). Everything it changed is put back under the
-- fade home: base camp and the next job are the night as it was.
-- `false`: no choice on the card, every brawl at night, as it was.
local BRAWL_DAY = true
-- 2026-12-17, the owner: "it'd also be cool, if for the brawl mode before it starts, you can
-- customize if you want the map to be night, day, noon, foggy, rainy, thunderstorm, or hurricane,
-- or something cool like that, so like you could have a night time rainy hurricane battle for
-- instance and that would just be epic". Two picks on the brawl's card, both the host's and both
-- by the count's rules (theirs alone, everyone at the board reads the same, kept for the session,
-- saved nowhere): the time of day, which is BRAWL_DAY's own pick with more to choose from
-- (BRAWL.Times: NIGHT, DAY, NOON, DUSK), and under it the weather (BRAWL.Weathers: CLEAR, FOG,
-- RAIN, THUNDERSTORM, HURRICANE; server Career/BrawlWeather keeps it, GameState BrawlWeather).
-- Any time goes with any weather, and the brawl's board says which two it is. What each looks
-- and sounds like, in numbers, is Shared.BrawlWeather; client Career/BrawlWeather draws the rain,
-- the wind and the lightning, for everyone in the brawl alike and for nobody else. It is seen and
-- heard only: no shot, hit or health is touched (the one thing that moves anybody, a hurricane's
-- wind on whoever is flying, has its own switch there: WIND_PUSH). All of it is put back under
-- the fade home.
-- `false`: the card has its NIGHT / DAY pick exactly as it was and nothing else: no weather row,
-- no line on the board, server Career/BrawlWeather not loaded and the client's doing nothing, no
-- attribute set. (With BRAWL_DAY off as well there is no pick at all, as before.)
local BRAWL_WEATHER = true
-- 2026-12-17, the owner: "also in brawl mode, players should have like three times the hp they
-- normally do, so matches dont end too quickly". A fighter's health is BRAWL_HEALTH_X times what
-- it was (100): the shares below (BRAWL.Hit, BRAWL.Blast) are plain numbers and stay as they
-- are, so everything takes that many times as long to bring someone down: a pistol fifteen
-- rounds for five, a grenade at your feet a third of you. The targets of a brawl on your own
-- have the same. `1`: 100 again, as it was.
local BRAWL_HEALTH_X = 3
-- 2026-12-17, the owner: "since im testing now with no friends, can you make it so i can enter
-- brawl mode still so i can see the weapons and test it out", then "just make it a testing flag
-- or something so in the future it's easy to switch to". The flag is Config.TestBrawlTargets
-- (Shared.Config, with the other testing switches); BRAWL.Practice below holds its numbers. One
-- player could always start the brawl (its card asks for nobody else), but then there was nothing
-- to hit: no rival for a round, a blast, a turret or a seeker to find. With the flag on, while a
-- brawl has one player in it and they're a tester (anyone in Studio, the game's owner on a live
-- server), Practice.Count targets stand out there for them (server Career/Brawl's practice): the
-- block figures the brawl's own tests use, each a fighter in every table, so every weapon and
-- every turret takes them as it takes a rival. They never move or fight back.
--   - The first stand in front of where you arrive, Rings studs off; one that falls is back
--     Down seconds later where it stood, with no protection.
--   - They keep up: a target further than Far studs from you (you drove or flew off) is moved
--     to open ground near you, and one that falls further than Keep from you comes back near you.
--   - Their falls count on the board, but the count doesn't end it: a brawl on your own runs to
--     7 AM (a day one's 7 PM), or till you end it from the menu (P).
--   - A second player turning up ends it: the targets go, the score starts again at nothing and
--     the count is the count. Alone again, they're back.
local BRAWL = {
	Id = "Brawl", -- the job's id (Heists below)
	Attr = "Brawl", -- player attribute: true while you're a fighter in one
	Health = 100 * BRAWL_HEALTH_X, -- everyone's, whatever their Conditioning (BRAWL_HEALTH_X: above)
	Kills = 10, -- the first to this many ends it, unless the host picks another of...
	Targets = { 3, 5, 10, 15, 20, 30 }, -- ...these on the card (nil: nothing to pick, always Kills)
	-- BRAWL_DAY: the card's other pick (nil: none, always night). BRAWL_WEATHER: more of them.
	Times = if not BRAWL_DAY
		then nil
		elseif BRAWL_WEATHER then { "Night", "Day", "Noon", "Dusk" }
		else { "Night", "Day" },
	-- BRAWL_WEATHER: the card's third pick (nil: none, always clear). Shared.BrawlWeather has each one's numbers.
	Weathers = if BRAWL_WEATHER then { "Clear", "Fog", "Rain", "Thunderstorm", "Hurricane" } else nil,
	-- The targets of a tester's brawl with nobody else in it (Config.TestBrawlTargets: above).
	Practice = {
		Count = 3, -- targets out at once
		Rings = { 16, 30, 46 }, -- studs from you that the first, second and third are stood
		Fan = 28, -- degrees to either side of your look that the second and third stand
		Apart = 8, -- studs between two targets at the least
		Down = 3, -- seconds one lies where it fell
		Keep = 90, -- studs: one that falls further from you than this comes back near you
		Far = 160, -- studs: one on its feet further from you than this is moved near you
		-- Seconds after you arrive that they're stood: you're held still under the fade for 3.4,
		-- and only then does your body turn to where you're looking.
		Settle = 4,
		Say = 9, -- seconds after you arrive that you're told they're out (the title card's gone by 5)
		-- 2026-12-17, the owner: "just put the instructions below the town brawl modal with the
		-- number of targets". true: what a brawl on your own is, and how many targets are out,
		-- is the last lines of the brawl's board (client Career/Brawl, off GameState's
		-- BrawlPractice) for as long as they're out, and nothing pops up to say it.
		-- false: the board as it was, and the notice Say seconds in.
		OnBoard = true,
	},
	DayShift = 12 * 60, -- game minutes a day brawl's clock is shown ahead of the job's own (11 AM to 7 PM)
	Down = 5, -- seconds limp where you fell
	Shield = 3, -- seconds nothing touches you once you're back, or until you attack
	Sight = 60, -- studs: you don't come back where a rival this close can see the spot, if another's free
	Apart = 40, -- studs between two spawn points, at least
	Head = 2, -- × a round's share, in the head
	Tap = 0.5, -- × the Tesla gun's share, for the one bolt a click throws (TESLA_TAP: 17 a bolt)
	-- What one hit takes off a rival's Health. A round is by its gun (Config.Guns' ids). Sized for
	-- the arsenal's rates as they are on master (ARSENAL_RATE: twice the rows' own).
	Hit = {
		Pistol = 20, -- five to the body
		Rifle = 25, -- four
		Minigun = 8, -- a round (two a tick)
		LaserRifle = 14, -- a bolt
		LaserMinigun = 2, -- a bolt (four a tick: the minigun's pace)
		PrismLaser = 8, -- a ray (six a shot)
		TeslaGun = 34, -- the arc, on each rival it reaches
		ElectricLance = 50, -- the jab
		PlasmaCaster = 30, -- a bolt's burst at its middle...
		PlasmaCasterRim = 10, -- ...and at its rim
		Bat = 20, -- a blow
		Punch = 8,
		Axe = 34,
		Flamethrower = 8, -- a tick of the stream (ten a second)
		NapalmLauncher = 25, -- a glob bursting on you or beside you
		FireStaff = 20, -- a bolt landing on you or beside you
		Molotov = 25, -- the bottle breaking on you or beside you
		Fire = 5, -- a quarter second stood in a rival's fire (20 a second); your own never burns you
		Pack = 30, -- flown into
		Scooter = 20, -- ridden into
		Fall = 1, -- × what the fall takes on a job
	},
	-- A blast: this much within Core studs of its middle, falling to Rim of it at its own edge (the
	-- blast's radius on a job: a grenade's 12 studs, × its scale), × Wall behind one. Your own
	-- does nothing to you (2026-12-16: server/Harm's BRAWL_SPARES_OWN; off, your own catches
	-- you too, all but the oxygen's fireball, which never has).
	Blast = {
		Core = 3,
		Wall = 0.4,
		Grenade = { 100, 0 }, -- { at the middle, at the rim } (and a pump or a car going up)
		PlasmaGrenade = { 100, 0 }, -- (twice the radius)
		RocketLauncher = { 100, 0 },
		PlasmaBomb = { 120, 15 }, -- (its shares on a job: outright within 7 studs, 26 to its rim)
		OrbitalStrike = { 150, 40 }, -- (ORBITAL_STRIKE: outright within 22 studs in the open, 45 to its rim)
		Bomblet = { 60, 0 }, -- (one of the six a plasma bomb throws, ARSENAL_SPLIT: 8 studs to its rim)
		PlasmaCharge = { 50, 0 }, -- (one of the four a plasma grenade's cluster throws)
		Fireball = { 15, 0 }, -- (six a second, 30 studs to its rim)
		Other = { 100, 0 }, -- (a blast named for a row that isn't here)
	},
	-- The parts a brawl doesn't start (server Career/Session's startParts): the loot, the people at
	-- home and at the party, the guards, the cameras, the police and their station, the cars on the
	-- drives, the station's helicopter, the ATM, the creatures. (The crew's own car stays at base.)
	Skip = {
		Loot = true,
		Residents = true,
		Party = true,
		Guards = true,
		Cameras = true,
		Cops = true,
		Parked = true,
		Chopper = true,
		Hacker = true,
		Monsters = true,
	},
	-- Gear nobody has in a brawl, theirs or not, because there's nothing there for it: the torch
	-- and the skimmer (no safe has anything in it, no card to run), the ties (nobody to tie), the
	-- spell book (its creeps are no part of the score), the monster mask (MONSTER_MASK: nothing
	-- out there to wear it for; take its entry out and everyone fights in one).
	Leave = { Blowtorch = true, Skimmer = true, ZipTie = true, SpellBook = true, MonsterMask = true },
}

-- The arsenal (2026-12-14, the owner: "also all the new cop weapons we just added, the player should
-- be able to unlock and use them also, so lowkey, we might ahve a page 3 haha"). A player's own of
-- each weapon the police's upper tiers carry: the same model in hand (server Career/Armed's), the
-- same look of shot (client Career/Energy's and Career/Cops' drawing), fired by server and client
-- Career/Arsenal. Eight are guns: rows as Config.Guns' (Config takes them in as its own: sold on
-- the base computer's WEAPONS page, saved in Data's Gear record, handed to a tester, brought or left
-- by their "Bring tonight" box, after everything else on the hotbar: its third page). The ninth, the
-- plasma grenade, is a consumable beside the grenades (ARSENAL_GRENADE). Each gun fires from its own
-- cell (AmmoAttr: Belt shots a job, full again at every job's start, as the minigun's belt is; Mag
-- of them before Reload seconds changing it): that, its charge and its weight are what it costs.
-- `false`: none of it exists: no row, no store line, nothing in any kit or on any hotbar, and no
-- line of Career/Arsenal runs.
local ARSENAL = true
-- 2026-12-14, the owner: "also it'd be cool of the plasma guns when shot split into smaller parts
-- or something crazy, or lasers split into multiple other beams". The plasma and laser weapons'
-- shots break up where they land (server and client Career/ArsenalSplit; what each breaks into:
-- ARSENAL_SPLITS, under the rows). Only a player's: the police's own of these don't. `false`:
-- every shot exactly as it was, and no line of Career/ArsenalSplit runs.
local ARSENAL_SPLIT = true
-- ...but not the laser auto rifle's or the laser minigun's. 2026-12-14, the owner: "also the
-- lasers like the laser rifle and machine gun, those shouldnt split on impact, everything else is
-- fine though". Their bolts strike as they always did. `true`: their fragments are back
-- (ARSENAL_SPLITS' LaserRifle and LaserMinigun, kept there as they were built). The prism laser's
-- rays still break: that one's ARSENAL_SPLIT's own.
local SPLIT_LASERS = false
-- 2026-12-14, the owner: "the tesla coil gun should also go crazier and have longer range". The
-- Tesla gun gone wild: TESLA_WILDER (under the rows) laid over its row. Twice the range, more
-- bolts in a wider and less even fan, twice the knees in each and sharper ones, side bolts thrown
-- off the knees that strike what they pass as the bolt does, and a bigger flash and crack at the
-- muzzle (server Career/Arsenal's `tesla`; drawn by client Career/ArsenalTesla). Whatever it
-- reaches is still struck once a discharge: more of it is more ground covered, not a harder hit.
-- Only a player's: an officer's (Career/Tesla) is as it was. `false`: the Tesla gun's numbers and
-- look exactly as they were.
local TESLA_WILD = true
-- 2026-12-14, the owner: "also the tesla gun should shoot lighting bolts regularly and faster, but
-- if charged, by holding the click and releasing it, then it releases the multi-shot one like we
-- have now". The Tesla gun's two ways (TESLA_TAPS under the rows, laid over its row): a click
-- throws one bolt down your aim at once, as fast as you click (Cooldown); keep the button down
-- after it and the coil charges (the blue round it building, for everyone), and let go once it's
-- full (ChargeUp seconds) for the whole discharge, as it was. Let go sooner: nothing more than the
-- bolt the click threw. Held down it doesn't repeat by itself: the hold is the charge. To one
-- who isn't a tester a discharge takes BurstCost more of the cell than the click's own one (a
-- cell is Mag bolts now). `false`: every click charges a beat and throws the whole discharge, and
-- held down it keeps doing so, as it was.
local TESLA_TAP = true
-- 2026-12-14, the owner: "when you charge the tesla gun like click hold, the electric burst should
-- be increasing as from the point its shot, so like it spreads out from where it was fired". The
-- held discharge grows out of the coil: its lightning starts at the muzzle and its front runs
-- outward (TESLA_GROWS, under the rows: studs a second), the bolts thicker the farther they've
-- got, the side bolts and the arcs they fork into appearing as the front reaches them, struck
-- again and again as it goes, and once it's all out one last strike that fades (client
-- Career/ArsenalTesla). What it strikes is struck at once, as before: only what's seen grows. A
-- click's one bolt is whole at once, as it was. `false`: the whole discharge seen at once, as it
-- was.
local TESLA_GROW = true
-- The casings dressed for the hand that holds them (server Career/Arsenal's `dress`: the receiver's
-- and the stock's tops rounded over, a ribbed rail, three small lights in the gun's own colour):
-- under your eye in first person the police's part-built guns were two plain boxes. `false`: the
-- police's model exactly as an officer carries it.
local ARSENAL_DRESS = true
-- 2026-12-14, the owner: "also i should be able to charge the plasma bomb while i move". The bomb
-- launcher's charge no longer holds you to where you began it (its row's ChargeLeash): walk, run,
-- drive or fly through it, the green goes with you, and the bomb leaves from where you are, at
-- where you look, as the charge ends. `false`: 5 studs from where you began and it's called off,
-- the bomb kept, as it was first built.
local BOMB_CHARGE_MOVING = true
-- 2026-12-14, the owner: "when you're preaparing to shoot the plasma bomb launcher, you should have
-- to hold the click, and if you release before then, the attack doesnt launch, it just stops". The
-- bomb launcher's charge lasts only while the button is down (its row's ChargeHold; client
-- Career/Arsenal watches the button and says so, server Career/Arsenal calls the charge off): let
-- go early and the green goes out, no bomb, the bomb kept; hold it through and it's thrown, and
-- held on it charges the next. `false`: one click charges and throws by itself, as it was.
local BOMB_CHARGE_HOLD = true
-- 2026-12-14, the owner: "also the rocket launcher should destroy houses and have a bigger aoe
-- attack, otherwise it's just a glorified grenade". A rocket's blast is ROCKET_BLAST times as wide
-- as a hand grenade's, every reach of it (Grenades.explode's opts.scale; at 2: creatures within
-- 28 studs, people dead within 14 and flat within 28, glass within 32, and you within 24 of your
-- own), and it tears at the building it strikes as a fireball does (server Career/Grenades'
-- GRENADES_DEMOLISH: a blast this wide gets its widest share). 1.25: as it was.
local ROCKET_BLAST = 2
-- What every row means (the rest are Config.Guns' own fields):
--   Arsenal   which weapon it is (server and client Career/Arsenal's branch)
--   Built     Career/Armed's model of it · HoldAs: which of client/Avatar's two-handed holds
--             (HoldNudge: moved from there, studs right, up and back)
--   Charge    seconds from the click to the shot (the gun's core flaring: the tell)
--   Damage    what a hit takes off a creature, the teacher and an officer's plate (an officer
--             without plate dies of any round, as of every gun: Career/Cops)
--   CarDamage what a hit takes off a car, a police car or the helicopter (a cruiser has 100, an
--             SUV 500, the helicopter 300)
local ARSENAL_GUNS: { any } = {
	-- The Tesla gun. A click charges it Charge seconds, then Bolts bolts leave over Fan degrees
	-- either side of the aim (FanPitch up or down), Range studs each or to the first wall. Whatever
	-- a bolt passes within Touch studs of is struck once a discharge: a creature takes Damage and
	-- staggers, a person is knocked off their feet (an officer: a point of his health or plate, and
	-- down a moment), a car takes CarDamage. It's for a crowd: little to any one of them.
	{
		Id = "TeslaGun",
		Arsenal = "Tesla",
		Built = "Tesla",
		HoldAs = "Rifle",
		Name = "TESLA",
		Title = "Tesla gun",
		Icon = "⚡",
		Description = "A coil that throws lightning every way in front of you. It hurts a little and "
			.. "puts whatever it touches on the floor a moment: creatures stagger, people drop. "
			.. "Charges a beat before it fires. 4 discharges a cell, 24 a job.",
		Hint = "Click: charge, then lightning all round your aim · R: change the cell",
		Price = 4000,
		Only = "Career",
		Rounds = 24,
		Belt = 24,
		AmmoAttr = "Cell_TeslaGun",
		Mag = 4,
		Reload = 2.6,
		Cooldown = 1.5,
		Hold = 1.5,
		Charge = 0.6,
		Bolts = 5,
		Fan = 40,
		FanPitch = 5,
		Touch = 3.5,
		Range = 55,
		Damage = 2,
		HeadDamage = 2,
		CarDamage = 12,
		StunHit = 0.5,
		Noise = 300,
		Force = 14,
		Lift = 8,
		Length = 3.05,
		Kick = 1.4,
		OwnLight = true,
	},
	-- The prism laser. One beam to Split studs out, where it breaks into Rays rays over RayFan
	-- degrees either side (RayPitch up or down), each RayReach studs on: every ray is a round of
	-- Damage. Stopped before it breaks, the whole beam lands as Whole rays on what stopped it.
	{
		Id = "PrismLaser",
		Arsenal = "Prism",
		Built = "Scatter",
		HoldAs = "Rifle",
		Name = "PRISM",
		Title = "Prism laser",
		Icon = "🔆",
		Description = "A beam that breaks into six rays a few strides out. Close past the break most "
			.. "of them land on one target; further off they spread across a crowd. 8 shots a cell, "
			.. "64 a job.",
		Hint = "Click: a beam that breaks into six rays · hold: keeps firing · R: change the cell",
		Price = 3200,
		Only = "Career",
		Rounds = 64,
		Belt = 64,
		AmmoAttr = "Cell_PrismLaser",
		Mag = 8,
		Reload = 2.2,
		Cooldown = 0.6,
		Hold = 0.6,
		Split = 18,
		Rays = 6,
		RayFan = 15,
		RayPitch = 2.5,
		RayReach = 45,
		Whole = 3,
		Range = 63,
		Damage = 1,
		HeadDamage = 2,
		CarDamage = 4,
		StunHit = 0.3,
		Noise = 240,
		Force = 22,
		Lift = 10,
		Length = 3.15,
		Kick = 1.2,
		OwnLight = true,
	},
	-- The plasma caster. Bolts green bolts a click, BoltFan degrees apart, BoltSpeed studs a second
	-- for BoltLife seconds: slow enough to be walked out of, so lead what moves. Each bursts on what
	-- it meets: creatures within Burst studs take Damage at its middle (1 at its rim), people
	-- there are hit as by a round, a car it struck takes CarDamage, glass there breaks. It takes
	-- SelfShare of your own health (and a crewmate's) at its middle: not for close quarters.
	{
		Id = "PlasmaCaster",
		Arsenal = "Caster",
		Built = "Caster",
		HoldAs = "Rifle",
		Name = "CASTER",
		Title = "Plasma caster",
		Icon = "🟢",
		Description = "Three slow green bolts a pull, fanned out, each bursting where it lands. Good "
			.. "into a doorway or a pack; they can be walked out of, and a burst at your feet burns "
			.. "you too. 4 volleys a cell, 40 a job.",
		Hint = "Click: three bolts that burst · lead what moves · not at your feet · R: change the cell",
		Price = 3600,
		Only = "Career",
		Rounds = 40,
		Belt = 40,
		AmmoAttr = "Cell_PlasmaCaster",
		Mag = 4,
		Reload = 2.4,
		Cooldown = 1.1,
		Hold = 1.1,
		Bolts = 3,
		BoltFan = 9,
		BoltSpeed = 70,
		BoltLife = 1.5,
		Burst = 6,
		SelfShare = 0.08,
		Range = 105,
		Damage = 3,
		HeadDamage = 3,
		CarDamage = 20,
		StunHit = 0.5,
		Noise = 260,
		BurstNoise = 200,
		Force = 26,
		Lift = 12,
		Length = 2.5,
		Kick = 2,
		OwnLight = true,
	},
	-- The electric lance. A click and its head flares Charge seconds, then it strikes the nearest
	-- thing within Range studs in front of you (StrikeCone: the least the aim and the way to it
	-- agree): Damage to a creature (it staggers) or an officer (and he's knocked down), anyone else
	-- is knocked out, a car takes CarDamage. No bang: the quietest thing here that kills.
	{
		Id = "ElectricLance",
		Arsenal = "Lance",
		Built = "Lance",
		HoldAs = "FireStaff",
		Name = "LANCE",
		Title = "Electric lance",
		Icon = "🔱",
		Description = "A long shock lance. Its head flares, then it strikes what's in front of you: "
			.. "a hard hit that floors what it doesn't kill. You have to be close, and it's quiet. "
			.. "10 strikes a cell, 100 a job.",
		Hint = "Click: a strike at what's in front of you · close in · quiet · R: change the cell",
		Price = 2600,
		Only = "Career",
		Rounds = 100,
		Belt = 100,
		AmmoAttr = "Cell_ElectricLance",
		Mag = 10,
		Reload = 2,
		Cooldown = 0.9,
		Hold = 0.9,
		Charge = 0.25,
		StrikeCone = 0.5,
		Range = 9,
		Damage = 5,
		HeadDamage = 5,
		CarDamage = 20,
		StunHit = 1,
		Noise = 110,
		Force = 30,
		Lift = 14,
		Length = 4.6,
		Kick = 1,
		OwnLight = true,
	},
	-- The rocket launcher. One rocket a load, BoltSpeed studs a second for BoltLife seconds, straight.
	-- It goes off on the first thing it meets: a grenade's blast BlastScale times as wide
	-- (Grenades.explode: creatures, people, glass, safes, cars, and you if you're near), and
	-- CarDamage more to a car, a police car or the helicopter it struck.
	{
		Id = "RocketLauncher",
		Arsenal = "Rocket",
		Built = "Rocket",
		HoldAs = "NapalmLauncher",
		Name = "ROCKET",
		Title = "Rocket launcher",
		Icon = "🚀",
		Description = "One rocket, then a long reload. It flies straight and goes off on what it "
			.. "meets: a blast "
			.. (if ROCKET_BLAST >= 1.5
				then "twice as wide as a grenade's that takes the wall with it"
				else "wider than a grenade's")
			.. ", and the end of a car. Brings the helicopter down in two. Heavy. 8 rockets a job.",
		Hint = "Click: a rocket · "
			.. (if ROCKET_BLAST >= 1.5 then "keep well back" else "keep your distance")
			.. " · heavy · R: load the next",
		Price = 5500,
		Only = "Career",
		Rounds = 8,
		Belt = 8,
		AmmoAttr = "Cell_RocketLauncher",
		Mag = 1,
		Reload = 3.2,
		Cooldown = 1,
		Hold = 1,
		BoltSpeed = 95,
		BoltLife = 3,
		BlastScale = ROCKET_BLAST,
		Range = 285,
		Damage = 3,
		HeadDamage = 3,
		CarDamage = 150,
		StunHit = 2,
		Noise = 400,
		Force = 40,
		Lift = 20,
		Length = 3.5,
		Slow = 0.85,
		Kick = 3.5,
		OwnLight = true,
	},
	-- The plasma bomb launcher. A click charges it Charge seconds, the green round you growing the
	-- whole time (the police's takes 5: half that here, because nothing a player does gets him five
	-- seconds stood still in a fight, and it's still the longest wait of any weapon). Stand your
	-- ground: ChargeLeash studs from where you began and it's called off, the bomb kept. Then the
	-- bomb's lobbed at where you're looking (BombPace studs a second over the ground, falling at
	-- BombFall, Range studs at the most): a blast BlastRadius studs wide to a player (BlastCentre of
	-- your health at its middle falling to BlastEdge at its rim: it kills its own thrower), a
	-- grenade's to everything else that many times as wide; then green fire from FireWait seconds
	-- on, spreading in rings to FireReach studs by FireSpread seconds and out FireLife seconds after
	-- the blast (the game's own fire, lit green: creatures and people burn in it, cars cook, never a
	-- player).
	{
		Id = "PlasmaBomb",
		Arsenal = "Bomb",
		Built = "Bomb",
		HoldAs = "NapalmLauncher",
		Name = "P-BOMB",
		Title = "Plasma bomb launcher",
		Icon = "☢️",
		Description = (
			if BOMB_CHARGE_MOVING
				then "It charges a moment, the air round you glowing green, and you can keep moving while it does. Then one "
				else "Stand still while it charges and the ground round you glows green. Then one "
		)
			.. "bomb, lobbed where you're looking: a blast most of a street wide and green fire that "
			.. "spreads after it. It will kill you too. Heavy. 3 bombs a job.",
		Hint = (if BOMB_CHARGE_HOLD then "Hold click: " else "Click: ") .. (if BOMB_CHARGE_MOVING
			then "charge, on the move if you like"
			else "stand and charge") .. (if BOMB_CHARGE_HOLD
			then ", then a bomb where you look · let go early: called off"
			else ", then a bomb where you look") .. " · get well back · R: load the next",
		Price = 9000,
		Only = "Career",
		Rounds = 3,
		Belt = 3,
		AmmoAttr = "Cell_PlasmaBomb",
		Mag = 1,
		Reload = 6,
		Cooldown = 3.2,
		Hold = 3.2,
		Charge = 2.5,
		ChargeLeash = if BOMB_CHARGE_MOVING then nil else 5,
		ChargeHold = BOMB_CHARGE_HOLD,
		BombPace = 45,
		BombFall = 60,
		BombAirMin = 0.7,
		BombAirMax = 2.2,
		BlastRadius = 26,
		BlastCentre = 1.2,
		BlastEdge = 0.15,
		FireWait = 1.5,
		FireSpread = 11,
		FireReach = 38,
		FireLife = 35,
		Range = 90,
		Damage = 3,
		HeadDamage = 3,
		CarDamage = 200,
		StunHit = 2,
		Noise = 200,
		Force = 40,
		Lift = 20,
		Length = 2.85,
		Slow = 0.75,
		Kick = 4,
		OwnLight = true,
	},
	-- The laser minigun. The minigun's ways (the wind-up, two bolts a tick, the weight), in red
	-- light: more to a hit, a tighter cone, quieter, a shorter belt; and Burn of the bolts that land
	-- on a creature or a person set it alight BurnTime seconds (server/Flame's own burning).
	{
		Id = "LaserMinigun",
		Arsenal = "Laser",
		Built = "LaserMinigun",
		HoldAs = "Minigun",
		HoldNudge = Vector3.new(0.04, -0.14, -0.5), -- (its fins were a wall across your view)
		Name = "L-MINIGUN",
		Title = "Laser minigun",
		Icon = "🔴",
		Description = "The minigun in red light: hits harder, spreads less, and now and then sets "
			.. "what it hits alight. Hold to spin it up. Heavy: you walk slow with it. 800 bolts a job.",
		Hint = "Hold click: spin up, then red bolts · heavy · can set things alight",
		Price = 4800,
		Only = "Career",
		Rounds = 800,
		Belt = 800,
		AmmoAttr = "Cell_LaserMinigun",
		Auto = true,
		SpinUp = 0.6,
		Pellets = 2,
		Spread = 3,
		Cooldown = 0.07,
		Burn = 0.12,
		BurnTime = 1.5,
		Range = 200,
		Damage = 0.5,
		HeadDamage = 1,
		StunHit = 0.14,
		Noise = 380,
		NoiseGap = 0.25,
		Force = 14,
		Lift = 7,
		Length = 3.4,
		Slow = 0.72,
		FireSlow = 0.45,
		Kick = 0.4,
		OwnLight = true,
	},
	-- The laser auto rifle. The AK-47's pace in red light: a quarter more to a hit, further, no
	-- spread and half the noise, but from a cell that runs down (the AK-47 never does).
	{
		Id = "LaserRifle",
		Arsenal = "Laser",
		Built = "LaserRifle",
		HoldAs = "Rifle",
		Name = "L-RIFLE",
		Title = "Laser auto rifle",
		Icon = "🔺",
		Description = "Full auto in red light: hits harder than the AK-47, reaches further and "
			.. "carries half as far to the ear. Its cells run down. 40 bolts a cell, 400 a job.",
		Hint = "Hold click: full auto, red bolts · R: change the cell",
		Price = 2400,
		Only = "Career",
		Rounds = 400,
		Belt = 400,
		AmmoAttr = "Cell_LaserRifle",
		Mag = 40,
		Reload = 1.8,
		Auto = true,
		Cooldown = 0.11,
		Range = 260,
		Damage = 1.25,
		HeadDamage = 2.5,
		StunHit = 0.35,
		Noise = 220,
		Force = 30,
		Lift = 14,
		Length = 3.2,
		Kick = 0.9,
		OwnLight = true,
	},
}
-- 2026-12-14, the owner: "also ideally, we want the fire rate up on these". Every one of the
-- arsenal's guns ARSENAL_RATE times as fast: the seconds between two shots (Cooldown, and Hold with
-- the button down) and the seconds of a charge (the Tesla gun's, the lance's, the bomb launcher's)
-- are divided by it. The laser minigun, which already fires as often as a click is worth sending,
-- puts out that many times the bolts a tick instead (Pellets). Its spin-up, and what a shot does,
-- are as they were. 1: every rate as it was first built (the numbers in the rows above).
local ARSENAL_RATE = 2
for _, row in ARSENAL_GUNS do
	if row.SpinUp and row.Pellets then
		row.Pellets = math.max(1, math.floor(row.Pellets * ARSENAL_RATE + 0.5))
	else
		row.Cooldown /= ARSENAL_RATE
		if row.Hold then
			row.Hold /= ARSENAL_RATE
		end
		if row.Charge then
			row.Charge /= ARSENAL_RATE
		end
	end
end
-- 2026-12-15, the owner: "i think the laser rifle has a higher fire rate the the minigun, but i
-- like the laser rifle firerate, so increase the miniguns firerate to higher and more direction,
-- bigger spread", then: "i meant the laser minigun should be faster than the laser rifle". Held
-- down, a gun fires on the first frame its Cooldown is up (UI/Hotbar): at 60 frames a second the
-- laser auto rifle's 0.055 s is a bolt every 4 frames, 15 a second, and the laser minigun's 0.07
-- was a tick every 5, 12 a second. LASER_MINIGUN_FAST: a tick every 0.04 s (3 frames at 60: 20 a
-- second, 25 at the most on a faster screen), four bolts each as before, so 80 to 100 bolts a
-- second where it was 48 to 57; each bolt up to 5 degrees off the look (3 as built). What a bolt
-- does, the spin-up and the weight are as they were. And it holds as many seconds of that as it
-- did: 1,300 bolts (800) in cells of 650 (AmmoMag: Economy's AMMO gives it that in place of its
-- own 400). false: the row as it was. (The minigun's: Shared.Config's MINIGUN_FAST.)
local LASER_MINIGUN_FAST = true
if LASER_MINIGUN_FAST then
	for _, row in ARSENAL_GUNS do
		if row.Id == "LaserMinigun" then
			row.Cooldown = 0.04
			row.Spread = 5
			row.Rounds = 1300
			row.Belt = 1300
			row.AmmoMag = 650
			row.Description = (string.gsub(row.Description, "800 bolts", "1300 bolts"))
		end
	end
end
-- The plasma grenade: thrown as the grenade is (the same arc, fuse and hand), lit green, its blast
-- Scale times the grenade's in reach and in what it does to a creature (Grenades.explode's scale:
-- people dead within 14 studs, flat within 28; a creature 16 at its middle; you, 0.7 of your health
-- at its middle and something out to 24).
local ARSENAL_GRENADE = {
	id = "PlasmaGrenade",
	item = "CareerPlasmaGrenade",
	Scale = 2,
	pack = 2,
	price = 600,
	cap = 4,
}
-- What each shot breaks into (ARSENAL_SPLIT), by the gun's Id (the plasma grenade by its own). A
-- fragment is its parent's shot again, smaller: it lands through the same code, on a copy of the
-- parent's row with Share of its Damage, HeadDamage, CarDamage and StunHit and half its knock,
-- and it never breaks again. An officer without plate dies of a fragment as of any round; plate
-- takes the fragment's own Damage; a blast is a blast to plate, whatever its size.
local ARSENAL_SPLITS: { [string]: any } = {
	-- (These two only with SPLIT_LASERS: the owner turned the laser guns' fragments off.)
	-- The laser auto rifle: where a bolt lands on anything, Beams thinner beams leave that spot
	-- about the bolt's reflection off it (up to Fan degrees from it), Reach studs each or to the
	-- first thing, each a round of Share of the bolt's (0.5; 1 to the head). Never on its own
	-- shooter, nor again on what the bolt just struck.
	LaserRifle = { Beams = 3, Fan = 25, Reach = 40, Share = 0.4 },
	-- The laser minigun: the same of PerTick of the bolts that leave each tick (one in four at
	-- ARSENAL_RATE 2: the one that's drawn), a round of 0.25 each.
	LaserMinigun = { Beams = 2, Fan = 30, Reach = 40, Share = 0.5, PerTick = 1 },
	-- The prism laser: each ray breaks once more where it lands, and so does the whole beam
	-- landing short of its break: Beams beams in the ray's own colour, a round of 0.5 each.
	PrismLaser = { Beams = 2, Fan = 22, Reach = 20, Share = 0.5 },
	-- The plasma caster: a bolt's burst throws Shards shards, spread round the way out of what it
	-- struck (Cone degrees off it, tipped Up), at Speed studs a second falling at Fall. Each
	-- bursts on the first thing it meets or ReachMin to ReachMax studs on: Burst of the bolt's
	-- reach (3 studs), Share of its damage (1; a car 6.7; you, under 3% of your health at its
	-- middle).
	PlasmaCaster = {
		Shards = 4,
		Cone = 62,
		Up = 0.25,
		Speed = 42,
		Fall = 28,
		ReachMin = 10,
		ReachMax = 14,
		Burst = 0.5,
		Share = 1 / 3,
	},
	-- The plasma bomb launcher: its blast throws Bomblets bomblets out in a ring, each AirMin to
	-- AirMax seconds in the air (falling at Fall) to come down Out studs away (± OutSpread), where
	-- it goes off: a blast Radius studs wide to a player (Centre of your health at its middle,
	-- nothing at its rim), two thirds of a grenade's to everything else, Share of the bomb's
	-- CarDamage to a car it lands on (40), and no fire. Out + OutSpread + Radius is the bomb's
	-- own 26 studs: nothing of them reaches where the bomb didn't. The bomb's charged on the move
	-- now (BOMB_CHARGE_MOVING), so its thrower may be running at it: one who was clear of the
	-- bomb and runs in under them takes one bomblet's (a player a blast caught can't be caught
	-- again for 1.5 s, Career/Grenades' own grace: longer than they fly, so the bomb's own
	-- victims aren't theirs).
	PlasmaBomb = {
		Bomblets = 6,
		Out = 16,
		OutSpread = 2,
		AirMin = 0.85,
		AirMax = 1.25,
		Fall = 60,
		Radius = 8,
		Centre = 0.45,
		Share = 0.2,
	},
	-- The plasma grenade, a cluster: its blast throws Charges charges out Out studs (± OutSpread),
	-- AirMin to AirMax seconds in the air, and each goes off where it lands as a plasma grenade
	-- Scale the size (a player reached to 7 studs: all of it inside the grenade's own 24).
	PlasmaGrenade = { Charges = 4, Out = 10, OutSpread = 2, AirMin = 0.55, AirMax = 0.8, Fall = 60, Scale = 0.6 },
	-- The Tesla gun (2026-12-14, the owner: "break apart into multiple parts like the caster as
	-- well"): each bolt of a discharge forks into Arcs arcs, at the first thing it struck or, with
	-- nothing struck, where it ended (a wall, a car, the end of its range). An arc jumps to the
	-- nearest thing within Reach studs that this discharge hasn't struck yet and that no wall
	-- hides (a creature, the teacher, a person, a car) and strikes it as a bolt does, at Share of
	-- the bolt's numbers: a creature 1 and its stagger, a car 6; a person is off their feet all
	-- the same, and an officer loses the point a bolt takes. With nothing in reach it flies off
	-- any way and dies out. The bolt itself goes on as it did, and an arc never forks.
	TeslaGun = { Arcs = 3, Reach = 18, Share = 0.5 },
}
if not SPLIT_LASERS then
	ARSENAL_SPLITS.LaserRifle = nil
	ARSENAL_SPLITS.LaserMinigun = nil
end
-- The Tesla gun gone wild (TESLA_WILD): what's laid over its row, and what each was.
local TESLA_WILDER = {
	Wild = true, -- (side bolts off the knees, and client Career/ArsenalTesla's drawing of it all)
	Range = 110, -- studs a bolt goes (55)
	Bolts = 7, -- bolts a discharge (5)
	Fan = 56, -- degrees either side of the aim they're fanned over (40)...
	FanLoose = 15, -- ...each as far as this off its even place in the fan (5)
	FanPitch = 6, -- degrees up or down (5)
	Legs = 6, -- straight stretches to a bolt, a knee between two (3)
	Knee = 34, -- degrees a knee may turn a stretch off the bolt's line (22)...
	KneePitch = 7, -- ...and tip it up or down (4)
	Branch = 0.45, -- the chance a knee throws a side bolt (none did)...
	BranchMin = 8, -- ...this many studs long at the least...
	BranchMax = 17, -- ...and at the most...
	BranchYawMin = 35, -- ...turned this many degrees off the bolt, to either side, at the least...
	BranchYawMax = 80, -- ...and at the most...
	BranchPitch = 14, -- ...and tipped up or down as far as this
	Crack = 1.7, -- the flash and the crack at the muzzle, times an officer's gun's
}
if TESLA_WILD then
	for _, row in ARSENAL_GUNS do
		if row.Id == "TeslaGun" then
			for key, value in TESLA_WILDER do
				row[key] = value
			end
		end
	end
end
-- The Tesla gun's two ways (TESLA_TAP): what's laid over its row, after the rate pass above (these
-- are the numbers as played). `Tap` is what a click's one bolt is, over the row's own (server
-- Career/Arsenal's `tesla` reads a row: this is one laid over it for that bolt).
local TESLA_TAPS = {
	Cooldown = 0.2, -- seconds between two bolts (a discharge's was 0.75)
	Hold = math.huge, -- (held down it never repeats: Config.holdGap)
	ChargeUp = 0.8, -- seconds the button's down before the discharge is ready
	BurstCost = 3, -- rounds of the cell a discharge takes, over the click's own one
	Mag = 12, -- bolts a cell (4 discharges: three discharges now, or twelve bolts)
	Rounds = 72, -- ...and a job (24)
	Belt = 72,
	Tap = {
		Quick = true,
		Bolts = 1,
		Fan = 0,
		FanLoose = 1.5, -- degrees off your aim it may leave
		FanPitch = 1,
		Legs = 5, -- (a discharge's bolt: 6)
		Knee = 8, -- degrees a knee may turn it (34: it has to get where you aimed it)
		KneePitch = 3,
		Branch = 0.3, -- the chance a knee throws a side bolt (0.45)
		Crack = 0.8, -- the flash and the crack at the muzzle, times an officer's gun's (1.7)
		Kick = 0.5, -- degrees the view kicks (1.4)
	},
	Description = "A coil that throws lightning. A click: one bolt down your aim, as fast as you "
		.. "click. Hold the click till the coil's full and let go: lightning every way in front of "
		.. "you. It hurts a little and puts whatever it touches on the floor a moment: creatures "
		.. "stagger, people drop. 12 bolts a cell, a discharge four of them, 72 a job.",
	Hint = "Click: a bolt · hold till it's full, let go: lightning all round your aim · R: change the cell",
}
if TESLA_TAP then
	for _, row in ARSENAL_GUNS do
		if row.Id == "TeslaGun" then
			for key, value in TESLA_TAPS do
				row[key] = value
			end
			row.Charge = nil -- (no beat before the click's bolt: the charge is the hold)
		end
	end
end
-- The discharge growing out of the coil (TESLA_GROW; a wild discharge's only: it's client
-- Career/ArsenalTesla that draws it): studs a second its front runs out from the muzzle.
local TESLA_GROWS = 300
if TESLA_GROW and TESLA_WILD then
	for _, row in ARSENAL_GUNS do
		if row.Id == "TeslaGun" then
			row.Grow = TESLA_GROWS
			if row.Tap then
				row.Tap.Grow = false -- (a click's one bolt: whole at once)
			end
		end
	end
end
if not ARSENAL then
	ARSENAL_GUNS = {}
end

-- The orbital strike (2026-12-15, the owner: "great, another weapon you can add to game, is an
-- orbit strike, so its like one of those hand switches you hold with like a big red button and
-- antenna, and while holding it, you see a vertical dashed line where you're aiming, so it can go
-- on top of objects in the game, and when you confirm your selection and press, in 3 seconds, a
-- massive building level explosion comes down and destroys it, like a mega bomb, so you buy the
-- controllers, and each orbital strike "ammo" costs 10k each, the controller itself costs 50k";
-- then of the strikes: "okay nevermind, make the orbital strike beacon cost like 2k instead of
-- 10k each"). A hand-held trigger box, one hand: with it out you see where a strike would come
-- down (a dashed line from the sky to the top of whatever your crosshair is on, and a ring as
-- wide as the blast: client Career/Orbit, yours alone), a click calls it there, and ORBIT.Delay
-- seconds on it lands: everything in ORBIT.Radius is hit as by a blast (Career/Grenades.explode:
-- you and your crew too), and the building under it is torn down (Career/Demolish.blast, in
-- waves). Server and client Career/Orbit; the prices are Shared.Economy's Orbit.
-- It's a gun row as the arsenal's are (ORBIT_ROW, under the numbers), so the store, the save, a
-- tester's kit, the "Bring tonight" box, the hotbar and the town brawl are the game's own: sold
-- on the WEAPONS page, its beacons on the rounds rows (one an order, ×10 and ×100 with the free
-- ones on top as any rounds), counted on its square, what's left saved with the gun and the
-- truck's reserve.
-- `false`: none of it exists: no row, no store line, nothing in any kit or on any hotbar, no
-- line of server or client Career/Orbit runs, and `night career orbit` says so.
local ORBITAL_STRIKE = true
-- THE SWITCH (2026-12-18, the owner: "also the orbitals should be spammable"). A strike may be
-- called as fast as the button can be pressed: ORBIT.Cooldown is a click's own gap, on a job and
-- in the town brawl alike, and the brawl's long wait for one fighter is gone (BrawlCooldown 0:
-- server Career/Orbit sets no wait and the client's "can't" look never comes on for it). Each is
-- still one click (held down it doesn't repeat), one beacon on a job, and lands Delay seconds
-- after its own call, so a run of them comes down as a run. `false`: 1.5 s between two calls on
-- a job and 30 s for one fighter in the brawl, as it was.
local ORBIT_SPAM = true
local BASE_YARD = { x0 = 4700, x1 = 4850, z0 = 715, z1 = 835 } -- (base camp's fenced yard: BaseYard below)
local ORBIT = {
	Id = "OrbitalStrike",
	-- The call.
	Delay = 3, -- seconds from the click to the blast ("in 3 seconds")
	Range = 500, -- studs down your aim the spot may be
	Inset = 2, -- studs past a wall's face the mark is taken: onto what the wall is part of
	CantAt = 140, -- studs down an aim that meets nothing the red "can't" line stands at (near enough to read)
	TopReach = 400, -- studs over that spot its top is looked for from: the mark's on the highest thing there
	BaseClear = 70, -- studs from base camp's yard no strike comes down
	-- (ORBIT_SPAM: 0.2 and none. Without it 1.5, and 30 in the brawl.)
	Cooldown = if ORBIT_SPAM then 0.2 else 1.5, -- seconds between two calls (the next may be called before the last lands)
	BrawlCooldown = if ORBIT_SPAM then 0 else 30, -- seconds more between two calls for one fighter in the town brawl (endless there; 0: none)
	-- The blast: a grenade's (Career/Grenades.explode), Radius studs to a player where a grenade's
	-- is 12, so every reach of it that many times as wide: creatures hurt and people flat within
	-- 52, people dead within 26, glass within 60, safes blown within 22.
	Radius = 45, -- studs to a player: the ring you aim with
	-- (Share: 2 till 2026-12-15, and a wall between is 0.4 of it as in any blast: 17 studs off
	-- inside the truck's box you kept 48 of 100 while the house beside it came down. At 4, dead
	-- within 35 studs in the open and within 17 behind a wall; at the rim, a fifth of your health.)
	Share = 4, -- of a player's health at its middle...
	Edge = 0.2, -- ...falling to this at its rim (a wall between: 0.4 of either)
	Lift = 4, -- studs over the ground under the mark the blast is centred (things fly up and out)
	Tall = 30, -- studs over that the mark may be before there's a second blast, up where it struck (a tall place)
	CarReach = 45, -- studs: a car, a police car, a pump or the helicopter this near takes...
	-- ...this much at the middle, falling to none at CarReach. A car has 100 (gone inside 40 studs),
	-- a rusty one 60 (inside 42), the helicopter 300 (inside 30), a police SUV 500 (inside 20).
	CarDamage = 900,
	-- The building: Career/Demolish.blast at the middle, DemolishWaves times DemolishGap seconds
	-- apart, each tearing the nearest DemolishCap parts within DemolishRadius loose (a long part,
	-- a roof plane, within 0.7 of that), flung DemolishForce times as hard as a fireball flings.
	-- (A house is 320 to 620 parts and all of it goes. The apartments, 1,600 that can move: one
	-- strike takes its middle and its top floors, a second the rest. More waves take more at once
	-- and cost the server more: the figures are in the docs, 2026-12-15.)
	DemolishRadius = 56,
	DemolishCap = 170,
	DemolishWaves = 7,
	DemolishGap = 0.12,
	DemolishForce = 1.5,
	-- What's seen and heard (client Career/Orbit).
	Sky = 380, -- studs over the mark the line, the glow and the shaft start
	Shaft = 0.22, -- seconds the shaft takes to come down, the last of the Delay
	ShakeReach = 420, -- studs: the camera shakes inside this, most at the middle
	Shake = 0.06, -- radians at the middle, on top of the blast's own (a grenade beside you: 0.1)
	Scorch = 90, -- seconds the burn stays on the ground
	Column = 14, -- seconds the smoke goes on rising
	-- (How loud each of its own sounds is, Sound.Volume. The boom itself is the blast's, Career/
	-- Grenades' "CareerBlast" at its 1.6: Boom is the low one laid under it.)
	Volume = { Beep = 0.4, Tone = 0.3, Shaft = 0.6, Boom = 0.9, Rumble = 0.6, Press = 0.6, No = 0.45 },
}
-- Where a strike called from `from` down `look` (a unit vector) comes down: the first thing on
-- that line within Range (`ignore`: the caller's own body; somebody else's stops it), then the
-- top of whatever is highest at that spot (bodies passed through): "so it can go on top of
-- objects in the game". A wall struck: a little way in past its face, so it's the roof over it
-- and not the lawn in front. Nothing you can't see or walk into counts on either line (a
-- trigger, an unseen wall). Returns the mark, or nil and why not: "sky" (nothing on the line in
-- range), "base" (too near base camp). One rule for the server (it decides) and the client's
-- line (what you see).
local function orbitBody(inst: Instance): Model?
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:FindFirstChildOfClass("Humanoid") then
			return m
		end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end
-- An unseen part still stands for something when it's the hull of a thing that shows: a car's
-- body is a mesh no ray finds, inside an unseen box that stops them.
local function orbitHull(part: BasePart): boolean
	local m = part.Parent
	if not (part.CanCollide and m and m:IsA("Model")) then
		return false
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			return true
		end
	end
	return false
end
local orbitParams = RaycastParams.new()
orbitParams.FilterType = Enum.RaycastFilterType.Exclude
orbitParams.RespectCanCollide = true
orbitParams.IgnoreWater = true
local function orbitCast(from: Vector3, way: Vector3, skip: { Instance }, bodies: boolean): RaycastResult?
	for _ = 1, 8 do
		orbitParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(from, way, orbitParams)
		if not hit then
			return nil
		end
		local body = orbitBody(hit.Instance)
		if body then
			if bodies then
				return hit
			end
			table.insert(skip, body) -- (somebody stood there: what they stand on, or what's over them)
		elseif hit.Instance:IsA("BasePart") and hit.Instance.Transparency >= 0.95 and not orbitHull(hit.Instance) then
			table.insert(skip, hit.Instance) -- (unseen: no wall to this)
		else
			return hit
		end
	end
	return nil
end
local function orbitTop(at: Vector3, skip: { Instance }): Vector3
	local top =
		orbitCast(Vector3.new(at.X, at.Y + ORBIT.TopReach, at.Z), Vector3.new(0, -(ORBIT.TopReach + 6), 0), skip, false)
	return if top then top.Position else at -- (nothing found over it: where the line struck)
end
local function orbitMark(from: Vector3, look: Vector3, ignore: { Instance }): (Vector3?, string?, Vector3?)
	local skip = table.clone(ignore)
	local hit = orbitCast(from, look * ORBIT.Range, skip, true)
	if not hit then
		-- (The third value, a refusal's: where the "can't" look stands. Here: under your aim, CantAt
		-- studs down it, where a red line can be read; Range away it's a thread.)
		local far = from + look * ORBIT.CantAt
		local under = orbitCast(far, Vector3.new(0, -(ORBIT.TopReach + 6), 0), skip, false)
		return nil, "sky", if under then orbitTop(under.Position, skip) else nil
	end
	local at = hit.Position
	if math.abs(hit.Normal.Y) < 0.5 and not orbitBody(hit.Instance) then
		local inward = Vector3.new(-hit.Normal.X, 0, -hit.Normal.Z)
		if inward.Magnitude > 0.01 then
			at += inward.Unit * ORBIT.Inset
		end
	end
	local mark = orbitTop(at, skip)
	local pad = ORBIT.BaseClear
	if
		mark.X > BASE_YARD.x0 - pad
		and mark.X < BASE_YARD.x1 + pad
		and mark.Z > BASE_YARD.z0 - pad
		and mark.Z < BASE_YARD.z1 + pad
	then
		return nil, "base", mark
	end
	return mark, nil, nil
end
-- Its row: one of Config.Guns' (the arsenal's fields; `Arsenal = "Orbit"` hands its click to
-- server and client Career/Orbit). No magazine and no reload: a click is a strike, Cooldown apart.
-- OwnBox: what Shared.Economy's AMMO sells for it in place of a box sized by a rate of fire (one
-- beacon an order at the owner's price), and Loaded: how many it's bought with. Belt: what it
-- carries; the rest wait in the truck, as any rounds do.
local ORBIT_ROW = {
	Id = ORBIT.Id,
	Arsenal = "Orbit",
	Name = "ORBITAL",
	Title = "Orbital strike controller",
	Icon = "📡",
	Description = string.format(
		"A trigger box with a red button and an aerial. Aim it and a dashed line shows where the "
			.. "strike will come down, on top of whatever is there; press, and %d seconds later it "
			.. "does: it takes a whole house with it, and you if you are still near. Each strike uses "
			.. "up one beacon. Comes with %d; it carries %d.",
		ORBIT.Delay,
		Economy.Orbit.ComesWith,
		Economy.Orbit.Carry
	),
	Hint = string.format("Aim: the line is where it lands · Click: call it · %d s · get clear", ORBIT.Delay),
	Price = Economy.Orbit.Controller,
	Only = "Career",
	Rounds = Economy.Orbit.ComesWith,
	Loaded = Economy.Orbit.ComesWith,
	Belt = Economy.Orbit.Carry,
	AmmoAttr = "Cell_OrbitalStrike",
	OwnBox = { Count = 1, Price = Economy.Orbit.Beacon },
	-- (What the store's row for its beacons says, in place of "ammo", "shots" and "rounds".)
	AmmoTitle = "Orbital strike beacon",
	AmmoLine = string.format(
		"One beacon is one strike. The controller carries %d; the rest wait in the truck and fill "
			.. "it at base, at a job's start and here.",
		Economy.Orbit.Carry
	),
	AmmoUnit = { "beacon", "beacons" },
	AmmoModel = ORBIT.Id .. "Beacon", -- (its picture there: ReplicatedStorage.ItemModels', server Career/Orbit's)
	TestEndless = true, -- (a tester's never runs out: Config.endless)
	Cooldown = ORBIT.Cooldown,
	Hold = math.huge, -- (held down it never repeats: Config.holdGap)
	Range = ORBIT.Range,
	Damage = 0,
	HeadDamage = 0,
	CarDamage = ORBIT.CarDamage,
	StunHit = 0,
	Noise = 0, -- (the call is a click: what's heard is the blast, Career/Grenades' own)
	Force = 0,
	Lift = 0,
	Length = 1.5,
	Kick = 0.6,
	OwnLight = true,
}
local ORBIT_ROWS: { any } = if ORBITAL_STRIKE then { ORBIT_ROW } else {}
-- SHOTGUN_FOR_SALE (2026-12-18, the owner: "also you should be able to buy the shotgun as
-- something as well, cheaper than the ak47 i'd imagine"; armed homeowners carry one since the
-- same day, Career/HomeGuns). true: a pump shotgun is sold at the base computer between the
-- pistol and the AK-47 (Shared.Economy: $15,000 on the owner's scale, $3,000 at the easy
-- prices), kept for good as any gun is, on the hotbar after the AK-47. One of Config.Guns' rows
-- (Config takes it in with GunRows, After its neighbour), fired by server/Gun and client/Gun:
--   Shot      pellets a shell: one click takes one shell from the magazine and throws this many
--             rounds, each up to Spread degrees off the aim and each a round to whatever it hits
--   Falloff   a pellet's Damage, HeadDamage and StunHit are whole out to Near studs, fall evenly
--             to Least of themselves at Far, and stay there to Range
--   Pump      seconds after a shot that its action is worked (the slide back and home, a click
--             and a clack): for show, the pace is the Cooldown's and the Hold's (one a second)
-- Close up all eight pellets land (12 off an officer's plate, 24 to the helmet: an AK-47 round
-- is 1 and a pistol's 2); at 60 studs the pattern is 9 studs across and a pellet that does land
-- takes 0.3. An officer with no plate, a guard and a resident take a pellet as any round.
-- `false`: no such gun: no row, no store line, no square, nothing in any kit or record.
local SHOTGUN_FOR_SALE = true
local SHOTGUN_ROW = {
	Id = "Shotgun",
	After = "Rifle", -- (where Config puts it among the guns: the store is by price whatever this says)
	HoldAs = "Rifle",
	Name = "SHOTGUN",
	Title = "Pump shotgun",
	Icon = "💥",
	Description = "A pump shotgun with a walnut stock. Eight pellets a shell: up close nothing hits "
		.. "harder, across a street it only stings. 6 shells in the tube, one shot a second. Loud.",
	Hint = "Click: fire, then it pumps · strong up close, weak far off · R: reload · LOUD",
	Price = 200, -- (on the pistol's 120 and the AK-47's 400: Shared.Economy lays its own over it)
	Only = "Career",
	Rounds = 6,
	Mag = 6,
	Reload = 2.6,
	Shot = 8,
	Spread = 4.5,
	Falloff = { Near = 12, Far = 60, Least = 0.2 },
	Pump = 0.28,
	Cooldown = 0.9,
	Hold = 1,
	Range = 90,
	Damage = 1.5,
	HeadDamage = 3,
	StunHit = 0.25, -- (a close blast is the pistol's two hits: it stuns the teacher)
	Noise = 380,
	Force = 46,
	Lift = 24,
	Length = 3.3,
	Sound = "PistolShot", -- (the homeowner's report: the pistol's clip, pitched down)
	SoundEnd = 1.6,
	Pitch = 0.72,
	Volume = 1,
	Kick = 4.2,
}
local SHOTGUN_ROWS: { any } = if SHOTGUN_FOR_SALE then { SHOTGUN_ROW } else {}
-- (Every gun row of this night's own, for Config: the arsenal's, then the controller.)
local NIGHT_GUNS: { any } = table.clone(ARSENAL_GUNS)
for _, row in ORBIT_ROWS do
	table.insert(NIGHT_GUNS, row)
end
-- (...and every row Config takes in: those, and the shotgun's. Not one of NIGHT_GUNS: it sits by
-- the AK-47, not after everything else on the hotbar.)
local GUN_ROWS: { any } = table.clone(NIGHT_GUNS)
for _, row in SHOTGUN_ROWS do
	table.insert(GUN_ROWS, row)
end

-- A (phase 2): the gear sold at the base computer (server Career/Upgrades, client Career/Session).
-- An order is one of the thing, into your kit; it's yours till it's lost on a job, then you order
-- another. Saved with the upgrade levels (server Data's Career record).
-- Player attributes (the server writes them; they replicate):
--   CareerTool_<Id>   true once an ability or a tool is yours
--   CareerCount_<Id>  how many of a consumable you have (nil at none), at most its `cap`
--   CareerKit_<Id>    a "Bring tonight" toggle (a tool, the flashlight, the bat, a gun): false =
--                     left at base (true or nil: brought). Saved.
--   CareerLost_<Id>   the flashlight or the bat (yours on every other night) lost on a job: gone in
--                     career mode till it's bought again ("basic" below). Saved.
--   CareerOut_<Id>    dropped tonight (server Career/Storage): out of your inventory till it's picked
--                     up again; at 7 AM it's yours again if it's in the truck, gone for good if not.
--                     Never saved: leaving mid-job, you keep it.
-- Two inventories (2026-12-12): the kit, what you buy and bring (the hotbar; kitList below: the
-- flashlight, not with the headlamp on (CareerHeadlamp), the bat, each gun, each tool, and the
-- pouch, all the consumables together, while you have any; the lockpick, the perks and the trolls
-- aren't listed), takes no room in the loot bag (bagSize below: what you steal, nothing else).
-- The computer's "Bring tonight" boxes still say what comes along. `hotbar` names its Items entry
-- (equipped and clicked).
-- What's bought is yours for good (2026-12-15, the owner, settling the Robux prices: "also players
-- cant sell their weapons, they buy it, and unlock it forever, so they can buy two 99 robux items,
-- sell them each for 50k and dupe the system to get a 100k item"). Nothing bought was ever sold
-- (dropped gear is worth nothing at the crate). Then: "actually, just make it so they cant drop the
-- weapons or gear in the game". true: no weapon and no gear can be put down at all (`droppable`
-- below, which the inventory's DROP, the X key and server Career/Storage all ask: loot is still
-- dropped as ever). And should a piece ever be out all the same, it is never lost or handed on
-- (Storage): at 7 AM it's back in its owner's kit, and nobody can take what's somebody else's.
-- `false`: gear is dropped as before, left out it's gone for good, and whoever picks it up owns it.
local GEAR_FOREVER = true
local GEAR = {
	{
		-- (Basic: always yours on every other night. On a job it can be dropped, and lost.)
		id = "Flashlight",
		kind = "basic",
		hotbar = "Flashlight",
		name = "Flashlight",
		desc = if GEAR_FOREVER
			then "A wind-up torch."
			else "A wind-up torch. Lose it on a job and you'll need another.",
		price = 25,
	},
	{
		id = "Bat",
		kind = "basic",
		hotbar = "Bat",
		name = "Bat",
		desc = if GEAR_FOREVER
			then "Old wood, taped at the grip."
			else "Old wood, taped at the grip. Lose it on a job and you'll need another.",
		price = 40,
	},
	{
		id = "Lockpick",
		kind = "ability",
		name = "Lockpick",
		desc = "Hold E on a locked door: quiet, a few seconds. Always on you.",
		price = 250,
	},
	{
		id = "Crowbar",
		kind = "tool",
		name = "Crowbar",
		desc = "Hold E on boarded doors and windows to pry the boards off.",
		price = 200,
	},
	{
		id = "WindowCutter",
		kind = "tool",
		name = "Window cutter",
		desc = "Hold E on a pane: it comes out clean, no glass noise.",
		price = 300,
	},
	{
		id = "Blowtorch",
		kind = "tool",
		name = "Blowtorch",
		desc = "Hold E on a safe to cut it open. Bright, and heard.",
		price = 450,
	},
	{
		id = "Axe",
		kind = "tool",
		hotbar = "CareerAxe",
		name = "Fire axe",
		desc = "Breaks a door down in one blow, and chops walls, fences and furniture apart a bite at "
			.. "a time. Loud.",
		price = 350,
	},
	{
		-- (Calls cave creeps up on your side: server Career/SpellBook, client Career/SpellBook.)
		id = "SpellBook",
		kind = "tool",
		hotbar = "CareerSpellBook",
		name = "Spell book",
		desc = "Click: something climbs up out of the ash and follows you, ten at most. Aim at "
			.. "someone and click: they all go for them. Hit one to send it back.",
		price = 1200,
	},
	{
		-- (Ridden on a job: server Career/Scooter builds it under your feet, client Career/Scooter
		-- drives it. Faster than the car, no trunk.)
		id = "Scooter",
		kind = "tool",
		hotbar = "CareerScooter",
		name = "Electric scooter",
		desc = "Folds flat at your side. Click to ride: faster than the car, but no trunk"
			.. SCOOTER_GUN_DESC
			.. ". Space jumps; "
			.. (
				if SCOOTER_TRICKS_SIMPLE and SCOOTER_TRICK_CHAIN
					then "Space again in the air is a trick: a spin, or a backflip first off something high. Space again mid-trick goes into the other one."
					elseif
						SCOOTER_TRICKS_SIMPLE
					then "Space again in the air is a trick: a spin, or a backflip first off something high."
					else "in the air Space again, Q, Z or R tries a trick. Land it clean or you're thrown."
			),
		price = 750,
	},
	{
		-- (Runs a stolen card anywhere: server Career/Hacker. `needs`: only on sale once you've
		-- the Hacking perk (gearNeeds below; server Career/Upgrades.buyGear holds to it).
		-- SKIMMER_PERK, the top: an ability, always on you and never in your hand; `perk`: the
		-- store lists it with the upgrades, after the one it needs. The id's the same either way.)
		id = "Skimmer",
		kind = if SKIMMER_PERK then "ability" else "tool",
		hotbar = if SKIMMER_PERK then nil else "CareerSkimmer",
		perk = if SKIMMER_PERK then true else nil,
		name = "Card skimmer",
		desc = if SKIMMER_PERK
			then "A card reader that lives in your pocket. Stand still a moment with a stolen card in "
				.. "your bag and it runs the best one you know how to, a few seconds: the money "
				.. "comes out as cash. Nothing to hold, nothing to press."
			else "A pocket card reader. Click: it runs the best card in your bag you know how to, "
				.. "a few seconds standing still. The money comes out as cash.",
		price = 250,
		needs = { upgrade = "Hacker", level = 1 },
	},
	{
		id = "Grenade",
		kind = "consumable",
		hotbar = "CareerGrenade",
		name = "Grenades",
		desc = "Hold click to aim, let go to throw. Breaks windows.",
		pack = 3, -- (`price` buys a pack; fewer when that's all that fits under `cap`, for less)
		price = 120,
		cap = 9,
	},
	{
		-- C (phase 2d): thrown like a grenade; a thick cloud where it lands (server Career/Grenades).
		id = "SmokeBomb",
		kind = "consumable",
		hotbar = "CareerSmokeBomb",
		name = "Smoke bombs",
		desc = "Thrown like a grenade: a thick cloud for a while. Shots at you mostly miss in it.",
		pack = 2,
		price = 100,
		cap = 6,
	},
	{
		-- (Phase 2e: thrown like a grenade; fire where it breaks, a minute (server Career/Arms).)
		id = "Molotov",
		kind = "consumable",
		hotbar = "CareerMolotov",
		name = "Molotovs",
		desc = "A bottle of fuel and a lit rag. Hold click to aim, let go to throw: fire where it "
			.. "breaks, for a minute. Breaks windows.",
		pack = 3,
		price = 150,
		cap = 9,
	},
	{
		id = "ZipTie",
		kind = "consumable",
		name = "Zip ties",
		desc = "Hold E on someone down or cowering: they stay put.",
		pack = 5,
		price = 50,
		cap = 20,
	},
	{
		id = "Medkit",
		kind = "consumable",
		hotbar = "CareerMedkit",
		name = "Medkit",
		desc = "Hold E on a downed friend to get them up, or use it on yourself when hit.",
		pack = 1,
		price = 150,
		cap = 3,
	},
	{
		-- (The nitrogen: a breath is three minutes (TONIC below; server Career/Handling takes it).)
		id = "NebulaTonic",
		kind = "consumable",
		hotbar = "CareerNebulaTonic",
		name = "100% Nitrogen",
		desc = "A frosted vial of nitrogen, venting cold. One breath: three minutes of long strides and high "
			.. "jumps, any weight lifted, rounds shrugged off.",
		pack = 5,
		price = 180,
		cap = 10,
	},
	{
		-- (100% oxygen: a canister is OXYGEN.Time in the air (OXYGEN below; server Career/Oxygen
		-- takes the breath and throws the fire, client Career/Oxygen flies). The dearest thing here.)
		id = "Oxygen",
		kind = "consumable",
		hotbar = "CareerOxygen",
		name = "100% Oxygen",
		desc = "A medical cylinder and a mask. One breath and your feet leave the ground: forty-five "
			.. "seconds of flight wherever you look, and fire from your fingertips that blows things "
			.. "apart, houses too.",
		pack = 5, -- (as many as the nitrogen's)
		price = 2500,
		cap = 10,
	},
}

-- 100% oxygen's flight (server Career/Oxygen, client Career/Oxygen; server Career/Body reads it).
-- Player attributes (the server writes them): CareerOxygenUntil = the server time it runs out (a
-- breath while it's on starts Time again, never more); CareerOxygenAt = when the breath was taken
-- (your feet leave the ground Breath seconds later).
local OXYGEN = {
	Time = 45, -- seconds a canister, in the air
	Breath = 1.4, -- the mask on and the long breath in, first
	Speed = 110, -- studs/s flat out, along your look (up and down too)
	Rise = 55, -- studs/s straight up or down (Space / C)
	Ramp = 0.55, -- seconds to full speed
	Ceiling = 500, -- studs over the ground under you
	Warn = 6, -- the last seconds: laboured breaths, the edges grey, and you're brought down
	-- The fireballs (2026-12-13, the user's call: an explosion, a much bigger one, spammed, and as
	-- far as it'll go. Before: Cooldown 0.45, ClickGap 0.12, BoltSpeed 230, Range 650, Blast 1.1,
	-- DemolishRadius 13, and one to three ordinary fire patches.)
	Cooldown = 0.16, -- seconds between fireballs, the click held down (six a second)
	ClickGap = 0.1, -- seconds between fireballs, clicked (spam it)
	BoltSpeed = 320, -- studs/s
	-- (It flies straight: the range is all that stops it. 3000 reaches the ground from the Ceiling
	-- at any slant down to 10°, and crosses the town corner to corner; 9.4 s in the air at the most.)
	Range = 3000, -- studs a fireball flies (fireReach below stops it at the town's edge)
	Blast = 2.5, -- × a grenade's blast where it lands (a car going up is 2.2: nothing's bigger)
	FireRadius = 12, -- studs of ground left burning round it (server/Flame: a pool of fire)
	DemolishRadius = 20, -- studs of a house torn loose round it (server Career/Demolish)
	DemolishParts = 90, -- ...and how many parts of it, a fireball, at the most (Demolish's own: 60)
}

-- Fire thrown a long way (the fireballs', the fire staff's bolts) stops FIRE_PAD past the night's
-- own ground (x 3000..5000, z ±1000: Origin ± 1000), so none of it comes down on another night's
-- map: how far a shot from `from` along `look` (a unit vector) may run, `range` at the most.
-- Thrown from anywhere else (the lobby), FIRE_AWAY: about what a bolt flew before it flew this far.
local TOWN = { x0 = 3000, x1 = 5000, z0 = -1000, z1 = 1000 }
local FIRE_PAD = 120
local FIRE_AWAY = 200
local function fireReach(from: Vector3, look: Vector3, range: number): number
	local x0, x1 = TOWN.x0 - FIRE_PAD, TOWN.x1 + FIRE_PAD
	local z0, z1 = TOWN.z0 - FIRE_PAD, TOWN.z1 + FIRE_PAD
	if from.X < x0 or from.X > x1 or from.Z < z0 or from.Z > z1 then
		return math.min(range, FIRE_AWAY)
	end
	local reach = range
	if look.X > 1e-4 then
		reach = math.min(reach, (x1 - from.X) / look.X)
	elseif look.X < -1e-4 then
		reach = math.min(reach, (x0 - from.X) / look.X)
	end
	if look.Z > 1e-4 then
		reach = math.min(reach, (z1 - from.Z) / look.Z)
	elseif look.Z < -1e-4 then
		reach = math.min(reach, (z0 - from.Z) / look.Z)
	end
	return math.max(reach, 1)
end

-- The low tiers' tasers (2026-12-14, the owner: "level one and two cops should also have tasers
-- that they can switch to at close range to stun you so they can cuff you"). Every officer of
-- tiers 1 and 2 (the patrol, the station's, SWAT) carries one on his left hip beside his gun;
-- within a few strides of the one he's after, on foot and in his sight, the gun goes away and
-- the taser comes out; a tell, two wires, and whoever they land on lies limp long enough to be
-- cuffed. All of it is server Career/Taser (its numbers are at that file's top; the hooks are
-- Career/CopTiers' and Career/Armed's) and client Career/Taser (what it looks and sounds like).
-- `false`: no officer carries one and nothing of it runs: the police exactly as they were.
local POLICE_TASERS = true

-- The station's helicopter, stolen and flown (2026-12-14, the owner: "somewhere in the police
-- station there's a key to it, so you can rob the helicopter and fly it around, if you crash it
-- into a building tho it explodes, once you steal the helicopter for the first time, it now
-- becomes an available starter vehicle for your missions like the car and it'll be next to it
-- ... and it'll be in the base camp also, but not rideable there"). The one switch for all of it:
-- the key and its place, the doors, the flight, the crash (server Career/Chopper, client
-- Career/Chopper), the key on the hotbar (Items below), the unlock that's saved (server/Data's
-- Career record: Heli), the one beside the crew's car and the one in base camp.
-- `false`: the helicopter stands on the station's pad and that's all it does, as it did before
-- this (Neighborhood/PoliceStation's STATION_ROOF): no key anywhere, no prompt on it, nothing
-- saved, none by the car, none in base camp.
local HELI_STEAL = true
-- Its guns (2026-12-14, the owner: "maybe the police copter on the roof is one of the gun
-- variants"). The one on the station's roof is the armed one, and so is the one that's yours
-- once you've stolen it: a pod under each side (GunPodL, GunPodR), and whoever flies it fires
-- them (the click; a pad's right trigger; a button on a touch screen) toward where the view
-- looks, as far round as Arc off its nose. Every number is in CHOPPER.Guns below; what a round
-- does is server/Gun's, as a gun's in their hands (server Career/Chopper's fire).
-- `false`: the stolen helicopter is unarmed, as it was: no pods on it, no fire button, the
-- pilot's view and keys as before (a pad's triggers are up and down again).
local CHOPPER_GUNS = true
-- 2026-12-18, the owner: "the helicopter should be half as loud". Every sound of a helicopter at
-- half of what it was: the two loops (Loud below, 0.2 → 0.1: the one that's flown, the one that
-- stands, the police's in the air) and the rest of the one players fly (Quiet below: its pods'
-- fire, its knocks and clanks, its doors, the thud of a landing, its key and lock).
-- `false`: as loud as it was on 2026-12-17.
local HELI_HALF_AGAIN = true
-- 2026-12-18, the owner: "if no one is flying it, it spins out of control and explodes like if
-- the pilot jumped out middair". The pilot out of it (E, dead, downed, gone from the game) with
-- the skids more than Lost.Above studs over whatever is under them: it spins up, falls and goes
-- up on the first thing it meets (CHOPPER.Lost below; server Career/Chopper's step). Whoever is
-- still aboard rides it down and is in the blast as anyone beside it is (or gets out on the way,
-- E). Lower than that, and on the ground, it's as it was: it settles and sits. Someone who
-- gets to the pilot's seat while it falls has it back.
-- `false`: with nobody at the stick it comes straight down at Drift and lands softly, as it did.
local HELI_PILOTLESS_CRASH = true
local CHOPPER = {
	On = HELI_STEAL,
	Key = "Key_CareerHeli", -- (the item: Items below; player attr Inv_Key_CareerHeli, as any key)
	Tag = "CareerChopper", -- (one that can be flown: the client's rotors, sound and view; a weapon's target)
	Attr = "CareerHeli", -- a player's attribute, saved (Data's Career record, `Heli`): they've flown it off the roof
	-- How it's steered (2026-12-15, the owner: "also i know how to go higher on the airplane, but
	-- not lower, maybe make it like flying the helicopter backpack"; the airplane is this
	-- helicopter). As the pack (client Career/Flight): forward goes where the pilot's view looks,
	-- up and down too (look down and hold W: it comes down along that line; look up: it climbs),
	-- S the other way, and the nose comes round to the view, no faster than Turn (it's a
	-- helicopter: it leans and banks its way there). A / D slide it sideways (Side) and don't turn
	-- it: the view does that now. Space and C / Ctrl still go straight up and down. Never faster
	-- up or down than Climb and Sink: a steeper line is flown slower. Asked down with something
	-- under the skids within Approach, it slows along the ground too, the nearer the slower, so
	-- it sets down and doesn't skid in. Server Career/Chopper's step flies it, client
	-- Career/Chopper sends the look.
	-- `false`: the steering it had till then, exactly: W / S along the nose and level, A / D turn
	-- it, the view carried round with it; Side, LookLevel and Approach unused.
	LookFly = true,
	Side = 35, -- studs/s sideways (A / D), LookFly
	LookLevel = 3, -- degrees: a look this near level flies level, and past it the line's that much flatter (LookFly)
	Approach = 45, -- studs over what's under the skids from where, asked down, it slows along the ground (from flat out it can just slow that fast), LookFly
	Speed = 110, -- studs/s flat out, nose first (the car tops 90; the oxygen's flight is 110)
	Back = 35, -- ...tail first
	Climb = 45, -- studs/s straight up (Space)
	Sink = 35, -- ...and down (C / Ctrl); slower the last studs over whatever's under the skids
	Turn = 1.6, -- rad/s (A / D): a full turn in four seconds
	Ramp = 1.3, -- seconds to full speed; let go and it's stopped in about as long
	Ceiling = OXYGEN.Ceiling, -- studs over the ground under it, as the oxygen's flight
	Edge = 60, -- studs in from the town's box (TOWN) where it's pushed back, as the oxygen's flight
	-- How loud its two loops are, of what they were built at (the rotors 1.6, the turbine 0.35).
	-- 2026-12-14, the owner: "make the helicopter less noisy, like 50% less noisy": halved where
	-- the server builds them (Career/Helicopter). But one that can be flown has its loops set
	-- every frame by the client (Career/Chopper: by how fast the rotors turn), at the full 1.6
	-- and 0.35, so the one you fly was as loud as ever. 2026-12-15, the owner again: "the
	-- helicopter should also be less loud like 50% less loud", and an hour on: "actually maybe
	-- let's lower the helicopter volume by 80% haha, so loud". One number for both now: the
	-- police's in the air and the one you fly, at a fifth of what they were built at (0.5 was
	-- the day before's half). 1: as loud as it was built.
	Loud = if HELI_HALF_AGAIN then 0.1 else 0.2,
	-- (HELI_HALF_AGAIN) × the volume of the flown helicopter's other sounds: server Career/Chopper's
	-- `sfx`, client Career/Chopper's pods.
	Quiet = if HELI_HALF_AGAIN then 0.5 else 1,
	-- (HELI_PILOTLESS_CRASH) In the air with nobody at the stick.
	Lost = {
		On = HELI_PILOTLESS_CRASH,
		Above = 12, -- studs the skids are over what's under them, at the most, for it to settle by itself as it did
		Spin = 6, -- rad/s it turns at, about a turn a second...
		SpinUp = 1.6, -- ...seconds it takes to get there
		Gravity = 26, -- studs/s² it falls at...
		Fall = 60, -- ...studs/s at the most
		Keep = 0.7, -- of its way along that it still has a second on
		Wobble = 20, -- degrees its nose and its sides rock
	},
	SpinUp = 3, -- seconds from the pilot sitting down to rotors that lift
	SpinDown = 4, -- seconds they take to stop, landed and nobody at the stick
	Hover = 4, -- studs it holds itself off whatever's under it, flying (C / Ctrl takes it down)
	Drift = 12, -- studs/s it comes down on its own with nobody at the stick
	Crash = 30, -- studs/s into a building (the speed straight at the wall): it goes up
	GroundCrash = 45, -- ...along the ground as the skids touch, or into a hillside: it goes up
	Bump = 10, -- studs/s: anything it meets slower than this costs it nothing
	Wear = 1.2, -- hp a stud/s over Bump, for what doesn't blow it (a tree at full speed: 120)
	Hp = 100, -- (a car's; a player's round is its gun's Damage × Vehicles.Wreck.GunMult, as on a car)
	SmokeBelow = 0.5, -- of its hp: it smokes
	Blast = 2.2, -- × a grenade's blast as it goes up (a car's)
	Zoom = 46, -- studs behind it the view starts
	ZoomMin = 18,
	ZoomMax = 90,
	-- Its two pods (CHOPPER_GUNS above). A round is the minigun's (Config.Guns.Minigun: Damage,
	-- HeadDamage, StunHit and its push), so everything takes it as it takes that gun: a creature
	-- 0.4 (0.8 in the head), a car, a police car or the police helicopter 0.4 × Vehicles.Wreck's
	-- GunMult = 1.6, an officer with no plate all he has, a plated one 0.4 of it (0.8 the helmet).
	Guns = {
		On = HELI_STEAL and CHOPPER_GUNS,
		Id = "ChopperGun",
		Damage = 0.4,
		HeadDamage = 0.8,
		StunHit = 0.12,
		Force = 16,
		Lift = 8,
		Range = 260, -- studs a round goes (the minigun's 180: this one's fired from up in the air)
		Spread = 2, -- degrees off the aim, at most (the minigun's 4.5: these are bolted on)
		Gap = 0.08, -- seconds between volleys, a round from each pod: 25 rounds a second (the minigun's 28.6)
		-- Degrees off its nose, any way, the pods can bear; past that the rounds go to the arc's edge.
		-- (The police helicopter holds 50 studs over whoever it's after and about 30 off: 60° up
		-- from a helicopter it's after. At 45 the pods never bore on it.)
		Arc = 70,
		Heat = 4, -- seconds of fire that overheat them (100 rounds)...
		Cool = 3, -- ...then seconds they're shut while they cool; a shorter burst cools at the same pace
		Noise = 560, -- studs it's heard, every NoiseGap seconds of fire (the minigun's)
		NoiseGap = 0.25,
		View = 0.2, -- of the view's distance: how far up the pilot's view is lifted, so the aim is clear of the helicopter (0: not lifted)
	},
}

-- A round's line held to the pods' arc: `dir`, no further than Guns.Arc off `nose` (both unit);
-- past that, the arc's edge nearest it. One rule for the server's rounds and the pilot's aim mark.
function CHOPPER.Guns.bear(dir: Vector3, nose: Vector3): Vector3
	local arc = math.rad(CHOPPER.Guns.Arc)
	if math.acos(math.clamp(dir:Dot(nose), -1, 1)) <= arc then
		return dir
	end
	local axis = nose:Cross(dir)
	if axis.Magnitude < 1e-4 then
		axis = nose:Cross(Vector3.yAxis) -- (straight behind it: either edge)
	end
	return CFrame.fromAxisAngle(axis.Unit, arc):VectorToWorldSpace(nose)
end

-- What each place holds makes sense for the place (2026-12-15, the owner: "also dont be lazy dude,
-- why does the gas station just have money on the shelves lol, try to make loot realistic, i mean,
-- with a house or mansion that might make some sense, but the gas station? i need an audit to make
-- sure the loot makes sense"). true: a shop's shelves hold its goods and its money is in the
-- register, the back office and the safe; a thing turns up only in a kind of place and a room it
-- belongs in; big things stand on the floor, small ones on the furniture (server Career/LootPlaces:
-- the tables; the builders under Career/Neighborhood read it as LandmarkKit's `Kit.real`).
-- false: today's loot exactly: the same kinds in the same places off the same dice.
local LOOT_REALISTIC = true

-- Mopeds (2026-12-15, the owner: "and also we should have like mopeds in the game around houses
-- sometimes, that you can steal, if you crash into a house with it, it will do very minimal damage
-- to the house, alternatively it is a heavy object, so you can take it and sell it, or you can just
-- drive it if you have the perk to unlock it, and then you can ride it around sort of like a car
-- and you can shoot from it, like do drive bys while riding it, once you've stolen the first one,
-- you unlock it as a vehicle, like the helicopter, and it will now be parket near your car on
-- subsequent robberies"). One switch for all of it: the mopeds stood by a few houses of a town
-- (server Career/Moped, their look Career/MopedLook), the one that's heavy loot (Career/Loot's
-- kind "Moped", Career/LootLooks/Moped), the perk that rides one (UPGRADES' "Rider", below), the
-- ride itself (a FreeCar with its own numbers: Tune), a gun fired from its saddle (the seats'
-- GunSeat: server/Gun, client Gun and Avatar), the unlock that's saved (server/Data's Career
-- record: Moped) and the crew's own by their car (client Career/Moped: wheels, bars, lean, stand
-- and whose prompt is whose).
-- `false`: none anywhere, none sold, no perk in the shop, none by the car, nothing saved.
local MOPEDS = true
local MOPED = {
	Attr = "CareerMoped", -- the player's: they've ridden one off, and one's theirs from then on
	Perk = "Rider", -- the upgrade that rides a town's moped (UPGRADES; the attribute CareerRider)
	Tag = "CareerMoped", -- every moped that can be ridden (a FreeCar's model)
	Houses = { 2, 3 }, -- how many stand by houses in a town, by the town's own seed
	Value = 450, -- $: one carried off and sold (heavy loot, the same at any house)
	Speed = 60, -- studs/s flat out: 45 on the speedo (the best runner 36, the scooter 67, the car 90)
	Steal = 30, -- studs ridden from where it stood: it's stolen, and one's yours
	Throw = 22, -- studs/s into something solid: at this or more whoever's on it comes off
	Hurt = { 0.12, 0.006, 0.36 }, -- of your health: at Throw, more a stud/s over, at the most (never the last of it)
	Tumble = { 1.2, 0.03, 2.4 }, -- seconds on the ground: at Throw, more a stud/s over, at the most
	Dent = 14, -- studs/s into a building: at this or more it leaves a dent (and breaks a pane it met)
	Noise = 0.5, -- of a car's: how far its engine and its crash are heard (FreeCar's noiseScale)
	SoundVol = 0.5, -- of a car's: how loud they are (client Vehicles/FreeCar)
	EnginePitch = 1.5, -- × a car's engine: a small one
	Lean = 0.38, -- radians into a corner at the most (client Career/Moped)
	StandLean = 0.13, -- radians over on its side stand, parked
	-- Its handling, over Shared.Vehicles.Car's (a FreeCar's `tune`): quicker to turn, slower, and
	-- it leans in by itself (the client's), not out on springs. (The lock: round in 7 studs at a
	-- crawl, 18 at half speed, 50 flat out; a car's were 14, 31 and 85 then; since SHARPER_TURNS about 12, 26 and 80.)
	Tune = {
		MaxSpeed = 60,
		ReverseSpeed = 5,
		Accel = 24,
		AccelFade = 3,
		ReverseAccel = 5,
		Brake = 50,
		Handbrake = 24,
		SteerLock = math.rad(30),
		SteerFalloff = 26,
		SteerRate = 6,
		SteerReturn = 9,
		MaxStep = 1.0,
		CrashSpeed = 11,
		Bounce = 0.18,
	},
	Bob = { PitchPerAccel = 0.003, RollPerAccel = 0, MaxPitch = 0.09, MaxRoll = 0 },
}

-- A building in the way of a hand (2026-12-14, the owner: "when im outside a house, i'm able to
-- take loot or at least see the e to do so from outside the house, which shouldn't work, i mean,
-- maybe if the window was open, but it's not"): is one of the town's buildings on the line from
-- `a` to `b`? Only a building's own shell counts (what Neighborhood/Houses and LandmarkKit put in
-- a House_ or Landmark_ model's Shell, Windows, Doors, Boards and Cellar folders: walls, floors,
-- the roof, doors, panes), and of it only what's solid where the line crosses: a broken pane
-- and a door off its hinges don't collide, an open door has swung clear of its doorway.
-- Furniture, people, loot, cars and what's in a yard never count, nor a stair's rail or step or
-- a light fitting. One rule for the loot's "E" on a player's screen (client Career/Carry), the
-- server's take (Career/Loot) and the grab (Career/Handling). `ignore`: what the line starts in
-- and ends at (the character, the thing). WALLS_STOP_HANDS false: never, the day before (the "E"
-- showed and worked through a wall; the grab had its own check, kept in Handling).
local WALLS_STOP_HANDS = true
local WALL_FOLDERS = { Shell = true, Windows = true, Doors = true, Boards = true, Cellar = true }
local WALL_NOT = { Rail = true, Step = true, Fixture = true }
local WALL_HOPS = 10 -- things in the way that aren't the building, looked past, at the most
local function isWall(part: Instance): boolean
	if WALL_NOT[part.Name] then
		return false
	end
	local x = part.Parent
	while x and x ~= workspace do
		if x:IsA("Folder") and WALL_FOLDERS[x.Name] then
			local name = if x.Parent then x.Parent.Name else ""
			return name:sub(1, 6) == "House_" or name:sub(1, 9) == "Landmark_"
		end
		x = x.Parent
	end
	return false
end
local underLid: (b: Vector3, ignore: { Instance }?) -> boolean
local function walled(a: Vector3, b: Vector3, ignore: { Instance }?): boolean
	if not WALLS_STOP_HANDS or (b - a).Magnitude < 0.05 then
		return false
	end
	if underLid(b, ignore) then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	params.IgnoreWater = true
	if ignore then
		params.FilterDescendantsInstances = ignore
	end
	for _ = 1, WALL_HOPS do
		local hit = workspace:Raycast(a, b - a, params)
		if not hit then
			return false
		end
		if isWall(hit.Instance) then
			return true
		end
		params:AddToFilter(hit.Instance)
	end
	return false
end
-- ...and a shop's display case (Neighborhood/JewelryStore, Boutique): what lies under a whole lid
-- is behind glass from every side, not only from above (its side panes are the shop's fittings,
-- looked past above). The lid is a pane with attr Case; broken or cut it doesn't collide.
local CASE_UP = 2.5 -- studs above the thing that a lid is looked for
function underLid(b: Vector3, ignore: { Instance }?): boolean
	if not WALLS_STOP_HANDS then
		return false
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	if ignore then
		params.FilterDescendantsInstances = ignore
	end
	for _ = 1, 4 do
		local hit = workspace:Raycast(b, Vector3.new(0, CASE_UP, 0), params)
		if not hit then
			return false
		end
		if hit.Instance:GetAttribute("Case") == true then
			return true
		end
		params:AddToFilter(hit.Instance)
	end
	return false
end

local function oxygenActive(player: Instance): boolean
	local untilT = player:GetAttribute("CareerOxygenUntil")
	return typeof(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end

-- The packs you fly with (the switches and the owner's words are at the top). Each is a GEAR entry
-- (below: added only while its switch is on) and these numbers. The flight is the oxygen's own
-- (client Career/Flight: the one kernel both use), with the pack's numbers in place of OXYGEN's,
-- no time limit, no fire, and whatever you hold still in your hands.
--   Player attribute CareerPack = the gear id of the pack that's switched on (nil: none is; the
--   server writes it, Career/Packs), CareerPackAt = the server time it was. On, SpinUp later you're
--   up: Space rises (and takes you up off the ground), C sinks, forward goes where you look; set
--   down on your feet and you walk with it idling, a jump takes you up again. Off in the air, you
--   fall (server Career/Body counts that one, and any fall that ends before SpinUp is up).
--   A pack with rockets (Boost): player attribute CareerPackBoost = true while they're lit (the
--   server's word: every client lights the flames by it), CareerPackFuel = the seconds of burn in
--   its tank at each light and cut (its wearer's bar counts on from it).
local PACKS: { [string]: any } = {}
local PACK_ORDER: { string } = {} -- (the lesser first: the one worn when two are brought is the last)
if ROTOR_PACK then
	PACKS.RotorPack = {
		id = "RotorPack",
		item = "CareerRotorPack", -- (its hotbar square: Items below)
		-- (The oxygen's 110 / 55 less a fifth: a rotor on a mast, not a body on fire.)
		Speed = 90, -- studs/s flat out, along your look (up and down too)
		Rise = 45, -- studs/s straight up or down (Space / C)
		Ramp = 0.8, -- seconds to full speed (the oxygen's 0.55: a rotor's lazier)
		Ceiling = OXYGEN.Ceiling, -- studs over the ground under you (the oxygen's)
		Lean = 26, -- degrees the body tips into it flat out, seen from outside (the oxygen's 68: you hang from this one)
		LeanFP = 10, -- ...in first person
		SpinUp = 1.4, -- seconds from the switch to your feet leaving the ground: the blades out and starting round
		Noise = 60, -- studs the motor's heard from, by what listens (server Noise, kind "Scooter": a motor's)
		-- The rotor, as everyone sees it (client Career/Packs turns it; server Career/PackLooks is
		-- its blades). The owner, 2026-12-14: "dude i should be able to see the propeller blades
		-- spinning, i dont want to see a blur, its funnier if they spin and its slow or something
		-- looking". So: slow enough to follow one blade round with your eye, no blur, and plainly
		-- too little to lift anybody.
		Turns = 1.4, -- turns a second, in the air (three blades: 4.2 going by a second, a chop you can count)
		IdleTurns = 0.5, -- ...on your feet with it running
		RotorUp = 2.6, -- seconds from still to Turns: lazy (it has you off the ground well before it's there)
		RotorDown = 4, -- ...and from Turns back to still, once it's off
		-- Going this fast or faster, what you fly into gives (PACKS_RAM; PACK_CRASH below). A little
		-- under flat out, so simply flying into a wall goes through it, and drifting up to one,
		-- hovering against it or setting off beside it doesn't (0.6 s and some 22 studs from a
		-- standstill to get there).
		Ram = if PACKS_RAM then 70 else nil,
	}
	table.insert(PACK_ORDER, "RotorPack")
end
if JETPACK then
	PACKS.Jetpack = {
		id = "Jetpack",
		item = "CareerJetpack",
		-- (The oxygen's own speeds: what the rotor pack is a fifth short of.)
		Speed = 110, -- studs/s flat out, the rockets not lit
		Rise = 55,
		Ramp = 0.55,
		Ceiling = OXYGEN.Ceiling,
		Lean = 34, -- degrees, seen from outside (you hang from the rotor pack; this one pushes)
		LeanFP = 10,
		SpinUp = 0.6, -- seconds from the switch to your feet leaving the ground: the pilot flames catch
		Noise = 80, -- studs it's heard from, by what listens, the rockets not lit
		Ram = if PACKS_RAM then 85 else nil, -- (as the rotor pack's: a little under flat out)
		-- The air sprint: Sprint (Shift, a pad's left stick pressed, the Run button) held in the
		-- air lights the rockets. While they burn you go Boost flat out, where you look (forward
		-- needn't be held), and the tank runs down; let go, or run dry, and you're back to Speed.
		Boost = 180, -- studs/s flat out, the rockets lit (135 mph)
		BoostRamp = 0.3, -- seconds to get there: a kick
		BoostLean = 62, -- degrees: laid out along your way
		Fuel = 3, -- seconds of burn in a full tank
		Refill = 6, -- seconds from empty to full, the rockets out
		RefillWait = 0.8, -- seconds after a burn before it starts to fill
		FuelMin = 0.5, -- seconds of fuel a new burn needs (dry, you wait this much of a fill)
		BoostNoise = 130, -- studs the rockets are heard from, by what listens
	}
	table.insert(PACK_ORDER, "Jetpack")
end

-- A pack into something at its Ram or more (PACKS_RAM, the top): how the flyer's client looks for it,
-- what the server will take its word for, and what it costs the flyer. The breaking itself is the
-- car's (server Career/Ram, Shared.Vehicles.Wreck.Knock: how big the bite, how the pieces fly).
local PACK_CRASH = {
	Look = 0.16, -- seconds ahead along your way the client looks for something solid...
	Reach = 3.5, -- ...and this many studs past that (your own body, the blades)
	Sweep = Vector3.new(3.2, 5, 0.5), -- studs: the body swept ahead (wide, tall, thin)
	-- Your body as Career/Ram measures a car's (studs: across, tall, deep): a bite reaches its
	-- half width + Knock.Reach round where you met the wall, so the hole is a flyer's, not a car's
	-- (5.7 studs round at the most; the blades' whole sweep would take the eaves off with it).
	Body = Vector3.new(2.4, 5, 1.2),
	-- A flat face (the ground, a ceiling) met at a glance: looked past. The share of your speed
	-- that's into it, at the most (0.4: nosing down 24 degrees). Steeper, it's a crash like any.
	Skim = 0.4,
	Gap = 0.05, -- seconds between two of your client's words on it
	Late = 0.4, -- seconds after you were last going that fast that it still asks (the wall stopped you before the server's word came)
	Slack = 14, -- studs/s your client's speed may run past the best the server saw in the last second
	Far = 26, -- studs from your body, at the most, to what your client says it met (and a share of your speed)
	-- What it costs you, by what gave. `slow`: that share of your speed is gone. `stagger`: seconds
	-- carried on the way you were going, wobbling, whatever you hold. `hurt`: hp a 100 studs/s you
	-- were going (the rotor pack's 90: 2; it never kills, it stops at 1 hp).
	Wall = { slow = 0.2, stagger = 0.3, hurt = 2.5 }, -- a building's wall, a roof, a door
	Light = { slow = 0.1, stagger = 0, hurt = 0 }, -- a fence, a hedge, a sign, a bin, a pane... (a lamp post: the car's own 0.4 of your speed)
	Person = { slow = 0.2, stagger = 0.15, hurt = 0 }, -- somebody, or a creature
	Wobble = 16, -- degrees your body's thrown about at a stagger's start (it dies away over it)
	-- Who you fly into (as the scooter's rider: server Career/Scooter). A person or a player is
	-- knocked flat and thrown on at this share of your speed (and up); a creature takes the
	-- scooter's blow and is floored (never the big one).
	Throw = 0.6,
	ThrowMax = 80, -- studs/s, at the most
	-- What the car's rules let a car through, your body's let through too, on your own screen (a
	-- car's steered by code and ignores it; a body would be stopped dead): whoever you knocked, and
	-- what a wall's bite left standing in your way for Ahead studs on (at the most ThroughMax
	-- pieces a hit). Solid again Through seconds later, once you're clear of it. Never a slab: a
	-- floor, a flat roof, a footing (SlabThick studs tall at the most, SlabWide across both ways
	-- at the least) is left be, and stops you for nothing.
	Through = 0.6,
	ThroughTries = 8,
	ThroughMax = 30,
	Ahead = 12,
	SlabThick = 4,
	SlabWide = 6,
	Noise = 60, -- studs a wall's crash is heard from, by what listens (server Noise, "Crash")
}

-- The pack `player` has switched on (its gear id), nil with none on or one this build doesn't have.
local function packOn(player: Instance): string?
	local on = player:GetAttribute("CareerPack")
	return if typeof(on) == "string" and PACKS[on] then on else nil
end

-- ...and it has them: on, and past its SpinUp (the rotor's up to speed).
local function packFlying(player: Instance): boolean
	local on = packOn(player)
	if not on then
		return false
	end
	local at = player:GetAttribute("CareerPackAt")
	return typeof(at) ~= "number" or workspace:GetServerTimeNow() >= at + PACKS[on].SpinUp
end

-- Up in the air by something of theirs, the oxygen or a pack: flying, not falling (server
-- Career/Body). (Or a town brawl's broom or carpet: player attribute BrawlRide, shared BrawlRides.)
local function flying(player: Instance): boolean
	return oxygenActive(player) or packFlying(player) or player:GetAttribute("BrawlRide") ~= nil
end

-- ...and what each is as gear and on the hotbar. The GEAR entry goes in after `after` (the store
-- lists GEAR in order: the packs follow the scooter); the hotbar's entry and its place in the
-- order are added to the tables this module returns (packItems, packOrder: the foot of the file).
-- `Toggle`: a square that's a switch (UI/Hotbar: picked, it's switched, never put in your hands;
-- server Items.equip won't hold it).
local PACK_ITEMS: { [string]: any } = {}
local function addPack(after: string, gear: any, item: any)
	local at = #GEAR
	for i, g in GEAR do
		if g.id == after then
			at = i
		end
	end
	table.insert(GEAR, at + 1, gear)
	item.Attr = "CareerTool_" .. gear.id
	item.Kit = "CareerKit_" .. gear.id
	item.Only = "Career"
	item.Toggle = true
	PACK_ITEMS[gear.hotbar] = item
end
if PACKS.RotorPack then
	addPack("Scooter", {
		-- (Worn, never held: server Career/Packs builds it on your back and switches it, client
		-- Career/Packs flies it.)
		id = "RotorPack",
		kind = "tool",
		hotbar = PACKS.RotorPack.item,
		name = "Whirligig rotor pack",
		desc = "A little motor and three long blades on a mast, worn on your back. Its square (or J) "
			.. "starts it and, slowly, you're up: fly where you look, Space up, C down, for as long "
			.. "as you like. Your hands stay free, and flat out it goes through a wall.",
		price = 3000,
	}, {
		Icon = "🚁",
		Name = "ROTOR PACK",
		OnName = "ROTOR ON", -- (its square's label while it's on: UI/Hotbar)
		Hint = "Its square or J: on, off · fly where you look · Space up · C down",
	})
end
if PACKS.Jetpack then
	addPack(if PACKS.RotorPack then "RotorPack" else "Scooter", {
		id = "Jetpack",
		kind = "tool",
		hotbar = PACKS.Jetpack.item,
		name = "Bottle Rocket jetpack",
		desc = "Two red rockets and a tank between them, worn on your back. Its square (or J) lights "
			.. "the pilot flames and you're up: fly where you look, Space up, C down. Hold Sprint "
			.. "and the rockets fire for as long as the tank lasts. Your hands stay free, and it "
			.. "goes through a house like a car.",
		price = 6500,
	}, {
		Icon = "🚀",
		Name = "JETPACK",
		OnName = "JET ON",
		Hint = "Its square or J: on, off · Space up · C down · Shift: rockets",
	})
end
-- The monster mask (MONSTER_MASK, the top): what server and client Career/Mask go by. Worn as a
-- pack is (a square that's a switch: `addPack`), on your face. Player attributes (the server
-- writes them): CareerMask = true while it's on, CareerMaskDenied = a count of the presses the
-- server wouldn't take (the square's blink). It goes on anywhere in a Career round, base camp
-- too, stays on through a new body and from job to job, and comes off when it isn't on you any
-- more (left at base, a brawl) or you're out of the session. Never saved: a new session starts
-- bare-faced.
local MASK = {
	id = "MonsterMask",
	item = "CareerMonsterMask", -- (its hotbar square: Items below)
	Attr = "CareerMask",
	Denied = "CareerMaskDenied",
	Worn = "CareerMaskWorn", -- (the model in a character: client Career/Mask finds it)
}
-- Is the mask on `player`'s face (the server's word)? Never with the switch off.
local function maskOn(player: Instance): boolean
	return MONSTER_MASK and player:GetAttribute(MASK.Attr) == true
end
if MONSTER_MASK then
	-- (At the skimmer's place in the store's gear list: after its row, which SKIMMER_PERK has the
	-- store show with the upgrades instead.)
	addPack("Skimmer", {
		-- (Worn, never held: server Career/Mask builds it on your face and takes it off again.)
		id = MASK.id,
		kind = "tool",
		hotbar = MASK.item,
		name = "Monster mask",
		desc = "A horned thing's face, carved, painted and strapped on. Its square puts it on and "
			.. "takes it off, and your hands stay free. While it's on, nothing out in the dark goes "
			.. "for you, until you hurt it.",
		price = 2000,
	}, {
		Icon = "🎭",
		Name = "MASK",
		OnName = "MASK ON", -- (its square's label while it's on your face: UI/Hotbar)
		Hint = "Its square: on, off · the dark lets you be till you hurt it",
	})
end
-- (ARSENAL: the plasma grenade's hotbar entry, after everything else of the night's.)
local function arsenalItems(items: { [string]: any }): { [string]: any }
	if ARSENAL then
		items[ARSENAL_GRENADE.item] = {
			Icon = "🟢",
			Name = "PLASMA",
			Hint = "Hold click: aim · let go: throw · a big blast: throw it far",
			Attr = "CareerCount_" .. ARSENAL_GRENADE.id,
			Only = "Career",
			Use = true,
			Cooldown = 1,
		}
	end
	return items
end
-- Where they sit on the hotbar: after everything else, the plasma grenade and then the guns in
-- their rows' order, so a tester's kit (twenty squares before them) has the nine as its third
-- page. A key ("Key_..." items: a square only while it's carried) stays behind them, wherever the
-- order had it at its end: picked up, it's the square after the weapons, and never one in front
-- of them that pushes the last off their page.
local function arsenalOrder(order: { string }): { string }
	if not ARSENAL and #ORBIT_ROWS == 0 then
		return order
	end
	local at = #order + 1
	while at > 1 and string.sub(order[at - 1], 1, 4) == "Key_" do
		at -= 1
	end
	local ids: { string } = {}
	if ARSENAL then
		table.insert(ids, ARSENAL_GRENADE.item)
	end
	for _, row in NIGHT_GUNS do -- (ORBITAL_STRIKE: the controller, after the arsenal's)
		table.insert(ids, row.Id)
	end
	for i, item in ids do
		table.insert(order, at + i - 1, item)
	end
	return order
end
local function packItems(items: { [string]: any }): { [string]: any }
	for hotbar, item in PACK_ITEMS do
		items[hotbar] = item
	end
	return arsenalItems(items) -- (ARSENAL: and the plasma grenade's)
end
local function packOrder(order: { string }): { string }
	local at = table.find(order, "CareerScooter") or #order -- (beside the scooter's square)
	for i, gid in PACK_ORDER do
		table.insert(order, at + i, PACKS[gid].item)
	end
	-- (The skimmer's square: none with SKIMMER_PERK, and the mask's stands where it was. With
	-- that off, the mask's comes after it.)
	local skimmer = table.find(order, "CareerSkimmer")
	local spot = if skimmer then skimmer + 1 else at + #PACK_ORDER + 1
	if SKIMMER_PERK and skimmer then
		table.remove(order, skimmer)
		spot = skimmer
	end
	if MONSTER_MASK then
		table.insert(order, spot, MASK.item)
	end
	return arsenalOrder(order) -- (ARSENAL: and its weapons, after everything else)
end

-- The nitrogen's three minutes (server Career/Handling takes it; client Controls, Carry and server
-- Wounds, Items read it). Player attribute CareerTonicUntil = the server time it wears off (a
-- breath while it's on starts the time again; it never stacks past Time). (A minute at first: too
-- short to get anything done on, lead 2026-12-13.)
local TONIC = {
	Time = 180, -- seconds a breath
	Run = 1.8, -- × your running speed (walking stays as it is: no louder steps)
	Shoes = 4.5, -- studs/s of the running shoes that the × counts (their first three levels)
	Jump = 19, -- studs of jump height (4.5 plain): over an estate wall, up to a first-floor sill
	Smash = 22, -- studs/s into a whole pane (along its face normal): it breaks and you're through
	Shrug = 0.5, -- chance a round that lands does nothing (before the plates)
	BatDamage = 3, -- a bat blow on a creature (1 plain); people go down for good
}

local function tonicActive(player: Instance): boolean
	local untilT = player:GetAttribute("CareerTonicUntil")
	return typeof(untilT) == "number" and untilT > workspace:GetServerTimeNow()
end

-- Your grip on the heavy things (Size L loot): CareerHeavy (0-2, the Heavy lifting upgrade), 2
-- while the nitrogen's on. 0: can't lift them on a job · 1: slow, no running · 2: full pace.
local function heavyLevel(player: Instance): number
	if tonicActive(player) then
		return 2
	end
	local v = tonumber(player:GetAttribute("CareerHeavy")) or 0
	return math.clamp(math.floor(v), 0, 2)
end
-- (ARSENAL: the plasma grenades, in the store after the molotovs.)
if ARSENAL then
	local at = #GEAR
	for i, g in GEAR do
		if g.id == "Molotov" then
			at = i
		end
	end
	table.insert(GEAR, at + 1, {
		id = ARSENAL_GRENADE.id,
		kind = "consumable",
		hotbar = ARSENAL_GRENADE.item,
		name = "Plasma grenades",
		desc = "Thrown like a grenade, lit green: twice the blast, twice as far. Throw it a long "
			.. "way, and don't follow it in.",
		pack = ARSENAL_GRENADE.pack,
		price = ARSENAL_GRENADE.price,
		cap = ARSENAL_GRENADE.cap,
	})
end
-- The nitro sneakers (NITRO_SNEAKERS, the top): what client Controls and server Career/Body go
-- by. Worn whenever they're brought: nothing is switched and nothing is written but the gear's
-- own attributes (CareerTool_NitroSneakers, CareerKit_NitroSneakers).
local SNEAKERS = {
	id = "NitroSneakers",
	-- Studs a landing may be from and take nothing (server Career/Body). Their jump is Tonic.Jump,
	-- 19, and a fall starts to count at a storey and a half, 16.5: without this every jump on
	-- level ground would cost a point of health. Two storeys: the jump, and a kerb or a slope
	-- under it. From there up the fall is anybody's (the most this forgives is 2 health).
	Free = 22,
}
-- (In the store after the packs: the other things that get you about.)
if NITRO_SNEAKERS then
	local at = #GEAR
	for i, g in GEAR do
		if g.id == "Scooter" or g.id == "RotorPack" or g.id == "Jetpack" then
			at = i
		end
	end
	table.insert(GEAR, at + 1, {
		-- (Worn, never held: no hotbar square. Shared.Economy's GEAR has its price and why.)
		id = SNEAKERS.id,
		kind = "tool",
		name = "Nitro sneakers",
		desc = "High-tops with a tank of pure nitrogen in each sole. Wear them and your legs are on "
			.. "it all night: you run that fast and jump that high, with no breath to take and no "
			.. "clock on it. Nothing to hold, nothing to press.",
		price = 100000,
	})
	-- (Left at base in a town brawl, theirs or not, as BRAWL.Leave's own are: a brawl lends every
	-- tool to everyone, and a pair can't be taken off, so every fighter would be on nitrogen from
	-- the first second to the last. A breath of it is there for whoever wants that, and never
	-- runs out. Take these two lines out and everyone fights in a pair.)
	local left: { [string]: boolean } = BRAWL.Leave
	left[SNEAKERS.id] = true
end
-- (Shared.Economy's prices over every row above, the packs' and the plasma grenades' too. With
-- Economy.PRICES off nothing changes: each price is the one its row was written with.)
-- (2026-12-18, the owner: "there should be more ways to get defenses over the cops". Shared.
-- CareerDefenses' SPIKE_STRIP: laid on a click, server Career/Spikes. With the switch off there
-- is no row, so nothing is sold.)
if Defenses.SPIKE_STRIP then
	table.insert(GEAR, {
		id = Defenses.Strip.Gear,
		kind = "consumable",
		hotbar = Defenses.Strip.Item,
		name = "Spike strips",
		desc = "Click to lay one across the road ahead of you. The next police car over it stops "
			.. "for "
			.. Defenses.Strip.Stall
			.. " seconds. One car a strip.",
		pack = Defenses.Strip.Pack,
		price = Defenses.Strip.Price,
		cap = Defenses.Strip.Cap,
	})
end
Economy.gear(GEAR)
local GEAR_BY_ID: { [string]: any } = {}
for _, g in GEAR do
	GEAR_BY_ID[g.id] = g
end

local function toolAttr(gid: string): string
	return "CareerTool_" .. gid
end

local function countAttr(gid: string): string
	return "CareerCount_" .. gid
end

local function kitAttr(gid: string): string
	return "CareerKit_" .. gid
end

local function lostAttr(gid: string): string
	return "CareerLost_" .. gid
end

local function outAttr(gid: string): string
	return "CareerOut_" .. gid
end

-- SCOOTER_START: the gear everyone has without buying it, and the attribute server Data marks
-- such a piece with on a player whose record didn't buy it (true: it's the game's, not theirs
-- to be saved as bought).
local START_GEAR: { [string]: boolean } = { Scooter = SCOOTER_START, Bat = BAT_START }
local function starts(gid: string): boolean
	return START_GEAR[gid] == true
end
local function startAttr(gid: string): string
	return "CareerStart_" .. gid
end

-- The game's guns (Config.Gear's, by id: this module can't require Config). Yours while the player
-- attribute "Gear_<Id>" is true (server Data: bought for good, or "Lent_<Id>" for the night).
local GUNS = {
	{ id = "Pistol", name = "Pistol" },
	{ id = "Rifle", name = "AK-47" },
	{ id = "Flamethrower", name = "Flamethrower" },
	{ id = "NapalmLauncher", name = "Napalm launcher" }, -- (2026-12-13: its own item)
	{ id = "Minigun", name = "Minigun" },
	{ id = "FireStaff", name = "Fire staff" },
}
for _, row in NIGHT_GUNS do -- (ARSENAL: its guns are kit as any gun is; ORBITAL_STRIKE: the controller too)
	table.insert(GUNS, { id = row.Id, name = row.Title })
end
for _, row in SHOTGUN_ROWS do -- (SHOTGUN_FOR_SALE: beside the AK-47)
	local at = #GUNS
	for i, g in GUNS do
		if g.id == row.After then
			at = i
		end
	end
	table.insert(GUNS, at + 1, { id = row.Id, name = row.Title })
end
local GUN_BY_ID: { [string]: any } = {}
for _, g in GUNS do
	GUN_BY_ID[g.id] = g
end

-- A hotbar item (Config.Items id) → its gear id here: CareerAxe → Axe, a gun → itself.
local ITEM_GEAR: { [string]: string } = {}
for _, g in GEAR do
	if g.hotbar then
		ITEM_GEAR[g.hotbar] = g.id
	end
end
for _, g in GUNS do
	ITEM_GEAR[g.id] = g.id
end

-- The headlamp's on your head tonight (the Headlamp upgrade): it's your light (the flashlight's
-- off the kit's list).
local function headlamp(player: Instance): boolean
	return player:GetAttribute("CareerHeadlamp") == true
end

-- How many of `gid` are yours (a consumable's count; an ability, a tool, the flashlight, the bat,
-- a gun: 1 while it's yours).
local function gearCount(player: Instance, gid: string): number
	local g = GEAR_BY_ID[gid]
	if not g then
		return if GUN_BY_ID[gid] and player:GetAttribute("Gear_" .. gid) == true then 1 else 0
	elseif g.kind == "consumable" then
		local v = player:GetAttribute(countAttr(gid))
		return if typeof(v) == "number" and v > 0 then math.floor(v) else 0
	elseif g.kind == "basic" then
		return if player:GetAttribute(lostAttr(gid)) == true then 0 else 1
	end
	return if player:GetAttribute(toolAttr(gid)) == true then 1 else 0
end

local function owns(player: Instance, gid: string): boolean
	return gearCount(player, gid) > 0
end

-- Yours and on you tonight: the ability; a consumable with any left; a tool, the flashlight, the
-- bat or a gun not left at base and not dropped. (The flashlight always, with the headlamp on.)
local function brings(player: Instance, gid: string): boolean
	if gid == "Flashlight" and headlamp(player) then
		return true
	elseif not owns(player, gid) then
		return false
	end
	local g = GEAR_BY_ID[gid]
	if g and (g.kind == "consumable" or g.kind == "ability") then
		return true
	end
	return player:GetAttribute(kitAttr(gid)) ~= false and player:GetAttribute(outAttr(gid)) ~= true
end

-- The nitro sneakers are on `player`'s feet: theirs, and brought. Never with the switch off.
local function sneakersOn(player: Instance): boolean
	return NITRO_SNEAKERS and brings(player, SNEAKERS.id)
end

-- Its "Bring tonight" box is ticked (true or nil: brought).
local function kitOn(player: Instance, gid: string): boolean
	return player:GetAttribute(kitAttr(gid)) ~= false
end

-- What the inventory calls a piece of kit.
local function kitName(gid: string): string
	local g = GEAR_BY_ID[gid] or GUN_BY_ID[gid]
	return if g then g.name else gid
end

-- "flashlight" | "bat" | "gun" | "tool" for what can be dropped; nil for anything else.
local function kitKind(gid: string): string?
	if gid == "Flashlight" then
		return "flashlight"
	elseif gid == "Bat" then
		return "bat"
	elseif GUN_BY_ID[gid] then
		return "gun"
	end
	local g = GEAR_BY_ID[gid]
	return if g and g.kind == "tool" then "tool" else nil
end

-- The hotbar item `gid` is held as (Config.Items id), if it's held at all.
local function itemOf(gid: string): string?
	local g = GEAR_BY_ID[gid]
	return if g then g.hotbar elseif GUN_BY_ID[gid] then gid else nil
end

-- ...and back: the gear id a hotbar item is (CareerAxe → Axe), if it's gear.
local function gearOf(item: string): string?
	return ITEM_GEAR[item]
end

-- The kit on you, in this order (the inventory's list; server Career/Storage mirrors it as BagKit):
-- { id, name, kind, count? }: the flashlight (not with the headlamp on), the bat, the guns and the
-- tools you bring, then the pouch (every consumable together: one line however many kinds). Kind
-- is kitKind's, or "pouch" (the one thing here that can't be dropped). The lockpick isn't listed.
-- None of it takes room in the loot bag.
local function kitList(player: Instance): { { id: string, name: string, kind: string, count: number? } }
	local list = {}
	if not headlamp(player) and brings(player, "Flashlight") then
		table.insert(list, { id = "Flashlight", name = kitName("Flashlight"), kind = "flashlight" })
	end
	if brings(player, "Bat") then
		table.insert(list, { id = "Bat", name = kitName("Bat"), kind = "bat" })
	end
	for _, gun in GUNS do
		if brings(player, gun.id) then
			table.insert(list, { id = gun.id, name = gun.name, kind = "gun" })
		end
	end
	local pouch = 0
	for _, g in GEAR do
		if g.kind == "tool" and brings(player, g.id) then
			table.insert(list, { id = g.id, name = g.name, kind = "tool" })
		elseif g.kind == "consumable" then
			pouch += gearCount(player, g.id)
		end
	end
	if pouch > 0 then
		table.insert(list, { id = "Pouch", name = "Pouch", kind = "pouch", count = pouch })
	end
	return list
end

-- How many things the kit on you lists (kitList's length). Not bag room: the kit takes none.
local function kitSlots(player: Instance): number
	return #kitList(player)
end

-- Can `gid` be dropped from your inventory right now (it's on you, and not the pouch's)?
local function droppable(player: Instance, gid: string): boolean
	if GEAR_FOREVER then
		return false -- (nothing bought is put down)
	end
	for _, k in kitList(player) do
		if k.id == gid then
			return k.kind ~= "pouch"
		end
	end
	return false
end

-- The prison (2026-12-18, the owner: "another cool place to add might be a prison, so if your
-- character gets arrested, they dont lost their life just yet, they end up in the prison ...
-- your player spawns inside a jail cell but with all their gear, the door is locked though, in
-- front of them is a guard with the key that they can reach and pickpocket, and then they can
-- potentially escape ... the other prisoner in the jail aren't aggressive until you attack
-- them, they have prison shivs, if you kill a prisoner you get their shiv and unlock it as a
-- permanent item for yourself in the nightshift mode, brawl mode does not have shivs"). The
-- building is Neighborhood/Prison (its own switch, Prison.ON, and Layout.PRISON for its plot);
-- what happens in it is server Career/Jail. The two switches here:
--   ARREST_TO_PRISON  false: an arrest is exactly what it was (cuffed, into the car, a life),
--                     prison in town or not.
--   SHIV              false: no shiv: killing a prisoner gives nothing, nobody's hotbar has one
--                     and the click does nothing. A record that has one keeps it (Data's `Shiv`,
--                     only ever written true), and it's back when this is.
local PRISON = {
	ARREST_TO_PRISON = true,
	SHIV = true,
	Key = "Key_CareerCell", -- the guards' keys: the cells' doors, the yard's gate, the gatehouse
	Ring = 5, -- how many locks a ring taken off a guard opens (a key's used up in its lock)
	Take = 1.2, -- seconds E is held to lift the ring
	TakeReach = 8, -- studs
	Shiv = "CareerShiv", -- the hotbar item
	ShivAttr = "CareerShiv", -- player attribute: true once it's theirs (saved: Data's `Shiv`)
	ShivReach = 5.5, -- studs (the bat's is 7.5)
	ShivDamage = 12, -- off a prisoner's health from the front (ShivHealth: three, from the front)
	ShivBehind = 0.35, -- from behind: the stabbed one's facing · the way to them, at least this
	Prisoners = 12,
	PrisonerHealth = 30, -- a pistol round is 8
	Stab = 0.08, -- a prisoner's stab: this share of your max health (never the last of it: Wounds)
	StabGap = 1.3, -- seconds between a prisoner's stabs
	StabReach = 5,
	Sight = 34, -- studs a prisoner sees one beside him attacked, by a clear line
	Lose = 8, -- seconds out of his sight before a prisoner gives it up
}

-- The shiv is in reach in a heist, never in a town brawl (the owner: "brawl mode does not have
-- shivs"), and never with its switch off.
local function shivInReach(player: Instance): boolean
	if not PRISON.SHIV or player:GetAttribute(BRAWL.Attr) == true then
		return false
	end
	local state = game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
	return not (state and state:GetAttribute("CareerBrawl") == true)
end

-- Config.itemInReach's rule in a Career round (Config: a night's `inReach`): the flashlight, the
-- bat, the guns and the gear's own hotbar items only while you bring them (left at base, dropped
-- or lost: out of reach). Nil for any other item (Config decides).
local function inReach(player: Instance, item: string): boolean?
	if item == PRISON.Shiv then
		return shivInReach(player)
	end
	local gid = ITEM_GEAR[item]
	if not gid then
		return nil
	end
	return brings(player, gid)
end

-- The bring toggles the game's own items get (Config sets them as Items[id].Kit: the hotbar and
-- server Items then ask inReach above, in a Career round only).
local KIT_ITEMS: { [string]: string } = { Flashlight = kitAttr("Flashlight"), Bat = kitAttr("Bat") }
for _, g in GUNS do
	KIT_ITEMS[g.id] = kitAttr(g.id)
end

-- An attribute the kit or the loot bag's size (CareerBag) depends on: watch these to keep both
-- fresh.
local KIT_PREFIXES = { "CareerTool_", "CareerCount_", "CareerKit_", "CareerLost_", "CareerOut_", "Gear_" }
local function isKitAttr(name: string): boolean
	if name == "CareerHeadlamp" or name == "CareerBag" then
		return true
	end
	for _, p in KIT_PREFIXES do
		if string.sub(name, 1, #p) == p then
			return true
		end
	end
	return false
end

-- The upgrades board at base (server Career/Upgrades). Each level costs the next price; saved
-- with your coins (Data: player attributes "Career<Id>", or the entry's `attr`).
local UPGRADES = {
	-- (2026-12-13, the owner: "add a jumping perk that eventually lets you jump as high as the pure
	-- nitrogen, and eventually the running perk should let you run that fast also". The shoes go on
	-- past their three levels to eight: the top is the nitrogen's run with no shoes on, Config.
	-- RunSpeed 20 × Tonic.Run 1.8 = 36 studs/s. Levels 1-3 are what they were.)
	{
		id = "Speed",
		name = "Running shoes",
		desc = "Faster on your feet, quickest at a run. At the top you run as fast as the nitrogen.",
		prices = { 150, 320, 650, 1100, 1700, 2500, 3500, 5000 },
		walk = 0.5, -- studs/s a level, walking (kept under a sprint's noise)...
		walkLevels = 3, -- ...for this many levels: past them it's all in the run
		run = { 1.5, 3, 4.5, 6.5, 8.5, 11, 13.5, 16 }, -- studs/s over Config.RunSpeed, by level
	},
	{
		id = "Jump",
		name = "Spring heels",
		desc = "Jump higher each level. At the top, as high as the nitrogen: over an estate wall.",
		prices = { 150, 320, 650, 1100, 1700, 2500 },
		-- (studs of jump height by level, 4.5 plain: client Controls reads CareerJumpHeight)
		jump = { 6.5, 9, 11.5, 14, 16.5, TONIC.Jump },
	},
	{
		id = "Bag",
		name = "Bigger bag",
		desc = "Two more loot slots a level.",
		prices = { 120, 260, 480, 850, 1400, 2200 }, -- (six levels: 8 slots up to 20)
		slots = 2,
	},
	{
		id = "Stamina",
		name = "Cardio",
		desc = "Run longer before you're winded.",
		prices = { 100, 240, 480 },
		stamina = 0.25, -- ×StaminaSeconds a level
	},
	{
		id = "Lives",
		name = "Second chance",
		desc = "One more life a night.",
		prices = { 450, 1000 },
	},
	{
		id = "Armor",
		name = "Body armor",
		desc = "Plates under your jacket: each level stops one more bullet a job.",
		prices = { 300, 600, 1000, 1600, 2400 },
		attr = "CareerArmorLevel", -- (CareerArmor is tonight's plates left: server Career/Wounds)
	},
	-- The body's (server Career/Upgrades + Career/Body; each sets its effect only while a career
	-- session runs, and Upgrades.clear takes it off).
	{
		id = "Quiet",
		name = "Soft soles",
		desc = "Quieter footsteps, walking or running: less for anything to hear.",
		prices = { 140, 300, 600 },
		noise = 0.2, -- footstep noise off a level (CareerNoiseMult: 0.4 at the top)
	},
	{
		-- (2026-12-15, the owner: "you can buy more hp". This is what buys it, so it says so: it was
		-- "Conditioning", "Twenty-five more health a level.", and the comments elsewhere still call
		-- it Conditioning. The id, the saved key and the numbers are as they were. The bar it speaks
		-- of is client UI/HUD's HEALTH_BAR, which gets longer with each level.)
		id = "Health",
		name = "More health",
		desc = "More HP: 25 more health a level on your health bar. 100 to start, 175 at the top.",
		prices = { 160, 360, 700 },
		health = 25, -- MaxHealth a level, over the body's 100
	},
	{
		id = "Regen",
		name = "Recovery",
		desc = "A few seconds out of harm's way and you heal faster.",
		prices = { 200, 450, 800 },
		regen = { 1, 2, 3.5 }, -- health a second by level, on top of the body's own (1% of max)
		after = 6, -- seconds without a scratch first
	},
	{
		id = "Headlamp",
		name = "Headlamp",
		desc = "On by itself on a job, whatever's in your hands: F switches it off and on. Same battery as the flashlight.",
		prices = { 220 },
		attr = "CareerHeadlampLevel", -- (CareerHeadlamp = true is it on your head tonight)
	},
	{
		id = "Heavy",
		name = "Heavy lifting",
		desc = "Lift the heavy things: both hands, slow, no running. Level 2: full pace, running too.",
		prices = { 250, 700 },
		attr = "CareerHeavyLevel", -- (CareerHeavy = tonight's level, what the heavy carry reads)
	},
	{
		id = "Hotwire",
		name = "Hotwiring",
		desc = "Start a car with no keys: a few seconds under the dash. Sell what you take at the chop spot.",
		prices = { 350 },
		seconds = 5, -- under the dash before it turns over (server Career/Parked)
	},
	{
		-- (server Career/Hacker: HACKING below has what each level runs and pays)
		id = "Hacker",
		name = "Hacking",
		desc = "Run stolen cards for cash and crack the town's ATM. Level 2: gold cards too. "
			.. "Level 3: platinum and black. Faster at the ATM each level.",
		prices = { 300, 700, 1300 },
	},
	{
		-- (2026-12-13, the owner: "make that a perk, to unlock doors faster, at level one it's twice as
		-- fast, at level 2 it's instant". The lockpick's hold × `pick` by level, on every lock it
		-- opens: a door's (server Career/Tools), a parked car's (Career/Parked). pickTime below.)
		id = "Locksmith",
		name = "Locksmith",
		desc = "Pick a lock faster, on a door or a parked car. Level 1: half the time. Level 2: at once. "
			.. "It takes the lockpick.",
		prices = { 300, 800 },
		pick = { 0.5, 0 }, -- × the lockpick's hold, by level
	},
	{
		-- (2026-12-14, the owner: "i see the security cameras have a red light where they scan,
		-- ideally they shouldnt, maybe you can make that a perk that you can see where they're
		-- looking". Client Career/People draws a camera's red scan light and the cone of its view
		-- only on the screen of a player with this (attr CareerSpotter); for everyone else a
		-- camera is its blinking LED and nothing more.)
		id = "Spotter",
		name = "Camera sense",
		desc = "See where every security camera is looking: a red cone from its lens, "
			.. "and its light on what it watches.",
		prices = { 280 },
	},
}
if MOPEDS then
	-- (2026-12-15, the owner: "or you can just drive it if you have the perk to unlock it". One
	-- level, bought like Hotwiring; server Career/Moped asks for it at a town's moped. MOPED above.)
	table.insert(UPGRADES, {
		id = MOPED.Perk,
		name = "Two wheels",
		desc = "Ride the mopeds parked by houses, guns and all. Ride one off and it's yours: "
			.. "it waits by your car on every job after.",
		prices = { 3000 },
	})
end
-- (2026-12-16, the owner: "you can also add a perk that adds indestructible drop boxes spread
-- somewhat evenly across the neighborhood, that lets you unload your loot into them by dropping
-- it in". Shared.CareerHaul's DROP_BOXES, where the rest of his words and the numbers are. One
-- level, bought like Hotwiring; server Career/DropBoxes stands the boxes in a job's town when
-- anybody in the crew has it. With the switch off the row stays, since a record may hold its
-- level, and isn't sold: `unsold`.)
table.insert(UPGRADES, {
	id = Haul.Boxes.Perk,
	name = "Drop boxes",
	desc = "Drop boxes stand along the town's roads on every job, for your whole crew. Unload your "
		.. "bag into one with E, or drop or throw a thing in. Every "
		.. Haul.Boxes.Beat
		.. " seconds what's in them is in the truck.",
	prices = { Haul.Boxes.Price },
	unsold = if Haul.DROP_BOXES then nil else true,
})
-- (2026-12-18, the owner: "there should be more ways to get defenses over the cops". Shared.
-- CareerDefenses' SCANNER and INSULATED: one level each, bought like Hotwiring. Client
-- Career/Map marks the police cars for a crew with the scanner; server Career/Taser lets the
-- wires do nothing to a vest's wearer. With a switch off its row stays and isn't sold: `unsold`.)
table.insert(UPGRADES, {
	id = Defenses.Scanner.Perk,
	name = "Police scanner",
	desc = "Every police car that's out shows on your map as a blue mark, for your whole crew: "
		.. "see them coming and which way they went.",
	prices = { Defenses.Scanner.Price },
	unsold = if Defenses.SCANNER then nil else true,
})
table.insert(UPGRADES, {
	id = Defenses.Insulated.Perk,
	name = "Insulated vest",
	desc = "A police Taser's wires do nothing to you: no stun. Bullets, batons and handcuffs " .. "still work on you.",
	prices = { Defenses.Insulated.Price },
	unsold = if Defenses.INSULATED then nil else true,
})
-- (2026-12-18, the owner: "maybe we could have armor or hp perks that can scale to a crazy amount
-- given enough money, so that eventually you can be almost invincible ... or maybe perks to
-- increase ammo capacity for all guns, reload time, or shot speed or amount shot". Shared.
-- CareerPerks' ENDGAME_PERKS, where the rest of his words, each ladder's numbers and what reads
-- them are. Bought a level at a time like the shoes; the prices here are the ladders' own and
-- Shared.Economy lays the same over them. With the switch off the rows stay, since a record may
-- hold their levels, and aren't sold: `unsold`.)
do
	local R = Perks.Rows
	local function pct(x: number): number
		return math.floor(x * 100 + 0.5)
	end
	local lines: { [string]: string } = {
		Health = string.format(
			"%d more health a level, on top of More health: %d more at the top. From the first level "
				.. "a bullet that gets through comes off your health bar instead of wounding you.",
			R.Health.Each,
			R.Health.Each * R.Health.Levels
		),
		Armor = string.format(
			"Every level takes %d%% off what's left of the damage from bullets, blasts and fire: "
				.. "%d%% off at the top. Works under your plates.",
			pct(1 - R.Armor.Each),
			pct(1 - math.max(R.Armor.Least, R.Armor.Each ^ R.Armor.Levels))
		),
		Ammo = string.format(
			"Every gun's magazine and the rounds it carries: %d%% more a level, %s times as many at the top.",
			pct(R.Ammo.Each),
			tostring(1 + R.Ammo.Each * R.Ammo.Levels)
		),
		Reload = string.format(
			"Change a magazine %d%% faster a level: about a quarter of the time at the top.",
			pct(1 - R.Reload.Each)
		),
		Rate = string.format(
			"Every gun fires %d%% sooner after its last shot, a level: about twice as fast at the top.",
			pct(1 - R.Rate.Each)
		),
		Multi = string.format(
			"One more bullet for every round you fire, a level, in a tight spread round your aim: %d at "
				.. "the top, for the one round. Bullet guns: the pistol, the AK-47, the shotgun's pellets, the minigun.",
			R.Multi.Levels + 1
		),
	}
	for _, key in { "Health", "Armor", "Ammo", "Reload", "Rate", "Multi" } do
		local row = (R :: any)[key]
		table.insert(UPGRADES, {
			id = row.Perk,
			name = row.Name,
			desc = lines[key],
			prices = table.clone(row.Prices),
			endgame = key, -- (Shared.CareerPerks' row: Perks.level(player, key))
			unsold = if Perks.ENDGAME_PERKS then nil else true,
		})
	end
end

if Economy.HEARTS_FROM_ONE then
	-- (2026-12-15, the owner: "you can buy hp, starting from 1 hp, to the max of 5hp". Shared.
	-- Economy's HEARTS_FROM_ONE: a job starts with one heart and this buys the other four, so it has
	-- four levels where it had two. Its first two prices are the row's own; server Career/Upgrades.
	-- lives counts the hearts.)
	-- (The same day: "you cant buy more than 3 lives per the game ... max lives will only ever be
	-- three, and that's on easy mode, medium 2, hard 1". Shared.Economy's LIVES_MODE_CAP: the
	-- truck's mode is the most hearts there are, so this is two levels again, its own two prices,
	-- and its line says where it stops. A record's level 3 or 4 reads as the top: the store's
	-- "Level 2 of 2", MAXED.)
	for _, u in UPGRADES do
		if u.id == "Lives" and Economy.LIVES_MODE_CAP then
			u.desc = "One more heart on every job: one more time you can go down and get back up. "
				.. "You start a job with one. The truck's mode is the most you can have: 3 on Easy, "
				.. "2 on Medium, 1 on Hard, where this adds none."
		elseif u.id == "Lives" then
			u.prices = { 450, 1000, 2200, 4500 }
			u.desc = "One more heart on every job. You start a job with one; each level adds one, up to "
				.. "five. A heart is one more time you can go down and get back up."
		end
	end
elseif Economy.LIVES_MODE_CAP then
	-- (LIVES_MODE_CAP without HEARTS_FROM_ONE: a job's hearts are the mode's, and nothing adds to them.)
	-- (2026-12-16: so it isn't sold. `unsold`: the store has no row for it and the server takes no
	-- order for it, Upgrades.price; the row stays in this list, since a record may hold its level.)
	for _, u in UPGRADES do
		if u.id == "Lives" then
			u.desc = "The truck's mode sets your hearts on a job: 3 on Easy, 2 on Medium, 1 on Hard. "
				.. "This adds none."
			u.unsold = true
		end
	end
end

Economy.upgrades(UPGRADES) -- (Shared.Economy's prices a level over the rows' own: Economy.PRICES)

-- The player attribute an upgrade's level lives in: "Career<Id>", or its `attr` (Armor's).
local function upgradeAttr(uid: string): string
	for _, u in UPGRADES do
		if u.id == uid and u.attr then
			return u.attr
		end
	end
	return "Career" .. uid
end

-- The loot bag: BAG_BASE slots + the Bigger bag's `slots` a level (CareerBag), loot only (the
-- kit takes none: 2026-12-12). One formula for the server (Career/Storage), the bag on screen and
-- the store.
local BAG_BASE = 8

local function bagSize(player: Instance): number
	local per = 2
	for _, u in UPGRADES do
		if u.id == "Bag" then
			per = u.slots or per
		end
	end
	local lv = tonumber(player:GetAttribute(upgradeAttr("Bag"))) or 0
	return BAG_BASE + per * math.max(0, math.floor(lv))
end

-- Every attribute kitSlots and bagSize read (isKitAttr says the same of any one name).
local function kitAttrs(): { string }
	local list = { "CareerHeadlamp", upgradeAttr("Bag") }
	for _, g in GEAR do
		if g.kind == "consumable" then
			table.insert(list, countAttr(g.id))
		elseif g.kind == "basic" then
			table.insert(list, lostAttr(g.id))
		else
			table.insert(list, toolAttr(g.id))
		end
		if g.kind == "tool" or g.kind == "basic" then
			table.insert(list, kitAttr(g.id))
			table.insert(list, outAttr(g.id))
		end
	end
	for _, g in GUNS do
		table.insert(list, "Gear_" .. g.id)
		table.insert(list, kitAttr(g.id))
		table.insert(list, outAttr(g.id))
	end
	return list
end

-- (Server only: these write the attributes.) Use up `n` (default 1) of a consumable you have on
-- you: false, and nothing spent, if there aren't that many (or it's not a consumable).
local function spend(player: Instance, gid: string, n: number?): boolean
	local g = GEAR_BY_ID[gid]
	local k = math.max(1, math.floor(n or 1))
	local have = gearCount(player, gid)
	if not g or g.kind ~= "consumable" or have < k then
		return false
	end
	if PVP and player:GetAttribute(BRAWL.Attr) == true then
		return true -- (a town brawl: nothing thrown or used runs out)
	end
	player:SetAttribute(countAttr(gid), if have - k > 0 then have - k else nil)
	return true
end

-- Add `n` (default: a pack) of a consumable, up to its cap; an ability, a tool, a lost flashlight
-- or bat becomes yours (and brought). Returns how many went in. (Guns: server Data.giveGear.)
local function give(player: Instance, gid: string, n: number?): number
	local g = GEAR_BY_ID[gid]
	if not g then
		return 0
	elseif g.kind == "consumable" then
		local have = gearCount(player, gid)
		local now = math.clamp(have + math.floor(n or g.pack or 1), 0, g.cap or math.huge)
		player:SetAttribute(countAttr(gid), if now > 0 then now else nil)
		return now - have
	elseif owns(player, gid) then
		return 0
	elseif g.kind == "basic" then
		-- (the flashlight or the bat, bought again after one was lost on a job)
		player:SetAttribute(lostAttr(gid), nil)
		player:SetAttribute(kitAttr(gid), true)
		return 1
	end
	player:SetAttribute(toolAttr(gid), true)
	if g.kind == "tool" then
		player:SetAttribute(kitAttr(gid), true)
	end
	return 1
end

-- The store's rule (docs/CAREER.md, "The store"). In a Career round (GameState Mode "Career", you
-- in it, not the lobby) nothing is bought anywhere but the truck's computer: the hotbar sells
-- nothing (client UI/Hotbar, UI/Confirm) and every buy goes through server Career/Upgrades, which
-- takes it only at the computer (atStore). Other nights and the lobby: the game's own rules.
local function gameState(): Instance?
	return game:GetService("ReplicatedStorage"):FindFirstChild("GameState")
end

local function inRound(player: Instance): boolean
	local state = gameState()
	local s = player:GetAttribute("Status")
	return state ~= nil and state:GetAttribute("Mode") == "Career" and s ~= nil and s ~= "Lobby"
end

-- On the truck's computer right now: CareerPhase "Base" or "Heist", and AtComputer (server
-- Career/Session holds it).
local function atStore(player: Instance): boolean
	local state = gameState()
	local phase = state and state:GetAttribute("CareerPhase")
	-- (the truck's computer: at base, and out on a job too, wherever the truck is)
	return (phase == "Base" or phase == "Heist") and player:GetAttribute("AtComputer") == true
end

-- What a piece of gear still needs before it's on sale (its `needs`: an upgrade at some level):
-- that upgrade's name ("Hacking"), or nil when nothing's missing (or it needs nothing). The store
-- (client Career/Session) shows it; server Career/Upgrades.buyGear refuses till it's nil.
local function gearNeeds(player: Instance, gid: string): string?
	local g = GEAR_BY_ID[gid]
	local need = g and g.needs
	if typeof(need) ~= "table" or typeof(need.upgrade) ~= "string" then
		return nil
	end
	local lv = tonumber(player:GetAttribute(upgradeAttr(need.upgrade))) or 0
	if lv >= (need.level or 1) then
		return nil
	end
	for _, u in UPGRADES do
		if u.id == need.upgrade then
			return u.name
		end
	end
	return need.upgrade
end

-- The Hacking perk (the "Hacker" upgrade, player attr CareerHacker; server Career/Hacker, client
-- Career/Hacker). Cards are loot (server Career/Loot: worth little at the crate as they are). Run
-- one (the ATM's "Run a card", or the Skimmer: SKIMMER_PERK, by standing still) and it's out of
-- the bag, its `payout` (± Spread) in its place as cash. Your level runs the cards of its `rank`
-- or lower.
local HACKING = {
	Cards = {
		{ id = "DebitCard", name = "Debit card", rank = 1, payout = 120 },
		{ id = "GoldCard", name = "Gold card", rank = 2, payout = 300 },
		{ id = "PlatinumCard", name = "Platinum card", rank = 3, payout = 650 },
		{ id = "BlackCard", name = "Black card", rank = 3, payout = 1500 },
	},
	Spread = 0.12, -- ± a withdrawal, at random
	RunTime = 4, -- seconds to run a card, at the ATM or with the skimmer
	SkimStill = 1, -- (SKIMMER_PERK) seconds stood still before the skimmer in your pocket starts on a card
	HackTime = { 10, 8, 6 }, -- seconds on the ATM's keypad, by level
	AtmCash = { 400, 800, 1400 }, -- what a cracked ATM pays out, by level (in 3 to 5 bundles)
	AlarmDelay = 15, -- seconds from cracking it to the police being called (a silent alarm)
}
local CARD_BY_ID: { [string]: any } = {}
for _, c in HACKING.Cards do
	CARD_BY_ID[c.id] = c
end

-- Your Hacking level (0-3).
local function hackerLevel(player: Instance): number
	local v = tonumber(player:GetAttribute(upgradeAttr("Hacker"))) or 0
	return math.clamp(math.floor(v), 0, #HACKING.HackTime)
end

-- The best card in `bag` (a list of { id }: a bag's entries, or its Bag attribute decoded) that
-- `level` can run: its index and its row (nil, nil if none), and whether there's a card at all.
local function bestCard(bag: { any }, level: number): (number?, any?, boolean)
	local best, bestI, any = nil, nil, false
	for i, e in bag do
		local c = if typeof(e) == "table" then CARD_BY_ID[e.id] else nil
		if c then
			any = true
			if c.rank <= level and (not best or c.payout > best.payout) then
				best, bestI = c, i
			end
		end
	end
	return bestI, best, any
end

-- The Locksmith perk (the "Locksmith" upgrade, player attr CareerLocksmith): how long the lockpick
-- takes you. A lock's own hold is the same for everyone (a door's 2 s, a steel one's 4, a parked
-- car's 6); yours is that × the perk's `pick` at your level. One formula for both sides: the
-- server's check that the hold really lasted (Career/Tools, Career/Parked) and the prompt on your
-- own screen (client Career/Carry sets its HoldDuration there only: the ring fills in your time,
-- and at 0 it's a press).
local LOCKSMITH: { number } = {}
for _, u in UPGRADES do
	if u.id == "Locksmith" then
		LOCKSMITH = u.pick or LOCKSMITH
	end
end

-- Your Locksmith level (0-2).
local function locksmithLevel(player: Instance): number
	local v = tonumber(player:GetAttribute(upgradeAttr("Locksmith"))) or 0
	return math.clamp(math.floor(v), 0, #LOCKSMITH)
end

-- Seconds the lockpick takes `player` on a lock whose own hold is `base` (0: a press).
-- A flame or a beam cuts steel as the blowtorch does (2026-12-18, the owner: "you should be able
-- to use a flamer / napalm or laser weapon to open safes, even if you dont have a blowtorch, i
-- mean, it just makes sense"). With one of these in their hands a player has the blowtorch's
-- prompts, on a safe and on a steel or a vault door, at the blowtorch's own time and noise (server
-- Career/Tools; client Carry shows them). HOT_CUTS = false: the blowtorch alone, as it was.
local HOT_CUTS = true
local HOT = { "Flame", "Napalm", "FireStaff", "Laser" } -- (in the gun's id: the V2s and the laser guns too)
local function hotCuts(player: Instance): boolean
	local e = player:GetAttribute("Equipped")
	if not HOT_CUTS or typeof(e) ~= "string" then
		return false
	end
	for _, word in HOT do
		if string.find(e, word, 1, true) then
			return true
		end
	end
	return false
end

local function pickTime(player: Instance, base: number): number
	local lv = locksmithLevel(player)
	return if lv > 0 then base * LOCKSMITH[lv] else base
end

return {
	Origin = Vector3.new(4000, 0, 0), -- Nights.ORIGINS.Career
	-- The base camp's fenced yard (server Career/Base; the client's lighting area for it).
	BaseYard = BASE_YARD,

	Difficulty = {
		Name = "Night Shift", -- (was "Night 2", with this as its Title, beside the horror game's Night 1)
		Title = "Night work",
		Locked = false,
		Color = Color3.fromRGB(214, 190, 140),
		Blurb = "Whatever's in the truck by morning is yours.",
		Place = "BASE CAMP",
		Story = {
			"Lights off. Engines off. In and out before sunrise.",
		},
		-- A quick card: you come back to this mode night after night (Config.introTime: ~5 s, not 12).
		IntroLastHold = 0.4,
		IntroNameTime = 3.2,
		-- ("Q more": past ten things the hotbar pages, client UI/Hotbar's PAGE_KEY.)
		Controls = "E take · Click hold · R throw · WASD drive · Shift run · C crouch · 1-0 items · Q more",
		MaxRoundTime = 6 * 3600, -- (unused: Round gives a career session no time limit)
		Career = true, -- (Round: a session of heists, not a night you win or lose)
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

	-- A (phase 2): the gear you hold (C registers the axe's and grenade's uses and held props; K the
	-- medkit's, server Career/Wounds).
	-- Only = this night's own: in reach only in a Career round (Config.itemInReach: never on Night
	-- 1, never in the lobby); Kit = the bring toggle (left at base: not in reach). Pictures:
	-- Config.IconImages[<item id>].
	Items = packItems({
		CareerAxe = {
			Icon = "🪓",
			Name = "AXE",
			Hint = "Click: swing · hold: keeps swinging · breaks doors down, chops through walls, loudly",
			Attr = "CareerTool_Axe",
			Kit = "CareerKit_Axe",
			Only = "Career",
			Use = true,
			Swing = true,
			Cooldown = 0.3, -- (a tap; a little slower than the bat. 0.55 till 2026-12-13: it felt stuck)
			Hold = 0.5, -- (held down: Config.holdGap)
		},
		CareerGrenade = {
			Icon = "💣",
			Name = "GRENADE",
			Hint = "Hold click: aim · let go: throw",
			Attr = "CareerCount_Grenade",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		CareerSmokeBomb = {
			Icon = "💨",
			Name = "SMOKE BOMB",
			Hint = "Hold click: aim · let go: throw",
			Attr = "CareerCount_SmokeBomb",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		-- (Shared.CareerDefenses' SPIKE_STRIP; server Career/Spikes lays it.)
		CareerSpikeStrip = if Defenses.SPIKE_STRIP
			then {
				Icon = "🚧",
				Name = "SPIKE STRIP",
				Hint = "Click: lay it across the road ahead · stops one police car",
				Attr = "CareerCount_SpikeStrip",
				Only = "Career",
				Use = true,
				Cooldown = 1,
			}
			else nil,
		CareerMolotov = {
			Icon = "🔥",
			Name = "MOLOTOV",
			Hint = "Hold click: aim · let go: throw",
			Attr = "CareerCount_Molotov",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		CareerMedkit = {
			Icon = "🩹",
			Name = "MEDKIT",
			Hint = "Click: patch yourself up · hold E on a downed friend",
			Attr = "CareerCount_Medkit",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		CareerNebulaTonic = {
			Icon = "🧪",
			Name = "NITROGEN",
			Hint = "Click: one breath · three minutes",
			Attr = "CareerCount_NebulaTonic",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		CareerOxygen = {
			Icon = "🫁",
			Name = "OXYGEN",
			Hint = "Click: mask on, a breath · fly where you look · click: fire",
			Attr = "CareerCount_Oxygen",
			Only = "Career",
			Use = true,
			Cooldown = 1,
		},
		CareerSpellBook = {
			Icon = "📖",
			Name = "SPELL BOOK",
			Hint = "Click: call one up from the ash · aim at someone: send them",
			Attr = "CareerTool_SpellBook",
			Kit = "CareerKit_SpellBook",
			Only = "Career",
			Use = true,
			Cooldown = 0.15, -- (server Career/SpellBook: a click, one more; ten at most)
		},
		CareerScooter = {
			Icon = "🛴",
			Name = "SCOOTER",
			Hint = "Click: ride · again: fold it · Space: jump · " .. SCOOTER_SHIFT .. " · F: light",
			Attr = "CareerTool_Scooter",
			Kit = "CareerKit_Scooter",
			Only = "Career",
			Use = true,
			Cooldown = 0.5, -- (server Career/Scooter: on, or folded away again)
		},
		-- (SKIMMER_PERK, the top: no such item; the skimmer's in your pocket.)
		CareerSkimmer = if SKIMMER_PERK
			then nil
			else {
				Icon = "💳",
				Name = "SKIMMER",
				Hint = "Click: run the best card in your bag · stand still a few seconds",
				Attr = "CareerTool_Skimmer",
				Kit = "CareerKit_Skimmer",
				Only = "Career",
				Use = true,
				Cooldown = 1, -- (server Career/Hacker: one card at a time)
			},
		-- The station helicopter's key (CHOPPER above; server Career/Chopper lays it somewhere past
		-- the station's staff door each night and takes it back at 7 AM). Held as any key is: a
		-- square on the hotbar while you have it, nothing to click.
		Key_CareerHeli = if HELI_STEAL
			then {
				Icon = "🔑",
				Name = "HELI KEY",
				Hint = "The police helicopter's, on the station's roof · E at its door",
				Only = "Career",
			}
			else nil,
		-- The prison's keys (PRISON above; server Career/Jail: lifted off the guard on the cells'
		-- walkway, taken back at 7 AM). Held as any key is.
		Key_CareerCell = {
			Icon = "🗝️",
			Name = "PRISON KEYS",
			Hint = "E at a locked door in the prison · each lock keeps one",
			Only = "Career",
		},
		-- The shiv (PRISON above; server Career/Jail gives it and makes its stab). Not gear: it's
		-- never sold, lent, dropped or lost, and a town brawl has none (inReach above: with
		-- PRISON.SHIV off it's in nobody's reach, so the row is on no hotbar).
		CareerShiv = {
			Icon = "🔪",
			Name = "SHIV",
			Hint = "Click: stab · quiet · from behind it puts them down for good",
			Attr = PRISON.ShivAttr,
			Only = "Career",
			Use = true,
			Swing = true,
			Cooldown = 0.35,
		},
	}),
	ItemOrder = packOrder({
		"CareerAxe",
		"CareerGrenade",
		"CareerSmokeBomb",
		"CareerMolotov",
		"CareerSpikeStrip",
		"CareerMedkit",
		"CareerNebulaTonic",
		"CareerOxygen",
		"CareerSpellBook",
		"CareerScooter",
		"CareerSkimmer",
		"Key_CareerCell",
		"CareerShiv",
		if HELI_STEAL then "Key_CareerHeli" else nil,
	}),

	-- A (phase 2): the gear catalogue (GEAR above) and its helpers. Pure: attributes only.
	Gear = GEAR,
	GearById = GEAR_BY_ID,
	toolAttr = toolAttr,
	starts = starts, -- (SCOOTER_START: is this gear everyone's from the first minute)
	startAttr = startAttr,
	countAttr = countAttr,
	kitAttr = kitAttr,
	count = gearCount,
	owns = owns,
	brings = brings,
	has = brings,
	kitSlots = kitSlots,
	kitList = kitList,
	kitAttrs = kitAttrs,
	spend = spend,
	give = give,
	upgradeAttr = upgradeAttr,
	-- (Inventory & drop: the loadout, dropping, the bag's one formula. Server Career/Storage.)
	lostAttr = lostAttr,
	outAttr = outAttr,
	Guns = GUNS,
	-- (ARSENAL: its guns' rows, for Config to take in as its own, and its numbers for Career/Arsenal.)
	GunRows = GUN_ROWS, -- (ORBITAL_STRIKE: and the controller's; SHOTGUN_FOR_SALE: and the shotgun's)
	Arsenal = if ARSENAL then { Guns = ARSENAL_GUNS, Grenade = ARSENAL_GRENADE, Dress = ARSENAL_DRESS } else nil,
	-- (ARSENAL_SPLIT: what the arsenal's shots break into, for Career/ArsenalSplit; nil with it off.)
	ArsenalSplits = if ARSENAL and ARSENAL_SPLIT then ARSENAL_SPLITS else nil,
	-- (ORBITAL_STRIKE: the strike's numbers and the one rule for where it lands, for server and
	-- client Career/Orbit; nil with it off.)
	Orbit = if ORBITAL_STRIKE then ORBIT else nil,
	orbitMark = orbitMark,
	GunById = GUN_BY_ID,
	headlamp = headlamp,
	kitOn = kitOn,
	kitName = kitName,
	kitKind = kitKind,
	itemOf = itemOf,
	gearOf = gearOf,
	droppable = droppable,
	isKitAttr = isKitAttr,
	BagBase = BAG_BASE,
	bagSize = bagSize,
	bagTotal = bagSize, -- (the old name, from when the kit shared the bag: the same number now)
	-- (Config: Items[id].Kit on the game's own items, and the rule Config.itemInReach asks.)
	KitItems = KIT_ITEMS,
	inReach = inReach,

	-- The heavy carry and the nitrogen (TONIC, tonicActive, heavyLevel above).
	Tonic = TONIC,
	tonicActive = tonicActive,
	heavyLevel = heavyLevel,
	-- 100% oxygen (OXYGEN, oxygenActive above).
	Oxygen = OXYGEN,
	oxygenActive = oxygenActive,
	-- The flying packs (PACKS above): their numbers by gear id, the lesser first in PackOrder, the
	-- one that's on, and "up by the oxygen or a pack".
	Packs = PACKS,
	PackOrder = PACK_ORDER,
	PackCrash = PACK_CRASH,
	packOn = packOn,
	packFlying = packFlying,
	flying = flying,
	-- The monster mask (MASK above): nil with MONSTER_MASK off; maskOn: is it on their face.
	Mask = if MONSTER_MASK then MASK else nil,
	maskOn = maskOn,
	-- The nitro sneakers (SNEAKERS above): nil with NITRO_SNEAKERS off; sneakersOn: on their feet.
	Sneakers = if NITRO_SNEAKERS then SNEAKERS else nil,
	sneakersOn = sneakersOn,
	SkimmerPerk = SKIMMER_PERK, -- (the skimmer's an ability, run by standing still: server Career/Hacker)
	fireReach = fireReach, -- (how far thrown fire may fly: the fireballs, the fire staff)
	WallsStopHands = WALLS_STOP_HANDS, -- (a building between you and loot: no "E", no take, no grab)
	LootRealistic = LOOT_REALISTIC, -- (each place's loot suits the place: server Career/LootPlaces)
	GearForever = GEAR_FOREVER, -- (what's bought is never lost or handed on: server Career/Storage)
	ScooterTricksSimple = SCOOTER_TRICKS_SIMPLE, -- (Space in the air is the only trick: client Career/Scooter)
	ScooterBoost = SCOOTER_BOOST, -- (Shift held: 60 mph)
	ScooterTrickChain = SCOOTER_TRICKS_SIMPLE and SCOOTER_TRICK_CHAIN, -- (Space mid-trick: the other trick)
	ScooterAtBase = SCOOTER_AT_BASE, -- (ridden at base camp too: server Career/Scooter)
	ScooterGuns = SCOOTER_GUNS, -- (a gun held and fired from it: server and client Career/Scooter)
	Chopper = CHOPPER, -- (the station's helicopter, stolen and flown: HELI_STEAL above)
	Moped = if MOPEDS then MOPED else nil, -- (mopeds by the houses, ridden and sold: MOPEDS above)
	Prison = PRISON, -- (the prison: an arrest's cell, its keys, the shiv; server Career/Jail)
	PoliceTasers = POLICE_TASERS, -- (tiers 1 and 2 carry a taser: server Career/Taser)
	Town = TOWN, -- (the night's own ground: the box a flight is kept in)
	walled = walled,

	-- C (phase 2): a grenade's throw, the same on the client's aim arc (client Career/Throw) and the
	-- server's projectile (server Career/Grenades). It leaves Forward studs in front of the head
	-- along the camera's look at Speed, plus Loft straight up; workspace.Gravity does the rest.
	Grenades = {
		Speed = 85, -- studs/s
		Loft = 12, -- studs/s up on top
		Forward = 1.6, -- studs ahead of the head it leaves from
		Fuse = 2.5, -- seconds from the throw
		Radius = 14, -- the blast (creatures; people knocked out); kills people within half
		SmokeRadius = 18, -- (phase 2d) a smoke bomb's cloud
		SmokeTime = 25, -- seconds, the last few fading
	},

	-- The jobs on the truck's map board (only one so far). `id` is what the server goes by.
	Heists = {
		{
			id = "Rural",
			name = "Rural Town",
			blurb = "A dozen houses off a county road. Lights on, people home.",
			note = "Cops are a long way out. Nobody out there locks a window.",
		},
		-- (PVP: the town brawl. `brawl` is what server Career/Session goes by; `button` the card's.)
		if PVP
			then {
				id = BRAWL.Id,
				name = "Town Brawl",
				blurb = "The same town with nobody home. Just the crew, and every weapon there is.",
				note = if BRAWL.Targets
					then "No end to the rounds. First to the count, or 7 AM."
					else string.format("No end to the rounds. First to %d, or 7 AM.", BRAWL.Kills),
				-- (BRAWL_DAY: the same line for a day brawl, the card's while DAY is picked.)
				noteDay = if BRAWL.Targets
					then "No end to the rounds. First to the count, or 7 PM."
					else string.format("No end to the rounds. First to %d, or 7 PM.", BRAWL.Kills),
				button = "START THE BRAWL",
				brawl = true,
			}
			else nil,
	},
	-- The town brawl's rules and numbers (BRAWL above); nil with PVP off.
	Brawl = if PVP then BRAWL else nil,

	Upgrades = UPGRADES, -- (above)
	-- The Hacking perk: its cards, rules and numbers (HACKING above), and gear sold only to the
	-- skilled (a GEAR entry's `needs`: the Skimmer).
	Hacking = HACKING,
	CardById = CARD_BY_ID,
	hackerLevel = hackerLevel,
	bestCard = bestCard,
	gearNeeds = gearNeeds,
	-- The Locksmith perk: your level, and the lockpick's hold at it (LOCKSMITH above).
	locksmithLevel = locksmithLevel,
	pickTime = pickTime,
	hotCuts = hotCuts,
	-- The store's rule: in a Career round, only at the truck's computer (inRound, atStore above).
	inRound = inRound,
	atStore = atStore,

	-- Free Creator Store audio. Each part adds its own entries in its own section (small edits only).
	Sounds = {
		-- A (core: base camp, truck, clock, selling)
		CareerTruckIdle = id(9112988114), -- 1988 Chevy Pickup Truck Idle 1 (ProSoundEffects) · the drive out
		CareerTruckStart = id(9125350177), -- 2003 Dodge Ram Truck Start (ProSoundEffects)
		CareerRollDoor = id(9113560502), -- Boxcar Door 1 (ProSoundEffects) · the truck's back: 1.7–3.8 s of it, a roll and the clunk (server Session's DOOR_SFX)
		CareerLever = id(9119727134), -- Switch Impact On Flip Up Large Metal 2 (ProSoundEffects)
		CareerCrateThud = id(9113480917), -- Body Fall Thud 1 (ProSoundEffects) · loot into the crate
		CareerCash = id(9116580704), -- Metal Desk Drawer 4 (ProSoundEffects) · the sale, quiet
		CareerGenerator = id(6989262222), -- Diesel Generator · (unused: the base camp's generator is off)
		CareerBirds = id(9113444532), -- Birds Peaceful 2 (ProSoundEffects): chirping, singing, a light wind · base camp by day
		-- B (map: neighborhood, houses, street lights)
		CareerFarDog1 = id(9113954868), -- Coyotes Gruff Barking 4 (ProSoundEffects) · a dog far off, pitched up
		CareerFarDog2 = id(9113956187), -- Coyotes Gruff Barking 13 (ProSoundEffects)
		-- C (loot: bag, car, truck, holding, rocks, windows)
		CareerGlass1 = id(9114592117), -- Glass Breaks 1 (ProSoundEffects) · a window put in
		CareerGlass2 = id(9114592245), -- Glass Breaks 3 (ProSoundEffects)
		CareerGlass3 = id(9114592510), -- Glass Breaks 7 (ProSoundEffects)
		CareerRockHit = id(9118597103), -- Rock Hit Dirt Impact 3 (ProSoundEffects) · a thrown rock lands
		CareerRockDrop = id(9117266254), -- Pebble Drop Roll Stone Impact On Concrete 1 (ProSoundEffects)
		CareerThud = id(9114742296), -- Gym Bag Thudding 6 (ProSoundEffects) · loot set down / stowed
		CareerBagZip = id(9113260699), -- Bag Zipper From Nylon Bag Backpack Luggage 1 (ProSoundEffects)
		CareerGrab = id(9113562807), -- Box Grab Department Store Type 10 (ProSoundEffects) · picked up
		-- C (phase 2: tools, safes, doors, grenades). All ids already used elsewhere in the game.
		CareerAxeDoor = id(1837829565), -- HIT-Door Slam 02 (APM) · the axe into a door (N1DoorBang's)
		CareerDoorBreak = id(9126239755), -- Wood Crack Thick Splintering Bursts Creaking (ProSoundEffects) · it gives
		CareerPick = id(9116785204), -- Metal Ratchet Small Ratchet Clicks 13 (ProSoundEffects) · hotwiring, slowed (a lockpick too till 2026-12-13: now soft Clicks, server Career/Tools.pickStart)
		CareerTorch = id(4772620521), -- Steam Hiss (pitched up) · a blowtorch at a safe (FlameLoop's)
		CareerSafeOpen = id(9116580704), -- Metal Desk Drawer 4 (ProSoundEffects) · a safe door swings
		CareerSafeBlown = id(9116546593), -- Metal Crash 4 (ProSoundEffects) · a safe door blown off
		CareerGlassCut = id(9118763010), -- Safety Glass 1 (ProSoundEffects) · the cutter, very quiet (N1Glass's)
		CareerClank = id(9116541944), -- Metal Clanks 2 (ProSoundEffects) · a grenade bounces; the axe off steel
		CareerPin = id(9117396530), -- Pistol Handling 1 (ProSoundEffects) · a grenade's pin (GunDry's)
		CareerBlast = id(9125484367), -- Deep Hits Big Reverberant Booms Rumbling (ProSoundEffects) · a grenade
		CareerBlastDebris = id(9114221795), -- Earthquake Debris 3 (ProSoundEffects) · ...and what comes down
		CareerPry = id(9126263691), -- Wood Groan Creak Opening Wood Chest Coffin 1 (ProSoundEffects) · boards pried (N1HatchCreak's)
		-- C (phase 2d: glass that takes rounds, the smoke bomb). Ids already in the game.
		CareerGlassHit = id(9118763010), -- Safety Glass 1 (ProSoundEffects), pitched up · a round through a pane
		CareerSmokeHiss = id(4772620521), -- Steam Hiss (pitched down) · a smoke bomb going (FlameLoop's)
		-- D (people: residents, cops, monsters)
		-- (Copies of Night 4's, so they outlive Camp Sundown.)
		CareerBark = id(9113956187), -- Coyotes Gruff Barking 13 (ProSoundEffects) · a dog out there
		CareerBark2 = id(9113954868), -- Coyotes Gruff Barking 4 (ProSoundEffects)
		CareerGrowl = id(9120788137), -- Wolf Growl 3 (ProSoundEffects)
		CareerDogBite = id(9120788992), -- Wolf Growls 3 (ProSoundEffects)
		CareerDogYelp = id(9113950627), -- Coyote Barks Howls Cries Echo 7 (ProSoundEffects)
		CareerHowl = id(9120790529), -- Wolf Howl Two Versions 1 (ProSoundEffects) · far off
		CareerTwig = id(9120966676), -- Wood Stick Break 15 (ProSoundEffects) · a dry branch underfoot
		CareerCuff = id(9116785204), -- Metal Ratchet Small Ratchet Clicks 13 (ProSoundEffects) · handcuffs
		CareerCarDoor = id(9113204879), -- Audi Car Door 1 (ProSoundEffects) · an officer gets out / in
		CareerCruiser = id(9112988114), -- 1988 Chevy Pickup Truck Idle 1 (ProSoundEffects) · the cruiser's engine
		CareerDispatch = id(9125774208), -- Police Radio Line Feed Radio Voices Static 1 (ProSoundEffects)
		CareerCopChase = id(1842577632), -- Police Chase (APMOfficial, Roblox-licensed, 2:53) · client Career/Heat, quiet, only while you're wanted (the user's call: police chases have music, the teacher's never)
		-- P (phase 2: residents, the party, guards, cameras, zip ties). All ids already used in the game.
		CareerParty1 = id(97476318292530), -- When We Danced in '34 (DistroKid) · the party's speakers (placeholder track)
		CareerParty2 = id(97945540700031), -- Radio Memories (DistroKid) · the party's speakers (placeholder track)
		CareerYell1 = id(9125652466), -- Male Scream Short Yelling Bursts Death Cries · the party scatters (pitched up)
		CareerYell2 = id(9125652949), -- Male Scream Short Yelling Bursts Death Cries, another take
		CareerZip = id(9113260699), -- Bag Zipper From Nylon Bag Backpack Luggage 1 · a zip tie pulled tight (pitched up)
		CareerSpark = id(9114543680), -- Fuse Box Switch Clicks (ProSoundEffects) · a camera or a speaker shorts out
		-- M (phase 2: creatures). Copies of the cut nights' (backup/removed-2026-12-11 shared Night3 / Night4).
		CareerCultCall = id(9125652466), -- Male Scream Short Yelling Bursts Death Cries · a robed one sees you (played low)
		CareerCultClaw = id(9125441917), -- Cloth Rips Tears Scissor Slashes On Material · its nails
		CareerCultGrunt = id(9116457892), -- Male Vocal Grunts Coughs Panting 4 · struck
		CareerCultDie = id(9114030411), -- Death Gasp Pained Gasps Short Inhales 12
		CareerGnomeWobble = id(9113560118), -- Bowl Wobble Impacts Ceramic Table 1 · one has noticed you
		CareerGnomeBite = id(9125466463), -- Creature Bite Pterodactyl Crunch Flying Bug · at the ankle
		CareerGnomeHit = id(9113560108), -- Bowl Wobble Impacts Ceramic Table 2 · chipped
		CareerGnomeBreak = id(9117859288), -- Pottery Breaks 4 (ProSoundEffects) · smashed
		CareerGnomeScrape = id(9113807250), -- Cinder Block Slide On Stone Surface Course 4 · moving behind you
		-- Lead (phase 2d: the park)
		CareerFountain = id(9120557306), -- Water Fountain 1, Huntington Park exterior: splashing, plopping (ProSoundEffects) · the park's fountain, looped
		-- The nitrogen (ids already in the game)
		CareerTonicCap = id(9118763010), -- Safety Glass 1 (ProSoundEffects), pitched up, quiet · the vial's stopper
		CareerTonicDrink = id(9120578500), -- Water Runs On Metal 3 (ProSoundEffects), short and quiet · a swallow (N1CarPour's)
		-- 100% oxygen (ids already in the game)
		CareerOxygenValve = id(9119717523), -- Switch Click On Or Off Toggle Button 2, low · the cylinder's valve (Click's)
		CareerOxygenHiss = id(4772620521), -- Steam Hiss, pitched down · the gas into the mask, the long breath (FlameLoop's)
		CareerOxygenInhale = id(9114030411), -- Death Gasp Pained Gasps Short Inhales 12, quiet · a breath in through the mask (CareerCultDie's)
		CareerOxygenExhale = id(9113586144), -- Breath Exhale 17 (ProSoundEffects), unpitched · out through the mask (MonsterBreath's)
		CareerOxygenPant = id(9116457892), -- Male Vocal Grunts Coughs Panting 4 · running out of it (CareerCultGrunt's)
		CareerOxygenWind = id(4772620521), -- Steam Hiss, pitched right down · the air rushing past at speed (FlameLoop's)
		-- Hacking: the ATM and the skimmer (ids already in the game)
		CareerDial911 = id(118759737341530), -- 9-1-1 on a phone's keypad, then the ringback (our own: assets/sounds/Dial911.wav) · a resident calling the police (client People)
		CareerKeyBeep = id(9119717523), -- Switch Click On Or Off Toggle Button 2, pitched right up, quiet · a key, the reader's chirp (Click's)
		CareerCashFeed = id(9118047781), -- Ratchet Wrench Gear Winding 3, pitched up · the ATM's dispenser feeding notes out (Crank's)
		-- The flying packs (ids already in the game)
		CareerPackMotor = id(6989262222), -- Diesel Generator, quiet · the rotor pack's little motor chugging, looped on the wearer (GeneratorRun's)
		CareerPackChop = id(123796710194563), -- Whoosh Swinging Sound, pitched down · one rotor blade going by, once for each (Swing's)
		CareerPackJet = id(4772620521), -- Steam Hiss, pitched down and up · the jetpack's rockets, looped on the wearer: a hiss on the pilot flames, a roar lit (FlameLoop's)
		CareerPackBurst = id(9125484367), -- Deep Hits Big Reverberant Booms Rumbling, pitched up, quiet · the rockets catching (CareerBlast's)
		-- The town brawl's weather (Shared.BrawlWeather; client Career/BrawlWeather). The two rains were
		-- this repo's own until the horror game left with them on 2026-12-13; the rest are in the game.
		BrawlRain = id(9112854438), -- Rain On Leaves 1 (ProSoundEffects) · rain out of doors, looped
		BrawlRainRoof = id(9112853653), -- Rain Hitting Roof 2 (ProSoundEffects) · ...and under a roof, looped, muffled
		BrawlGale = id(9116258071), -- Leaves Rustle Wind Blowing Through Trees 1, pitched down, loud · a storm's wind, looped (WoodsWind's)
		BrawlGaleRoar = id(4772620521), -- Steam Hiss, pitched right down · the roar under a hurricane's wind, looped (FlameLoop's)
		-- The orbital strike (ids already in the game)
		CareerOrbitBeep = id(9119717523), -- Switch Click On Or Off Toggle Button 2, pitched right up · the count's beeps, and the button (Click's)
		CareerOrbitTone = id(4227579935), -- Fluorescent Light Hum (loop), pitched up as it comes · the rising tone (LightHum's)
		CareerOrbitShaft = id(4772620521), -- Steam Hiss, pitched down, short · the shaft coming down (FlameLoop's)
		CareerOrbitBoom = id(9125484367), -- Deep Hits Big Reverberant Booms Rumbling, pitched down · the strike landing (CareerBlast's)
		CareerOrbitRumble = id(236328669), -- ThunderFarDist4 · what rolls away after it (Thunder's)
	},
}
