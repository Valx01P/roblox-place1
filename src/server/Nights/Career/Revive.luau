-- ModuleScript → Server.Nights.Career.Revive
-- The revive fee (Shared.Economy's REVIVE_FEE, 2026-12-15; the owner: "and maybe if a player dies,
-- and runs out of lives or everyone dies, they can pay some revive fee as well").
--
-- Out of hearts on a job, a player can pay their way back up: the down screen (client Spectate)
-- has two buttons where GET BACK UP stands with a heart to spare, the fee in cash and its price in
-- Robux. Either way they stand up as a heart stands them up (server/Round.buyBack: in the back of
-- the truck, the same lines) with Economy.ReviveHearts hearts, their bag as it was.
--   the fee     Config.reviveFee(player): Economy.ReviveFee for their first paid revive of a job,
--               × Economy.ReviveGrowth for each after it. The count is the player attribute
--               CareerRevives (replicated, so both ends read one rule); a job's start and its end
--               take it off.
--   cash        the request { career = "Revive" } ("Drive", like every Career request). The client
--               only asks: the fee is taken here if they are really out (Round.isOut) and have it,
--               and given back if the body then fails to load. Alive, down with a heart to spare,
--               at base, in a brawl, asked twice at once: nothing happens.
--   Robux       the request "RobuxBuy", "Revive" (server/Trolls.robuxBuy, the store's own way: the
--               order on their record, Roblox's prompt, the receipt). The receipt's delivery is
--               Revive.gift (through Career/Upgrades.gift): it stands them up if they are still out
--               and that revive is still the one the order was for, else the order's fee is paid
--               in cash in its place, as with anything a receipt can't deliver.
--   too soon    neither is taken before CareerReviveFrom (player attribute: Config.RespawnMin
--               after they went out, as a heart's GET BACK UP), so a key held as they fall pays
--               nothing.
--   everybody   with the whole crew out the truck doesn't leave at once (Session.allOut →
--   out         Revive.hold): GameState CareerReviveEnds is the server time it will, Economy.
--               ReviveWait seconds on, counted down on the down screen. One of them back in play
--               and the wait's off; nobody, and the truck pulls out as it always did. With time
--               up it holds on while one of them has Roblox's purchase open (server/Trolls.
--               buying), Economy.ReviveBuyWait seconds more at the most.
--   a crew      Economy.REVIVE_BY_MATE (2026-12-18, the owner: "if a player is dead, then the
--   mate        medkit should still possibly work, or they can go up to your body to pay the
--               1k"): where they fell stands a spot with a prompt (CareerReviveSpot, "Revive"),
--               for anyone else on their feet in the job, E held Economy.ReviveMateHold seconds.
--               Revive.byMate: one of the mate's medkits if they carry one (no paid revive: the
--               fee stays where it was), else the dead player's fee from the mate's cash (a paid
--               revive of the dead player's, as their own button's). Up where they fell
--               (Round.buyBack's `at`; no ground there: the truck) with Economy.ReviveHearts
--               hearts. The body didn't load: the medkit or the cash is given back. The spot
--               goes when they're up, by any way, and at the job's end.
-- Switch off: none of it. The requests are refused, no attribute is set, and Session.allOut sends
-- the truck home at once.
--
-- Studio: `night career econ "revive [state | fee | pay | forge | robux | order | prompt [off] |
-- key | cash | click-robux | spot | mate [cash | medkit]]"`, `econ "out"`, `econ "down"`
-- (Revive.debug, laid over Upgrades' `econ`).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Revive = {}

local E = Config.Economy
local COUNT = "CareerRevives" -- player: paid revives this job (Config.reviveFee reads it)
local FROM = "CareerReviveFrom" -- player: server time from which the fee is taken
local ENDS = "CareerReviveEnds" -- GameState: server time the truck leaves, everybody out (nil: no wait)

local SPOT = "CareerReviveSpot" -- the part where someone out of hearts fell (REVIVE_BY_MATE)
local WARM = Color3.fromRGB(255, 214, 160)

type Spot = { part: BasePart, at: Vector3 }

local Game: any = nil
local gs = Net.gameState()
local busy: { [Player]: boolean } = {} -- (being stood up right now)
local spots: { [Player]: Spot } = {} -- (REVIVE_BY_MATE: where each player who's out fell)
local holdSerial = 0

local function saveSoon(player: Player)
	task.spawn(pcall, Game.Data.save, player) -- (the cash is on the record now, not at the next autosave)
end

local function count(player: Player): number
	return math.max(0, math.floor(tonumber(player:GetAttribute(COUNT)) or 0))
end

-- Out of hearts on a job, with a fee to pay and nothing already standing them up.
function Revive.can(player: Player): boolean
	return E.REVIVE_FEE == true and not busy[player] and Config.reviveFee(player) ~= nil and Game.Round.isOut(player)
end

-- Up, as a heart stands them up. Yields while the body loads. False: they're out again.
-- (`at`, `by`: REVIVE_BY_MATE, where they fell and who is doing it.)
local function standUp(player: Player, at: Vector3?, by: string?): boolean
	busy[player] = true
	local ok, up = pcall(Game.Round.buyBack, player, E.ReviveHearts, at, by)
	busy[player] = nil
	if not ok then
		warn("[Revive] standing them up failed:", up)
	end
	return ok and up == true
end

-- The cash button (and the key, with enough cash). Returns what it did, for the debug hook.
function Revive.pay(player: Player): string
	if not Revive.can(player) then
		return "refused: not out of hearts on a job"
	end
	local from = player:GetAttribute(FROM)
	if typeof(from) == "number" and workspace:GetServerTimeNow() < from - 0.25 then
		return "refused: too soon after the fall"
	end
	local fee, nth = Config.reviveFee(player)
	if not fee or not nth then
		return "refused: no fee"
	elseif not Game.Data.spend(player, fee) then
		return "refused: not enough cash for " .. Config.money(fee)
	end
	if not standUp(player) then
		if player.Parent == Players then
			Game.Data.addCoins(player, fee) -- (no body: nothing was bought)
		end
		return "failed: the fee's given back"
	end
	player:SetAttribute(COUNT, nth)
	saveSoon(player)
	return string.format("up for %s (paid revive %d of this job)", Config.money(fee), nth)
end

-- A Robux order's delivery (Career/Upgrades.gift, from server/Trolls' receipt). No yield before
-- it answers: true, they're being stood up (in play from this moment); false, it can't be now
-- (not out any more, the job's over, another session, another revive paid for since) and the
-- receipt pays the order's fee in cash in its place.
function Revive.gift(player: Player, order: { [string]: any }): boolean
	local fee, nth = Config.reviveFee(player)
	if not fee or not nth or not Revive.can(player) then
		return false
	end
	if typeof(order.Level) == "number" and order.Level ~= nth then
		return false -- (the revive it was ordered for is behind them: this one costs something else)
	end
	local cash = if typeof(order.Cash) == "number" then math.max(0, order.Cash) else fee
	task.spawn(function()
		-- (runs to Round.buyBack's first yield before the line below returns: in play at once)
		if standUp(player) then
			player:SetAttribute(COUNT, nth)
		elseif player.Parent == Players then
			-- (the body didn't load: the fee in cash, as a receipt that can't deliver pays)
			Game.Data.addCoins(player, cash)
			Game.Nights.notify(player, "+" .. Config.money(cash), Color3.fromRGB(255, 205, 60))
			saveSoon(player)
		end
	end)
	return true
end

-- A crew mate (Economy.REVIVE_BY_MATE) ------------------------------------------------------------

local function dropSpot(player: Player)
	local spot = spots[player]
	spots[player] = nil
	if spot then
		spot.part:Destroy()
	end
end

local function humanoidOf(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

-- `by` brings `player` back at their spot: a medkit of theirs, else the fee from their cash.
-- Returns what it did, for the debug hook. `how`: "medkit" / "cash" only (the hook); `test`: the
-- hook's, `by` needn't be on their feet beside the spot (a test place has one player).
function Revive.byMate(by: Player, player: Player, how: string?, test: boolean?): string
	local spot = spots[player]
	if not E.REVIVE_BY_MATE or not spot then
		return "refused: nobody to bring back there"
	elseif not Revive.can(player) then
		dropSpot(player)
		return "refused: they aren't out of hearts on a job"
	end
	if not test then
		local h = humanoidOf(by)
		local root = by.Character and by.Character:FindFirstChild("HumanoidRootPart")
		if
			by == player
			or by.Parent ~= Players
			or not Game.Survivors.inMatch(by)
			or by:GetAttribute("Status") ~= "Alive"
			or by:GetAttribute("CareerDowned")
			or not h
			or h.Health <= 0
			or not root
			or not root:IsA("BasePart")
			or (root.Position - spot.at).Magnitude > E.ReviveMateReach + 4
		then
			return "refused: not a crew mate on their feet beside them"
		end
	end
	local fee, nth = Config.reviveFee(player)
	if not fee or not nth then
		return "refused: no fee"
	end
	local gear = Game.CareerGear
	local paid: string
	if how ~= "cash" and gear and (gear.count(by, "Medkit") or 0) > 0 and gear.spend(by, "Medkit") then
		paid = "medkit"
	elseif how ~= "medkit" and Game.Data.spend(by, fee) then
		paid = "cash"
	else
		Game.Nights.notify(by, "You need a MEDKIT or " .. Config.money(fee) .. ".", WARM)
		return "refused: no medkit, and not enough cash for " .. Config.money(fee)
	end
	if not standUp(player, spot.at, by.DisplayName) then
		if by.Parent == Players then -- (no body: nothing was bought)
			if paid == "medkit" then
				gear.give(by, "Medkit", 1)
			else
				Game.Data.addCoins(by, fee)
			end
		end
		return "failed: the " .. paid .. " is given back"
	end
	if paid == "cash" then
		player:SetAttribute(COUNT, nth)
		saveSoon(by)
	end
	Game.Nights.notify(by, "You got " .. player.DisplayName .. " back up.", WARM)
	return if paid == "cash"
		then string.format("up for %s of %s's cash (paid revive %d of this job)", Config.money(fee), by.Name, nth)
		else string.format("up on one of %s's medkits (no paid revive)", by.Name)
end

-- Out of hearts: the spot where they fell, on the floor under it, and its prompt.
local function makeSpot(player: Player, pos: Vector3?)
	dropSpot(player)
	local fee = Config.reviveFee(player)
	if not E.REVIVE_BY_MATE or not fee or typeof(pos) ~= "Vector3" then
		return
	end
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, -80, 0), params)
	local at = if hit then hit.Position + Vector3.new(0, 1.5, 0) else pos
	local part = Instance.new("Part")
	part.Name = SPOT
	part.Size = Vector3.new(1, 1, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CFrame = CFrame.new(at)
	part:SetAttribute("UserId", player.UserId)
	local pr = Instance.new("ProximityPrompt")
	pr.Name = "CareerRevive"
	pr.ActionText = "Revive"
	pr.ObjectText = string.format("%s · a medkit, or %s", player.DisplayName, Config.money(fee))
	pr.HoldDuration = E.ReviveMateHold
	pr.MaxActivationDistance = E.ReviveMateReach
	pr.RequiresLineOfSight = false
	pr.Style = Enum.ProximityPromptStyle.Default
	pr.Triggered:Connect(function(by: Player)
		Revive.byMate(by, player)
	end)
	pr.Parent = part
	part.Parent = workspace
	spots[player] = { part = part, at = at }
end

local function dropSpots()
	for p in table.clone(spots) do
		dropSpot(p)
	end
end

local function anyoneInPlay(): boolean
	for _, p in Game.Nights.participants() do
		if Game.Round.inPlay(p) then
			return true
		end
	end
	return false
end

-- One of the crew has a Robux purchase under way (server/Trolls.buying): the prompt's open on
-- their screen, or it's bought and the receipt's coming.
local function anyoneBuying(): boolean
	for _, p in Game.Nights.participants() do
		if Game.Trolls.buying(p) then
			return true
		end
	end
	return false
end

local function endHold()
	holdSerial += 1
	if gs:GetAttribute(ENDS) ~= nil then
		gs:SetAttribute(ENDS, nil)
	end
end

-- Everybody's out (Career/Session.allOut): the truck waits Economy.ReviveWait seconds for one of
-- them to pay. `still()`: is that job still running; `leave()`: the truck goes home, as it did at
-- once before. False with the switch off (Session then sends it home itself).
function Revive.hold(still: () -> boolean, leave: () -> ()): boolean
	if not E.REVIVE_FEE then
		return false
	end
	if gs:GetAttribute(ENDS) ~= nil then
		return true -- (already waiting: Round asks again at every catch)
	end
	holdSerial += 1
	local mine = holdSerial
	local ends = workspace:GetServerTimeNow() + E.ReviveWait
	gs:SetAttribute(ENDS, ends)
	task.spawn(function()
		local back = false
		while holdSerial == mine and still() do
			if anyoneInPlay() then
				back = true
				break
			end
			-- (Time's up, but not on somebody in the middle of paying: Economy.ReviveBuyWait more
			-- at the most, so the revive they're buying isn't turned into its fee in cash.)
			local t = workspace:GetServerTimeNow()
			if t >= ends and not (t < ends + E.ReviveBuyWait and anyoneBuying()) then
				break
			end
			task.wait(0.2)
		end
		if holdSerial ~= mine then
			return
		end
		endHold()
		if not back and still() and not anyoneInPlay() then
			leave()
		end
	end)
	return true
end

local function clearPlayers()
	for _, p in Players:GetPlayers() do
		if p:GetAttribute(COUNT) ~= nil then
			p:SetAttribute(COUNT, nil)
		end
		if p:GetAttribute(FROM) ~= nil then
			p:SetAttribute(FROM, nil)
		end
	end
end

-- The parts' hooks (Career/init) -----------------------------------------------------------------

function Revive.init(game_: any, _out: any, _ctx: any)
	Game = game_
	Game.CareerRevive = Revive -- (Career/Upgrades.gift: a Robux order's delivery)
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
		dropSpot(p)
	end)
end

-- A job's start: everybody's first revive again.
function Revive.start(_out: any)
	endHold()
	clearPlayers()
	dropSpots()
end

-- 7 AM (and the truck gone home early), and a session's end.
function Revive.clear()
	endHold()
	clearPlayers()
	dropSpots()
end
Revive.stop = Revive.clear

-- Up again, by any way (their own button, a mate, the morning): nobody to bring back there.
function Revive.onPlayerRespawned(player: Player)
	dropSpot(player)
end

-- (Every catch, after server/Round has taken the life off.) Out of hearts: the fee is theirs to
-- pay from Config.RespawnMin on, as a heart's GET BACK UP is.
function Revive.onPlayerDied(player: Player, pos: any?)
	if E.REVIVE_FEE and player.Parent == Players and Config.reviveFee(player) ~= nil and Game.Round.isOut(player) then
		player:SetAttribute(FROM, workspace:GetServerTimeNow() + Config.RespawnMin)
		makeSpot(player, pos) -- (REVIVE_BY_MATE: the rest of the crew's way to bring them back)
	end
end

function Revive.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career ~= "Revive" then
		return false
	end
	if E.REVIVE_FEE then
		Revive.pay(player)
	end
	return true
end

-- Studio --------------------------------------------------------------------------------------------
-- Laid over `night career econ` (Career/Upgrades' hook: this part's debug runs after it):
--   econ revive               where they stand: the switch, out or not, the fee and which revive it
--                             is, its Robux price, cash, hearts, the bag, the truck's wait
--   econ revive fee           the fee's steps: cash and Robux for the first eight
--   econ revive pay           the cash request, as the client's { career = "Revive" } (the too-soon
--                             wait skipped): what it answered, cash, hearts and bag before and after
--   econ revive forge         that request three times in one instant, exactly as a client's (the
--                             wait kept): the answers, and what changed
--   econ revive robux         the Robux button's request ("RobuxBuy", "Revive"): in Studio with no
--                             product, the stand-in purchase, receipt and all
--   econ revive order         only the order a prompt writes into their record (then `econ "robux
--                             pay <N> [id]"` is its receipt)
--   econ revive prompt [off]  Roblox's purchase prompt taken to be open on their screen (`off`: put
--                             away), which Studio can't open for real: the truck's wait holds on
--   econ revive key | cash | click-robux   on their screen: the key (Space), the cash button's
--                             click, the Robux button's click (client Spectate)
--   econ out                  out of hearts now: their last heart, then down
--   econ down                 down now with the hearts they have (a heart to spare if there's one)
function Revive.debug(d: { [string]: any })
	local econ = d.econ
	local Http = game:GetService("HttpService")
	local function bagCount(player: Player): number
		local raw = player:GetAttribute("Bag")
		local ok, list = pcall(Http.JSONDecode, Http, if typeof(raw) == "string" and raw ~= "" then raw else "[]")
		return if ok and typeof(list) == "table" then #list else 0
	end
	local function state(player: Player): string
		local fee, nth = Config.reviveFee(player)
		local order, shown = Config.robuxOffer(player, "Revive", "Revive")
		local ends = gs:GetAttribute(ENDS)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		return string.format(
			"REVIVE_FEE %s · %s · hearts %s of %s · %s · cash %d · bag %d (%s) · at %s · the truck's wait: %s",
			tostring(E.REVIVE_FEE),
			tostring(player:GetAttribute("Status"))
				.. (
					if Game.Round.isOut(player)
						then " (out)"
						elseif Game.Round.isRespawning(player) then " (a heart to get up on)"
						else ""
				),
			tostring(player:GetAttribute("Lives")),
			tostring(player:GetAttribute("LivesMax")),
			if fee
				then string.format(
					"fee %s, paid revive %d of this job, %s",
					Config.money(fee),
					nth or 0,
					if order and shown then shown .. " Robux" else "not on Robux sale"
				)
				else string.format("no fee to pay (%d paid for this job)", count(player)),
			Game.Data.coins(player),
			bagCount(player),
			Config.money(tonumber(player:GetAttribute("BagValue")) or 0),
			if root and root:IsA("BasePart")
				then string.format("%.0f, %.0f, %.0f", root.Position.X, root.Position.Y, root.Position.Z)
				else "no body",
			if typeof(ends) == "number"
				then string.format("%.1f s left", ends - workspace:GetServerTimeNow())
				else "none"
		)
	end
	-- Down now: `last`, on their last heart (out of them after it).
	local function fall(player: Player, last: boolean): string
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not h or h.Health <= 0 or player:GetAttribute("Status") ~= "Alive" then
			return "not on their feet in a night"
		end
		if last then
			player:SetAttribute("Lives", 1)
		end
		player:SetAttribute("DeathCause", "the debug hook")
		h.Health = 0
		task.wait(0.3)
		return state(player)
	end
	d.econ = function(player: Player, arg: any): any
		local words = string.split(tostring(arg or ""), " ")
		local what = string.lower(words[1] or "")
		local sub = string.lower(words[2] or "")
		if what == "out" then
			return fall(player, true)
		elseif what == "down" then
			return fall(player, false)
		elseif what ~= "revive" then
			return if typeof(econ) == "function" then econ(player, arg) else nil
		end
		if sub == "fee" then
			local out = {}
			for nth = 1, 8 do
				local fee = E.reviveFee(nth)
				table.insert(out, string.format("%d: %s = %d Robux", nth, Config.money(fee), E.robuxFor(fee)))
			end
			return table.concat(out, " · ")
		elseif sub == "pay" then
			local before = state(player)
			player:SetAttribute(FROM, nil) -- (no wait: the hook is the test's hand)
			local answer = Revive.pay(player)
			return string.format("%s || before: %s || after: %s", answer, before, state(player))
		elseif sub == "forge" then
			local before = state(player)
			local answers = {}
			for i = 1, 3 do
				task.spawn(function()
					answers[i] = Revive.pay(player)
				end)
			end
			task.wait(1.5)
			for i = 1, 3 do
				answers[i] = answers[i] or "still standing them up"
			end
			return string.format("%s || before: %s || after: %s", table.concat(answers, " | "), before, state(player))
		elseif sub == "robux" then
			return Game.Trolls.robuxBuy(player, "Revive", "Revive")
		elseif sub == "prompt" then
			-- (a purchase prompt taken to be open on their screen, `off`: put away: the truck's wait)
			return Game.Trolls.debugPrompt(player, words[3] ~= "off") .. " || " .. state(player)
		elseif sub == "order" then
			return Game.Trolls.debugOrder(player, "Revive", "Revive")
		elseif sub == "spot" then
			-- (REVIVE_BY_MATE: every spot that stands, whose, where, what its prompt reads)
			local out = {}
			for p, spot in spots do
				local pr = spot.part:FindFirstChildOfClass("ProximityPrompt")
				table.insert(
					out,
					string.format(
						"%s at %.0f, %.0f, %.0f: [%s] %s · hold %gs · reach %g",
						p.Name,
						spot.at.X,
						spot.at.Y,
						spot.at.Z,
						if pr then pr.ActionText else "no prompt",
						if pr then pr.ObjectText else "",
						if pr then pr.HoldDuration else 0,
						if pr then pr.MaxActivationDistance else 0
					)
				)
			end
			return string.format(
				"REVIVE_BY_MATE %s · %s",
				tostring(E.REVIVE_BY_MATE),
				if #out > 0 then table.concat(out, " | ") else "no spot"
			)
		elseif sub == "mate" then
			-- (a test place has one player: they stand in for the mate, their own medkit or cash,
			-- through Revive.byMate with the mate's own checks skipped)
			local before = state(player)
			local how = if words[3] == "cash" or words[3] == "medkit" then words[3] else nil
			local gear = Game.CareerGear
			local kits = gear.count(player, "Medkit") or 0
			local answer = Revive.byMate(player, player, how, true)
			return string.format(
				"%s || medkits %d → %d || before: %s || after: %s",
				answer,
				kits,
				gear.count(player, "Medkit") or 0,
				before,
				state(player)
			)
		elseif sub == "key" or sub == "cash" or sub == "click-robux" then
			Net.Event:FireClient(player, "HotbarKey", "revive-" .. sub)
			task.wait(1.5)
			return "revive " .. sub .. " || " .. state(player)
		end
		return state(player)
	end
end

return Revive
