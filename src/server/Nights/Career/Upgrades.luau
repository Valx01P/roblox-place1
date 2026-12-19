-- ModuleScript → Server.Nights.Career.Upgrades
-- The base camp's store (docs/CAREER.md, part A and "The store"): upgrade levels, gear, guns, the
-- gun lights, rounds and pranks, paid in dollars (Data's coins; the levels and the gear saved in
-- its Career record). The lists and prices are Shared.Nights.Career.Upgrades and .Gear and the
-- game's own Config.Gear / Perks / AmmoPack / Shop; the store (a website on the base's computer)
-- is client Nights/Career/Session.
-- In a Career round nothing is bought anywhere else: every order (Upgrades.order) needs the
-- truck's computer (Shared.atStore: CareerPhase "Base" or "Heist", and AtComputer), and server Gun's and Trolls' own
-- buys hand theirs over to it (Game.CareerShop.order). An order is one of the thing:
--   a tool, a gun, the flashlight or the bat again (after it was lost): into your kit (the
--     hotbar's: it takes no room in the loot bag, 2026-12-12). Never a second one: "You've
--     already got one."
--   a consumable: its pack, up to its cap (the pouch); the lockpick, the gun lights, the pranks.
-- Lost on a job (Storage.settleGear at 7 AM), it's ordered again.
--
-- What each upgrade does while a career session runs (player attributes the client reads):
--   Speed    WalkBonus / RunBonus (studs/s, client Controls), a little walking, more at a run
--            (eight levels; the top runs as the nitrogen does)
--   Jump     CareerJumpHeight (studs, client Controls): higher a level, the nitrogen's at the top
--   Bag      CareerBag itself: the loot bag (part C, Shared.bagSize) gives 8 + 2 a level slots
--   Stamina  StaminaMult (client Controls: × the night's StaminaSeconds)
--   Lives    + a life a night (Upgrades.lives, at the start and back at base each morning),
--            never more than the truck's mode gives (Shared.Economy's LIVES_MODE_CAP)
--   Armor    CareerArmorLevel itself (0-5, always a number while a session runs): server
--            Career/Wounds gives that many plates (CareerArmor) at each heist's start
--   Quiet    CareerNoiseMult (0.8 / 0.6 / 0.4): × footstep noise (server Survivors, Monster)
--   Health   the body's MaxHealth: 100 + 25 a level (Upgrades.applyHealth; Career/Body keeps it
--            on every fresh body). A tester's starts from Config.TestHealth, not 100.
--   Regen    Career/Body heals you faster after a few seconds unhurt (no attribute)
--   Headlamp CareerHeadlamp = true: a lamp on your head whatever you hold (Config.headlamp), lit
--            when bought and on by itself on every job (Career/Body) till F switches it off.
--            (With a gun that has the gun light in hand, F steps that light full → low → off
--            instead, client UI/Hotbar; its off is this same switch, so the headlamp stays off
--            with it till F again. Low was the gun light's alone until 2026-12-14; with
--            Config.LightSteps F steps the headlamp and the flashlight too: GunLightLow,
--            server/Gun.setLight.)
--   Heavy    CareerHeavy = the level (1-2): the heavy carry reads it
--   The endgame perks (Shared.CareerPerks, 2026-12-18: Vitality, Plating, Pouches, QuickHands,
--            Trigger, Multishot): the level itself ("Career<Id>"), read through that module's
--            functions by what each changes. Vitality is also the body's MaxHealth, over
--            Conditioning's (Upgrades.applyHealth). `night career perks` sets and prints them.
--   Locksmith  the level itself (CareerLocksmith, 1-2; Shared.pickTime): the lockpick's hold on a
--            door or a parked car is half at 1, none at 2 (server Career/Tools and Career/Parked
--            check the hold by it; client Career/Carry sets the prompt's on that player's screen)
-- (Levels of 0 leave those attributes nil; Upgrades.clear takes every one off.)
-- The gear (phase 2): abilities and tools are yours once bought ("CareerTool_<Id>") till they're
-- lost, consumables are counts up to a cap ("CareerCount_<Id>"), and each tool has a "Bring tonight" toggle
-- ("CareerKit_<Id>", false = left at base). The other parts use it through
-- Game.CareerGear (set at init):
--   has(player, id): boolean          yours and on you tonight (a tool not left at base, the
--                                     ability, a consumable with any left)
--   count(player, id): number         a consumable's count (a tool: 1 once yours)
--   spend(player, id, n?): boolean    use up n (default 1) of a consumable; false if short
--   give(player, id, n?): number      add n (default a pack, up to the cap) / own a tool
--   owns(player, id), kitSlots(player), def(id)
-- Guns, the gun lights, rounds and the trolls are the game's own (Config; Data's Gear_ / Ammo /
-- Troll_ attributes): sold here with the game's prices, packs and caps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks, 2026-12-18)
local Badges = require(script.Parent.Badges) -- (Roblox badges: Badges.init, and its debug word)

local Upgrades = {}

local Game: any = nil
local ctx: any = nil
local WARN = Color3.fromRGB(255, 200, 120)
local nextBuy: { [Player]: number } = {}

local byId: { [string]: any } = {}
for _, u in Shared.Upgrades do
	byId[u.id] = u
end
local gearById: { [string]: any } = Shared.GearById
local trollById: { [string]: any } = {}
for _, troll in Config.Shop do
	trollById[troll.Id] = troll
end

local function notify(player: Player, text: string, color: Color3?)
	Game.Nights.notify(player, text, color)
end

-- One of `gid` (a tool, a gun, the flashlight or the bat) was just made theirs: it's in the kit
-- (no room to find: the kit takes none of the loot bag's). The line to say.
local function deliver(_player: Player, gid: string): string
	return string.format("%s: in your kit.", Shared.kitName(gid))
end

-- A light just bought shines at once (the headlamp, the gun light with a gun in hand): you see
-- it works. Not while driving, nor on a flat battery.
local function lightUp(player: Player)
	if
		(player:GetAttribute("Battery") or 0) > 0
		and player:GetAttribute("FreeCarSeat") ~= 1
		and not player:GetAttribute("Ragdoll")
		and Config.lightSource(player, player:GetAttribute("Equipped"))
	then
		player:SetAttribute("FlashlightOn", true)
	end
end

-- A Robux order being delivered (Upgrades.gift, at this file's foot; Config.RobuxBuy): while a
-- player is in here the store's own buys below run for them with nothing to pay. `got`: how many
-- of a pack or a box went in.
local gifting: { [Player]: { got: number? } } = {}

local function saveSoon(player: Player)
	if gifting[player] then
		return -- (the receipt writes the record itself, and answers by how that went)
	end
	task.spawn(pcall, Game.Data.save, player) -- (on the record now, not at the next autosave)
end

-- The price, paid: the cash taken, or false when there isn't enough. A Robux order (gifting) is
-- paid for already: nothing's taken.
local function pay(player: Player, price: number): boolean
	if gifting[player] then
		return true
	end
	return Game.Data.spend(player, price)
end

-- One purchase at a time (a double click buys once).
local function ready(player: Player): boolean
	if gifting[player] then
		return true -- (a receipt's delivery is no click: it never waits on one, nor holds one up)
	end
	local t = os.clock()
	if (nextBuy[player] or 0) > t then
		return false
	end
	nextBuy[player] = t + 0.4
	return true
end

function Upgrades.level(player: Player, id: string): number
	return Game.Data.careerLevel(player, id)
end

-- A tester, as the testing switches mean it (Config.TestUnlock on; who Data.load calls one):
-- anyone in Studio, the game's owner on a live server, and not somebody the debug hook has made a
-- regular player (TestRegular: Studio's debug only, `night career econ regular | new | reload |
-- load`, so a regular player's hearts and health can be seen with TestUnlock on).
-- (2026-12-16, Config.TestUnlock off for good: a test window's session is made a tester's by
-- `night career econ tester`, Data.debugTester's attribute TestTester. Studio only, like the hook.)
local function isTester(player: Player): boolean
	if player:GetAttribute("TestRegular") == true then
		return false
	end
	local studio = game:GetService("RunService"):IsStudio()
	if studio and player:GetAttribute("TestTester") == true then
		return true
	end
	if not Config.TestUnlock then
		return false
	end
	return studio or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId)
end

-- Lives a night: the mode's, plus the Lives upgrade. A tester's with Config.TestUnlock on: never
-- fewer than Config.TestLives.
-- Shared.Economy's HEARTS_FROM_ONE (2026-12-15): the mode's are not read. A job starts with
-- HeartsStart (1) and each level of the upgrade is one more, HeartsMax (5) at the most whatever
-- level a record holds. A tester's are as before.
-- Shared.Economy's LIVES_MODE_CAP (2026-12-15, the owner: "max lives will only ever be three,
-- and that's on easy mode, medium 2, hard 1"): the mode's are the most anyone has. A regular
-- player's are the smaller of the count above and the mode's; a tester's are the mode's, with
-- nothing bought, and Config.TestLives is not read.
function Upgrades.lives(player: Player, base: number): number
	local E = Config.Economy
	local mode = math.max(1, math.floor(base))
	local n = mode + Upgrades.level(player, "Lives")
	if E.HEARTS_FROM_ONE then
		n = math.clamp(E.HeartsStart + Upgrades.level(player, "Lives"), 1, E.HeartsMax)
	end
	if E.LIVES_MODE_CAP then
		return if isTester(player) then mode else math.min(n, mode)
	end
	local test = if typeof(Config.TestLives) == "number" then Config.TestLives else 0 -- (a tester's: isTester)
	if test > n and isTester(player) then
		return math.floor(test)
	end
	return n
end

-- The mode's lives of the round that's running (GameState's Difficulty: Config.Modes).
local function modeLives(): number
	local gs = ReplicatedStorage:FindFirstChild("GameState")
	local mode = Config.getMode(gs and gs:GetAttribute("Difficulty"))
	return (mode and mode.Lives) or 1
end

local BASE_HEALTH = 100 -- (a body's own MaxHealth: nothing else in the game changes it)

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

-- Config.TestHealth (2026-12-15, the owner: "give us a hugge healthbar so i dont die instantly"):
-- the health a tester's body has where a body has 100, or nil when this player's body is the
-- game's own: not a tester, the number off, or a town brawl (everyone's health there is the
-- brawl's, Shared.Brawl.Health: Career/Brawl holds it). Career/Wounds asks too (Game.CareerGear.
-- testHealth): a round comes off a bar like this one, its TEST_BAR_ROUNDS.
function Upgrades.testHealth(player: Player): number?
	local test = Config.TestHealth
	if typeof(test) ~= "number" or test <= BASE_HEALTH or not isTester(player) then
		return nil
	end
	local gs = ReplicatedStorage:FindFirstChild("GameState")
	if gs and gs:GetAttribute("CareerBrawl") == true then
		return nil
	end
	return math.floor(test)
end

-- Conditioning on this body: MaxHealth 100 + 25 a level (a tester's: Config.TestHealth + 25 a
-- level). Raised, the health comes with it (a fresh body starts full), unless they're wounded or
-- down (Career/Wounds holds those down).
function Upgrades.applyHealth(player: Player)
	local h = humanoidOf(player)
	if not h or h.Health <= 0 then
		return
	end
	local base = Upgrades.testHealth(player) or BASE_HEALTH
	-- (Shared.CareerPerks' Health, "Iron constitution", on top: nothing with its switch off, and
	-- nothing in a town brawl, where the health is the brawl's.)
	local max = base + Upgrades.level(player, "Health") * (byId.Health.health or 0) + Perks.health(player)
	local old = h.MaxHealth
	if math.abs(old - max) < 0.01 then
		return
	end
	h.MaxHealth = max
	if max > old and not player:GetAttribute("CareerWounded") and not player:GetAttribute("CareerDowned") then
		h.Health = math.min(max, h.Health + (max - old))
	elseif h.Health > max then
		h.Health = max -- (lowered, a tester's bar coming off: the health is left over it otherwise)
	end
end

-- What an upgrade's number `v` comes to at level `lv`: a list is by level (its last entry past
-- the end), a plain number is that much a level.
local function atLevel(v: any, lv: number): number
	if typeof(v) == "table" then
		return tonumber(v[math.min(lv, #v)]) or 0
	end
	return lv * (tonumber(v) or 0)
end

-- Put this player's upgrades to work (a session's start, a fresh body, a purchase).
function Upgrades.apply(player: Player)
	local speed = byId.Speed
	local lv = Upgrades.level(player, "Speed")
	local walkLv = math.min(lv, tonumber(speed.walkLevels) or lv)
	player:SetAttribute("WalkBonus", if lv > 0 then atLevel(speed.walk, walkLv) else nil)
	player:SetAttribute("RunBonus", if lv > 0 then atLevel(speed.run, lv) else nil)
	local jump = Upgrades.level(player, "Jump")
	player:SetAttribute("CareerJumpHeight", if jump > 0 and byId.Jump then atLevel(byId.Jump.jump, jump) else nil)
	local st = Upgrades.level(player, "Stamina")
	player:SetAttribute("StaminaMult", if st > 0 then 1 + st * (byId.Stamina.stamina or 0) else nil)
	-- (Data keeps a level of 0 as nil; Wounds reads a number.)
	player:SetAttribute(Shared.upgradeAttr("Armor"), Upgrades.level(player, "Armor"))
	local quiet = Upgrades.level(player, "Quiet")
	local mult = math.max(0.1, 1 - quiet * (byId.Quiet.noise or 0))
	player:SetAttribute("CareerNoiseMult", if quiet > 0 then math.floor(mult * 100 + 0.5) / 100 else nil)
	player:SetAttribute("CareerHeadlamp", if Upgrades.level(player, "Headlamp") > 0 then true else nil)
	local heavy = Upgrades.level(player, "Heavy")
	player:SetAttribute("CareerHeavy", if heavy > 0 then heavy else nil)
	Upgrades.applyHealth(player)
end

-- Out of the career mode: nothing carries over to another night. (The gear's attributes are
-- saved data, like the coins: they stay, and only Career reads them. Recovery stops on its own:
-- Career/Body heals only in a running session.)
function Upgrades.clear(player: Player)
	player:SetAttribute("WalkBonus", nil)
	player:SetAttribute("RunBonus", nil)
	player:SetAttribute("CareerJumpHeight", nil)
	player:SetAttribute("StaminaMult", nil)
	player:SetAttribute("CareerNoiseMult", nil)
	player:SetAttribute("CareerHeadlamp", nil)
	player:SetAttribute("CareerHeadlampOff", nil)
	player:SetAttribute("CareerHeavy", nil)
	local h = humanoidOf(player)
	if h and h.MaxHealth ~= BASE_HEALTH then
		h.MaxHealth = BASE_HEALTH
		if h.Health > BASE_HEALTH then
			h.Health = BASE_HEALTH -- (the health is left over a lowered MaxHealth otherwise)
		end
	end
end

-- The next level of `id`: its price, or nil when it's maxed.
function Upgrades.price(player: Player, id: string): number?
	local u = byId[id]
	if not u or u.unsold then
		return nil -- (unsold: Shared's Second chance while the truck's mode gives every heart)
	end
	return u.prices[Upgrades.level(player, id) + 1]
end

-- Buy the next level of `id`. Returns what happened.
function Upgrades.buy(player: Player, id: any): string
	local u = typeof(id) == "string" and byId[id]
	if not u then
		return "?"
	end
	if not ready(player) then
		return "busy"
	end
	local price = Upgrades.price(player, u.id)
	if not price then
		notify(player, u.name .. ": that's as good as it gets.", WARN)
		return "max"
	end
	if not pay(player, price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, price) then
			notify(player, "Not enough cash.", WARN)
		end
		return "broke"
	end
	local lv = Upgrades.level(player, u.id) + 1
	Game.Data.setCareerLevel(player, u.id, lv)
	-- (A Robux order delivered outside a Career round, Upgrades.gift: a receipt that came in the
	-- lobby, in a later session. The level's theirs; it goes to work when a session starts.)
	local working = not gifting[player] or Shared.inRound(player)
	if working then
		Upgrades.apply(player)
	end
	if u.id == "Lives" and working and Config.Economy.LIVES_MODE_CAP then
		-- (Tonight too, as far as the truck's mode lets it: on Hard, or on Medium past the first
		-- level, the level's bought and tonight's hearts stay as they are.)
		local had = tonumber(player:GetAttribute("LivesMax")) or 1
		local now = Upgrades.lives(player, modeLives())
		if now > had then
			player:SetAttribute("Lives", (player:GetAttribute("Lives") or 1) + (now - had))
			player:SetAttribute("LivesMax", now)
		end
	elseif u.id == "Lives" and working then
		-- (Tonight too: one more to spare from here.)
		player:SetAttribute("Lives", (player:GetAttribute("Lives") or 1) + 1)
		player:SetAttribute("LivesMax", (player:GetAttribute("LivesMax") or 1) + 1)
	end
	if u.id == "Headlamp" and working then
		player:SetAttribute("CareerHeadlampOff", nil)
		lightUp(player)
		notify(player, "Headlamp: on your head and lit. F switches it off and on.")
	else
		notify(player, string.format("%s · level %d.", u.name, lv))
	end
	saveSoon(player)
	return "ok"
end

-- Gear ---------------------------------------------------------------------------------------------

function Upgrades.has(player: Player, id: string): boolean
	return Shared.brings(player, id)
end

function Upgrades.owns(player: Player, id: string): boolean
	return Shared.owns(player, id)
end

function Upgrades.count(player: Player, id: string): number
	return Shared.count(player, id)
end

function Upgrades.spend(player: Player, id: string, n: number?): boolean
	return Shared.spend(player, id, n)
end

function Upgrades.give(player: Player, id: string, n: number?): number
	return Shared.give(player, id, n)
end

-- What the next buy of a consumable gets you: how many, for how much (a pack, or what's left
-- under the cap for its share of the price). Nil when it's full. (The board works it out the same.)
function Upgrades.offer(player: Player, id: string): (number?, number?)
	local g = gearById[id]
	if not g or g.kind ~= "consumable" then
		return nil, nil
	end
	local n = math.min(g.pack or 1, (g.cap or math.huge) - Shared.count(player, id))
	if n <= 0 then
		return nil, nil
	end
	return n, math.ceil(g.price * n / (g.pack or 1))
end

-- Buy a piece of gear: one tool or the ability (into the kit); a consumable's pack (up to its
-- cap); the flashlight or the bat again once one's been lost on a job ("basic": owned till then).
function Upgrades.buyGear(player: Player, id: any): string
	local g = typeof(id) == "string" and gearById[id]
	if not g then
		return "?"
	end
	if not ready(player) then
		return "busy"
	end
	-- (gear sold only to the skilled: its `needs`, an upgrade's level; the Skimmer needs Hacking)
	local need = if typeof(Shared.gearNeeds) == "function" and not Shared.owns(player, g.id)
		then Shared.gearNeeds(player, g.id)
		else nil
	if need then
		notify(player, string.format("%s: you'd need %s first.", g.name, need), WARN)
		return "locked"
	end
	if g.kind == "consumable" then
		local n, price = Upgrades.offer(player, g.id)
		if not n or not price then
			notify(player, string.format("%s: you can't carry more than %d.", g.name, g.cap or 0), WARN)
			return "max"
		end
		if not pay(player, price) then
			-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
			if not Game.Trolls.short(player, price) then
				notify(player, "Not enough cash.", WARN)
			end
			return "broke"
		end
		Shared.give(player, g.id, n)
		if gifting[player] then
			gifting[player].got = n
		end
		notify(player, string.format("%s: %d now.", g.name, Shared.count(player, g.id)))
	else
		if Shared.owns(player, g.id) then
			notify(player, "You've already got one.", WARN)
			return "max"
		end
		if not pay(player, g.price) then
			-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
			if not Game.Trolls.short(player, g.price) then
				notify(player, "Not enough cash.", WARN)
			end
			return "broke"
		end
		Shared.give(player, g.id)
		notify(
			player,
			if g.kind == "ability" then string.format("%s: in your pocket.", g.name) else deliver(player, g.id)
		)
	end
	saveSoon(player)
	return "ok"
end

-- A gun (Config.Gear): one, into the kit, with its own rounds: the
-- pistol's into the pocket, the minigun's belt full. Its price is the game's (Config.Guns).
function Upgrades.buyGun(player: Player, id: any): string
	local gun = typeof(id) == "string" and Config.Guns[id]
	if not gun then
		return "?"
	end
	if not ready(player) then
		return "busy"
	end
	if Game.Data.ownsGear(player, gun.Id) then
		notify(player, "You've already got one.", WARN)
		return "max"
	end
	-- (A Robux order, Upgrades.gift: it was on sale where they ordered it, and it's paid for.)
	if not gifting[player] and not Config.gearOnSale(player, gun.Id, "Career") then
		return "?"
	end
	if not pay(player, gun.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, gun.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return "broke"
	end
	Game.Data.giveGear(player, gun.Id)
	player:SetAttribute(Shared.kitAttr(gun.Id), true)
	local rounds = ""
	if gun.AmmoAttr then
		if Game.Gun and typeof(Game.Gun.fillBelts) == "function" then
			Game.Gun.fillBelts(player, gun.Id)
		end
	elseif not gun.Unlimited and (gun.Rounds or 0) > 0 then
		local added = Game.Data.addAmmo(player, gun.Rounds)
		if added > 0 then
			rounds = string.format(" %d rounds in your pocket.", added)
		end
	end
	notify(player, deliver(player, gun.Id) .. rounds)
	saveSoon(player)
	return "ok"
end

-- A gun light (Config.Perks: the gun light, the super flashlight): fitted.
function Upgrades.buyPerk(player: Player, id: any): string
	local perk = typeof(id) == "string" and Config.PerkById[id]
	if not perk then
		return "?"
	end
	if not ready(player) then
		return "busy"
	end
	if Game.Data.ownsGear(player, perk.Id) then
		notify(player, "You've already got one.", WARN)
		return "max"
	end
	if not pay(player, perk.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, perk.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return "broke"
	end
	Game.Data.giveGear(player, perk.Id)
	if perk.Id == "GunLight" and Config.gunLight(player, player:GetAttribute("Equipped")) then
		lightUp(player)
	end
	local title = tostring(perk.Title or perk.Id)
	title = string.upper(string.sub(title, 1, 1)) .. string.sub(title, 2)
	notify(
		player,
		if perk.Id == "GunLight"
			then "Gun light: fitted. F with a gun in your hands: full, low, off."
			else string.format("%s: fitted.", title)
	)
	saveSoon(player)
	return "ok"
end

-- A box of rounds for the pistol (Config.AmmoPack), up to the pocket's Config.MaxAmmo.
-- Shared.Economy's AMMO (2026-12-14): a box for gun `id` (none named: the pistol), one of theirs:
-- Config.ammoOffer's count for its price, a box or what's left under the most the gun carries.
-- Nothing is said on the screen: the row's own count and the store's "Order placed" are the word.
-- Config.bulkRounds (Shared.Economy's BULK_ROUNDS): `mult` boxes of them (one of its Bulk steps:
-- 1, 10, 100; nothing: one) and the free ones on top, into the truck's reserve (server/Gun.stock,
-- which fills the gun from it): Config.bulkOffer's count and price. "?" for a `mult` that's no
-- step, "max" when the reserve hasn't the room.
function Upgrades.buyAmmo(player: Player, id: any, mult: any?): string
	if Config.bulkRounds() then
		local gun = Config.Guns[if typeof(id) == "string" then id else "Pistol"]
		if not gun or not Game.Data.ownsGear(player, gun.Id) or not Config.Economy.bulkStep(mult) then
			return "?"
		end
		if not ready(player) then
			return "busy"
		end
		local n, free, price = Config.bulkOffer(player, gun, mult)
		if not n or not free or not price then
			return "max"
		end
		if not pay(player, price) then
			Game.Trolls.short(player, price) -- (by the Robux offer: the price it stopped at)
			return "broke"
		end
		Game.Gun.stock(player, gun.Id, n + free)
		if gifting[player] then
			gifting[player].got = n + free
		end
		saveSoon(player)
		return "ok"
	end
	if Config.Economy.AMMO then
		local gun = Config.Guns[if typeof(id) == "string" then id else "Pistol"]
		if not gun or not Game.Data.ownsGear(player, gun.Id) then
			return "?"
		end
		if not ready(player) then
			return "busy"
		end
		local n, price = Config.ammoOffer(player, gun)
		if not n or not price then
			return "max"
		end
		if not pay(player, price) then
			Game.Trolls.short(player, price) -- (by the Robux offer: the price it stopped at)
			return "broke"
		end
		Game.Gun.addRounds(player, gun.Id, n)
		if gifting[player] then
			gifting[player].got = n
		end
		saveSoon(player)
		return "ok"
	end
	local pack = Config.AmmoPack
	if not ready(player) then
		return "busy"
	end
	if Game.Data.ammo(player) + pack.Count > Config.MaxAmmo then
		notify(player, string.format("Your pockets hold %d rounds.", Config.MaxAmmo), WARN)
		return "max"
	end
	if not pay(player, pack.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, pack.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return "broke"
	end
	Game.Data.addAmmo(player, pack.Count)
	notify(player, string.format("Rounds: %d now.", Game.Data.ammo(player)))
	saveSoon(player)
	return "ok"
end

-- Is `troll` (Config.Shop) sold here: not another night's own (Config.trollAvailable for a Career
-- round: the Bigfoot is Night 1's), and with enough of the crew about for one that needs them.
function Upgrades.prankOnSale(troll: any): boolean
	local alive = 0
	for _, p in game:GetService("Players"):GetPlayers() do
		if p:GetAttribute("Status") == "Alive" then
			alive += 1
		end
	end
	return typeof(troll) == "table" and Config.trollAvailable(troll, "Career", true, alive)
end

-- A prank (a troll's pack: Config.Shop's Packs, the same charges for the same price).
function Upgrades.buyPrank(player: Player, id: any, count: any): string
	local troll = typeof(id) == "string" and trollById[id]
	if not troll or not Upgrades.prankOnSale(troll) then
		return "?"
	end
	local pack = nil
	for _, p in troll.Packs or {} do
		if p.Count == count then
			pack = p
		end
	end
	if not pack then
		return "?"
	end
	if not ready(player) then
		return "busy"
	end
	if Game.Data.trollCharges(player, troll.Id) + pack.Count > Config.trollMax(troll) then
		notify(player, "You can't carry more.", WARN)
		return "max"
	end
	if not Game.Data.spend(player, pack.Price) then
		-- (Not said when it came by the Robux offer: server/Trolls.short keeps the price.)
		if not Game.Trolls.short(player, pack.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return "broke"
	end
	Game.Data.addTrollCharges(player, troll.Id, pack.Count)
	notify(player, string.format("%s: %d now.", troll.Title or troll.Name, Game.Data.trollCharges(player, troll.Id)))
	saveSoon(player)
	return "ok"
end

-- A "Bring tonight" toggle: a tool's, the flashlight's (not with the headlamp on: that's your
-- light), the bat's, a gun's (Shared.Guns). Only at base: what you took is what you've got till
-- 7 AM. Left at base it's off the hotbar and out of the kit (Config.itemInReach, Shared.kitList).
function Upgrades.setKit(player: Player, id: any, on: any): string
	local g = typeof(id) == "string" and (gearById[id] or Shared.GunById[id])
	local kind = if g then Shared.kitKind(g.id) else nil
	if not g or not kind or not Shared.owns(player, g.id) or (kind == "flashlight" and Shared.headlamp(player)) then
		return "?"
	end
	if ctx and ctx.phase and ctx.phase() ~= "Base" then
		notify(player, "Not now: on the job, you've got what you brought.", WARN)
		return "busy"
	end
	local want = on ~= false
	if (player:GetAttribute(Shared.kitAttr(g.id)) ~= false) == want then
		return "ok"
	end
	if not ready(player) then
		return "busy"
	end
	player:SetAttribute(Shared.kitAttr(g.id), want)
	notify(
		player,
		if want then string.format("%s comes along tonight.", g.name) else string.format("%s stays at base.", g.name)
	)
	return "ok"
end

-- An order at the store, by kind: "Upgrade" (a level), "Gear" (Shared.Gear), "Gun", "Perk" (a
-- gun light), "Ammo", "Prank" (`count`: one of its packs). Only on the truck's computer, at base
-- or on a job (Shared.atStore): anything else is refused, quietly ("closed").
local ORDERS: { [string]: (Player, any, any) -> string } = {
	Upgrade = function(p, id)
		return Upgrades.buy(p, id)
	end,
	Gear = function(p, id)
		return Upgrades.buyGear(p, id)
	end,
	Gun = function(p, id)
		return Upgrades.buyGun(p, id)
	end,
	Perk = function(p, id)
		return Upgrades.buyPerk(p, id)
	end,
	Ammo = function(p, id, count)
		return Upgrades.buyAmmo(p, id, count) -- (`count`: rounds in bulk, how many boxes)
	end,
	Prank = function(p, id, count)
		return Upgrades.buyPrank(p, id, count)
	end,
}

function Upgrades.order(player: Player, kind: any, id: any, count: any): string
	local fn = typeof(kind) == "string" and ORDERS[kind]
	if not fn then
		return "?"
	elseif not Shared.atStore(player) then
		return "closed"
	end
	return fn(player, id, count)
end

-- A Robux order (Config.RobuxBuy; server/Trolls.processReceipt), delivered: `order` is Config.
-- robuxOrder's, as the player's record kept it ({ Kind, Id, Level?, Count?, Mult?, Cash }). The thing is
-- given by the store's own buy above, for no cash and wherever they are (the lobby, a later
-- session: the receipt comes when it comes), with the store's own line on the screen. Returns the
-- cash still owed for what couldn't be given, for the receipt to pay instead:
--   0              all of it was given
--   order.Cash     none of it: it's theirs already, it's maxed or full, it isn't sold any more,
--                  the level ordered isn't their next one
--   a share        a pack or a box that only partly fit under its cap: the rest, at its share of
--                  the price
-- A "Revive" order (Shared.Economy's REVIVE_FEE) is Career/Revive's to deliver: 0 if it stands them
-- up, order.Cash if they aren't out of hearts on a job any more.
function Upgrades.gift(player: Player, order: { [string]: any }): number
	local cash = if typeof(order.Cash) == "number" then math.max(0, order.Cash) else 0
	if order.Kind == "Revive" then
		-- (Shared.Economy's REVIVE_FEE: no thing of the store's. Career/Revive stands them up if
		-- they're still out of hearts on that job and it's still that revive; else the fee in cash.)
		local R = Game.CareerRevive
		local ok, up = pcall(function(): boolean
			return R ~= nil and R.gift(player, order) == true
		end)
		if not ok then
			warn("[Upgrades] a Robux revive failed:", up)
		end
		return if ok and up then 0 else cash
	end
	local fn = if order.Kind ~= "Prank" then ORDERS[order.Kind] else nil -- (no prank is sold for Robux)
	if not fn or typeof(order.Id) ~= "string" then
		return cash
	end
	if order.Kind == "Upgrade" and Upgrades.level(player, order.Id) + 1 ~= order.Level then
		return cash -- (they bought that level meanwhile: the next one costs something else)
	end
	local gift: { got: number? } = {}
	gifting[player] = gift
	-- (Mult: rounds in bulk, the boxes ordered. No other kind sold for Robux reads a third word.)
	local ok, result = pcall(fn, player, order.Id, order.Mult)
	gifting[player] = nil
	if not ok then
		warn("[Upgrades] a Robux order failed:", order.Kind, order.Id, result)
		return cash
	end
	if result ~= "ok" then
		return cash
	end
	local want = order.Count
	if typeof(want) == "number" and want > 0 and gift.got and gift.got < want then
		return math.floor(cash * (want - gift.got) / want)
	end
	return 0
end

-- Store requests (client Session): { career = "Upgrade", id = "Speed" }, { career = "Gear", id =
-- "Axe" } (buy it, or its next pack), { career = "Gun", id = "Pistol" }, { career = "Perk", id =
-- "GunLight" }, { career = "Ammo" } (Shared.Economy's AMMO: { career = "Ammo", id = "Rifle" }, a
-- box for that gun), { career = "Prank", id = "Slap", count = 3 }, and the
-- "Bring tonight" box: { career = "Kit", id = "Axe", on = false }.
function Upgrades.onRequest(player: Player, value: { [string]: any }): boolean
	-- (orders only from the truck's computer: Upgrades.order checks)
	if typeof(value.career) == "string" and ORDERS[value.career] then
		Upgrades.order(player, value.career, value.id, value.count)
		return true
	elseif value.career == "Kit" then
		Upgrades.setKit(player, value.id, value.on)
		return true
	end
	return false
end

-- Contract -------------------------------------------------------------------------------------------

-- (init.luau, after the map and the base are built, before the parts' init: Game.CareerGear is
-- there for them.)
function Upgrades.init(game_, context: any?)
	Game = game_
	ctx = context
	Game.CareerGear = {
		has = Upgrades.has,
		owns = Upgrades.owns,
		count = Upgrades.count,
		spend = Upgrades.spend,
		give = Upgrades.give,
		kitSlots = Shared.kitSlots,
		def = function(id: string): any
			return gearById[id]
		end,
		testHealth = Upgrades.testHealth, -- (Config.TestHealth on this body, or nil: Career/Wounds)
	}
	-- (server Gun's and Trolls' own buys, in a Career round: the store's, at the computer only)
	Game.CareerShop = {
		order = Upgrades.order,
		gift = Upgrades.gift, -- (a Robux order's delivery: server/Trolls.processReceipt)
	}
	Badges.init(Game)
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		nextBuy[p] = nil
		gifting[p] = nil
	end)
end

-- Studio: `night career gear all` (every tool, full packs) · `gear reset` (none of it) · `gear`
-- (what you've got) · `night career locksmith [0|1|2]` (the Locksmith perk's level) ·
-- `night career spotter [0|1]` (the Camera sense perk's).
function Upgrades.debug(d: { [string]: any })
	Badges.debug(d) -- (`career badges`)
	-- `career perks [...]`: the endgame perks (Shared.CareerPerks), set for this player and read
	-- back as the game uses them.
	--   perks                     the levels and what they come to: max health, the share of
	--                             damage that lands and what a round costs the bar, each bullet
	--                             gun's magazine / carried / reload / gaps (tap, held, the server's)
	--                             / projectiles a pull, and what Multishot has cast since `reset`
	--   perks max | none          every one to its top / to 0
	--   perks <n>                 every one to level n (as far as each goes)
	--   perks <Key>=<n>           one of them: Health, Armor, Ammo, Reload, Rate, Multi (or its id)
	--   perks prices              each ladder: every level's price and the sum
	--   perks round [police|guard] [n]   n rounds (1) land on you through Career/Wounds.shot:
	--                             what each did and the health they took
	--   perks reset               Multishot's counts from nought
	--   perks fire <Gun> [seconds]   the gun in your hands and its trigger held for that long (3)
	--                             through server/Gun.use, at the pace the client's held button
	--                             keeps (Config.holdGap in your hands, a frame at the quickest):
	--                             pulls sent, the ones the server took and how many a second,
	--                             rounds before and after, what Multishot cast and sent, the
	--                             server's own time in those calls, and the frame and the
	--                             kilobits a second sent while it ran beside a second before it
	--   perks reload <Gun>        its magazine emptied and changed (Gun.reload): the seconds it took
	-- A level set here is set as a purchase sets it (Data.setCareerLevel), and is put to work at
	-- once. In a session that's saved it would be saved: Studio's test places aren't.
	d.perks = function(player: Player, arg: any): string
		local words = string.split(tostring(arg or ""), " ")
		local what = string.lower(words[1] or "")
		local KEYS = { "Health", "Armor", "Ammo", "Reload", "Rate", "Multi" }
		local R: any = Perks.Rows
		local function set(key: string, n: number)
			local row = R[key]
			Game.Data.setCareerLevel(player, row.Perk, math.clamp(math.floor(n), 0, row.Levels))
		end
		local function body(): (number, number)
			local h = humanoidOf(player)
			return if h then h.Health else 0, if h then h.MaxHealth else 0
		end
		if what == "prices" then
			local out = {}
			for _, key in KEYS do
				local row = R[key]
				local u = byId[row.Perk]
				local sum, list = 0, {}
				for _, price in u.prices do
					sum += price
					table.insert(list, Config.money(price))
				end
				table.insert(
					out,
					string.format(
						"%s (%s, %d levels, %s): %s | all of it %s",
						row.Name,
						row.Perk,
						#u.prices,
						if u.unsold then "not sold" else "sold",
						table.concat(list, ", "),
						Config.money(sum)
					)
				)
			end
			return table.concat(out, "\n")
		elseif what == "round" then
			local W = Game.CareerWounds
			if not W then
				return "perks round: no Career/Wounds"
			end
			local who = string.lower(words[2] or "police")
			local n = math.clamp(math.floor(tonumber(words[3]) or tonumber(words[2]) or 1), 1, 2000)
			local cause = if who == "guard" then "Shot by a guard" else "Shot by the police"
			local c = player.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local from = if root then root.Position + root.CFrame.LookVector * 30 else nil
			local before = body()
			local did: { [string]: number } = {}
			for _ = 1, n do
				local res = W.shot(player, from, cause)
				did[res] = (did[res] or 0) + 1
			end
			local list = {}
			for res, count in did do
				table.insert(list, res .. " x" .. count)
			end
			table.sort(list)
			local after, max = body()
			return string.format(
				"%d round%s (%s): %s · health %.1f -> %.1f / %.0f (%.2f off) · plates left %s",
				n,
				if n == 1 then "" else "s",
				cause,
				table.concat(list, ", "),
				before,
				after,
				max,
				before - after,
				tostring(player:GetAttribute("CareerArmor") or 0)
			)
		elseif what == "fire" or what == "reload" then
			local gun = Config.Guns[words[2] or ""]
			if not gun or not Game.Data.ownsGear(player, gun.Id) then
				return "perks " .. what .. " <Gun>: a gun of yours (Pistol, Rifle, Shotgun, Minigun ...)"
			end
			local RunService = game:GetService("RunService")
			local Stats = game:GetService("Stats")
			Game.Items.equip(player, gun.Id)
			task.wait(0.4)
			if Game.Items.equipped(player) ~= gun.Id then
				return "perks " .. what .. ": couldn't take the " .. gun.Id .. " in hand"
			end
			if what == "reload" then
				if not Config.reloadable(player, gun) then
					return gun.Id .. ": nothing to change in these hands (endless, or no magazine)"
				end
				player:SetAttribute(Config.magAttr(gun), 0)
				local t0 = os.clock()
				Game.Gun.reload(player)
				while os.clock() - t0 < 8 and (Config.magRounds(player, gun) or 0) <= 0 do
					RunService.Heartbeat:Wait()
				end
				return string.format(
					"%s: magazine changed in %.2f s (the row's %s, Quick hands makes it %.2f) · %d in it now",
					gun.Id,
					os.clock() - t0,
					tostring(gun.Reload or 1.4),
					Perks.reload(player, gun.Reload or 1.4),
					Config.magRounds(player, gun) or -1
				)
			end
			local seconds = math.clamp(tonumber(words[3]) or 3, 0.2, 20)
			local gap = Config.holdGap(gun.Id, player) or Config.useGap(gun.Id, player)
			local c = player.Character
			local head = c and c:FindFirstChild("Head") :: BasePart?
			if not head then
				return "perks fire: no body"
			end
			-- (A second of nothing first: the frame and the send rate to compare with.)
			local function sample(span: number, each: (() -> ())?): (number, number, number)
				local frames, kbps, worst = 0, 0, 0
				local t0 = os.clock()
				while os.clock() - t0 < span do
					local dt = RunService.Heartbeat:Wait()
					frames += 1
					kbps += Stats.DataSendKbps
					worst = math.max(worst, dt)
					if each then
						each()
					end
				end
				return (os.clock() - t0) / math.max(frames, 1) * 1000, kbps / math.max(frames, 1), worst * 1000
			end
			local idleMs, idleKbps, idleWorst = sample(1, nil)
			local stats = Game.Gun.multiStats
			stats.pulls, stats.want, stats.rays, stats.drawn, stats.since = 0, 0, 0, 0, os.clock()
			local had = Game.Gun.rounds(player, gun.Id)
			local sent, spent, last = 0, 0, -1
			local began = os.clock()
			local ms, kbps, worst = sample(seconds, function()
				local t = os.clock()
				if t - last >= gap then
					last = t
					sent += 1
					Game.Gun.use(player, gun.Id, head.CFrame.LookVector, head.Position)
					spent += os.clock() - t
				end
			end)
			local span = os.clock() - began
			local took = Game.Gun.rates(player, span).Accepted[gun.Id] or 0
			local left = Game.Gun.rounds(player, gun.Id)
			return string.format(
				"%s held %.1f s at a gap of %.3f s: %d pulls sent, %d taken by the server (%.1f a s; its own gap %.3f)"
					.. " · rounds %d -> %d (%d used%s) · multishot: %d pulls, %d projectiles asked, %d lines cast (%.0f a s),"
					.. " %d sent to be drawn (%.0f a s) · the server's time in those calls %.2f ms in all, %.3f ms a pull,"
					.. " %.2f ms a second · frame %.2f ms (worst %.1f) against %.2f (worst %.1f) idle"
					.. " · sent %.1f kbps against %.1f idle",
				gun.Id,
				span,
				gap,
				sent,
				took,
				took / span,
				Config.serverGap(gun.Id, player),
				had,
				left,
				had - left,
				if Config.endless(player, gun) then ", endless in these hands" else "",
				stats.pulls,
				stats.want,
				stats.rays,
				stats.rays / span,
				stats.drawn,
				stats.drawn / span,
				spent * 1000,
				spent * 1000 / math.max(sent, 1),
				spent * 1000 / span,
				ms,
				worst,
				idleMs,
				idleWorst,
				kbps,
				idleKbps
			)
		elseif what == "reset" then
			local stats = Game.Gun.multiStats
			stats.pulls, stats.want, stats.rays, stats.drawn, stats.since = 0, 0, 0, 0, os.clock()
		elseif what == "max" or what == "none" or tonumber(what) then
			for _, key in KEYS do
				set(key, if what == "max" then 99 elseif what == "none" then 0 else tonumber(what) :: number)
			end
		elseif what ~= "" then
			local id, lv = string.match(words[1], "^(%a+)=(%d+)$")
			local done = false
			for _, key in KEYS do
				if id and (string.lower(id) == string.lower(key) or string.lower(id) == string.lower(R[key].Perk)) then
					set(key, tonumber(lv) or 0)
					done = true
				end
			end
			if not done then
				return "perks [max | none | <n> | <Health|Armor|Ammo|Reload|Rate|Multi>=<n> | prices | round [police|guard] [n]"
					.. " | fire <Gun> [seconds] | reload <Gun> | reset]"
			end
		end
		local gs = ReplicatedStorage:FindFirstChild("GameState")
		if what ~= "" and gs and gs:GetAttribute("Mode") == "Career" then
			Upgrades.apply(player)
			if Game.Gun and typeof(Game.Gun.topUp) == "function" then
				Game.Gun.topUp(player)
			end
		end
		local levels = {}
		for _, key in KEYS do
			table.insert(
				levels,
				string.format(
					"%s %d/%d (works as %d)",
					key,
					Upgrades.level(player, R[key].Perk),
					R[key].Levels,
					Perks.level(player, key)
				)
			)
		end
		local health, max = body()
		local out = {
			string.format(
				"ENDGAME_PERKS %s · in a brawl %s · %s",
				tostring(Perks.ENDGAME_PERKS),
				tostring(player:GetAttribute("Brawl") == true),
				table.concat(levels, " · ")
			),
			string.format(
				"health %.1f / %.0f (the perk's share of it +%d) · damage that lands x %.4f (%.1f%% off)"
					.. " · a round through costs %s · a blast worth 70 of a body's 100 takes %.2f",
				health,
				max,
				Perks.health(player),
				Perks.share(player),
				(1 - Perks.share(player)) * 100,
				if Perks.bar(player)
					then string.format("%.2f health off the bar", Perks.taken(player, R.Armor.Round))
					else "a wound (no bar: two put you down)",
				Perks.takenOfMax(player, 0.7 * max)
			),
		}
		for _, id in { "Pistol", "Rifle", "Shotgun", "Minigun" } do
			local gun = Config.Guns[id]
			if gun then
				local have, mag = 0, nil
				if Game.Data.ownsGear(player, id) then
					have, mag = Game.Gun.rounds(player, id)
				end
				local base = if gun.Shot then gun.Shot else math.max(1, gun.Pellets or 1)
				table.insert(
					out,
					string.format(
						"%s: magazine %s (row %s) · carries %s (row %s) · has %d%s · reload %.2f s (row %s)"
							.. " · gap tap %.3f held %.3f server %.3f (row tap %.3f held %.3f)"
							.. " · %d projectile%s a pull for %d round%s%s",
						id,
						tostring(if typeof(gun.Mag) == "number" then Config.magSize(player, gun) else "-"),
						tostring(gun.Mag or "-"),
						tostring(Config.carries(player, gun) or "-"),
						tostring(gun.Cap or "-"),
						have,
						if mag then string.format(" (%d in the magazine)", mag) else "",
						Perks.reload(player, gun.Reload or 1.4),
						tostring(gun.Reload or "-"),
						Config.useGap(id, player),
						Config.holdGap(id, player) or 0,
						Config.serverGap(id, player),
						Config.useGap(id),
						Config.holdGap(id) or 0,
						base * Perks.shots(player, gun),
						if base * Perks.shots(player, gun) == 1 then "" else "s",
						if gun.Shot then 1 else base,
						if (if gun.Shot then 1 else base) == 1 then "" else "s",
						if base * Perks.shots(player, gun) > R.Multi.PullRays
							then string.format(
								" (cast as %d lines, each worth %.2f)",
								R.Multi.PullRays,
								base * Perks.shots(player, gun) / R.Multi.PullRays
							)
							else ""
					)
				)
			end
		end
		local stats = Game.Gun.multiStats
		local span = math.max(os.clock() - stats.since, 0.001)
		table.insert(
			out,
			string.format(
				"multishot since reset (%.1f s): %d pulls · %d projectiles asked · %d lines cast (%.0f a s)"
					.. " · %d lines sent to be drawn (%.0f a s) · rules: %d a pull, %d a second, %d drawn a second",
				span,
				stats.pulls,
				stats.want,
				stats.rays,
				stats.rays / span,
				stats.drawn,
				stats.drawn / span,
				R.Multi.PullRays,
				R.Multi.SecondRays,
				R.Multi.Tracers
			)
		)
		return table.concat(out, "\n")
	end
	-- `career locksmith [0 | 1 | 2]`: the Locksmith perk's level (as bought: it's saved with the
	-- rest), at work on the next lock. Says where it stands: the level, and what it makes of the
	-- lockpick's hold (× 1 plain, × 0.5, × 0: a press). A tester isn't given the perk (Data.
	-- testUnlock hands out gear, not levels): 0 is the game as bought.
	d.locksmith = function(player: Player, arg: any): string
		local top = #byId.Locksmith.prices
		local n = tonumber(arg)
		if n then
			Game.Data.setCareerLevel(player, "Locksmith", math.clamp(math.floor(n), 0, top))
		end
		return string.format(
			"Locksmith %d/%d · the lockpick's hold × %s",
			Shared.locksmithLevel(player),
			top,
			tostring(Shared.pickTime(player, 1))
		)
	end
	-- `career spotter [0 | 1]`: the Camera sense perk's level (as bought: saved with the rest).
	-- With it the cameras' red scan light and cone show on your screen (client Career/People).
	d.spotter = function(player: Player, arg: any): string
		local n = tonumber(arg)
		if n then
			Game.Data.setCareerLevel(player, "Spotter", math.clamp(math.floor(n), 0, #byId.Spotter.prices))
		end
		return string.format("Camera sense %d/%d", Upgrades.level(player, "Spotter"), #byId.Spotter.prices)
	end
	-- `career legs [n | max | reset | speed=n | jump=n]`: the running shoes' and the spring heels'
	-- levels (n: both, as far as each goes), put to work at once on a job night. Says where they
	-- stand: the levels, and what the client's legs read.
	-- `career legs sneakers` / `nosneakers`: a pair of the nitro sneakers (Shared's
	-- NITRO_SNEAKERS), theirs and brought / not theirs. The line ends with whether they're on,
	-- and the run and the jump client Controls comes to with everything counted.
	d.legs = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		local id, lv = string.match(what, "^(%a+)=(%d+)$")
		for _, uid in { "Speed", "Jump" } do
			local top = #byId[uid].prices
			if what == "max" then
				Game.Data.setCareerLevel(player, uid, top)
			elseif what == "reset" then
				Game.Data.setCareerLevel(player, uid, 0)
			elseif tonumber(what) then
				Game.Data.setCareerLevel(player, uid, math.clamp(math.floor(tonumber(what) :: number), 0, top))
			elseif id == string.lower(uid) then
				Game.Data.setCareerLevel(player, uid, math.clamp(tonumber(lv) or 0, 0, top))
			end
		end
		local S = Shared.Sneakers
		if S and what == "sneakers" then
			Shared.give(player, S.id)
			player:SetAttribute(Shared.kitAttr(S.id), true)
		elseif S and what == "nosneakers" then
			player:SetAttribute(Shared.toolAttr(S.id), nil)
			player:SetAttribute(Shared.kitAttr(S.id), nil)
		end
		local gs = ReplicatedStorage:FindFirstChild("GameState")
		if what ~= "" and gs and gs:GetAttribute("Mode") == "Career" then
			Upgrades.apply(player)
		end
		-- (The sums client Controls does: the nitrogen's, with a breath on or the sneakers.)
		local T = Shared.Tonic
		local runBonus = tonumber(player:GetAttribute("RunBonus")) or 0
		local jumpUp = tonumber(player:GetAttribute("CareerJumpHeight")) or 0
		local worn = Shared.sneakersOn(player)
		local run, jump = Config.RunSpeed + runBonus, math.max(4.5, jumpUp)
		if worn or Shared.tonicActive(player) then
			run = math.max(run, (Config.RunSpeed + math.min(runBonus, T.Shoes or runBonus)) * T.Run)
			jump = math.max(T.Jump, jumpUp)
		end
		return string.format(
			"legs: Speed %d/%d (walk +%s, run +%s) · Jump %d/%d (jump height %s) · nitro sneakers %s · a run %.1f studs/s, a jump %.1f studs",
			Upgrades.level(player, "Speed"),
			#byId.Speed.prices,
			tostring(player:GetAttribute("WalkBonus") or 0),
			tostring(player:GetAttribute("RunBonus") or 0),
			Upgrades.level(player, "Jump"),
			#byId.Jump.prices,
			tostring(player:GetAttribute("CareerJumpHeight") or "plain"),
			if not S
				then "switched off"
				elseif worn then "on"
				elseif Shared.owns(player, S.id) then "left at base"
				else "not theirs",
			run,
			jump
		)
	end
	-- `career econ [...]`: the economy (Shared.Economy; Config's testing switches), to see and to try.
	--   econ                 the switches, how this player's record was loaded, what they hold
	--   econ record          what a save would write now, as JSON
	--   econ reload          that record through JSON and loaded again, as the next session would
	--                        (a local file has no data store): says whether it came back the same
	--   econ reload legacy   the same without its Career.Rounds, as a record from before the
	--                        rounds were counted: every gun of theirs comes back full
	--   econ new             a brand-new player: no record, the starting coins and kit
	--   econ load <json>     a record written out as JSON (what a save holds: Coins, Trolls, Gear,
	--                        Ammo, Career), loaded as the next session would: what a save would
	--                        write back after it (an old record's keys, kept or not)
	--   econ prices          every price, old → new
	--   econ ammo            every gun's magazine, reload, rate, box, price and the most it carries
	--   econ power           every gun's own numbers as the game holds them now (after every rate
	--                        switch): price, what a round does, the seconds between two with the
	--                        button down, rounds a tick, magazine, reload, reach, and what follows
	--                        from them: rounds a second firing, the same with its reloads counted
	--                        (Economy's Rate), and the damage a second of each
	--   econ rounds          what's in each gun of theirs: magazine / the rest it carries, and
	--                        what waits in the truck (Shared.Economy's BULK_ROUNDS)
	--   econ buy <Kind> <Id> [count]   an order as the store's (Upgrades.order's kinds), wherever
	--                        they stand: what it answered, the coins before and after
	--   econ restock         a job's start for their guns (Gun.restock)
	--   econ regular [off]   a regular player's hearts and health in this session, with
	--                        Config.TestUnlock on: Upgrades.lives deals them as it does anyone who
	--                        isn't a tester (the attribute TestRegular; `new`, `reload` and `load`
	--                        set it too), tonight's hearts are dealt again and the body's health is
	--                        a body's own (no Config.TestHealth). `off`: a tester's again.
	--   econ tester          this session a tester's (Data.debugTester: every weapon and all the
	--                        gear, endless rounds, Config.TestCoinsHook, the tester's health bar),
	--                        as Config.TestUnlock made every Studio session till 2026-12-16.
	--                        Refused in a session that's saved to the data store.
	--   econ hearts [n]      the Second chance level set to n (0 to its top) and tonight's hearts
	--                        dealt again as a job's start deals them; no n: where they stand. The
	--                        line says both switches, who they are, the mode and its hearts, the
	--                        level, tonight's hearts and the body's health.
	--   econ robux [...]     the Robux coin packs with no product made: see the branch below
	d.econ = function(player: Player, arg: any): string
		local words = string.split(tostring(arg or ""), " ")
		local what = string.lower(words[1] or "")
		local E = Config.Economy
		local Http = game:GetService("HttpService")
		-- Tonight's hearts as a job's start deals them (Career/Session: Upgrades.lives over the mode's).
		local function dealHearts(): string
			local gs = ReplicatedStorage:FindFirstChild("GameState")
			local modeId = gs and gs:GetAttribute("Difficulty")
			local mode = Config.getMode(modeId)
			local most = (mode and mode.Lives) or 1
			local n = Upgrades.lives(player, most)
			if gs and gs:GetAttribute("Mode") == "Career" and player:GetAttribute("Status") == "Alive" then
				player:SetAttribute("Lives", n)
				player:SetAttribute("LivesMax", n)
				Upgrades.applyHealth(player) -- (a tester's bar goes with a tester's hearts: Config.TestHealth)
			end
			-- (The body's health beside them: Config.TestHealth is what a tester has for the lives.)
			local h = humanoidOf(player)
			return string.format(
				"HEARTS_FROM_ONE %s · LIVES_MODE_CAP %s · %s · mode %s: %s · Second chance %d/%d (next %s)"
					.. " · a job starts with %d · tonight %s of %s · health %s / %s (TestHealth %s)",
				tostring(E.HEARTS_FROM_ONE),
				tostring(E.LIVES_MODE_CAP),
				if isTester(player) then "a tester" else "a regular player",
				tostring(modeId),
				if E.LIVES_MODE_CAP
					then string.format("%d heart%s at the most", most, if most == 1 then "" else "s")
					elseif E.HEARTS_FROM_ONE then "gives none"
					else string.format("%d and the upgrade's", most),
				Upgrades.level(player, "Lives"),
				#byId.Lives.prices,
				tostring(Upgrades.price(player, "Lives") or "maxed"),
				n,
				tostring(player:GetAttribute("Lives")),
				tostring(player:GetAttribute("LivesMax")),
				if h then string.format("%.0f", h.Health) else "-",
				if h then string.format("%.0f", h.MaxHealth) else "-",
				tostring(Config.TestHealth)
			)
		end
		local function settle()
			pcall(Game.Items.equip, player, Game.Items.equipped(player)) -- (put away what isn't theirs now)
			local gs = ReplicatedStorage:FindFirstChild("GameState")
			if gs and gs:GetAttribute("Mode") == "Career" then
				Upgrades.apply(player)
			end
			dealHearts()
		end
		local function roundsLine(): string
			local out = {}
			for _, gun in Config.Gear do
				if Game.Data.ownsGear(player, gun.Id) then
					local have, mag = Game.Gun.rounds(player, gun.Id)
					local stock = Config.reserve(player, gun) -- (the truck's reserve: BULK_ROUNDS)
					table.insert(
						out,
						(
							if Config.endless(player, gun)
								then gun.Id .. " endless"
								elseif mag then string.format("%s %d/%d", gun.Id, mag, have - mag)
								else string.format("%s %d", gun.Id, have)
						) .. (if stock > 0 then string.format(" +%d in the truck", stock) else "")
					)
				end
			end
			return if #out > 0 then table.concat(out, " · ") else "no gun"
		end
		if what == "record" then
			return Http:JSONEncode(Game.Data.debugRecord(player))
		elseif what == "reload" then
			local before = Http:JSONEncode(Game.Data.debugRecord(player))
			local saved = Http:JSONDecode(before)
			if words[2] == "legacy" then
				saved.Career.Rounds = nil -- (a record from before the rounds were counted: every gun full)
			end
			if not Game.Data.debugReload(player, saved) then
				return "refused: this session is saved to the data store"
			end
			settle()
			local after = Http:JSONEncode(Game.Data.debugRecord(player))
			-- (Compared as records, not as text: a table read back is written in another order.)
			local function same(x: any, y: any): boolean
				if typeof(x) ~= "table" or typeof(y) ~= "table" then
					return x == y
				end
				for k, v in x do
					if not same(v, y[k]) then
						return false
					end
				end
				for k in y do
					if x[k] == nil then
						return false
					end
				end
				return true
			end
			return string.format(
				"reloaded from the record: %s · %s",
				if same(Http:JSONDecode(before), Http:JSONDecode(after)) then "came back the same" else "DIFFERENT",
				after
			)
		elseif what == "new" then
			if not Game.Data.debugReload(player, nil) then
				return "refused: this session is saved to the data store"
			end
			settle()
			return "a new player: " .. Http:JSONEncode(Game.Data.debugRecord(player))
		elseif what == "load" then
			local text = string.match(tostring(arg or ""), "^%s*%S+%s+(.+)$")
			local ok, saved = pcall(Http.JSONDecode, Http, text or "")
			if not ok or typeof(saved) ~= "table" then
				return 'econ load <json>, e.g. econ load {"Coins":500,"Career":{"Lives":2}}'
			end
			if not Game.Data.debugReload(player, saved) then
				return "refused: this session is saved to the data store"
			end
			settle()
			return "loaded: " .. Http:JSONEncode(Game.Data.debugRecord(player))
		elseif what == "regular" then
			player:SetAttribute("TestRegular", if words[2] == "off" then nil else true)
			return dealHearts()
		elseif what == "tester" then
			-- (What Config.TestUnlock gave every Studio session till 2026-12-16, for this one: the
			-- kit, endless rounds, Config.TestCoinsHook and the tester's health bar.)
			if not Game.Data.debugTester(player) then
				return "refused: this session is saved to the data store"
			end
			settle()
			return "a tester: " .. dealHearts()
		elseif what == "hearts" then
			local n = tonumber(words[2])
			if n then
				Game.Data.setCareerLevel(player, "Lives", math.clamp(math.floor(n), 0, #byId.Lives.prices))
			end
			return dealHearts()
		elseif what == "prices" then
			local out = {}
			local function row(name: string, was: any, now: any)
				local function text(v: any): string
					if typeof(v) ~= "table" then
						return tostring(v)
					end
					local list = {}
					for _, n in v do
						table.insert(list, tostring(n))
					end
					return table.concat(list, ",")
				end
				table.insert(out, string.format("%s %s -> %s", name, text(was), text(now)))
			end
			-- (A price the audit changed, E.PRICE_AUDIT: the 2026-12-14 number beside it.)
			local function audited(list: string, id: string): string
				local a = E.Audit and E.Audit[list] and E.Audit[list][id]
				return if a
					then string.format(
						" (2026-12-14: %d · the audit's: %d · PRICE_AUDIT %s)",
						a.Was,
						a.Now,
						tostring(E.PRICE_AUDIT)
					)
					else ""
			end
			-- (E.PRICES_EASY: each price beside the row's own old one is a fifth of 2026-12-16's.)
			table.insert(
				out,
				string.format(
					"PRICES_EASY %s (x %.2f of 2026-12-16's) · the revive fee %s · the orbital controller %s, a beacon %s",
					tostring(E.PRICES_EASY),
					E.EasyShare,
					Config.money(E.ReviveFee),
					Config.money(E.Orbit.Controller),
					Config.money(E.Orbit.Beacon)
				)
			)
			for _, gun in Config.Gear do
				row(gun.Id, gun.Was, tostring(gun.Price) .. audited("Guns", gun.Id))
			end
			for _, perk in Config.Perks do
				row(perk.Id, perk.Was, tostring(perk.Price) .. audited("Perks", perk.Id))
			end
			for _, g in Shared.Gear do
				row(g.id .. (if g.pack then " x" .. g.pack else ""), g.was, tostring(g.price) .. audited("Gear", g.id))
			end
			for _, u in Shared.Upgrades do
				row(u.id, u.was, u.prices)
			end
			for _, troll in Config.Shop do
				for _, pack in troll.Packs or {} do
					row(troll.Id .. " x" .. pack.Count, pack.Was, pack.Price)
				end
			end
			return table.concat(out, "\n")
		elseif what == "ammo" then
			local out = {}
			for _, gun in Config.Gear do
				local box = gun.Box
				table.insert(
					out,
					string.format(
						"%s mag %s%s reload %s · %s",
						gun.Id,
						tostring(gun.Mag or "-"),
						if gun.MagNew then " (new)" else "",
						tostring(gun.Reload or "-"),
						if typeof(box) == "table"
							then string.format(
								"%d a minute · box %d for $%d · carries %d · %s",
								box.Rate,
								box.Count,
								box.Price,
								gun.Cap,
								gun.AmmoAttr or Config.AmmoAttr
							)
							else "no box (Economy.AMMO off)"
					)
				)
			end
			return table.concat(out, "\n")
		elseif what == "power" then
			-- (A round's damage is the row's own word for it: Damage for a round or a ray, the fire
			-- guns' in Config.Flame, a bolt's or a glob's BoltDamage / GlobDamage. Blasts and what a
			-- shot breaks into are in the rows too and are not summed here: the report weighs them.)
			local out = {}
			for _, gun in Config.Gear do
				local hold = Config.holdGap(gun.Id)
				local gap = (if hold and hold < 60 then hold else Config.useGap(gun.Id))
					+ (if typeof(gun.Charge) == "number" then gun.Charge else 0)
				local burst = if gun.SpinUp then math.max(1, gun.Pellets or 1) else 1
				local round = if gun.Flame and not gun.Lob
					then Config.Flame.StreamDamage
					elseif gun.Lob then gun.GlobDamage or 0
					elseif gun.Bolt then gun.BoltDamage or 0
					else gun.Damage or 0
				local each = gun.Rays or gun.Bolts or 1 -- (a shot that leaves as several: the prism's rays, the caster's bolts)
				if gun.Tap then
					each = 1 -- (the Tesla gun's click is one bolt)
				end
				local firing = burst / math.max(gap, 0.01)
				local rate = if typeof(gun.Box) == "table" then gun.Box.Rate / 60 else firing
				table.insert(
					out,
					string.format(
						"%s price %d was %d | round %.2f x%d head %.2f car %s | gap %.3f x%d a tick | mag %s reload %s"
							.. " | reach %d | firing %.1f a s, %.1f dmg a s | with reloads %.1f a s, %.1f dmg a s"
							.. " | carries %s | box %s for %s | noise %d | slow %s | %s",
						gun.Id,
						gun.Price,
						gun.Was or gun.Price,
						round,
						each,
						gun.HeadDamage or 0,
						tostring(gun.CarDamage or gun.BoltCarDamage or gun.GlobCarDamage or gun.StreamCarDamage or "-"),
						gap,
						burst,
						tostring(gun.Mag or "-"),
						tostring(gun.Reload or "-"),
						gun.Range or 0,
						firing,
						firing * round * each,
						rate,
						rate * round * each,
						tostring(gun.Cap or gun.Belt or "-"),
						tostring(if typeof(gun.Box) == "table" then gun.Box.Count else "-"),
						tostring(if typeof(gun.Box) == "table" then gun.Box.Price else "-"),
						gun.Noise or 0,
						tostring(gun.Slow or "-"),
						tostring(gun.Arsenal or (if gun.Flame then "Fire" elseif gun.Bolt then "Bolt" else "Round"))
					)
				)
			end
			return table.concat(out, "\n")
		elseif what == "robux" then
			-- The Robux seam (server/Trolls, Config.CoinPacks), with no product made:
			--   econ robux              the switch, each pack and whether it's on sale, their pending order
			--   econ robux sale [off]   every pack on a stand-in sale at its Suggested price, so the
			--                           offer shows and can be clicked (no prompt: there's no product)
			--   econ robux <i> [id]     a receipt for pack i through the real handler (Trolls.
			--                           processReceipt), PurchaseId `id` (a new one each time if none):
			--                           its answer, the coins before and after. `gone` for the id: a
			--                           receipt for a player who isn't here
			--   econ robux fail [n]     the next n saves of a receipt fail, as a data store that's down
			-- A thing for Robux (Config.RobuxBuy, Config.RobuxProducts, Shared.Economy's RobuxPoints):
			--   econ robux prices             every thing the store sells: its cash price, its price in
			--                                 Robux and whether the rule or a number of its own set it;
			--                                 then how many things each price has, and any price with
			--                                 no row in Config.RobuxProducts
			--   econ robux buy <Kind> <Id> [boxes]   the store's Robux button, as the client's request
			--                                 "RobuxBuy" (only where the store sells: the truck's
			--                                 computer, or the lobby for a gun, a gun light, rounds). In
			--                                 Studio with no product: the stand-in purchase, receipt and all
			--   econ robux order <Kind> <Id> [boxes]  only the order a prompt writes into their record: a
			--                                 prompt opened and not answered yet (anywhere)
			--   econ robux pay <N> [id]       a receipt for the N Robux product through the real
			--                                 handler, PurchaseId `id` (a new one if none; `gone`: for
			--                                 a player who isn't here): its answer, what changed
			local T = Game.Trolls
			local sub = string.lower(words[2] or "")
			if sub == "prices" then
				local out, byPrice, missing = {}, {}, {}
				local function line(kind: string, id: string, level: number?, cash: number, label: string)
					local robux, ruled = E.robux(kind, id, level, cash)
					byPrice[robux] = (byPrice[robux] or 0) + 1
					if not Config.robuxProduct(robux) then
						missing[robux] = true
					end
					table.insert(
						out,
						string.format(
							"%s %s -> %d Robux%s",
							label,
							Config.money(cash),
							robux,
							if ruled then "" else " (its own number)"
						)
					)
				end
				for _, gun in Config.Gear do
					line("Gun", gun.Id, nil, gun.Price, "Gun " .. gun.Id)
				end
				for _, perk in Config.Perks do
					line("Perk", perk.Id, nil, perk.Price, "Perk " .. perk.Id)
				end
				for _, g in Shared.Gear do
					line("Gear", g.id, nil, g.price, "Gear " .. g.id .. (if g.pack then " x" .. g.pack else ""))
				end
				for _, u in Shared.Upgrades do
					for lv, price in u.prices do
						line("Upgrade", u.id, lv, price, string.format("Upgrade %s level %d", u.id, lv))
					end
				end
				for _, gun in Config.Gear do
					if typeof(gun.Box) == "table" then
						line("Ammo", gun.Id, nil, gun.Box.Price, string.format("Ammo %s x%d", gun.Id, gun.Box.Count))
						-- (Rounds in bulk: each bigger order, by the rule from the boxes' price together.)
						for _, step in if Config.bulkRounds() then E.Bulk else {} do
							if step.Mult > 1 then
								local n = gun.Box.Count * step.Mult
								local cash = gun.Box.Price * step.Mult
								local robux = E.robuxFor(cash)
								byPrice[robux] = (byPrice[robux] or 0) + 1
								table.insert(
									out,
									string.format(
										"Ammo %s x%d +%d free %s -> %d Robux",
										gun.Id,
										n,
										math.floor(n * step.Free),
										Config.money(cash),
										robux
									)
								)
							end
						end
					end
				end
				local sums, lost = {}, {}
				for _, row in Config.RobuxProducts do
					table.insert(sums, string.format("%d Robux: %d things", row.Robux, byPrice[row.Robux] or 0))
				end
				for robux in missing do
					table.insert(lost, tostring(robux))
				end
				table.insert(out, "BY PRICE " .. table.concat(sums, " · "))
				table.insert(
					out,
					if #lost > 0
						then "NO ROW IN Config.RobuxProducts FOR " .. table.concat(lost, ", ")
						else "every price has a row in Config.RobuxProducts"
				)
				return table.concat(out, "\n")
			elseif sub == "buy" then
				-- (`words[5]`: rounds in bulk, how many boxes. Only where the store sells, as the button.)
				return T.robuxBuy(player, words[3], words[4], nil, tonumber(words[5]))
			elseif sub == "order" then
				return T.debugOrder(player, words[3], words[4], tonumber(words[5]))
			elseif sub == "pay" then
				local robux = math.floor(tonumber(words[3]) or 0)
				if not Config.robuxProduct(robux) then
					return "econ robux pay <N> [id | gone]: N is a price in Config.RobuxProducts"
				end
				Upgrades.debugReceipts = (Upgrades.debugReceipts or 0) + 1
				local gone = words[4] == "gone"
				local id = if words[4] and not gone
					then words[4]
					else string.format("studio-%d-%d", os.time(), Upgrades.debugReceipts)
				local before = Game.Data.coins(player)
				local answer = T.processReceipt({
					PlayerId = if gone then -1 else player.UserId,
					ProductId = -(1000 + robux), -- (Studio: the row of that price, server/Trolls' thingProduct)
					PurchaseId = id,
					CurrencySpent = robux,
					PlaceIdWherePurchased = game.PlaceId,
				})
				return string.format(
					"receipt %s · the %d Robux product%s: %s · coins %d -> %d · in their record: %s",
					id,
					robux,
					if gone then " · for a player who isn't here" else "",
					answer.Name,
					before,
					Game.Data.coins(player),
					tostring(Game.Data.purchased(player, id))
				)
			elseif sub == "sale" then
				return T.debugSale(words[3] ~= "off") .. " | " .. T.debugRobux(player)
			elseif sub == "fail" then
				return "saves to fail: " .. tostring(Game.Data.debugFailCommits(tonumber(words[3]) or 1))
			elseif tonumber(sub) then
				local i = math.floor(tonumber(sub) :: number)
				local pack = Config.CoinPacks[i]
				if not pack then
					return "no such pack: 1 to " .. #Config.CoinPacks
				end
				Upgrades.debugReceipts = (Upgrades.debugReceipts or 0) + 1
				local gone = words[3] == "gone"
				local id = if words[3] and not gone
					then words[3]
					else string.format("studio-%d-%d", os.time(), Upgrades.debugReceipts)
				local before = Game.Data.coins(player)
				local answer = T.processReceipt({
					PlayerId = if gone then -1 else player.UserId,
					ProductId = -i, -- (Studio: the pack at that place, server/Trolls' coinPack)
					PurchaseId = id,
					CurrencySpent = pack.Suggested,
					PlaceIdWherePurchased = game.PlaceId,
				})
				return string.format(
					"receipt %s · pack %d (%s)%s: %s · coins %d -> %d · in their record: %s",
					id,
					i,
					Config.money(pack.Coins),
					if gone then " · for a player who isn't here" else "",
					answer.Name,
					before,
					Game.Data.coins(player),
					tostring(Game.Data.purchased(player, id))
				)
			end
			return T.debugRobux(player)
		elseif what == "rounds" then
			return roundsLine()
		elseif what == "restock" then
			Game.Gun.restock(player)
			return "restocked: " .. roundsLine()
		elseif what == "buy" then
			local fn = ORDERS[words[2] or ""]
			if not fn then
				return "econ buy <Upgrade|Gear|Gun|Perk|Ammo|Prank> <Id> [count]"
			end
			local before = Game.Data.coins(player)
			nextBuy[player] = nil
			local answer = fn(player, words[3], tonumber(words[4]))
			return string.format(
				"%s %s: %s · coins %d -> %d",
				words[2],
				tostring(words[3]),
				answer,
				before,
				Game.Data.coins(player)
			)
		elseif what ~= "" then
			return "econ [record | reload | new | load <json> | regular [off] | tester | hearts [n] | prices | ammo | power | rounds"
				.. " | restock | buy <Kind> <Id> [count] | robux [sale [off] | <pack> [id | gone] | fail [n]]"
				.. " | revive [fee | pay | forge | robux | order | prompt [off] | key | cash | click-robux] | out | down]"
		end
		local kit = {}
		for _, k in Shared.kitList(player) do
			table.insert(kit, k.id .. (if k.count then " x" .. k.count else ""))
		end
		return string.format(
			"TestUnlock %s · TestCoins %d · TestFresh %s · BareStart %s · PRICES %s · AMMO %s · JOB_REFILL %s"
				.. " · BULK_ROUNDS %s"
				.. " · HEARTS_FROM_ONE %s · LIVES_MODE_CAP %s · TestHealth %s · PRICE_AUDIT %s · LobbyPranks %s"
				.. " · TestNeverSaved %s · OwnerFreshStart %s · LobbyBare %s"
				.. " | %s | record: %s | SaveState: %s | coins %d | kit: %s"
				.. " | bat %s | guns: %s",
			tostring(Config.TestUnlock),
			Config.TestCoins or 0,
			tostring(Config.TestFresh),
			tostring(Config.BareStart),
			tostring(E.PRICES),
			tostring(E.AMMO),
			tostring(E.JOB_REFILL),
			tostring(E.BULK_ROUNDS),
			tostring(E.HEARTS_FROM_ONE),
			tostring(E.LIVES_MODE_CAP),
			tostring(Config.TestHealth),
			tostring(E.PRICE_AUDIT),
			tostring(Config.LobbyPranks),
			tostring(Config.TestNeverSaved),
			tostring(Config.OwnerFreshStart),
			tostring(Config.LobbyBare),
			if isTester(player) then "a tester" else "a regular player",
			Game.Data.status(player),
			tostring(player:GetAttribute("SaveState")),
			Game.Data.coins(player),
			if #kit > 0 then table.concat(kit, ", ") else "nothing",
			if Config.has(player, "Bat") then "yes" else "no",
			roundsLine()
		)
	end
	d.gear = function(player: Player, arg: any): string
		local what = string.lower(tostring(arg or ""))
		if what == "all" then
			for _, g in Shared.Gear do
				if g.kind == "consumable" then
					player:SetAttribute(Shared.countAttr(g.id), g.cap or g.pack or 1)
				else
					Shared.give(player, g.id)
					if g.kind == "tool" then
						player:SetAttribute(Shared.kitAttr(g.id), true)
					end
				end
			end
		elseif what == "reset" then
			for _, g in Shared.Gear do
				player:SetAttribute(Shared.toolAttr(g.id), nil)
				player:SetAttribute(Shared.countAttr(g.id), nil)
				player:SetAttribute(Shared.kitAttr(g.id), nil)
			end
		end
		local have = {}
		for _, g in Shared.Gear do
			if Shared.owns(player, g.id) then
				local n = Shared.count(player, g.id)
				local note = if g.kind == "consumable"
					then " ×" .. n
					elseif not Shared.brings(player, g.id) then " (at base)"
					else ""
				table.insert(have, g.id .. note)
			end
		end
		return string.format(
			"gear: %s · in the kit %d",
			if #have > 0 then table.concat(have, ", ") else "none",
			Shared.kitSlots(player)
		)
	end
end

return Upgrades
