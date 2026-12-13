-- ModuleScript → Client.UI.Struggle
-- The last-chance escapes when a monster has you (server/Struggle decides; this draws and sends input):
--   Mash   — grabbed in the open: mash Space (tap the big button on touch, A on a gamepad) to fill
--            the bar before time runs out. A full bar always tears you free.
--   Locker — dragged out of a hiding place: a button pops up, then another; click each (tap / press
--            its gamepad button) before its ring closes. Miss one and it's over.
-- Meanwhile the camera holds on its face. A fail hands over to Scares' "Caught" sequence; tearing
-- free gives the camera back.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Theme)

local Struggle = {}

local deps: any

local gui: ScreenGui
local root: TextButton -- full screen, Modal while the buttons are up (frees the cursor)
local title: TextLabel
local hint: TextLabel
local barBack: Frame
local barFill: Frame
local timeLine: Frame
local tapButton: TextButton

local active: string? = nil -- "Mash" | "Locker"
local token = 0
local camConn: RBXScriptConnection? = nil
local shakeUntil = 0

local PAD_BUTTONS = { Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY }
local PAD_GLYPH = {
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
}

local function gamepad(): boolean
	return UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
end

local function jolt(seconds: number)
	shakeUntil = math.max(shakeUntil, os.clock() + seconds)
end

-- A faint light on its face (this screen only): in a dark room with your flashlight off you'd
-- otherwise be struggling against a black screen. It stays a moment past a fail, for the death.
local faceLight: BasePart? = nil
local lightUntil = 0
local function lightFace(head: BasePart, seconds: number)
	lightUntil = os.clock() + seconds
	if faceLight and faceLight.Parent then
		return
	end
	local part = Instance.new("Part")
	part.Name = "StruggleLight"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	local light = Instance.new("PointLight")
	light.Range = 13
	light.Brightness = 1.3
	light.Color = Color3.fromRGB(255, 214, 196)
	light.Shadows = false
	light.Parent = part
	part.Parent = workspace
	faceLight = part
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if os.clock() > lightUntil or not head.Parent or not cam then
			conn:Disconnect()
			part:Destroy()
			if faceLight == part then
				faceLight = nil
			end
			return
		end
		-- Between you and it, a little above: lights the face, not the back of its head.
		part.Position = cam.CFrame.Position:Lerp(head.Position, 0.4) + Vector3.new(0, 0.8, 0)
	end)
end

-- Hold the view on its face, trembling.
local function holdCamera(head: BasePart?)
	local cam = workspace.CurrentCamera
	if not cam or not head then
		return
	end
	deps.Scares.setLocked(true)
	cam.CameraType = Enum.CameraType.Scriptable
	lightFace(head, 8)
	local start = os.clock()
	if camConn then
		camConn:Disconnect()
	end
	-- (Framed from in front of its body, just under face height: from your own eyes, under a
	-- tall monster's chin, all you'd see is its jaw.)
	local body = head:FindFirstAncestorWhichIsA("Model")
	camConn = RunService.RenderStepped:Connect(function()
		if not head.Parent then
			return
		end
		local face = head.Position
		local r = body and body.PrimaryPart
		local fwd = if r then r.CFrame.LookVector else head.CFrame.LookVector
		fwd = Vector3.new(fwd.X, 0, fwd.Z)
		fwd = if fwd.Magnitude > 0.01 then fwd.Unit else Vector3.new(0, 0, -1)
		local from = face + fwd * 3.3 + Vector3.new(0, -0.7, 0)
		local t = os.clock() - start
		local k = 0.012 + (if os.clock() < shakeUntil then 0.05 else 0)
		cam.CFrame = CFrame.lookAt(from, face + Vector3.new(0, -0.25, 0))
			* CFrame.Angles(math.noise(t * 18, 1) * k, math.noise(t * 18, 2) * k, math.noise(t * 18, 3) * k * 1.5)
		cam.FieldOfView = 62
	end)
end

local function releaseCamera(restore: boolean)
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	lightUntil = 0
	deps.Scares.setLocked(false)
	if restore then
		deps.Scares.restoreCamera()
	end
end

local function clearButtons()
	for _, c in root:GetChildren() do
		if c:GetAttribute("QTE") then
			c:Destroy()
		end
	end
end

local function hideAll()
	active = nil
	root.Visible = false
	root.Modal = false
	tapButton.Visible = false
	clearButtons()
	ContextActionService:UnbindAction("StruggleMash")
	for _, kc in PAD_BUTTONS do
		ContextActionService:UnbindAction("StruggleQTE" .. kc.Name)
	end
end

-- Mash ------------------------------------------------------------------------------------------

local function startMash(head: BasePart?, spec)
	local my = token
	local need = tonumber(spec.need) or 12
	local seconds = tonumber(spec.time) or 2.4
	local presses = 0
	local started = os.clock()
	active = "Mash"
	root.Visible = true
	root.Modal = false
	title.Text = "BREAK FREE!"
	hint.Text = if Theme.isTouch() then "TAP AS FAST AS YOU CAN" elseif gamepad() then "MASH Ⓐ" else "MASH [SPACE]"
	barBack.Visible = true
	barFill.Size = UDim2.fromScale(0, 1)
	timeLine.Size = UDim2.fromScale(1, 1)
	tapButton.Visible = Theme.isTouch()
	holdCamera(head)

	local function press()
		if active ~= "Mash" or token ~= my or presses >= need then
			return
		end
		presses += 1
		Net.Request:FireServer("Struggle", "Press")
		barFill.Size = UDim2.fromScale(presses / need, 1)
		jolt(0.12)
		if presses >= need then
			hint.Text = "..."
		end
	end
	ContextActionService:BindActionAtPriority("StruggleMash", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			press()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	Struggle._press = press

	task.spawn(function()
		while token == my and active == "Mash" do
			local u = math.clamp((os.clock() - started) / seconds, 0, 1)
			timeLine.Size = UDim2.fromScale(1 - u, 1)
			task.wait()
		end
	end)
end

-- Locker: the timed buttons ------------------------------------------------------------------------

local function startLocker(head: BasePart?, spec)
	local my = token
	local count = tonumber(spec.count) or 4
	local window = tonumber(spec.window) or 0.9
	local first = tonumber(spec.first) or 1.4
	local gap = tonumber(spec.gap) or 0.18
	local spots = if typeof(spec.spots) == "table" then spec.spots else {}
	active = "Locker"
	root.Visible = true
	root.Modal = true -- frees the mouse in first person
	title.Text = "FIGHT BACK!"
	hint.Text = if Theme.isTouch()
		then "TAP THEM, QUICK"
		elseif gamepad() then "PRESS THE BUTTONS"
		else "CLICK THEM, QUICK"
	barBack.Visible = false
	tapButton.Visible = false
	holdCamera(head)

	local hits = 0
	local function report()
		if token == my then
			Net.Request:FireServer("Struggle", "Locker", hits)
		end
	end

	task.spawn(function()
		local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local px = math.clamp(math.floor(math.min(vp.X, vp.Y) * 0.16), 74, 150)
		for i = 1, count do
			if token ~= my or active ~= "Locker" then
				return
			end
			local spot = spots[i] or { 0.3 + math.random() * 0.4, 0.3 + math.random() * 0.4 }
			local pad = PAD_BUTTONS[math.random(1, #PAD_BUTTONS)]
			local done = false
			local hit = false
			local btn = Theme.new("TextButton", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(spot[1], spot[2]),
				Size = UDim2.fromOffset(px, px),
				BackgroundColor3 = Color3.fromRGB(150, 18, 16),
				BackgroundTransparency = 0.05,
				AutoButtonColor = false,
				Font = Theme.Title,
				TextScaled = true,
				TextColor3 = Color3.fromRGB(255, 235, 225),
				Text = if gamepad() then PAD_GLYPH[pad] else "!",
				ZIndex = 5,
				Parent = root,
			})
			btn:SetAttribute("QTE", true)
			Theme.corner(btn, px)
			Theme.stroke(btn, Color3.fromRGB(255, 200, 190), 2.5)
			-- The closing ring: starts wide, shrinks onto the button as its time runs out.
			local ring = Theme.new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = btn.Position,
				Size = UDim2.fromOffset(px * 2.2, px * 2.2),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Parent = root,
			})
			ring:SetAttribute("QTE", true)
			Theme.corner(ring, px * 2)
			Theme.stroke(ring, Color3.fromRGB(255, 70, 60), 3)
			local limit = if i == 1 then first else window
			Theme.tween(ring, limit, { Size = UDim2.fromOffset(px, px) }, Enum.EasingStyle.Linear)
			local function onHit()
				if done then
					return
				end
				done, hit = true, true
			end
			btn.Activated:Connect(onHit)
			local action = "StruggleQTE" .. pad.Name
			ContextActionService:BindActionAtPriority(action, function(_, inputState)
				if inputState == Enum.UserInputState.Begin then
					onHit()
				end
				return Enum.ContextActionResult.Sink
			end, false, 3000, pad)
			local t0 = os.clock()
			while not done and os.clock() - t0 < limit and token == my do
				task.wait()
			end
			ContextActionService:UnbindAction(action)
			done = true
			btn:Destroy()
			ring:Destroy()
			if token ~= my then
				return
			end
			if not hit then
				title.Text = "TOO SLOW"
				hint.Text = ""
				report()
				return
			end
			hits += 1
			jolt(0.18)
			task.wait(gap)
		end
		hint.Text = "..."
		report()
	end)
end

-- Events --------------------------------------------------------------------------------------------

function Struggle.onEvent(kind: string, a: any, b: any, c: any)
	if kind == "Struggle" then
		token += 1
		hideAll()
		local head = if typeof(b) == "Instance" and b:IsA("BasePart") then b else nil
		local spec = if typeof(c) == "table" then c else {}
		if a == "Locker" then
			startLocker(head, spec)
		else
			startMash(head, spec)
		end
	elseif kind == "StruggleEnd" then
		token += 1
		local wasActive = active ~= nil
		hideAll()
		if a == true then
			releaseCamera(true)
			deps.HUD.notify("You tore free. RUN.", Color3.fromRGB(255, 120, 100))
		elseif wasActive then
			lightUntil = os.clock() + 3 -- (keep its face lit through the death shot)
			-- Its grip held: the server's "Caught" takes the camera from here.
			if camConn then
				camConn:Disconnect()
				camConn = nil
			end
			deps.Scares.setLocked(false)
		end
	elseif kind == "Died" or kind == "RoundEnd" then
		if active then
			token += 1
			hideAll()
			releaseCamera(false)
		end
	end
end

function Struggle.isOpen(): boolean
	return active == "Locker"
end

function Struggle.init(dependencies)
	deps = dependencies
	gui = Theme.screen("Struggle", 25)
	root = Theme.new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Visible = false,
		Parent = gui,
	})
	title = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.8, 0.07),
		Font = Theme.Title,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		TextStrokeTransparency = 0.3,
		Text = "",
		ZIndex = 6,
		Parent = root,
	})
	hint = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.67),
		Size = UDim2.fromScale(0.6, 0.05),
		Font = Theme.Bold,
		TextScaled = true,
		TextColor3 = Theme.Colors.Text,
		TextStrokeTransparency = 0.4,
		Text = "",
		ZIndex = 6,
		Parent = root,
	})
	barBack = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.78),
		Size = UDim2.fromScale(0.42, 0.035),
		BackgroundColor3 = Color3.fromRGB(20, 8, 8),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = root,
	})
	Theme.corner(barBack, 6)
	Theme.stroke(barBack, Color3.fromRGB(120, 30, 28), 2)
	barFill = Theme.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(230, 60, 48),
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = barBack,
	})
	Theme.corner(barFill, 6)
	-- How long you have left: a thin line under the bar, running out.
	local timeBack = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 0, 1, 6),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = barBack,
	})
	timeLine = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(240, 220, 200),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = timeBack,
	})
	tapButton = Theme.new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.84, 0.58),
		Size = UDim2.fromScale(0.22, 0.22),
		BackgroundColor3 = Color3.fromRGB(150, 18, 16),
		AutoButtonColor = true,
		Font = Theme.Title,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 235, 225),
		Text = "TAP!",
		Visible = false,
		ZIndex = 8,
		Parent = root,
	})
	Theme.new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = tapButton })
	Theme.corner(tapButton, 400)
	tapButton.Activated:Connect(function()
		if Struggle._press then
			Struggle._press()
		end
	end)
end

return Struggle
