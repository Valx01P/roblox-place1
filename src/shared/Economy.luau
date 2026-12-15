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

local Economy = {}

-- The prices below over the game's own. `false`: every price exactly as it was (each row's own
-- number: Config.Guns' Price, Config.Perks', Config.Shop's Packs, Shared.Nights.Career's GEAR
-- price and UPGRADES prices).
Economy.PRICES = true

-- Prices ------------------------------------------------------------------------------------------

-- Config.Guns' Price, by Id (old → new).
local GUNS: { [string]: number } = {
	Pistol = 1200, -- 120
	Rifle = 7500, -- 400 (the AK-47)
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
	Blowtorch = 2500, -- 450
	Axe = 4000, -- 350 ("the axe should also be a bit pricey")
	Scooter = 5000, -- 750
	SpellBook = 18000, -- 1200
	RotorPack = 60000, -- 3000 (the "helicopter backpack")
	Jetpack = 130000, -- 6500
	ZipTie = 100, -- 50, five
	SmokeBomb = 300, -- 100, two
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
	Lives = { 2500, 8000 }, -- 450, 1000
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
}
Economy.Prices = { Guns = GUNS, Perks = PERKS, Pranks = PRANKS, Gear = GEAR, Upgrades = UPGRADES }
-- (What a job pays, for the report and `night career econ prices`: the sums above.)
Economy.Income = { New = 1500, Mid = 6000, Geared = 25000 }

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

return Economy
