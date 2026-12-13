-- The trolls, server side: three consumable pranks bought with coins (Config.Shop), through the
-- buy confirm (client UI/Confirm: no shop window).
--   Slap       knocks the friend in front of you off their feet for a moment. Loud.
--   Jumpscare  a screaming face on one nearby friend's screen (theirs only).
--   Fart       a loud fart at your feet. In a round the monster hears it at once and rushes there.
--   Bigfoot    (Night 1, two or more of you) sends the big one in the woods after the friend
--              nearest your crosshair (else the nearest): the night does it (Night.onTroll).
-- Charges live in "Troll_<Id>" attributes (server/Data saves them). Owned trolls are hotbar
-- items (Config.Items, built from Config.Shop): equip one, click, and Items.use lands here.
-- Everything is checked here: price, charges, range, line of sight, cooldowns, a spam limit.
-- Robux: see Trolls.processReceipt (only hooked up once Config.CoinPacks has real ids).

local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Trolls = {}

local Game
local byId: { [string]: any } = {}
for _, troll in Config.Shop do
	byId[troll.Id] = troll
end

local PINK = Color3.fromRGB(255, 160, 210)
local QUIET = Color3.fromRGB(232, 224, 210)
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

-- The other living survivor nearest your crosshair (within the troll's Cone, flat), else the
-- nearest one anywhere.
local function friendAimedAt(player: Player, me: BasePart, look: Vector3, cone: number): Player?
	local minDot = math.cos(math.rad(cone))
	local aimed, bestDot = nil, minDot
	local near, nearD = nil, math.huge
	for _, other in Game.Survivors.alivePlayers() do
		if other == player then
			continue
		end
		local r = root(other)
		if not r then
			continue
		end
		local f = flat(r.Position - me.Position)
		local d = f.Magnitude
		local dot = if d > 0.1 then look:Dot(f.Unit) else 1
		if dot >= bestDot then
			aimed, bestDot = other, dot
		end
		if d < nearD then
			near, nearD = other, d
		end
	end
	return aimed or near
end

-- Bigfoot: the night that's on sends it (Night.onTroll(player, id, victim) -> landed, line).
local function bigfoot(player: Player, me: BasePart, look: Vector3): boolean
	local troll = byId.Bigfoot
	local night = Game.Round.night()
	if not night or Game.Round.mode ~= troll.Night or type(night.onTroll) ~= "function" then
		return false
	end
	local victim = friendAimedAt(player, me, look, troll.Cone or 35)
	if not victim then
		notify(player, "🦶 Nobody else out there.", QUIET)
		return false
	end
	local landed, line = night.onTroll(player, troll.Id, victim)
	if typeof(line) == "string" then
		notify(player, line, QUIET)
	end
	return landed == true
end

local USE: { [string]: (Player, BasePart, Vector3) -> boolean } = {
	Slap = slap,
	Jumpscare = jumpscare,
	Fart = fart,
	Bigfoot = bigfoot,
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
		notify(player, "Not enough cash.", WARN)
		return
	end
	Game.Data.addTrollCharges(player, id, pack.Count)
	notify(player, string.format("Bought %s.", Config.trollCount(troll, pack.Count)), PINK)
end

-- Robux → coins (the seam; nothing is on sale yet) ---------------------------------------------
-- Give Config.CoinPacks real Developer Product ids and Trolls.init sets
-- MarketplaceService.ProcessReceipt to this. Nothing offers them yet: a "get coins" button (on
-- UI/Confirm's not-enough-coins card) would call MarketplaceService:PromptProductPurchase. ProcessReceipt is one callback per game: if
-- anything else ever sells products, route them all through one function.
-- Each PurchaseId is recorded first (UpdateAsync, atomic) so a retried receipt never pays twice;
-- the coins then go in and are saved straight away.
local purchases: DataStore? = nil
local grantedHere: { [string]: boolean } = {}

local function coinPack(productId: number)
	for _, pack in Config.CoinPacks do
		if pack.ProductId ~= 0 and pack.ProductId == productId then
			return pack
		end
	end
	return nil
end

function Trolls.processReceipt(receipt: any): Enum.ProductPurchaseDecision
	local pack = coinPack(receipt.ProductId)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not pack or not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries when they're back
	end
	if grantedHere[receipt.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local fresh = true -- (no DataStore, e.g. Studio without API access: de-duplicated per server)
	if purchases then
		local ok, err = pcall(function()
			(purchases :: DataStore):UpdateAsync(receipt.PurchaseId, function(old)
				fresh = old == nil -- (may run more than once; the last run is the one that stuck)
				if not fresh then
					return nil -- already paid out (another server, or before a crash)
				end
				return { UserId = receipt.PlayerId, ProductId = receipt.ProductId, At = os.time() }
			end)
		end)
		if not ok then
			warn("[Trolls] receipt not recorded:", err)
			return Enum.ProductPurchaseDecision.NotProcessedYet -- Roblox retries it later
		end
	end
	grantedHere[receipt.PurchaseId] = true
	if fresh and player.Parent then
		Game.Data.addCoins(player, pack.Coins)
		Game.Data.save(player)
		notify(player, "+" .. Config.money(pack.Coins) .. "  Thanks for the support!", Color3.fromRGB(255, 205, 60))
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function Trolls.init(game_)
	Game = game_
	-- Clicking with a troll equipped (Items.use → registered handler → here).
	for id in byId do
		Game.Items.registerUse(id, function(player: Player, look: Vector3)
			Trolls.use(player, id, look)
		end)
	end
	-- The Robux hook stays off until a coin pack has a real product id.
	local selling = false
	for _, pack in Config.CoinPacks do
		selling = selling or pack.ProductId ~= 0
	end
	if selling then
		pcall(function()
			purchases = DataStoreService:GetDataStore("GigglesPurchases_v1")
		end)
		MarketplaceService.ProcessReceipt = Trolls.processReceipt
	end
	Players.PlayerRemoving:Connect(function(p)
		buckets[p] = nil
		nextUse[p] = nil
		nextBuy[p] = nil
		scaredUntil[p] = nil
	end)
end

return Trolls
