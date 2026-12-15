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
-- Robux: the foot of this file (Trolls.robuxBuy: the store's Robux button, a thing for Robux,
-- Config.RobuxBuy; Trolls.getCoins: a pack of cash, Config.RobuxOffers; Trolls.processReceipt, the
-- one receipt handler for both; hooked up once a product has a real id).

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

-- Robux for the thing itself (Config.RobuxBuy, Config.RobuxProducts; 2026-12-15) ------------------
-- The owner: "there should be a button on the website to buy with either robux or cash". The
-- store's Robux button (the truck computer's till, the lobby's buy card) is the request
-- "RobuxBuy", kind, id (Trolls.robuxBuy). The server works out the order itself (Config.
-- robuxOrder: what that thing is for this player now, and its cash price), writes it into their
-- record under the product's id (server/Data's `Orders`) and opens Roblox's purchase prompt for
-- the product of that price. The receipt (Trolls.processReceipt, below) takes the order off the
-- record and has the store deliver it for no cash (Career/Upgrades.gift); what can't be delivered
-- any more is paid as its cash price, and a receipt with no order as that price's cash (Economy.
-- robuxCash). The PurchaseId, the thing (or the cash) and the order's going are one change to
-- the record, written by one save, and the answer is PurchaseGranted only when that save went
-- through: the same rule as a pack of cash, by the same code.
local LOBBY_KINDS = { Gun = true, Perk = true, Ammo = true } -- (what the lobby's buy card sells)
local PROMPT_FOR = 120 -- seconds a purchase prompt is taken to be still open
local RECEIPT_FOR = 30 -- seconds a bought prompt's receipt is waited for before its product's asked again
local prompts: { [Player]: { key: string, at: number, stamp: number } } = {} -- (the prompt that's open)
local awaiting: { [Player]: { [string]: number } } = {} -- (bought, the receipt on its way: by product)
local deferred: { [string]: boolean } = {} -- (a PurchaseId waiting for a brawl's loan to end)
Trolls.standIns = 0 -- (Studio: stand-in purchases made, for their PurchaseIds)

-- Studio's stand-in purchases (Config.RobuxStudioStandIn): never on a live server.
local function standIn(): boolean
	return Config.RobuxStudioStandIn == true and RunService:IsStudio()
end

-- The row of Config.RobuxProducts a receipt is for. (Studio: a ProductId of -(1000 + N) is the
-- row priced N Robux, so a stand-in purchase and `night career econ "robux pay N"` can send a
-- receipt with no product made. Never outside Studio.)
local function thingProduct(productId: any): any
	if typeof(productId) ~= "number" then
		return nil
	end
	if productId <= -1000 and RunService:IsStudio() then
		return Config.robuxProduct(-productId - 1000)
	end
	for _, row in Config.RobuxProducts do
		if row.ProductId ~= 0 and row.ProductId == productId then
			return row
		end
	end
	return nil
end

-- "RobuxBuy" (the store's Robux button, and Enter when there isn't the cash): `kind` and `id` name
-- the thing, as an order at the store does ("Gun", "Pistol" · "Upgrade", "Speed" · "Gear", "Axe"
-- · "Perk", "GunLight" · "Ammo", "Rifle" · "Revive": the revive fee, out of hearts on a job).
-- Nothing else is taken from the client: what it is for
-- them, what it costs and which product that is are worked out here. Refused, with nothing
-- written and no prompt: off the store (a Career round sells only at the truck's computer; the
-- lobby only what its card does), a thing they can't order, a price with no product on sale, a
-- record that isn't kept, a brawl's loan, a prompt still open. `force` (Studio's debug only):
-- wherever they stand. `mult` (rounds in bulk, Config.bulkRounds; the one other thing a client
-- names): how many boxes the order is, one of Shared.Economy's Bulk steps (1, 10, 100); any other
-- number orders nothing. Returns what it did, for the debug hook.
function Trolls.robuxBuy(player: Player, kind: any, id: any, force: boolean?, mult: any?): string
	if not Config.RobuxBuy or not allow(player) then
		return "off"
	end
	if not force and kind ~= "Revive" then
		-- ("Revive", Shared.Economy's REVIVE_FEE: the down screen's Robux button, nowhere near a
		-- store. Config.robuxOrder has an order for it only while they're out of hearts on a job.)
		if CareerShared.inRound(player) then
			if not CareerShared.atStore(player) then
				return "closed: not at the truck's computer"
			end
		elseif not LOBBY_KINDS[kind] then
			return "closed: the lobby doesn't sell that"
		end
	end
	if not Game.Data.keeps(player) then
		notify(player, "Robux purchases are off while your save can't be read.", WARN)
		return "refused: their record isn't kept"
	elseif Game.Data.held(player) then
		return "refused: on a brawl's loan"
	end
	local order, shown = Config.robuxOffer(player, kind, id, if kind == "Ammo" then mult else nil)
	local row = if order then Config.robuxProduct(order.Robux) else nil
	if not order or not shown or not row then
		return "not on Robux sale"
	end
	local fake = row.ProductId == 0
	if fake and not standIn() then
		return "not on Robux sale" -- (no product behind that price, and this isn't Studio's stand-in)
	end
	local productId = if fake then -(1000 + row.Robux) else row.ProductId
	local key = tostring(productId)
	local t = os.clock()
	local open = prompts[player]
	local due = awaiting[player] and awaiting[player][key]
	if (open and t - open.at < PROMPT_FOR) or (due and t - due < RECEIPT_FOR) then
		return "busy: a purchase is still open"
	end
	order.At = os.time()
	Game.Data.setOrder(player, key, order)
	task.spawn(pcall, Game.Data.save, player) -- (on the record now: the receipt may come in another session)
	local what = string.format("%s %s for %d Robux (%s in cash)", order.Kind, order.Id, shown, Config.money(order.Cash))
	if fake then
		-- Studio's stand-in: no prompt and no Robux; the receipt is made here and handled by the
		-- game's own handler, as Roblox's would be.
		Trolls.standIns += 1
		local receipt = {
			PlayerId = player.UserId,
			ProductId = productId,
			PurchaseId = string.format("standin-%d-%d", os.time(), Trolls.standIns),
			CurrencySpent = row.Robux,
			PlaceIdWherePurchased = game.PlaceId,
		}
		notify(player, "Studio stand-in purchase: no Robux spent.", GOLD)
		task.spawn(function()
			local ok, answer = pcall(Trolls.processReceipt, receipt)
			if not ok or answer ~= Enum.ProductPurchaseDecision.PurchaseGranted then
				warn("[Trolls] stand-in purchase not granted:", what, answer)
			end
		end)
		return "stand-in purchase · " .. what
	end
	prompts[player] = { key = key, at = t, stamp = order.At }
	local ok, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, row.ProductId)
	end)
	if not ok then
		warn("[Trolls] the purchase prompt failed:", err)
		prompts[player] = nil
		Game.Data.setOrder(player, key, nil)
		return "the prompt failed"
	end
	return "prompted · " .. what
end

-- Is a purchase of theirs under way: Roblox's prompt open on their screen, or bought and its
-- receipt not here yet? (Career/Revive: the truck's wait, everybody out, holds on for it.)
function Trolls.buying(player: Player): boolean
	local t = os.clock()
	local open = prompts[player]
	if open and t - open.at < PROMPT_FOR then
		return true
	end
	for _, at in awaiting[player] or {} do
		if t - at < RECEIPT_FOR then
			return true
		end
	end
	return false
end

-- Studio (`night career econ "revive prompt [off]"`): a purchase prompt taken to be open on their
-- screen, as Trolls.robuxBuy leaves it while Roblox's is up (`off`: put away again). No product
-- can be prompted for in Studio, so this stands in for one. Never outside Studio.
function Trolls.debugPrompt(player: Player, on: boolean): string
	if not RunService:IsStudio() then
		return "Studio only"
	end
	prompts[player] = if on then { key = "debug", at = os.clock(), stamp = 0 } else nil
	return if on then "a purchase prompt is taken to be open" else "no purchase prompt open"
end

-- A prompt for a thing was put away (PromptProductPurchaseFinished). Not bought: its order comes
-- off the record. Bought: the receipt's on its way, and the order waits for it.
local function promptClosed(player: Player, productId: any, bought: boolean)
	local open = prompts[player]
	if not open or open.key ~= tostring(productId) then
		return
	end
	prompts[player] = nil
	if bought then
		local list = awaiting[player] or {}
		awaiting[player] = list
		list[open.key] = os.clock()
		return
	end
	local order = Game.Data.order(player, open.key)
	if order and order.At == open.stamp then
		Game.Data.setOrder(player, open.key, nil)
	end
end

-- A receipt for a thing, the player here and their record kept: the order under that product
-- comes off the record and is delivered. Returns the cash paid in its place, in whole or in part
-- (0: all of it was delivered). No yield in here: with the PurchaseId, it's one change to the record.
local function deliverThing(player: Player, row: any, productId: number): number
	local key = tostring(productId)
	local order = Game.Data.order(player, key)
	Game.Data.setOrder(player, key, nil)
	if awaiting[player] then
		awaiting[player][key] = nil
	end
	local owed
	if order then
		owed = Game.CareerShop.gift(player, order)
	else
		-- (No order on record: the save that carried it never went through, or it was replaced.)
		owed = Config.Economy.robuxCash(row.Robux)
	end
	if owed > 0 then
		Game.Data.addCoins(player, owed)
	end
	return owed
end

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
			Game.Gun.buyAmmo(player, a) -- (`a`: rounds in bulk, how many boxes)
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
	-- (...or a thing's own product, Config.RobuxProducts: Trolls.robuxBuy)
	local thing = if pack then nil else thingProduct(receipt.ProductId)
	if not pack and not thing then
		return NOT_YET -- (not a product of ours: never taken as paid)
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
	local fresh = not Game.Data.purchased(player, id)
	if thing and fresh then
		local shop = Game.CareerShop
		if not shop or typeof(shop.gift) ~= "function" then
			return NOT_YET -- (the store isn't up yet, a server's first moments: Roblox sends it again)
		end
		if Game.Data.held(player) then
			-- A town brawl's loan: a save writes their kit as it stood before it, so nothing given
			-- now would be on the record. It's delivered when the loan ends, by this same handler;
			-- sent again by Roblox after that, its id is in the record and it's simply granted.
			if not deferred[id] then
				deferred[id] = true
				notify(player, "Your purchase is safe. It'll arrive when the brawl's over.", WARN)
				task.spawn(function()
					while player.Parent == Players and Game.Data.held(player) do
						task.wait(1)
					end
					deferred[id] = nil
					if player.Parent == Players then
						pcall(Trolls.processReceipt, receipt)
					end
				end)
			end
			return NOT_YET
		end
	end
	busy[id] = true
	local owed = 0
	if fresh then
		-- (No yield between these: the id and what it bought are one change to the record.)
		Game.Data.markPurchase(player, id)
		if pack then
			Game.Data.addCoins(player, pack.Coins)
		else
			local ok, result = pcall(deliverThing, player, thing, receipt.ProductId)
			if ok then
				owed = result
			else
				-- (Never left with nothing: the product's price in cash, as with no order on record.)
				warn("[Trolls] a Robux order's delivery failed:", result)
				owed = Config.Economy.robuxCash(thing.Robux)
				Game.Data.addCoins(player, owed)
			end
		end
	end
	local ok, saved = pcall(Game.Data.commit, player)
	busy[id] = nil
	if fresh and player.Parent == Players then
		if pack then
			notify(player, "+" .. Config.money(pack.Coins), GOLD)
			placePending(player)
		elseif owed > 0 then
			notify(player, "+" .. Config.money(owed), GOLD) -- (cash in the thing's place)
		end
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
	-- (Config.RobuxBuy: each price's product, and the orders on their record waiting for a receipt.)
	local products = {}
	for _, row in Config.RobuxProducts do
		local robux = state:GetAttribute("RobuxPrice_" .. row.Robux)
		table.insert(
			products,
			string.format(
				"%d: id %d %s",
				row.Robux,
				row.ProductId,
				if typeof(robux) ~= "number"
					then "not on sale"
					elseif row.ProductId == 0 then "stand-in sale at " .. robux
					else "on sale for " .. robux
			)
		)
	end
	local waiting = {}
	local record = Game.Data.debugRecord(player)
	for key, o in record.Orders or {} do
		table.insert(
			waiting,
			string.format(
				"%s = %s %s%s%s %s",
				key,
				o.Kind,
				o.Id,
				if o.Level then " level " .. o.Level else "",
				if o.Count then " x" .. o.Count else "",
				Config.money(o.Cash)
			)
		)
	end
	table.sort(waiting)
	return string.format(
		"RobuxOffers %s · ProcessReceipt %s | %s | pending: %s || RobuxBuy %s · stand-in %s | %s | orders on record: %s",
		tostring(Config.RobuxOffers),
		if Trolls.hooked then "hooked" else "not hooked (no product has an id)",
		table.concat(packs, " · "),
		if p then string.format("an order of %s, %d s old", Config.money(p.price), os.clock() - p.at) else "none",
		tostring(Config.RobuxBuy),
		tostring(standIn()),
		table.concat(products, " · "),
		if #waiting > 0 then table.concat(waiting, " · ") else "none"
	)
end

-- Studio (`night career econ "robux order <Kind> <Id>"`): the order a purchase prompt would have
-- written into their record, with no prompt and no receipt: a prompt opened and not yet answered.
-- (`econ "robux pay <N>"` is then its receipt.) Wherever they stand; never outside Studio. `mult`:
-- rounds in bulk, as Trolls.robuxBuy's.
function Trolls.debugOrder(player: Player, kind: any, id: any, mult: any?): string
	if not RunService:IsStudio() then
		return "Studio only"
	end
	local order, shown = Config.robuxOffer(player, kind, id, if kind == "Ammo" then mult else nil)
	local row = if order then Config.robuxProduct(order.Robux) else nil
	if not order or not shown or not row then
		return "not on Robux sale: nothing written"
	end
	local key = tostring(if row.ProductId == 0 then -(1000 + row.Robux) else row.ProductId)
	order.At = os.time()
	Game.Data.setOrder(player, key, order)
	return string.format(
		"on record under %s: %s %s%s%s · %s in cash · %d Robux",
		key,
		order.Kind,
		order.Id,
		if order.Level then " level " .. order.Level else "",
		if order.Count then " x" .. order.Count else "",
		Config.money(order.Cash),
		shown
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
	for _, row in Config.RobuxProducts do -- (a thing's own product: Config.RobuxBuy)
		selling = selling or row.ProductId ~= 0
	end
	if selling then
		MarketplaceService.ProcessReceipt = Trolls.processReceipt
		Trolls.hooked = true
	end
	-- A purchase prompt put away without buying: the order that was waiting for its cash is let go
	-- (bought, the receipt's on its way and the order waits for it).
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(userId: number, productId: any, bought: boolean)
		local player = Players:GetPlayerByUserId(userId)
		if player and not bought then
			pending[player] = nil
		end
		if player then
			promptClosed(player, productId, bought) -- (a thing's own prompt: Trolls.robuxBuy)
		end
	end)
	-- Each thing's product (Config.RobuxProducts), on Robux sale once its price is read from Roblox:
	-- GameState RobuxPrice_<the row's Robux> = what Roblox charges. In Studio, a row with no product
	-- is on a stand-in sale at its own number (Config.RobuxStudioStandIn): never on a live server.
	if Config.RobuxBuy then
		for _, row in Config.RobuxProducts do
			local attr = "RobuxPrice_" .. row.Robux
			if row.ProductId ~= 0 then
				task.spawn(function()
					for attempt = 1, PRICE_TRIES do
						local ok, info = pcall(function()
							return MarketplaceService:GetProductInfo(row.ProductId, Enum.InfoType.Product)
						end)
						local robux = if ok and typeof(info) == "table" then info.PriceInRobux else nil
						if typeof(robux) == "number" and robux > 0 then
							Net.gameState():SetAttribute(attr, robux)
							return
						end
						task.wait(attempt * 5)
					end
					warn("[Trolls] no price for the", row.Robux, "Robux product (", row.ProductId, "): not on sale")
				end)
			elseif standIn() then
				Net.gameState():SetAttribute(attr, row.Robux)
			end
		end
	end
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
		prompts[p] = nil
		awaiting[p] = nil
	end)
end

return Trolls
