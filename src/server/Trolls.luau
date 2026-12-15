-- The trolls, server side: three consumable pranks bought with coins (Config.Shop), through the
-- buy confirm (client UI/Confirm: no shop window).
-- 2026-12-15: Config.LobbyPranks = false takes them out of the game (the owner: "remove the slap,
-- scare and fart, those are vestigial"). Config.Shop is then empty: `byId` below has nothing in
-- it, so Trolls.use, Trolls.buy and Trolls.grant know no id and do nothing, and no use is
-- registered with Items. The Robux seam at this file's foot does not depend on it.
--   Slap       knocks the friend in front of you off their feet for a moment. Loud.
--   Jumpscare  a screaming face on one nearby friend's screen (theirs only).
--   Fart       a loud fart at your feet. In a round the monster hears it at once and rushes there.
-- (A fourth, Bigfoot, was the horror game's Night 1's and went with it on 2026-12-13. Charges of it
-- in a save are kept there untouched: server/Data's keptTrolls.)
-- Charges live in "Troll_<Id>" attributes (server/Data saves them). Owned trolls are hotbar
-- items (Config.Items, built from Config.Shop): equip one, click, and Items.use lands here.
-- Everything is checked here: price, charges, range, line of sight, cooldowns, a spam limit.
-- Robux: the foot of this file (Trolls.getCoins, Trolls.processReceipt; hooked up once
-- Config.CoinPacks has real ids).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Trolls = {}
Trolls.hooked = false -- (MarketplaceService.ProcessReceipt is ours: a pack has a product id)

local Game
local byId: { [string]: any } = {}
for _, troll in Config.Shop do
	byId[troll.Id] = troll
end

local PINK = Color3.fromRGB(255, 160, 210)
local WARN = Color3.fromRGB(255, 160, 160)
local DANGER = Color3.fromRGB(255, 90, 80)
local MISS_COOLDOWN = 0.6 -- a miss costs no charge and only a short wait

-- Spam guard: each Buy / Use costs a token; tokens refill at RATE a second, up to BURST.
local BURST, RATE = 6, 2
local buckets: { [Player]: { tokens: number, at: number } } = {}
local nextUse: { [Player]: { [string]: number } } = {}
local nextBuy: { [Player]: number } = {}
local scaredUntil: { [Player]: number } = {}

local function allow(player: Player): boolean
	local t = os.clock()
	local b = buckets[player]
	if not b then
		b = { tokens = BURST, at = t }
		buckets[player] = b
	end
	b.tokens = math.min(BURST, b.tokens + (t - b.at) * RATE)
	b.at = t
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

local function notify(player: Player, text: string, color: Color3?)
	Net.Event:FireClient(player, "Notify", text, color or PINK)
end

local function root(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Same rules as the bat (Items.canAct): in the lobby, or alive in a night that's under way
-- (never frozen for its intro, in a cutscene or on the results card); on your feet, not hiding.
-- Spectators and anyone who got out can't troll, or be trolled.
local function canAct(player: Player): boolean
	return Game.Items.canAct(player)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true
sightParams.RespectCanCollide = true

-- Nothing solid between two eyes (characters don't count).
local function canSee(from: Vector3, to: Vector3): boolean
	local chars = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(chars, p.Character)
		end
	end
	sightParams.FilterDescendantsInstances = chars
	return workspace:Raycast(from, to - from, sightParams) == nil
end

-- The friend `look` points at most squarely within `range` (same place as you: lobby with
-- lobby, survivors with survivors), optionally only one you can actually see.
local function friendInFront(
	player: Player,
	from: BasePart,
	look: Vector3,
	range: number,
	minFacing: number,
	needSight: boolean?
): Player?
	local best, bestScore = nil, math.huge
	for _, other in Players:GetPlayers() do
		if other == player or not canAct(other) or other:GetAttribute("Status") ~= player:GetAttribute("Status") then
			continue
		end
		local r = root(other)
		if not r then
			continue
		end
		local offset = r.Position - from.Position
		local d = offset.Magnitude
		local f = flat(offset)
		local facing = if f.Magnitude > 0.1 then look:Dot(f.Unit) else 1
		if d > range or facing < minFacing then
			continue
		end
		if needSight and not canSee(from.Position + Vector3.new(0, 1.5, 0), r.Position + Vector3.new(0, 1.5, 0)) then
			continue
		end
		local score = d * (2 - facing) -- nearer and more centred wins
		if score < bestScore then
			best, bestScore = other, score
		end
	end
	return best
end

-- The trolls. Each returns true when it landed (and so spends a charge). -------------------

local function slap(player: Player, me: BasePart, look: Vector3): boolean
	local troll = byId.Slap
	player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1) -- everyone sees the swing
	Net.Event:FireAllClients("Sfx", "Swing", me.Position)
	local victim = friendInFront(player, me, look, troll.Range, 0.2)
	local vr = victim and root(victim)
	if not victim or not vr then
		return false
	end
	local push = flat(vr.Position - me.Position)
	push = if push.Magnitude > 0.1 then push.Unit else look
	local impulse = push * troll.Force + Vector3.new(0, troll.Lift, 0)
	if not Game.Items.ragdoll(victim, impulse, troll.Ragdoll, player.DisplayName, "Slap") then
		return false -- already down, seated or hidden
	end
	Net.Event:FireAllClients("SlapFx", vr.Position, player.DisplayName, victim.DisplayName)
	if player:GetAttribute("Status") == "Alive" then
		Game.Noise.emit(vr.Position, Config.Noise.Slap, "Slap", player)
	end
	return true
end

local function jumpscare(player: Player, me: BasePart, look: Vector3): boolean
	local troll = byId.Jumpscare
	local victim = friendInFront(player, me, look, troll.Range, 0.55, true)
	if not victim then
		notify(player, "😱 Look straight at a friend nearby.", WARN)
		return false
	end
	local t = os.clock()
	if (scaredUntil[victim] or 0) > t then
		notify(player, victim.DisplayName .. " is still shaking. Wait a moment.", WARN)
		return false
	end
	scaredUntil[victim] = t + troll.VictimGrace
	Net.Event:FireClient(victim, "Jumpscare", player.DisplayName, troll.Duration)
	notify(player, "😱 You jumpscared " .. victim.DisplayName .. "!")
	return true
end

-- The shared AI's own states. A night's custom ones (Rising, Frozen...) are scripted and
-- mustn't be knocked out of their sequence; the Noise still reaches their onHear hooks.
local HUNT_FROM = { Patrol = true, Investigate = true, Search = true, Chase = true, Hunt = true }

local function fart(player: Player, me: BasePart): boolean
	local troll = byId.Fart
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	local inRound = player:GetAttribute("Status") == "Alive"
	Net.Event:FireAllClients("FartFx", head or me, player.DisplayName, inRound)
	if not inRound then
		return true -- the lobby only hears it
	end
	local monster = Game.Monster
	if monster and HUNT_FROM[monster.state()] then
		-- It knows exactly where you are: straight there at chase speed. (hunt() also enrages it
		-- for the rest of the round, as the phone call does; a fart shouldn't, so put it back.)
		local wasEnraged = monster.isEnraged()
		monster.hunt(me.Position, "Investigate")
		monster.setEnraged(wasEnraged)
		notify(player, "💨 Something heard that. MOVE.", DANGER)
	end
	Game.Noise.emit(me.Position, troll.Noise, "Fart", player) -- minions and night hooks hear it too
	return true
end

local USE: { [string]: (Player, BasePart, Vector3) -> boolean } = {
	Slap = slap,
	Jumpscare = jumpscare,
	Fart = fart,
}

-- Using one (from Items.use while it's equipped) ----------------------------------------------

function Trolls.use(player: Player, id: string, lookValue: any)
	local troll = byId[id]
	if not troll or not allow(player) then
		return
	end
	if not canAct(player) or player:GetAttribute("Ragdoll") or Game.Items.equipped(player) ~= id then
		return
	end
	if Game.Brawl and Game.Brawl.on() then
		return -- (Career's town brawl: weapons only, and nothing there knocks a rival flat)
	end
	if Game.Data.trollCharges(player, id) <= 0 then
		return
	end
	-- (One night's own, with company: Config.trollAvailable, as the hotbar shows it.)
	local alive = #Game.Survivors.alivePlayers()
	if not Config.trollAvailable(troll, Game.Round.mode, player:GetAttribute("Status") == "Alive", alive) then
		return
	end
	local me = root(player)
	if not me then
		return
	end
	local t = os.clock()
	local mine = nextUse[player]
	if not mine then
		mine = {}
		nextUse[player] = mine
	end
	if (mine[id] or 0) > t then
		return
	end
	mine[id] = t + MISS_COOLDOWN
	-- The client sends its camera look (the body turns with it in first person); only trust a
	-- sane vector, flattened.
	local look = me.CFrame.LookVector
	if typeof(lookValue) == "Vector3" and lookValue.Magnitude > 0.5 and lookValue.Magnitude < 1.5 then
		look = lookValue
	end
	look = flat(look)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local ok, landed = pcall(USE[id], player, me, look)
	if not ok then
		warn("[Trolls] use failed:", id, landed)
		return
	end
	if landed then
		Game.Data.useTrollCharge(player, id)
		mine[id] = t + troll.Cooldown
		-- The hotbar shades the slot until then (server time, so clients can read it).
		player:SetAttribute("TrollReady_" .. id, workspace:GetServerTimeNow() + troll.Cooldown)
	end
end

-- Buying ------------------------------------------------------------------------------------

-- Charges for free (debug, and later a Robux product that sells trolls directly).
function Trolls.grant(player: Player, id: string, n: number)
	if byId[id] and n > 0 then
		Game.Data.addTrollCharges(player, id, n)
	end
end

-- Buy `count` charges of `id` (one of the troll's Packs) with coins ("Buy", from the confirm).
function Trolls.buy(player: Player, id: any, count: any)
	-- (A Career round sells only at the base computer: its store's PRANKS, Career/Upgrades.)
	if CareerShared.inRound(player) then
		local shop = Game.CareerShop
		if shop and typeof(shop.order) == "function" and allow(player) then
			shop.order(player, "Prank", id, count)
		end
		return
	end
	if not allow(player) or typeof(id) ~= "string" then
		return
	end
	local t = os.clock()
	if (nextBuy[player] or 0) > t then
		return -- (one confirm, one purchase: a doubled request doesn't buy twice)
	end
	nextBuy[player] = t + 0.5
	local troll = byId[id]
	if not troll then
		return
	end
	local pack = nil
	for _, p in troll.Packs do
		if p.Count == count then
			pack = p
		end
	end
	if not pack then
		return
	end
	if Game.Data.trollCharges(player, id) + pack.Count > Config.trollMax(troll) then
		notify(player, "You can't carry more.", WARN)
		return
	end
	if not Game.Data.spend(player, pack.Price) then
		if not Trolls.short(player, pack.Price) then
			notify(player, "Not enough cash.", WARN)
		end
		return
	end
	Game.Data.addTrollCharges(player, id, pack.Count)
	notify(player, string.format("Bought %s.", Config.trollCount(troll, pack.Count)), PINK)
end

-- Robux → cash (Config.CoinPacks, Config.RobuxOffers) ---------------------------------------------
-- The seam, finished 2026-12-15 (the owner: "if they dont have the in-game funds, maybe we can give
-- them the option to buy it in robux for a fair amount"). Four parts:
--   the prices   Trolls.init reads each pack's price from Roblox (GetProductInfo) and publishes it
--                as the GameState attribute CoinPack<i>: a pack is on offer once that's there.
--   the ask      "GetCoins" (Trolls.getCoins): the client's click on the offer, carrying the order
--                that was refused. It's run as it would be anyway; where it stops for lack of cash
--                (each store's own check calls Trolls.short with the price) the order is kept as
--                the player's pending one and Roblox's purchase prompt opens for the smallest pack
--                that covers what's missing.
--   the receipt  Trolls.processReceipt, the game's one ProcessReceipt (MarketplaceService takes a
--                single callback: anything else ever sold goes through here too).
--   the order    when the cash lands, the pending order is placed again by the same code that
--                refused it (PENDING_FOR seconds at the most, and only in the same session). If it
--                can't be now (they left the store, it's theirs already), they simply have the cash.
-- Once and only once: the PurchaseId goes into the player's own record with the cash (server/Data:
-- `Purchases`), written by one save, and the receipt is answered PurchaseGranted only when that
-- save has gone through. Anything else is NotProcessedYet, and Roblox sends it again: later in the
-- session, or when they next join. A PurchaseId already in the record pays nothing.
-- (Till 2026-12-15 the ids were kept in a data store of their own, "GigglesPurchases_v1", written
-- before the cash: a save that then failed, or a player gone meanwhile, was a purchase recorded
-- and never paid. No pack ever had a product id, so nothing was ever written there.)
local PENDING_FOR = 600 -- seconds an order waits for its cash (a prompt, and Robux to buy first)
local LOAD_WAIT = 20 -- seconds a receipt waits for a record still being read
local PRICE_TRIES = 6 -- reads of a pack's price before it's left off sale this session
local GOLD = Color3.fromRGB(255, 205, 60)
local asking: { [Player]: { price: number? } } = {}
local pending: { [Player]: { redo: () -> (), price: number, at: number } } = {}
local busy: { [string]: boolean } = {} -- (a PurchaseId being answered right now)
-- The requests an order may arrive as ("Drive": only the truck store's own kinds).
local STORE_KINDS = { Upgrade = true, Gear = true, Gun = true, Perk = true, Ammo = true, Prank = true }

-- The pack a receipt is for. (Studio: a ProductId below zero is the pack at that place in
-- Config.CoinPacks, so `night career econ "robux 2"` can send a receipt with no product made.)
local function coinPack(productId: any): any
	if typeof(productId) ~= "number" then
		return nil
	end
	if productId < 0 and RunService:IsStudio() then
		return Config.CoinPacks[-productId]
	end
	for _, pack in Config.CoinPacks do
		if pack.ProductId ~= 0 and pack.ProductId == productId then
			return pack
		end
	end
	return nil
end

-- A store's "not enough cash" (server/Gun, Career/Upgrades, Trolls.buy), with what it wanted. True
-- when it came by the Robux offer: the price is kept for Trolls.getCoins and the store says
-- nothing, the purchase prompt being the answer. False for any other order: the store says its
-- "Not enough cash." as it always did.
function Trolls.short(player: Player, price: number): boolean
	local ask = asking[player]
	if not ask then
		return false
	end
	ask.price = price
	return true
end

-- "GetCoins" (the offer's button): `action`, `a`, `b` are the request the refused order would have
-- been ("BuyGear", id · "BuyPerk", id · "BuyAmmo" · "Buy", id, count · "Drive", { career, id,
-- count }). Returns what it did, for the debug hook.
function Trolls.getCoins(player: Player, action: any, a: any, b: any): string
	if not Config.RobuxOffers or not allow(player) then
		return "off"
	end
	local redo: (() -> ())? = nil
	if action == "BuyGear" then
		redo = function()
			Game.Gun.buy(player, a)
		end
	elseif action == "BuyPerk" then
		redo = function()
			Game.Gun.buyPerk(player, a)
		end
	elseif action == "BuyAmmo" then
		redo = function()
			Game.Gun.buyAmmo(player)
		end
	elseif action == "Buy" then
		redo = function()
			Trolls.buy(player, a, if typeof(b) == "number" then b else nil)
		end
	elseif action == "Drive" and typeof(a) == "table" and STORE_KINDS[a.career] then
		local order = { career = a.career, id = a.id, count = a.count } -- (an order's own words, no more)
		redo = function()
			local night = Game.Round.night()
			if night and night.onRequest then
				night.onRequest(player, "Drive", order)
			end
		end
	end
	if not redo then
		return "no such order"
	end
	local ask = {}
	asking[player] = ask
	local ok, err = pcall(redo)
	asking[player] = nil
	if not ok then
		warn("[Trolls] GetCoins:", err)
		return "failed"
	end
	if not ask.price then
		return "not short" -- (it went through, or was refused for something cash won't mend)
	end
	local short = ask.price - Game.Data.coins(player)
	local pack, robux, index = Config.coinOffer(short)
	if not pack then
		return "no pack covers it"
	end
	pending[player] = { redo = redo, price = ask.price, at = os.clock() }
	if pack.ProductId > 0 then
		pcall(function()
			MarketplaceService:PromptProductPurchase(player, pack.ProductId)
		end)
		return string.format("prompted pack %d (%s for %d Robux)", index or 0, Config.money(pack.Coins), robux or 0)
	end
	-- (Studio's stand-in sale: no product to prompt. `night career econ "robux <i>"` is the receipt.)
	return string.format(
		"pending · pack %d (%s for %d Robux) · no product id: no prompt",
		index or 0,
		Config.money(pack.Coins),
		robux or 0
	)
end

-- The cash has landed: the order that was waiting for it, placed again if it still can be.
local function placePending(player: Player)
	local p = pending[player]
	pending[player] = nil
	if not p or os.clock() - p.at > PENDING_FOR or Game.Data.coins(player) < p.price then
		return
	end
	local ok, err = pcall(p.redo)
	if not ok then
		warn("[Trolls] the pending order failed:", err)
	end
end

function Trolls.processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local NOT_YET = Enum.ProductPurchaseDecision.NotProcessedYet
	local pack = coinPack(receipt.ProductId)
	if not pack then
		return NOT_YET -- (not a pack of ours: never taken as paid)
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return NOT_YET -- (they've left: Roblox sends it again when they're next in a server)
	end
	local id = tostring(receipt.PurchaseId)
	local t0 = os.clock()
	while Game.Data.reading(player) and player.Parent == Players and os.clock() - t0 < LOAD_WAIT do
		task.wait(0.25) -- (a receipt sent again as they join: their record first)
	end
	if player.Parent ~= Players then
		return NOT_YET
	end
	if not Game.Data.keeps(player) then
		-- (Their record couldn't be read, so this session is never saved: cash given here would be
		-- gone when they leave. Nothing is given; Roblox holds the purchase and sends it again.)
		notify(player, "Your purchase is safe. It'll arrive when your save is back.", WARN)
		return NOT_YET
	end
	if busy[id] then
		return NOT_YET -- (the same receipt, twice at once: the first call answers it)
	end
	busy[id] = true
	local fresh = not Game.Data.purchased(player, id)
	if fresh then
		-- (No yield between these two: the id and the cash are one change to the record.)
		Game.Data.markPurchase(player, id)
		Game.Data.addCoins(player, pack.Coins)
	end
	local ok, saved = pcall(Game.Data.commit, player)
	busy[id] = nil
	if fresh and player.Parent == Players then
		notify(player, "+" .. Config.money(pack.Coins), GOLD)
		placePending(player)
	end
	if ok and saved == true then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	-- (Not written: they have the cash in this session, and the id with it, so the receipt coming
	-- round again adds nothing and only tries the save again. If the session's never saved, the
	-- record has neither, and the next session pays it out afresh.)
	if not ok then
		warn("[Trolls] receipt not saved:", saved)
	end
	return NOT_YET
end

-- Studio: what the Robux seam holds for `player` (`night career econ robux`).
function Trolls.debugRobux(player: Player): string
	local state = Net.gameState()
	local packs = {}
	for i, pack in Config.CoinPacks do
		local robux = state:GetAttribute("CoinPack" .. i)
		table.insert(
			packs,
			string.format(
				"%d: %s id %d %s",
				i,
				Config.money(pack.Coins),
				pack.ProductId,
				if typeof(robux) == "number" then "on sale for " .. robux .. " Robux" else "not on sale"
			)
		)
	end
	local p = pending[player]
	return string.format(
		"RobuxOffers %s · ProcessReceipt %s | %s | pending: %s",
		tostring(Config.RobuxOffers),
		if Trolls.hooked then "hooked" else "not hooked (no pack has a product id)",
		table.concat(packs, " · "),
		if p then string.format("an order of %s, %d s old", Config.money(p.price), os.clock() - p.at) else "none"
	)
end

-- Studio: every pack on a stand-in sale at its Suggested price (`on`), or off sale again, so the
-- offer can be seen and tried with no product made. Never outside Studio.
function Trolls.debugSale(on: boolean): string
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local state = Net.gameState()
	for i, pack in Config.CoinPacks do
		if pack.ProductId == 0 then
			state:SetAttribute("CoinPack" .. i, if on then pack.Suggested else nil)
		end
	end
	return if on then "stand-in sale on: the Suggested prices, no product behind them" else "stand-in sale off"
end

function Trolls.init(game_)
	Game = game_
	-- Clicking with a troll equipped (Items.use → registered handler → here).
	for id in byId do
		Game.Items.registerUse(id, function(player: Player, look: Vector3)
			Trolls.use(player, id, look)
		end)
	end
	-- The Robux hook stays off until a coin pack has a real product id. (Hooked whatever
	-- Config.RobuxOffers says: a receipt from before the switch was turned is still owed.)
	local selling = false
	for _, pack in Config.CoinPacks do
		selling = selling or pack.ProductId ~= 0
	end
	if selling then
		MarketplaceService.ProcessReceipt = Trolls.processReceipt
		Trolls.hooked = true
	end
	-- A purchase prompt put away without buying: the order that was waiting for its cash is let go
	-- (bought, the receipt's on its way and the order waits for it).
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, _, bought: boolean)
		local player = Players:GetPlayerByUserId(userId)
		if player and not bought then
			pending[player] = nil
		end
	end)
	-- Each pack's price, from Roblox: on offer once it's read (GameState CoinPack<i>).
	if Config.RobuxOffers then
		for i, pack in Config.CoinPacks do
			if pack.ProductId ~= 0 then
				task.spawn(function()
					for attempt = 1, PRICE_TRIES do
						local ok, info = pcall(function()
							return MarketplaceService:GetProductInfo(pack.ProductId, Enum.InfoType.Product)
						end)
						local robux = if ok and typeof(info) == "table" then info.PriceInRobux else nil
						if typeof(robux) == "number" and robux > 0 then
							Net.gameState():SetAttribute("CoinPack" .. i, robux)
							return
						end
						task.wait(attempt * 5)
					end
					warn("[Trolls] no price for coin pack", i, "(product", pack.ProductId, "): not on offer")
				end)
			end
		end
	end
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
		nextUse[p] = nil
		nextBuy[p] = nil
		scaredUntil[p] = nil
		asking[p] = nil
		pending[p] = nil
	end)
end

return Trolls
