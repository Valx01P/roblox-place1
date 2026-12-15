-- The buy confirm: a small dark card that asks before any coins are spent. There's no shop
-- window; this comes up when you try something you don't have, or that ran out:
--   a troll with no charges (its hotbar square, UI/Hotbar, or clicking it as the last one goes):
--     the biggest of its Packs you can afford ("Buy 3 SLAPS for $20?");
--   a gun not yet yours (its dim square past the hotbar's divider): "Buy the PISTOL for $120?";
--   a perk not yet yours (Config.Perks, same place): "Buy the GUN LIGHT for $90?";
--   the pistol clicking empty (client/Gun): a box of rounds (Config.AmmoPack, never past
--     Config.MaxAmmo): "Out of rounds. Buy 12 for $30?".
-- Short of coins, it says so with just OK. BUY sends the usual request ("Buy", "BuyGear",
-- "BuyPerk", "BuyAmmo"); the server checks it all again and says how it went.
-- Short of coins with a Robux pack on sale that covers it (Config.RobuxOffers, Config.coinOffer:
-- never while no pack has a product id), a GET button stands beside OK: "GET $2,500  25 Robux",
-- the price Roblox's own. Its click (or a pad's A) sends "GetCoins" with the request BUY would
-- have sent: server/Trolls opens Roblox's purchase prompt and buys the thing when the cash lands.
-- A keyboard key never does: Enter and E close the card as they always did on this one.
-- Config.RobuxBuy (2026-12-15, the owner: "a button ... to buy with either robux or cash, if you
-- press enter and have enough cash it buys it, otherwise gives you the buy with roblox option, but
-- you could also just click a button to buy for the cash or with roblox"): a gun, a gun light or
-- the pistol's rounds on Robux sale (Config.robuxOffer) has three buttons in the row: its cash
-- price (BUY's place and look; dimmed when there isn't the cash, the card saying so), its price in
-- Robux (green, marked), and NO. The cash one sends the usual request; the Robux one sends
-- "RobuxBuy" (server/Trolls.robuxBuy: Roblox's purchase prompt for that thing). Enter, E and a
-- pad's A press the cash one with enough cash and the Robux one without; the key's shown on the
-- one it presses. The pack of cash above isn't offered then. A thing not on Robux sale: the card
-- as it always was.
-- The cursor is free while it's up (a visible Modal button). Enter / E buy, Escape / Backspace
-- don't; gamepad A / B; or tap the buttons. Never in a cutscene, while hidden or over another
-- panel. A press in its first moments doesn't count, one BUY sends one request, and a "no" to an
-- offer that came from using something keeps it from asking again straight away.
-- Never in a Career round: there everything's ordered at the base computer (client
-- Nights/Career/Session's store; Shared.Nights.Career.inRound).
-- The line about the thing is reading text (Theme.reading, 2026-12-13: it was small and grey):
-- it takes the lines it needs, and the card grows under it.

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local UserInputService = game:GetService("UserInputService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local Confirm = {}

local player = Players.LocalPlayer
local C = Theme.Colors
local W = 360
local PAD = 14
local PIC = 52
local BUTTON_H = 40
local DETAIL_Y = PAD + 42 -- the line about it, under the question
local DETAIL_SIZE = 14
local DETAIL_LINE = 1.2 -- (LineHeight)
local DETAIL_MIN, DETAIL_MAX = 34, 86 -- its height: two lines' worth at the least, five at the most
local BALANCE_H = 16
local ARM = 0.35 -- presses this soon after it comes up don't count (a held or spammed click)
local REOPEN = 0.4 -- and nothing new comes up this soon after one goes away
local SNOOZE = 4 -- said no to an offer from using something: using it again only clicks, for now
local PENDING = 2 -- just bought: not offered again while the server catches up
local GOLD = Color3.fromRGB(220, 190, 120)
local BUY_BACK = Color3.fromRGB(48, 38, 26)
local MUTED_HEX = "#968c82" -- (Theme.Colors.Muted)
local ROW_GAP = 8 -- (between the three buttons of a Config.RobuxBuy card)
local NO_W = 70 -- (...and its NO)

local trollById: { [string]: any } = {}
for _, troll in Config.Shop do
	trollById[troll.Id] = troll
end

type View = {
	question: string,
	detail: string,
	picture: string?,
	model: string?, -- (with no picture: the item whose own model shows, UI/ItemView)
	send: (() -> ())?, -- nil: they can't afford it (just OK)
	get: (() -> ())?, -- short, and a Robux pack covers it: its button's click ("GetCoins")
	getText: string?, -- ..."GET $2,500"
	getRobux: number?, -- ...and its price in Robux, small beside it
	price: number?, -- Config.RobuxBuy, the thing on Robux sale: its cash price, on the cash button
	robux: number?, -- ...its price in Robux, on the Robux button
	buy: (() -> ())?, -- ...and that button's click ("RobuxBuy")
	still: () -> boolean, -- false once there's nothing left to offer (bought, found more...)
}
type Offer = { id: string, how: string, view: View, onBought: (() -> ())? }

local deps: any
local current: Offer? = nil
local openedAt = 0
local closedAt = -100
local snoozed: { [string]: number } = {}
local bought: { [string]: number } = {}
local watch: RBXScriptConnection? = nil

local gui: ScreenGui
local panel: Frame
local cardH = DETAIL_Y + DETAIL_MIN + 4 + BALANCE_H + 10 + BUTTON_H + PAD -- (render sets it)
local scale: UIScale
local picture: ImageLabel
local question: TextLabel
local detail: TextLabel
local balance: TextLabel
local buyButton: TextButton
local robuxButton: TextButton
local noButton: TextButton
local cursor: TextButton

local function coins(): number
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins")
	return if c and (c:IsA("IntValue") or c:IsA("NumberValue")) then (c :: any).Value else 0
end

local function rounds(): number
	local v = player:GetAttribute(Config.AmmoAttr)
	return if typeof(v) == "number" then v else 0
end

-- Anything that keeps it away: a Career round (its store is the base computer), not playing,
-- down, hidden, in a cutscene, the intro or the results card, or another panel (deps.blocked:
-- the tents, a padlock, a struggle...).
local function blocked(): boolean
	if CareerShared.inRound(player) then
		return true -- (a Career round: only the base computer sells)
	end
	local status = player:GetAttribute("Status")
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return not (status == "Alive" or status == "Lobby")
		or not h
		or h.Health <= 0
		or player:GetAttribute("InCutscene") == true
		or player:GetAttribute("Hidden") == true
		or (status == "Alive" and Net.gameState():GetAttribute("Phase") ~= "Playing")
		or (deps.blocked ~= nil and deps.blocked() == true)
end

-- A not-enough-cash view, with the Robux offer if a pack on sale covers what's missing (`price`
-- less the coins): `action`, `a`, `b` are the request BUY would have sent. Nothing's added while
-- nothing's on sale.
local function withOffer(view: View, price: number, action: string, a: any, b: any): View
	local pack, robux = Config.coinOffer(price - coins())
	if pack and robux then
		view.getText = "GET " .. Config.money(pack.Coins)
		view.getRobux = robux
		view.get = function()
			Net.Request:FireServer("GetCoins", action, a, b)
		end
	end
	return view
end

-- Config.RobuxBuy: `view` with the thing's Robux button, if it's on Robux sale (Config.robuxOffer:
-- `kind`, `id` as an order names it; `price`: its cash price). Nothing's added when it isn't.
local function withRobux(view: View, kind: string, id: string, price: number): View
	local _, shown = Config.robuxOffer(player, kind, id)
	if shown then
		view.price = price
		view.robux = shown
		view.buy = function()
			Net.Request:FireServer("RobuxBuy", kind, id)
		end
	end
	return view
end

-- What to ask about `id` (a troll, a gun, a perk, or "Ammo"), or nil when there's nothing to sell.
local function viewFor(id: string, how: string): View?
	local wallet = coins()
	local troll = trollById[id]
	if troll then
		local have = Config.itemCount(player, id)
		if have > 0 then
			return nil
		end
		local best, cheapest = nil, nil
		for _, pack in troll.Packs do
			if have + pack.Count <= Config.trollMax(troll) then
				if not cheapest or pack.Price < cheapest.Price then
					cheapest = pack
				end
				if pack.Price <= wallet and (not best or pack.Count > best.Count) then
					best = pack
				end
			end
		end
		if not cheapest then
			return nil
		end
		local function still(): boolean
			return Config.itemCount(player, id) == 0
		end
		if not best then
			return withOffer({
				question = "Not enough cash.",
				detail = string.format(
					"%s %s %s.",
					Config.trollCount(troll, cheapest.Count),
					if cheapest.Count == 1 then "costs" else "cost",
					Config.money(cheapest.Price)
				),
				picture = Config.IconImages[id],
				model = id,
				still = still,
			}, cheapest.Price, "Buy", id, cheapest.Count)
		end
		local pack = best
		return {
			question = if how == "use"
				then string.format(
					"Out of %s. Buy %d for %s?",
					Config.trollPlural(troll),
					pack.Count,
					Config.money(pack.Price)
				)
				else string.format(
					"Buy %s for %s?",
					Config.trollCount(troll, pack.Count),
					Config.money(pack.Price)
				),
			detail = troll.Description or "",
			picture = Config.IconImages[id],
			model = id,
			send = function()
				Net.Request:FireServer("Buy", id, pack.Count)
			end,
			still = still,
		}
	end
	local gun = Config.Guns[id]
	if gun then
		if Config.has(player, id) then
			return nil
		end
		local function still(): boolean
			return not Config.has(player, id)
		end
		if wallet < gun.Price then
			return withRobux(
				withOffer({
					question = "Not enough cash.",
					detail = string.format("The %s costs %s.", gun.Name, Config.money(gun.Price)),
					picture = Config.IconImages[id],
					model = id,
					still = still,
				}, gun.Price, "BuyGear", id, nil),
				"Gun",
				id,
				gun.Price
			)
		end
		return withRobux({
			question = string.format("Buy the %s for %s?", gun.Name, Config.money(gun.Price)),
			detail = gun.Description or "",
			picture = Config.IconImages[id],
			model = id,
			send = function()
				Net.Request:FireServer("BuyGear", id)
			end,
			still = still,
		}, "Gun", id, gun.Price)
	end
	local perk = Config.PerkById[id]
	if perk then
		if Config.ownsPerk(player, id) then
			return nil
		end
		local function still(): boolean
			return not Config.ownsPerk(player, id)
		end
		if wallet < perk.Price then
			return withRobux(
				withOffer({
					question = "Not enough cash.",
					detail = string.format("The %s costs %s.", perk.Title, Config.money(perk.Price)),
					picture = Config.IconImages[id],
					model = id,
					still = still,
				}, perk.Price, "BuyPerk", id, nil),
				"Perk",
				id,
				perk.Price
			)
		end
		return withRobux({
			question = string.format("Buy the %s for %s?", perk.Name, Config.money(perk.Price)),
			detail = perk.Description,
			picture = Config.IconImages[id],
			model = id,
			send = function()
				Net.Request:FireServer("BuyPerk", id)
			end,
			still = still,
		}, "Perk", id, perk.Price)
	end
	if id == "Ammo" then
		local pack = Config.AmmoPack
		local have = rounds()
		if have + pack.Count > Config.MaxAmmo then
			return nil -- (the server would refuse it: the pockets hold Config.MaxAmmo)
		end
		local function still(): boolean
			return rounds() == have
		end
		if wallet < pack.Price then
			return withRobux(
				withOffer({
					question = "Not enough cash.",
					detail = string.format("%d rounds cost %s.", pack.Count, Config.money(pack.Price)),
					picture = Config.IconImages.Ammo,
					still = still,
				}, pack.Price, "BuyAmmo", nil, nil),
				"Ammo",
				"Pistol",
				pack.Price
			)
		end
		return withRobux({
			question = if have <= 0
				then string.format("Out of rounds. Buy %d for %s?", pack.Count, Config.money(pack.Price))
				else string.format("Buy %d rounds for %s?", pack.Count, Config.money(pack.Price)),
			detail = string.format("For the pistol. Pockets hold %d.", Config.MaxAmmo),
			picture = Config.IconImages.Ammo,
			send = function()
				Net.Request:FireServer("BuyAmmo")
			end,
			still = still,
		}, "Ammo", "Pistol", pack.Price)
	end
	return nil
end

-- The keys beside BUY / NO, for whatever was used last (none on a touch screen).
local function keyHints(): (string, string)
	local last = UserInputService:GetLastInputType()
	if string.find(last.Name, "Gamepad", 1, true) then
		return "A", "B"
	elseif last == Enum.UserInputType.Touch then
		return "", ""
	end
	return "E", "Esc"
end

local function caption(text: string, key: string): string
	if key == "" then
		return text
	end
	return string.format('%s  <font size="12" color="%s">%s</font>', text, MUTED_HEX, key)
end

-- Small screens shrink it; it sits just under the middle of the screen (where a freed mouse
-- turns up, so a stray click lands beside it, not on BUY), clear of the hotbar.
local function fit()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local view = cam.ViewportSize
	local s = math.clamp(math.min((view.X - 32) / W, (view.Y - 120) / cardH), 0.6, 1)
	scale.Scale = s
	local top = math.max(8, math.min(view.Y / 2 + 40, view.Y - 100 - cardH * s))
	panel.Position = UDim2.fromOffset(view.X / 2, top)
end

local function render(view: View)
	local image = view.picture
	local viewed = ItemView.set(picture, if image then nil else view.model)
	picture.Visible = image ~= nil or viewed
	picture.Image = image or ""
	local x = if image or viewed then PAD + PIC + 12 else PAD
	for _, label in { question, detail, balance } do
		label.Position = UDim2.fromOffset(x, label.Position.Y.Offset)
		label.Size = UDim2.new(1, -(x + PAD), 0, label.Size.Y.Offset)
	end
	question.Text = view.question
	detail.Text = view.detail
	balance.Text = "You have " .. Config.money(coins())
	-- The line about it gets the height it needs; the balance, the buttons and the card's foot
	-- follow it down.
	local need = DETAIL_MIN
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(view.detail, DETAIL_SIZE, Theme.Read, Vector2.new(W - x - PAD - 2, 1000))
	end)
	if ok then
		need = math.clamp(math.ceil(bounds.Y * DETAIL_LINE) + 2, DETAIL_MIN, DETAIL_MAX)
	end
	detail.Size = UDim2.new(1, -(x + PAD), 0, need)
	balance.Position = UDim2.fromOffset(x, DETAIL_Y + need + 4)
	cardH = DETAIL_Y + need + 4 + BALANCE_H + 10 + BUTTON_H + PAD
	panel.Size = UDim2.fromOffset(W, cardH)
	local buyKey, noKey = keyHints()
	local half = (W - PAD * 2 - 10) / 2
	local buttonY = cardH - PAD - BUTTON_H
	buyButton.Position = UDim2.fromOffset(PAD, buttonY)
	buyButton.Size = UDim2.fromOffset(half, BUTTON_H)
	buyButton.TextTransparency = 0
	buyButton.AutoButtonColor = true
	robuxButton.Visible = false
	if view.robux and view.buy then
		-- (Config.RobuxBuy: the cash price, the Robux price, NO. The key's on the one it presses:
		-- the cash button with enough cash, the Robux one without, the cash one then dimmed.)
		local each = math.floor((W - PAD * 2 - ROW_GAP * 2 - NO_W) / 2)
		local can = view.send ~= nil
		buyButton.Visible = true
		buyButton.Size = UDim2.fromOffset(each, BUTTON_H)
		buyButton.Text = caption(Config.money(view.price or 0), if can then buyKey else "")
		buyButton.TextTransparency = if can then 0 else 0.5
		buyButton.AutoButtonColor = can
		robuxButton.Visible = true
		robuxButton.Position = UDim2.fromOffset(PAD + each + ROW_GAP, buttonY)
		robuxButton.Size = UDim2.fromOffset(each, BUTTON_H)
		robuxButton.Text = Theme.robuxText(
			view.robux,
			11,
			if can or buyKey == "" then "" else string.format('  <font size="12">%s</font>', buyKey)
		)
		noButton.Text = caption("NO", noKey)
		noButton.TextColor3 = C.Muted
		noButton.Position = UDim2.fromOffset(PAD + (each + ROW_GAP) * 2, buttonY)
		noButton.Size = UDim2.fromOffset(W - PAD * 2 - (each + ROW_GAP) * 2, BUTTON_H)
	elseif view.send then
		buyButton.Visible = true
		buyButton.Text = caption("BUY", buyKey)
		noButton.Text = caption("NO", noKey)
		noButton.TextColor3 = C.Muted
		noButton.Position = UDim2.fromOffset(PAD + half + 10, buttonY)
		noButton.Size = UDim2.fromOffset(half, BUTTON_H)
	elseif view.get then
		-- (The Robux offer: GET and what it costs, wider than OK beside it. No key's named but a
		-- pad's A: a keyboard key doesn't press this one.)
		local wide = math.floor((W - PAD * 2 - 10) * 0.62)
		buyButton.Visible = true
		buyButton.Size = UDim2.fromOffset(wide, BUTTON_H)
		buyButton.Text = caption(
			view.getText or "GET CASH",
			string.format("%d Robux%s", view.getRobux or 0, if buyKey == "A" then "  A" else "")
		)
		noButton.Text = "OK"
		noButton.TextColor3 = C.Text
		noButton.Position = UDim2.fromOffset(PAD + wide + 10, buttonY)
		noButton.Size = UDim2.fromOffset(W - PAD * 2 - 10 - wide, BUTTON_H)
	else
		buyButton.Visible = false
		noButton.Text = "OK"
		noButton.TextColor3 = C.Text
		noButton.Position = UDim2.fromOffset((W - half) / 2, buttonY)
		noButton.Size = UDim2.fromOffset(half, BUTTON_H)
	end
end

function Confirm.isOpen(): boolean
	return current ~= nil
end

-- The id on offer right now (UI/Hotbar marks its square and cycles on from it), or nil.
function Confirm.showing(): string?
	return if current then current.id else nil
end

function Confirm.close()
	if not current then
		return
	end
	current = nil
	closedAt = os.clock()
	panel.Visible = false
	cursor.Visible = false
	ContextActionService:UnbindAction("GigglesConfirm")
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

-- BUY (yes) or NO / OK. `force` skips the moment after it opens when presses don't count.
-- `pressed`: it was the button itself (a click, a tap, a pad's A), not a keyboard key: all the
-- Robux offer's GET answers to.
-- `how` (Config.RobuxBuy's card, a thing on Robux sale): "cash", the cash button's own click: it
-- buys with enough cash, and without it does nothing (it's dimmed, and the card says "Not enough
-- cash."); "robux", the Robux button's: the purchase prompt. With neither (a key, a pad's A): yes
-- is the cash button with enough cash and the Robux one without.
local function answer(yes: boolean, force: boolean?, pressed: boolean?, how: string?)
	local o = current
	if not o or (not force and os.clock() - openedAt < ARM) then
		return
	end
	local robux = false
	if o.view.buy then
		if how == "robux" or (yes and how ~= "cash" and not o.view.send) then
			robux = true
		elseif how == "cash" and not o.view.send then
			return
		end
	elseif how == "robux" then
		return
	end
	Confirm.close()
	local send = o.view.send
	if robux and o.view.buy then
		bought[o.id] = os.clock()
		if deps.Audio then
			deps.Audio.play("Click", { Volume = 0.35, PlaybackSpeed = 0.8 })
		end
		o.view.buy()
	elseif yes and pressed and not send and o.view.get then
		bought[o.id] = os.clock()
		if deps.Audio then
			deps.Audio.play("Click", { Volume = 0.35, PlaybackSpeed = 0.8 })
		end
		o.view.get()
	elseif yes and send then
		bought[o.id] = os.clock()
		if deps.Audio then
			deps.Audio.play("Click", { Volume = 0.35, PlaybackSpeed = 0.8 })
		end
		send()
		if o.onBought then
			task.spawn(o.onBought)
		end
	elseif o.how == "use" then
		snoozed[o.id] = os.clock()
	end
end

local YES_KEYS = {
	[Enum.KeyCode.Return] = true,
	[Enum.KeyCode.KeypadEnter] = true,
	[Enum.KeyCode.E] = true,
	[Enum.KeyCode.ButtonA] = true,
}

local function onKey(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not current then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin then
		answer(YES_KEYS[input.KeyCode] == true, false, input.KeyCode == Enum.KeyCode.ButtonA)
	end
	return Enum.ContextActionResult.Sink
end

-- Ask about `id`: a troll or gun id from Config, or "Ammo" (a box of pistol rounds). `how` is
-- "pick" (its hotbar square) or "use" (clicking with it: a "no" then holds it off for a few
-- seconds). `onBought` runs once BUY's been sent. Returns whether it came up. A new offer while
-- one's up replaces it.
function Confirm.offer(id: string, how: string, onBought: (() -> ())?): boolean
	local t = os.clock()
	if blocked() or (bought[id] and t - bought[id] < PENDING) then
		return false
	end
	if not current and t - closedAt < REOPEN then
		return false
	end
	if how == "use" and snoozed[id] and t - snoozed[id] < SNOOZE then
		return false
	end
	if current and current.id == id then
		return true -- (already asking)
	end
	local view = viewFor(id, how)
	if not view then
		return false
	end
	current = { id = id, how = how, view = view, onBought = onBought }
	openedAt = t
	render(view)
	fit()
	panel.Visible = true
	cursor.Visible = true
	ContextActionService:BindActionAtPriority(
		"GigglesConfirm",
		onKey,
		false,
		4000, -- (over the hiding spot's E, crouch's B and jump's A)
		Enum.KeyCode.Return,
		Enum.KeyCode.KeypadEnter,
		Enum.KeyCode.E,
		Enum.KeyCode.ButtonA,
		Enum.KeyCode.Escape,
		Enum.KeyCode.Backspace,
		Enum.KeyCode.ButtonB
	)
	if not watch then
		-- Put away the moment it no longer fits: a cutscene, hiding, caught, another panel, or
		-- nothing left to sell. The balance follows the coins meanwhile.
		watch = RunService.Heartbeat:Connect(function()
			local o = current
			if not o then
				return
			end
			if blocked() or not o.view.still() then
				Confirm.close()
				return
			end
			local text = "You have " .. Config.money(coins())
			if balance.Text ~= text then
				balance.Text = text
			end
		end)
	end
	return true
end

-- deps: { Audio, blocked: () -> boolean (another panel's up) }
function Confirm.init(dependencies)
	deps = dependencies or {}
	gui = Theme.screen("Confirm", 13)
	panel = Theme.panel({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(W, cardH),
		Visible = false,
		Parent = gui,
	})
	scale = Theme.new("UIScale", { Parent = panel })
	picture = Theme.new("ImageLabel", {
		Position = UDim2.fromOffset(PAD, PAD + 2),
		Size = UDim2.fromOffset(PIC, PIC),
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Visible = false,
		Parent = panel,
	})
	local function text(y: number, height: number, props: { [string]: any }): TextLabel
		local label = Theme.label({
			Position = UDim2.fromOffset(PAD, y),
			Size = UDim2.new(1, -PAD * 2, 0, height),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = "",
			Parent = panel,
		})
		for k, v in props do
			(label :: any)[k] = v
		end
		return label
	end
	question = text(PAD, 42, { Font = Theme.Bold, TextSize = 17, TextColor3 = C.Text })
	detail = Theme.reading({
		Position = UDim2.fromOffset(PAD, DETAIL_Y),
		Size = UDim2.new(1, -PAD * 2, 0, DETAIL_MIN),
		TextSize = DETAIL_SIZE,
		LineHeight = DETAIL_LINE,
		TextTransparency = 0.1,
		Text = "",
		Parent = panel,
	})
	balance = text(DETAIL_Y + DETAIL_MIN + 4, BALANCE_H, { Font = Theme.Bold, TextSize = 13, TextColor3 = GOLD })
	buyButton = Theme.button({
		Position = UDim2.fromOffset(PAD, cardH - PAD - BUTTON_H),
		Size = UDim2.fromOffset((W - PAD * 2 - 10) / 2, BUTTON_H),
		BackgroundColor3 = BUY_BACK,
		RichText = true,
		TextSize = 16,
		Text = "BUY",
		Parent = panel,
	})
	noButton = Theme.button({
		Position = UDim2.fromOffset(PAD + (W - PAD * 2 - 10) / 2 + 10, cardH - PAD - BUTTON_H),
		Size = UDim2.fromOffset((W - PAD * 2 - 10) / 2, BUTTON_H),
		RichText = true,
		TextSize = 16,
		TextColor3 = C.Muted,
		Text = "NO",
		Parent = panel,
	})
	robuxButton = Theme.robuxButton({
		Position = UDim2.fromOffset(PAD, cardH - PAD - BUTTON_H),
		Size = UDim2.fromOffset((W - PAD * 2 - 10) / 2, BUTTON_H),
		TextSize = 16,
		Visible = false,
		Parent = panel,
	})
	buyButton.Activated:Connect(function()
		answer(true, false, true, "cash")
	end)
	robuxButton.Activated:Connect(function()
		answer(true, false, true, "robux")
	end)
	-- (a test's hand on the card's first button, the server's debug `career hotbarkey confirm`;
	-- `confirm-robux`: on its Robux button; `confirm-key`: Enter)
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "HotbarKey" and a == "confirm" then
			answer(true, true, true, "cash")
		elseif kind == "HotbarKey" and a == "confirm-robux" then
			answer(true, true, true, "robux")
		elseif kind == "HotbarKey" and a == "confirm-key" then
			answer(true, true, false)
		end
	end)
	noButton.Activated:Connect(function()
		answer(false)
	end)
	-- A visible Modal button frees the mouse from first-person lock while it's up.
	cursor = Theme.new("TextButton", {
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = "",
		Modal = true,
		Visible = false,
		Parent = gui,
	})
	-- (Escape opens the Roblox menu, which may never pass the key on: that's a no as well.)
	GuiService.MenuOpened:Connect(function()
		answer(false, true)
	end)
end

return Confirm
