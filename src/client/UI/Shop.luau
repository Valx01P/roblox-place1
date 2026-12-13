-- The Troll Shop window (T): rows of gear on top (Config.Gear: the pistol, bought once and kept,
-- server/Gun, and its box of rounds, Config.AmmoPack), then the trolls (and the gear listed with
-- them: the AK-47), what you own, and buy buttons, all paid in coins.
-- Bought charges go on your hotbar after your items (UI/Hotbar); the server checks every
-- purchase (server/Trolls). A "get coins" row for Robux appears only once Config.CoinPacks has
-- real Developer Product ids.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local Shop = {}

local player = Players.LocalPlayer
local C = Theme.Colors
local PINK = Color3.fromRGB(255, 120, 230)
local BUY = Color3.fromRGB(90, 30, 90)
local BROKE = Color3.fromRGB(36, 30, 36)
local GEAR_TEXT = Color3.fromRGB(225, 196, 140)
local GEAR_STROKE = Color3.fromRGB(110, 88, 48)
local GEAR_BUY = Color3.fromRGB(78, 58, 26)
local GEAR_ROW = 90 -- a gear card's height: one row per piece of gear, and one for the rounds
local topGear, trollGear = {}, {}
for _, gear in Config.Gear do
	table.insert(if gear.Troll then trollGear else topGear, gear)
end
local WIDTH, HEIGHT = 680, 450 + (#topGear + 1) * (GEAR_ROW + 8) -- (the troll cards keep their room)

local window: Frame
local windowScale: UIScale
local coinLabel: TextLabel
local refreshers: { () -> () } = {}

local function coins(): number
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins") :: IntValue?
	return if c then c.Value else 0
end

local function refresh()
	coinLabel.Text = Config.money(coins())
	for _, fn in refreshers do
		fn()
	end
end

function Shop.toggle()
	-- (Never in a Career round: it orders at the base computer. This window isn't wired in today.)
	if not window.Visible and CareerShared.inRound(player) then
		return
	end
	window.Visible = not window.Visible
	if window.Visible then
		-- Shrink to fit a small screen (a phone, a narrow Studio window).
		local cam = workspace.CurrentCamera
		if cam then
			local view = cam.ViewportSize
			windowScale.Scale = math.clamp(math.min((view.X - 24) / WIDTH, (view.Y - 24) / HEIGHT), 0.5, 1)
		end
		refresh()
	end
end

function Shop.isOpen(): boolean
	return window ~= nil and window.Visible
end

-- An item's picture (Config.IconImages) at `size`; with none, its own model (UI/ItemView); with
-- neither, its emoji.
local function picture(id: string, emoji: string, parent: Instance, props: { [string]: any })
	local image = Config.IconImages[id]
	local base
	if image then
		base = Theme.new("ImageLabel", {
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Fit,
			Image = image,
			Parent = parent,
		})
	elseif ItemView.has(id) then
		base = Theme.new("Frame", { BackgroundTransparency = 1, Parent = parent })
		ItemView.set(base, id)
	else
		base = Theme.label({ TextSize = 32, Text = emoji, Parent = parent })
	end
	for k, v in props do
		(base :: any)[k] = v
	end
	return base
end

local function card(troll, parent: Instance)
	local box = Theme.new("Frame", { BackgroundColor3 = C.PanelLight, BorderSizePixel = 0, Parent = parent })
	Theme.corner(box, 8)
	Theme.stroke(box, Color3.fromRGB(90, 40, 90))
	Theme.padding(box, 10)
	picture(troll.Id, troll.Icon, box, { Size = UDim2.fromOffset(40, 40) })
	Theme.label({
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(1, -46, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextSize = 17, -- (four cards across: "Jumpscare" has to fit)
		Text = troll.Title,
		Parent = box,
	})
	local owned = Theme.label({
		Position = UDim2.fromOffset(46, 21),
		Size = UDim2.new(1, -46, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = "",
		Parent = box,
	})
	local packs = #troll.Packs
	local buttonsHeight = packs * 40
	Theme.label({
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 1, -(56 + buttonsHeight)),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 15,
		TextColor3 = C.Muted,
		Text = troll.Description,
		Parent = box,
	})
	local buttons = {}
	for i, pack in troll.Packs do
		local b = Theme.button({
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -(packs - i) * 40),
			Size = UDim2.new(1, 0, 0, 34),
			Text = string.format("BUY %d   %s", pack.Count, Config.money(pack.Price)),
			TextSize = 16,
			BackgroundColor3 = BUY,
			Parent = box,
		})
		b.MouseButton1Click:Connect(function()
			Net.Request:FireServer("Buy", troll.Id, pack.Count) -- the server says if you're short
		end)
		buttons[pack] = b
	end
	local function update()
		local have = Config.itemCount(player, troll.Id)
		owned.Text = if have > 0 then string.format("You have %d", have) else "None yet"
		owned.TextColor3 = if have > 0 then Color3.fromRGB(255, 160, 210) else C.Muted
		local wallet = coins()
		for pack, b in buttons do
			local can = wallet >= pack.Price and have + pack.Count <= Config.TrollMaxCharges
			b.BackgroundColor3 = if can then BUY else BROKE
			b.TextColor3 = if can then C.Text else C.Muted
			b.AutoButtonColor = can
		end
	end
	player:GetAttributeChangedSignal(Config.trollAttr(troll.Id)):Connect(update)
	table.insert(refreshers, update)
end

-- Gear: one wide card per piece, bought once and kept (OWNED from then on). The rounds the guns
-- share aren't sold: the card just says how many you're carrying.
local function gearCard(gear, parent: Instance, y: number)
	local box = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, GEAR_ROW),
		BackgroundColor3 = C.PanelLight,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Theme.corner(box, 8)
	Theme.stroke(box, GEAR_STROKE)
	Theme.padding(box, 10)
	picture(gear.Id, gear.Icon, box, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(40, 40),
	})
	Theme.label({
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(1, -196, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextSize = 19,
		TextColor3 = GEAR_TEXT,
		Text = gear.Title,
		Parent = box,
	})
	Theme.label({
		Position = UDim2.fromOffset(48, 22),
		Size = UDim2.new(1, -196, 1, -22),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = gear.Description,
		Parent = box,
	})
	local status = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(140, 18),
		Font = Theme.Bold,
		TextSize = 13,
		TextColor3 = C.Muted,
		Text = "",
		Parent = box,
	})
	local button = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(140, 34),
		Text = "",
		TextSize = 16,
		BackgroundColor3 = GEAR_BUY,
		Parent = box,
	})
	local function owned(): boolean
		return Config.has(player, gear.Id)
	end
	button.MouseButton1Click:Connect(function()
		if not owned() then
			Net.Request:FireServer("BuyGear", gear.Id) -- the server says if you're short
		end
	end)
	local function update()
		local have = owned()
		local ammo = player:GetAttribute(Config.AmmoAttr)
		ammo = if typeof(ammo) == "number" then ammo else 0
		if have then
			status.Text = string.format("%d / %d rounds", ammo, Config.MaxAmmo)
		else
			status.Text = if ammo > 0 then string.format("%d rounds waiting", ammo) else "Yours for good"
		end
		status.TextColor3 = if have then GEAR_TEXT else C.Muted
		local can = not have and coins() >= gear.Price
		button.Text = if have then "OWNED" else "BUY   " .. Config.money(gear.Price)
		button.BackgroundColor3 = if can then GEAR_BUY else BROKE
		button.TextColor3 = if can then C.Text elseif have then GEAR_TEXT else C.Muted
		button.AutoButtonColor = can
	end
	player:GetAttributeChangedSignal(Config.gearAttr(gear.Id)):Connect(update)
	player:GetAttributeChangedSignal(Config.AmmoAttr):Connect(update)
	table.insert(refreshers, update)
end

-- Gear listed with the trolls (the AK-47): a troll-sized card, but bought once and kept.
local function trollGearCard(gear, parent: Instance)
	local box = Theme.new("Frame", { BackgroundColor3 = C.PanelLight, BorderSizePixel = 0, Parent = parent })
	Theme.corner(box, 8)
	Theme.stroke(box, GEAR_STROKE)
	Theme.padding(box, 10)
	picture(gear.Id, gear.Icon, box, { Size = UDim2.fromOffset(40, 40) })
	Theme.label({
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.new(1, -46, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextSize = 17, -- (four cards across: "Jumpscare" has to fit)
		TextColor3 = GEAR_TEXT,
		Text = gear.Title,
		Parent = box,
	})
	local status = Theme.label({
		Position = UDim2.fromOffset(46, 21),
		Size = UDim2.new(1, -46, 0, 18),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextScaled = true, -- (one line in a narrow card)
		TextColor3 = C.Muted,
		Text = "",
		Parent = box,
	})
	Theme.label({
		Position = UDim2.fromOffset(0, 48),
		Size = UDim2.new(1, 0, 1, -96),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 15,
		TextColor3 = C.Muted,
		Text = gear.Description,
		Parent = box,
	})
	local button = Theme.button({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 34),
		Text = "",
		TextSize = 16,
		BackgroundColor3 = GEAR_BUY,
		Parent = box,
	})
	button.MouseButton1Click:Connect(function()
		if not Config.has(player, gear.Id) then
			Net.Request:FireServer("BuyGear", gear.Id) -- the server says if you're short
		end
	end)
	local function update()
		local have = Config.has(player, gear.Id)
		status.Text = if have then "Never runs dry" else "Yours for good"
		status.TextColor3 = if have then GEAR_TEXT else C.Muted
		local can = not have and coins() >= gear.Price
		button.Text = if have then "OWNED" else "BUY   " .. Config.money(gear.Price)
		button.BackgroundColor3 = if can then GEAR_BUY else BROKE
		button.TextColor3 = if can then C.Text elseif have then GEAR_TEXT else C.Muted
		button.AutoButtonColor = can
	end
	player:GetAttributeChangedSignal(Config.gearAttr(gear.Id)):Connect(update)
	table.insert(refreshers, update)
end

-- The pistol's rounds (Config.AmmoPack), a gear-row card of their own.
local function ammoCard(parent: Instance, y: number)
	local pack = Config.AmmoPack
	local box = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.new(1, 0, 0, GEAR_ROW),
		BackgroundColor3 = C.PanelLight,
		BorderSizePixel = 0,
		Parent = parent,
	})
	Theme.corner(box, 8)
	Theme.stroke(box, GEAR_STROKE)
	Theme.padding(box, 10)
	picture("Ammo", "📦", box, {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(40, 40),
	})
	Theme.label({
		Position = UDim2.fromOffset(48, 0),
		Size = UDim2.new(1, -196, 0, 22),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Bold,
		TextSize = 19,
		TextColor3 = GEAR_TEXT,
		Text = "Box of rounds",
		Parent = box,
	})
	Theme.label({
		Position = UDim2.fromOffset(48, 22),
		Size = UDim2.new(1, -196, 1, -22),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = string.format("%d pistol rounds. Your pockets hold %d.", pack.Count, Config.MaxAmmo),
		Parent = box,
	})
	local status = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(140, 18),
		Font = Theme.Bold,
		TextSize = 13,
		TextColor3 = GEAR_TEXT,
		Text = "",
		Parent = box,
	})
	local button = Theme.button({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.fromOffset(140, 34),
		Text = string.format("BUY %d   %s", pack.Count, Config.money(pack.Price)),
		TextSize = 16,
		BackgroundColor3 = GEAR_BUY,
		Parent = box,
	})
	local function ammo(): number
		local v = player:GetAttribute(Config.AmmoAttr)
		return if typeof(v) == "number" then v else 0
	end
	button.MouseButton1Click:Connect(function()
		Net.Request:FireServer("BuyAmmo") -- the server says if you're short or full
	end)
	local function update()
		status.Text = string.format("%d / %d rounds", ammo(), Config.MaxAmmo)
		local can = coins() >= pack.Price and ammo() + pack.Count <= Config.MaxAmmo
		button.BackgroundColor3 = if can then GEAR_BUY else BROKE
		button.TextColor3 = if can then C.Text else C.Muted
		button.AutoButtonColor = can
	end
	player:GetAttributeChangedSignal(Config.AmmoAttr):Connect(update)
	table.insert(refreshers, update)
end

-- Robux → coins: hidden until a pack has a real product id (server/Trolls.processReceipt).
local function coinPacks(parent: Instance): boolean
	local live = {}
	for _, pack in Config.CoinPacks do
		if pack.ProductId ~= 0 then
			table.insert(live, pack)
		end
	end
	if #live == 0 then
		return false
	end
	local row = Theme.new("Frame", {
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.5, 0, 0, 26),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, 6),
		Parent = row,
	})
	for _, pack in live do
		local b = Theme.button({
			Size = UDim2.fromOffset(110, 26),
			Text = "+" .. Config.money(pack.Coins),
			TextSize = 14,
			BackgroundColor3 = Color3.fromRGB(60, 50, 20),
			Parent = row,
		})
		b.MouseButton1Click:Connect(function()
			MarketplaceService:PromptProductPurchase(player, pack.ProductId)
		end)
	end
	return true
end

function Shop.init()
	local gui = Theme.screen("Shop", 5)
	window = Theme.panel({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		Visible = false,
		Parent = gui,
	})
	windowScale = Theme.new("UIScale", { Parent = window })
	Theme.padding(window, 14)
	Theme.label({
		Size = UDim2.new(0.6, 0, 0, 40),
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Theme.Title,
		TextSize = 38,
		TextColor3 = PINK,
		Text = "TROLL SHOP",
		Parent = window,
	})
	coinLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -46, 0, 2),
		Size = UDim2.fromOffset(160, 34),
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Theme.Bold,
		TextSize = 22,
		TextColor3 = C.Coin,
		Text = "$0",
		Parent = window,
	})
	local close = Theme.button({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(36, 36),
		Text = "X",
		Parent = window,
	})
	-- A visible Modal button frees the mouse from first-person lock while the shop is open.
	close.Modal = true
	close.MouseButton1Click:Connect(Shop.toggle)
	Theme.label({
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 0, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextSize = 15,
		TextColor3 = C.Muted,
		Text = "Gear is yours for good. Trolls go on your hotbar:\n"
			.. "press its number (1-0; Q turns the page), click to use. Each use spends one.",
		Parent = window,
	})

	for i, gear in topGear do
		gearCard(gear, window, 84 + (i - 1) * (GEAR_ROW + 8))
	end
	ammoCard(window, 84 + #topGear * (GEAR_ROW + 8))
	local top = 84 + (#topGear + 1) * (GEAR_ROW + 8) + 2
	local grid = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.new(1, 0, 1, -(top + 32)),
		BackgroundTransparency = 1,
		Parent = window,
	})
	local count = math.max(1, #Config.Shop + #trollGear)
	Theme.new("UIGridLayout", {
		-- (Each cell gives up its share of the gaps, or the last card wraps to a new row.)
		CellSize = UDim2.new(1 / count, -math.ceil(12 * (count - 1) / count), 1, 0),
		CellPadding = UDim2.fromOffset(12, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	for _, troll in Config.Shop do
		card(troll, grid)
	end
	for _, gear in trollGear do
		trollGearCard(gear, grid)
	end

	local footer = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		Parent = window,
	})
	local note = Theme.label({
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = "Survive nights to earn cash. Trolls only reach nearby friends.",
		Parent = footer,
	})
	if coinPacks(footer) then
		note.Size = UDim2.fromScale(0.5, 1)
		note.TextScaled = true
	end

	task.spawn(function()
		local ls = player:WaitForChild("leaderstats", 30)
		local c = ls and ls:WaitForChild("Coins", 10) :: IntValue?
		if c then
			c.Changed:Connect(refresh)
			refresh()
		end
	end)
	refresh()
end

return Shop
