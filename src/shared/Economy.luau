-- ModuleScript → ReplicatedStorage.Shared.Economy
-- The progression economy (2026-12-14): what everything costs, and what the guns' rounds cost.
-- The owner: "ideally when a player starts, they really only have the flashlight and 200 bucks, so
-- they can buy a bat ... and each gun you can buy ammo, dependent on the fire rate of the gun,
-- let's be somewhat generous, and other items, and of course the energy weapons are the most
-- expensive along with the jetpack, helicopter backpack, pure oxygen, fire staff, napalm, minigun,
-- and whatever else, , cost should be scaled and fair accordingly, the axe should also be a bit
-- pricey, and whatever else, scale the prices accordingly, as we want to make players really grind
-- for the good stuff". And: "of course in the regular mode, players will eventually need to reload
-- there gun after an amount of use, so remember to add that".
--
-- Nothing here is required by anything it requires: it's plain numbers and the functions that lay
-- them over the game's own tables, so Shared.Config and Shared.Nights.Career (which Config
-- requires) both read it. The old numbers stay where they always were (each row in Config and in
-- Shared.Nights.Career keeps its own, and is given `Was` / `was` = that number when a new one is
-- laid over it); they are repeated in the comments here, old → new.
--
-- What a job pays (measured 2026-12-14 in one town, every piece of loot counted by its Value: 518
-- pieces worth $111,653; the twenty ordinary houses 245 pieces for $24,824, their small and medium
-- ones about $71 a piece; the mansion $45,181, the tech shop $15,240, the abandoned house $12,534,
-- the police station $10,320). From that, by sum, not by play:
--   a new player, an 8-slot bag, no tools, ordinary houses, 3 bagfuls     about  $1,500 a job
--   mid game, a 12 to 14 slot bag, the tools, a safe or two               about  $6,000 a job
--   geared, a 20-slot bag, heavy lifting, the mansion and the shops       about $25,000 a job
-- The ladder under those: the first jobs buy the bat, the tools and a pistol; the middle ones the
-- axe, the scooter, the AK-47 and the flamethrower; the top is two to seven geared jobs a thing.
-- (Measured again 2026-12-15 with each place's loot suited to the place, Shared.Nights.Career's
-- LOOT_REALISTIC, by `night career loot "audit"` in one town: 497 pieces worth $117,737, $116,151
-- expected, and about $10,600 more in the safes; an ordinary home $856, a rich one $3,751, the
-- mansion $56,269, the tech shop $13,063, the police station $11,553, the abandoned house $10,456.
-- The three sums above still stand. With PRICE_AUDIT the AK-47 comes with the first jobs.)
-- (2026-12-17, PRICES_EASY below: the owner sets the prices by "peeps will only [make] like 2k a
-- night", so every price is a fifth: a pistol is one such night, the AK-47 two and a half, the
-- dearest things twelve.)

local Perks = require(script.Parent.CareerPerks) -- (the endgame perks' ladders: it requires nothing)

local Economy = {}

-- The prices below over the game's own. `false`: every price exactly as it was (each row's own
-- number: Config.Guns' Price, Config.Perks', Config.Shop's Packs, Shared.Nights.Career's GEAR
-- price and UPGRADES prices).
Economy.PRICES = true
-- Rounds are bought. Every gun fires from a magazine (R, or the click on an empty one, changes
-- it), and the magazines from a reserve that only the store's boxes fill: the AK-47, the fire
-- guns and the staff run dry like the rest, a belt or a cell is no longer full again at every
-- job's start, and what's left is saved with the gun. A tester (Config.TestUnlock) and a fighter in
-- the town brawl never run out, as before. `false`: the guns exactly as they were: the AK-47, the
-- flamethrower, the napalm launcher and the fire staff never run dry, the minigun's belt and the
-- arsenal's cells are full at every job's start, nothing but the pistol's box is sold, and no
-- count of rounds is saved but the pocket's.
Economy.AMMO = true
-- With AMMO: a job's start fills every belt and cell again for nothing, as it always did (boxes
-- are then only for the middle of a job). `false`: it doesn't; a gun you bring that has less than
-- FreeMags magazines left is topped up to that, so nobody starts a job with a gun that only clicks.
Economy.JOB_REFILL = false
-- Rounds in bulk (2026-12-15, the owner: "when buying bullets, make it so players can multiply the
-- amount they're buying by 10x, so by default you buy a certain amount, but you can press some thing
-- to increase the amount you wanna buy by 10x, up to 2 times, so you can see how much it'd cost ...
-- of course, it'd be nice if a player but more in bulk, we give them some extra bullets"). With
-- AMMO: wherever rounds are sold (the truck computer's rounds rows, the lobby's box for the pistol)
-- one control, a button and the X key, steps the order ×1, ×10, ×100 and round again (Economy.Bulk
-- below: each step's multiplier and the share of rounds it gives free on top). The row says how many
-- rounds the order is, how many come free, and both buy buttons price the whole order: cash is the
-- box's price times the multiplier, Robux by RobuxPoints from that cash.
-- What's bought goes to a reserve kept with the truck, a count for each gun, saved (the record's
-- Career.Reserve; the player attribute Config.reserveAttr). The gun still carries what it always
-- did (its Cap: the hotbar's count), and is topped up from the reserve by itself wherever the truck
-- is: when the session reaches base camp, when a job starts, at 7 AM, on the truck's computer, in
-- the lobby, and the moment an order lands (server/Gun.topUp). So an order is always a whole box
-- (there's room for it in the truck), never the part of one that fits the gun.
-- `false`: one box an order, or what's left under what the gun carries for its share of the price,
-- as it was; no control, no reserve (one a record already holds is written back untouched).
Economy.BULK_ROUNDS = true
-- Hearts are bought (2026-12-15, the owner: "ensure that you can buy hp, starting from 1 hp, to
-- the max of 5hp, like in the game, you start with 1 hp for regular players, but for now we're in
-- the test mode"). The hearts on the HUD's bottom left are lives: how many times you can go down
-- on a job. true: in Career everyone starts every job with 1 heart, whatever the truck's mode
-- (Easy, Medium and Hard all start at 1: the mode's own 3, 2 and 1 are not read), and the Second
-- chance upgrade ("Lives") has four levels, a heart each: 2, 3, 4 and 5 hearts, HeartsMax at the
-- most whatever a record says. A record that holds level 1 or 2 keeps its level (2 or 3 hearts).
-- A tester with Config.TestUnlock on still has Config.TestLives (100), as before. The truck's
-- panel in the lobby (client UI/Tents) no longer draws a mode's hearts, since a mode gives none.
-- `false`: today's rule exactly: a job's lives are the mode's (Easy 3, Medium 2, Hard 1) plus the
-- upgrade's two levels, and the panel draws them.
-- (2026-12-16, the owner, after a first night with a friend: "my friend, even tho we scheduled on
-- easy mode, wasn't able to revive after being downed for the night, he should have 3 revives",
-- "it says out of hearts for me, you should have 3 hearts if on easy mode, each is a life if you
-- die". Off: with LIVES_MODE_CAP below, a job's hearts are the truck's mode's for everyone, Easy
-- 3, Medium 2, Hard 1, with nothing bought; Second chance adds none and is not sold (Shared.
-- Nights.Career's `unsold`), and a level a record holds stays in the record. `true` is the
-- 2026-12-15 rule above: one heart to start, the rest bought.)
Economy.HEARTS_FROM_ONE = false
Economy.HeartsStart = 1
Economy.HeartsMax = 5
-- The truck's mode is the most hearts there are (2026-12-15, the owner, of the request above and
-- of Config.TestLives' "give me like 100 hp ... 5 hearts showing visibly, and then a +95x": "also
-- my mistake, when i said 95 hearts, I THOUGHT THAT WAS THE HP BRO, like how many bullets and
-- whatever damage you take, no, you cant buy more than 3 lives per the game, you can buy more hp,
-- and whatnot, like i thought the hearts were the hp, as i dont see a healthbar for us, in any
-- case i was referring to give us a hugge healthbar so i dont die instantly, max lives will only
-- ever be three, and that's on easy mode, medium 2, hard 1"). Hearts are lives; health is its own
-- bar now (client UI/HUD's HEALTH_BAR) and its own upgrade ("Health": 25 more a level).
-- true: nobody ever has more hearts on a job than the truck's mode gives (Config.Modes' Lives:
-- Easy 3, Medium 2, Hard 1). With HEARTS_FROM_ONE a regular player still starts a job with 1 and
-- buys the rest, so a job's hearts are the smaller of 1 + their Second chance level and the
-- mode's: the upgrade has two levels (the second and the third heart), on Medium only its first
-- level counts and on Hard it adds none (its row in the store says so). A record that holds
-- level 3 or 4 keeps its number and reads as the top. A tester with Config.TestUnlock on has the
-- mode's full count without buying anything (3, 2 or 1: Config.TestLives is not read); what
-- keeps a tester on their feet is Config.TestHealth. The truck's panel draws each mode's hearts
-- again, as the most there are, and the HUD never draws more than three. (With HEARTS_FROM_ONE
-- off as well, a job's hearts are the mode's for everyone and Second chance adds none.)
-- `false`: the rule above this one exactly: with HEARTS_FROM_ONE 1 heart and four levels up to
-- HeartsMax (5) whatever the mode, a tester's Config.TestLives (100, the HUD's "+95x"), and no
-- hearts on the truck panel's mode buttons.
Economy.LIVES_MODE_CAP = true
-- The price audit (2026-12-15, the owner: "set standard prices for each weapon and upgrade and to
-- buy bullets and whatever else such that the more op items will cost way more ... of course we'd
-- want to make it a bit grindy", then: "but that's just so the game isn't broken or you dont get OP
-- too fast"). Every price a regular player can pay was set beside what the thing does by the game's
-- own numbers (`night career econ power`: a round's damage, the seconds between two with the button
-- down, the magazine and its reload, the reach; the speeds, the blasts and the town's loot from
-- their own tables), and the 2026-12-14 table held up but for three guns whose price and power had
-- come apart (AUDIT, under the tables below: each with why). true: those three are laid over the
-- tables; a gun's box of rounds follows its price by the rule further down, as it always did.
-- `false`: the 2026-12-14 numbers exactly, every one (the tables below as they stand).
Economy.PRICE_AUDIT = true
-- The owner's own prices (2026-12-15, with the list of every weapon in hand: "okay the player
-- starts with say 200 dollars, they can buy a bat for 150, the 9mm costs 10k, the ak47 costs 25k,
-- flamethrower 50k, napalm launcher, 70k, electric lance, 30k, fire staff 120k, minigun 50k,
-- laser auto rifle, 70k, laser minigun, 80k, prism laser 60k, plasma caster 60k, tesla gun 70k,
-- rocket launcher 90k, plasma bomb launcher 100k, jetpack is 120k, helicopter backpack is 80k,
-- fire axe is 8k, spell book is 40k, pure oxygen is 15k, the nitrogen is 5k, and uh, everything
-- else is about about fair", "under the assumption that a good player could make like 25k a
-- night"). true: those twenty are laid over the tables and the audit (OWNER, under them); a
-- gun's box of rounds follows its price by the rule further down. `false`: the audit's numbers.
Economy.PRICES_OWNER = true
-- The revive fee (2026-12-15, the owner: "and maybe if a player dies, and runs out of lives or
-- everyone dies, they can pay some revive fee as well"). true: on a job, a player with no hearts
-- left has a way back on the down screen (client Spectate, where GET BACK UP stands with a heart
-- to spare): two buttons side by side, the fee in cash and its price in Robux, and the key that
-- gets you up (Space, Enter, a pad's A) pays the cash one with enough cash and opens the Robux
-- purchase without. Paid, they stand up exactly as a heart stands them up (in the back of the
-- truck) with ReviveHearts hearts. The fee is ReviveFee for a player's first paid revive of a job
-- and ReviveGrowth times the one before for each after it ($2,500, $5,000, $10,000 ...); the
-- next job starts from ReviveFee again. Its price in Robux is the rule's from that cash
-- (robuxFor: 12, 12, 24, 49, 199, then 299 for every one after; with ROBUX_TOP_299 off: 12, 24,
-- 49, 99, 299, then 399). And with the whole crew out the
-- truck doesn't pull out at once: it waits ReviveWait seconds, counted down on the down screen,
-- for anybody to pay; one of them back up and it stays, nobody and it leaves as it always did. A
-- crew of one counts. A tester's hundred lives never run out and nobody is out in the town
-- brawl, so neither meets it. (LIVES_MODE_CAP: a tester has the mode's hearts, runs out like
-- anyone and meets it.) Server Career/Revive; Config.reviveFee is the rule both ends read.
-- `false`: out of hearts is out till the truck's home, and the truck leaves as soon as the last
-- of the crew is out, as it was.
Economy.REVIVE_FEE = true
-- (2026-12-18, the owner: "cost to revive should be lowered to 500 dollars". On the 2026-12-16
-- scale, as every price here: PRICES_EASY makes it $500, then $1,000, $2,000 ... It was 5000,
-- $1,000 at the easy prices.)
Economy.ReviveFee = 2500 -- dollars: a player's first paid revive of a job
Economy.ReviveGrowth = 2 -- × the one before, for each paid revive after it in that job
Economy.ReviveHearts = 1 -- hearts they stand up with
Economy.ReviveWait = 20 -- seconds the truck waits when the whole crew is out
-- ...and how much longer at the most while one of them has Roblox's purchase open (the prompt on
-- their screen, or bought and its receipt on the way): a revive paid for in the last seconds
-- still stands them up, where the truck gone would turn it into its fee in cash.
Economy.ReviveBuyWait = 30
-- A crew mate brings you back (2026-12-18, the owner: "if a player is dead, then the medkit
-- should still possibly work, or they can go up to your body to pay the 1k"). true: where a
-- player out of hearts fell there is a prompt for the rest of the crew, E held ReviveMateHold
-- seconds: it spends one of the mate's medkits if they carry one, else it takes the dead
-- player's fee (Config.reviveFee, the one their own button asks) out of the mate's cash. Either
-- way they stand up where they fell with ReviveHearts hearts, as their own button stands them
-- up in the truck. A medkit is no paid revive: only the cash one makes the next fee dearer.
-- Needs REVIVE_FEE. `false`: only the player's own two buttons, as it was.
Economy.REVIVE_BY_MATE = true
Economy.ReviveMateHold = 3 -- seconds of E on the body
Economy.ReviveMateReach = 9 -- studs from where they fell

-- The orbital strike (Shared.Nights.Career's ORBITAL_STRIKE; 2026-12-15, the owner: "so you buy
-- the controllers, and each orbital strike "ammo" costs 10k each, the controller itself costs
-- 50k", then of the strikes: "okay nevermind, make the orbital strike beacon cost like 2k instead
-- of 10k each"). The controller is bought once and kept, as every weapon is; a beacon is one
-- strike, sold on the store's rounds rows one an order (×10 and ×100 as any rounds: Bulk below,
-- 11 for $20,000 and 120 for $200,000). In Robux by the rule (robuxFor): the controller 49, a
-- beacon 12, ten 24, a hundred 299 (with ROBUX_TOP_299 off: 99, 12, 49 and 399).
Economy.Orbit = {
	Controller = 50000, -- dollars: "the controller itself costs 50k"
	Beacon = 2000, -- dollars a strike: "like 2k instead of 10k each" (10000 as first given)
	ComesWith = 1, -- beacons in a controller when it's bought (every gun comes loaded; 0: none)
	Carry = 5, -- beacons the controller carries on a job; the rest wait in the truck's reserve
}

-- What a player's `nth` paid revive of a job costs (1: the first).
function Economy.reviveFee(nth: number): number
	return math.floor(Economy.ReviveFee * Economy.ReviveGrowth ^ (math.max(1, math.floor(nth)) - 1))
end
-- The loot bag when you go down (2026-12-15, the owner: "also, reviving shouldnt make you drop and
-- lose all your loot, it should stay in your inventory, but if say you're player with other people
-- and then you die, and its 7am, you should lose all the loot you picked up in your inventory
-- since you were dead, other players should bring back whatever they had in their inventory").
-- Three switches, each on its own.
-- DOWN_KEEPS_BAG. true: going down on a job takes nothing out of the loot bag. Caught, shot, a
-- fall, arrested, with a heart to spare or without: the bag is as it was while they lie there
-- and when they stand up again, on a heart or for the fee. `false`: as it was: every fall, with
-- a heart to spare or not, spills the bag where they fell (server Career/Storage.dropBag: each
-- thing back on the ground as loot, anybody's to pick up).
-- Not falls, and as they were either way: quitting the game mid-job spills the bag where they
-- stood, and the cult carrying somebody off to its cell (Career/Creatures) leaves their bag where
-- it took them. Only loot is ever in the bag: weapons and gear are the kit's, never part of this.
Economy.DOWN_KEEPS_BAG = true
-- BAG_RIDES_HOME. Until now the truck's leaving emptied every bag: only what was loaded in the
-- truck came home, and what was still on the crew was counted in base camp's line as "N left out
-- there", on their feet or not. true: what's in the bag of a player who's with the truck when it
-- pulls out comes home with them. It's unloaded behind the truck with the truck's own load, to
-- carry to the crate and sell like the rest, and base camp's line counts it ("... 8 of them from
-- the crew's bags."). Nothing comes home from a town brawl, as before. `false`: every bag is
-- emptied when the truck leaves, as it was.
Economy.BAG_RIDES_HOME = true
-- OUT_AT_SEVEN_LOSES_BAG (read only with BAG_RIDES_HOME). true: a player who is out when the truck
-- pulls out (down with no heart left and not revived, at 7 AM or when it leaves early with
-- everybody out) loses what's in their bag: not sold, not paid, not brought home. They're told
-- on the black screen as the truck leaves ("... You're out of hearts: your bag stays out there.")
-- and again at base camp under the truck's line, with how many things and what they were worth.
-- A player down with a heart to spare is not out (they could stand up): their bag comes home.
-- What's loaded in the truck comes home whoever loaded it. `false`: a bag comes home with its
-- player, out or not.
Economy.OUT_AT_SEVEN_LOSES_BAG = true

-- Prices ------------------------------------------------------------------------------------------

-- Config.Guns' Price, by Id (old → new).
local GUNS: { [string]: number } = {
	Pistol = 1200, -- 120
	Rifle = 7500, -- 400 (the AK-47)
	-- (2026-12-18, new: Career's SHOTGUN_FOR_SALE. Over the pistol and under what the audit
	-- makes the AK-47, 1500; the owner's list below is what's charged.)
	Shotgun = 1350,
	Flamethrower = 9000, -- 350
	NapalmLauncher = 30000, -- 500
	FireStaff = 40000, -- 1200
	Minigun = 45000, -- 1800
	LaserRifle = 48000, -- 2400
	ElectricLance = 52000, -- 2600
	PrismLaser = 64000, -- 3200
	PlasmaCaster = 72000, -- 3600
	TeslaGun = 80000, -- 4000
	LaserMinigun = 96000, -- 4800
	RocketLauncher = 110000, -- 5500
	PlasmaBomb = 180000, -- 9000
}
-- Config.Perks' Price (the gun lights).
local PERKS: { [string]: number } = {
	GunLight = 500, -- 90
	SuperLight = 1200, -- 150
}
-- Config.Shop's Packs, by the pack's place in its list (one charge, three charges).
local PRANKS: { [string]: { number } } = {
	Slap = { 40, 100 }, -- 8, 20
	Jumpscare = { 60, 150 }, -- 12, 30
	Fart = { 30, 75 }, -- 6, 15
}
-- Shared.Nights.Career's GEAR price, by id (a consumable's is its pack's).
local GEAR: { [string]: number } = {
	Flashlight = 50, -- 25
	Bat = 150, -- 40 (inside the 200 a new player starts with)
	Crowbar = 400, -- 200
	Lockpick = 600, -- 250
	WindowCutter = 700, -- 300
	Skimmer = 2000, -- 250
	MonsterMask = 2000, -- (2026-12-16, new: "it should only cost like 2k or something, cheap"; its row's own price too)
	Blowtorch = 2500, -- 450
	Axe = 4000, -- 350 ("the axe should also be a bit pricey")
	-- (2026-12-16, the owner: "make it so a user can start with a scooter for 50 bucks, so they can
	-- buy a scooter and a bat": with the bat's 150 it is the 200 a new player starts with. It was
	-- 5000 here, 750 on its own row. 2026-12-18: "players start the game with a scooter in their
	-- inventory", Shared.Nights.Career's SCOOTER_START: everyone has it, so nobody is asked this
	-- price while that switch is on.)
	Scooter = 50,
	SpellBook = 18000, -- 1200
	RotorPack = 60000, -- 3000 (the "helicopter backpack")
	Jetpack = 130000, -- 6500
	-- (2026-12-16, new: "add some sneakers that let you run super fast in the game and jump super
	-- fast, like pure nitrogen"; its row's own price too. One buy is the top of both ladders,
	-- Speed's 65,300 and Jump's 25,300 (90,600 together: 36 studs/s and 19 studs), and with the
	-- shoes' first three levels (3,300) it runs at 44, which no ladder reaches: so more than the
	-- two put together. The nitrogen it stands in for is 1,000 a breath of three minutes: a
	-- hundred breaths. Under the jetpack's 120,000, which flies; four geared jobs. At 100,000
	-- it's the top Robux price too.)
	NitroSneakers = 100000,
	ZipTie = 100, -- 50, five
	SmokeBomb = 300, -- 100, two
	SpikeStrip = 500, -- (2026-12-18, new: Shared.CareerDefenses' SPIKE_STRIP; two. Over the smoke bombs, which only hide you)
	Medkit = 300, -- 150, one
	Grenade = 450, -- 120, three
	Molotov = 500, -- 150, three
	NebulaTonic = 2000, -- 180, five breaths of nitrogen
	PlasmaGrenade = 4000, -- 600, two
	Oxygen = 25000, -- 2500, five breaths ("pure oxygen")
}
-- Shared.Nights.Career's UPGRADES prices, by id: a price a level.
local UPGRADES: { [string]: { number } } = {
	Speed = { 400, 900, 2000, 4000, 7000, 11000, 16000, 24000 }, -- 150, 320, 650, 1100, 1700, 2500, 3500, 5000
	Jump = { 400, 900, 2000, 4000, 7000, 11000 }, -- 150, 320, 650, 1100, 1700, 2500
	Bag = { 300, 700, 1500, 3000, 5500, 9000 }, -- 120, 260, 480, 850, 1400, 2200
	Stamina = { 300, 800, 2000 }, -- 100, 240, 480
	-- (HEARTS_FROM_ONE: four levels, the second, third, fourth and fifth heart. The first two are
	-- the 2026-12-14 prices of its two levels; the fourth heart is a geared job, the fifth three.
	-- The row's own old-scale list is Shared.Nights.Career's: 450, 1000, 2200, 4500.)
	-- (LIVES_MODE_CAP: two levels again, the second and the third heart, at those first two prices.)
	Lives = if Economy.HEARTS_FROM_ONE and not Economy.LIVES_MODE_CAP
		then { 2500, 8000, 25000, 75000 }
		else { 2500, 8000 }, -- 450, 1000
	Armor = { 1000, 2500, 5000, 9000, 15000 }, -- 300, 600, 1000, 1600, 2400
	Quiet = { 500, 1500, 4000 }, -- 140, 300, 600
	Health = { 600, 1800, 4500 }, -- 160, 360, 700
	Regen = { 800, 2200, 5000 }, -- 200, 450, 800
	Headlamp = { 900 }, -- 220
	Heavy = { 1500, 6000 }, -- 250, 700
	Hotwire = { 2500 }, -- 350
	Hacker = { 1500, 4500, 10000 }, -- 300, 700, 1300
	Locksmith = { 1500, 5000 }, -- 300, 800
	Spotter = { 1200 }, -- 280
	Rider = { 3000 }, -- (2026-12-15: riding a moped, Shared.Nights.Career's MOPEDS. Between Hotwiring and the scooter)
	-- (2026-12-16: the drop boxes along a town's roads, Shared.CareerHaul's DROP_BOXES and its
	-- Boxes.Price. For the whole crew, and it saves the walk to the truck all night: over the
	-- moped, under the biggest bag's last level.)
	DropBoxes = { 6000 },
	-- (2026-12-18, new: Shared.CareerDefenses' SCANNER and INSULATED. Each is a job or so of a
	-- new player's, under the drop boxes: they help against the police and carry nothing home.)
	Scanner = { 5000 },
	Insulated = { 7500 },
}
-- (2026-12-18, new: the endgame perks, Shared.CareerPerks, where the owner's words and each
-- ladder are. Its prices are the dollars charged; here on the 2026-12-16 scale like the rest, so
-- PRICES_EASY brings them back to what that file says. The early levels are a good night's
-- money; the top of a ladder is tens of nights, or what a bank, the lab or the casino pays.)
for _, row in Perks.Rows :: { [string]: any } do
	local list = {}
	for i, price in row.Prices do
		list[i] = price * 5
	end
	UPGRADES[row.Perk] = list
end
-- PRICE_AUDIT: what's laid over the tables above, by the table and the id (2026-12-14's → the
-- audit's). The damage a second is a round's Damage over the seconds between two with the button
-- down, then with its reloads counted (measured from the rows as played, 2026-12-15).
local AUDIT: { [string]: { [string]: number } } = {
	Guns = {
		-- 7500. The AK-47 was priced as the step up from the pistol when it never ran dry. Since
		-- rounds are bought (AMMO) it does less than the pistol by every number but two: 9.1 a
		-- second firing against 15.4, 5.7 against 8.1 with reloads, 240 against 336 in all it
		-- carries, and louder; its reach (200 against 150) and its 30 rounds a magazine are what it
		-- has over it. So it stands beside the pistol, a little over. (Should the AK-47 be made to
		-- hit harder, in Shared.Config, this line is the one to take out.)
		Rifle = 1500,
		-- 52000. The lance was dearer than the laser auto rifle and the minigun, and does less
		-- than either: 8.7 a second, 6.4 with reloads, at 9 studs, against 22.7 and 12.5 at 260.
		-- Being quiet and flooring what it strikes is all it has over them: the cheapest of the
		-- arsenal, level with the napalm launcher.
		ElectricLance = 30000,
		-- 96000. Priced before it was made faster (Shared.Nights.Career's LASER_MINIGUN_FAST: 100
		-- bolts a second where it was 57): 50 a second, 32.5 with reloads, more than twice
		-- anything else that fires rounds, and it was cheaper than the rocket launcher. Now over
		-- the rocket launcher and the jetpack, under the plasma bomb launcher.
		LaserMinigun = 150000,
	},
}
-- (What the audit changed, for `night career econ prices` and the report: [table][id] = { Was =
-- the 2026-12-14 price, Now = the audit's }. Filled whether the switch is on or not.)
Economy.Audit = {}
for name, list in AUDIT do
	local prices: any = if name == "Guns" then GUNS elseif name == "Perks" then PERKS else GEAR
	Economy.Audit[name] = {}
	for id, price in list do
		Economy.Audit[name][id] = { Was = prices[id], Now = price }
		if Economy.PRICE_AUDIT then
			prices[id] = price
		end
	end
end
-- PRICES_OWNER: the owner's prices, by the table and the id (the starting 200 and the bat's 150
-- were so already). Laid on last, over the audit's three.
local OWNER: { [string]: { [string]: number } } = {
	Guns = {
		Pistol = 10000,
		-- (2026-12-18, the lead's number on the owner's scale, not the owner's own: "cheaper than
		-- the ak47 i'd imagine". Half way from the pistol to it: $3,000 at the easy prices.)
		Shotgun = 15000,
		Rifle = 25000, -- (the AK-47)
		ElectricLance = 30000,
		Flamethrower = 50000,
		Minigun = 50000,
		PrismLaser = 60000,
		PlasmaCaster = 60000,
		NapalmLauncher = 70000,
		LaserRifle = 70000,
		TeslaGun = 70000,
		RocketLauncher = 90000,
		-- (80000 as first given; then, told it does over twice any other gun and sat under the
		-- rocket launcher: "fine update the laser minigun to be worth 90k than".)
		LaserMinigun = 90000,
		PlasmaBomb = 100000,
		FireStaff = 120000,
	},
	Gear = {
		NebulaTonic = 5000, -- (five breaths of nitrogen)
		Axe = 8000,
		Oxygen = 15000, -- (five breaths, "pure oxygen")
		SpellBook = 40000,
		RotorPack = 80000, -- (the "helicopter backpack")
		Jetpack = 120000,
	},
}
-- (What the owner's prices changed: [table][id] = { Was = the price under them, Now = theirs }.)
Economy.Owner = {}
for name, list in OWNER do
	local prices: any = if name == "Guns" then GUNS else GEAR
	Economy.Owner[name] = {}
	for id, price in list do
		Economy.Owner[name][id] = { Was = prices[id], Now = price }
		if Economy.PRICES_OWNER then
			prices[id] = price
		end
	end
end
-- PRICES_EASY (2026-12-17, the owner: "make the prices more reasonable in the regular game for
-- everything, assuming peeps will only like 2k a night, we dont want to torture them, like the
-- pistol should only be 2k now, the ak47, 5k, and so on, just bring prices down a lot more", and:
-- "update all the prices and in-game dollar costs accordingly based on the scaling i established
-- for the ak47 and pistol, so like an 80% price reducition for everything i guess"). true: every
-- dollar price is EasyShare, a fifth, of what the tables, the audit and the owner's own list
-- above make it: every gun, gun light, tool, pack, upgrade level and prank, the orbital strike's
-- controller and its beacons, and the revive fee. The pistol's $10,000 is $2,000 and the AK-47's
-- $25,000 is $5,000, as asked; the dearest things, the fire staff and the jetpack, are $24,000.
-- A box of rounds follows its gun's price as it always did (BoxShare), so it is a fifth too.
-- Rounded to a number a till shows well: the nearest $100 from $1,000 up, $10 from $100, $5
-- under that, and never less than $5. What a job pays and the $200 a new player starts with are
-- not prices and are as they were (the bat and the scooter, $150 and $50 to fit that $200, are
-- $30 and $10). Laid on last, over everything. `false`: every price as it stood on 2026-12-16.
Economy.PRICES_EASY = true
Economy.EasyShare = 0.2
local function eased(price: number): number
	local p = price * Economy.EasyShare
	local step = if p >= 1000 then 100 elseif p >= 100 then 10 else 5
	return math.max(5, math.floor(p / step + 0.5) * step)
end
-- (What the easy prices changed, for `night career econ prices` and the report: the price each
-- thing had under them. Filled whether the switch is on or not; a list for an upgrade or a prank.)
Economy.Easy = { Guns = {}, Perks = {}, Gear = {}, Upgrades = {}, Pranks = {}, Fees = {} }
for name, prices in { Guns = GUNS, Perks = PERKS, Gear = GEAR } :: { [string]: { [string]: number } } do
	for id, price in prices do
		Economy.Easy[name][id] = price
		if Economy.PRICES_EASY then
			prices[id] = eased(price)
		end
	end
end
for name, lists in { Upgrades = UPGRADES, Pranks = PRANKS } :: { [string]: { [string]: { number } } } do
	for id, list in lists do
		Economy.Easy[name][id] = table.clone(list)
		if Economy.PRICES_EASY then
			for i, price in list do
				list[i] = eased(price)
			end
		end
	end
end
Economy.Easy.Fees =
	{ Revive = Economy.ReviveFee, OrbitController = Economy.Orbit.Controller, OrbitBeacon = Economy.Orbit.Beacon }
if Economy.PRICES_EASY then
	Economy.ReviveFee = eased(Economy.ReviveFee) -- $2,500 → $500 (then $1,000, $2,000 ...)
	Economy.Orbit.Controller = eased(Economy.Orbit.Controller) -- $50,000 → $10,000
	Economy.Orbit.Beacon = eased(Economy.Orbit.Beacon) -- $2,000 → $400 a strike
end
Economy.Prices = { Guns = GUNS, Perks = PERKS, Pranks = PRANKS, Gear = GEAR, Upgrades = UPGRADES }
-- (What a job pays, for the report and `night career econ prices`: the sums above.)
Economy.Income = { New = 1500, Mid = 6000, Geared = 25000 }

-- Robux prices (2026-12-15) -------------------------------------------------------------------------
-- The owner: "well there should be a button on the website to buy with either robux or cash, if you
-- press enter and have enough cash it buys it, otherwise gives you the buy with roblox option, but
-- you could also just click a button to buy for the cash or with roblox, also the prices should be
-- higher imo, like buying a pistol should 10k, and ak47, like 25k, an electric lance, maybe 30k,
-- actually, just give me a list of all the weapons and ill tell you a price mapping that's fair,
-- under the assumption that a good player could make like 25k a night, i'll give the robux
-- equivalent also". Then, on the Robux: "as far as robux goes, there should only be about 7
-- different prices, 999 robux, 499, 299,199,99,49, 24, so try and map those accordingly based on
-- our min and max prices, so it's something fair, give me your suggested prices and i'll take a
-- look", and: "actually, nothing should be 999 robux, 499 would be the most, instead add a 399
-- one". And last, of the prices themselves: "actually, you're right, 4.99 is really expensive,
-- let's add a 12 tier, and push everything down a tier, so 3.99 will be the max price for
-- anything, so now really cheap things like you said, like a bat or whateer will only cost 12
-- robux and whatnot". (The mapping below is the owner's: "yeh lowkey those are good prices lol",
-- then moved down that one step. And the cheap things keep their button: "nah dont hide the
-- cheap items at 24, some players like myself dont mind wasting a quarter LOL".)
-- Every thing the store sells has a price in Robux of its own beside its cash price (Config.RobuxBuy:
-- the store's two buttons), and it is one of six: 12, 24, 49, 99, 199, 299. Each of the six is one
-- Developer Product (Config.RobuxProducts).
--
-- RobuxPoints is the whole rule, one row a price: a thing costs the highest price whose `From` its
-- cash price reaches (Economy.robuxFor). $100,000 and over is 299, the AK-47 at $25,000 is 24,
-- and everything under $20,000 is 12. An upgrade's level is priced by that level's cash price, a
-- consumable by its pack's, an order of rounds by what that order costs. The rule reads the cash
-- price as it stands, so a cash price that changes moves its Robux price with it. To change the
-- mapping, change the numbers here and nothing else.
-- `Cash`: what a receipt for that price pays when there's no order on the player's record to say
-- what was bought (server/Trolls.processReceipt; Economy.robuxCash): the price's own floor, and
-- for the 12 the middle of what it covers ($10,000; $5,000 with ROBUX_TOP_299 off).
--
-- 2026-12-16, the owner: "also i changed my mind, instead of making the most expensive items in
-- the game cost 399, make them cost 299, and everything goes down a tier, if something is already
-- at bottom robux price tier, it stays at that cheap price, this encourages players even more to
-- spend haha". true: every price is one step under the mapping of 2026-12-15 (399 -> 299,
-- 299 -> 199, 199 -> 99, 99 -> 49, 49 -> 24, 24 -> 12, and 12 stays 12), so nothing costs 399
-- and its row in Config.RobuxProducts needs no product. `false`: that mapping as it was
-- (ROBUX_POINTS_399), 399 the most.
Economy.ROBUX_TOP_299 = true
local ROBUX_POINTS_399 = {
	{ Robux = 399, From = 100000, Cash = 100000 },
	{ Robux = 299, From = 80000, Cash = 80000 },
	{ Robux = 199, From = 60000, Cash = 60000 },
	{ Robux = 99, From = 40000, Cash = 40000 },
	{ Robux = 49, From = 20000, Cash = 20000 },
	{ Robux = 24, From = 10000, Cash = 10000 },
	{ Robux = 12, From = 0, Cash = 5000 },
}
-- 2026-12-17, the owner, with the easy prices above: "and robux prices for them all as well, so
-- max price for anything, 99 robux", then of a big order of rounds, first "at most like 499",
-- "nah, 299 even for the max bullets tbh" and last "nah, nvm, max for anything 99 robux". true:
-- four prices, 12, 24, 49 and 99, and nothing costs more, an order of rounds of any size
-- included. Every price is two steps under the mapping of 2026-12-16 (299 -> 99, 199 -> 49,
-- 99 -> 24, and 49, 24 and 12 are 12), read from the easy cash prices: $20,000 and over is 99,
-- $16,000 is 49, $12,000 is 24 and everything under that is 12. So the 199, 299 and 399 rows of
-- Config.RobuxProducts need no product. `false`: the mapping under it (ROBUX_TOP_299's), whose
-- cash steps are the 2026-12-16 prices': turn PRICES_EASY off with it.
Economy.ROBUX_TOP_99 = true
local ROBUX_POINTS_99 = {
	{ Robux = 99, From = 20000, Cash = 20000 },
	{ Robux = 49, From = 16000, Cash = 16000 },
	{ Robux = 24, From = 12000, Cash = 12000 },
	{ Robux = 12, From = 0, Cash = 6000 },
}
Economy.RobuxPoints = if Economy.ROBUX_TOP_99
	then ROBUX_POINTS_99
	elseif Economy.ROBUX_TOP_299 then {
		{ Robux = 299, From = 100000, Cash = 100000 },
		{ Robux = 199, From = 80000, Cash = 80000 },
		{ Robux = 99, From = 60000, Cash = 60000 },
		{ Robux = 49, From = 40000, Cash = 40000 },
		{ Robux = 24, From = 20000, Cash = 20000 },
		{ Robux = 12, From = 0, Cash = 10000 },
	}
	else ROBUX_POINTS_399
-- One thing priced apart from the rule: a number here is that thing's price in Robux, whatever
-- RobuxPoints says. None yet. By the same ids as the cash tables above:
--   Guns.Pistol = 24              that gun
--   Perks.GunLight = 12           that gun light
--   Gear.Axe = 12                 that tool; a consumable's is its pack's (and a part of one's)
--   Upgrades.Lives = { 12, 12, 49, 199 }   a number a level (a level with none takes the rule)
--   Ammo.Pistol = 12              an order of that gun's rounds
-- Keep to the six prices: any other number has no product behind it and isn't sold for Robux
-- till Config.RobuxProducts has a row for it.
local ROBUX: { [string]: { [string]: any } } = {
	Guns = {},
	Perks = {},
	Gear = {},
	Upgrades = {},
	Ammo = {},
}
-- The store's order kinds ("Gun", "Perk", "Gear", "Upgrade", "Ammo") to ROBUX's tables.
local ROBUX_KIND: { [string]: string } =
	{ Gun = "Guns", Perk = "Perks", Gear = "Gear", Upgrade = "Upgrades", Ammo = "Ammo" }

-- What a receipt for the `robux` product pays in cash with no order on record: that price's
-- `Cash` (a price with no row of its own: the nearest row's under it, the lowest's at the least).
function Economy.robuxCash(robux: number): number
	local best, least = nil, nil
	for _, point in Economy.RobuxPoints do
		if point.Robux <= robux and (best == nil or point.Robux > best.Robux) then
			best = point
		end
		if least == nil or point.Robux < least.Robux then
			least = point
		end
	end
	local point = best or least
	return if point then point.Cash else 0
end

-- The rule: what a thing that costs `cash` dollars costs in Robux.
function Economy.robuxFor(cash: number): number
	local best, least = nil, nil
	for _, point in Economy.RobuxPoints do
		if cash >= point.From and (best == nil or point.Robux > best) then
			best = point.Robux
		end
		if least == nil or point.Robux < least then
			least = point.Robux
		end
	end
	return best or least or 0
end

-- A thing's price in Robux, and whether it's the rule's (true) or a number written for the thing
-- in ROBUX (false). `kind`: the store's order kind; `id`: the thing's (a gun's, for its rounds);
-- `level`: an upgrade's level being bought; `cash`: what that order costs in cash now.
function Economy.robux(kind: string, id: string, level: number?, cash: number): (number, boolean)
	local list = ROBUX[ROBUX_KIND[kind] or ""]
	local set: any = list and list[id]
	if typeof(set) == "table" then
		set = set[level or 1]
	end
	if typeof(set) == "number" and set > 0 then
		return math.floor(set), false
	end
	return Economy.robuxFor(cash), true
end

-- Career's GEAR rows ({ id, price }): each keeps its old price as `was`.
function Economy.gear(rows: { any })
	for _, g in rows do
		g.was = g.price
		if Economy.PRICES and GEAR[g.id] then
			g.price = GEAR[g.id]
		end
	end
end

-- Career's UPGRADES rows ({ id, prices }): the old list kept as `was`. (A list of another length
-- than the row's levels is left alone: the row decides how many levels there are.)
function Economy.upgrades(rows: { any })
	for _, u in rows do
		u.was = u.prices
		local list = UPGRADES[u.id]
		if Economy.PRICES and list and #list == #u.prices then
			u.prices = table.clone(list)
		end
	end
end

-- Config.Gear's rows and Config.Perks' ({ Id, Price }): the old price kept as `Was`.
function Economy.priced(rows: { any }, prices: { [string]: number })
	for _, row in rows do
		row.Was = row.Price
		if Economy.PRICES and prices[row.Id] then
			row.Price = prices[row.Id]
		end
	end
end

-- Config.Shop's rows ({ Id, Packs = { { Count, Price } } }): each pack keeps its old price as `Was`.
function Economy.pranks(rows: { any })
	for _, troll in rows do
		local list = PRANKS[troll.Id]
		for i, pack in troll.Packs or {} do
			pack.Was = pack.Price
			if Economy.PRICES and list and list[i] then
				pack.Price = list[i]
			end
		end
	end
end

-- Rounds ------------------------------------------------------------------------------------------
-- One rule for every gun (Economy.arm, from Config once its guns are all in):
--   rate    its sustained rounds a minute: a magazine, over the seconds it takes to empty with the
--           trigger held (a spin-up gun's Pellets a tick; a charge counted) plus its Reload
--   a box   BoxSeconds of that, in whole magazines (one at the least): a faster gun's box holds
--           more rounds
--   price   BoxShare of the gun's own price, to the nearest $5 ($10 at the least): so a minute of
--           holding the trigger down costs 3% of what the gun did, whatever it fires
--   carry   what the gun's belt or cell held a job, where it had one; SpareBoxes boxes else
-- An order at the store is a box, or what's left under the carry for its share of the price (as the
-- grenades' packs are sold); a gun comes full when it's bought.
Economy.BoxSeconds = 20
Economy.BoxShare = 0.01
Economy.SpareBoxes = 2
Economy.FreeMags = 1 -- (see JOB_REFILL)
-- BULK_ROUNDS: the amount control's steps, in the order it goes through them. Mult: boxes an order.
-- Free: the share of that order's rounds given on top for nothing (rounded down to a whole round):
-- 10% more at ×10, 20% more at ×100.
Economy.Bulk = {
	{ Mult = 1, Free = 0 },
	{ Mult = 10, Free = 0.10 },
	{ Mult = 100, Free = 0.20 },
}
-- ...and the most the truck's reserve holds of one gun's rounds, in boxes (ten of the biggest
-- order). An order that wouldn't fit whole isn't sold: the row reads "Reserve full".
Economy.ReserveBoxes = 1000

-- The step that orders `mult` boxes (nil: no such step; nothing, or 1, is the first).
function Economy.bulkStep(mult: any): { Mult: number, Free: number }?
	local want = if typeof(mult) == "number" then mult else 1
	for _, step in Economy.Bulk do
		if step.Mult == want then
			return step
		end
	end
	return nil
end

-- What AMMO lays over a gun's row, by Id. Mag and Reload: only for a gun that had no magazine
-- (the AK-47, the fire guns, the minigun, the staff, the laser minigun), sized to its rate of fire:
-- about four to ten seconds of the trigger held down. Pocket: it feeds from the pocket (the
-- pistol: Config.AmmoAttr, saved as it always was), not from a count of its own. The lines: what
-- the store and the hotbar say of it now (the row's own said "never runs dry", "a full belt every
-- job").
local AMMO: { [string]: any } = {
	Pistol = {
		Pocket = true,
		Description = "A 9mm sidearm, yours to keep. Comes loaded. Loud.",
	},
	Rifle = {
		Mag = 30, -- (3.3 s of it held down)
		Reload = 2,
		Description = "Full auto, 30 rounds a magazine, yours to keep. Everything hears it.",
		Hint = "Hold click: full auto · R: reload · LOUD",
	},
	-- (Career's shotgun has a magazine of its own, 6 shells and 2.6 s to fill it: only its
	-- reserve is laid on, 18 shells a box and 36 carried, in "Rounds_Shotgun".)
	Shotgun = {},
	Flamethrower = {
		Mag = 100, -- (ten seconds of fire a tank: a tick is a round)
		Reload = 2.5,
		Description = "Hold the trigger and it sprays fire a few strides ahead. Whatever's in it burns, "
			.. "and the ground where it lands, a minute. Ten seconds of fire a tank.",
		Hint = "Hold click: spray fire · short reach · sets things alight · R: change the tank",
	},
	NapalmLauncher = {
		Mag = 6,
		Reload = 2.6,
		Description = "Lobs burning napalm. Aim high and it comes down far off. Whatever it lands on "
			.. "burns, and the ground with it, a minute. Six globs a tank.",
		Hint = "Click: lob napalm · hold: keeps lobbing · aim high to reach far · R: change the tank",
	},
	Minigun = {
		Mag = 300, -- (ten and a half seconds of it turning; Config's MINIGUN_FAST: 500, its AmmoMag)
		Reload = 4,
		Description = "Six barrels on a motor. Hold to spin it up, then nothing stands in front of it. "
			.. "Heavy: you walk slow with it. {mag} rounds a drum. Heard across town.",
		Hint = "Hold click: spin up, then fire · R: change the drum · heavy · LOUD",
	},
	FireStaff = {
		Mag = 20, -- (four seconds of bolts, held)
		Reload = 2.2,
		Hint = "Click: a bolt of fire · hold: keeps throwing · R: stoke the coal · sets things alight, "
			.. "tears houses apart",
	},
	LaserMinigun = {
		Mag = 400, -- (seven seconds of it turning)
		Reload = 3.5,
		Hint = "Hold click: spin up, then red bolts · R: change the cell · heavy · can set things alight",
	},
}

-- AMMO over one gun's row (a Config.Guns entry, its Price already final). `gap`: seconds between
-- two shots with the trigger held, its charge counted. What it sets:
--   Mag, Reload   a magazine where it had none (MagNew = true: Config.reloads)
--   Unlimited     off: it uses rounds
--   AmmoAttr      the player attribute its reserve is counted in: its own already (a belt, a
--                 cell), "Rounds_<Id>" for one that had none; never the pistol's (the pocket)
--   Cap           the most of them carried (Belt too, for a gun with an AmmoAttr: server/Gun's
--                 and Data's "full")
--   Rounds        what it comes with when it's bought: all it carries
--   Box           { Count, Price, Rate }: the store's box, and the rate it was sized by
function Economy.arm(gun: any, gap: number)
	if not Economy.AMMO then
		return
	end
	-- (A row that says what its rounds are sold as itself, OwnBox = { Count, Price }: Career's
	-- orbital strike, one beacon an order at the owner's price. No magazine is laid over it, it
	-- carries its own Belt, and it comes with its own Rounds: nothing here is sized by a rate.)
	if typeof(gun.OwnBox) == "table" then
		gun.Unlimited = nil
		gun.AmmoAttr = gun.AmmoAttr or ("Rounds_" .. gun.Id)
		gun.Belt = gun.Belt or gun.OwnBox.Count
		gun.Cap = gun.Belt
		gun.Box = { Count = gun.OwnBox.Count, Price = gun.OwnBox.Price, Rate = 0 }
		return
	end
	local row = AMMO[gun.Id] or {}
	if typeof(gun.Mag) ~= "number" then
		-- (AmmoMag: a row's own say in what AMMO gives it, where its rate of fire was changed
		-- after these were sized: the two miniguns.)
		gun.Mag = if typeof(gun.AmmoMag) == "number" then gun.AmmoMag else row.Mag or 1
		gun.Reload = row.Reload or 2
		gun.MagNew = true
	end
	gun.Unlimited = nil
	if row.Description then
		gun.Description = row.Description
	end
	if row.Hint then
		gun.Hint = row.Hint
	end
	-- ("24 a job." was what a job's start handed out: it's the most the gun carries now.)
	gun.Description = (string.gsub(gun.Description or "", "(%d+) (%a* ?)a job%.", "%1 %2at the most."))
	gun.Description = (string.gsub(gun.Description, "{mag}", tostring(gun.Mag)))
	local burst = if gun.SpinUp then math.max(1, gun.Pellets or 1) else 1
	local reload = if typeof(gun.Reload) == "number" then gun.Reload else 0
	local rate = 60 * gun.Mag / (gun.Mag / burst * math.max(gap, 0.01) + reload)
	local box = math.max(1, math.ceil(rate * Economy.BoxSeconds / 60 / gun.Mag)) * gun.Mag
	local cap = if typeof(gun.Belt) == "number" then gun.Belt else box * Economy.SpareBoxes
	box = math.min(box, cap)
	if not row.Pocket then
		gun.AmmoAttr = gun.AmmoAttr or ("Rounds_" .. gun.Id)
		gun.Belt = cap
	end
	gun.Cap = cap
	gun.Rounds = cap
	gun.Box = {
		Count = box,
		Price = math.max(10, math.floor(gun.Price * Economy.BoxShare / 5 + 0.5) * 5),
		Rate = math.floor(rate + 0.5),
	}
end

return Economy
