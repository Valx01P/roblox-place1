-- ModuleScript → Client.Nights.Career.Session
-- The career mode's session on screen (docs/CAREER.md, part A; server Career/Session):
--   • the clock, small at the top: "11:40 PM" on a job, with what's in your bag and the truck
--     under it; at base, "Leaving in 6" once someone's picked a job
--   • the black fades out to a job and home at 7 AM ("CareerFade"), the truck's engine under them
--   • the job picker (the board in the truck, "CareerJobs"): a quiet panel, the cursor free
--   • on a job, the same board's "END THE NIGHT?" ("CareerEndAsk"; server Session's END_EARLY):
--     HEAD HOME / NOT YET, then "Heading home in 6" where the clock is while the crew's notice runs
--   • on a job or in a town brawl, the MENU chip in the bottom right corner (server Session's
--     END_MENU: there while GameState CareerEndMenu is): a click, a tap, MENU_KEY or a pad's
--     MENU_PAD opens a small pop-up, END THE NIGHT / KEEP PLAYING (CALL IT OFF while the notice
--     runs); END THE NIGHT is the same question as the board's, asked from wherever you stand
--   • the shop computer on the desk by the site office ("CareerShop"): the camera eases onto its
--     screen and the store opens as a website in a browser window (each section a list on the
--     left, the picked item's page on the right: picture, line, price, ORDER), UPGRADES (levels), GEAR
--     (Shared.Nights.Career.Gear: a tool or a pack, the flashlight / bat again once lost; each
--     tool's, the flashlight's and the bat's "Bring tonight" box), WEAPONS (the game's guns, the
--     gun lights and rounds; an owned gun's "Bring tonight" box) and PRANKS (the trolls); see "The
--     shop computer" below. The only place a Career round sells anything (UI/Hotbar and UI/Confirm
--     sell nothing there). What's brought is the kit and takes no loot room; the footer gives the
--     loot bag's slots (Shared.bagSize). By keyboard: the arrow keys move the picked row (up / down)
--     and the section (left / right), Enter orders the picked item (as ORDER does).
--   • base camp by day (you come back at dawn: an area with the DAY sky and BASE_GRADE, the
--     town's woods backdrop hidden meanwhile; no crickets: client Career/World's birdsong) and the
--     inside of the truck
--   • a day brawl (Shared's BRAWL_DAY): the card's NIGHT / DAY beside the count (brawlTimes),
--     the clock twelve hours on, and, for as long as GameState BrawlDay is set, the day's sky held
--     over the whole town as base camp's morning is (BRAWL_SKY) with farmland past its edge
--     (`fields`); the colour and the air are client Career/World's DAY grade
--   • a brawl's time and weather (Shared's BRAWL_WEATHER): the card laid out for three picks with
--     the weather's row (client Career/BrawlWeather's card), and its look held by the same `sky`
--     as a day brawl's: the sun where its time has it, the clouds and the stars its weather's
-- Everything here is inert unless GameState.Mode == "Career".

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local ItemView = require(script.Parent.Parent.Parent.UI.ItemView)
local Corner = require(script.Parent.Parent.Parent.UI.Corner)
local StorePics = require(script.Parent.StorePics)
local BrawlWeather = require(script.Parent.BrawlWeather) -- (Shared's BRAWL_WEATHER: the card's third pick, a brawl's look)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Session = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local C = Theme.Colors
local OFF = Color3.fromRGB(232, 224, 210)
local MUTED = Color3.fromRGB(170, 160, 146)
local MUTED_HEX = "#aaa092" -- (MUTED, for rich text)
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

-- (The Robux offer, Config.RobuxOffers: a click on the store's GET CASH sends the order it stands
-- in for as "GetCoins" (server/Trolls.getCoins), by the row's own ORDER code: on while that runs.)
local robuxAsk = false
local function send(action: string, ...)
	if robuxAsk and action == "Drive" then
		Net.Request:FireServer("GetCoins", action, ...)
		return
	end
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
		-- (A day brawl, Shared's BRAWL_DAY: the job's clock shown twelve hours on, 11 AM to 7 PM.)
		local day = gs:GetAttribute("BrawlDay") == true and Shared.Brawl ~= nil
		main = clockText(if day then m + Shared.Brawl.DayShift else m)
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
		-- (Server Session's END_EARLY: the crew's notice before the truck heads home early, where
		-- base camp's "Leaving in 6" stands. Never set on a job with that switch off.)
		local departs = gs:GetAttribute("CareerDeparts") or 0
		local left = departs - workspace:GetServerTimeNow()
		if departs > 0 and left > 0 then
			main = string.format("Heading home in %d", math.ceil(left))
			clockLabel.TextColor3 = OFF
		end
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
local endPanel: Frame -- (on a job: the board's "end the night?", server Session's END_EARLY)
local endHead: TextLabel -- (its three lines and NOT YET: the menu asks the same question its own way)
local endWhat: TextLabel
local endNote: TextLabel
local endStay: TextButton
local endNight = "" -- (what the question says of a job; a town brawl's is askEnd's)
local endFromMenu = false -- (asked from the menu, server Session's END_MENU: no board to stand at)
local menuPanel: Frame -- (END_MENU: the pop-up)
local openPanel: Frame? = nil
local openNear: (() -> BasePart?)? = nil
local shopRefresh: { () -> () } = {}
local bulkAmounts: { { mult: number } } = {} -- (rounds in bulk: each rounds row's amount, the store's)

local function closePanel()
	if not openPanel then
		return
	end
	openPanel.Visible = false
	openPanel = nil
	openNear = nil
	local picked = GuiService.SelectedObject -- (a pad's highlight on one of its buttons)
	if picked and picked:IsDescendantOf(panelGui) then
		GuiService.SelectedObject = nil
	end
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

local function heading(parent: Instance, text: string, order: number): TextLabel
	return Theme.label({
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

-- The town brawl's card (Shared.Brawl; PVP): the count the match goes to, FIRST TO n, over its
-- button, with an arrow each side to step through Shared.Brawl.Targets. The arrows are the
-- host's alone (GameState BrawlHost is their UserId): each press asks the server ("Drive"
-- { career = "BrawlTarget", n }), and what's written is GameState BrawlTarget, the count as the
-- server has it, so everyone at the board reads the same one. Nothing with Targets nil.
-- (boardKeys: the card's arrows and button by name, for the server's debug `brawl press`.)
local boardKeys: { [string]: () -> () } = {}

local function brawlTarget(): number
	local b = Shared.Brawl
	return tonumber(gs:GetAttribute("BrawlTarget")) or (b and b.Kills) or 0
end

local function brawlCount(card: Frame, go: TextButton)
	local counts: { number } = Shared.Brawl.Targets
	go.AnchorPoint = Vector2.new(1, 1)
	go.Position = UDim2.fromScale(1, 1)
	local row = Theme.new("Frame", {
		Name = "Count",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(140, 30),
		BackgroundTransparency = 1,
		Parent = card,
	})
	local label = Theme.label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Title,
		TextSize = 18,
		Text = "",
		Parent = row,
	})
	local less = quietButton(row, "<", { Name = "Less", Size = UDim2.fromOffset(26, 30) })
	local more = quietButton(row, ">", {
		Name = "More",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(26, 30),
	})
	local function mine(): boolean
		return gs:GetAttribute("BrawlHost") == player.UserId
	end
	local function at(): number
		return table.find(counts, brawlTarget()) or table.find(counts, Shared.Brawl.Kills) or 1
	end
	local function draw()
		local i = at()
		label.Text = string.format("FIRST TO %d", brawlTarget())
		less.Visible = mine() and i > 1
		more.Visible = mine() and i < #counts
	end
	local function step(by: number)
		local to = counts[at() + by]
		if to and mine() then
			click()
			send("Drive", { career = "BrawlTarget", n = to })
		end
	end
	function boardKeys.less()
		step(-1)
	end
	function boardKeys.more()
		step(1)
	end
	less.MouseButton1Click:Connect(boardKeys.less)
	more.MouseButton1Click:Connect(boardKeys.more)
	gs:GetAttributeChangedSignal("BrawlTarget"):Connect(draw)
	gs:GetAttributeChangedSignal("BrawlHost"):Connect(draw)
	draw()
end

-- ...and to the count's left, the time of day (Shared's BRAWL_DAY: Shared.Brawl.Times; nothing
-- with it nil): NIGHT or DAY, an arrow to step between them, by the count's rules. The arrows are
-- the host's alone and each press asks the server ("Drive" { career = "BrawlTime", time }); what's
-- written is GameState BrawlTime, the pick as the server has it. `blurb` is the card's lines: the
-- last says when a brawl ends, 7 AM, or by day 7 PM (the heist's `noteDay`).
local function brawlTime(): string
	local t = gs:GetAttribute("BrawlTime")
	local times = Shared.Brawl and Shared.Brawl.Times
	-- (Shared's BRAWL_WEATHER: more than the two. Anything not on the card is Night, as it was.)
	return if typeof(t) == "string" and t ~= "Night" and times and table.find(times, t) then t else "Night"
end

local function brawlTimes(card: Frame, blurb: TextLabel, h: { [string]: any })
	local times: { string } = Shared.Brawl.Times
	local row = Theme.new("Frame", {
		Name = "Time",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -150, 0, 0),
		Size = UDim2.fromOffset(112, 30),
		BackgroundTransparency = 1,
		Parent = card,
	})
	local label = Theme.label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Title,
		TextSize = 18,
		Text = "",
		Parent = row,
	})
	local less = quietButton(row, "<", { Name = "Less", Size = UDim2.fromOffset(26, 30) })
	local more = quietButton(row, ">", {
		Name = "More",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(26, 30),
	})
	local function mine(): boolean
		return gs:GetAttribute("BrawlHost") == player.UserId
	end
	local function at(): number
		return table.find(times, brawlTime()) or 1
	end
	local function draw()
		local i = at()
		label.Text = string.upper(times[i])
		less.Visible = mine() and i > 1
		more.Visible = mine() and i < #times
		-- (Every time but Night is a day's: its clock ends at 7 PM. Shared's BRAWL_WEATHER.)
		blurb.Text = h.blurb .. "\n" .. ((if times[i] ~= "Night" then h.noteDay else nil) or h.note or "")
	end
	local function ask(to: string?)
		if to and to ~= brawlTime() and table.find(times, to) and mine() then
			click()
			send("Drive", { career = "BrawlTime", time = to })
		end
	end
	for _, name in times do -- (boardKeys.night, boardKeys.day, and whatever else the card has)
		boardKeys[string.lower(name)] = function()
			ask(name)
		end
	end
	less.MouseButton1Click:Connect(function()
		ask(times[at() - 1])
	end)
	more.MouseButton1Click:Connect(function()
		ask(times[at() + 1])
	end)
	gs:GetAttributeChangedSignal("BrawlTime"):Connect(draw)
	gs:GetAttributeChangedSignal("BrawlHost"):Connect(draw)
	draw()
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
		local blurb = Theme.label({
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
		local go = quietButton(card, h.button or "TAKE THE JOB", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromScale(1, 0.5),
		})
		local counted = h.brawl == true and Shared.Brawl ~= nil and Shared.Brawl.Targets ~= nil
		if counted then
			brawlCount(card, go)
		end
		local timed = h.brawl == true and Shared.Brawl ~= nil and Shared.Brawl.Times ~= nil
		if timed then
			brawlTimes(card, blurb, h)
		end
		-- (Shared's BRAWL_WEATHER: the weather's row, and the card laid out for the three picks in
		-- one column over the button. Client Career/BrawlWeather; nothing with the switch off.)
		local weathered = h.brawl == true and Shared.Brawl ~= nil and Shared.Brawl.Weathers ~= nil
		if weathered then
			BrawlWeather.card(card, {
				button = quietButton,
				keys = boardKeys,
				click = click,
				send = send,
				go = go,
				blurb = blurb,
			})
		end
		local function take()
			click()
			send("Drive", {
				career = "Pick",
				id = h.id,
				target = if counted then brawlTarget() else nil,
				time = if timed then brawlTime() else nil,
				weather = if weathered then BrawlWeather.picked() else nil,
			})
			closePanel()
		end
		go.MouseButton1Click:Connect(take)
		if h.brawl then
			boardKeys.start = take
		end
	end
	local close = quietButton(jobsPanel, "NOT NOW", { LayoutOrder = 99, Modal = true })
	close.MouseButton1Click:Connect(function()
		click()
		closePanel()
	end)
end

-- The board on a job (server Session's END_EARLY; "CareerEndAsk" from its prompt): one question,
-- so the truck never leaves on a stray E. HEAD HOME asks the server ("Drive" { career =
-- "EndNight" }), which gives the whole crew its notice and can still be called off at the board;
-- NOT YET, Esc, E at the board again or walking off shuts it. What it says about the bags follows
-- the rules as they stand (Shared.Economy's BAG_RIDES_HOME and OUT_AT_SEVEN_LOSES_BAG).
local function buildEndNight()
	local E = Config.Economy
	local comes = if E.BAG_RIDES_HOME
		then "The truck goes home now, with what's loaded in it and what's in the bags of everyone on their feet."
			.. (if E.OUT_AT_SEVEN_LOSES_BAG then " Whoever is out of hearts loses their bag, as at 7 AM." else "")
		else "The truck goes home now with what's loaded in it. What's still in a bag stays out there."
	endNight = comes .. " Everyone is back on their feet at base camp, hearts and all."
	endPanel = Theme.panel({
		Name = "EndNight",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(480, 262),
		Visible = false,
		Parent = panelGui,
	})
	Theme.padding(endPanel, 18)
	list(endPanel, 10)
	endHead = heading(endPanel, "END THE NIGHT?", 1)
	endWhat = Theme.reading({
		Name = "What",
		Size = UDim2.new(1, 0, 0, 92),
		TextColor3 = OFF,
		Text = endNight,
		LayoutOrder = 2,
		Parent = endPanel,
	})
	endNote = Theme.label({
		Name = "Notice",
		Size = UDim2.new(1, 0, 0, 20),
		Font = Theme.Body,
		TextSize = 15,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = string.format("The crew gets %d seconds' notice. The board calls it off.", Config.Career.DepartDelay),
		LayoutOrder = 3,
		Parent = endPanel,
	})
	local row = Theme.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = endPanel,
	})
	local go = quietButton(row, "HEAD HOME", { Name = "Go", Size = UDim2.fromOffset(170, 38) })
	local edge = go:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = C.Accent -- (the one that does something: the thin red line)
	end
	endStay = quietButton(row, "NOT YET", {
		Name = "Stay",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(170, 38),
		Modal = true,
	})
	function boardKeys.home()
		if openPanel ~= endPanel then
			return
		end
		click()
		send("Drive", { career = "EndNight", menu = if endFromMenu then true else nil })
		closePanel()
	end
	function boardKeys.notyet()
		if openPanel == endPanel then
			click()
			closePanel()
		end
	end
	-- (Activated: a click, a tap, or a pad's A on the one it has picked)
	go.Activated:Connect(boardKeys.home)
	endStay.Activated:Connect(boardKeys.notyet)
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
-- Keys (2026-12-13; bound while you're on it, "CareerStoreKeys"): up / down move the picked row,
-- left / right the section, Enter (the keypad's too) orders the picked item exactly as its ORDER
-- button does; when there's nothing to order or you're short, a quiet line says which. A gamepad:
-- the d-pad, A orders, B logs off.
-- Sizes (2026-12-13, "the level is literally bigger" than the name): Oswald runs small for its
-- TextSize (tall line, narrow letters), so a row's name is NAME_SIZE and its price TAG_SIZE, well
-- over the status line's; the page's line about the item is Theme.reading (a clean face, more
-- line spacing). The window is a plain Frame, not a CanvasGroup (a group's texture softened every
-- word in it): it comes up and goes behind a veil of the page's colour instead.
-- Pictures (2026-12-13, "it loads the image as soon as you are on it"): a page is hidden till its
-- row's picked and a row past the list's foot is clipped, and Roblox fetches no image till it's
-- drawn, so each came in after its page. Client Career/StorePics loads every one ahead (from the
-- start of a Career round, and again as the computer opens) and keeps a copy of each drawn under
-- the pages while the store's up: picking a row, by key or click, shows its picture with it.

local SITE = "LATE SHIFT SUPPLY"
local HOST = "lateshift-supply.example"
-- (PRANKS only while there are pranks to sell: Config.LobbyPranks off, Config.Shop is empty and
-- the store has three sections, no empty fourth.)
local SECTIONS = if #Config.Shop > 0
	then { "UPGRADES", "GEAR", "WEAPONS", "PRANKS" }
	else { "UPGRADES", "GEAR", "WEAPONS" }
local STORE_W, STORE_H = 1000, 680
local STORE_SCALE_MIN, STORE_SCALE_MAX = 0.45, 1.3 -- (it grows on a big screen: bigger words)
local SITE_PAD_L, SITE_PAD_R = 20, 16
local BODY_Y = 108 -- (under the site's header and its sections)
local BODY_H = STORE_H - 74 - 20 - BODY_Y - 32 -- (less the browser's bars, the padding, the footer)
local LIST_W = 420 -- (the section's list on the left; the picked item's page fills the rest)
local PAGE_GAP = 22
local PAGE_W = STORE_W - SITE_PAD_L - SITE_PAD_R - LIST_W - PAGE_GAP
local ROW_H = 80 -- a row: the name large, the status under it, the price at its right
local ROW_GAP = 5
local THUMB = 60
local TEXT_X = THUMB + 22 -- (where a row's words start, right of the thumbnail)
local NAME_SIZE = 30 -- the row's name: the biggest thing in it
local TAG_SIZE = 26 -- the price, or Owned / Maxed / Full in its place
local TAG_W = 108
local STATUS_SIZE = 16 -- the status line under the name ("Level 1 of 3")
-- The picked item's page, top to bottom: the picture, the name, the line about it, then (from
-- the bottom up) the till and the status over it.
local PIC_H = 168
local PAGE_NAME_Y, PAGE_NAME_H, PAGE_NAME_SIZE = PIC_H + 10, 40, 34
local DESC_Y = PAGE_NAME_Y + PAGE_NAME_H + 6
local TILL_H = 68
local STATUS_H = 26
local STATUS_UP = TILL_H + 10 -- (the status line's bottom, up from the page's)
local DESC_H = BODY_H - DESC_Y - STATUS_UP - STATUS_H - 8
local DESC_SIZES = { Theme.ReadSize, 16, 15, 14, 13 } -- (a longer line than fits steps down)
local STORE_ARM = 0.7 -- seconds after it opens before a key counts (it's still coming up)
local ORDER_GAP = 0.45 -- seconds between Enter's orders (the server takes one every 0.4)
local STORE_KEYS = "CareerStoreKeys"
local TILL_BUTTON_W = 156 -- (Config.RobuxBuy: the till's two buttons, each this wide)
local AMOUNT_W = 170 -- (rounds in bulk: the ×1 / ×10 / ×100 control at the status line's end)
local CHROME = Color3.fromRGB(32, 32, 36)
local ADDRESS = Color3.fromRGB(24, 24, 27)
local PAGE = Color3.fromRGB(17, 16, 18)
local PICTURE = Color3.fromRGB(10, 10, 12)

-- An item: its row in its section's list, and its page on the right (shown while it's picked).
-- `press` is its ORDER (the button's click; `byKey`: Enter, which says why when it can't).
type Entry = {
	section: string,
	order: number,
	name: string,
	row: TextButton,
	page: Frame,
	press: (byKey: boolean, pad: boolean?) -> (),
	robux: () -> (), -- (its Robux button's click, Config.RobuxBuy: nothing while it isn't showing)
	amount: (() -> ())?, -- (rounds in bulk: its amount on to the next step; nil for a row with none)
}

local storeGui: ScreenGui
local store: Frame
local storeStroke: UIStroke
local storeContent: Frame -- (everything in the window: hidden while the veil comes and goes)
local storeVeil: Frame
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
local lastOrderKey = 0 -- (os.clock: Enter's last order)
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

-- A row on the left: the picked one lit, a line down its edge and a thin ring round it (the arrow
-- keys move it: it has to be plain which one Enter orders); the one under the mouse half lit.
local hovered: Entry? = nil
local function styleRow(e: Entry, on: boolean)
	e.row.BackgroundTransparency = if on then 0.05 elseif e == hovered then 0.3 else 0.55
	local line = e.row:FindFirstChild("Line") :: Frame?
	if line then
		line.Visible = on
	end
	local ring = e.row:FindFirstChild("Pick") :: UIStroke?
	if ring then
		ring.Transparency = if on then 0.5 else 1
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
	if cur then
		StorePics.look(cur.section, cur.order) -- (its picture's loaded first, then its neighbours')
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

-- The key that orders, for whatever was used last (none on a touch screen).
local function orderKey(): string
	local last = UserInputService:GetLastInputType()
	if string.find(last.Name, "Gamepad", 1, true) then
		return "A"
	elseif last == Enum.UserInputType.Touch then
		return ""
	end
	return "Enter"
end

-- ORDER (or what stands in for it: OWNED, MAXED, FULL...), its key small beside it. The price
-- goes on the button's attributes for the page's till and the row to show.
local function orderButton(b: TextButton, price: number?, label: string?, count: number?)
	b:SetAttribute("Price", price)
	b:SetAttribute("Count", count)
	b:SetAttribute("State", if price then nil else label or "SOLD OUT")
	if not price then
		setButton(b, label or "SOLD OUT", false)
		return
	end
	local text = if count then string.format("ORDER %d", count) else "ORDER"
	local key = orderKey()
	if key ~= "" then
		text = string.format('%s  <font size="13" color="%s">%s</font>', text, MUTED_HEX, key)
	end
	setButton(b, text, coins() >= price)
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

-- The largest of `sizes` at which `text` (in Theme.Read, at Theme.ReadLine) fits a box `width` by
-- `height`; the smallest when none does. (So a longer line about an item than today's steps
-- down a size or two; it never runs into what's under it.)
local function readingSize(text: string, width: number, height: number, sizes: { number }): number
	for _, size in sizes do
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(text, size, Theme.Read, Vector2.new(width, 10000))
		end)
		if not ok then
			return sizes[1]
		elseif bounds.Y * Theme.ReadLine <= height then
			return size
		end
	end
	return sizes[#sizes]
end

type CardOpts = {
	name: string,
	desc: string,
	icon: string?, -- (Config.IconImages: else its own model, else the name stands in)
	model: string?, -- (the item whose own model shows with no icon: UI/ItemView)
	check: boolean?, -- (a "Bring tonight" box in the status's place)
	buy: { kind: string, id: string }?, -- (the thing as an order names it: its Robux button, Config.RobuxBuy)
	-- (Rounds in bulk, Shared.Economy's BULK_ROUNDS: the row's amount control. `mult` is the
	-- boxes an order is now, one of Economy.Bulk's; the control changes it, the row's refresh and
	-- its order read it.)
	amount: { mult: number }?,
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
	elseif ItemView.has(opts.model) then
		-- (No uploaded picture: the thing itself.)
		local view = Theme.new("Frame", {
			Name = "Model",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Parent = holder,
		})
		ItemView.set(view, opts.model)
	else
		local label = Theme.label({
			Size = UDim2.fromScale(1, 1),
			Font = Theme.Title,
			TextSize = textSize,
			TextColor3 = MUTED,
			TextTransparency = 0.45,
			Text = string.upper(opts.name),
			Parent = holder,
		})
		if opts.model then
			-- (Its still copy may not be here yet: the server's parts publish theirs as the night's
			-- built, and the store's laid out before that. Its name stands in until it is.)
			task.spawn(function()
				local t0 = os.clock()
				while os.clock() - t0 < 60 and not ItemView.has(opts.model) do
					task.wait(0.5)
				end
				if label.Parent and ItemView.has(opts.model) then
					label:Destroy()
					picture(holder, opts, size, textSize)
				end
			end)
		end
	end
end

-- An item: its row in the section's list (a thumbnail, the name large, a status line under it, the
-- price or Owned / Maxed at its right) and its page on the right (the picture large, the name,
-- the line about it, the status or the "Bring tonight" box, and the till: the price and ORDER).
-- `refresh` sets the page's parts; the row copies them.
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
	local ring = Theme.stroke(row, OFF, 1, 1)
	ring.Name = "Pick"
	Theme.new("Frame", {
		Name = "Line",
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.new(0, 3, 1, -20),
		BackgroundColor3 = OFF,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = row,
	})
	local thumb = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.fromOffset(THUMB, THUMB),
		BackgroundColor3 = PICTURE,
		BorderSizePixel = 0,
		Parent = row,
	})
	Theme.corner(thumb, 4)
	picture(thumb, opts, THUMB - 6, 12)
	-- The name: the row's biggest words. (It stops short of the price; a longer one ends in "...".)
	Theme.label({
		Name = "ItemName",
		Position = UDim2.fromOffset(TEXT_X, 9),
		Size = UDim2.new(1, -(TEXT_X + TAG_W + 20), 0, 36),
		Font = Theme.Title,
		TextSize = NAME_SIZE,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.name,
		Parent = row,
	})
	local sub = Theme.reading({
		Name = "Status",
		Position = UDim2.fromOffset(TEXT_X, 47),
		Size = UDim2.new(1, -(TEXT_X + 12), 0, 22),
		TextSize = STATUS_SIZE,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = "",
		Parent = row,
	})
	local tag = Theme.label({
		Name = "Price",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 9),
		Size = UDim2.fromOffset(TAG_W, 36),
		Font = Theme.Title,
		TextSize = TAG_SIZE,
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
		Size = UDim2.new(1, 0, 0, PIC_H),
		BackgroundColor3 = PICTURE,
		BorderSizePixel = 0,
		Parent = page,
	})
	Theme.corner(pic, 6)
	picture(pic, opts, PIC_H - 20, 34)
	-- (This page is hidden till its row's picked, and nothing hidden is fetched: Career/StorePics
	-- has the picture in before then, the row's thumbnail with it.)
	StorePics.add(shelf.Name, order, opts.icon, opts.model)
	Theme.label({
		Name = "ItemName",
		Position = UDim2.fromOffset(0, PAGE_NAME_Y),
		Size = UDim2.new(1, 0, 0, PAGE_NAME_H),
		Font = Theme.Title,
		TextSize = PAGE_NAME_SIZE,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Text = opts.name,
		Parent = page,
	})
	-- The line about it: the reading face, full strength, air between the lines.
	local desc = Theme.reading({
		Name = "About",
		Position = UDim2.fromOffset(0, DESC_Y),
		Size = UDim2.new(1, 0, 0, DESC_H),
		TextSize = readingSize(opts.desc, PAGE_W - 4, DESC_H, DESC_SIZES),
		TextColor3 = OFF,
		Text = opts.desc,
		Parent = page,
	})
	local status = Theme.reading({
		Name = "Status",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, -STATUS_UP),
		Size = UDim2.new(1, 0, 0, STATUS_H),
		TextSize = 16,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Text = "",
		Parent = page,
	})
	-- Rounds in bulk (Shared.Economy's BULK_ROUNDS, 2026-12-15, the owner: "you can press some
	-- thing to increase the amount you wanna buy by 10x, up to 2 times, so you can see how much
	-- it'd cost"): the amount control at the status line's right end, ×1 ×10 ×100, the one in force
	-- lit. A step's click picks it; X (a pad's X) goes on to the next and round again. The status
	-- line beside it says what the order is, the till what it costs.
	local amount = opts.amount
	local showAmount: ((number, string?) -> ())? = nil
	local function amountAt(): number
		for i, step in Config.Economy.Bulk do
			if amount and step.Mult == amount.mult then
				return i
			end
		end
		return 1
	end
	local function pickAmount(i: number)
		local step = Config.Economy.Bulk[i]
		if amount and step and amount.mult ~= step.Mult then
			click()
			amount.mult = step.Mult
			for _, fn in shopRefresh do -- (the row, the till and both buttons: the new order's)
				fn()
			end
		end
	end
	if amount then
		local labels = {}
		for i, step in Config.Economy.Bulk do
			labels[i] = "×" .. step.Mult
		end
		local _
		_, showAmount = Theme.steps({
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, 0, 1, -STATUS_UP),
			Size = UDim2.fromOffset(AMOUNT_W, STATUS_H),
			Parent = page,
		}, labels, 14, pickAmount)
		status.Size = UDim2.new(1, -(AMOUNT_W + 10), 0, STATUS_H)
		status.TextTruncate = Enum.TextTruncate.AtEnd
	end
	-- The till: the price (or OWNED, MAXED...: what stands in for one), how short you are, ORDER.
	local till = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, TILL_H),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		Parent = page,
	})
	Theme.corner(till, 6)
	local priceHead = Theme.label({
		Position = UDim2.fromOffset(14, 7),
		Size = UDim2.fromOffset(160, 14),
		Font = Theme.Title,
		TextSize = 13,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "PRICE",
		Parent = till,
	})
	local priceText = Theme.label({
		Position = UDim2.fromOffset(14, 21),
		Size = UDim2.fromOffset(160, 40),
		Font = Theme.Title,
		TextSize = 32,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = false,
		Text = "",
		Parent = till,
	})
	local short = Theme.reading({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -194, 0.5, 0),
		Size = UDim2.fromOffset(150, 20),
		TextSize = 14,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Text = "",
		Parent = till,
	})
	local button = Theme.button({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(170, 44),
		Font = Theme.Title,
		TextSize = 20,
		RichText = true, -- (its key, small beside ORDER)
		Text = "",
		BackgroundColor3 = C.Panel,
		Parent = till,
	})
	-- Config.RobuxBuy (2026-12-15, the owner: "there should be a button on the website to buy with
	-- either robux or cash"): the thing's Robux button, at ORDER's right while the thing is on
	-- Robux sale (Config.robuxOffer; the refresh below lays the two out). ORDER then reads the cash
	-- price and this one the Robux price, green and marked, so which is which is plain. Its click
	-- is the request "RobuxBuy" (server/Trolls.robuxBuy: Roblox's purchase prompt for that thing).
	local robuxButton: TextButton? = nil
	if Config.RobuxBuy and opts.buy then
		robuxButton = Theme.robuxButton({
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(TILL_BUTTON_W, 44),
			Font = Theme.Title,
			TextSize = 20,
			Visible = false,
			Parent = till,
		})
	end
	local function robuxPress()
		local buy = opts.buy
		if robuxButton and robuxButton.Visible and buy then
			click()
			showToast("Robux order · " .. opts.name)
			Net.Request:FireServer("RobuxBuy", buy.kind, buy.id, if amount then amount.mult else nil)
		end
	end
	-- ORDER, by the button or by Enter (`byKey`). With nothing to order (it's yours, maxed, full)
	-- or not enough cash the button's dimmed or gone and a click does nothing; Enter says which,
	-- where "Order placed" would go.
	-- With its Robux button showing (Config.RobuxBuy): the cash button orders for cash, and short
	-- of it says how short, the line Enter always gave (the store's own "not enough": the game's
	-- line is drawn under this window) and nothing more; Enter and a pad's A order for cash when
	-- there's enough, and press the Robux button when there isn't.
	local function press(byKey: boolean, pad: boolean?)
		if robuxButton and robuxButton.Visible then
			local price = button:GetAttribute("Price")
			local short_ = type(price) == "number" and coins() < price
			if short_ and byKey then
				robuxPress()
			elseif short_ then
				showToast(string.format("%s · %s short", opts.name, commas(math.max(0, price - coins()))))
			else
				click()
				onOrder()
			end
			return
		end
		if button.Visible and button.Active and button:GetAttribute("Offer") == true and (pad or not byKey) then
			-- (Short, and a pack covers it: the button reads GET CASH. Its click, or a pad's A, asks
			-- for Roblox's purchase prompt, the order going with it. A keyboard key never does:
			-- Enter says "short" below, as it always did.)
			click()
			robuxAsk = true
			onOrder()
			robuxAsk = false
		elseif button.Visible and button.Active and button:GetAttribute("Offer") ~= true then
			click()
			onOrder()
		elseif byKey then
			local price = button:GetAttribute("Price")
			if type(price) == "number" then
				showToast(string.format("%s · %s short", opts.name, commas(math.max(0, price - coins()))))
			else
				showToast(opts.name .. " · " .. titleCase(tostring(button:GetAttribute("State") or "Sold out")))
			end
		end
	end
	button.MouseButton1Click:Connect(function()
		press(false)
	end)
	if robuxButton then
		robuxButton.MouseButton1Click:Connect(robuxPress)
	end
	local parts: CardParts = { frame = row, status = status, button = button, desc = desc }
	if opts.check then
		local box = Theme.new("TextButton", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 0, 1, -STATUS_UP),
			Size = UDim2.fromOffset(200, STATUS_H),
			BackgroundTransparency = 1,
			Font = Theme.Title,
			TextSize = 20,
			TextColor3 = OFF,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "Bring tonight",
			AutoButtonColor = false,
			Visible = false,
			Parent = page,
		})
		Theme.new("UIPadding", { PaddingLeft = UDim.new(0, 28), Parent = box })
		local square = Theme.new("Frame", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, -28, 0.5, 0), -- (in the padding, left of the words)
			Size = UDim2.fromOffset(18, 18),
			BackgroundTransparency = 1,
			Parent = box,
		})
		Theme.stroke(square, OFF, 1.2, 0.2)
		local tick = Theme.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(10, 10),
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

	local entry: Entry = {
		section = shelf.Name,
		order = order,
		name = opts.name,
		row = row,
		page = page,
		press = press,
		robux = robuxPress,
		amount = if amount
			then function()
				pickAmount(amountAt() % #Config.Economy.Bulk + 1)
			end
			else nil,
	}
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
		-- (Config.RobuxBuy: is this thing on Robux sale, and for how much. Never without a cash price.)
		local forRobux: number? = nil
		if robuxButton and opts.buy and type(price) == "number" then
			local _, shown = Config.robuxOffer(player, opts.buy.kind, opts.buy.id, if amount then amount.mult else nil)
			forRobux = shown
		end
		if showAmount then
			-- (the step in force, and the key that goes on to the next: X on a keyboard and a pad)
			showAmount(amountAt(), if orderKey() == "" then "" else "X")
		end
		if robuxButton then
			robuxButton.Visible = forRobux ~= nil
		end
		button.Size = UDim2.fromOffset(if forRobux then TILL_BUTTON_W else 170, 44)
		button.Position = UDim2.new(1, if forRobux then -(12 + TILL_BUTTON_W + 8) else -12, 0.5, 0)
		priceHead.Size = UDim2.fromOffset(if forRobux then 172 else 160, 14)
		if type(price) == "number" and forRobux and robuxButton then
			-- The two buttons, side by side: the cash price on ORDER's (dimmed when the wallet's
			-- short, and still pressed: it says how short), the Robux price on the green one. The
			-- key that orders sits on the one Enter presses now. How short you are goes up beside
			-- PRICE: the buttons have taken its place.
			local short_ = wallet < price
			local key = orderKey()
			local hint = if key ~= ""
				then string.format('  <font size="13" color="%s">%s</font>', MUTED_HEX, key)
				else ""
			priceHead.Text = (if type(count) == "number" then string.format("PRICE FOR %d", count) else "PRICE")
				.. (if short_ then " · " .. commas(price - wallet) .. " SHORT" else "")
			priceText.Text = commas(price)
			priceText.TextColor3 = OFF
			priceText.Position = UDim2.fromOffset(14, 21)
			short.Text = ""
			button:SetAttribute("Offer", nil)
			button.Visible = true
			setButton(button, commas(price) .. (if short_ then "" else hint), not short_)
			button.Active = true
			robuxButton.Text = Theme.robuxText(forRobux, 13, if short_ then hint else "")
			tag.Text = commas(price)
			tag.TextColor3 = if short_ then MUTED else OFF
		elseif type(price) == "number" then
			priceHead.Text = if type(count) == "number" then string.format("PRICE FOR %d", count) else "PRICE"
			priceText.Text = commas(price)
			priceText.TextColor3 = OFF
			priceText.Position = UDim2.fromOffset(14, 21)
			-- (Short: how much; and, with Config.RobuxOffers and a pack on sale that covers it, the
			-- pack under it and GET CASH where the dimmed ORDER was. Nothing of it otherwise.)
			local pack, robux = nil, nil
			if wallet < price then
				pack, robux = Config.coinOffer(price - wallet)
			end
			if pack and robux then
				short.Text =
					string.format("%s short\n%s for %d Robux", commas(price - wallet), commas(pack.Coins), robux)
				short.Size = UDim2.fromOffset(190, 40)
				setButton(button, "GET CASH", true)
				button:SetAttribute("Offer", true)
			else
				short.Text = if wallet < price then commas(price - wallet) .. " short" else ""
				short.Size = UDim2.fromOffset(150, 20)
				button:SetAttribute("Offer", nil)
			end
			button.Visible = true
			tag.Text = commas(price)
			tag.TextColor3 = if wallet >= price then OFF else MUTED
		else
			local state = titleCase(tostring(button:GetAttribute("State") or ""))
			priceHead.Text = ""
			priceText.Text = state
			priceText.TextColor3 = MUTED
			priceText.Position = UDim2.fromOffset(14, 14) -- (no "PRICE" over it: in the till's middle)
			short.Text = ""
			button:SetAttribute("Offer", nil)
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
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = MUTED,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Visible = false,
		Parent = body,
	})
	Theme.new("UIListLayout", {
		Padding = UDim.new(0, ROW_GAP),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = f,
	})
	-- (a pixel clear all round: the picked row's ring isn't cut by the list's edge)
	Theme.new("UIPadding", {
		PaddingTop = UDim.new(0, 1),
		PaddingBottom = UDim.new(0, 1),
		PaddingLeft = UDim.new(0, 1),
		Parent = f,
	})
	sectionLists[name] = f
	return f
end

local coinsLabel: TextLabel

-- The footer's quiet line of keys, for whatever was used last (none on a touch screen).
local function keysLine(): string
	local key = orderKey()
	if key == "A" then
		return "D-pad: pick  ·  A: order  ·  B: log off"
	elseif key == "" then
		return ""
	end
	return "Arrow keys: pick  ·  Enter: order"
end

-- A list's rows as the store lays them (Config.StoreByPrice; 2026-12-17, the owner: "the price of
-- items should be listed from smallest to greatest", "for all the gear, weapons, whatever"): the
-- cheapest first by `price`, two of a price in the list's own order. Off: the list's own order.
local function byPrice(rows: { any }, price: (any) -> number): { any }
	local sorted = table.clone(rows)
	if not Config.StoreByPrice then
		return sorted
	end
	local at: { [any]: number } = {}
	for i, r in sorted do
		at[r] = i
	end
	table.sort(sorted, function(a, b)
		local pa, pb = price(a), price(b)
		if pa ~= pb then
			return pa < pb
		end
		return at[a] < at[b]
	end)
	return sorted
end

local function buildShop()
	storeGui = Theme.screen("CareerStore", 21)
	storeGui.Enabled = false
	store = Theme.new("Frame", {
		Name = "Browser",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(STORE_W, STORE_H),
		BackgroundColor3 = PAGE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = storeGui,
	})
	Theme.corner(store, 8)
	storeStroke = Theme.stroke(store, C.Stroke, 1.5, 1)
	storeScale = Theme.new("UIScale", { Parent = store })
	storeContent = Theme.new("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = store,
	})
	-- The veil it comes up and goes behind (veilStore): the page's colour, over everything in it.
	storeVeil = Theme.new("Frame", {
		Name = "Veil",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = PAGE,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10,
		Visible = false,
		Parent = store,
	})
	Theme.corner(storeVeil, 8)

	-- The browser: a tab, the address bar, LOG OFF. (The bar's top corners are the window's own
	-- round ones; the strip along its foot squares off the bottom two.)
	local chrome = Theme.new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = CHROME,
		BorderSizePixel = 0,
		Parent = storeContent,
	})
	Theme.corner(chrome, 8)
	Theme.new("Frame", {
		Name = "Foot",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundColor3 = CHROME,
		BorderSizePixel = 0,
		Parent = chrome,
	})
	local tab = Theme.new("Frame", {
		Position = UDim2.fromOffset(10, 7),
		Size = UDim2.fromOffset(230, 29),
		BackgroundColor3 = ADDRESS,
		BorderSizePixel = 0,
		ZIndex = 2,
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
		ZIndex = 2,
		Parent = chrome,
	})
	local addressRow = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = ADDRESS,
		BorderSizePixel = 0,
		Parent = storeContent,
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
		Parent = storeContent,
	})
	Theme.new("UIPadding", {
		PaddingLeft = UDim.new(0, SITE_PAD_L),
		PaddingRight = UDim.new(0, SITE_PAD_R),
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
	Theme.reading({
		Position = UDim2.fromOffset(0, 36),
		Size = UDim2.new(1, -240, 0, 18),
		TextSize = 14,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Text = "Tools and kit for night work. Yours the moment you order.",
		Parent = site,
	})
	Theme.reading({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 2),
		Size = UDim2.fromOffset(220, 16),
		TextSize = 13,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Text = "Account balance",
		Parent = site,
	})
	coinsLabel = Theme.label({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 20),
		Size = UDim2.fromOffset(220, 34),
		Font = Theme.Title,
		TextSize = 28,
		TextColor3 = OFF,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		Text = "",
		Parent = site,
	})
	local nav = Theme.new("Frame", {
		Position = UDim2.fromOffset(0, 64),
		Size = UDim2.new(1, -240, 0, 32),
		BackgroundTransparency = 1,
		Parent = site,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 28),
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
			TextSize = 22,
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
		Position = UDim2.fromOffset(0, BODY_Y),
		Size = UDim2.new(1, 0, 0, BODY_H),
		BackgroundTransparency = 1,
		Parent = site,
	})
	Theme.new("Frame", {
		Position = UDim2.fromOffset(LIST_W + PAGE_GAP // 2, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = C.Stroke,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Parent = body,
	})
	pages = Theme.new("Frame", {
		Name = "Pages",
		Position = UDim2.fromOffset(LIST_W + PAGE_GAP, 0),
		Size = UDim2.fromOffset(PAGE_W, BODY_H),
		BackgroundTransparency = 1,
		Parent = body,
	})
	StorePics.under(pages, PIC_H - 20, PAGE) -- (a copy of each picture, the page's size: `card` adds them)
	footLabel = Theme.reading({
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(0.6, 0, 0, 24),
		TextSize = 13,
		LineHeight = 1,
		TextColor3 = MUTED,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		Text = "",
		Parent = site,
	})
	toast = Theme.label({
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
		Size = UDim2.new(0.4, 0, 0, 24),
		Font = Theme.Title,
		TextSize = 18,
		TextColor3 = OFF,
		TextTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextWrapped = false,
		Text = "",
		Parent = site,
	})
	table.insert(shopRefresh, function()
		coinsLabel.Text = commas(coins())
		local keys = keysLine()
		footLabel.Text = string.format("Loot bag: %d slots.", bagSlots())
			.. (if keys ~= "" then "     " .. keys else "")
	end)

	-- Upgrades: a level at a time, kept for good. (And the gear that's a perk, a row's `perk`:
	-- Shared's SKIMMER_PERK, the card skimmer. Each stands right after the upgrade it needs, so
	-- the rows are numbered as they're laid, not by the upgrades' own list.)
	local up = section(body, "UPGRADES")
	-- (The rows as the lists have them: each upgrade, then the gear that's its perk.)
	local upRows: { { u: any, g: any? } } = {}
	for _, u in Shared.Upgrades do
		if u.unsold then
			continue -- (Shared: Second chance while the truck's mode gives every heart)
		end
		table.insert(upRows, { u = u })
		for _, g in Shared.Gear do
			if g.perk and g.needs and g.needs.upgrade == u.id then
				table.insert(upRows, { u = u, g = g })
			end
		end
	end
	-- (Config.StoreByPrice: by a row's first level, a perk's gear by its own price.)
	upRows = byPrice(upRows, function(r)
		return if r.g then (tonumber(r.g.price) or 0) else (tonumber(r.u.prices[1]) or 0)
	end)
	for upRow, r in upRows do
		local u, g = r.u, r.g
		if g then
			-- (Bought as the gear it is, server Upgrades.buyGear: the same order, the same saved key.)
			card(up, upRow, {
				name = g.name,
				desc = g.desc,
				icon = Config.IconImages["Career" .. g.id] or Config.IconImages["Career" .. u.id],
				buy = { kind = "Gear", id = g.id },
			}, function(c)
				local owned = Shared.owns(player, g.id)
				local need = if owned then nil else Shared.gearNeeds(player, g.id)
				c.status.Text = if need
					then "Needs " .. need
					elseif owned then "Bought: yours for good"
					else "One level, kept for good"
				orderButton(c.button, if owned or need then nil else g.price, if need then "LOCKED" else "MAXED")
			end, function()
				ordered(g.name, function()
					send("Drive", { career = "Gear", id = g.id })
				end)
			end)
			continue
		end
		local opts = {
			name = u.name,
			desc = u.desc,
			icon = Config.IconImages["Career" .. u.id],
			buy = { kind = "Upgrade", id = u.id },
		}
		card(up, upRow, opts, function(c)
			local lv = tonumber(player:GetAttribute(Shared.upgradeAttr(u.id))) or 0
			local top = #u.prices
			c.status.Text = if top == 1
				then (if lv > 0 then "Bought: yours for good" else "One level, kept for good")
				else string.format("Level %d of %d", math.min(lv, top), top)
			if u.id == "Lives" and Config.Economy.LIVES_MODE_CAP then
				-- (Shared.Economy's LIVES_MODE_CAP: the truck's mode is the most hearts there are, so
				-- the line says what this session's mode is and where that stops them.)
				local mode = gs:GetAttribute("Difficulty")
				local most = Config.getMode(mode).Lives or 1
				c.status.Text ..= string.format(
					"  ·  %s mode: %s at most",
					tostring(mode or Config.DefaultMode),
					if most == 1 then "1 heart" else most .. " hearts"
				)
			end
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
	local gearRows = {}
	for _, g in Shared.Gear do
		if not g.perk then -- (a perk: it's with the upgrades, above)
			table.insert(gearRows, g)
		end
	end
	-- (Config.StoreByPrice: by its price, a pack's for what comes in packs.)
	gearRows = byPrice(gearRows, function(g)
		return tonumber(g.price) or 0
	end)
	for i, g in gearRows do
		local opts = {
			name = g.name,
			desc = g.desc,
			icon = Config.IconImages["Career" .. g.id] or (g.hotbar and Config.IconImages[g.hotbar]),
			model = g.id, -- (no picture: the thing itself, where there's a still copy of it: the flying packs)
			check = g.kind == "tool" or g.kind == "basic",
			buy = { kind = "Gear", id = g.id },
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
				-- (Config.BareStart: a new player's bat was never theirs to lose)
				-- (GEAR_FOREVER, 2026-12-15: nothing bought can be dropped or lost: the perks' own line)
				c.status.Text = if g.kind ~= "basic"
					then (if Shared.GearForever then "Kept for good" else "Yours till it's lost")
					elseif Config.BareStart then "Not in your kit"
					else "Lost on a job"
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
	-- The list's rows and each one's place: the guns, the gun lights, then a row of rounds for each
	-- gun that has them (`was`: its place in that order). Config.StoreByPrice: one list by price,
	-- the cheapest first, a row of rounds by one box's; so the rounds and the lights come first.
	local weaponRows: { { kind: string, of: any, was: number, price: number } } = {}
	for i, gun in Config.Gear do
		table.insert(weaponRows, { kind = "gun", of = gun, was = i, price = tonumber(gun.Price) or 0 })
	end
	for i, perk in Config.Perks do
		table.insert(weaponRows, { kind = "light", of = perk, was = 40 + i, price = tonumber(perk.Price) or 0 })
	end
	if Config.Economy.AMMO then
		for i, gun in Config.Gear do
			if typeof(gun.Box) == "table" then
				local price = tonumber(gun.Box.Price) or 0
				table.insert(weaponRows, { kind = "box", of = gun, was = 50 + i, price = price })
			end
		end
	end
	local weaponAt: { [string]: { [any]: number } } = { gun = {}, light = {}, box = {} }
	local priced = byPrice(weaponRows, function(row)
		return row.price
	end)
	for i, r in priced do
		weaponAt[r.kind][r.of] = if Config.StoreByPrice then i else r.was
	end
	for _, gun in Config.Gear do
		local i = weaponAt.gun[gun]
		local opts = {
			name = gun.Title or gun.Name,
			-- (the game's own line, less "yours to keep": out here it's yours till it's lost)
			desc = (string.gsub(gun.Description or "", ", yours to keep", "")),
			icon = Config.IconImages[gun.Id],
			model = gun.Id,
			check = true, -- (its "Bring tonight" box once it's yours)
			buy = { kind = "Gun", id = gun.Id },
		}
		card(guns, i, opts, function(c)
			local owned = player:GetAttribute(Config.gearAttr(gun.Id)) == true
				and player:GetAttribute("Lent_" .. gun.Id) ~= true
			local floor = owned and player:GetAttribute(Shared.outAttr(gun.Id)) == true
			c.status.Visible = not owned or floor
			c.status.Text = if floor
				then "On the floor"
				elseif Shared.GearForever then "Kept for good"
				else "Yours till it's lost"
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
	for _, perk in Config.Perks do
		local title = tostring(perk.Title or perk.Name)
		title = string.upper(string.sub(title, 1, 1)) .. string.sub(title, 2)
		local opts = {
			name = title,
			desc = perk.Description or "",
			icon = Config.IconImages[perk.Id],
			buy = { kind = "Perk", id = perk.Id },
		}
		card(guns, weaponAt.light[perk], opts, function(c)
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
		buy = { kind = "Ammo", id = "Pistol" },
	}
	if Config.Economy.AMMO then
		-- Shared.Economy's AMMO (2026-12-14, the owner: "each gun you can buy ammo, dependent on the
		-- fire rate of the gun"): a row of rounds for every gun, there once the gun is theirs. An
		-- order is a box, or what's left under the most the gun carries for its share of the price
		-- (Config.ammoOffer; server Career/Upgrades.buyAmmo agrees).
		-- Rounds in bulk (Shared.Economy's BULK_ROUNDS, 2026-12-15): the row's amount control steps
		-- the order ×1, ×10, ×100 (`amount`, back at ×1 each time the computer's opened). The order
		-- is whole boxes for the truck's reserve, the gun filled from it (server/Gun.topUp): the
		-- status line says how many rounds it is, how many more come free and what's in the truck
		-- now; the till and both buttons price all of it (Config.bulkOffer, the server's too).
		for _, gun in Config.Gear do
			local box = gun.Box
			if typeof(box) ~= "table" then
				continue
			end
			-- (A row with words of its own for what it fires, AmmoTitle / AmmoLine / AmmoUnit: Shared's
			-- ORBITAL_STRIKE, whose rounds are beacons. Its picture is the thing itself.)
			local title = gun.AmmoTitle or ((gun.Title or gun.Name) .. " ammo")
			local unit = if typeof(gun.AmmoUnit) == "table" then gun.AmmoUnit else nil
			local amount = if Config.bulkRounds() then { mult = 1 } else nil
			if amount then
				table.insert(bulkAmounts, amount)
			end
			local opts = {
				name = title,
				desc = gun.AmmoLine or string.format(
					if amount
						then "A box: %d shots, about %d seconds of the trigger held. It carries %d; the rest "
							.. "waits in the truck and fills it at base, at a job's start and here."
						else "A box: %d shots, about %d seconds of the trigger held. It carries %d.",
					box.Count,
					Config.Economy.BoxSeconds,
					Config.carries(player, gun) or gun.Cap -- (Shared.CareerPerks' Ammo: more with "Deep pockets")
				),
				icon = if unit then nil else Config.IconImages.Ammo,
				model = if unit then (gun.AmmoModel or gun.Id) else nil,
				buy = { kind = "Ammo", id = gun.Id },
				amount = amount,
			}
			card(guns, weaponAt.box[gun], opts, function(c)
				c.frame.Visible = player:GetAttribute(Config.gearAttr(gun.Id)) == true
				if amount then
					local n, free, price = Config.bulkOffer(player, gun, amount.mult)
					local stock = Config.thousands(Config.reserve(player, gun))
					c.status.Text = if n and free
						then string.format(
							"%s %s%s · %s in the truck",
							Config.thousands(n),
							if unit then unit[if n == 1 then 1 else 2] else "rounds",
							if free > 0 then string.format(" +%s free", Config.thousands(free)) else "",
							stock
						)
						else string.format("%s in the truck", stock)
					orderButton(c.button, price, "RESERVE FULL")
					return
				end
				local have = tonumber(player:GetAttribute(gun.AmmoAttr or Config.AmmoAttr)) or 0
				c.status.Text = string.format("Have %d / %d", have, Config.carries(player, gun) or gun.Cap)
				local n, price = Config.ammoOffer(player, gun)
				orderButton(c.button, price, "FULL", n)
			end, function()
				ordered(title, function()
					send("Drive", { career = "Ammo", id = gun.Id, count = if amount then amount.mult else nil })
				end)
			end)
		end
	else
		-- (Config.StoreByPrice: the one box of rounds is the cheapest thing here, so the first.)
		card(guns, if Config.StoreByPrice then 0 else 50, ammo, function(c)
			local have = tonumber(player:GetAttribute(Config.AmmoAttr)) or 0
			c.status.Text = string.format("Have %d / %d", have, Config.MaxAmmo)
			orderButton(c.button, if have + pack.Count <= Config.MaxAmmo then pack.Price else nil, "FULL")
		end, function()
			ordered("Box of rounds", function()
				send("Drive", { career = "Ammo" })
			end)
		end)
	end

	-- Pranks: the trolls a Career round can use (Config.trollAvailable: never another night's own,
	-- like the Bigfoot), the same packs for the same price. The button orders the biggest pack you
	-- can pay for that fits under its cap (as the buy confirm did).
	-- (Config.LobbyPranks off: Config.Shop is empty, so no section and nothing below to list.)
	local pranks = if #Config.Shop > 0 then section(body, "PRANKS") else nil :: any
	-- (Config.StoreByPrice: by a prank's cheapest pack.)
	local prankRows = byPrice(Config.Shop, function(troll)
		local least = math.huge
		for _, p in troll.Packs or {} do
			least = math.min(least, tonumber(p.Price) or math.huge)
		end
		return least
	end)
	for i, troll in prankRows do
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

-- The store's keys ------------------------------------------------------------------------------
-- The picked row is the keyboard's: up / down move it, left / right change the section, Enter
-- orders it (the row's own `press`: ORDER's click).

-- The shown section's rows, top to bottom (the ones in the list now).
local function shownRows(): { Entry }
	local rows = {}
	for _, e in entries do
		if e.section == shownSection and e.row.Visible then
			table.insert(rows, e)
		end
	end
	table.sort(rows, function(a, b)
		return a.order < b.order
	end)
	return rows
end

-- Scroll `e`'s list so its row is in view (the keys can pick one past the edge). Twice, a frame
-- apart: the second look is after the list has moved, and settles what the first left over.
local function reveal(e: Entry)
	local frame = sectionLists[e.section]
	if not frame then
		return
	end
	task.spawn(function()
		for _ = 1, 2 do
			local top = e.row.AbsolutePosition.Y - frame.AbsolutePosition.Y
			local over = top + e.row.AbsoluteSize.Y - frame.AbsoluteSize.Y
			if top < 0 then
				frame.CanvasPosition += Vector2.new(0, top - 2)
			elseif over > 0 then
				frame.CanvasPosition += Vector2.new(0, over + 2)
			end
			task.wait()
		end
	end)
end

local function stepRow(by: number)
	local rows = shownRows()
	if #rows == 0 then
		return
	end
	local at = table.find(rows, picked[shownSection]) or 1
	local to = rows[math.clamp(at + by, 1, #rows)]
	if to ~= picked[shownSection] then
		click()
		picked[shownSection] = to
		showPicked()
	end
	reveal(to)
end

local function stepSection(by: number)
	local at = table.find(SECTIONS, shownSection) or 1
	local to = math.clamp(at + by, 1, #SECTIONS)
	if to ~= at then
		click()
		showSection(SECTIONS[to])
	end
end

-- Enter: the picked item's ORDER, if there's one picked (an empty list has none). One every
-- ORDER_GAP at most; what it costs and whether you can pay are read fresh first.
local function orderPicked(pad: boolean?)
	local t = os.clock()
	if t - lastOrderKey < ORDER_GAP then
		return
	end
	refreshShop()
	local e = picked[shownSection]
	if not e or not e.row.Visible then
		return
	end
	lastOrderKey = t
	e.press(true, pad)
end

local STORE_KEY: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Up] = "up",
	[Enum.KeyCode.Down] = "down",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.Right] = "right",
	[Enum.KeyCode.Return] = "enter",
	[Enum.KeyCode.KeypadEnter] = "enter",
	[Enum.KeyCode.DPadUp] = "up",
	[Enum.KeyCode.DPadDown] = "down",
	[Enum.KeyCode.DPadLeft] = "left",
	[Enum.KeyCode.DPadRight] = "right",
	[Enum.KeyCode.ButtonA] = "pad", -- (Enter's, and the one key that presses the Robux offer's GET CASH)
	[Enum.KeyCode.ButtonB] = "back",
}
-- (Rounds in bulk: X, a pad's X too, steps the picked rounds row's amount. Bound only with the
-- switch on: off, X at the computer is whatever it was.)
if Config.bulkRounds() then
	STORE_KEY[Enum.KeyCode.X] = "amount"
	STORE_KEY[Enum.KeyCode.ButtonX] = "amount"
end

-- A key by name: "up" | "down" | "left" | "right" | "enter" | "back" | "amount". (The keys below, and the
-- server's debug `career shopkey`, through "CareerShopKey".)
local function storeKey(name: string)
	if not atComputer then
		return
	elseif name == "up" then
		stepRow(-1)
	elseif name == "down" then
		stepRow(1)
	elseif name == "left" then
		stepSection(-1)
	elseif name == "right" then
		stepSection(1)
	elseif name == "enter" or name == "pad" then
		orderPicked(name == "pad")
	elseif name == "click" then
		-- (a test's hand on the picked item's button, the server's debug `career shopkey click`)
		refreshShop()
		local e = picked[shownSection]
		if e and e.row.Visible then
			e.press(false)
		end
	elseif name == "robux" then
		-- (...and on its Robux button, Config.RobuxBuy: `career shopkey robux`)
		refreshShop()
		local e = picked[shownSection]
		if e and e.row.Visible then
			e.robux()
		end
	elseif name == "amount" then
		-- (rounds in bulk: the picked row's amount on a step; a row with no control does nothing)
		local e = picked[shownSection]
		if e and e.row.Visible and e.amount then
			e.amount()
		end
	elseif name == "back" then
		closeComputer()
	end
end

-- Sunk while you're on it: the arrows don't walk you off the stool, Enter and A go nowhere else.
-- (Nothing counts in its first moments: the window's still coming up.)
local function onStoreKey(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local name = STORE_KEY[input.KeyCode]
	if not atComputer or not name then
		return Enum.ContextActionResult.Pass
	end
	if state == Enum.UserInputState.Begin and os.clock() - openedAt >= STORE_ARM then
		storeKey(name)
	end
	return Enum.ContextActionResult.Sink
end

local function bindStoreKeys(on: boolean)
	if not on then
		ContextActionService:UnbindAction(STORE_KEYS)
		return
	end
	local keys = {}
	for key in STORE_KEY do
		table.insert(keys, key)
	end
	ContextActionService:BindActionAtPriority(
		STORE_KEYS,
		onStoreKey,
		false,
		Enum.ContextActionPriority.High.Value, -- (over walking, jumping and the hotbar's)
		table.unpack(keys)
	)
end

-- As big as the screen lets it be: whole on a small one, grown on a big one (with room left round
-- it), so the words are never smaller than they need be.
local function fitStore()
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(STORE_W, STORE_H)
	local s = math.min((vp.X - 24) / STORE_W, (vp.Y - 24) / STORE_H)
	if s > 1 then
		s = math.max(1, math.min((vp.X - 96) / STORE_W, (vp.Y - 96) / STORE_H))
	end
	storeScale.Scale = math.clamp(s, STORE_SCALE_MIN, STORE_SCALE_MAX)
end

-- The window there or not, all at once (under the veil).
local function setStoreShown(on: boolean)
	storeContent.Visible = on
	store.BackgroundTransparency = if on then 0 else 1
	storeStroke.Transparency = if on then 0 else 1
end

-- Up or away behind its veil: the veil darkens where the window stands, the window's swapped in
-- or out under it, and the veil clears. `my`: the computer's serial (a later open or close wins).
local function veilStore(show: boolean, my: number)
	local cover, clear = if show then 0.12 else 0.1, if show then 0.22 else 0.12
	if show then
		storeGui.Enabled = true
		setStoreShown(false)
		storeVeil.BackgroundTransparency = 1
	end
	storeVeil.Visible = true
	Theme.tween(storeVeil, cover, { BackgroundTransparency = 0 })
	task.delay(cover + 0.01, function()
		if my ~= computerSerial then
			return
		end
		setStoreShown(show)
		Theme.tween(storeVeil, clear, { BackgroundTransparency = 1 })
		task.delay(clear + 0.01, function()
			if my == computerSerial then
				storeVeil.Visible = false
				if not show then
					storeGui.Enabled = false
				end
			end
		end)
	end)
end

-- Onto the screen: the camera eases in, then the store comes up. (`onSection`: the one to open
-- on, any case: the server's debug `career shop gear`.)
local function openComputer(onSection: any)
	local want = if typeof(onSection) == "string" then string.upper(onSection) else nil
	if atComputer then
		if want and sectionLists[want] then
			showSection(want) -- (already on it: just the section asked for)
		end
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
	bindStoreKeys(true)
	fitStore()
	for _, amount in bulkAmounts do
		amount.mult = 1 -- (rounds in bulk: every row's amount starts at one box)
	end
	setStoreShown(false) -- (one still on its way out from a moment ago: gone, this one comes up fresh)
	storeVeil.Visible = false
	if want and sectionLists[want] then
		showSection(want)
	end
	refreshShop()
	StorePics.warm() -- (the pictures back in memory while the camera's on its way: the picked row's first)
	task.delay(0.4, function()
		if my == computerSerial and atComputer then
			veilStore(true, my)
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
	bindStoreKeys(false)
	veilStore(false, my)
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
		fitStore() -- (a window resized meanwhile)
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
-- A day brawl's sky (Shared's BRAWL_DAY; the owner, 2026-12-16: "players should be able to fight
-- in night or day time"): the morning's, with the sun where the brawl's clock has it, the early
-- afternoon (11 AM to 7 PM). The colour is client Career/World's DAY grade.
local BRAWL_SKY: { [string]: any } = table.clone(DAY)
BRAWL_SKY.ClockTime = 14.6

-- Base camp's corner (x 4600..4950, z 600..950, docs/CAREER.md), a little over.
local function inCorner(p: Vector3): boolean
	return p.X > 4590 and p.X < 4960 and p.Z > 590 and p.Z < 960 and p.Y < 400
end

-- Day here: a Career session, not on a heist, and `p` in base camp's corner.
local function daylight(p: Vector3): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") ~= "Heist" and inCorner(p)
end

-- ...or a day brawl on (GameState BrawlDay: from under the fade out to under the fade home) and
-- `p` anywhere in the Career box (client Career/World's REGION) or a little past its sides (a
-- camera behind someone at the ground's edge; World's DAY_BRIM), at any height: fighters fly.
local BOX = { x0 = 3000, x1 = 5000, z0 = -1000, z1 = 1000 }
local BRAWL_BRIM = 400
local function brawlDay(p: Vector3): boolean
	return gs:GetAttribute("BrawlDay") == true
		and gs:GetAttribute("Mode") == "Career"
		and p.X > BOX.x0 - BRAWL_BRIM
		and p.X < BOX.x1 + BRAWL_BRIM
		and p.Z > BOX.z0 - BRAWL_BRIM
		and p.Z < BOX.z1 + BRAWL_BRIM
end

-- Inside the truck's cargo box the picture is the one outside it (2026-12-13, the owner: "when
-- im in the truck, like the one with the computer and where we put the loot, the outside and
-- inside color changes, and its a weird effect ... ideally the colors would always be like the
-- outside one"). The box's two areas keep their sound (the room's reverb, the crickets turned
-- down) and no longer carry a grade of their own, so the colour is the area's beneath: base
-- camp's morning, or the town's street at night (Areas.gradeAt). true: TRUCK_GRADE by night and
-- TRUCK_DAY by day inside the box, as it was.
local TRUCK_OWN_LIGHT = false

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
-- (`want`: the value asked for. Base camp's morning and a day brawl's afternoon hold different
-- ones, and going from one to the other is a new value over the same night.)
type Held = { inst: Instance, key: string, night: any, ours: any, want: any }
local held: { [string]: Held } = {}
local function hold(id: string, inst: Instance, key: string, v: any)
	local h = held[id]
	local live = (inst :: any)[key]
	if h and h.inst == inst and live == h.ours and h.want == v then
		return
	end
	if not h or h.inst ~= inst then
		h = { inst = inst, key = key, night = live, ours = nil, want = v }
		held[id] = h
	elseif live ~= h.ours then
		h.night = live -- (someone else's write)
	end
	local cur = h :: Held
	(inst :: any)[key] = v
	cur.ours = (inst :: any)[key] -- (as it reads back)
	cur.want = v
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

-- The land past the town's edge, in a day brawl. The town's ground is a square of terrain two
-- thousand studs across that stops dead: the night never shows it (the dark and the mist take the
-- rim), and from a day brawl's sky, where fighters fly, it was a green square with nothing round
-- it. So farmland runs on from under the ground's edge to where the haze takes it: flat fields,
-- pasture mostly, some hay, a dark crop, turned earth; small by the town and the largest a part can
-- be far off. (Fields and not one lawn: parts that far from the camera are lit in steps, and one
-- colour showed them as square bands round the town. The same fields for everyone: one seed.)
-- Parts on this client only, nothing to stand on, hit or aim at, there while a day brawl's sky is
-- held and gone with it.
local FIELD_IN = 40 -- studs in under the ground's edge (from far off the edge is drawn short of where it is)
local FIELD_DROP = 1.5 -- below the ground's top
local FIELD_RINGS = { { 1472, 256 }, { 2496, 512 }, { 4544, 1024 }, { 16832, 2048 } } -- { out to (studs from the middle), a field's side }
local FIELD_COLORS: { { any } } = { -- { share, colour }
	{ 22, Color3.fromRGB(70, 84, 54) },
	{ 16, Color3.fromRGB(78, 92, 56) },
	{ 14, Color3.fromRGB(62, 80, 52) },
	{ 12, Color3.fromRGB(88, 98, 60) },
	{ 12, Color3.fromRGB(118, 112, 70) },
	{ 8, Color3.fromRGB(104, 104, 64) },
	{ 10, Color3.fromRGB(54, 72, 48) },
	{ 5, Color3.fromRGB(98, 86, 66) },
}
local fieldsFolder: Folder? = nil
local function fields(on: boolean)
	if not on then
		if fieldsFolder then
			fieldsFolder:Destroy()
			fieldsFolder = nil
		end
		return
	end
	if fieldsFolder then
		return
	end
	local map = workspace:FindFirstChild("Map")
	local career = map and map:FindFirstChild("Career")
	local hood = career and career:FindFirstChild("Neighborhood")
	local y = (tonumber(hood and hood:GetAttribute("Ground")) or 2) - FIELD_DROP - 0.5
	local folder = Instance.new("Folder")
	folder.Name = "BrawlDayFields"
	local rng = Random.new(7)
	local shares = 0
	for _, c in FIELD_COLORS do
		shares += c[1]
	end
	local function color(): Color3
		local r = rng:NextNumber() * shares
		for _, c in FIELD_COLORS do
			r -= c[1]
			if r <= 0 then
				return c[2]
			end
		end
		return FIELD_COLORS[1][2]
	end
	local function fill(ax: number, bx: number, az: number, bz: number, side: number)
		local nx = math.max(1, math.ceil((bx - ax) / side - 0.001))
		local nz = math.max(1, math.ceil((bz - az) / side - 0.001))
		local w, d = (bx - ax) / nx, (bz - az) / nz
		for i = 1, nx do
			for j = 1, nz do
				local part = Instance.new("Part")
				part.Name = "Field"
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
				part.Material = Enum.Material.Grass
				part.Color = color()
				part.Size = Vector3.new(w, 1, d)
				part.Position = Vector3.new(ax + (i - 0.5) * w, y, az + (j - 0.5) * d)
				part.Parent = folder
			end
		end
	end
	local cx, cz = (BOX.x0 + BOX.x1) / 2, (BOX.z0 + BOX.z1) / 2
	local a = (BOX.x1 - BOX.x0) / 2 - FIELD_IN
	for _, ring in FIELD_RINGS do
		local b, side = ring[1], ring[2]
		fill(cx - b, cx - a, cz - b, cz + b, side)
		fill(cx + a, cx + b, cz - b, cz + b, side)
		fill(cx - a, cx + a, cz - b, cz - a, side)
		fill(cx - a, cx + a, cz + a, cz + b, side)
		a = b
	end
	folder.Parent = workspace
	fieldsFolder = folder
end

-- (`values`: DAY, or a day brawl's BRAWL_SKY.)
-- (`look`, Shared's BRAWL_WEATHER: a brawl's time and weather, client Career/BrawlWeather's look.
-- `values` is then its own, and the clouds, the sun's rays and the stars are as it has them. A
-- night's weather keeps the woods' backdrop and has no fields: nobody sees that far.)
local function sky(on: boolean, values: { [string]: any }?, look: any?)
	local sun = look == nil or look.sun == true
	backdrop(on and sun)
	fields(on and (values == BRAWL_SKY or (look ~= nil and sun)))
	if not on then
		for id, h in held do
			pcall(function()
				(h.inst :: any)[h.key] = h.night
			end)
			held[id] = nil
		end
		return
	end
	for k, v in values or DAY do
		hold("Lighting." .. k, Lighting, k, v)
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds and (tonumber(gs:GetAttribute("Rain")) or 0) <= 0.01 then -- (a storm's sky is Rain's)
		for k, v in (if look then look.clouds else DAY_CLOUDS) or {} do
			hold("Clouds." .. k, clouds, k, v)
		end
	end
	local rays = Lighting:FindFirstChildOfClass("SunRaysEffect")
	if rays and (look == nil or look.rays ~= nil) then
		hold("SunRays", rays, "Intensity", if look then look.rays else DAY_RAYS)
	end
	local stars = Lighting:FindFirstChildOfClass("Sky")
	if stars and look and look.stars ~= nil then
		hold("Stars", stars, "StarCount", look.stars)
	end
end

-- A brawl's look at `p` (Shared's BRAWL_WEATHER): the one this match has, anywhere a day brawl's
-- sky would be held. Nil for a plain night or day, and always with the switch off.
local function brawlLook(p: Vector3): any
	local look = BrawlWeather.look()
	if
		look
		and gs:GetAttribute("Mode") == "Career"
		and p.X > BOX.x0 - BRAWL_BRIM
		and p.X < BOX.x1 + BRAWL_BRIM
		and p.Z > BOX.z0 - BRAWL_BRIM
		and p.Z < BOX.z1 + BRAWL_BRIM
	then
		return look
	end
	return nil
end
local lookHeld: any = nil -- (the look whose values are held: a new one starts from the night as it was)

local function registerAreas()
	ctx.Areas.register({
		name = "CareerBase",
		contains = daylight,
		grade = BASE_GRADE,
		woods = 0, -- (no crickets by day: World's birdsong there instead)
		reverb = Enum.ReverbType.ParkingLot,
		priority = 4,
	})
	-- (The truck's box: its own sound, and its own colour only with TRUCK_OWN_LIGHT.)
	ctx.Areas.register({
		name = "CareerTruck",
		contains = inTruck,
		grade = if TRUCK_OWN_LIGHT then TRUCK_GRADE else nil,
		woods = 0.12,
		reverb = Enum.ReverbType.Room,
		priority = 8,
	})
	ctx.Areas.register({
		name = "CareerTruckDay",
		contains = function(p: Vector3): boolean
			return (daylight(p) or brawlDay(p)) and inTruck(p)
		end,
		grade = if TRUCK_OWN_LIGHT then TRUCK_DAY else nil,
		woods = 0,
		reverb = Enum.ReverbType.Room,
		priority = 9,
	})
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		local brawl = cam ~= nil and brawlDay(cam.CFrame.Position)
		local look = if cam then brawlLook(cam.CFrame.Position) else nil
		local on = brawl or look ~= nil or (cam ~= nil and daylight(cam.CFrame.Position))
		if look ~= lookHeld then
			-- (Another look, or none: what the last one held goes back first, in this same frame.)
			lookHeld = look
			if next(held) ~= nil then
				sky(false)
			end
		end
		if on or next(held) ~= nil then
			sky(on, if look then look.sky(BRAWL_SKY) elseif brawl then BRAWL_SKY else DAY, look)
		end
	end)
end

-- The menu (server Session's END_MENU; 2026-12-16, the owner: "so players dont have to go to the
-- truck to end the night, make it so there's some way or thing they can click to see the
-- options, so they can end the night from some menu pop up"). A chip in the bottom right corner,
-- left of the police music's and in its look, while a job or a town brawl runs and the server
-- says the menu is on (GameState CareerEndMenu): MENU_KEY's cap and MENU. A click on it (the
-- cursor key frees the mouse), a tap, MENU_KEY or a pad's MENU_PAD opens the pop-up; the same
-- again, KEEP PLAYING, Backspace / Esc or a pad's B shuts it. The cursor is free while it's up
-- and locked again after. It never opens over the job board's panels, the store, a cutscene,
-- the opening or another card (Controls.isMenuOpen), nor while a line is being typed.
--   END THE NIGHT (END THE BRAWL in one): the board's own question (endPanel), saying what comes
--     home and what's lost; its HEAD HOME sends "Drive" { career = "EndNight", menu = true }.
--   CALL IT OFF, in its place while the crew's notice runs: "Drive" { career = "EndNightOff" }.
--   KEEP PLAYING: shuts it.
-- The server decides all of it and says why not on the screen. No chip and no key without
-- CareerEndMenu (END_MENU false there).
local MENU_KEY = Enum.KeyCode.P
local MENU_PAD = Enum.KeyCode.ButtonSelect
local MENU_ACTION = "CareerMenu"
local CHIP_W, CHIP_H = 56, 64 -- (the police music's chip, Career/Heat: it stands beside it)
local GOLD = Color3.fromRGB(255, 196, 90) -- (the hotbar's key caps)
local menuChip: TextButton
local menuLine: TextLabel
local menuEnd: TextButton
local menuOff: TextButton
local menuKeep: TextButton

local function nowhere(): BasePart?
	return nil
end

-- A pad's highlight on `button` (nothing with a mouse or a finger: they point).
local function pick(button: GuiButton)
	local last = UserInputService:GetLastInputType()
	if string.sub(last.Name, 1, 7) == "Gamepad" then
		GuiService.SelectedObject = button
	end
end

-- Is the menu there to open: a job or a brawl running, the server's say, nothing playing.
local function menuLive(): boolean
	return here()
		and gs:GetAttribute("Phase") == "Playing"
		and gs:GetAttribute("CareerPhase") == "Heist"
		and gs:GetAttribute("CareerEndMenu") == true
		and not player:GetAttribute("InCutscene")
end

-- What the pop-up offers now: the way home, or, with the notice running, its call-off.
local function refreshMenu()
	local departs = gs:GetAttribute("CareerDeparts") or 0
	local left = departs - workspace:GetServerTimeNow()
	local leaving = departs > 0 and left > 0
	local brawl = gs:GetAttribute("CareerBrawl") == true
	menuEnd.Text = if brawl then "END THE BRAWL" else "END THE NIGHT"
	menuEnd.Visible = not leaving
	menuOff.Visible = leaving
	menuLine.Text = if leaving
		then string.format(
			if brawl
				then "The brawl ends in %d. Anyone in it can call it off."
				else "The truck heads home in %d. Anyone in the crew can call it off.",
			math.ceil(left)
		)
		elseif brawl then "The brawl runs to its count or to 7 AM, unless the crew ends it here."
		else "The truck leaves at 7 AM, unless the crew ends the night here."
	local on = GuiService.SelectedObject -- (a pad's highlight: off a button that just went)
	if on and on:IsDescendantOf(menuPanel) and not (on :: GuiObject).Visible then
		GuiService.SelectedObject = menuKeep
	end
end

-- The question, from the board (`fromMenu` false: E at it again shuts it, walking off does) or
-- from the menu (wherever they stand).
local function askEnd(fromMenu: boolean)
	local brawl = gs:GetAttribute("CareerBrawl") == true
	local secs = Config.Career.DepartDelay
	endHead.Text = if brawl then "END THE BRAWL?" else "END THE NIGHT?"
	endWhat.Text = if brawl
		then "The brawl stops here and the truck takes everyone back to base camp. The score stands as it is."
		else endNight
	endNote.Text = if not fromMenu
		then string.format("The crew gets %d seconds' notice. The board calls it off.", secs)
		elseif brawl then string.format(
			"Everyone gets %d seconds' notice. Anyone can call it off from the menu.",
			secs
		)
		else string.format("The crew gets %d seconds' notice. The menu or the board calls it off.", secs)
	if fromMenu and openPanel == endPanel then
		return
	end
	endFromMenu = fromMenu
	openPanelFor(endPanel, if fromMenu then nowhere else jobBoard)
	if openPanel == endPanel then
		pick(endStay)
	end
end

local function toggleMenu()
	if openPanel == menuPanel or (openPanel == endPanel and endFromMenu) then
		click()
		closePanel()
		return
	end
	if
		not menuLive()
		or openPanel ~= nil
		or atComputer
		or player:GetAttribute("AtComputer") == true
		or (ctx and ctx.Controls and ctx.Controls.isMenuOpen())
		or UserInputService:GetFocusedTextBox() ~= nil
	then
		return
	end
	click()
	refreshMenu()
	openPanelFor(menuPanel, nowhere)
	pick(menuKeep)
end

local function buildMenu()
	menuPanel = Theme.panel({
		Name = "Menu",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(360, 226),
		Visible = false,
		Parent = panelGui,
	})
	Theme.padding(menuPanel, 18)
	list(menuPanel, 10)
	heading(menuPanel, "MENU", 1)
	menuLine = Theme.label({
		Name = "Line",
		Size = UDim2.new(1, 0, 0, 40),
		Font = Theme.Body,
		TextSize = 15,
		TextColor3 = MUTED,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Text = "",
		LayoutOrder = 2,
		Parent = menuPanel,
	})
	menuEnd = quietButton(menuPanel, "END THE NIGHT", { Name = "End", Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 3 })
	local edge = menuEnd:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = C.Accent -- (the one that does something: the thin red line)
	end
	menuOff = quietButton(menuPanel, "CALL IT OFF", {
		Name = "Off",
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 3,
		Visible = false,
	})
	menuKeep = quietButton(menuPanel, "KEEP PLAYING", {
		Name = "Keep",
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = 4,
		Modal = true,
	})
	boardKeys.menu = toggleMenu
	boardKeys["end"] = function()
		if openPanel ~= menuPanel or not menuEnd.Visible then
			return
		end
		click()
		if alive() then
			askEnd(true)
		else
			-- (down or out: nothing to confirm; the server says who has to call it)
			send("Drive", { career = "EndNight", menu = true })
			closePanel()
		end
	end
	function boardKeys.calloff()
		if openPanel == menuPanel and menuOff.Visible then
			click()
			send("Drive", { career = "EndNightOff" })
			closePanel()
		end
	end
	function boardKeys.keep()
		if openPanel == menuPanel then
			click()
			closePanel()
		end
	end
	menuEnd.Activated:Connect(boardKeys["end"])
	menuOff.Activated:Connect(boardKeys.calloff)
	menuKeep.Activated:Connect(boardKeys.keep)

	local touch = Theme.isTouch()
	menuChip = Theme.new("TextButton", {
		Name = "Menu",
		-- (Beside the police music's chip, Career/Heat: on a touch screen that's under the money.)
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16 - CHIP_W - 8, 0, 136) else UDim2.new(1, -18 - CHIP_W - 8, 1, -14),
		Size = UDim2.fromOffset(CHIP_W, CHIP_H),
		BackgroundColor3 = C.Panel,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		Parent = hud,
	})
	Theme.corner(menuChip, 9)
	Theme.stroke(menuChip, C.Stroke, 2)
	local cap = Theme.label({
		Name = "Key",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 9),
		Size = UDim2.fromOffset(26, 22),
		BackgroundColor3 = C.PanelLight,
		BackgroundTransparency = 0,
		Font = Theme.Bold,
		TextSize = 15,
		TextColor3 = GOLD,
		TextWrapped = false,
		Text = "P",
		Parent = menuChip,
	})
	Theme.corner(cap, 5)
	Theme.stroke(cap, C.Muted, 1)
	-- (the key's own letter on this keyboard's layout, if the engine knows it)
	local ok, letter = pcall(function()
		return UserInputService:GetStringForKeyCode(MENU_KEY)
	end)
	if ok and typeof(letter) == "string" and letter ~= "" then
		cap.Text = string.upper(letter)
	end
	cap.Visible = not touch -- (no keyboard: a tap on the chip opens it)
	Theme.label({
		Name = "Word",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = if touch then UDim2.new(0.5, 0, 0.5, 8) else UDim2.new(0.5, 0, 1, -9),
		Size = UDim2.new(1, 0, 0, 16),
		Font = Theme.Bold,
		TextSize = 13,
		TextColor3 = C.Text,
		TextWrapped = false,
		Text = "MENU",
		Parent = menuChip,
	})
	menuChip.Activated:Connect(toggleMenu)
	ContextActionService:BindAction(MENU_ACTION, function(_, state)
		if state ~= Enum.UserInputState.Begin or not menuLive() then
			return Enum.ContextActionResult.Pass
		end
		toggleMenu()
		return Enum.ContextActionResult.Sink
	end, false, MENU_KEY, MENU_PAD)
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
	buildEndNight()
	buildMenu()
	buildShop()
	registerAreas()
	-- The store's pictures, in long before the computer's first used: from the moment a Career
	-- round's on (Career/StorePics; openComputer asks again, for one opened before they're all in).
	local function warmStore()
		if gs:GetAttribute("Mode") == "Career" then
			StorePics.warm()
		end
	end
	gs:GetAttributeChangedSignal("Mode"):Connect(warmStore)
	warmStore()

	Net.Event.OnClientEvent:Connect(function(kind: string, a: any)
		if kind == "CareerFade" then
			closePanel()
			closeComputer()
			fade(if typeof(a) == "table" then a else {})
		elseif kind == "CareerJobs" then
			if here() then
				openPanelFor(jobsPanel, jobBoard)
			end
		elseif kind == "CareerEndAsk" then
			if here() and alive() and gs:GetAttribute("CareerPhase") == "Heist" then
				askEnd(false)
			end
		elseif kind == "CareerShop" then
			openComputer(a) -- (`a`: a section to open on, from the server's debug; nil from the prompt)
		elseif kind == "CareerJobsKey" then
			local press = boardKeys[string.lower(tostring(a))] -- (debug: the brawl card's, as if pressed)
			if press then
				press()
			end
		elseif kind == "CareerShopKey" then
			storeKey(string.lower(tostring(a))) -- (debug: a key at the store, as if pressed)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Escape then
			closePanel()
			closeComputer()
		elseif
			input.KeyCode == Enum.KeyCode.ButtonB
			and (openPanel == menuPanel or (openPanel == endPanel and endFromMenu))
		then
			closePanel() -- (a pad's B: back out of the menu)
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
			menuChip.Visible = menuLive() and not atComputer -- (the store is the whole screen's)
			-- (Clear of the gauges that take the same corner while you ride, drive or fly, as the
			-- music's chip beside it is: Career/Heat's cornerRaise. The chip was under them.)
			if menuChip.Visible and not Theme.isTouch() then
				-- (...or beside the minimap, when that's in this corner: UI/Corner has all of it.)
				menuChip.Position = Corner.chip(2)
			end
			if openPanel == menuPanel then
				-- (the menu is anyone's, on their feet or not: it shuts with what it's for)
				if menuLive() then
					refreshMenu()
				else
					closePanel()
				end
			elseif openPanel then
				local board = openNear and openNear()
				local r = myRoot()
				-- (The job picker is base camp's; the question on a job is the job's, and goes
				-- once somebody's answered it: the notice is running.)
				local asking = openPanel == endPanel
				if
					not here()
					or not alive()
					or gs:GetAttribute("CareerPhase") ~= (if asking then "Heist" else "Base")
					or (asking and (gs:GetAttribute("CareerDeparts") or 0) > 0)
					or (board and r and (board.Position - r.Position).Magnitude > 16)
				then
					closePanel()
				end
			end
		end
	end)
end

return Session
