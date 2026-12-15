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
