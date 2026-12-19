-- In-round HUD: the goals (top left, a handwritten checklist on a scrap of paper: "☐ Search the
-- school") and the thoughts that come with them, the timer, flashlight battery, stamina, carried
-- items, coins, notifications, kill feed, the monster subtitles, hiding hints and the dread
-- vignette.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Theme)

local HUD = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local C = Theme.Colors

local gui: ScreenGui
local objectivePanel: Frame -- the paper (kept as "ObjectivePanel": client/Nights/Night4 sits under it)
local paperShadow: Frame
local objectiveLabel: TextLabel? -- the open goal's line, while there is one (pulseObjective)
local timerLabel: TextLabel
local thoughtLabel: TextLabel
local statusPanel: Frame
local cells: { Frame } = {}
local batteryStroke: UIStroke
local staminaBack: Frame
local staminaFill: Frame
local staminaShown = 0
local lastRun = 0
local windHint: TextLabel
local carryLabel: TextLabel
local itemLine: TextLabel -- (HINT_OVER_BAR: what's in your hand, its one line over the hotbar)
local coinLabel: TextLabel
local notifyHolder: Frame
local feedHolder: Frame
local subtitle: TextLabel
local hint: TextLabel
local vignette: Frame
local redFlash: Frame
local livesLabel: TextLabel
local respawnLabel: TextLabel
local healthBack: Frame
local healthFill: Frame
local healthLost: Frame
local healthLabel: TextLabel

local METER = Color3.fromRGB(214, 204, 184)
local QUIET = Color3.fromRGB(150, 144, 136)
local QUIET_WARN = Color3.fromRGB(196, 120, 100)

-- Where the line about what's in your hand stands (2026-12-17, the owner: "when i click turret,
-- it gives me some instruction text, other items do that too, like the scooter, i dont really
-- like where that instruction text appears, it should appear just above the main inventory ui,
-- and the instruction text should always be one line for every weapon").
-- true: one line just over the hotbar, in its middle; never wrapped (the letters come down from
-- Most px to Least to fit a narrow screen, then it's cut short). A click with something that has
-- no use of its own lights that line a moment (`HUD.hintPulse`) and puts no second copy of it
-- in the middle of the screen. The line of what you're doing (crouching, hidden) stands over it.
-- The light's own word (its key, a low or dead battery, winding) is that same line, said ahead
-- of the thing in your hand: it used to float over a full hotbar's left end.
-- false: beside the charge meter in the bottom left corner (lifted over a full hotbar's left
-- end), and the click's notice, as they were.
local HINT_OVER_BAR = true
local ITEM_LINE = {
	Tall = 18, -- px, the line's box
	Most = 15, -- px, its letters...
	Least = 9, -- ...and the least they come down to
	Wide = 680, -- px across at the most (and never wider than the screen less Side each side)
	Side = 24,
	Gap = 6, -- px between it and the hotbar's top
	Lit = 1.4, -- seconds a click lights it
	Color = Color3.fromRGB(206, 199, 188), -- (the list of keys' own grey: read over the world)
	LitColor = Color3.fromRGB(255, 210, 140),
	WarnColor = Color3.fromRGB(232, 150, 124), -- (the charge meter's warning, a little brighter)
}
local itemLit = 0 -- os.clock() the line is lit until
local itemFit = { text = "", wide = 0 } -- what its letters were last sized for

-- The health bar (2026-12-15, the owner: "i thought the hearts were the hp, as i dont see a
-- healthbar for us, in any case i was referring to give us a hugge healthbar so i dont die
-- instantly", and: "you can buy more hp"). Bottom left with the hearts, which are lives: a thin
-- bar under them that follows the body's Health over its MaxHealth, and the health as a number
-- at the bar's end, on the hearts' line. The bar is as long as the body has health: HEALTH_PX's
-- `body` px for a body's 100 and `point` px more for every point over that, so each level of the
-- Health upgrade (25) is a step you can see, up to `most` px (a tester's Config.TestHealth is
-- there), and never into the hotbar. What was just lost stays a moment as a paler piece and
-- then closes up. Shown in Career while you're up, on a job and at base; not when you're down or
-- out, not in the lobby, and not in a town brawl (which has its own). Nothing else moves for it:
-- it sits in the gap between the hearts and the item hint.
-- `false`: no bar and no number, the HUD as it was.
local HEALTH_BAR = true
local HEALTH_PX = { body = 96, point = 0.48, least = 58, most = 200 }
local HEALTH_RED = Color3.fromRGB(200, 72, 63) -- (the hearts' red)
local HEALTH_LOST = Color3.fromRGB(226, 190, 170)
local HEALTH_HOLD = 0.35 -- s the paler piece waits before it closes up

-- The goal checklist's paper (see build and the checklist rows below).
local PAPER_WIDTH = 300
local PAPER_TILT = -1.2 -- degrees
local INK_DONE = Color3.fromRGB(88, 82, 96) -- a ticked-off line: struck through, the ink faded
local INK_SIDE = Color3.fromRGB(62, 56, 78) -- the side route: smaller, a little lighter
local GOAL_SIZE = 25 -- px, the open goal (and the box beside it, BOX_SIZE)
local DONE_SIZE = 21
local SIDE_SIZE = 20
local BOX_SIZE = 17
local SIDE_BOX = 13
local DONE_LINGER = 60 -- s a ticked-off goal stays on the paper (the server keeps the last 3)
local WRITE_RATE = 38 -- characters a second as a new line is written in

local function build()
	gui = Theme.screen("HUD", 2)

	-- Vignette: four soft gradient edges (darker + redder as the monster gets closer).
	vignette = Theme.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gui })
	for i, rot in { 0, 90, 180, 270 } do
		local horizontal = i % 2 == 0
		local edge = Theme.new("Frame", {
			Name = "Edge",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(
				if rot == 90 then 1 elseif rot == 270 then 0 else 0.5,
				if rot == 0 then 0 elseif rot == 180 then 1 else 0.5
			),
			Size = if horizontal then UDim2.fromScale(0.5, 1.2) else UDim2.fromScale(1.2, 0.45),
			BackgroundColor3 = Color3.fromRGB(60, 0, 0),
			BorderSizePixel = 0,
			BackgroundTransparency = 0,
			Parent = vignette,
		})
		Theme.new("UIGradient", {
			Rotation = if rot == 0 then 90 elseif rot == 180 then 270 elseif rot == 90 then 180 else 0,
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Parent = edge,
		})
	end
	redFlash = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(120, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	})

	-- The goals: top left, under Roblox's own buttons, a small scrap of notepad paper with the
	-- night's checklist in handwriting, the same hand as the car's glovebox note: dark ink on
	-- cream so it reads in the dark. The open goal is an empty box; done ones get a tick and a
	-- line through, stay a while, then go (rows below). Under them, smaller, the side route or
	-- the next clue (Night 1: fixing the car). A night's own line can sit under the paper:
	-- client/Nights/Night4's camp rule reads its Position and AbsoluteSize.
	paperShadow = Theme.new("Frame", {
		Name = "ObjectiveShadow",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Rotation = PAPER_TILT,
		Visible = false,
		ZIndex = 1,
		Parent = gui,
	})
	Theme.corner(paperShadow, 4)
	objectivePanel = Theme.new("Frame", {
		Name = "ObjectivePanel",
		Position = UDim2.fromOffset(24, 64), -- (under Roblox's own buttons)
		Size = UDim2.fromOffset(PAPER_WIDTH, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.Paper,
		BorderSizePixel = 0,
		Rotation = PAPER_TILT, -- (a very slight tilt: stuck on, not printed)
		Visible = false,
		ZIndex = 2,
		Parent = gui,
	})
	Theme.corner(objectivePanel, 2)
	Theme.stroke(objectivePanel, Color3.fromRGB(60, 50, 40), 1, 0.55)
	-- Grime towards one corner, as on the in-world notes.
	Theme.new("UIGradient", {
		Rotation = 70,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(236, 230, 214)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(184, 166, 136)),
		}),
		Parent = objectivePanel,
	})
	Theme.new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 9),
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12),
		Parent = objectivePanel,
	})
	Theme.new("UIListLayout", {
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = objectivePanel,
	})
	-- A smaller scrap on a small screen (a phone), so it never covers much of the view.
	local paperScale = Theme.new("UIScale", { Parent = objectivePanel })
	local function fitPaper()
		local cam = workspace.CurrentCamera
		local h = if cam then cam.ViewportSize.Y else 1080
		paperScale.Scale = if h < 560 then 0.75 elseif h < 760 then 0.88 else 1
	end
	local viewportConn: RBXScriptConnection? = nil
	local function watchViewport()
		if viewportConn then
			viewportConn:Disconnect()
		end
		local cam = workspace.CurrentCamera
		viewportConn = if cam then cam:GetPropertyChangedSignal("ViewportSize"):Connect(fitPaper) else nil
		fitPaper()
	end
	watchViewport()
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watchViewport)
	-- The shadow follows the paper as it grows and shrinks (a sibling, under it: a child would
	-- draw over it, and be laid out as a line).
	local function syncShadow()
		local size = objectivePanel.AbsoluteSize
		paperShadow.Position = objectivePanel.Position + UDim2.fromOffset(3, 4)
		paperShadow.Size = UDim2.fromOffset(size.X, size.Y)
		paperShadow.Rotation = objectivePanel.Rotation
		paperShadow.Visible = objectivePanel.Visible
	end
	for _, prop in { "AbsoluteSize", "Visible", "Rotation" } do
		objectivePanel:GetPropertyChangedSignal(prop):Connect(syncShadow)
	end
	syncShadow()
	timerLabel = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.fromOffset(160, 30),
		Font = Theme.Title,
		TextSize = 24,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		TextStrokeTransparency = 0.5,
		Text = "",
		Parent = gui,
	})
	-- A thought: what you make of what's in front of you (a new goal, a body you looked over), in
	-- your own words, low in the middle of the screen for a few seconds.
	thoughtLabel = Theme.new("TextLabel", {
		Name = "Thought",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -150),
		Size = UDim2.fromOffset(640, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		FontFace = Font.new(
			"rbxasset://fonts/families/BuilderSans.json",
			Enum.FontWeight.Regular,
			Enum.FontStyle.Italic
		),
		TextSize = 21,
		TextColor3 = Color3.fromRGB(228, 222, 210),
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 1,
		TextTransparency = 1,
		TextWrapped = true,
		Text = "",
		Parent = gui,
	})

	-- Battery / item hint (bottom left): no panel, just a small charge meter (three boxes: high,
	-- medium, low) and quiet grey hint text beside it. (Stamina is a thin line under the aim dot,
	-- only while you run: below.)
	statusPanel = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -22),
		Size = UDim2.fromOffset(360, 40),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local meter = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromOffset(34, 13),
		BackgroundTransparency = 1,
		Parent = statusPanel,
	})
	Theme.corner(meter, 2)
	batteryStroke = Theme.stroke(meter, METER, 1, 0.45)
	Theme.padding(meter, 2)
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 2),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = meter,
	})
	for i = 1, 3 do
		cells[i] = Theme.new("Frame", {
			Size = UDim2.new(1 / 3, -2, 1, 0),
			BackgroundColor3 = METER,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = meter,
		})
	end
	staminaBack = Theme.new("Frame", {
		Name = "Stamina",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 30), -- (just under the aim dot, where you're looking)
		Size = UDim2.fromOffset(96, 3),
		BackgroundColor3 = Color3.fromRGB(20, 18, 20),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = gui,
	})
	Theme.corner(staminaBack, 2)
	staminaFill = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), -- (it drains in from both ends)
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(190, 205, 215),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = staminaBack,
	})
	Theme.corner(staminaFill, 2)
	local function quiet(y: number): TextLabel
		return Theme.new("TextLabel", {
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 46, 1, y),
			Size = UDim2.new(1, -46, 0, 14),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamMedium,
			TextSize = 14,
			TextColor3 = QUIET,
			TextTransparency = 0.1,
			TextStrokeColor3 = Color3.new(0, 0, 0),
			TextStrokeTransparency = 0.6, -- (it sits over the world when the hotbar lifts it)
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = "",
			Parent = statusPanel,
		})
	end
	windHint = quiet(0)
	carryLabel = quiet(-18)
	itemLine = Theme.new("TextLabel", {
		Name = "ItemLine",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.fromOffset(ITEM_LINE.Wide, ITEM_LINE.Tall),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = ITEM_LINE.Most,
		TextColor3 = ITEM_LINE.Color,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.5, -- (it stands over the world)
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Bottom,
		Text = "",
		Visible = false,
		Parent = gui,
	})

	-- Coins (top right).
	local coinPanel = Theme.panel({
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 52),
		Size = UDim2.fromOffset(150, 44),
		Parent = gui,
	})
	coinLabel = Theme.label({
		Size = UDim2.fromScale(1, 1),
		Font = Theme.Bold,
		TextSize = 22,
		TextColor3 = C.Coin,
		Text = "$0",
		Parent = coinPanel,
	})

	-- Notifications (centre) and feed (right).
	notifyHolder = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -196),
		Size = UDim2.fromOffset(640, 200),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.new("UIListLayout", {
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 6),
		Parent = notifyHolder,
	})
	feedHolder = Theme.new("Frame", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -18, 0, 104), -- (just under the coins)
		Size = UDim2.fromOffset(320, 300),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	Theme.new(
		"UIListLayout",
		{ HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 4), Parent = feedHolder }
	)

	subtitle = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -140),
		Size = UDim2.fromOffset(800, 46),
		Font = Enum.Font.BuilderSans,
		TextSize = 22,
		TextColor3 = Color3.fromRGB(226, 220, 208),
		TextStrokeTransparency = 0.4,
		TextTransparency = 1,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		Text = "",
		Parent = gui,
	})
	hint = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -90),
		Size = UDim2.fromOffset(600, 30),
		Font = Theme.Bold,
		TextSize = 18,
		TextStrokeTransparency = 0.4,
		Text = "",
		Parent = gui,
	})
	-- Lives this night (the mode's, server/Round): small hearts above the charge meter, and a
	-- quiet "back on your feet in..." line while you wait to get up again.
	livesLabel = Theme.new("TextLabel", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -66),
		Size = UDim2.fromOffset(200, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		RichText = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 0.15,
		Text = "",
		Parent = gui,
	})
	-- The health bar (HEALTH_BAR, at the top): under the hearts, its number at its end on their line.
	healthBack = Theme.new("Frame", {
		Name = "Health",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -58),
		Size = UDim2.fromOffset(HEALTH_PX.body, 5),
		BackgroundColor3 = Color3.fromRGB(20, 18, 20),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Visible = false,
		Parent = gui,
	})
	Theme.corner(healthBack, 3)
	healthLost = Theme.new("Frame", {
		Name = "Lost",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = HEALTH_LOST,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		Parent = healthBack,
	})
	Theme.corner(healthLost, 3)
	healthFill = Theme.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = HEALTH_RED,
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		Parent = healthBack,
	})
	Theme.corner(healthFill, 3)
	healthLabel = Theme.new("TextLabel", {
		Name = "HealthNumber",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(0, 24 + HEALTH_PX.body, 1, -66),
		Size = UDim2.fromOffset(70, 18),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = METER,
		TextTransparency = 0.1,
		TextStrokeColor3 = Color3.new(0, 0, 0),
		TextStrokeTransparency = 0.5, -- (it sits over the world, base camp's daylight too)
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Visible = false,
		Parent = gui,
	})
	respawnLabel = Theme.label({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -84),
		Size = UDim2.fromOffset(600, 28),
		Font = Theme.Bold,
		TextSize = 18,
		TextColor3 = Color3.fromRGB(255, 214, 160),
		TextStrokeTransparency = 0.4,
		Text = "",
		Parent = gui,
	})
end

-- ♥ per life left, ♡ per life used (faint). With more than HEARTS_SHOWN to start with
-- (2026-12-15, the owner: "give me like 100 hp, just give me like 5 hearts showing visibly, and
-- then a +95x": a tester's Config.TestLives; the game's own are 5 at the most, drawn as ever):
-- that many hearts, the ones left full and the rest faint, and what's left over them as a number.
-- (Shared.Economy's LIVES_MODE_CAP, the same day: "max lives will only ever be three". Nobody has
-- more than the mode's three, so three is the most drawn; the number after them is only ever
-- seen with that switch off, a tester's Config.TestLives again.)
local HEARTS_SHOWN = if Config.Economy.LIVES_MODE_CAP then 3 else 5
local function hearts(left: number, max: number): string
	left = math.max(0, left)
	if max <= HEARTS_SHOWN then
		return string.format(
			"<font color='#c8483f'>%s</font><font color='#5a4442'>%s</font>",
			string.rep("♥", left),
			string.rep("♡", math.max(0, max - left))
		)
	end
	local full = math.min(left, HEARTS_SHOWN)
	return string.format(
		"<font color='#c8483f'>%s</font><font color='#5a4442'>%s</font>%s",
		string.rep("♥", full),
		string.rep("♡", HEARTS_SHOWN - full),
		if left > full then string.format("<font color='#c8483f'> +%dx</font>", left - full) else ""
	)
end

-- A click with what's in your hand that has no use of its own: its line over the hotbar is lit a
-- moment. false: there's no such line showing (HINT_OVER_BAR off, or nothing to say), and the
-- asker (UI/Hotbar) puts its notice up as it always did.
function HUD.hintPulse(): boolean
	if not HINT_OVER_BAR or not itemLine or not itemLine.Visible then
		return false
	end
	itemLit = os.clock() + ITEM_LINE.Lit
	return true
end

function HUD.notify(text: string, color: Color3?, seconds: number?)
	local label = Theme.label({
		Size = UDim2.fromOffset(640, 30),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Color3.fromRGB(10, 8, 10),
		BackgroundTransparency = 0.25,
		Font = Theme.Body,
		TextSize = 20,
		TextColor3 = color or C.Text,
		Text = text,
		Parent = notifyHolder,
	})
	Theme.corner(label, 6)
	Theme.padding(label, 6)
	task.delay(seconds or 4.5, function() -- (`seconds`: a line that has to be read, client Main's save notice)
		Theme.tween(label, 0.6, { TextTransparency = 1, BackgroundTransparency = 1 })
		task.wait(0.65)
		label:Destroy()
	end)
	local children = {}
	for _, c in notifyHolder:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		children[1]:Destroy()
	end
end

function HUD.feed(text: string)
	local label = Theme.label({
		Size = UDim2.fromOffset(320, 24),
		BackgroundColor3 = Color3.fromRGB(40, 6, 6),
		BackgroundTransparency = 0.3,
		Font = Theme.Bold,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = text,
		Parent = feedHolder,
	})
	Theme.corner(label, 5)
	Theme.padding(label, 4)
	task.delay(7, function()
		label:Destroy()
	end)
end

-- A voice's caption and your own thought share the bottom centre: with a thought up, the
-- caption sits just above it instead of on top of it.
local thinking = false
local function placeSubtitle()
	local lift = if thinking then thoughtLabel.AbsoluteSize.Y + 16 else 0
	subtitle.Position = UDim2.new(0.5, 0, 1, -140 - lift)
end

function HUD.subtitle(text: string)
	placeSubtitle()
	subtitle.Text = "“" .. text .. "”"
	subtitle.TextTransparency = 0
	subtitle.TextStrokeTransparency = 0.4
	local mine = text
	task.delay(3.2, function()
		if subtitle.Text == "“" .. mine .. "”" then
			Theme.tween(subtitle, 0.6, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

-- Thoughts: one at a time, each up long enough to read, then the next (a short queue: a flood of
-- them only keeps the latest few).
local thoughts: { string } = {}
local function nextThought()
	local text = table.remove(thoughts, 1)
	if not text then
		thinking = false
		return
	end
	thinking = true
	thoughtLabel.Text = text
	task.defer(placeSubtitle) -- (once the new text has its size)
	Theme.tween(thoughtLabel, 0.4, { TextTransparency = 0.05, TextStrokeTransparency = 0.55 })
	task.delay(math.clamp(2.2 + #text * 0.055, 3, 7.5), function()
		Theme.tween(thoughtLabel, 0.7, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.8)
		nextThought()
	end)
end

function HUD.thought(text: string)
	if
		typeof(text) ~= "string"
		or text == ""
		or table.find(thoughts, text)
		or (thinking and thoughtLabel.Text == text)
	then
		return
	end
	table.insert(thoughts, text)
	while #thoughts > 3 do
		table.remove(thoughts, 1)
	end
	if not thinking then
		nextThought()
	end
end

-- Draw the eye to the goal (the opening's tether: "your task's up there"): the paper gives a
-- little jolt and the open line darkens to a red-brown ink, then both settle.
function HUD.pulseObjective()
	if not objectivePanel or not objectivePanel.Visible then
		return
	end
	objectivePanel.Rotation = PAPER_TILT + 2.4
	Theme.tween(objectivePanel, 0.9, { Rotation = PAPER_TILT }, Enum.EasingStyle.Elastic)
	local label = objectiveLabel
	if label and label.Parent then
		label.TextColor3 = Color3.fromRGB(128, 36, 28)
		Theme.tween(label, 1.6, { TextColor3 = Theme.Ink })
	end
end

function HUD.flashRed(strength: number?)
	redFlash.BackgroundTransparency = 1 - (strength or 0.5)
	Theme.tween(redFlash, 0.8, { BackgroundTransparency = 1 })
end

function HUD.coinsGained(amount: number, reason: string)
	HUD.notify(string.format("+%s  %s", Config.money(amount), reason), C.Coin)
end

local function fmtTime(s: number): string
	return string.format("%d:%02d", s // 60, s % 60)
end

-- The goal checklist ------------------------------------------------------------------------------
-- Lines on the paper: gs "Checklist" (server/Nights.setGoal: oldest first, the open goal last),
-- then the side route, smaller. A new line is written in (its box drawn, then the words, left to
-- right); ticking one off draws the tick, strikes the words through and fades their ink; a ticked
-- line goes after DONE_LINGER s, or once three newer ones are ticked. The boxes and ticks are
-- drawn frames, not glyphs (the hand-drawn fonts have no ☐ / ☑). Animations wait until the paper
-- can be seen (not under the intro card or a cutscene, which hides the HUD), so nobody misses one.

type Row = {
	key: string,
	small: boolean,
	frame: Frame,
	box: Frame,
	boxStroke: UIStroke,
	strokes: { Frame },
	label: TextLabel,
	text: string, -- what it should say...
	done: boolean, -- ...and whether it should be ticked
	shownText: string, -- what's drawn
	ticked: boolean,
	written: boolean,
	anim: number, -- bumped to cancel whatever animation the line is running
}

local rows: { [string]: Row } = {}
local checklistItems: { any } = {}
local hasChecklist = false
local lineHeights: { [number]: number } = {}

local function lineHeight(size: number): number
	local h = lineHeights[size]
	if not h then
		local ok, v = pcall(function()
			return TextService:GetTextSize("Hg", size, Theme.Hand, Vector2.new(1000, 1000)).Y
		end)
		h = if ok and v > 0 then v else math.ceil(size * 1.3)
		lineHeights[size] = h
	end
	return h :: number
end

local function rowSize(row: Row): number
	return if row.small then SIDE_SIZE elseif row.ticked then DONE_SIZE else GOAL_SIZE
end

-- The box sits level with the first line of its text.
local function boxAt(row: Row): UDim2
	local b = if row.small then SIDE_BOX else BOX_SIZE
	return UDim2.fromOffset(1, math.floor((lineHeight(rowSize(row)) - b) / 2 + 1.5))
end

local function inkOf(row: Row): (Color3, number)
	if row.ticked then
		return INK_DONE, 0.35
	end
	return if row.small then INK_SIDE else Theme.Ink, 0
end

local function inked(row: Row): string
	local text = string.gsub(row.shownText, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })
	return if row.ticked then "<s>" .. text .. "</s>" else text
end

-- One pen stroke of the tick, drawn `k` (0..1) of the way from `a` to `b` (box pixels). (A frame
-- turns about its centre, so the centre moves along as the stroke grows.)
local function placeStroke(f: Frame, a: Vector2, b: Vector2, k: number)
	local d = b - a
	local c = a + d * (k / 2)
	f.Position = UDim2.fromOffset(c.X, c.Y)
	f.Size = UDim2.fromOffset(d.Magnitude * k, f.Size.Y.Offset)
	f.Rotation = math.deg(math.atan2(d.Y, d.X))
	f.BackgroundTransparency = 0
	f.Visible = k > 0
end

-- A quick short stroke down, then a long one up past the box's corner, as a hand ticks.
local function tickPoints(row: Row): (Vector2, Vector2, Vector2)
	local b = if row.small then SIDE_BOX else BOX_SIZE
	return Vector2.new(b * 0.16, b * 0.5), Vector2.new(b * 0.44, b * 0.84), Vector2.new(b * 1.18, b * -0.22)
end

local function newRow(key: string, small: boolean): Row
	local b = if small then SIDE_BOX else BOX_SIZE
	local frame = Theme.new("Frame", {
		Name = "Line",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = objectivePanel,
	})
	local box = Theme.new("Frame", {
		Name = "Box",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(b, b),
		Rotation = math.random(-40, 40) / 10, -- (drawn by hand: never quite square to the page)
		Parent = frame,
	})
	local boxStroke = Theme.stroke(box, Theme.Ink, if small then 1.5 else 2, 1)
	Theme.corner(box, 2)
	local strokes = {}
	for i = 1, 2 do
		local s = Theme.new("Frame", {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Theme.Ink,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(0, if small then 2 else 3),
			Visible = false,
			Parent = box,
		})
		Theme.corner(s, 2)
		strokes[i] = s
	end
	local label = Theme.new("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(b + 9, 0),
		Size = UDim2.new(1, -(b + 9), 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Theme.Hand,
		TextSize = if small then SIDE_SIZE else GOAL_SIZE,
		TextColor3 = if small then INK_SIDE else Theme.Ink,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		RichText = true,
		MaxVisibleGraphemes = 0, -- (nothing written yet)
		Text = "",
		Parent = frame,
	})
	local row: Row = {
		key = key,
		small = small,
		frame = frame,
		box = box,
		boxStroke = boxStroke,
		strokes = strokes,
		label = label,
		text = "",
		done = false,
		shownText = "",
		ticked = false,
		written = false,
		anim = 0,
	}
	box.Position = boxAt(row)
	return row
end

-- Draw a line as it stands, all at once (it came and went while the paper was out of sight).
local function settle(row: Row)
	row.anim += 1
	row.written = true
	row.shownText = row.text
	row.ticked = row.done
	local color, fade = inkOf(row)
	row.label.Text = inked(row)
	row.label.MaxVisibleGraphemes = -1
	row.label.TextSize = rowSize(row)
	row.label.TextColor3 = color
	row.label.TextTransparency = fade
	row.box.Position = boxAt(row)
	row.boxStroke.Transparency = if row.ticked then 0.35 else 0.1
	local p0, p1, p2 = tickPoints(row)
	placeStroke(row.strokes[1], p0, p1, if row.ticked then 1 else 0)
	placeStroke(row.strokes[2], p1, p2, if row.ticked then 1 else 0)
end

-- A new line: the box, then the words, written in left to right.
local function writeIn(row: Row)
	row.anim += 1
	local my = row.anim
	row.written = true
	row.shownText = row.text
	local label = row.label
	label.Text = inked(row)
	label.MaxVisibleGraphemes = 0
	Theme.tween(row.boxStroke, 0.3, { Transparency = 0.1 })
	local n = utf8.len(row.shownText) or #row.shownText
	local duration = math.clamp(n / WRITE_RATE, 0.35, 1.5)
	task.spawn(function()
		task.wait(0.2)
		local t0 = os.clock()
		while row.anim == my and label.Parent do
			local k = math.clamp((os.clock() - t0) / duration, 0, 1)
			label.MaxVisibleGraphemes = if k >= 1 then -1 else math.floor(n * k + 0.5)
			if k >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
	end)
end

-- Done: the tick is drawn, then the words are struck through and their ink fades.
local function tick(row: Row)
	row.anim += 1
	local my = row.anim
	row.ticked = true -- (the words are struck once the tick's drawn)
	row.label.MaxVisibleGraphemes = -1
	local p0, p1, p2 = tickPoints(row)
	task.spawn(function()
		local down, up = 0.12, 0.2
		local t0 = os.clock()
		while row.anim == my and row.label.Parent do
			local e = os.clock() - t0
			placeStroke(row.strokes[1], p0, p1, math.clamp(e / down, 0, 1))
			placeStroke(row.strokes[2], p1, p2, math.clamp((e - down) / up, 0, 1))
			if e >= down + up then
				break
			end
			RunService.RenderStepped:Wait()
		end
		if row.anim ~= my then
			return
		end
		row.shownText = row.text -- (a ticked goal loses its running count: server Nights' bare())
		row.label.Text = inked(row)
		Theme.tween(row.label, 0.45, { TextColor3 = INK_DONE, TextTransparency = 0.35, TextSize = DONE_SIZE })
		Theme.tween(row.boxStroke, 0.45, { Transparency = 0.35 })
		Theme.tween(row.box, 0.45, { Position = boxAt(row) })
	end)
end

-- Not done after all (back to a goal just ticked off): the tick goes, the ink comes back.
local function untick(row: Row)
	row.anim += 1
	row.ticked = false
	for _, s in row.strokes do
		s.Visible = false
	end
	row.label.MaxVisibleGraphemes = -1
	row.label.Text = inked(row)
	local color = inkOf(row)
	Theme.tween(row.label, 0.35, { TextColor3 = color, TextTransparency = 0, TextSize = rowSize(row) })
	Theme.tween(row.boxStroke, 0.35, { Transparency = 0.1 })
	Theme.tween(row.box, 0.35, { Position = boxAt(row) })
end

-- The same line with new words (a count went up, the side route changed): the ink settles in.
local function rewrite(row: Row)
	if row.ticked then
		settle(row)
		return
	end
	row.anim += 1
	row.shownText = row.text
	row.label.MaxVisibleGraphemes = -1
	row.label.Text = inked(row)
	local _, fade = inkOf(row)
	row.label.TextTransparency = 0.7
	Theme.tween(row.label, 0.5, { TextTransparency = fade })
end

local function drop(row: Row, gently: boolean)
	rows[row.key] = nil
	row.anim += 1
	if objectiveLabel == row.label then
		objectiveLabel = nil
	end
	if not gently or not row.written then
		row.frame:Destroy()
		return
	end
	Theme.tween(row.label, 0.6, { TextTransparency = 1 })
	Theme.tween(row.boxStroke, 0.6, { Transparency = 1 })
	for _, s in row.strokes do
		Theme.tween(s, 0.6, { BackgroundTransparency = 1 })
	end
	task.delay(0.65, function()
		row.frame:Destroy()
	end)
end

local function canAnimate(): boolean
	return gui.Enabled
		and objectivePanel.Visible
		and gs:GetAttribute("Phase") == "Playing"
		and player:GetAttribute("InCutscene") ~= true
end

-- Bring every line up to date: animated if the paper's in sight, otherwise left for later.
local function animateRows()
	if not canAnimate() then
		return
	end
	for _, row in rows do
		if not row.written then
			if row.done then
				settle(row)
			else
				writeIn(row)
			end
		elseif row.done ~= row.ticked then
			if row.done then
				tick(row)
			else
				untick(row)
			end
		elseif row.shownText ~= row.text then
			rewrite(row)
		end
	end
end

-- (A beat after a change: a cutscene that starts with the new goal hides the HUD first.)
local animQueued = false
local function queueAnimate(delay: number)
	if animQueued then
		return
	end
	animQueued = true
	task.delay(delay, function()
		animQueued = false
		animateRows()
	end)
end

local function readChecklist()
	local raw = gs:GetAttribute("Checklist")
	hasChecklist = typeof(raw) == "string"
	checklistItems = {}
	if typeof(raw) == "string" and raw ~= "" then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(data) == "table" and typeof(data.items) == "table" then
			checklistItems = data.items
		end
	end
end

-- Which lines the paper should have now, in order; returns whether it has any.
local function renderChecklist(): boolean
	local wanted: { { key: string, text: string, done: boolean, small: boolean } } = {}
	local now = workspace:GetServerTimeNow()
	local open = false
	for _, item in checklistItems do
		if typeof(item) ~= "table" or typeof(item.text) ~= "string" or item.text == "" then
			continue
		end
		local done = item.done == true
		if done and typeof(item.t) == "number" and now - item.t > DONE_LINGER then
			continue
		end
		open = open or not done
		table.insert(wanted, { key = "g" .. tostring(item.id), text = item.text, done = done, small = false })
	end
	if not open then
		-- (A night that sets no short goal: its stage text, as it is.)
		local goal = gs:GetAttribute("Goal")
		local text = if not hasChecklist
				and typeof(goal) == "string"
				and goal ~= ""
			then goal
			else gs:GetAttribute("Objective")
		if typeof(text) == "string" and text ~= "" then
			table.insert(wanted, { key = "stage", text = text, done = false, small = false })
		end
	end
	local side = gs:GetAttribute("SideObjective")
	if typeof(side) == "string" and side ~= "" then
		table.insert(wanted, { key = "side", text = side, done = false, small = true })
	end

	local seen = {}
	local changed = false
	objectiveLabel = nil
	for i, w in wanted do
		seen[w.key] = true
		local row = rows[w.key]
		if not row then
			row = newRow(w.key, w.small)
			rows[w.key] = row
			changed = true
		end
		if row.text ~= w.text or row.done ~= w.done then
			changed = true
		end
		row.text, row.done = w.text, w.done
		if not row.written then
			-- (Its words are there but not yet visible, so the paper already has its size when
			-- they're written in.)
			row.shownText = w.text
			row.label.Text = inked(row)
		end
		row.frame.LayoutOrder = i
		if not w.done and not w.small then
			objectiveLabel = row.label
		end
	end
	local shown = objectivePanel.Visible
	for key, row in rows do
		if not seen[key] then
			drop(row, shown)
		end
	end
	if changed then
		queueAnimate(0.4)
	end
	return #wanted > 0
end

local function refreshObjective()
	local phase = gs:GetAttribute("Phase")
	local status = player:GetAttribute("Status")
	local stage = gs:GetAttribute("Stage") or "None"
	-- Only the party sees its night's objective (someone at the campfire meanwhile isn't in it).
	local inRound = (phase == "Playing" or phase == "Intro")
		and stage ~= "None"
		and (status == "Alive" or status == "Dead" or status == "Escaped")
	local hasLines = renderChecklist()
	objectivePanel.Visible = inRound and hasLines
	local timer = gs:GetAttribute("Timer") or 0
	timerLabel.Visible = inRound and timer > 0
	timerLabel.Text = fmtTime(timer)
	local urgent = stage == "Escape" or gs:GetAttribute("TimerUrgent") == true
	timerLabel.TextColor3 = if urgent then Color3.fromRGB(222, 120, 104) else Color3.fromRGB(232, 224, 210)
end

-- The health bar's memory between frames (HEALTH_BAR): the share of the bar that was full last
-- frame, the paler piece's (what was just lost, closing up), when health was last lost, and the
-- MaxHealth they were measured against.
local healthFrac = 1
local healthTrail = 1
local healthLostAt = 0
local healthMax = 0

local function isFirstPerson(): boolean
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - cam.Focus.Position).Magnitude < 1.6
end

function HUD.init(
	getStamina: () -> number,
	getProximity: () -> number,
	isCrouching: () -> boolean,
	isSprinting: () -> boolean
)
	build()
	-- The aim dot (first person, and third person over the shoulder): lines up doors, fuses,
	-- prompts and shots.
	local dot = Theme.new("Frame", {
		Name = "Crosshair",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(4, 4),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Parent = gui,
	})
	Theme.corner(dot, 2)
	-- Stealth eye: opens as the monster notices you (player attribute "Seen", 0..1).
	local eye = Theme.label({
		Name = "SeenEye",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -26),
		Size = UDim2.fromOffset(40, 26),
		Text = "👁",
		TextSize = 22,
		TextTransparency = 1,
		Parent = gui,
	})
	for _, attr in { "Phase", "Stage", "Objective", "Goal", "SideObjective", "Timer", "TimerUrgent" } do
		gs:GetAttributeChangedSignal(attr):Connect(refreshObjective)
	end
	readChecklist()
	gs:GetAttributeChangedSignal("Checklist"):Connect(function()
		readChecklist()
		refreshObjective()
	end)
	-- The checklist's lines wait for the paper to be in sight (after the intro card, a cutscene).
	local function onSight()
		queueAnimate(0.8)
	end
	gs:GetAttributeChangedSignal("Phase"):Connect(onSight)
	player:GetAttributeChangedSignal("InCutscene"):Connect(onSight)
	gui:GetPropertyChangedSignal("Enabled"):Connect(onSight)
	objectivePanel:GetPropertyChangedSignal("Visible"):Connect(onSight)
	-- Ticked lines leave after a while, with or without anything else changing.
	task.spawn(function()
		while true do
			task.wait(1)
			for _, row in rows do
				if row.done then
					refreshObjective()
					break
				end
			end
		end
	end)
	-- A new goal's thought, for whoever's in the night: held through the intro's black screen and
	-- any cutscene, then shown once they can see again.
	local pending: string? = nil
	local function clear(): boolean
		return gs:GetAttribute("Phase") == "Playing" and not player:GetAttribute("InCutscene")
	end
	local function flush()
		local phase = gs:GetAttribute("Phase")
		if phase ~= "Playing" and phase ~= "Intro" then
			pending = nil
			return
		end
		local text = pending
		if not text or not clear() then
			return
		end
		-- (A beat later, and only if no cutscene began meanwhile: a night's opening starts just
		-- after the round does. If one did, its end flushes this again.)
		task.delay(0.8, function()
			if pending == text and clear() then
				pending = nil
				HUD.thought(text)
			end
		end)
	end
	gs:GetAttributeChangedSignal("ThoughtN"):Connect(function()
		local status = player:GetAttribute("Status")
		local thought = gs:GetAttribute("Thought")
		if (status == "Alive" or status == "Dead") and typeof(thought) == "string" then
			pending = thought
			flush()
		end
	end)
	gs:GetAttributeChangedSignal("Phase"):Connect(flush)
	player:GetAttributeChangedSignal("InCutscene"):Connect(flush)
	player:GetAttributeChangedSignal("Status"):Connect(refreshObjective)
	refreshObjective()

	local function bindCoins()
		local ls = player:WaitForChild("leaderstats", 30)
		local coins = ls and ls:WaitForChild("Coins", 10) :: IntValue?
		if coins then
			coinLabel.Text = Config.money(coins.Value)
			coins.Changed:Connect(function(v)
				coinLabel.Text = Config.money(v)
			end)
		end
	end
	task.spawn(bindCoins)

	RunService.RenderStepped:Connect(function(dt)
		local status = player:GetAttribute("Status")
		local alive = status == "Alive"
		statusPanel.Visible = alive or status == "Lobby"
		dot.Visible = (alive or status == "Lobby")
			and not player:GetAttribute("Hidden")
			and (isFirstPerson() or player:GetAttribute("ShoulderView") == true) -- (client/Avatar)
		local phase = gs:GetAttribute("Phase")
		local lives, maxLives = player:GetAttribute("Lives"), player:GetAttribute("LivesMax")
		local inNight = (phase == "Playing" or phase == "Intro") and typeof(lives) == "number"
		local livesText = if inNight and alive and typeof(maxLives) == "number" then hearts(lives, maxLives) else ""
		if livesLabel.Text ~= livesText then
			livesLabel.Text = livesText
		end
		local back = player:GetAttribute("RespawnAt")
		local respawnText = ""
		if inNight and status == "Dead" and player:GetAttribute("Respawning") then
			-- (Getting up is theirs to ask for from RespawnFrom: client Spectate. Nothing else gets
			-- them up, unless the server gave a RespawnAt: Config.RespawnDelay.)
			local t = workspace:GetServerTimeNow()
			local from = player:GetAttribute("RespawnFrom")
			local left = if lives <= 1 then "last life" else string.format("%d lives left", lives)
			if typeof(from) == "number" and t < from then
				respawnText = string.format("You're down.   %s", left)
			elseif typeof(back) == "number" then
				local secs = math.max(0, math.ceil(back - t))
				respawnText = string.format("SPACE: get back up   ·   %s   ·   on your own in %d", left, secs)
			else
				respawnText = string.format("SPACE: get back up when you like   ·   %s", left)
			end
		elseif inNight and status == "Dead" and Config.reviveFee(player) then
			-- (Shared.Economy's REVIVE_FEE: out of hearts on a job. The way back is the two buttons
			-- over this line, client Spectate; with the whole crew out, the truck's wait counts
			-- down here: GameState CareerReviveEnds, server Career/Revive.)
			local ends = gs:GetAttribute("CareerReviveEnds")
			local from = player:GetAttribute("CareerReviveFrom")
			local t = workspace:GetServerTimeNow()
			if typeof(ends) == "number" and t >= ends then
				-- (time's up and it's still here: somebody's purchase is under way, Economy.ReviveBuyWait)
				respawnText = "Out of hearts   ·   the truck is waiting on a purchase"
			elseif typeof(ends) == "number" then
				respawnText =
					string.format("Out of hearts   ·   the truck leaves in %d", math.max(0, math.ceil(ends - t)))
			elseif typeof(from) == "number" and t < from then
				respawnText = "You're down.   Out of hearts"
			else
				-- (Economy.REVIVE_BY_MATE: the rest of the crew can do it too, where they fell)
				respawnText = if Config.Economy.REVIVE_BY_MATE
					then "Out of hearts   ·   pay to get back up, or a crew mate revives you where you fell"
					else "Out of hearts   ·   pay to get back up"
			end
		end
		if respawnLabel.Text ~= respawnText then
			respawnLabel.Text = respawnText
		end
		local battery = player:GetAttribute("Battery") or 0
		local night = Config.getDifficulty(gs:GetAttribute("Mode"))
		-- Charge: three boxes (high / medium / low). The last one turns red, and blinks softly
		-- once it's nearly flat; while winding, the next box pulses.
		local frac = math.clamp(battery / Config.BatteryMax, 0, 1)
		local level = if battery <= 0 then 0 elseif frac > 2 / 3 then 3 elseif frac > 1 / 3 then 2 else 1
		local now = os.clock()
		local winding = player:GetAttribute("Winding") == true
		for i, cell in cells do
			local t = 1
			if i <= level then
				t = if level == 1 and battery < Config.LowBatteryFlicker
					then 0.45 + 0.3 * (0.5 + 0.5 * math.sin(now * 5))
					else 0.4
			elseif winding and i == level + 1 then
				t = 0.6 + 0.3 * (0.5 + 0.5 * math.sin(now * 6))
			end
			cell.BackgroundTransparency = t
			cell.BackgroundColor3 = if level == 1 then QUIET_WARN else METER
		end
		batteryStroke.Color = if level == 0 then QUIET_WARN else METER
		-- Stamina: only while you run (a quick fade once you stop).
		if isSprinting() and alive then
			lastRun = now
		end
		local want = if now - lastRun < 0.25 then 1 else 0
		staminaShown += (want - staminaShown) * math.min(1, dt * 8)
		staminaBack.BackgroundTransparency = 1 - 0.5 * staminaShown
		staminaFill.BackgroundTransparency = 1 - 0.7 * staminaShown
		staminaFill.Size = UDim2.fromScale(math.clamp(getStamina(), 0, 1), 1)
		windHint.TextColor3 = if battery < 25 then QUIET_WARN else QUIET
		-- (What the light has to say: by the charge meter, or with HINT_OVER_BAR on the one line
		-- over the hotbar, ahead of what's in your hand.)
		local lightLine = ""
		if winding then
			lightLine = "Winding... (makes noise!)"
		elseif battery <= 0 then
			lightLine = if night.WindEnabled == false
				then "Battery dead. Find batteries."
				else "Battery dead! Hold B to wind it up"
		elseif battery < 25 then
			lightLine = if night.WindEnabled == false then "Battery low..." else "Battery low. Hold B to wind"
		else
			-- (Nothing for a weapon in hand, 2026-12-13: picking one puts no words on the screen.)
			local held = player:GetAttribute("Equipped") or "Flashlight"
			lightLine = if player:GetAttribute("FlashlightOn")
					or (Config.isWeapon(held) and held ~= Config.Hands) -- (empty hands: the headlamp's hint still)
					or not Config.lightSource(player, held)
					or player:GetAttribute("FreeCarSeat") == 1 -- (driving: the headlights, not your torch)
				then ""
				elseif held == "Flashlight" then (if Config.LightSteps
					then "Click / F: flashlight on · F again: medium"
					else "Click / F: flashlight on")
				elseif Config.headlamp(player, held) then "F: headlamp on"
				else "F: gun light on"
		end
		windHint.Text = if HINT_OVER_BAR then "" else lightLine
		-- Carried items show on the hotbar now; this line just explains the one in your hand. Not a
		-- weapon, though: a gun, the bat or the axe in hand says nothing (its square, the store and
		-- the inventory card have the keys).
		local equipped = player:GetAttribute("Equipped") or "Flashlight"
		local info = Config.Items[equipped]
		local carried = if info
				and equipped ~= "Flashlight"
				and not Config.isWeapon(equipped)
			then info.Icon .. " " .. info.Hint
			else ""
		carryLabel.Text = if HINT_OVER_BAR then "" else carried
		-- A full hotbar (ten squares and the page chip, or a narrow screen) reaches these two lines
		-- and covered them: when it would, they sit just over its top instead, from its left edge
		-- (clear of the hearts).
		local barGui = player.PlayerGui:FindFirstChild("Hotbar")
		local hotbar = barGui and barGui:FindFirstChild("Bar")
		local hintX, lift = 46, 0
		if hotbar and hotbar:IsA("GuiObject") and hotbar.Visible then
			local panelX = statusPanel.AbsolutePosition.X
			local reach = panelX + 46 + math.max(windHint.TextBounds.X, carryLabel.TextBounds.X)
			if reach + 10 > hotbar.AbsolutePosition.X then
				lift = math.max(
					0,
					statusPanel.AbsolutePosition.Y + statusPanel.AbsoluteSize.Y - hotbar.AbsolutePosition.Y + 6
				)
				hintX = math.max(46, math.floor(hotbar.AbsolutePosition.X - panelX + 4))
				-- (Career's line of what's in the pouch, client Career/Bag, sits just over the bar
				-- too: the two go above it, not across it.)
				local bagGui = player.PlayerGui:FindFirstChild("CareerBag")
				local pouch = bagGui and bagGui:FindFirstChild("Counts")
				if pouch and pouch:IsA("TextLabel") and pouch.Visible and pouch.Text ~= "" then
					lift = math.max(
						lift,
						statusPanel.AbsolutePosition.Y + statusPanel.AbsoluteSize.Y - pouch.AbsolutePosition.Y + 3
					)
				end
			end
		end
		if windHint.Position.X.Offset ~= hintX or windHint.Position.Y.Offset ~= -lift then
			windHint.Position = UDim2.new(0, hintX, 1, -lift)
			carryLabel.Position = UDim2.new(0, hintX, 1, -18 - lift)
		end
		-- What's in your hand, its one line just over the hotbar (HINT_OVER_BAR). The light's own
		-- word (its key, a low battery) is said there too, and first: it's the shorter-lived one.
		local warned = lightLine ~= "" and battery < 25
		local line = if lightLine ~= "" then lightLine else carried
		local lined = HINT_OVER_BAR and line ~= "" and statusPanel.Visible
		if itemLine.Visible ~= lined then
			itemLine.Visible = lined
		end
		if lined then
			local origin = gui.AbsolutePosition
			local wide = math.max(120, math.min(ITEM_LINE.Wide, gui.AbsoluteSize.X - ITEM_LINE.Side * 2))
			local x, y = gui.AbsoluteSize.X / 2, gui.AbsoluteSize.Y - 84
			if hotbar and hotbar:IsA("GuiObject") and hotbar.Visible and hotbar.AbsoluteSize.X > 0 then
				x = hotbar.AbsolutePosition.X - origin.X + hotbar.AbsoluteSize.X / 2
				y = hotbar.AbsolutePosition.Y - origin.Y - ITEM_LINE.Gap
			end
			-- (Kept on the screen, whatever the hotbar's place.)
			x = math.clamp(x, wide / 2 + ITEM_LINE.Side, gui.AbsoluteSize.X - wide / 2 - ITEM_LINE.Side)
			x, y = math.floor(x + 0.5), math.floor(y + 0.5)
			if itemLine.Position.X.Offset ~= x or itemLine.Position.Y.Offset ~= y then
				itemLine.Position = UDim2.fromOffset(x, y)
			end
			if itemFit.text ~= line or itemFit.wide ~= wide then
				-- (One line, always: the letters come down until it fits, and then it's cut.)
				itemFit.text, itemFit.wide = line, wide
				local size = ITEM_LINE.Most
				while
					size > ITEM_LINE.Least
					and TextService:GetTextSize(line, size, itemLine.Font, Vector2.new(4000, 100)).X > wide
				do
					size -= 1
				end
				itemLine.Size = UDim2.fromOffset(wide, ITEM_LINE.Tall)
				itemLine.TextSize = size
				itemLine.Text = line
			end
			itemLine.TextColor3 = if warned
				then ITEM_LINE.WarnColor
				elseif os.clock() < itemLit then ITEM_LINE.LitColor
				else ITEM_LINE.Color
		end

		-- The health bar (HEALTH_BAR): the body's health while you're up in Career.
		local body = player.Character
		local hum = body and body:FindFirstChildOfClass("Humanoid")
		local showHealth = HEALTH_BAR
			and inNight
			and alive
			and hum ~= nil
			and hum.MaxHealth > 0
			and gs:GetAttribute("Mode") == "Career"
			and gs:GetAttribute("CareerBrawl") ~= true
		if healthBack.Visible ~= showHealth then
			healthBack.Visible = showHealth
			healthLabel.Visible = showHealth
		end
		if showHealth and hum then
			local max = hum.MaxHealth
			local full = math.clamp(hum.Health / max, 0, 1)
			local width = math.clamp(HEALTH_PX.body + (max - 100) * HEALTH_PX.point, HEALTH_PX.least, HEALTH_PX.most)
			if hotbar and hotbar:IsA("GuiObject") and hotbar.Visible then
				-- (A narrow screen: the bar stops short of the hotbar.)
				local room = hotbar.AbsolutePosition.X - healthBack.AbsolutePosition.X - 12
				width = math.max(HEALTH_PX.least, math.min(width, room))
			end
			width = math.floor(width + 0.5)
			if healthBack.Size.X.Offset ~= width then
				healthBack.Size = UDim2.fromOffset(width, 5)
			end
			-- (A new body, or the Health upgrade just bought: nothing was lost, the bar is another bar.)
			if max ~= healthMax then
				healthMax = max
				healthTrail = full
			end
			if full >= healthTrail then
				healthTrail = full
			else
				if full < healthFrac - 0.0005 then
					healthLostAt = now
				end
				if now - healthLostAt >= HEALTH_HOLD then
					healthTrail = math.max(full, healthTrail - dt * math.max(0.25, (healthTrail - full) * 3))
				end
			end
			healthFrac = full
			healthFill.Size = UDim2.fromScale(full, 1)
			healthFill.Visible = full * width >= 1
			healthLost.Size = UDim2.fromScale(healthTrail, 1)
			healthLost.Visible = healthTrail > full
			local number = tostring(math.max(if hum.Health > 0 then 1 else 0, math.floor(hum.Health + 0.5)))
			if healthLabel.Text ~= number then
				healthLabel.Text = number
			end
			-- (The number ends where the bar does, but never runs into the hearts.)
			local right = 24 + math.max(width, livesLabel.TextBounds.X + 10 + healthLabel.TextBounds.X)
			if healthLabel.Position.X.Offset ~= right then
				healthLabel.Position = UDim2.new(0, right, 1, -66)
			end
		end

		-- (In a vent client/Crawl shows its own line: W / S crawl · E climb out.)
		-- (With what's in your hand saying its line over the hotbar, HINT_OVER_BAR, this one
		-- stands over that.)
		local hintY = if itemLine.Visible then -90 - ITEM_LINE.Tall - 2 else -90
		if hint.Position.Y.Offset ~= hintY then
			hint.Position = UDim2.new(0.5, 0, 1, hintY)
		end
		local crawling = player:GetAttribute("Crawling") ~= nil
		if player:GetAttribute("Hidden") and not crawling then
			hint.Text = "HIDDEN. Stay quiet... (E / Space to leave)"
			hint.TextColor3 = Color3.fromRGB(150, 220, 150)
		elseif player:GetAttribute("InBush") then
			hint.Text = "Hiding in the bushes"
			hint.TextColor3 = Color3.fromRGB(150, 220, 150)
		elseif isCrouching() and alive and not crawling then
			hint.Text = "Crouching (quiet)"
			hint.TextColor3 = C.Muted
		else
			hint.Text = ""
		end

		local seen = if alive then (player:GetAttribute("Seen") or 0) else 0
		eye.TextTransparency = 1 - math.clamp(seen * 0.9, 0, 0.9)
		eye.TextColor3 = if seen >= 1 then Color3.fromRGB(255, 70, 60) else Color3.fromRGB(235, 225, 210)
		eye.Size = UDim2.fromOffset(40, 18 + seen * 10)

		local p = if alive then getProximity() else 0
		-- Hurt (small enemies bite) reddens the edges too; health regenerates slowly.
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if alive and h and h.MaxHealth > 0 then
			p = math.max(p, (1 - h.Health / h.MaxHealth) * 0.85)
		end
		for _, edge in vignette:GetChildren() do
			if edge:IsA("Frame") then
				edge.BackgroundTransparency = 1 - math.clamp(0.35 + p * 0.6, 0, 0.95) * (if alive then 1 else 0)
				edge.BackgroundColor3 = Color3.fromRGB(0, 0, 0):Lerp(Color3.fromRGB(110, 0, 0), p)
			end
		end
	end)
end

function HUD.gui(): ScreenGui
	return gui
end

return HUD
