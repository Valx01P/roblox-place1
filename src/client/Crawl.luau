-- Crawling through a vent (server/Survivors.crawl; the vents are built in server/Map/School).
-- The server lays your body flat in the duct, anchored and Hidden: nothing can see, hear or grab
-- you in there. This drives the camera along the vent's path instead, so every avatar fits:
-- down through the grate, along the duct as you crawl (W / S, the stick or the thumbstick; you
-- crawl the way you're looking), and out the far end. E / Space / A at an end climbs out; in the
-- middle of the duct it crawls you to the nearer end first. F / click works the flashlight (its
-- light rides at your eye, since the hand holding it is lying out of view).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Cutscene = require(script.Parent.Cutscene)
local Theme = require(script.Parent.UI.Theme)

local Crawl = {}

local player = Players.LocalPlayer

local SPEED = 4.6 -- studs/s crawling (server/Survivors CRAWL_SPEED)
local CLIMB = 4.5 -- studs/s down and up the shafts (scripted)
local FLOOR = 0.6 -- the school's floor: the camera blinks through the slab
local EASE_IN, EASE_OUT = 0.4, 0.3 -- seconds from your eye to the grate, and back out
local AT_END = 1.4 -- this close to an end, E climbs out
local LEAVE_KEYS = { Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.ButtonA }
local LIGHT_KEYS = { Enum.KeyCode.F, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2 }

local deps
local cur: any = nil -- the crawl in progress
local gui: ScreenGui? = nil
local hint: TextLabel? = nil
local blink: Frame? = nil
local lamp: Part? = nil
local controls: any = nil
local lookTouch: InputObject? = nil
local stick = Vector2.zero
local touchDelta = Vector2.zero

local function camera(): Camera
	return workspace.CurrentCamera
end

-- Input ------------------------------------------------------------------------------------------

-- Forward / back from the control module (keyboard, gamepad and touch alike), keys as a fallback.
local function moveInput(): number
	if controls == nil then
		controls = false
		local ok, module = pcall(function()
			local pm = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 5)
			return pm and (require(pm :: ModuleScript) :: any):GetControls()
		end)
		if ok and module then
			controls = module
		end
	end
	local z = 0
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			z = -v.Z
		end
	end
	if math.abs(z) < 0.2 and not UserInputService:GetFocusedTextBox() then
		if UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up) then
			z = 1
		elseif UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down) then
			z = -1
		end
	end
	return if z > 0.3 then 1 elseif z < -0.3 then -1 else 0
end

-- The path -------------------------------------------------------------------------------------------

local function pointAt(s: number): (Vector3, Vector3)
	local path, cum = cur.path, cur.cum
	for i = 2, #path do
		if s <= cum[i] or i == #path then
			local seg = cum[i] - cum[i - 1]
			local k = if seg > 0 then math.clamp((s - cum[i - 1]) / seg, 0, 1) else 0
			return path[i - 1]:Lerp(path[i], k), (path[i] - path[i - 1]).Unit
		end
	end
	return path[1], cur.axis
end

local function viewAt(s: number): CFrame
	local pos, _ = pointAt(s)
	pos += Vector3.new(0, math.sin(cur.bob * 9) * 0.05, 0)
	return CFrame.lookAt(pos, pos + cur.axis)
		* CFrame.Angles(0, cur.yaw, 0)
		* CFrame.Angles(cur.pitch, 0, 0)
		* CFrame.Angles(0, 0, math.sin(cur.bob * 4.5) * 0.025)
end

-- UI: a quiet line of controls, the blink through the floor slab --------------------------------

local function buildGui()
	if gui then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "Crawl"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 4
	g.Enabled = false
	local b = Instance.new("Frame")
	b.Name = "Blink"
	b.Size = UDim2.fromScale(1, 1)
	b.BackgroundColor3 = Color3.new(0, 0, 0)
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Parent = g
	local h = Instance.new("TextLabel")
	h.Name = "Hint"
	h.AnchorPoint = Vector2.new(0.5, 1)
	h.Position = UDim2.new(0.5, 0, 1, -58)
	h.Size = UDim2.fromOffset(560, 24)
	h.BackgroundTransparency = 1
	h.Font = Theme.Title
	h.TextSize = 18
	h.TextColor3 = Theme.Colors.Text
	h.TextTransparency = 1
	h.TextStrokeTransparency = 0.75
	h.Text = ""
	h.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")
	gui, hint, blink = g, h, b
end

local function buildLamp(): Part
	local p = Instance.new("Part")
	p.Name = "CrawlLamp"
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Face = Enum.NormalId.Front
	beam.Range = 28
	beam.Angle = 58
	beam.Brightness = 2.4
	beam.Color = Color3.fromRGB(255, 206, 150) -- (the flashlight's tungsten)
	beam.Shadows = true
	beam.Parent = p
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Range = 6
	glow.Brightness = 0.35
	glow.Color = Color3.fromRGB(255, 202, 146)
	glow.Shadows = false
	glow.Parent = p
	p.Parent = camera()
	return p
end

local function touchMode(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- Ending ------------------------------------------------------------------------------------------

local function finish()
	local c = cur
	if not c then
		return
	end
	cur = nil
	RunService:UnbindFromRenderStep("GigglesCrawl")
	ContextActionService:UnbindAction("GigglesCrawlLeave")
	ContextActionService:UnbindAction("GigglesCrawlLight")
	if lamp then
		lamp:Destroy()
		lamp = nil
	end
	if gui then
		gui.Enabled = false
	end
	lookTouch = nil
	if not Cutscene.active() then
		ProximityPromptService.Enabled = true
	end
	deps.Scares.setLocked(false)
	local alive = player:GetAttribute("Status") == "Alive"
	if alive and not Cutscene.active() then
		-- Face the way you climbed out (the default camera picks up the current look).
		local cam = camera()
		if c.exit and cam then
			local eye = c.exit.Position + Vector3.new(0, 1.5, 0)
			cam.CFrame = CFrame.lookAt(eye, eye + c.exit.LookVector - Vector3.new(0, 0.15, 0))
		end
		deps.Scares.restoreCamera()
	end
end

-- Asking the server to let us out at end `which`.
local function requestExit(which: number)
	if not cur or cur.phase ~= "crawl" then
		return
	end
	cur.phase = "ending"
	cur.waitSince = os.clock()
	cur.target = nil
	Net.Request:FireServer("CrawlMove", cur.s)
	cur.sent, cur.sentAt = cur.s, os.clock()
	Net.Request:FireServer("CrawlExit", which)
end

local function leavePressed()
	local c = cur
	if not c or c.phase ~= "crawl" then
		return
	end
	if c.s - c.lo <= AT_END then
		requestExit(1)
	elseif c.hi - c.s <= AT_END then
		requestExit(2)
	else
		-- Crawl to the nearer end first (moving yourself cancels it).
		c.target = if c.s - c.lo <= c.hi - c.s then c.lo else c.hi
	end
end

-- The frame --------------------------------------------------------------------------------------

local function ease(x: number): number
	return 0.5 - math.cos(math.pi * math.clamp(x, 0, 1)) / 2
end

local function approach(v: number, goal: number, dt: number, rate: number): number
	return v + (goal - v) * (1 - math.exp(-rate * dt))
end

-- The same for an angle, the short way round.
local function turn(yaw: number, goal: number, dt: number, rate: number): number
	local d = (goal - yaw + math.pi) % (2 * math.pi) - math.pi
	return yaw + d * (1 - math.exp(-rate * dt))
end

local function step(dt: number)
	local c = cur
	if not c then
		return
	end
	local status = player:GetAttribute("Status")
	local character = player.Character
	local crawlingAttr = player:GetAttribute("Crawling")
	if
		status ~= "Alive"
		or not character
		or character ~= c.character
		or (crawlingAttr == nil and c.phase ~= "out" and c.phase ~= "leave" and os.clock() - c.started > 2)
	then
		finish()
		return
	end
	if Cutscene.active() then
		return -- (the scene has the camera; we take it back after)
	end
	local cam = camera()
	if not cam then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = approach(cam.FieldOfView, 68, dt, 6)
	ProximityPromptService.Enabled = false
	if not deps.Controls.isCursorFree() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end

	-- Look around (free yaw: it's how you turn round in there).
	local delta = UserInputService:GetMouseDelta() * 0.004 + touchDelta * 0.006
	touchDelta = Vector2.zero
	if stick.Magnitude > 0.15 then
		delta += Vector2.new(stick.X * 2.4, -stick.Y * 1.6) * dt
	end
	local free = c.phase == "crawl" or c.phase == "ending"
	if free then
		c.yaw = (c.yaw - delta.X + math.pi) % (2 * math.pi) - math.pi
		c.pitch = math.clamp(c.pitch - delta.Y, -0.65, 0.5)
	end

	local moved = 0
	local t = os.clock()
	if c.phase == "approach" or c.phase == "leave" then
		local k = ease((t - c.phaseAt) / (if c.phase == "approach" then EASE_IN else EASE_OUT))
		if c.phase == "approach" then
			cam.CFrame = c.from:Lerp(viewAt(c.s), k)
			if k >= 1 then
				c.phase = "in"
			end
		else
			cam.CFrame = c.from:Lerp(c.to, k)
			if k >= 1 then
				finish()
			end
		end
		return
	elseif c.phase == "in" or c.phase == "out" then
		local goal = if c.phase == "in" then c.inGoal else c.outGoal
		local dir = math.sign(goal - c.s)
		local before = c.s
		c.s = if dir > 0 then math.min(goal, c.s + CLIMB * dt) else math.max(goal, c.s - CLIMB * dt)
		moved = math.abs(c.s - before)
		-- Face the way you're going; look down a shaft going down, up one going up.
		local _, seg = pointAt(c.s + dir * 0.01)
		local vy = seg.Y * dir
		local travelYaw = if c.travel > 0 then 0 else math.pi
		c.yaw = turn(c.yaw, travelYaw, dt, 8)
		local level = c.phase == "in" and math.abs(goal - c.s) < 1.2 -- (about to crawl: look ahead)
		c.pitch = approach(c.pitch, if level then 0 elseif vy < -0.5 then -0.55 elseif vy > 0.5 then 0.3 else 0, dt, 6)
		if c.s == goal then
			if c.phase == "in" then
				c.phase = "crawl"
			else
				c.phase = "leave"
				c.phaseAt = t
				c.from = viewAt(c.s)
				local eye = c.exit.Position + Vector3.new(0, 1.5, 0)
				c.to = CFrame.lookAt(eye, eye + c.exit.LookVector - Vector3.new(0, 0.15, 0))
			end
		end
	elseif c.phase == "crawl" then
		local z = moveInput()
		local before = c.s
		if z ~= 0 then
			c.target = nil
		end
		if c.target then
			local dir = math.sign(c.target - c.s)
			c.s = if dir > 0 then math.min(c.target, c.s + SPEED * dt) else math.max(c.target, c.s - SPEED * dt)
			c.yaw = turn(c.yaw, if dir > 0 then 0 else math.pi, dt, 5)
			if c.s == c.target then
				requestExit(if c.target == c.lo then 1 else 2)
			end
		elseif z ~= 0 then
			local fwd = math.cos(c.yaw)
			local sign = if fwd >= 0 then 1 else -1
			local rate = SPEED * (if z < 0 then 0.6 else 1) * (if math.abs(fwd) < 0.35 then 0.5 else 1)
			c.s = math.clamp(c.s + z * sign * rate * dt, c.lo, c.hi)
		end
		moved = math.abs(c.s - before)
	elseif c.phase == "ending" and t - c.waitSince > 2.5 then
		c.phase = "crawl" -- (no answer: carry on)
	end

	-- Shuffling on sheet metal: only you hear it (the server keeps the crawl itself silent).
	if moved > 0 then
		c.bob += dt
		c.shuffle += moved
		if c.shuffle > 2.1 then
			c.shuffle = 0
			deps.Audio.play("PropBump", {
				Volume = 0.1 + math.random() * 0.05,
				PlaybackSpeed = 1.45 + math.random() * 0.35,
			})
		end
	end
	cam.CFrame = viewAt(c.s)

	-- Keep the server up to date (it lays the body where you are).
	if (c.phase == "crawl" or c.phase == "ending") and math.abs(c.s - c.sent) > 0.05 and t - c.sentAt > 0.1 then
		c.sent, c.sentAt = c.s, t
		Net.Request:FireServer("CrawlMove", c.s)
	end

	-- Through the floor slab: a blink of black instead of the inside of it.
	local y = cam.CFrame.Position.Y
	local outside = math.max(0, (FLOOR - 1.4) - y, y - (FLOOR + 0.9))
	if blink then
		blink.BackgroundTransparency = math.clamp(outside / 0.6, 0, 1)
	end

	-- The flashlight, at your eye.
	if lamp then
		local on = deps.Avatar.isLightOn() and (player:GetAttribute("Battery") or 0) > 0
		lamp.CFrame = cam.CFrame * CFrame.new(0.35, -0.3, -0.3)
		for _, l in lamp:GetChildren() do
			if l:IsA("Light") then
				l.Enabled = on
			end
		end
	end

	-- The controls for a few seconds, then just "climb out" by an end.
	if hint then
		local atEnd = c.phase == "crawl" and (c.s - c.lo <= AT_END or c.hi - c.s <= AT_END)
		local text = ""
		if t - c.started < 6 and c.phase ~= "out" then
			text = if touchMode()
				then "Stick to crawl  ·  LEAVE to climb out  ·  LIGHT for the flashlight"
				else "W / S  crawl  ·  E  climb out  ·  F  flashlight"
		elseif atEnd then
			text = if touchMode() then "LEAVE  climb out" else "E  climb out"
		end
		if text ~= "" then
			hint.Text = text
		end
		hint.TextTransparency = approach(hint.TextTransparency, if text ~= "" then 0.25 else 1, dt, 6)
		hint.TextStrokeTransparency = 0.5 + hint.TextTransparency * 0.5
	end
end

-- Starting ----------------------------------------------------------------------------------------

local function start(info: any)
	if typeof(info) ~= "table" or typeof(info.Path) ~= "table" or #info.Path < 3 then
		return
	end
	finish()
	local cam = camera()
	local character = player.Character
	if not cam or not character then
		return
	end
	local path = info.Path
	local cum = { 0 }
	for i = 2, #path do
		cum[i] = cum[i - 1] + (path[i] - path[i - 1]).Magnitude
	end
	local lo, hi = info.Hold[1], info.Hold[2]
	-- The crawl stretch's direction: along the duct from end 1 to end 2 (flat).
	local a, b = path[1], path[#path]
	local i1, i2 = 2, #path - 1
	for i = 1, #path do
		if math.abs(cum[i] - lo) < 0.01 then
			i1 = i
		end
		if math.abs(cum[i] - hi) < 0.01 then
			i2 = i
		end
	end
	local flat = (path[i2] - path[i1]) * Vector3.new(1, 0, 1)
	if flat.Magnitude < 0.01 then
		flat = (b - a) * Vector3.new(1, 0, 1)
	end
	local from = if info.From == 2 then 2 else 1
	-- (The body's already in the duct, and the camera may have followed it: start from where
	-- you stood, at that end, looking at the grate.)
	local stood = info.Exits and info.Exits[from]
	local view = cam.CFrame
	if typeof(stood) == "CFrame" then
		local eye = stood.Position + Vector3.new(0, 1.5, 0)
		view = CFrame.lookAt(eye, eye - stood.LookVector - Vector3.new(0, 0.6, 0))
	end
	cur = {
		name = info.Name,
		character = character,
		path = path,
		cum = cum,
		lo = lo,
		hi = hi,
		axis = flat.Unit,
		exits = info.Exits,
		s = if from == 1 then 0 else cum[#cum],
		inGoal = if from == 1 then lo else hi,
		travel = if from == 1 then 1 else -1,
		yaw = if from == 1 then 0 else math.pi,
		pitch = -0.4,
		phase = "approach",
		phaseAt = os.clock(),
		from = view,
		started = os.clock(),
		sent = if from == 1 then lo else hi,
		sentAt = 0,
		bob = 0,
		shuffle = 0,
	}
	buildGui()
	if gui then
		gui.Enabled = true
	end
	if hint then
		hint.TextTransparency = 1
	end
	if blink then
		blink.BackgroundTransparency = 1
	end
	lamp = buildLamp()
	deps.Scares.setLocked(true)
	deps.Controls.setCrouch(false)
	ProximityPromptService.Enabled = false
	cam.CameraType = Enum.CameraType.Scriptable
	ContextActionService:BindActionAtPriority("GigglesCrawlLeave", function(_, state)
		if state == Enum.UserInputState.Begin then
			leavePressed()
		end
		return Enum.ContextActionResult.Sink
	end, true, 3000, table.unpack(LEAVE_KEYS))
	ContextActionService:SetTitle("GigglesCrawlLeave", "Leave")
	ContextActionService:SetPosition("GigglesCrawlLeave", UDim2.new(1, -130, 1, -110))
	ContextActionService:BindActionAtPriority("GigglesCrawlLight", function(_, state)
		if state == Enum.UserInputState.Begin and cur and not Cutscene.active() then
			deps.Controls.toggleFlashlight()
		end
		return Enum.ContextActionResult.Sink
	end, true, 3000, table.unpack(LIGHT_KEYS))
	ContextActionService:SetTitle("GigglesCrawlLight", "Light")
	ContextActionService:SetPosition("GigglesCrawlLight", UDim2.new(1, -250, 1, -110))
	RunService:BindToRenderStep("GigglesCrawl", Enum.RenderPriority.Camera.Value + 5, step)
end

-- The server let us out at end `which` (we're standing at `exit` already): climb the rest of the
-- way, unless we were pulled out (`quiet`: round over, died), which cuts straight back.
local function ended(which: number, exit: CFrame?, quiet: boolean?)
	local c = cur
	if not c then
		return
	end
	c.exit = if typeof(exit) == "CFrame" then exit else nil
	if quiet or not c.exit then
		finish()
		return
	end
	c.phase = "out"
	c.target = nil
	c.travel = if which == 2 then 1 else -1
	c.outGoal = if which == 2 then c.cum[#c.cum] else 0
end

function Crawl.active(): boolean
	return cur ~= nil
end

function Crawl.init(dependencies)
	deps = dependencies
	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
		if kind == "Crawl" then
			start(a)
		elseif kind == "CrawlEnd" then
			ended(a, b, c)
		elseif kind == "CrawlSync" and cur and typeof(a) == "number" then
			cur.s = math.clamp(a, cur.lo, cur.hi)
			cur.sent = cur.s
			cur.target = nil
			if cur.phase == "ending" then
				cur.phase = "crawl"
			end
		end
	end)
	-- Looking around on a gamepad (right stick) or a touch screen (a drag on the right half).
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			stick = Vector2.new(input.Position.X, input.Position.Y)
		elseif input == lookTouch and cur then
			touchDelta += Vector2.new(input.Delta.X, input.Delta.Y)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local cam = camera()
		if
			cur
			and not processed
			and input.UserInputType == Enum.UserInputType.Touch
			and cam
			and input.Position.X > cam.ViewportSize.X / 2
		then
			lookTouch = input
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == lookTouch then
			lookTouch = nil
		end
	end)
	player.CharacterAdded:Connect(function()
		finish()
	end)
end

return Crawl
