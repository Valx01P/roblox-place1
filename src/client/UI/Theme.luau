-- UI building helpers + the game's look: dark, quiet and serious. No horror-movie lettering
-- (the user found the big red Creepster titles made it feel less serious): plain condensed
-- titles in off-white, red only as a thin accent.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Theme = {}

Theme.Colors = {
	Panel = Color3.fromRGB(14, 12, 14),
	PanelLight = Color3.fromRGB(30, 26, 30),
	Stroke = Color3.fromRGB(58, 52, 50),
	Text = Color3.fromRGB(232, 224, 210),
	Muted = Color3.fromRGB(150, 140, 130),
	Accent = Color3.fromRGB(176, 58, 50),
	Battery = Color3.fromRGB(250, 220, 110),
	BatteryLow = Color3.fromRGB(240, 60, 50),
	Stamina = Color3.fromRGB(120, 200, 255),
	Coin = Color3.fromRGB(255, 205, 60),
	Good = Color3.fromRGB(110, 220, 120),
}

Theme.Title = Enum.Font.Oswald
Theme.Body = Enum.Font.SpecialElite
Theme.Bold = Enum.Font.GothamBold
-- Anything read as a sentence or two (an item's description, a status line): a clean regular
-- face, a comfortable size and air between the lines. (The typewriter Body at 15 was hard to read
-- in the store, 2026-12-13: uneven strokes, tight lines. Body stays for short atmospheric lines.)
Theme.Read = Enum.Font.Gotham
Theme.ReadSize = 17
Theme.ReadLine = 1.3 -- (LineHeight: × the face's own line spacing)
-- Handwriting for the HUD's goal checklist. (IndieFlower, the car's glovebox-note hand, read too
-- thin and small on a dark screen; PatrickHand is the chunkier, more legible hand.)
Theme.Hand = Enum.Font.PatrickHand
-- A scrap of notepad paper in the dark and the ink on it (the glovebox note's, a shade dimmer
-- so it doesn't glare at night).
Theme.Paper = Color3.fromRGB(208, 199, 174)
Theme.Ink = Color3.fromRGB(34, 29, 52)

local function apply(inst: Instance, props: { [string]: any }?)
	if not props then
		return inst
	end
	local parent = props.Parent
	for k, v in props do
		if k ~= "Parent" and k ~= "Children" then
			(inst :: any)[k] = v
		end
	end
	if props.Children then
		for _, c in props.Children do
			c.Parent = inst
		end
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

function Theme.new(className: string, props: { [string]: any }?): any
	return apply(Instance.new(className), props)
end

function Theme.corner(parent: Instance, radius: number?)
	return Theme.new("UICorner", { CornerRadius = UDim.new(0, radius or 8), Parent = parent })
end

function Theme.stroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	return Theme.new("UIStroke", {
		Color = color or Theme.Colors.Stroke,
		Thickness = thickness or 1.5,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = parent,
	})
end

function Theme.padding(parent: Instance, px: number)
	return Theme.new("UIPadding", {
		PaddingTop = UDim.new(0, px),
		PaddingBottom = UDim.new(0, px),
		PaddingLeft = UDim.new(0, px),
		PaddingRight = UDim.new(0, px),
		Parent = parent,
	})
end

function Theme.panel(props: { [string]: any }): Frame
	local f = Theme.new("Frame", {
		BackgroundColor3 = Theme.Colors.Panel,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
	})
	apply(f, props)
	Theme.corner(f, 10)
	Theme.stroke(f)
	return f
end

function Theme.label(props: { [string]: any }): TextLabel
	local l = Theme.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.Body,
		TextColor3 = Theme.Colors.Text,
		TextScaled = false,
		TextSize = 18,
		TextWrapped = true,
		RichText = true,
	})
	apply(l, props)
	return l
end

-- A block of reading text (Theme.Read): left, from the top, wrapped, full-strength off-white.
-- `props` override any of it (a smaller TextSize for a quiet line, a muted colour).
function Theme.reading(props: { [string]: any }): TextLabel
	local l = Theme.new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Theme.Read,
		TextColor3 = Theme.Colors.Text,
		TextScaled = false,
		TextSize = Theme.ReadSize,
		LineHeight = Theme.ReadLine,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		RichText = true,
	})
	apply(l, props)
	return l
end

function Theme.button(props: { [string]: any }): TextButton
	local b = Theme.new("TextButton", {
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		Font = Theme.Bold,
		TextColor3 = Theme.Colors.Text,
		TextSize = 18,
		AutoButtonColor = true,
	})
	apply(b, props)
	Theme.corner(b, 8)
	Theme.stroke(b, Theme.Colors.Stroke, 1.5)
	return b
end

-- The Robux button (Config.RobuxBuy, 2026-12-15: every thing sold has two buy buttons, its cash
-- price and its price in Robux). One look wherever it stands (the truck computer's till, the
-- lobby's buy card, anything else that sells for both), so which button is which reads at a
-- glance: the cash one is the place's own button, this one is green and carries Roblox's own
-- Robux sign (Theme.RobuxMark: a character every Roblox font draws) and the word.
Theme.Colors.Robux = Color3.fromRGB(22, 96, 66)
Theme.Colors.RobuxText = Color3.fromRGB(236, 250, 240)
Theme.RobuxMark = utf8.char(0xE002)

-- A Robux button: Theme.button's, in the Robux look. `props` override any of it.
function Theme.robuxButton(props: { [string]: any }): TextButton
	local all: { [string]: any } = {
		Name = "Robux",
		BackgroundColor3 = Theme.Colors.Robux,
		TextColor3 = Theme.Colors.RobuxText,
		RichText = true,
		Text = "",
	}
	for k, v in props do
		all[k] = v
	end
	return Theme.button(all)
end

-- What a Robux button says: the sign, the price, ROBUX small (`wordSize`), then `hint` (rich
-- text: the key that presses it, where one does).
function Theme.robuxText(robux: number, wordSize: number, hint: string?): string
	return string.format('%s %d <font size="%d">ROBUX</font>%s', Theme.RobuxMark, robux, wordSize, hint or "")
end

-- An amount control (rounds in bulk, Shared.Economy's BULK_ROUNDS: the order ×1, ×10, ×100; and
-- anything else sold by the step): the steps side by side in one small bar, the one in force lit,
-- and at its end, small, the key that goes on to the next. One look wherever it stands (the truck
-- computer's rounds rows, the lobby's box of rounds). `props`: the bar's own (Position, Size,
-- Parent...). `labels`: a step's words each. `onPick(i)`: step `i`'s own click.
-- Returns the bar, and `show(i, key)`: step `i` lit, `key` the key's name ("" or nil: none shown).
function Theme.steps(
	props: { [string]: any },
	labels: { string },
	textSize: number,
	onPick: (number) -> ()
): (Frame, (number, string?) -> ())
	local KEY_W = 24
	local bar = Theme.new("Frame", {
		Name = "Amount",
		BackgroundColor3 = Theme.Colors.Panel,
		BorderSizePixel = 0,
	})
	apply(bar, props)
	Theme.corner(bar, 6)
	Theme.stroke(bar, Theme.Colors.Stroke, 1.2)
	local holder = Theme.new("Frame", {
		Name = "Steps",
		Size = UDim2.new(1, -KEY_W, 1, 0),
		BackgroundTransparency = 1,
		Parent = bar,
	})
	local cells: { TextButton } = {}
	for i, text in labels do
		local cell = Theme.new("TextButton", {
			Name = "Step" .. i,
			Position = UDim2.new((i - 1) / #labels, 2, 0, 2),
			Size = UDim2.new(1 / #labels, -2, 1, -4),
			BackgroundColor3 = Theme.Colors.PanelLight,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Font = Theme.Bold, -- (the title face draws "×" too small to read)
			TextSize = textSize,
			TextColor3 = Theme.Colors.Muted,
			Text = text,
			Parent = holder,
		})
		Theme.corner(cell, 4)
		cell.Activated:Connect(function()
			onPick(i)
		end)
		cells[i] = cell
	end
	local key = Theme.label({
		Name = "Key",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, KEY_W, 1, 0),
		Font = Theme.Bold,
		TextSize = math.max(11, textSize - 2),
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = bar,
	})
	local function show(at: number, name: string?)
		for i, cell in cells do
			local on = i == at
			cell.BackgroundTransparency = if on then 0 else 1
			cell.TextColor3 = if on then Theme.Colors.Text else Theme.Colors.Muted
		end
		local named = name ~= nil and name ~= ""
		key.Text = if named then name :: string else ""
		key.Visible = named
		holder.Size = UDim2.new(1, if named then -KEY_W else -2, 1, 0)
	end
	show(1, nil)
	return bar, show
end

function Theme.screen(name: string, order: number?): ScreenGui
	local gui = Theme.new("ScreenGui", {
		Name = name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = order or 1,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	return gui
end

function Theme.tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?)
	local t =
		TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

function Theme.isTouch(): boolean
	return game:GetService("UserInputService").TouchEnabled and not game:GetService("UserInputService").KeyboardEnabled
end

return Theme
