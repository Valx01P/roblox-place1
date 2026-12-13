-- ModuleScript → Client.Nights.Career.Session
-- The career mode's session on screen (docs/CAREER.md, part A; server Career/Session):
--   • the clock, small at the top: "11:40 PM" on a job, with what's in your bag and the truck
--     under it; at base, "Leaving in 6" once someone's picked a job
--   • the black fades out to a job and home at 7 AM ("CareerFade"), the truck's engine under them
--   • the job picker (the board in the truck, "CareerJobs"): a quiet panel, the cursor free
--   • the shop computer on the desk by the site office ("CareerShop"): the camera eases onto its
--     screen and the store opens as a website in a browser window (each section a list on the
--     left, the picked item's page on the right: picture, line, price, ORDER), UPGRADES (levels), GEAR
--     (Shared.Nights.Career.Gear: a tool or a pack, the flashlight / bat again once lost; each
--     tool's, the flashlight's and the bat's "Bring tonight" box), WEAPONS (the game's guns, the
--     gun lights and rounds; an owned gun's "Bring tonight" box) and PRANKS (the trolls); see "The
--     shop computer" below. The only place a Career round sells anything (UI/Hotbar and UI/Confirm
--     sell nothing there). What's brought is the kit and takes no loot room; the footer gives the
--     loot bag's slots (Shared.bagSize).
--   • base camp by day (you come back at dawn: an area with the DAY sky and BASE_GRADE, the
--     town's woods backdrop hidden meanwhile; no crickets: client Career/World's birdsong) and the
--     inside of the truck
-- Everything here is inert unless GameState.Mode == "Career".

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Session = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local C = Theme.Colors
local OFF = Color3.fromRGB(232, 224, 210)
local MUTED = Color3.fromRGB(170, 160, 146)
local DAWN = Color3.fromRGB(236, 196, 150)

local function here(): boolean
	local ph = gs:GetAttribute("Phase")
	local status = player:GetAttribute("Status")
	return gs:GetAttribute("Mode") == "Career"
		and (ph == "Playing" or ph == "Intro")
		and status ~= nil
		and status ~= "Lobby"
end

local function alive(): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return player:GetAttribute("Status") == "Alive" and h ~= nil and h.Health > 0
end

local function myRoot(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local commas = Config.money -- ("$1,250": every amount here is money)

local function clockText(minutes: number): string
	local m = math.floor(minutes) % 1440
	local h = m // 60
	local h12 = h % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, m % 60, if h < 12 then "AM" else "PM")
end

local function truckModel(): Model?
	local t = CollectionService:GetTagged("CareerTruck")[1]
	return if t and t:IsA("Model") then t else nil
end

local function bagValue(): number?
	local raw = player:GetAttribute("Bag")
	if typeof(raw) ~= "string" or raw == "" then
		return nil
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(list) ~= "table" then
		return nil
	end
	local v = 0
	for _, it in list do
		v += tonumber(typeof(it) == "table" and it.value) or 0
	end
	return v
end

local function click()
	if ctx and ctx.Audio then
		ctx.Audio.play("Click", { Volume = 0.4, PlaybackSpeed = 1.1 })
	end
end

local function send(action: string, ...)
	Net.Request:FireServer(action, ...)
end

-- The clock --------------------------------------------------------------------------------------

local hud: ScreenGui
local clockLabel: TextLabel
local subLabel: TextLabel

local function updateClock()
	local show = here() and not player:GetAttribute("InCutscene")
	local phase = gs:GetAttribute("CareerPhase")
	local main, sub = "", ""
	if show and phase == "Heist" then
		local m = gs:GetAttribute("CareerClock") or Config.Career.StartClock
		main = clockText(m)
		-- (Warmer as the sky greys: from 5 AM on.)
		local untilDawn = (Config.Career.EndClock - m) % 1440
		clockLabel.TextColor3 = if untilDawn <= 120 then OFF:Lerp(DAWN, 1 - untilDawn / 120) else OFF
		local parts = {}
		local bag = bagValue()
		if bag and bag > 0 then
			table.insert(parts, "Bag " .. commas(bag))
		end
		local t = truckModel()
		local tv = t and tonumber(t:GetAttribute("StoredValue"))
		if tv and tv > 0 then
			table.insert(parts, "Truck " .. commas(tv))
		end
		sub = table.concat(parts, "  ·  ")
	elseif show and phase == "Base" then
		local departs = gs:GetAttribute("CareerDeparts") or 0
		local left = departs - workspace:GetServerTimeNow()
		if departs > 0 and left > 0 then
			main = string.format("Leaving in %d", math.ceil(left))
			clockLabel.TextColor3 = OFF
		end
	end
	clockLabel.Text = main
	clockLabel.Visible = main ~= ""
	subLabel.Text = sub
	subLabel.Visible = main ~= "" and sub ~= ""
end

-- Fades --------------------------------------------------------------------------------------------

local fadeGui: ScreenGui
local fadeFrame: Frame
local fadeTitle: TextLabel
local fadeSub: TextLabel
local fadeSerial = 0

local function fade(opts: { [string]: any })
	fadeSerial += 1
	local my = fadeSerial
	local t = math.clamp(tonumber(opts.t) or 0.8, 0.1, 3)
	local hold = math.clamp(tonumber(opts.hold) or 3, 0, 12)
	fadeTitle.Text = tostring(opts.title or "")
	fadeSub.Text = tostring(opts.sub or "")
	fadeFrame.Visible = true
	Theme.tween(fadeFrame, t, { BackgroundTransparency = 0 })
	local engine: Sound? = nil
	if typeof(opts.sound) == "string" and ctx and ctx.Audio then
		engine = ctx.Audio.loop(opts.sound, { Volume = 0 })
		if engine then
			Theme.tween(engine, t + 0.6, { Volume = 0.42 })
		end
	end
	task.delay(t * 0.6, function()
		if my == fadeSerial then
			Theme.tween(fadeTitle, 0.7, { TextTransparency = 0 })
			Theme.tween(fadeSub, 0.9, { TextTransparency = 0.15 })
		end
	end)
	task.delay(t + hold, function()
		if engine then
			Theme.tween(engine, 1.4, { Volume = 0 })
			task.delay(1.5, function()
				(engine :: Sound):Destroy()
			end)
		end
		if my ~= fadeSerial then
			return
		end
		Theme.tween(fadeTitle, 0.5, { TextTransparency = 1 })
		Theme.tween(fadeSub, 0.5, { TextTransparency = 1 })
		Theme.tween(fadeFrame, 1.1, { BackgroundTransparency = 1 })
		task.delay(1.2, function()
			if my == fadeSerial then
				fadeFrame.Visible = false
			end
		end)
	end)
end

-- Panels (the job picker; the shop computer's store is further down) -----------------------------

local panelGui: ScreenGui
local jobsPanel: Frame
local openPanel: Frame? = nil
local openNear: (() -> BasePart?)? = nil
local shopRefresh: { () -> () } = {}

local function closePanel()
	if not openPanel then
		return
	end
	openPanel.Visible = false
	openPanel = nil
	openNear = nil
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(false)
	end
end

local function openPanelFor(panel: Frame, near: () -> BasePart?)
	if openPanel == panel then
		closePanel() -- (E at the board again: closes it)
		return
	end
	closePanel()
	openPanel = panel
	openNear = near
	-- (Smaller to fit a small screen.)
	local cam = workspace.CurrentCamera
	local scale = panel:FindFirstChildOfClass("UIScale") or Theme.new("UIScale", { Parent = panel })
	if cam then
		local vp, size = cam.ViewportSize, panel.Size
		scale.Scale = math.clamp(math.min((vp.X - 32) / size.X.Offset, (vp.Y - 32) / size.Y.Offset), 0.5, 1)
	end
	panel.Visible = true
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(true)
	end
end

local function heading(parent: Instance, text: string, order: number)
	Theme.label({
		Size = UDim2.new(1, 0, 0, 34),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = text,
		LayoutOrder = order,
		Parent = parent,
	})
end

local function quietButton(parent: Instance, text: string, props: { [string]: any }?): TextButton
	local b = Theme.button({
		Size = UDim2.fromOffset(140, 34),
		Font = Theme.Title,
		TextSize = 18,
		Text = text,
		BackgroundColor3 = C.PanelLight,
		Parent = parent,
	})
	for k, v in props or {} do
		(b :: any)[k] = v
	end
	return b
end

local function list(parent: Instance, pad: number)
	Theme.new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, pad),
		Parent = parent,
	})
end

local function buildJobs()
	local n = #Shared.Heists
	jobsPanel = Theme.panel({
		Name = "Jobs",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(520, 120 + n * 118),
		Visible = false,
		Parent = panelGui,
	})
	Theme.padding(jobsPanel, 18)
	list(jobsPanel, 10)
	heading(jobsPanel, "PICK A JOB", 1)
	for i, h in Shared.Heists do
		local card = Theme.new("Frame", {
			Size = UDim2.new(1, 0, 0, 106),
			BackgroundColor3 = C.PanelLight,
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			LayoutOrder = 10 + i,
			Parent = jobsPanel,
		})
		Theme.corner(card, 8)
		Theme.padding(card, 12)
		Theme.label({
			Size = UDim2.new(1, -160, 0, 26),
			Font = Theme.Title,
			TextSize = 22,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = string.upper(h.name),
			Parent = card,
		})
		Theme.label({
			Position = UDim2.fromOffset(0, 30),
			Size = UDim2.new(1, -160, 0, 50),
			Font = Theme.Body,
			TextSize = 15,
			TextColor3 = MUTED,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = h.blurb .. "\n" .. (h.note or ""),
			Parent = card,
		})
		local go = quietButton(card, "TAKE THE JOB", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
		})
		go.MouseButton1Click:Connect(function()
			click()
			send("Drive", { career = "Pick", id = h.id })
			closePanel()
		end)
	end
	local close = quietButton(jobsPanel, "NOT NOW", { LayoutOrder = 99, Modal = true })
	close.MouseButton1Click:Connect(function()
		click()
		closePanel()
	end)
end

local function coins(): number
	local ls = player:FindFirstChild("leaderstats")
	local c = ls and ls:FindFirstChild("Coins") :: IntValue?
	return if c then c.Value else 0
end

-- The shop computer ---------------------------------------------------------------------------------
-- The truck's workbench computer (server Career/Base "ShopScreen", its prompt "Use computer"; you sit
-- on the stool before it, server Session; base only): the camera eases onto the screen and the store opens as a site in a browser window. Its sections are the
-- old board's: UPGRADES, GEAR (Shared.Nights.Career.Gear), WEAPONS (the game's guns, the gun
-- lights and rounds) and PRANKS (the trolls sold in a Career round, Config.Shop's packs). Each is
-- a list on the left (a thumbnail, the name, a status line, the price) and the picked item's page
-- on the right: its picture large, the line about it, the status, the price and ORDER: "Drive"
-- { career = "Upgrade" | "Gear" | "Gun" | "Perk" | "Ammo" | "Prank" } (server Career/Upgrades: the
-- only place a Career round sells anything). An order is one of the thing, into your kit (no
-- loot room: the footer gives the loot bag's own slots). An owned tool's page has its "Bring
-- tonight" box (dropped on a job and not picked up, its page says it's on the floor). The server
-- holds AtComputer while you're on it (client Controls.inScene: clicks don't reach the torch or the
-- hotbar); LOG OFF, Esc, walking off, going down or leaving the base closes it ("LogOff").

local SITE = "LATE SHIFT SUPPLY"
local HOST = "lateshift-supply.example"
local SECTIONS = { "UPGRADES", "GEAR", "WEAPONS", "PRANKS" }
local LIST_W = 350 -- (the section's list on the left; the picked item's page fills the rest)
local ROW_H = 66
local CHROME = Color3.fromRGB(32, 32, 36)
local ADDRESS = Color3.fromRGB(24, 24, 27)
local PAGE = Color3.fromRGB(17, 16, 18)
local PICTURE = Color3.fromRGB(10, 10, 12)
local STORE_W, STORE_H = 1000, 680

-- An item: its row in its section's list, and its page on the right (shown while it's picked).
type Entry = { section: string, order: number, name: string, row: TextButton, page: Frame }

local storeGui: ScreenGui
local store: CanvasGroup
local storeScale: UIScale
local urlLabel: TextLabel
local toast: TextLabel
local footLabel: TextLabel
local pages: Frame -- (the right side: every item's page, the picked one shown)
local sectionLists: { [string]: ScrollingFrame } = {}
local sectionButtons: { [string]: TextButton } = {}
local entries: { Entry } = {}
local picked: { [string]: Entry } = {} -- (each section's picked item: its first till you pick)
local shownSection = "UPGRADES"
local atComputer = false
local computerSerial = 0
local standAt: Vector3? = nil
local openedAt = 0 -- (os.clock: the computer opened; the stool move settles in the first moments)
local satDown = false -- (on the stool since: standing up off it logs you off)
local camFrom: CFrame? = nil
local toastSerial = 0
local closeComputer: () -> () -- (below)

local function findScreen(): BasePart?
	local map = workspace:FindFirstChild("Map")
	local root = map and map:FindFirstChild("Career")
	local s = root and root:FindFirstChild("ShopScreen", true)
	return if s and s:IsA("BasePart") then s else nil
end

local function computerPrompt(): ProximityPrompt?
	local s = findScreen()
	local holder = s and s.Parent and s.Parent:FindFirstChild("ComputerPrompt")
	return holder and holder:FindFirstChildOfClass("ProximityPrompt")
end

local function slug(text: string): string
	local s = string.gsub(string.lower(text), "[^%w]+", "-")
	s = string.gsub(s, "^%-+", "")
	return (string.gsub(s, "%-+$", ""))
end

-- A row on the left: the picked one lit, a thin line down its edge (the one under the mouse half lit).
local hovered: Entry? = nil
local function styleRow(e: Entry, on: boolean)
	e.row.BackgroundTransparency = if on then 0.05 elseif e == hovered then 0.3 else 0.55
	local line = e.row:FindFirstChild("Line") :: Frame?
	if line then
		line.Visible = on
	end
end

-- The shown section's picked item on the right: its first listed till you pick another (or once
-- the picked one's gone from the list: a prank that can't be used here). The address bar follows.
local function showPicked()
	local cur = picked[shownSection]
	if not cur or not cur.row.Visible then
		cur = nil
		for _, e in entries do
			if e.section == shownSection and e.row.Visible and (not cur or e.order < cur.order) then
				cur = e
			end
		end
		picked[shownSection] = cur :: any
	end
	for _, e in entries do
		local on = e == picked[e.section]
		styleRow(e, on)
		e.page.Visible = on and e.section == shownSection
	end
	urlLabel.Text = string.format(
		'<font color="#7c766c">https://</font>%s<font color="#7c766c">/%s%s</font>',
		HOST,
		string.lower(shownSection),
		if cur then "/" .. slug(cur.name) else ""
	)
end

local function showSection(name: string)
	shownSection = name
	for n, f in sectionLists do
		f.Visible = n == name
	end
	for n, b in sectionButtons do
		local on = n == name
		b.TextColor3 = if on then OFF else MUTED
		local line = b:FindFirstChild("Line") :: Frame?
		if line then
			line.Visible = on
		end
	end
	showPicked()
end

local function showToast(text: string)
	toastSerial += 1
	local my = toastSerial
	toast.Text = text
	toast.TextTransparency = 1
	Theme.tween(toast, 0.25, { TextTransparency = 0 })
	task.delay(2.6, function()
		if my == toastSerial then
			Theme.tween(toast, 0.6, { TextTransparency = 1 })
		end
	end)
end

-- Ordered: "Order placed" once the money's gone (the server's own line says why if it doesn't).
local function ordered(name: string, send_: () -> ())
	local before = coins()
	send_()
	task.spawn(function()
		local t = os.clock()
		while os.clock() - t < 2.5 do
			task.wait(0.1)
			if coins() < before then
				showToast("Order placed · " .. name)
				return
			end
		end
	end)
end

local function setButton(b: TextButton, text: string, live: boolean)
	b.Text = text
	b.Active = live
	b.AutoButtonColor = live
	b.TextTransparency = if live then 0 else 0.5
end

-- ORDER (or what stands in for it: OWNED, MAXED, FULL...). The price goes on the button's
-- attributes for the page's till and the row to show.
local function orderButton(b: TextButton, price: number?, label: string?, count: number?)
	b:SetAttribute("Price", price)
	b:SetAttribute("Count", count)
	b:SetAttribute("State", if price then nil else label or "SOLD OUT")
	if not price then
		setButton(b, label or "SOLD OUT", false)
		return
	end
	setButton(b, if count then string.format("ORDER %d", count) else "ORDER", coins() >= price)
end

local function titleCase(text: string): string
	local lower = string.lower(text)
	return string.upper(string.sub(lower, 1, 1)) .. string.sub(lower, 2)
end

-- A consumable's next order (as server Career/Upgrades.offer): how many, and for how much.
local function offer(g: any): (number?, number?)
	local n = math.min(g.pack or 1, (g.cap or math.huge) - Shared.count(player, g.id))
	if n <= 0 then
		return nil, nil
	end
	return n, math.ceil(g.price * n / (g.pack or 1))
end

-- The loot bag's slots (Shared's one formula, the server's too). The kit takes none of them.
local function bagSlots(): number
	return Shared.bagSize(player)
end

type CardOpts = {
	name: string,
	desc: string,
	icon: string?, -- (Config.IconImages: else the name stands in for a picture)
	check: boolean?, -- (a "Bring tonight" box in the status's place)
}
type CardParts = {
	frame: GuiObject, -- (the row: hidden, the item's gone from the list)
	status: TextLabel,
	button: TextButton,
	desc: TextLabel,
	check: TextButton?,
	tick: Frame?,
}

-- The item's picture in `holder`: its icon, else its name standing in.
local function picture(holder: Frame, opts: CardOpts, size: number, textSize: number)
	if opts.icon then
		Theme.new("ImageLabel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Image = opts.icon,
			ScaleType = Enum.ScaleType.Fit,
			Parent = holder,
		})
	else
		Theme.label({
			Size = UDim2.fromScale(1, 1),
			Font = Theme.Title,
			TextSize = textSize,
			TextColor3 = MUTED,
			TextTransparency = 0.45,
			Text = string.upper(opts.name),
			Parent = holder,
		})
	end
end

-- An item: its row in the section's list (a thumbnail, the name, a status line, the price) and its
-- page on the right (the picture large, the name, the line about it, the status or the "Bring
-- tonight" box, and the till: the price and ORDER). `refresh` sets the page's parts; the row
-- copies them.
local function card(
	shelf: ScrollingFrame,
	order: number,
	opts: CardOpts,
	refresh: (CardParts) -> (),
	onOrder: () -> (),
	onCheck: (() -> ())?
)
	local row = Theme.new("TextButton", {
		Name = opts.name,
		Size = UDim2.new(1, -8, 0, ROW_H),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = order,
		Parent = shelf,
	})
	Theme.corner(row, 5)
	Theme.new("Frame", {
		Name = "Line",
		Position = UDim2.fromOffset(0, 9),
		Size = UDim2.new(0, 2, 1, -18),
		BackgroundColor3 = OFF,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Visible = false,
		Parent = row,
	})
	local thumb = Theme.new("Frame", {
		Position = UDim2.fromOffset(8, 7),
		Size = UDim2.fromOffset(52, 52),
		BackgroundColor3 = PICTURE,
		BorderSizePixel = 0,
		Parent = row,
	})
	Theme.corner(thumb, 4)
	picture(thumb, opts, 46, 11)
	Theme.label({
		Position = UDim2.fromOffset(72, 8),
		Size = UDim2.new(1, -172, 0, 26),
		Font = Theme.Title,
		TextSize = 22,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.name,
		Parent = row,
	})
	local sub = Theme.label({
		Position = UDim2.fromOffset(72, 37),
		Size = UDim2.new(1, -84, 0, 20),
		Font = Theme.Body,
		TextSize = 15,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = row,
	})
	local tag = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 8),
		Size = UDim2.fromOffset(88, 26),
		Font = Theme.Title,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		Text = "",
		Parent = row,
	})

	local page = Theme.new("Frame", {
		Name = opts.name,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = pages,
	})
	local pic = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 200),
		BackgroundColor3 = PICTURE,
		BorderSizePixel = 0,
		Parent = page,
	})
	Theme.corner(pic, 6)
	picture(pic, opts, 176, 34)
	Theme.label({
		Position = UDim2.fromOffset(0, 212),
		Size = UDim2.new(1, 0, 0, 32),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.name,
		Parent = page,
	})
	local desc = Theme.label({
		Position = UDim2.fromOffset(0, 250),
		Size = UDim2.new(1, 0, 1, -346),
		Font = Theme.Body,
		TextSize = 15,
		TextColor3 = OFF,
		TextTransparency = 0.18,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		Text = opts.desc,
		Parent = page,
	})
	local status = Theme.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -72),
		Size = UDim2.new(1, 0, 0, 24),
		Font = Theme.Title,
		TextSize = 16,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = page,
	})
	-- The till: the price (or OWNED, MAXED...: what stands in for one), how short you are, ORDER.
	local till = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = page,
	})
	Theme.corner(till, 6)
	local priceHead = Theme.label({
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.fromOffset(220, 14),
		Font = Theme.Title,
		TextSize = 12,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "PRICE",
		Parent = till,
	})
	local priceText = Theme.label({
		Position = UDim2.fromOffset(14, 22),
		Size = UDim2.fromOffset(220, 32),
		Font = Theme.Title,
		TextSize = 26,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		Text = "",
		Parent = till,
	})
	local short = Theme.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -184, 0.5, 0),
		Size = UDim2.fromOffset(170, 20),
		Font = Theme.Body,
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		Text = "",
		Parent = till,
	})
	local button = Theme.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(160, 38),
		Font = Theme.Title,
		TextSize = 18,
		Text = "",
		BackgroundColor3 = C.Panel,
		Parent = till,
	})
	button.MouseButton1Click:Connect(function()
		if button.Active then
			click()
			onOrder()
		end
	end)
	local parts: CardParts = { frame = row, status = status, button = button, desc = desc }
	if opts.check then
		local box = Theme.new("TextButton", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -72),
			Size = UDim2.fromOffset(160, 24),
			BackgroundTransparency = 1,
			Font = Theme.Title,
			TextSize = 16,
			TextColor3 = OFF,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Bring tonight",
			AutoButtonColor = false,
			Visible = false,
			Parent = page,
		})
		Theme.new("UIPadding", { PaddingLeft = UDim.new(0, 24), Parent = box })
		local square = Theme.new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -24, 0.5, 0), -- (in the padding, left of the words)
			Size = UDim2.fromOffset(15, 15),
			BackgroundTransparency = 1,
			Parent = box,
		})
		Theme.stroke(square, OFF, 1.2, 0.2)
		local tick = Theme.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = OFF,
			BorderSizePixel = 0,
			Parent = square,
		})
		box.MouseButton1Click:Connect(function()
			if onCheck then
				click()
				onCheck()
			end
		end)
		parts.check = box
		parts.tick = tick
	end

	local entry: Entry = { section = shelf.Name, order = order, name = opts.name, row = row, page = page }
	table.insert(entries, entry)
	row.MouseButton1Click:Connect(function()
		if picked[entry.section] ~= entry then
			click()
			picked[entry.section] = entry
			showPicked()
		end
	end)
	row.MouseEnter:Connect(function()
		hovered = entry
		styleRow(entry, picked[entry.section] == entry)
	end)
	row.MouseLeave:Connect(function()
		if hovered == entry then
			hovered = nil
		end
		styleRow(entry, picked[entry.section] == entry)
	end)

	table.insert(shopRefresh, function()
		refresh(parts)
		-- The till and the row, from what the page says.
		local price = button:GetAttribute("Price")
		local count = button:GetAttribute("Count")
		local wallet = coins()
		if type(price) == "number" then
			priceHead.Text = if type(count) == "number" then string.format("PRICE FOR %d", count) else "PRICE"
			priceText.Text = commas(price)
			priceText.TextColor3 = OFF
			short.Text = if wallet < price then commas(price - wallet) .. " short" else ""
			button.Visible = true
			tag.Text = commas(price)
			tag.TextColor3 = if wallet >= price then OFF else MUTED
		else
			local state = titleCase(tostring(button:GetAttribute("State") or ""))
			priceHead.Text = ""
			priceText.Text = state
			priceText.TextColor3 = MUTED
			short.Text = ""
			button.Visible = false -- (nothing to order: the state stands in the price's place)
			tag.Text = state
			tag.TextColor3 = MUTED
		end
		local boxed = parts.check ~= nil and parts.check.Visible
		sub.Text = if boxed
			then (if parts.tick and parts.tick.Visible then "Owned · bringing tonight" else "Owned · left at base")
			else status.Text
	end)
end

-- A section: its list on the left (the pages share the right side).
local function section(body: Frame, name: string): ScrollingFrame
	local f = Theme.new("ScrollingFrame", {
		Name = name,
		Size = UDim2.new(0, LIST_W, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = MUTED,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
		Parent = body,
	})
	Theme.new("UIListLayout", {
		Padding = UDim.new(0, 5),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = f,
	})
	sectionLists[name] = f
	return f
end

local coinsLabel: TextLabel

local function buildShop()
	storeGui = Theme.screen("CareerStore", 21)
	storeGui.Enabled = false
	store = Theme.new("CanvasGroup", {
		Name = "Browser",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(STORE_W, STORE_H),
		BackgroundColor3 = PAGE,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		Parent = storeGui,
	})
	Theme.corner(store, 8)
	Theme.stroke(store, C.Stroke, 1.5)
	storeScale = Theme.new("UIScale", { Parent = store })

	-- The browser: a tab, the address bar, LOG OFF.
	local chrome = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = CHROME,
		BorderSizePixel = 0,
		Parent = store,
	})
	local tab = Theme.new("Frame", {
		Position = UDim2.fromOffset(10, 7),
		Size = UDim2.fromOffset(230, 29),
		BackgroundColor3 = ADDRESS,
		BorderSizePixel = 0,
		Parent = chrome,
	})
	Theme.corner(tab, 6)
	Theme.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, -24, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Late Shift Supply · Order online",
		Parent = tab,
	})
	local logOff = Theme.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(96, 24),
		Font = Theme.Title,
		TextSize = 15,
		Text = "LOG OFF",
		BackgroundColor3 = ADDRESS,
		Parent = chrome,
	})
	local addressRow = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = ADDRESS,
		BorderSizePixel = 0,
		Parent = store,
	})
	Theme.label({
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.fromOffset(70, 38),
		Font = Enum.Font.Gotham,
		TextSize = 16,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "‹   ›",
		Parent = addressRow,
	})
	local field = Theme.new("Frame", {
		Position = UDim2.fromOffset(88, 6),
		Size = UDim2.new(1, -100, 0, 26),
		BackgroundColor3 = PAGE,
		BorderSizePixel = 0,
		Parent = addressRow,
	})
	Theme.corner(field, 13)
	urlLabel = Theme.label({
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -28, 1, 0),
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		Text = "",
		Parent = field,
	})

	-- The site: its header, the sections, the cards.
	local site = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 74),
		Size = UDim2.new(1, 0, 1, -74),
		BackgroundTransparency = 1,
		Parent = store,
	})
	Theme.new("UIPadding", {
		PaddingLeft = UDim.new(0, 20),
		PaddingRight = UDim.new(0, 16),
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 8),
		Parent = site,
	})
	Theme.label({
		Size = UDim2.new(1, -240, 0, 36),
		Font = Theme.Title,
		TextSize = 30,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = SITE,
		Parent = site,
	})
	Theme.label({
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, -240, 0, 18),
		Font = Theme.Body,
		TextSize = 14,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Tools and kit for night work. Yours the moment you order.",
		Parent = site,
	})
	Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 4),
		Size = UDim2.fromOffset(220, 16),
		Font = Theme.Body,
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "Account balance",
		Parent = site,
	})
	coinsLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 22),
		Size = UDim2.fromOffset(220, 26),
		Font = Theme.Title,
		TextSize = 22,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = site,
	})
	local nav = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		Parent = site,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 26),
		Parent = nav,
	})
	Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 96),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = C.Stroke,
		BorderSizePixel = 0,
		Parent = site,
	})
	for i, name in SECTIONS do
		local b = Theme.new("TextButton", {
			Size = UDim2.fromOffset(0, 32),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Font = Theme.Title,
			TextSize = 20,
			TextColor3 = MUTED,
			Text = name,
			AutoButtonColor = false,
			LayoutOrder = i,
			Parent = nav,
		})
		Theme.new("Frame", {
			Name = "Line",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 2),
			BackgroundColor3 = OFF,
			BackgroundTransparency = 0.3,
			BorderSizePixel = 0,
			Visible = false,
			Parent = b,
		})
		b.MouseButton1Click:Connect(function()
			if shownSection ~= name then
				click()
				showSection(name)
			end
		end)
		sectionButtons[name] = b
	end
	local body = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 108),
		Size = UDim2.new(1, 0, 1, -140),
		BackgroundTransparency = 1,
		Parent = site,
	})
	Theme.new("Frame", {
		Position = UDim2.fromOffset(LIST_W + 9, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = C.Stroke,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Parent = body,
	})
	pages = Theme.new("Frame", {
		Name = "Pages",
		Position = UDim2.fromOffset(LIST_W + 22, 0),
		Size = UDim2.new(1, -(LIST_W + 22), 1, 0),
		BackgroundTransparency = 1,
		Parent = body,
	})
	footLabel = Theme.label({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.55, 0, 0, 24),
		Font = Theme.Body,
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = site,
	})
	toast = Theme.label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.45, 0, 0, 24),
		Font = Theme.Title,
		TextSize = 16,
		TextColor3 = OFF,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = site,
	})
	table.insert(shopRefresh, function()
		coinsLabel.Text = commas(coins())
		footLabel.Text = string.format("Loot bag: %d slots.", bagSlots())
	end)

	-- Upgrades: a level at a time, kept for good.
	local up = section(body, "UPGRADES")
	for i, u in Shared.Upgrades do
		local opts = { name = u.name, desc = u.desc, icon = Config.IconImages["Career" .. u.id] }
		card(up, i, opts, function(c)
			local lv = tonumber(player:GetAttribute(Shared.upgradeAttr(u.id))) or 0
			local top = #u.prices
			c.status.Text = if top == 1
				then (if lv > 0 then "Bought: yours for good" else "One level, kept for good")
				else string.format("Level %d of %d", math.min(lv, top), top)
			orderButton(c.button, u.prices[lv + 1], "MAXED")
		end, function()
			ordered(u.name, function()
				send("Drive", { career = "Upgrade", id = u.id })
			end)
		end)
	end

	-- Gear: the flashlight and the bat (again, once one's lost on a job), the tools once, the packs
	-- as often as they fit. The flashlight, the bat and each tool have their "Bring tonight" box.
	local gear = section(body, "GEAR")
	for i, g in Shared.Gear do
		local opts = {
			name = g.name,
			desc = g.desc,
			icon = Config.IconImages["Career" .. g.id] or (g.hotbar and Config.IconImages[g.hotbar]),
			check = g.kind == "tool" or g.kind == "basic",
		}
		card(gear, i, opts, function(c)
			local owned = Shared.owns(player, g.id)
			local lamp = g.id == "Flashlight" and Shared.headlamp(player) -- (the headlamp's your light)
			-- (dropped on a job and not picked up yet, CareerOut_: it's lying somewhere)
			local floor = owned and player:GetAttribute(Shared.outAttr(g.id)) == true
			local boxed = (g.kind == "tool" or g.kind == "basic") and owned and not lamp and not floor
			c.status.Visible = not boxed
			if c.check and c.tick then
				c.check.Visible = boxed
				c.tick.Visible = Shared.kitOn(player, g.id)
			end
			if floor then
				c.status.Text = "On the floor"
				orderButton(c.button, nil, "OWNED")
			elseif g.kind == "consumable" then
				c.status.Text = string.format("Have %d / %d", Shared.count(player, g.id), g.cap or 0)
				local n, price = offer(g)
				orderButton(c.button, price, "FULL", if (g.pack or 1) > 1 then n else nil) -- (a pack: how many)
			elseif lamp then
				c.status.Text = "The headlamp's your light"
				orderButton(c.button, if owned then nil else g.price, "OWNED")
			elseif g.kind == "ability" then
				c.status.Text = "Always on you"
				orderButton(c.button, if owned then nil else g.price, "OWNED")
			else
				c.status.Text = if g.kind == "basic" then "Lost on a job" else "Yours till it's lost"
				orderButton(c.button, if owned then nil else g.price, "OWNED")
			end
			-- (sold only to the skilled: the Skimmer needs Hacking; server Upgrades.buyGear agrees)
			local need = if not owned and Shared.gearNeeds then Shared.gearNeeds(player, g.id) else nil
			if need then
				c.status.Visible = true
				c.status.Text = "Needs " .. need
				orderButton(c.button, nil, "LOCKED")
			end
		end, function()
			ordered(g.name, function()
				send("Drive", { career = "Gear", id = g.id })
			end)
		end, function()
			send("Drive", { career = "Kit", id = g.id, on = not Shared.kitOn(player, g.id) })
		end)
	end

	-- Weapons: the game's own guns, the gun lights and rounds (Config; server Career/Upgrades sells
	-- them here at the game's prices). A gun is one, in your kit.
	local guns = section(body, "WEAPONS")
	for i, gun in Config.Gear do
		local opts = {
			name = gun.Title or gun.Name,
			-- (the game's own line, less "yours to keep": out here it's yours till it's lost)
			desc = (string.gsub(gun.Description or "", ", yours to keep", "")),
			icon = Config.IconImages[gun.Id],
			check = true, -- (its "Bring tonight" box once it's yours)
		}
		card(guns, i, opts, function(c)
			local owned = player:GetAttribute(Config.gearAttr(gun.Id)) == true
				and player:GetAttribute("Lent_" .. gun.Id) ~= true
			local floor = owned and player:GetAttribute(Shared.outAttr(gun.Id)) == true
			c.status.Visible = not owned or floor
			c.status.Text = if floor then "On the floor" else "Yours till it's lost"
			if c.check and c.tick then
				c.check.Visible = owned and not floor
				c.tick.Visible = Shared.kitOn(player, gun.Id)
			end
			orderButton(c.button, if owned then nil else gun.Price, "OWNED")
		end, function()
			ordered(gun.Title or gun.Name, function()
				send("Drive", { career = "Gun", id = gun.Id })
			end)
		end, function()
			send("Drive", { career = "Kit", id = gun.Id, on = not Shared.kitOn(player, gun.Id) })
		end)
	end
	-- (the gun lights: Config.Perks, fitted to what you have)
	for i, perk in Config.Perks do
		local title = tostring(perk.Title or perk.Name)
		title = string.upper(string.sub(title, 1, 1)) .. string.sub(title, 2)
		local opts = { name = title, desc = perk.Description or "", icon = Config.IconImages[perk.Id] }
		card(guns, 40 + i, opts, function(c)
			local owned = player:GetAttribute(Config.gearAttr(perk.Id)) == true
			c.status.Text = "Kept for good"
			orderButton(c.button, if owned then nil else perk.Price, "FITTED")
		end, function()
			ordered(title, function()
				send("Drive", { career = "Perk", id = perk.Id })
			end)
		end)
	end
	local pack = Config.AmmoPack
	local ammo = {
		name = "Box of rounds",
		desc = string.format("%d rounds for the pistol.", pack.Count),
		icon = Config.IconImages.Ammo,
	}
	card(guns, 50, ammo, function(c)
		local have = tonumber(player:GetAttribute(Config.AmmoAttr)) or 0
		c.status.Text = string.format("Have %d / %d", have, Config.MaxAmmo)
		orderButton(c.button, if have + pack.Count <= Config.MaxAmmo then pack.Price else nil, "FULL")
	end, function()
		ordered("Box of rounds", function()
			send("Drive", { career = "Ammo" })
		end)
	end)

	-- Pranks: the trolls a Career round can use (Config.trollAvailable: never another night's own,
	-- like the Bigfoot), the same packs for the same price. The button orders the biggest pack you
	-- can pay for that fits under its cap (as the buy confirm did).
	local pranks = section(body, "PRANKS")
	for i, troll in Config.Shop do
		local opts = {
			name = troll.Title or troll.Name,
			desc = troll.Description or "",
			icon = Config.IconImages[troll.Id],
		}
		local pick: any = nil -- (the pack the button orders now)
		card(pranks, i, opts, function(c)
			local standing = 0
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Status") == "Alive" then
					standing += 1
				end
			end
			c.frame.Visible = Config.trollAvailable(troll, "Career", true, standing)
			local have = Config.itemCount(player, troll.Id)
			c.status.Text = string.format("Have %d", have)
			local wallet = coins()
			local best, cheapest = nil, nil
			for _, p in troll.Packs or {} do
				if have + p.Count <= Config.trollMax(troll) then
					if not cheapest or p.Price < cheapest.Price then
						cheapest = p
					end
					if p.Price <= wallet and (not best or p.Count > best.Count) then
						best = p
					end
				end
			end
			pick = best or cheapest
			orderButton(c.button, pick and pick.Price, "FULL", pick and pick.Count)
		end, function()
			local p = pick
			if not p then
				return
			end
			ordered(opts.name, function()
				send("Drive", { career = "Prank", id = troll.Id, count = p.Count })
			end)
		end)
	end

	logOff.MouseButton1Click:Connect(function()
		click()
		closeComputer()
	end)
	showSection(shownSection)
end

local function refreshShop()
	for _, fn in shopRefresh do
		fn()
	end
	if urlLabel then
		showPicked() -- (a prank gone from the list: the next one's picked)
	end
end

-- Onto the screen: the camera eases in, then the store comes up.
local function openComputer()
	if atComputer then
		return
	elseif not here() or not alive() then
		send("Drive", { career = "LogOff" }) -- (the server set AtComputer: let it go)
		return
	end
	closePanel()
	computerSerial += 1
	local my = computerSerial
	atComputer = true
	openedAt = os.clock()
	satDown = false
	local r = myRoot()
	standAt = r and r.Position
	local cam = workspace.CurrentCamera
	local screen = findScreen()
	local pr = computerPrompt()
	if pr then
		pr.Enabled = false -- (not over the screen while you're on it)
	end
	if cam and screen then
		camFrom = cam.CFrame
		cam.CameraType = Enum.CameraType.Scriptable
		local eye = screen.Position + screen.CFrame.LookVector * 1.6
		TweenService:Create(cam, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			CFrame = CFrame.lookAt(eye, screen.Position),
		}):Play()
	end
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(true)
	end
	local vp = if cam then cam.ViewportSize else Vector2.new(STORE_W, STORE_H)
	storeScale.Scale = math.clamp(math.min((vp.X - 24) / STORE_W, (vp.Y - 24) / STORE_H), 0.45, 1)
	refreshShop()
	task.delay(0.4, function()
		if my == computerSerial and atComputer then
			storeGui.Enabled = true
			store.GroupTransparency = 1
			Theme.tween(store, 0.3, { GroupTransparency = 0 })
		end
	end)
end

-- Off it: the store goes, the camera eases back to your eyes, and the server hears it.
closeComputer = function()
	if not atComputer then
		return
	end
	atComputer = false
	computerSerial += 1
	local my = computerSerial
	send("Drive", { career = "LogOff" })
	Theme.tween(store, 0.2, { GroupTransparency = 1 })
	task.delay(0.22, function()
		if my == computerSerial then
			storeGui.Enabled = false
		end
	end)
	if ctx and ctx.Controls then
		ctx.Controls.setCursorFree(false)
	end
	local pr = computerPrompt()
	if pr then
		pr.Enabled = true
	end
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Scriptable then
		return
	end
	local back = camFrom
	camFrom = nil
	local function restore()
		if my ~= computerSerial or cam.CameraType ~= Enum.CameraType.Scriptable then
			return
		end
		cam.CameraType = Enum.CameraType.Custom
		local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if h and alive() then
			cam.CameraSubject = h
		end
	end
	if back and alive() then
		TweenService:Create(cam, TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
			CFrame = back,
		}):Play()
		task.delay(0.36, restore)
	else
		restore()
	end
end

-- Still at the desk? (Walking off, going down, leaving the base or the server letting go closes it.)
local function checkComputer()
	if not atComputer then
		return
	end
	local r = myRoot()
	local screen = findScreen()
	-- (The server sits you on the workbench's stool: that move isn't walking off. Up off it is.)
	local h = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = h and h.SeatPart
	local onStool = seat ~= nil and seat.Name == "ShopStool"
	if r and (onStool or os.clock() - openedAt < 1.5) then
		standAt = r.Position
	end
	if onStool then
		satDown = true
	end
	if
		not here()
		or not alive()
		or (gs:GetAttribute("CareerPhase") ~= "Base" and gs:GetAttribute("CareerPhase") ~= "Heist")
		or not r
		or (satDown and not onStool)
		or (standAt and (r.Position - standAt).Magnitude > 3.5)
		or (screen and (r.Position - screen.Position).Magnitude > 16)
	then
		closeComputer()
	else
		refreshShop()
	end
end

-- Where the job board is (its panel closes once you walk off from it).
local function jobBoard(): BasePart?
	local t = truckModel()
	local b = t and t:FindFirstChild("JobBoard")
	return if b and b:IsA("BasePart") then b else nil
end

-- Base camp's light ------------------------------------------------------------------------------
-- Base camp is seen by day (the crew's back at 7 am): outside a heist, base camp's corner is a clear
-- morning, the sun up, a blue sky and white clouds, while a heist's town stays night. The grades
-- below do the colour (CareerBase over the town's street; CareerTruckDay inside the box, its own
-- lamp on, the morning in through the open back); `sky` sets the Lighting that no grade does.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local BASE_GRADE = {
	tint = Color3.new(1, 0.985, 0.95),
	saturation = 0.28,
	contrast = 0.04,
	brightness = 0,
	density = -0.12,
	haze = -1.4,
	fog = Color3.new(0.78, 0.8, 0.84),
	decay = Color3.new(0.4, 0.47, 0.62),
	ambient = 7,
	outdoor = Vector3.new(5.4, 4.9, 3.8),
	exposure = 0,
	bloom = 0.35,
	dof = 0.03,
	fogRate = 0,
	dustRate = 0,
	eyes = 0,
	baseContrast = 0.6,
}
local TRUCK_DAY = {
	tint = Color3.new(1, 0.96, 0.9),
	saturation = 0.16,
	contrast = 0.06,
	brightness = 0,
	density = -0.12,
	haze = -1.4,
	fog = Color3.new(0.78, 0.8, 0.84),
	decay = Color3.new(0.4, 0.47, 0.62),
	ambient = 3.2,
	outdoor = Vector3.new(3.4, 3.1, 2.5),
	exposure = 0.1,
	bloom = 0.45,
	dof = 0,
	fogRate = 0,
	dustRate = 8,
	eyes = 0,
	baseContrast = 0.6,
}
-- (In the truck at a job: night.)
local TRUCK_GRADE = {
	tint = Color3.new(1, 0.92, 0.82),
	saturation = -0.08,
	contrast = 0.12,
	brightness = 0,
	density = -0.12,
	haze = -1.2,
	fog = Color3.new(0.085, 0.075, 0.06),
	decay = Color3.new(0.045, 0.035, 0.028),
	ambient = 0.8,
	outdoor = Vector3.new(0.6, 0.6, 0.64),
	exposure = 0.03,
	bloom = 1.15,
	dof = 0,
	fogRate = 2,
	dustRate = 22,
	eyes = 0.45,
	baseContrast = 0.55,
}
-- The morning's sky: Lighting (a mid-morning sun, warm; the sky lighting things), the clouds, the
-- sun's rays.
local DAY: { [string]: any } = {
	ClockTime = 9.2,
	GeographicLatitude = 38,
	Brightness = 2.4,
	ColorShift_Top = Color3.new(0.42, 0.36, 0.26),
	ColorShift_Bottom = Color3.new(0, 0, 0),
	EnvironmentDiffuseScale = 0.9,
	EnvironmentSpecularScale = 1,
	ShadowSoftness = 0.2,
}
local DAY_CLOUDS: { [string]: any } = { Cover = 0.42, Density = 0.32, Color = Color3.fromRGB(236, 238, 242) }
local DAY_RAYS = 0.06

-- Base camp's corner (x 4600..4950, z 600..950, docs/CAREER.md), a little over.
local function inCorner(p: Vector3): boolean
	return p.X > 4590 and p.X < 4960 and p.Z > 590 and p.Z < 960 and p.Y < 400
end

-- Day here: a Career session, not on a heist, and `p` in base camp's corner.
local function daylight(p: Vector3): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") ~= "Heist" and inCorner(p)
end

local function inTruck(p: Vector3): boolean
	local t = truckModel()
	if not t then
		return false
	end
	local l = t:GetPivot():PointToObjectSpace(p)
	return math.abs(l.X) < 4.5 and l.Y > 3 and l.Y < 12.2 and l.Z > -5.3 and l.Z < 11
end

-- The sky by day: while the camera's in daylight, each DAY value is held (written once, then again
-- only if something else changes it); what was there before (the night's: Atmosphere's moon, a
-- night's own sky) is kept and put back once it isn't day. Anything else that writes one of them
-- meanwhile is taken as the night's.
type Held = { inst: Instance, key: string, night: any, ours: any }
local held: { [string]: Held } = {}
local function hold(id: string, inst: Instance, key: string, v: any)
	local h = held[id]
	local live = (inst :: any)[key]
	if h and h.inst == inst and live == h.ours then
		return
	end
	if not h or h.inst ~= inst then
		h = { inst = inst, key = key, night = live, ours = nil }
		held[id] = h
	else
		h.night = live -- (someone else's write)
	end
	local cur = h :: Held
	(inst :: any)[key] = v
	cur.ours = (inst :: any)[key] -- (as it reads back)
end
-- The town's woods backdrop (flat dark wedges along its rim: distant pines by night) stands right
-- by the camp's fence, and by day it reads as a row of black spikes: hidden while it's day here
-- (on this client only), back for the heist. Looked for again now and then: the town is rebuilt.
local backdropAt = 0
local backdropHidden: Instance? = nil
local function backdrop(hide: boolean)
	if not hide then
		local bd = backdropHidden
		backdropHidden = nil
		if bd and bd.Parent then
			for _, p in bd:GetDescendants() do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 0
				end
			end
		end
		return
	end
	local now = os.clock()
	if now - backdropAt < 1 then
		return
	end
	backdropAt = now
	local map = workspace:FindFirstChild("Map")
	local career = map and map:FindFirstChild("Career")
	local hood = career and career:FindFirstChild("Neighborhood")
	local woods = hood and hood:FindFirstChild("Woods")
	local bd = woods and woods:FindFirstChild("Backdrop")
	if bd and bd ~= backdropHidden then
		backdropHidden = bd
		for _, p in bd:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = 1
			end
		end
	end
end

local function sky(on: boolean)
	backdrop(on)
	if not on then
		for id, h in held do
			pcall(function()
				(h.inst :: any)[h.key] = h.night
			end)
			held[id] = nil
		end
		return
	end
	for k, v in DAY do
		hold("Lighting." .. k, Lighting, k, v)
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds and (tonumber(gs:GetAttribute("Rain")) or 0) <= 0.01 then -- (a storm's sky is Rain's)
		for k, v in DAY_CLOUDS do
			hold("Clouds." .. k, clouds, k, v)
		end
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays then
		hold("SunRays", rays, "Intensity", DAY_RAYS)
	end
end

local function registerAreas()
	ctx.Areas.register({
		name = "CareerBase",
		contains = daylight,
		grade = BASE_GRADE,
		woods = 0, -- (no crickets by day: World's birdsong there instead)
		reverb = Enum.ReverbType.ParkingLot,
		priority = 4,
	})
	ctx.Areas.register({
		name = "CareerTruck",
		contains = inTruck,
		grade = TRUCK_GRADE,
		woods = 0.12,
		reverb = Enum.ReverbType.Room,
		priority = 8,
	})
	ctx.Areas.register({
		name = "CareerTruckDay",
		contains = function(p: Vector3): boolean
			return daylight(p) and inTruck(p)
		end,
		grade = TRUCK_DAY,
		woods = 0,
		reverb = Enum.ReverbType.Room,
		priority = 9,
	})
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		local on = cam ~= nil and daylight(cam.CFrame.Position)
		if on or next(held) ~= nil then
			sky(on)
		end
	end)
end

function Session.init(c)
	ctx = c
	hud = Theme.screen("CareerHUD", 6)
	clockLabel = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 14),
		Size = UDim2.fromOffset(240, 30),
		Font = Theme.Title,
		TextSize = 24,
		TextColor3 = OFF,
		TextStrokeTransparency = 0.6,
		Text = "",
		Visible = false,
		Parent = hud,
	})
	subLabel = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 42),
		Size = UDim2.fromOffset(360, 18),
		Font = Theme.Body,
		TextSize = 15,
		TextColor3 = MUTED,
		TextStrokeTransparency = 0.75,
		Text = "",
		Visible = false,
		Parent = hud,
	})
	fadeGui = Theme.screen("CareerFade", 45)
	fadeFrame = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = fadeGui,
	})
	fadeTitle = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.47),
		Size = UDim2.fromOffset(700, 44),
		Font = Theme.Title,
		TextSize = 36,
		TextColor3 = OFF,
		TextTransparency = 1,
		Text = "",
		Parent = fadeFrame,
	})
	fadeSub = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.47, 30),
		Size = UDim2.fromOffset(700, 26),
		Font = Theme.Body,
		TextSize = 18,
		TextColor3 = MUTED,
		TextTransparency = 1,
		Text = "",
		Parent = fadeFrame,
	})
	panelGui = Theme.screen("CareerPanels", 20)
	buildJobs()
	buildShop()
	registerAreas()

	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "CareerFade" then
			closePanel()
			closeComputer()
			fade(if typeof(a) == "table" then a else {})
		elseif kind == "CareerJobs" then
			if here() then
				openPanelFor(jobsPanel, jobBoard)
			end
		elseif kind == "CareerShop" then
			openComputer()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Escape then
			closePanel()
			closeComputer()
		end
	end)
	-- (Esc opens the game menu: off the computer then too.)
	GuiService.MenuOpened:Connect(function()
		closeComputer()
	end)
	player:GetAttributeChangedSignal("AtComputer"):Connect(function()
		if atComputer and player:GetAttribute("AtComputer") ~= true then
			task.delay(0.3, function() -- (unless it was only the attribute catching up with an open)
				if atComputer and player:GetAttribute("AtComputer") ~= true then
					closeComputer()
				end
			end)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			updateClock()
			checkComputer()
			if openPanel then
				local board = openNear and openNear()
				local r = myRoot()
				if
					not here()
					or not alive()
					or gs:GetAttribute("CareerPhase") ~= "Base"
					or (board and r and (board.Position - r.Position).Magnitude > 16)
				then
					closePanel()
				end
			end
		end
	end)
end

return Session
