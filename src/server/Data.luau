-- Coins + stats + troll charges + gear, saved with DataStoreService when available (publish the place and enable
-- "Studio Access to API Services" to persist in Studio; otherwise it just runs in memory).
-- Who is saved, and when (2026-12-16, the owner: "save whatever i buy ... i dont want my progress
-- overwritten"): a record is written only for a player whose record was read (`loaded`), on leaving,
-- every 150 s and at shutdown. Never written: a session with no data store, one whose read failed,
-- and a tester's with a testing switch on (Config.TestNeverSaved). Each player's attribute
-- "SaveState" says which ("saved", or "not saved: <why>"), and the Output window has the same in a
-- "[Data]" line; `night career econ` prints it in Studio.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local CareerPerks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: rounds a gun carries)

local Data = {}

local store: DataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore("GigglesLightsOut_v1")
end)

-- The career mode's upgrades (Shared.Nights.Career.Upgrades: Speed, Bag, Stamina, Lives, Armor):
-- a level each, in player attributes "Career<Id>" (Armor's is "CareerArmorLevel": upgradeAttr;
-- replicated: the base camp's board and the bag read them), saved with the coins. Its gear
-- (Shared.Nights.Career.Gear) goes in the same record: see Data.loadCareer.
local CAREER_UPGRADES: { string } = {}
for _, u in CareerShared.Upgrades do
	table.insert(CAREER_UPGRADES, u.id)
end

local function stat(player: Player, name: string): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild(name) :: IntValue?
end

-- Only a player whose saved data was actually read gets saved: if the read failed (DataStore
-- outage) or they left before it finished, saving the defaults would wipe their real coins.
local loaded: { [Player]: boolean } = {}
-- What each player's record last saved as, and saves in flight (leaving, teleporting and
-- shutting down can all ask at once; the same unchanged record isn't written twice).
local savedAs: { [Player]: string } = {}
local saving: { [Player]: boolean } = {}
-- A loan that must never reach the record (Career/Brawl: every weapon in the game, for a town
-- brawl). From Data.hold to Data.release a save writes the trolls, gear, rounds and career kit as
-- they stood at the hold, whatever the player's attributes say meanwhile.
local held: { [Player]: { [string]: any } } = {}
-- How each player's load went, in words (Data.status: `night career econ` in Studio).
local status: { [Player]: string } = {}
-- The record's Career.Rounds as it was read (see Data.loadCareer): written back as it is while
-- Shared.Economy's AMMO is off, so a record never loses the counts it holds.
local keptRounds: { [Player]: { [string]: any } } = {}
-- ...and its Career.Reserve (the truck's reserve of rounds, Shared.Economy's BULK_ROUNDS): the same
-- rule while that's off.
local keptReserve: { [Player]: { [string]: any } } = {}
-- Robux receipts paid out (2026-12-15; server/Trolls.processReceipt): the PurchaseId of every coin
-- pack this player has been given, in their record as `Purchases` = { [PurchaseId] = os.time() }.
-- The id and the cash go into the record by the same save, so a receipt Roblox sends again finds
-- its id there and pays nothing a second time. The newest PURCHASES_KEPT are kept: Roblox sends a
-- receipt again only till it's answered, a few days at the most. `purchaseRev` counts the changes
-- (Data.save's test of whether the record is different).
local PURCHASES_KEPT = 60
local purchases: { [Player]: { [string]: number } } = {}
local purchaseRev: { [Player]: number } = {}
local failCommits = 0 -- (Studio: Data.debugFailCommits)
-- Robux orders waiting for their receipt (2026-12-15, Config.RobuxBuy; server/Trolls.robuxBuy): the
-- thing a purchase prompt was opened for, in their record as `Orders` = { [the product's id, as a
-- string] = { Kind, Id, Level?, Count?, Mult?, Cash, Robux, At } } (Config.robuxOrder's, and when;
-- an order of another kind may keep other plain words: a load brings back every one). Written
-- as the prompt opens and taken out by the receipt that delivers it, so a receipt Roblox sends in a
-- later session still knows what was bought. One order a product: a new prompt for the same product
-- replaces it. `orderRev` counts the changes, as purchaseRev does.
local ORDERS_KEPT = 40
local orders: { [Player]: { [string]: { [string]: any } } } = {}
local orderRev: { [Player]: number } = {}

-- Gear that's really `player`'s: not what's lent for the night, nor what testUnlock put in their
-- hands (the save's test of what to write).
local function theirGear(player: Player, id: string): boolean
	return player:GetAttribute(Config.gearAttr(id)) == true
		and not player:GetAttribute("Lent_" .. id)
		and not player:GetAttribute("Test_" .. id)
end

-- Config.BareStart: a bat that isn't theirs, the record's own word for it (CareerLost_Bat) till
-- they buy one. With Shared.Nights.Career's BAT_START it's in their hands all the same, as
-- everyone's: marked as the game's (startAttr), so the record is still written as it would have
-- been and the switch off leaves every record what it was.
function Data.bareBat(player: Player)
	local start = CareerShared.starts("Bat")
	player:SetAttribute(CareerShared.startAttr("Bat"), if start then true else nil)
	player:SetAttribute(CareerShared.lostAttr("Bat"), if start then nil else true)
end

function Data.load(player: Player)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = Config.StartingCoins
	coins.Parent = ls
	local escapes = Instance.new("IntValue")
	escapes.Name = "Escapes"
	escapes.Parent = ls
	ls.Parent = player
	if player:GetAttribute("NightsBeaten") == nil then
		player:SetAttribute("NightsBeaten", 0) -- (Party may have merged a teleport's copy in already)
	end
	-- (Config.BareStart: nobody starts with the bat. Till a record says otherwise, below, it isn't
	-- theirs: a new player, a session with no data store, a read that failed.)
	if Config.BareStart then
		Data.bareBat(player)
	end
	-- (Shared.Nights.Career's SCOOTER_START: what everyone has from the first minute is on them
	-- before any record is read, and whatever becomes of the read. Data.loadCareer says the same
	-- again over a record.)
	for _, g in CareerShared.Gear do
		if CareerShared.starts(g.id) and not CareerShared.owns(player, g.id) then
			player:SetAttribute(CareerShared.startAttr(g.id), true)
			player:SetAttribute(CareerShared.toolAttr(g.id), true)
			if g.kind == "tool" then
				player:SetAttribute(CareerShared.kitAttr(g.id), true)
			end
		end
	end
	-- Playtesting: in Studio, and for the game's owner, never fewer than Config.TestCoins.
	local owner = game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
	local tester = RunService:IsStudio() or owner
	-- (Config.TestNeverSaved: a session a testing switch hands anything to is read and never
	-- written, so test money can't land in a real record.)
	local unsaved = Config.TestNeverSaved == true
		and tester
		and (Config.TestUnlock == true or (Config.TestCoins or 0) > 0)
	-- How it went, for the Output window and, where the session isn't saved, the screen
	-- (Config.SaveNotice: client Main reads the attribute).
	local function tell(why: string?)
		local saved = store ~= nil and loaded[player] == true
		player:SetAttribute("SaveState", if saved then "saved" else "not saved: " .. (why or "no data store"))
		print(string.format("[Data] %s: %s", player.Name, Data.status(player)))
	end
	local function topUp()
		if tester and (Config.TestCoins or 0) > coins.Value then
			coins.Value = Config.TestCoins
		end
	end
	-- (Every weapon, Config.TestUnlock: once, and only after whatever the save gave them, so what
	-- it marks as not really theirs is exactly that. Never in the way of the load if it fails.)
	local function unlock()
		if tester and Config.TestUnlock then
			local ok, err = pcall(Data.testUnlock, player)
			if not ok then
				warn("[Data] testUnlock:", err)
			end
		end
	end
	topUp()
	-- (Config.TestFresh: a Studio session with TestUnlock off is a brand-new player's, whatever the
	-- tester's own record holds. It isn't read, and never being `loaded`, nothing is saved over it.)
	local fresh = RunService:IsStudio() and Config.TestFresh == true and not Config.TestUnlock
	status[player] = if not store then "no data store" elseif fresh then "fresh (TestFresh)" else "reading"
	if not store or fresh then
		unlock()
		tell(
			if fresh
				then "a new player's test session (Config.TestFresh)"
				else "this place has no data store (a local file). Open the place from Roblox to keep progress"
		)
		return
	end
	local ok, saved = false, nil
	-- (A live server retries a hiccup; Studio without API access just fails fast, so spawning
	-- isn't held up.)
	for attempt = 1, if RunService:IsStudio() then 1 else 3 do
		ok, saved = pcall(function()
			return (store :: DataStore):GetAsync("u" .. player.UserId)
		end)
		if ok or player.Parent ~= Players then
			break
		end
		task.wait(attempt)
	end
	if player.Parent ~= Players then
		return
	end
	if not ok then
		warn("[Data] couldn't read", player.Name, saved, "(this session won't be saved over it)")
		status[player] = "the read failed"
		unlock()
		tell("your saved game couldn't be read, so this session won't be written over it")
		return
	end
	status[player] = if type(saved) == "table" then "a saved record" else "no record yet: a new player"
	-- (Config.OwnerFreshStart: the owner's record from the testing days, once. Copied aside first;
	-- if that copy can't be written the old record is in their hands for this session, which is
	-- then not saved, so the next join tries again. A record with SavedAt is never touched.)
	local kept: any = nil
	local copyFailed = false
	if type(saved) == "table" and saved.SavedAt == nil and owner and Config.OwnerFreshStart == true and not unsaved then
		local copied, err = pcall(function()
			(store :: DataStore):SetAsync("u" .. player.UserId .. "_before_fresh_start", saved)
		end)
		if player.Parent ~= Players then
			return
		end
		if copied then
			kept, saved = saved, nil
			status[player] = "the owner's fresh start: a new player (the old record is kept under its own key)"
		else
			copyFailed = true
			warn("[Data] the owner's fresh start: the old record couldn't be copied aside", err)
			status[player] = "a saved record (the owner's fresh start couldn't be made this time)"
		end
	end
	if kept then
		-- (Their settings and Robux receipts aren't progress: they come along.)
		Data.loadPurchases(player, kept.Purchases)
		Data.loadOrders(player, kept.Orders)
		if player:GetAttribute("Brightness") == nil then
			Data.setBrightness(player, kept.Brightness)
		end
		if player:GetAttribute("PoliceMusicOff") == nil then
			Data.setPoliceMusicOff(player, kept.PoliceMusicOff)
		end
	end
	if type(saved) == "table" then
		coins.Value = tonumber(saved.Coins) or Config.StartingCoins
		escapes.Value = tonumber(saved.Escapes) or 0
		Data.loadTrolls(player, saved.Trolls)
		Data.loadGear(player, saved.Gear, saved.Ammo)
		Data.mergeProgress(player, saved.NightsBeaten)
		-- (Config.BareStart: a record that exists keeps its bat, unless it says it was lost: one from
		-- before the store has no Career table at all, and always had the bat.)
		player:SetAttribute(CareerShared.lostAttr("Bat"), nil)
		player:SetAttribute(CareerShared.startAttr("Bat"), nil)
		Data.loadCareer(player, saved.Career)
		-- (The pocket again, now the perks' levels are read: Shared.CareerPerks' Ammo lets it hold
		-- more than loadGear's first count allowed. The same number for anyone without the perk.)
		Data.setAmmo(player, tonumber(saved.Ammo) or 0)
		Data.loadPurchases(player, saved.Purchases)
		Data.loadOrders(player, saved.Orders)
		if player:GetAttribute("Brightness") == nil then -- (unless they changed it while this loaded)
			Data.setBrightness(player, saved.Brightness)
		end
		if player:GetAttribute("PoliceMusicOff") == nil then -- (the same)
			Data.setPoliceMusicOff(player, saved.PoliceMusicOff)
		end
	end
	topUp()
	unlock()
	if unsaved then
		tell("a tester's session (Config.TestUnlock or TestCoins is on)")
	elseif copyFailed then
		tell("your fresh start couldn't be set up this time. Rejoin to try again")
	else
		loaded[player] = true
		tell()
	end
end

-- Returns whether the record is in the data store as it stands now: written by this call, or
-- unchanged since the last write. False where nothing's saved (no data store, a record that was
-- never read) or the write failed.
function Data.save(player: Player): boolean
	if not store or not loaded[player] then
		return false
	end
	while saving[player] do
		task.wait(0.1)
	end
	if not loaded[player] then
		return false -- (they left meanwhile, and that save already went)
	end
	local coins, escapes = stat(player, "Coins"), stat(player, "Escapes")
	if not coins or not escapes then
		return false
	end
	local rec = Data.record(player) -- (the trolls, gear, rounds and career kit: as held, on a loan)
	local trolls = rec.Trolls
	local payload = { Coins = coins.Value, Escapes = escapes.Value, Trolls = trolls }
	payload.NightsBeaten = Data.nightsBeaten(player)
	payload.Gear = rec.Gear
	payload.Ammo = rec.Ammo
	payload.Brightness = Data.brightness(player)
	payload.PoliceMusicOff = if Data.policeMusicOff(player) then true else nil -- (no key while it's on)
	payload.Career = rec.Career
	payload.Purchases = purchases[player] -- (nil with none: a record that never bought has no key)
	payload.Orders = orders[player] -- (nil with none waiting)
	-- (When it was written, 2026-12-16. Not part of what makes a record different, below. A record
	-- with this was written since the owner's fresh start: Data.load, Config.OwnerFreshStart.)
	payload.SavedAt = os.time()
	local key = string.format(
		"%d|%d|%d|%d|%d",
		payload.Coins,
		payload.Escapes,
		payload.NightsBeaten,
		payload.Ammo,
		payload.Brightness
	)
	for _, troll in Config.Shop do
		key ..= "|" .. tostring(trolls[troll.Id] or 0)
	end
	for _, gear in Config.Gear do
		key ..= "|" .. (if payload.Gear[gear.Id] then "1" else "0")
	end
	for _, perk in Config.Perks do
		key ..= "|" .. (if payload.Gear[perk.Id] then "1" else "0")
	end
	for _, id in CAREER_UPGRADES do
		key ..= "|" .. tostring(payload.Career[id] or 0)
	end
	for _, g in CareerShared.Gear do
		local kit = payload.Career.Kit[g.id]
		key ..= string.format(
			"|%s%d%s%s",
			if payload.Career.Tools[g.id] then "1" else "0",
			payload.Career.Counts[g.id] or 0,
			if kit == false then "0" else "1",
			if payload.Career.Lost[g.id] then "L" else ""
		)
	end
	for _, gun in CareerShared.Guns do
		key ..= if payload.Career.Kit[gun.id] == false then "|0" else "|1"
	end
	key ..= if payload.Career.Heli then "|H" else ""
	key ..= if payload.Career.Moped then "|M" else ""
	key ..= if payload.Career.Shiv then "|S" else ""
	for _, gun in Config.Gear do -- (the rounds left in each gun: Career.Rounds)
		local n = if type(payload.Career.Rounds) == "table" then payload.Career.Rounds[gun.Id] else nil
		key ..= "|" .. tostring(n or "")
	end
	if type(payload.Career.Reserve) == "table" then -- (the truck's reserve of each gun's rounds)
		for _, gun in Config.Gear do
			local n = payload.Career.Reserve[gun.Id]
			key ..= if n then string.format("|R%s:%s", gun.Id, tostring(n)) else ""
		end
	end
	key ..= "|P" .. tostring(purchaseRev[player] or 0) -- (the receipts paid out)
	key ..= "|O" .. tostring(orderRev[player] or 0) -- (the Robux orders waiting)
	key ..= if payload.PoliceMusicOff then "|Moff" else ""
	if savedAs[player] == key then
		return true
	end
	saving[player] = true
	-- (A live server retries a hiccup, a throttled queue; Studio without API access fails fast.)
	local ok, err = false, nil
	for attempt = 1, if RunService:IsStudio() then 1 else 3 do
		ok, err = pcall(function()
			(store :: DataStore):SetAsync("u" .. player.UserId, payload)
		end)
		if ok then
			break
		end
		task.wait(attempt * 1.5)
	end
	saving[player] = nil
	if ok then
		savedAs[player] = key
	else
		warn("[Data] save failed for", player.Name, err)
	end
	return ok
end

-- Robux receipts (server/Trolls.processReceipt) --------------------------------------------------

-- Still reading their record (a receipt Roblox sends again as they join waits for it).
function Data.reading(player: Player): boolean
	return status[player] == nil or status[player] == "reading"
end

-- Is what this player holds kept: saved to the data store; or, in Studio with no data store at
-- all, in memory, which is all a local file's session ever has. False for a record that couldn't
-- be read (a session that is never saved): nothing bought with Robux may land there.
function Data.keeps(player: Player): boolean
	if store then
		return loaded[player] == true
	end
	return RunService:IsStudio() and status[player] ~= nil
end

function Data.purchased(player: Player, purchaseId: string): boolean
	local list = purchases[player]
	return list ~= nil and list[purchaseId] ~= nil
end

-- `purchaseId` has been paid out to them (in memory: Data.commit writes it).
function Data.markPurchase(player: Player, purchaseId: string)
	local list = purchases[player]
	if not list then
		list = {}
		purchases[player] = list
	end
	list[purchaseId] = os.time()
	local ids = {}
	for id in list do
		table.insert(ids, id)
	end
	if #ids > PURCHASES_KEPT then
		table.sort(ids, function(a, b)
			return list[a] > list[b]
		end)
		for i = PURCHASES_KEPT + 1, #ids do
			list[ids[i]] = nil
		end
	end
	purchaseRev[player] = (purchaseRev[player] or 0) + 1
end

-- The record's Purchases as it was read: { [PurchaseId] = when }.
function Data.loadPurchases(player: Player, saved: any)
	local list = nil
	if type(saved) == "table" then
		for id, at in saved do
			if type(id) == "string" then
				list = list or {}
				list[id] = tonumber(at) or 0
			end
		end
	end
	purchases[player] = list
	purchaseRev[player] = nil
end

-- Robux orders (see `orders`, above). The order waiting under `key` (a product's id), or nil.
function Data.order(player: Player, key: string): { [string]: any }?
	local list = orders[player]
	return if list then list[key] else nil
end

-- Put `order` under `key` (nil: take it out). In memory: the next save writes it.
function Data.setOrder(player: Player, key: string, order: { [string]: any }?)
	local list = orders[player]
	if not list then
		if not order then
			return
		end
		list = {}
		orders[player] = list
	end
	if list[key] == nil and order == nil then
		return
	end
	list[key] = order
	local keys = {}
	for k in list do
		table.insert(keys, k)
	end
	if #keys > ORDERS_KEPT then
		table.sort(keys, function(a, b)
			return (tonumber(list[a].At) or 0) > (tonumber(list[b].At) or 0)
		end)
		for i = ORDERS_KEPT + 1, #keys do
			list[keys[i]] = nil
		end
	end
	if next(list) == nil then
		orders[player] = nil
	end
	orderRev[player] = (orderRev[player] or 0) + 1
end

-- The record's Orders as it was read. An entry that isn't an order (no kind, no id, no cash
-- price) is dropped: the receipt then pays cash, as for any purchase with no order on record.
function Data.loadOrders(player: Player, saved: any)
	local list = nil
	if type(saved) == "table" then
		for key, o in saved do
			if
				type(key) == "string"
				and type(o) == "table"
				and type(o.Kind) == "string"
				and type(o.Cash) == "number"
			then
				-- (Every plain word of it, as it was written: Kind and Cash are what any order has;
				-- the rest is its kind's own. Id, Level, Count, Mult today; whatever a later kind
				-- of order needs comes back too.)
				local order: { [string]: any } = {}
				for k, v in o do
					local t = type(v)
					if type(k) == "string" and (t == "string" or t == "number" or t == "boolean") then
						order[k] = v
					end
				end
				order.At = tonumber(o.At) or 0
				list = list or {}
				list[key] = order
			end
		end
	end
	orders[player] = list
	orderRev[player] = nil
end

-- Write the record now and say whether it's kept (Data.keeps' sense): a receipt is answered
-- "granted" only on true. Studio with no data store: true, the session's memory being the record.
function Data.commit(player: Player): boolean
	if failCommits > 0 then
		failCommits -= 1
		return false
	end
	if store then
		return loaded[player] == true and Data.save(player)
	end
	return Data.keeps(player)
end

-- Studio (`night career econ "robux fail [n]"`): the next n commits fail, as a data store that's
-- down would. Returns how many are still to fail.
function Data.debugFailCommits(n: number?): number
	if RunService:IsStudio() and n then
		failCommits = math.max(0, math.floor(n))
	end
	return failCommits
end

-- Studio: how `player`'s load went and whether this session is saved ("no data store · not saved").
function Data.status(player: Player): string
	return string.format(
		"%s · %s",
		status[player] or "not loaded yet",
		if store and loaded[player] then "saved to the data store" else "not saved"
	)
end

-- Studio (`night career econ tester`): this session becomes a tester's, as Config.TestUnlock made
-- every Studio session till 2026-12-16: every weapon and all of Career's gear in hand, endless
-- rounds, and never fewer than Config.TestCoinsHook. The attribute TestTester is what Career's
-- Upgrades reads for the tester's health bar. Returns false, and does nothing, where the session
-- is saved to the data store: none of this may reach a real record.
function Data.debugTester(player: Player): boolean
	if store and loaded[player] then
		return false
	end
	player:SetAttribute("TestRegular", nil)
	player:SetAttribute("TestTester", true)
	Data.testUnlock(player)
	local coins = stat(player, "Coins")
	if coins and coins.Value < (Config.TestCoinsHook or 0) then
		coins.Value = Config.TestCoinsHook
	end
	return true
end

-- What a save writes of `player`'s kit right now: { Trolls, Gear, Ammo, Career }.
function Data.record(player: Player): { [string]: any }
	return held[player]
		or {
			Trolls = Data.trollsPayload(player),
			Gear = Data.gearPayload(player),
			Ammo = Data.ammo(player),
			Career = Data.careerPayload(player),
		}
end

-- Before a loan: the record keeps what's theirs now (twice is once). After it, with their own
-- kit back in their attributes: Data.release.
function Data.hold(player: Player)
	if not held[player] then
		held[player] = Data.record(player)
	end
end

function Data.release(player: Player)
	held[player] = nil
end

-- On a loan right now (Data.hold): a save writes the kit as it stood before it, so nothing given
-- meanwhile is on the record till it ends. (server/Trolls: no Robux order is delivered into one.)
function Data.held(player: Player): boolean
	return held[player] ~= nil
end

function Data.coins(player: Player): number
	local c = stat(player, "Coins")
	return if c then c.Value else 0
end

function Data.addCoins(player: Player, amount: number)
	local c = stat(player, "Coins")
	if c then
		c.Value += math.floor(amount + 0.5)
	end
end

function Data.spend(player: Player, amount: number): boolean
	local c = stat(player, "Coins")
	if c and c.Value >= amount then
		c.Value -= amount
		return true
	end
	return false
end

function Data.addEscape(player: Player)
	local e = stat(player, "Escapes")
	if e then
		e.Value += 1
	end
end

-- Troll charges (the troll shop's consumables, see Config.Shop) ---------------------------------
-- They live in "Troll_<Id>" player attributes (replicated, so the hotbar and shop can show them;
-- nil when none) and are saved with the coins. Only the server writes them, through these.

function Data.trollCharges(player: Player, id: string): number
	local v = player:GetAttribute(Config.trollAttr(id))
	return if typeof(v) == "number" then v else 0
end

function Data.setTrollCharges(player: Player, id: string, n: number)
	n = math.clamp(math.floor(n), 0, Config.TrollMaxCharges)
	player:SetAttribute(Config.trollAttr(id), if n > 0 then n else nil)
end

function Data.addTrollCharges(player: Player, id: string, n: number)
	Data.setTrollCharges(player, id, Data.trollCharges(player, id) + n)
end

function Data.useTrollCharge(player: Player, id: string): boolean
	local have = Data.trollCharges(player, id)
	if have <= 0 then
		return false
	end
	Data.setTrollCharges(player, id, have - 1)
	return true
end

-- Charges of a troll that isn't in Config.Shop any more (the horror game's Bigfoot, which went
-- with it on 2026-12-13): nothing here can use them, and each save writes them back as they were
-- read, so nobody's record loses what it held.
local keptTrolls: { [Player]: { [string]: number } } = {}

function Data.loadTrolls(player: Player, saved: any)
	if type(saved) ~= "table" then
		return
	end
	local sold: { [string]: boolean } = {}
	for _, troll in Config.Shop do
		sold[troll.Id] = true
		local n = tonumber(saved[troll.Id])
		if n then
			Data.setTrollCharges(player, troll.Id, n)
		end
	end
	local kept: { [string]: number } = {}
	for id, n in saved do
		if type(id) == "string" and not sold[id] and type(n) == "number" and n > 0 then
			kept[id] = n
		end
	end
	keptTrolls[player] = if next(kept) ~= nil then kept else nil
end

function Data.trollsPayload(player: Player): { [string]: number }
	local out: { [string]: number } = table.clone(keptTrolls[player] or {})
	for _, troll in Config.Shop do
		local n = Data.trollCharges(player, troll.Id)
		if n > 0 then
			out[troll.Id] = n
		end
	end
	return out
end

-- Gear (bought once in the shop, kept for good: Config.Gear, and the Config.Perks) ---------------
-- "Gear_<Id>" = true while owned, and the rounds both guns share in Config.AmmoAttr (nil when
-- none). Replicated (the hotbar and the shop show them) and saved with the coins. Rounds are
-- kept even without a gun: a box found before buying one still counts.

function Data.ownsGear(player: Player, id: string): boolean
	return player:GetAttribute(Config.gearAttr(id)) == true
end

function Data.giveGear(player: Player, id: string, owned: boolean?)
	player:SetAttribute(Config.gearAttr(id), if owned == false then nil else true)
	player:SetAttribute("Lent_" .. id, nil)
	player:SetAttribute("Test_" .. id, nil) -- (really theirs now, or really gone: testUnlock's mark is off)
end

-- Playtesting (Config.TestUnlock; Data.load calls it for anyone in Studio and for the game's
-- owner): every weapon in hand from the start. Each gun and perk, the pocket (which never empties:
-- attr TestAmmo) and the belts full,
-- and all of Career's gear: every tool (brought), every pack full. A gun, perk or tool they
-- hadn't bought is marked "Test_<Id>" (Career's: "Test_Career_<Id>") and left out of the save
-- (gearPayload, careerPayload), so it's theirs for the session only; rounds and packs are simply
-- full (and saved as what's left of them, as the test coins are).
function Data.testUnlock(player: Player)
	for _, list in { Config.Gear, Config.Perks } do
		for _, gear in list do
			if not Data.ownsGear(player, gear.Id) then
				player:SetAttribute(Config.gearAttr(gear.Id), true)
				player:SetAttribute("Test_" .. gear.Id, true)
			end
			if gear.AmmoAttr and gear.Belt then
				player:SetAttribute(gear.AmmoAttr, gear.Belt)
			end
		end
	end
	Data.setAmmo(player, Config.MaxAmmo)
	player:SetAttribute("TestAmmo", true) -- (the pistol never runs out: Config.endless)
	for _, g in CareerShared.Gear do
		if g.kind == "consumable" then
			player:SetAttribute(CareerShared.countAttr(g.id), g.cap or g.pack or 1)
		else
			if not CareerShared.owns(player, g.id) then
				CareerShared.give(player, g.id)
				player:SetAttribute("Test_Career_" .. g.id, true)
			end
			if g.kind == "tool" then
				player:SetAttribute(CareerShared.kitAttr(g.id), true)
			end
		end
	end
	-- (Career perks a tester starts with, Config.TestCareerPerks: marked like the gear, so the
	-- save keeps only what they bought.)
	for id, level in Config.TestCareerPerks or {} do
		if Data.careerLevel(player, id) < level then
			Data.setCareerLevel(player, id, level)
			player:SetAttribute("Test_Career_" .. id, true)
		end
	end
end

-- Gear found out there (a night's own find): in your hands like owned gear, but only for the night.
-- "Lent_<Id>" keeps it out of the save, and Data.returnLent (Items.clearInventory) takes it back.
function Data.lendGear(player: Player, id: string)
	if not Data.ownsGear(player, id) then
		player:SetAttribute(Config.gearAttr(id), true)
		player:SetAttribute("Lent_" .. id, true)
	end
end

function Data.returnLent(player: Player)
	for _, gear in Config.Gear do
		if player:GetAttribute("Lent_" .. gear.Id) then
			player:SetAttribute("Lent_" .. gear.Id, nil)
			player:SetAttribute(Config.gearAttr(gear.Id), nil)
		end
	end
end

function Data.ammo(player: Player): number
	local v = player:GetAttribute(Config.AmmoAttr)
	return if typeof(v) == "number" then v else 0
end

function Data.setAmmo(player: Player, n: number)
	-- (The pocket holds Config.MaxAmmo, and more with Shared.CareerPerks' Ammo, "Deep pockets":
	-- Config.carries, the one formula.)
	n = math.clamp(math.floor(n), 0, Config.carries(player, Config.Guns.Pistol) or Config.MaxAmmo)
	player:SetAttribute(Config.AmmoAttr, if n > 0 then n else nil)
end

-- Returns how many actually went in (the pockets hold Config.MaxAmmo).
function Data.addAmmo(player: Player, n: number): number
	local before = Data.ammo(player)
	Data.setAmmo(player, before + n)
	return Data.ammo(player) - before
end

-- The saved record is the truth: anything bought before it finished loading is undone with the
-- coins it cost.
function Data.loadGear(player: Player, saved: any, ammo: any)
	local owned = if type(saved) == "table" then saved else {}
	for _, gear in Config.Gear do
		-- (A save from the old one-gun shop says "Gun": that was the pistol's slot.)
		Data.giveGear(player, gear.Id, owned[gear.Id] == true or (gear.Id == "Pistol" and owned.Gun == true))
	end
	-- (2026-12-13: the napalm launcher is its own item now. A save from before the split has no
	-- word on it, and whoever owned "Flamethrower" then had paid for the napalm it was: they keep
	-- both. gearPayload writes false for it from here on, so buying the flamethrower later doesn't
	-- bring the launcher with it.)
	if owned.NapalmLauncher == nil and owned.Flamethrower == true then
		Data.giveGear(player, "NapalmLauncher", true)
	end
	for _, perk in Config.Perks do -- (the perks keep to the same record: Config.Perks)
		Data.giveGear(player, perk.Id, owned[perk.Id] == true)
	end
	Data.setAmmo(player, tonumber(ammo) or 0)
end

function Data.gearPayload(player: Player): { [string]: boolean }
	local out = {}
	-- (Not what's only lent for the night, nor what testUnlock put in their hands.)
	local function theirs(id: string): boolean
		return theirGear(player, id)
	end
	for _, gear in Config.Gear do
		if theirs(gear.Id) then
			out[gear.Id] = true
		end
	end
	out.NapalmLauncher = out.NapalmLauncher == true -- (false, not nil: loadGear's old-save rule)
	for _, perk in Config.Perks do
		if theirs(perk.Id) then
			out[perk.Id] = true
		end
	end
	return out
end

-- Brightness (a player setting: client/Brightness) ------------------------------------------------
-- 0 = the intended look, up to BRIGHTNESS_MAX for anyone who finds the nights too dark. Player
-- attribute "Brightness" (replicated: the client applies it once their data's read), saved with
-- the coins; the client asks for a change with Request "Brightness".

local BRIGHTNESS_MAX = 4 -- (client/Brightness has the same levels)

function Data.brightness(player: Player): number
	local v = player:GetAttribute("Brightness")
	return if typeof(v) == "number" then v else 0
end

function Data.setBrightness(player: Player, level: any)
	local n = math.floor(tonumber(level) or 0)
	if n ~= n then
		n = 0 -- (NaN)
	end
	player:SetAttribute("Brightness", math.clamp(n, 0, BRIGHTNESS_MAX))
end

-- The police music's switch (a player setting: client Career/Heat) -------------------------------
-- 2026-12-15, the owner: "have an option to turn off the police music". Player attribute
-- "PoliceMusicOff" (replicated: true is off, false is on, nil is not read yet), saved with the
-- coins as the record's PoliceMusicOff (true, or no key at all while the music's on); the client
-- asks for a change with Request "PoliceMusic" (true: on, false: off).

function Data.policeMusicOff(player: Player): boolean
	return player:GetAttribute("PoliceMusicOff") == true
end

function Data.setPoliceMusicOff(player: Player, off: any)
	player:SetAttribute("PoliceMusicOff", off == true)
end

-- Career upgrades ---------------------------------------------------------------------------------

function Data.careerLevel(player: Player, id: string): number
	local v = player:GetAttribute(CareerShared.upgradeAttr(id))
	return if typeof(v) == "number" then v else 0
end

function Data.setCareerLevel(player: Player, id: string, n: number)
	if not table.find(CAREER_UPGRADES, id) then
		return
	end
	n = math.clamp(math.floor(n), 0, 20)
	player:SetAttribute(CareerShared.upgradeAttr(id), if n > 0 then n else nil)
end

-- The record: { Speed = 2, Bag = 1, ... (levels), Tools = { Lockpick = true, Axe = true },
-- Counts = { Grenade = 3, ZipTie = 10 }, Kit = { Axe = false, Bat = false, Pistol = false },
-- Lost = { Flashlight = true } } (tools owned, consumables' counts, what's left at base, the
-- flashlight / bat lost on a job). A record from before the gear has only the levels: no gear.
-- `Heli = true` (2026-12-14): they've flown the police station's helicopter off its roof, so it's
-- a starter vehicle of theirs (Career/Chopper; the attribute Shared.Chopper.Attr). Only ever
-- written as true: a record without it is one that hasn't.
-- `Moped = true` (2026-12-15): they've ridden a town's moped off, so one's theirs by the crew's car
-- (Career/Moped; the attribute "CareerMoped", Shared.Moped.Attr). The same rule: only ever true.
-- Kept with Shared's MOPEDS switch off too, so a record that has it never loses it.
-- `Shiv = true` (2026-12-18): they've killed a prisoner in the town's prison and taken his shiv,
-- so it's theirs in every heist from then on (Career/Jail; the attribute Shared.Prison.ShivAttr).
-- The same rule: only ever true, and kept with Shared.Prison.SHIV off.
-- (What's dropped tonight, CareerOut_<Id>, is never saved: a save mid-job still has it yours.)
function Data.loadCareer(player: Player, saved: any)
	if type(saved) ~= "table" then
		return
	end
	for _, id in CAREER_UPGRADES do
		local n = tonumber(saved[id])
		if n then
			Data.setCareerLevel(player, id, n)
		end
	end
	local tools = if type(saved.Tools) == "table" then saved.Tools else {}
	local counts = if type(saved.Counts) == "table" then saved.Counts else {}
	local kit = if type(saved.Kit) == "table" then saved.Kit else {}
	local lost = if type(saved.Lost) == "table" then saved.Lost else {}
	for _, g in CareerShared.Gear do
		if g.kind == "consumable" then
			local n = math.clamp(math.floor(tonumber(counts[g.id]) or 0), 0, g.cap or 99)
			player:SetAttribute(CareerShared.countAttr(g.id), if n > 0 then n else nil)
		elseif g.kind == "basic" then
			-- (the flashlight, the bat: yours unless lost on a job, brought unless left at base)
			player:SetAttribute("Test_Career_" .. g.id, nil) -- (the save's word, not testUnlock's)
			-- (Shared's BAT_START: a bat everyone has. One the record calls not theirs is on them
			-- all the same, marked as the game's: careerPayload writes the record's word back.)
			local gone = lost[g.id] == true
			local start = gone and CareerShared.starts(g.id)
			player:SetAttribute(CareerShared.startAttr(g.id), if start then true else nil)
			player:SetAttribute(CareerShared.lostAttr(g.id), if gone and not start then true else nil)
			player:SetAttribute(CareerShared.kitAttr(g.id), if kit[g.id] == false then false else nil)
		else
			local owned = tools[g.id] == true
			-- (Shared's SCOOTER_START: gear everyone has. On them whatever the record says, marked
			-- as the game's when the record didn't buy it: careerPayload never writes that down as
			-- bought. Its "Bring tonight" box is the record's either way.)
			local start = not owned and CareerShared.starts(g.id)
			local has = owned or start
			player:SetAttribute("Test_Career_" .. g.id, nil) -- (the save's word, not testUnlock's)
			player:SetAttribute(CareerShared.startAttr(g.id), if start then true else nil)
			player:SetAttribute(CareerShared.toolAttr(g.id), if has then true else nil)
			if g.kind == "tool" then
				player:SetAttribute(CareerShared.kitAttr(g.id), if has then kit[g.id] ~= false else nil)
			end
		end
	end
	for _, gun in CareerShared.Guns do -- (a gun's own "Bring tonight": the gun itself is Data's Gear)
		player:SetAttribute(CareerShared.kitAttr(gun.id), if kit[gun.id] == false then false else nil)
	end
	if saved.Heli == true then -- (never taken back by a load: flown off while this was read, it's kept)
		player:SetAttribute(CareerShared.Chopper.Attr, true)
	end
	if saved.Moped == true then
		player:SetAttribute("CareerMoped", true)
	end
	if saved.Shiv == true then -- (the prison's shiv: never taken back by a load)
		player:SetAttribute(CareerShared.Prison.ShivAttr, true)
	end
	-- `Rounds = { Rifle = 90, TeslaGun = 36 }` (2026-12-14, Shared.Economy's AMMO: rounds are bought,
	-- so what's left in each gun is kept): the rounds in each gun of theirs that counts its own (a
	-- Config.Guns row's AmmoAttr; the pistol's are the pocket's, the record's Ammo). A gun the table
	-- has no word on, and every gun of a record from before it, starts full (server/Gun fills a
	-- count that's nil). (Data.loadGear has run: the guns are in their hands.)
	local rounds = if type(saved.Rounds) == "table" then saved.Rounds else nil
	keptRounds[player] = rounds
	if rounds and Config.Economy.AMMO then
		for _, gun in Config.Gear do
			local n = tonumber(rounds[gun.Id])
			if gun.AmmoAttr and n and Data.ownsGear(player, gun.Id) then
				-- (Shared.CareerPerks' Ammo: what it carries in these hands. The levels are read above.)
				player:SetAttribute(
					gun.AmmoAttr,
					math.clamp(math.floor(n), 0, CareerPerks.rounds(player, gun.Belt or gun.Cap or 0))
				)
			end
		end
	end
	-- `Reserve = { Pistol = 840, Rifle = 3000 }` (2026-12-15, Shared.Economy's BULK_ROUNDS: rounds
	-- are bought in bulk): the rounds of each gun waiting with the truck, over what the gun carries
	-- (the attribute Config.reserveAttr; server/Gun fills the gun from it). The pistol's too, and a
	-- gun's that was lost on a job: they wait for the next one. No word on a gun: none waiting.
	local reserve = if type(saved.Reserve) == "table" then saved.Reserve else nil
	keptReserve[player] = reserve
	if Config.bulkRounds() then
		for _, gun in Config.Gear do
			local n = if reserve then tonumber(reserve[gun.Id]) else nil
			n = if n then math.clamp(math.floor(n), 0, Config.reserveMax(gun)) else 0
			player:SetAttribute(Config.reserveAttr(gun), if n > 0 then n else nil)
		end
	end
end

function Data.careerPayload(player: Player): { [string]: any }
	local out: { [string]: any } = { Tools = {}, Counts = {}, Kit = {}, Lost = {} }
	for _, id in CAREER_UPGRADES do
		local n = Data.careerLevel(player, id)
		if n > 0 and not player:GetAttribute("Test_Career_" .. id) then -- (not testUnlock's)
			out[id] = n
		end
	end
	for _, g in CareerShared.Gear do
		if g.kind == "consumable" then
			local n = CareerShared.count(player, g.id)
			if n > 0 then
				out.Counts[g.id] = n
			end
		elseif g.kind == "basic" then
			-- (Lost on a job; or lost and only back in their hands by testUnlock.)
			if
				player:GetAttribute(CareerShared.lostAttr(g.id)) == true
				or player:GetAttribute("Test_Career_" .. g.id)
				or player:GetAttribute(CareerShared.startAttr(g.id)) == true -- (BAT_START: the record's word kept)
			then
				out.Lost[g.id] = true
			end
			if player:GetAttribute(CareerShared.kitAttr(g.id)) == false then
				out.Kit[g.id] = false
			end
		elseif CareerShared.owns(player, g.id) and not player:GetAttribute("Test_Career_" .. g.id) then
			-- (Shared's SCOOTER_START: one that's on them as everyone's, never bought, isn't written
			-- down as bought. Its box left unticked is.)
			if player:GetAttribute(CareerShared.startAttr(g.id)) ~= true then
				out.Tools[g.id] = true
			end
			if g.kind == "tool" and player:GetAttribute(CareerShared.kitAttr(g.id)) == false then
				out.Kit[g.id] = false
			end
		end
	end
	for _, gun in CareerShared.Guns do
		if player:GetAttribute(CareerShared.kitAttr(gun.id)) == false then
			out.Kit[gun.id] = false
		end
	end
	if player:GetAttribute(CareerShared.Chopper.Attr) == true then
		out.Heli = true
	end
	if player:GetAttribute("CareerMoped") == true then
		out.Moped = true
	end
	if player:GetAttribute(CareerShared.Prison.ShivAttr) == true then
		out.Shiv = true
	end
	-- (The rounds left in each gun that's really theirs: see Data.loadCareer. With the AMMO switch
	-- off nothing counts them, and what the record held is written back untouched.)
	if Config.Economy.AMMO then
		local rounds: { [string]: number } = {}
		for _, gun in Config.Gear do
			local n = if gun.AmmoAttr then player:GetAttribute(gun.AmmoAttr) else nil
			if typeof(n) == "number" and theirGear(player, gun.Id) then
				rounds[gun.Id] = math.floor(n)
			end
		end
		out.Rounds = rounds
	else
		out.Rounds = keptRounds[player]
	end
	-- (The truck's reserve: see Data.loadCareer. Written only when there is one: a record that
	-- never bought in bulk has no key. With the switch off, what the record held, untouched.)
	if Config.bulkRounds() then
		local reserve: { [string]: number }? = nil
		for _, gun in Config.Gear do
			local n = Config.reserve(player, gun)
			if n > 0 then
				reserve = reserve or {}
				reserve[gun.Id] = n
			end
		end
		out.Reserve = reserve
	else
		out.Reserve = keptReserve[player]
	end
	return out
end

-- Studio (`night career econ record`): everything a save would write for `player` now, the coins
-- too. Reads the data store not at all.
function Data.debugRecord(player: Player): { [string]: any }
	local rec = Data.record(player)
	local escapes = stat(player, "Escapes")
	return {
		Coins = Data.coins(player),
		Escapes = if escapes then escapes.Value else 0,
		Trolls = rec.Trolls,
		NightsBeaten = Data.nightsBeaten(player),
		Gear = rec.Gear,
		Ammo = rec.Ammo,
		Brightness = Data.brightness(player),
		PoliceMusicOff = if Data.policeMusicOff(player) then true else nil,
		Career = rec.Career,
		Purchases = purchases[player],
		Orders = orders[player],
	}
end

-- Studio (`night career econ reload | new`): `player` as the next session would find them. Every
-- attribute a load writes is blanked as on a fresh join, then `saved` (a record: Data.debugRecord's,
-- through JSON as the data store would hand it back) is loaded by Data.load's own steps; nil is a
-- player with no record: Config.StartingCoins and a new player's kit. No testUnlock, no test
-- coins: the game as it starts normally. Never touches the data store (a local file has none to
-- try this on for real). Returns false, and does nothing, where the session is saved to one.
function Data.debugReload(player: Player, saved: any): boolean
	-- (Never in a session that's saved: what this blanks would be written over the real record
	-- when they leave. A Studio session opened on the published place has one.)
	if store and loaded[player] then
		return false
	end
	for _, troll in Config.Shop do
		Data.setTrollCharges(player, troll.Id, 0)
	end
	for _, id in CAREER_UPGRADES do
		Data.setCareerLevel(player, id, 0)
		player:SetAttribute("Test_Career_" .. id, nil)
	end
	for _, list in { Config.Gear, Config.Perks } do
		for _, gear in list do
			Data.giveGear(player, gear.Id, false)
			if gear.AmmoAttr then
				player:SetAttribute(gear.AmmoAttr, nil)
			end
			if gear.Mag then
				player:SetAttribute(Config.magAttr(gear), nil)
			end
			if gear.Box then
				player:SetAttribute(Config.reserveAttr(gear), nil)
			end
		end
	end
	Data.setAmmo(player, 0)
	player:SetAttribute("TestAmmo", nil)
	-- (...and no tester's hearts: Career/Upgrades.lives deals them a regular player's from here on.)
	player:SetAttribute("TestRegular", true)
	player:SetAttribute("TestTester", nil) -- (Data.debugTester's)
	player:SetAttribute(CareerShared.Chopper.Attr, nil)
	player:SetAttribute("CareerMoped", nil)
	player:SetAttribute(CareerShared.Prison.ShivAttr, nil)
	keptTrolls[player] = nil
	Data.loadPurchases(player, if type(saved) == "table" then saved.Purchases else nil)
	Data.loadOrders(player, if type(saved) == "table" then saved.Orders else nil)
	Data.loadCareer(player, {}) -- (no tool, no pack, nothing lost, every box ticked)
	if Config.BareStart then
		Data.bareBat(player)
	end
	local coins = stat(player, "Coins")
	if type(saved) == "table" then
		if coins then
			coins.Value = tonumber(saved.Coins) or Config.StartingCoins
		end
		Data.loadTrolls(player, saved.Trolls)
		Data.loadGear(player, saved.Gear, saved.Ammo)
		player:SetAttribute(CareerShared.lostAttr("Bat"), nil)
		player:SetAttribute(CareerShared.startAttr("Bat"), nil)
		Data.loadCareer(player, saved.Career)
		Data.setAmmo(player, tonumber(saved.Ammo) or 0) -- (the pocket again, with the perks read: Data.load)
	elseif coins then
		coins.Value = Config.StartingCoins
	end
	return true
end

-- Night progress (lobby tents) -------------------------------------------------------------------
-- "NightsBeaten" (player attribute, replicated, saved) = how far down Config.Nights this player
-- has escaped: Night N+1 opens once someone in the tent has beaten Night N. A count, not a set:
-- beating a later night with friends opens everything before it too.
-- With one night in Config.Nights nothing is gated on it, but it is still loaded and saved: a
-- record from before 2026-12-13 counted the horror game's Night 1 and Career (0 to 2), and loading
-- it must not lower what it holds. So the ceiling is that old 2, or #Config.Nights once it's more.
local MAX_NIGHTS_BEATEN = math.max(#Config.Nights, 2)

function Data.nightsBeaten(player: Player): number
	local v = player:GetAttribute("NightsBeaten")
	return if typeof(v) == "number" then v else 0
end

-- Studio testing: every night is open in the tents and the end-of-night "Next" vote, whatever
-- anyone has beaten. Set workspace attribute LockNights = true to try the real progression.
-- Nothing is saved by it (live servers always go by real progress).
function Data.allNightsOpen(): boolean
	return RunService:IsStudio() and workspace:GetAttribute("LockNights") ~= true
end

-- Raise (never lower) a player's progress to `n` nights.
function Data.mergeProgress(player: Player, n: any)
	local v = math.clamp(math.floor(tonumber(n) or 0), 0, MAX_NIGHTS_BEATEN)
	if v > Data.nightsBeaten(player) then
		player:SetAttribute("NightsBeaten", v)
	end
end

-- They escaped `night`: it counts as beaten.
function Data.markBeaten(player: Player, night: string)
	local i = table.find(Config.Nights, night)
	if i then
		Data.mergeProgress(player, i)
	end
end

function Data.init()
	Players.PlayerRemoving:Connect(function(p)
		Data.save(p)
		loaded[p] = nil
		savedAs[p] = nil
		keptTrolls[p] = nil
		held[p] = nil
		status[p] = nil
		keptRounds[p] = nil
		keptReserve[p] = nil
		purchases[p] = nil
		purchaseRev[p] = nil
		orders[p] = nil
		orderRev[p] = nil
	end)
	-- Every few minutes, whatever changed (a server crash then loses minutes, not a whole night).
	task.spawn(function()
		while true do
			task.wait(150)
			for _, p in Players:GetPlayers() do
				task.spawn(function()
					pcall(Data.save, p)
				end)
			end
		end
	end)
	-- Shutting down: everyone at once (each save can take a while), within the ~30 s Roblox
	-- allows.
	game:BindToClose(function()
		local left = 0
		for _, p in Players:GetPlayers() do
			left += 1
			task.spawn(function()
				pcall(Data.save, p)
				left -= 1
			end)
		end
		local t0 = os.clock()
		while left > 0 and os.clock() - t0 < 25 do
			task.wait(0.1)
		end
	end)
end

return Data
