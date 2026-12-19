-- ModuleScript → ReplicatedStorage.Shared.CareerPerks
-- The endgame perks (2026-12-18, the owner: "maybe we could have armor or hp perks that can scale
-- to a crazy amount given enough money, so that eventually you can be almost invincible, so that
-- can make it in theory doable for players to beat all the level 5 cops and the rest of them and
-- clear it out, or maybe perks to increase ammo capacity for all guns, reload time, or shot speed
-- or amount shot, like some crazy expensive perk might be double shot, so you shoot two bullets at
-- once they make a spread though, so not same direction, but close, and then you can continously
-- level that up a bunch, maybe to even 10 shots per shot, and it still costs only 1 bullet").
-- Six long ladders at the base computer's UPGRADES, each a row of Shared.Nights.Career's list (so
-- bought, priced in Robux, saved and shown as every other perk is: a level in the player
-- attribute "Career<Perk>", the record's Career.<Perk>), priced by Shared.Economy from the
-- ladders below, and read through the functions at this file's foot by whatever they change:
--   Health   "Iron constitution"  +Each health a level on top of the body's own and Conditioning
--            (server Career/Upgrades.applyHealth). With any of it, or of Armor, a round that gets
--            past the plates comes off the health bar instead of wounding (server Career/Wounds).
--   Armor    "Reactive armor"     each level leaves Each of the damage of the one before
--            (multiplied: never nothing, Least of it at the least). Rounds, blasts and fire
--            (Perks.taken / Perks.takenOfMax: the lines that ask are listed at `taken`).
--   Ammo     "Deep pockets"       every gun's magazine and the rounds it carries, + Each a level.
--   Reload   "Quick hands"        a magazine's change × Each a level, Floor seconds at the least.
--   Rate     "Hair trigger"       the seconds between two shots × Each a level, Floor at the least.
--   Multi    "Multishot"          level n: n + 1 projectiles a pull for the one round, in a small
--            cone round the aim. Guns that fire rounds or pellets only (server/Gun: no flame, bolt,
--            glob, beam or rocket); the shotgun's pellets and the minigun's rounds are multiplied.
-- ENDGAME_PERKS = false: none of the six is sold and a level a record holds does nothing (it
-- stays in the record). Nothing here reaches a town brawl: a fighter's levels read as 0 there
-- (Perks.level), so health, damage taken, pace and projectiles in a brawl are the brawl's own.

local Perks = {}

Perks.ENDGAME_PERKS = true

-- A geometric price ladder in the game's dollars as they're charged (Shared.Economy's easy
-- prices: it holds these × 5 on its 2026-12-16 scale): `first`, then × `ratio` a level, each
-- rounded to two figures.
local function ladder(first: number, ratio: number, levels: number): { number }
	local out = {}
	local price = first
	for i = 1, levels do
		local unit = 10 ^ math.max(2, math.floor(math.log10(price)) - 1)
		out[i] = math.floor(price / unit + 0.5) * unit
		price *= ratio
	end
	return out
end

Perks.Rows = {
	Health = {
		Perk = "Vitality",
		Name = "Iron constitution",
		Levels = 20,
		Each = 50, -- health a level: 1,100 at the top with nothing else, 1,175 with Conditioning
		Prices = ladder(1500, 1.3, 20), -- $1,500 … $220,000
	},
	Armor = {
		Perk = "Plating",
		Name = "Reactive armor",
		Levels = 20,
		Each = 0.87, -- of the damage of the level before: 6.2% of it at the top (93.8% off)
		Least = 0.05, -- never less than this share of it, whatever the row says
		Round = 50, -- health a round costs a body with this or Health (Career/Wounds), before the share
		Prices = ladder(2000, 1.32, 20), -- $2,000 … $390,000
	},
	Ammo = {
		Perk = "Pouches",
		Name = "Deep pockets",
		Levels = 10,
		Each = 0.15, -- of the magazine and of what's carried, a level: × 2.5 at the top
		Prices = ladder(1000, 1.5, 10), -- $1,000 … $38,000
	},
	Reload = {
		Perk = "QuickHands",
		Name = "Quick hands",
		Levels = 10,
		Each = 0.88, -- × the change's seconds a level: 0.28 of them at the top
		Floor = 0.25, -- seconds, the quickest any change gets
		Prices = ladder(1000, 1.5, 10),
	},
	Rate = {
		Perk = "Trigger",
		Name = "Hair trigger",
		Levels = 10,
		Each = 0.93, -- × the seconds between two shots a level: 0.48 of them at the top
		Floor = 0.04, -- seconds, the quickest any gun gets (a gun quicker than that already keeps its own)
		Prices = ladder(2500, 1.6, 10), -- $2,500 … $170,000
	},
	Multi = {
		Perk = "Multishot",
		Name = "Multishot",
		Levels = 9, -- 2 … 10 projectiles a pull
		Spread = 2.2, -- degrees off the aim, the most, for a gun with no spread of its own
		-- (The cost, server/Gun. A pull never casts more than PullRays lines and a player never more
		-- than SecondRays a second; over either, fewer lines go and each carries the rest's damage,
		-- so what a pull can do is whole. Lines drawn: Tracers a second at the most.)
		PullRays = 16,
		SecondRays = 240,
		Tracers = 80,
		Prices = ladder(25000, 1.8, 9), -- $25,000 … $2,800,000
	},
}

local BRAWL = "Brawl" -- (Shared.Nights.Career's Brawl.Attr: true on a fighter in a town brawl)

-- `player`'s level of row `key` ("Health", "Armor", "Ammo", "Reload", "Rate", "Multi") as it
-- works now: 0 with the switch off, for anything that isn't a player, and in a town brawl.
function Perks.level(player: any, key: string): number
	local row = (Perks.Rows :: any)[key]
	if not Perks.ENDGAME_PERKS or not row or typeof(player) ~= "Instance" or not player:IsA("Player") then
		return 0
	end
	if player:GetAttribute(BRAWL) == true then
		return 0
	end
	local v = player:GetAttribute("Career" .. row.Perk)
	return if typeof(v) == "number" then math.clamp(math.floor(v), 0, row.Levels) else 0
end

-- Health over the body's own (and Conditioning's).
function Perks.health(player: any): number
	return Perks.level(player, "Health") * Perks.Rows.Health.Each
end

-- The share of a round's, a blast's or a fire's damage that still lands: 1 with none of it.
function Perks.share(player: any): number
	local row = Perks.Rows.Armor
	local lv = Perks.level(player, "Armor")
	return if lv > 0 then math.max(row.Least, row.Each ^ lv) else 1
end

-- `amount` of health about to come off `player`, as Armor leaves it. For a line that takes a set
-- number: fire on the ground and a flame's stream (server/Flame), a police molotov's splash
-- (Career/Squads), a laser's burn (Career/Lasers), plasma fire (Career/Launchers), and a round
-- off the bar (Career/Wounds).
function Perks.taken(player: any, amount: number): number
	return amount * Perks.share(player)
end

-- The same for a line that sized `amount` as a share of the body's MaxHealth: a blast (Career/
-- Grenades.explode, so every grenade, rocket, bomb, strike, pump and car that goes up), a
-- homeowner's round (Career/HomeGuns), a laser's sear (Career/Lasers), the Tesla gun's touch
-- (Career/Tesla) and the prism's beam (Career/Prism). Health's extra isn't counted in that share
-- (it would make the perk worth nothing against them), and then Armor's share comes off.
function Perks.takenOfMax(player: any, amount: number): number
	local extra = Perks.health(player)
	if extra > 0 then
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h and h.MaxHealth > extra then
			amount *= (h.MaxHealth - extra) / h.MaxHealth
		end
	end
	return amount * Perks.share(player)
end

-- Does a round that gets through come off this body's health bar (Career/Wounds): anyone with a
-- level of Health or Armor. What it costs: Perks.taken(player, Rows.Armor.Round).
function Perks.bar(player: any): boolean
	return Perks.level(player, "Health") > 0 or Perks.level(player, "Armor") > 0
end

-- A count of rounds (a magazine, what a gun carries, the pocket) as Ammo makes it.
function Perks.rounds(player: any, n: number): number
	local lv = Perks.level(player, "Ammo")
	if lv <= 0 or n == math.huge then
		return n
	end
	return math.floor(n * (1 + lv * Perks.Rows.Ammo.Each) + 0.5)
end

-- A magazine change's seconds as Reload makes them.
function Perks.reload(player: any, seconds: number): number
	local row = Perks.Rows.Reload
	local lv = Perks.level(player, "Reload")
	if lv <= 0 then
		return seconds
	end
	return math.max(math.min(seconds, row.Floor), seconds * row.Each ^ lv)
end

-- The seconds between two shots of a gun as Rate makes them.
function Perks.gap(player: any, seconds: number): number
	local row = Perks.Rows.Rate
	local lv = Perks.level(player, "Rate")
	if lv <= 0 or seconds == math.huge then
		return seconds
	end
	return math.max(math.min(seconds, row.Floor), seconds * row.Each ^ lv)
end

-- Is `gun` (a Config.Guns row) one Multishot multiplies: it fires rounds or pellets, not a
-- flame, a glob, a bolt, a beam or a rocket (the arsenal's guns have their own shots).
function Perks.multiplies(gun: any): boolean
	return typeof(gun) == "table" and not gun.Flame and not gun.Bolt and not gun.Lob and gun.Arsenal == nil
end

-- Projectiles a pull of `gun` fires for each round it takes: 1 with none of it.
function Perks.shots(player: any, gun: any): number
	if not Perks.multiplies(gun) then
		return 1
	end
	return 1 + Perks.level(player, "Multi")
end

return Perks
