-- The combination dial (server/Combo): a padlock's wheels up close. Roll each wheel (click the
-- arrows, scroll over it, or the arrow keys), or type the digits; Enter or TRY tests it. A wrong
-- number rattles the shackle and the dial shakes; the right one springs it open. Walking off,
-- getting caught or hiding closes it. The cursor is free while it's up (a Modal button).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Parent.Audio)
local Theme = require(script.Parent.Theme)

local Combo = {}

local player = Players.LocalPlayer
local C = Theme.Colors
local REACH = 10
local BRASS = Color3.fromRGB(176, 146, 82)
local BRASS_DARK = Color3.fromRGB(96, 78, 44)
local DIGIT_KEYS = {
	Enum.KeyCode.Zero,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
}

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local hintLabel: TextLabel
local wheelRow: Frame
local tryButton: TextButton
local cursor: TextButton
local current: { id: number, part: BasePart?, digits: number, values: { number }, selected: number }? = nil
local wheels: { { frame: Frame, digit: TextLabel, above: TextLabel, below: TextLabel } } = {}
local busy = false
local watch: RBXScriptConnection? = nil

local function click(pitch: number?)
	Audio.play("Click", { Volume = 0.35, PlaybackSpeed = pitch or (1.5 + math.random() * 0.2) })
end

local function render()
	local c = current
	if not c then
		return
	end
	for i, w in wheels do
		local v = c.values[i] or 0
		w.digit.Text = tostring(v)
		w.above.Text = tostring((v + 1) % 10)
		w.below.Text = tostring((v + 9) % 10)
		local stroke = w.frame:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if i == c.selected then C.Accent else BRASS_DARK
			stroke.Thickness = if i == c.selected then 3 else 2
		end
	end
end

local function roll(i: number, by: number)
	local c = current
	if not c or busy or not c.values[i] then
		return
	end
	c.values[i] = (c.values[i] + by) % 10
	c.selected = i
	click()
	render()
end

local function close()
	if not current then
		return
	end
	current = nil
	busy = false
	panel.Visible = false
	cursor.Visible = false
	ContextActionService:UnbindAction("GigglesCombo")
	if watch then
		watch:Disconnect()
		watch = nil
	end
end

local function try()
	local c = current
	if not c or busy then
		return
	end
	busy = true
	local code = ""
	for _, v in c.values do
		code ..= tostring(v)
	end
	click(1.1)
	Net.Request:FireServer("ComboTry", c.id, code)
	task.delay(1.5, function()
		-- (no answer: let them try again)
		if current == c then
			busy = false
		end
	end)
end

local function shake()
	local home = panel.Position
	for i = 1, 6 do
		panel.Position = home + UDim2.fromOffset(if i % 2 == 0 then 8 else -8, 0)
		task.wait(0.035)
	end
	panel.Position = home
end

local function buildWheels(n: number)
	for _, w in wheels do
		w.frame:Destroy()
	end
	table.clear(wheels)
	for i = 1, n do
		local frame = Theme.new("Frame", {
			Size = UDim2.fromOffset(64, 132),
			BackgroundColor3 = BRASS,
			BorderSizePixel = 0,
			LayoutOrder = i,
			Parent = wheelRow,
		})
		Theme.corner(frame, 10)
		Theme.stroke(frame, BRASS_DARK, 2)
		Theme.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(70, 56, 30)),
				ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 240, 200)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 56, 30)),
			}),
			Parent = frame,
		})
		local function num(y: number, size: number, transparency: number): TextLabel
			return Theme.label({
				Size = UDim2.new(1, 0, 0, size),
				Position = UDim2.new(0, 0, 0.5, y),
				AnchorPoint = Vector2.new(0, 0.5),
				Font = Theme.Bold,
				TextSize = size,
				TextColor3 = Color3.fromRGB(34, 26, 14),
				TextTransparency = transparency,
				Text = "0",
				Parent = frame,
			})
		end
		local above = num(-38, 22, 0.55)
		local digit = num(0, 40, 0)
		local below = num(38, 22, 0.55)
		local up = Theme.new("TextButton", {
			Size = UDim2.fromScale(1, 0.32),
			BackgroundTransparency = 1,
			Text = "",
			Parent = frame,
		})
		local down = Theme.new("TextButton", {
			Size = UDim2.fromScale(1, 0.32),
			Position = UDim2.fromScale(0, 0.68),
			BackgroundTransparency = 1,
			Text = "",
			Parent = frame,
		})
		local mid = Theme.new("TextButton", {
			Size = UDim2.fromScale(1, 0.36),
			Position = UDim2.fromScale(0, 0.32),
			BackgroundTransparency = 1,
			Text = "",
			Parent = frame,
		})
		up.Activated:Connect(function()
			roll(i, 1)
		end)
		down.Activated:Connect(function()
			roll(i, -1)
		end)
		mid.Activated:Connect(function()
			if current then
				current.selected = i
				render()
			end
		end)
		frame.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				roll(i, if input.Position.Z > 0 then 1 else -1)
			end
		end)
		table.insert(wheels, { frame = frame, digit = digit, above = above, below = below })
	end
end

local function onKey(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local c = current
	if not c then
		return Enum.ContextActionResult.Pass
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local k = input.KeyCode
	local d = table.find(DIGIT_KEYS, k)
	if d then
		-- Typing: set this wheel, move to the next.
		c.values[c.selected] = d - 1
		click()
		c.selected = math.min(c.selected + 1, c.digits)
		render()
	elseif k == Enum.KeyCode.Up then
		roll(c.selected, 1)
	elseif k == Enum.KeyCode.Down then
		roll(c.selected, -1)
	elseif k == Enum.KeyCode.Left then
		c.selected = math.max(1, c.selected - 1)
		render()
	elseif k == Enum.KeyCode.Right then
		c.selected = math.min(c.digits, c.selected + 1)
		render()
	elseif k == Enum.KeyCode.Return or k == Enum.KeyCode.KeypadEnter then
		try()
	elseif k == Enum.KeyCode.Backspace then
		close()
	end
	return Enum.ContextActionResult.Sink
end

local function open(id: number, label: string, digits: number, hint: string, part: BasePart?)
	close()
	local values = {}
	for i = 1, digits do
		values[i] = 0
	end
	current = { id = id, part = part, digits = digits, values = values, selected = 1 }
	titleLabel.Text = string.upper(label)
	hintLabel.Text = if hint ~= "" then hint else "Roll the wheels · Enter to try"
	buildWheels(digits)
	render()
	panel.Visible = true
	cursor.Visible = true
	local keys = table.clone(DIGIT_KEYS)
	for _, k in
		{
			Enum.KeyCode.Up,
			Enum.KeyCode.Down,
			Enum.KeyCode.Left,
			Enum.KeyCode.Right,
			Enum.KeyCode.Return,
			Enum.KeyCode.KeypadEnter,
			Enum.KeyCode.Backspace,
		}
	do
		table.insert(keys, k)
	end
	ContextActionService:BindActionAtPriority(
		"GigglesCombo",
		onKey,
		false,
		Enum.ContextActionPriority.High.Value,
		table.unpack(keys)
	)
	-- Walk off, get caught, hide: it's put away.
	watch = RunService.Heartbeat:Connect(function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local gone = not root
			or player:GetAttribute("Status") ~= "Alive"
			or player:GetAttribute("Hidden")
			or player:GetAttribute("InCutscene")
			or (part and part.Parent and (root.Position - part.Position).Magnitude > REACH)
			or (part ~= nil and part.Parent == nil)
		if gone then
			close()
		end
	end)
end

function Combo.isOpen(): boolean
	return current ~= nil
end

function Combo.init()
	gui = Theme.screen("Combo", 12)
	panel = Theme.panel({
		Size = UDim2.fromOffset(360, 290),
		Position = UDim2.fromScale(0.5, 0.52),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		Parent = gui,
	})
	Theme.new("UIScale", { Parent = panel })
	titleLabel = Theme.label({
		Size = UDim2.new(1, -24, 0, 30),
		Position = UDim2.fromOffset(12, 10),
		Font = Theme.Title,
		TextSize = 24,
		TextColor3 = C.Text,
		Text = "PADLOCK",
		Parent = panel,
	})
	hintLabel = Theme.label({
		Size = UDim2.new(1, -24, 0, 22),
		Position = UDim2.fromOffset(12, 40),
		TextSize = 14,
		TextColor3 = C.Muted,
		Text = "",
		Parent = panel,
	})
	wheelRow = Theme.new("Frame", {
		Size = UDim2.new(1, -24, 0, 140),
		Position = UDim2.fromOffset(12, 70),
		BackgroundTransparency = 1,
		Parent = panel,
	})
	Theme.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 12),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = wheelRow,
	})
	tryButton = Theme.button({
		Size = UDim2.new(0.5, -18, 0, 40),
		Position = UDim2.new(0, 12, 1, -52),
		Text = "TRY IT",
		Parent = panel,
	})
	local leave = Theme.button({
		Size = UDim2.new(0.5, -18, 0, 40),
		Position = UDim2.new(0.5, 6, 1, -52),
		Text = "LEAVE IT",
		TextColor3 = C.Muted,
		Parent = panel,
	})
	tryButton.Activated:Connect(try)
	leave.Activated:Connect(close)
	-- Frees the mouse while the dial is up.
	cursor = Theme.new("TextButton", {
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = "",
		Modal = true,
		Visible = false,
		Parent = gui,
	})
	-- Small screens: shrink to fit.
	local scale = panel:FindFirstChildOfClass("UIScale") :: UIScale
	local function fit()
		local cam = workspace.CurrentCamera
		if cam then
			scale.Scale = math.clamp((cam.ViewportSize.Y - 40) / 300, 0.6, 1.2)
		end
	end
	fit()
	if workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	end
	Net.Event.OnClientEvent:Connect(function(kind, a, b, c, d, e)
		if kind == "ComboOpen" then
			open(
				tonumber(a) or 0,
				tostring(b),
				tonumber(c) or 3,
				tostring(d or ""),
				if typeof(e) == "Instance" then e :: BasePart else nil
			)
		elseif kind == "ComboResult" and current and current.id == a then
			-- (`d`: the lock's own line for this result, else a padlock's.)
			local line = if typeof(d) == "string" and d ~= "" then d else nil
			if b then
				hintLabel.Text = line or "Click. The shackle springs open."
				hintLabel.TextColor3 = C.Good
				task.delay(0.7, function()
					hintLabel.TextColor3 = C.Muted
					close()
				end)
			else
				busy = false
				hintLabel.Text = if c then "Too far away." else (line or "It doesn't give. The shackle rattles.")
				task.spawn(shake)
			end
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		busy = false
	end)
end

return Combo
