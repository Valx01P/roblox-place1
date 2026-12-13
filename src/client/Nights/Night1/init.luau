-- ModuleScript → Client.Nights.Night1
-- Night 1, Willow Creek Elementary, client side (contract: docs/NIGHTS.md):
--   • notes: a sheet of paper on screen (event "N1Note"); it doesn't block you and goes
--     away on its own, the moment you move off (a step), when you click it, or (read sitting in
--     the car, like the glovebox's) the moment you get out
--   • the kids of class 2B (Kids.luau)
--   • the family car: the driver's throttle, its engine and wheels (Car.luau)
--   • the playground: all three swings rock by themselves from the start of the night, out of
--     step and creaking (attribute Rocking), until someone comes close: then they stop dead
--     (Halted) and the kids come; the merry-go-round turns when they come out
--   • the creek: running water you hear from wherever the stream is closest
--   • voices from nowhere (event "N1Whisper"): a child counting, asking who's up there
--   • (retired) glimpses of the monster far off between the trees: the user found them
--     immersion-breaking, so they're off (GLIMPSES)
-- Everything here only runs while a Night 1 round is on.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night1)
local Car = require(script.Car)
local Radio = require(script.Radio)
local Kids = require(script.Kids)

local Night = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local Layout = Shared.Layout
local ctx: any
local Audio: any

local function active(): boolean
	local phase = gs:GetAttribute("Phase")
	return gs:GetAttribute("Mode") == "Night1" and (phase == "Intro" or phase == "Playing")
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function inWoods(p: Vector3): boolean
	return math.abs(p.X) < 800 and math.abs(p.Z) < 800 and p.Y < 400
end

-- Notes ---------------------------------------------------------------------------------------

local STYLES = {
	default = { bg = Color3.fromRGB(222, 212, 184), ink = Color3.fromRGB(40, 34, 60), font = Enum.Font.IndieFlower },
	notice = {
		bg = Color3.fromRGB(232, 228, 214),
		ink = Color3.fromRGB(26, 26, 26),
		font = Enum.Font.SpecialElite,
	},
	memo = { bg = Color3.fromRGB(236, 232, 216), ink = Color3.fromRGB(30, 30, 40), font = Enum.Font.SpecialElite },
	news = { bg = Color3.fromRGB(206, 200, 180), ink = Color3.fromRGB(24, 22, 20), font = Enum.Font.Garamond },
	crayon = {
		bg = Color3.fromRGB(240, 236, 226),
		ink = Color3.fromRGB(170, 30, 30),
		font = Enum.Font.PermanentMarker,
	},
	plaque = { bg = Color3.fromRGB(92, 74, 44), ink = Color3.fromRGB(226, 200, 140), font = Enum.Font.Bodoni },
}

local noteGui: ScreenGui? = nil
local paper: Frame
local noteTitle: TextLabel
local noteBody: TextLabel
local noteToken = 0

local function buildNote()
	local g = Instance.new("ScreenGui")
	g.Name = "N1Note"
	g.ResetOnSpawn = false
	g.DisplayOrder = 12
	g.IgnoreGuiInset = true
	g.Enabled = false
	paper = Instance.new("Frame")
	paper.AnchorPoint = Vector2.new(1, 0.5)
	paper.Position = UDim2.new(1, -24, 0.5, 0)
	paper.Size = UDim2.fromScale(0.3, 0.62)
	paper.BorderSizePixel = 0
	paper.Rotation = 1.5
	paper.Parent = g
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.75
	ratio.Parent = paper
	local size = Instance.new("UISizeConstraint")
	size.MinSize = Vector2.new(240, 320)
	size.MaxSize = Vector2.new(460, 620)
	size.Parent = paper
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 3)
	corner.Parent = paper
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(60, 50, 40)
	stroke.Transparency = 0.6
	stroke.Thickness = 2
	stroke.Parent = paper
	-- Grime on the page.
	local grime = Instance.new("UIGradient")
	grime.Rotation = 70
	grime.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(235, 228, 210)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 150, 120)),
	})
	grime.Parent = paper
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.PaddingTop = UDim.new(0.06, 0)
	pad.PaddingBottom = UDim.new(0.06, 0)
	pad.Parent = paper
	noteTitle = Instance.new("TextLabel")
	noteTitle.BackgroundTransparency = 1
	noteTitle.Size = UDim2.fromScale(1, 0.12)
	noteTitle.TextScaled = true
	noteTitle.TextWrapped = true
	noteTitle.TextXAlignment = Enum.TextXAlignment.Left
	noteTitle.Parent = paper
	local tsize = Instance.new("UITextSizeConstraint")
	tsize.MaxTextSize = 28
	tsize.Parent = noteTitle
	noteBody = Instance.new("TextLabel")
	noteBody.BackgroundTransparency = 1
	noteBody.Position = UDim2.fromScale(0, 0.15)
	noteBody.Size = UDim2.fromScale(1, 0.78)
	noteBody.TextScaled = true
	noteBody.TextWrapped = true
	noteBody.TextXAlignment = Enum.TextXAlignment.Left
	noteBody.TextYAlignment = Enum.TextYAlignment.Top
	noteBody.Parent = paper
	local bsize = Instance.new("UITextSizeConstraint")
	bsize.MaxTextSize = 21
	bsize.Parent = noteBody
	local hint = Instance.new("TextLabel")
	hint.BackgroundTransparency = 1
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, 0, 1, 14)
	hint.Size = UDim2.new(1, 0, 0, 14)
	hint.Font = Enum.Font.Gotham
	hint.TextSize = 12
	hint.TextColor3 = Color3.fromRGB(90, 80, 70)
	hint.TextTransparency = 0.3
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.Text = "click to put it down"
	hint.Parent = paper
	local close = Instance.new("TextButton")
	close.BackgroundTransparency = 1
	close.Size = UDim2.fromScale(1, 1)
	close.Text = ""
	close.ZIndex = 5
	close.Parent = paper
	close.Activated:Connect(function()
		noteToken += 1
		g.Enabled = false
	end)
	g.Parent = player:WaitForChild("PlayerGui")
	noteGui = g
end

local function showNote(title: string, body: string, kind: string?)
	if not noteGui then
		buildNote()
	end
	local style = STYLES[kind or "default"] or STYLES.default
	paper.BackgroundColor3 = style.bg
	noteTitle.Font = if kind == "news" or kind == "plaque" then style.font else Enum.Font.SpecialElite
	noteTitle.TextColor3 = style.ink
	noteTitle.Text = title
	noteBody.Font = style.font
	noteBody.TextColor3 = style.ink
	noteBody.Text = body
	noteBody.TextXAlignment = if kind == "plaque" then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	paper.Rotation = (math.random() - 0.5) * 4
	local g = noteGui :: ScreenGui
	g.Enabled = true
	paper.Position = UDim2.new(1, -24, 0.56, 0)
	TweenService:Create(paper, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Position = UDim2.new(1, -24, 0.5, 0) })
		:Play()
	noteToken += 1
	local my = noteToken
	local char = player.Character
	-- Read sitting down (the glovebox): it stays in the car, so getting out puts it away at once.
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local seated = hum ~= nil and hum.SeatPart ~= nil
	local readTime = math.clamp(6 + #body / 28, 8, 22)
	task.spawn(function()
		local t0 = os.clock()
		-- (Where you stood reading it, once a stride you were already in has carried you to a
		-- stop: a step off from there and it's put away.)
		task.wait(0.35)
		local r0 = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local from = if r0 then r0.Position else nil
		while my == noteToken and g.Enabled do
			task.wait(0.05)
			local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local walked = not seated and from and r and ((r.Position - from) * Vector3.new(1, 0, 1)).Magnitude > 1.5
			local stoodUp = seated and (not hum or hum.SeatPart == nil)
			if walked or stoodUp or os.clock() - t0 > readTime then
				break
			end
		end
		if my == noteToken then
			g.Enabled = false
		end
	end)
end

-- Playground -----------------------------------------------------------------------------------

type Swing = { model: Model, home: CFrame, hinge: CFrame, rel: CFrame, amp: number, last: number }
local swings: { [Model]: Swing } = {}
type Spin = { model: Model, home: CFrame, center: CFrame, rel: CFrame, angle: number, speed: number, lastTick: number }
local spins: { [Model]: Spin } = {}

local function bindSwing(model: Instance)
	if not model:IsA("Model") or swings[model] then
		return
	end
	local seat = model.PrimaryPart
	if not seat then
		return
	end
	local top = -math.huge
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Size.Y > 4 then
			top = math.max(top, p.Position.Y + p.Size.Y / 2)
		end
	end
	if top == -math.huge then
		return
	end
	local home = model:GetPivot()
	local hinge = CFrame.new(seat.Position.X, top, seat.Position.Z) * (seat.CFrame - seat.CFrame.Position)
	swings[model] = { model = model, home = home, hinge = hinge, rel = hinge:ToObjectSpace(home), amp = 0, last = 0 }
end

local function bindSpin(model: Instance)
	if not model:IsA("Model") or spins[model] or not model.PrimaryPart then
		return
	end
	local home = model:GetPivot()
	local center = CFrame.new((model.PrimaryPart :: BasePart).Position)
	spins[model] = {
		model = model,
		home = home,
		center = center,
		rel = center:ToObjectSpace(home),
		angle = 0,
		speed = 0,
		lastTick = 0,
	}
end

local function stepPlayground(dt: number, t: number)
	for model, s in swings do
		if not model.Parent then
			swings[model] = nil
			continue
		end
		-- Each swing's own arc and timing (Map/Landmarks: Amp, Phase), so the three never move as
		-- one. Rocking: they build up slowly; Halted (someone came close): they stop dead, in a
		-- fraction of a second, without a sound.
		local amp, phase = model:GetAttribute("Amp"), model:GetAttribute("Phase")
		local full = if typeof(amp) == "number" then amp else 0.55
		local offset = if typeof(phase) == "number" then phase else 0
		local halted = model:GetAttribute("Halted") == true
		local goal = if model:GetAttribute("Rocking") and active() then full else 0
		s.amp += (goal - s.amp) * math.min(1, dt * (if halted then 9 else 0.35))
		if s.amp < 0.002 then
			if s.amp ~= 0 then
				s.amp = 0
				model:PivotTo(s.home)
			end
			continue
		end
		local a = math.sin(t * 2.4 + offset) * s.amp
		model:PivotTo(s.hinge * CFrame.Angles(a, 0, 0) * s.rel)
		-- A creak at each end of the swing (the two that swing widest).
		local dir = math.cos(t * 2.4 + offset)
		if (dir > 0) ~= (s.last > 0) and s.amp > 0.3 and not halted and Audio then
			local seat = model.PrimaryPart
			if seat and (seat.Position - camPos()).Magnitude < 90 then
				Audio.playAt("N1SwingCreak", seat, {
					Volume = 0.35 * math.min(1, s.amp / 0.55),
					PlaybackSpeed = 0.9 + math.random() * 0.15,
					RollOffMaxDistance = 90,
				})
			end
		end
		s.last = dir
	end
	for model, s in spins do
		if not model.Parent then
			spins[model] = nil
			continue
		end
		local goal = if model:GetAttribute("Spinning") and active() then 0.9 else 0
		s.speed += (goal - s.speed) * math.min(1, dt * 0.25)
		if s.speed < 0.005 and goal == 0 then
			if s.angle ~= 0 then
				s.angle, s.speed = 0, 0
				model:PivotTo(s.home)
			end
			continue
		end
		s.angle += s.speed * dt
		model:PivotTo(s.center * CFrame.Angles(0, s.angle, 0) * s.rel)
		if Audio and t - s.lastTick > 2.2 and s.speed > 0.3 then
			s.lastTick = t
			local p = model.PrimaryPart
			if p and (p.Position - camPos()).Magnitude < 80 then
				Audio.playAt("N1SwingCreak", p, { Volume = 0.25, PlaybackSpeed = 0.6, RollOffMaxDistance = 80 })
			end
		end
	end
end

-- The creek -----------------------------------------------------------------------------------

local creekPart: BasePart? = nil
local creekSound: Sound? = nil

local function closestOnCreek(p: Vector3): (Vector3, number)
	local best, bestD = Layout.Creek[1], math.huge
	local flat = Vector3.new(p.X, 0, p.Z)
	for i = 1, #Layout.Creek - 1 do
		local a, b = Layout.Creek[i], Layout.Creek[i + 1]
		local ab = b - a
		local k = math.clamp((flat - a):Dot(ab) / ab:Dot(ab), 0, 1)
		local q = a + ab * k
		local d = (flat - q).Magnitude
		if d < bestD then
			best, bestD = q, d
		end
	end
	return best, bestD
end

local function stepCreek()
	local p = camPos()
	local on = active() and inWoods(p)
	if not on then
		if creekSound then
			creekSound.Volume = 0
		end
		return
	end
	if not creekPart then
		local part = Instance.new("Part")
		part.Name = "N1CreekVoice"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Transparency = 1
		part.Size = Vector3.new(1, 1, 1)
		part.Parent = workspace
		creekPart = part
		creekSound = Audio
			and Audio.loopAt("N1Creek", part, { Volume = 0, RollOffMinDistance = 12, RollOffMaxDistance = 110 })
	end
	local q, d = closestOnCreek(p)
	local voice = creekPart :: BasePart
	voice.Position = Vector3.new(q.X, 1, q.Z)
	if creekSound then
		creekSound.Volume = if d < 130 then 0.5 else 0
	end
end

-- Voices from nowhere -------------------------------------------------------------------------

local function whisper(text: string, where: Vector3, volume: number?)
	if not active() or typeof(where) ~= "Vector3" or (where - camPos()).Magnitude > 140 then
		return
	end
	local part = Instance.new("Part")
	part.Name = "N1Voice"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(0.5, 0.5, 0.5)
	part.Position = where
	part.Parent = workspace
	if ctx and ctx.Audio then
		local voice = table.clone(ctx.Audio.GHOST_CHILD)
		voice.Volume = volume or 0.8
		ctx.Audio.speak(text, part, voice)
	end
	if ctx and ctx.HUD and ctx.HUD.subtitle then
		ctx.HUD.subtitle("(a child's voice) " .. text)
	end
	task.delay(10, function()
		part:Destroy()
	end)
end

-- Glimpses ---------------------------------------------------------------------------------------

local GLIMPSES = false -- retired (immersion); flip to bring the far-off figure back
local glimpse: Model? = nil
local glimpseUntil = 0
local glimpseLooked = 0
local nextGlimpse = 0
local glimpses = 0

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function monsterModel(): Model?
	for _, c in workspace:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("IsMonster") then
			return c
		end
	end
	return nil
end

local function endGlimpse()
	if glimpse then
		glimpse:Destroy()
		glimpse = nil
	end
end

local function tryGlimpse(cam: Camera)
	local src = monsterModel()
	if not src then
		return
	end
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.2 then
		return
	end
	look = look.Unit
	local filter: { Instance } = { src }
	if player.Character then
		table.insert(filter, player.Character)
	end
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(filter, minions)
	end
	rayParams.FilterDescendantsInstances = filter
	local eye = cam.CFrame.Position
	for _ = 1, 8 do
		local side = if math.random() < 0.5 then -1 else 1
		local yaw = math.rad(18 + math.random() * 22) * side
		local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(look)
		local dist = 48 + math.random() * 22
		local probe = eye + dir * dist
		local down = workspace:Raycast(probe + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), rayParams)
		if not down or down.Instance ~= workspace.Terrain then
			continue
		end
		local ground = down.Position
		-- Must be visible from here (not straight behind a trunk), and out in the woods.
		local headAt = ground + Vector3.new(0, 8, 0)
		local block = workspace:Raycast(eye, headAt - eye, rayParams)
		if block and (block.Position - headAt).Magnitude > 3 then
			continue
		end
		if math.abs(ground.X) < 175 and ground.Z > -145 and ground.Z < 125 then
			continue -- not in the schoolyard
		end
		local ok, copy = pcall(function()
			src.Archivable = true
			return src:Clone()
		end)
		if not ok or not copy then
			return
		end
		for _, d in copy:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			elseif
				d:IsA("Script")
				or d:IsA("LocalScript")
				or d:IsA("Sound")
				or d:IsA("BillboardGui")
				or d:IsA("Light")
				or d:IsA("ProximityPrompt")
			then
				d:Destroy()
			elseif d:IsA("Humanoid") then
				d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			end
		end
		copy.Name = "N1Glimpse"
		copy:SetAttribute("IsMonster", nil)
		copy:SetAttribute("Floating", true)
		local bbCf, bbSize = copy:GetBoundingBox()
		local pivot = copy:GetPivot()
		local feet = pivot.Position.Y - (bbCf.Position.Y - bbSize.Y / 2)
		local stand = Vector3.new(ground.X, ground.Y + feet, ground.Z)
		copy:PivotTo(CFrame.lookAt(stand, Vector3.new(eye.X, stand.Y, eye.Z)))
		copy.Parent = workspace
		glimpse = copy
		glimpseUntil = os.clock() + 6 + math.random() * 3
		glimpseLooked = 0
		glimpses += 1
		if Audio and math.random() < 0.35 then
			Audio.playAt("MonsterBreath", ground + Vector3.new(0, 8, 0), {
				Volume = 0.25,
				PlaybackSpeed = 0.5,
				RollOffMaxDistance = 120,
			})
		end
		return
	end
end

local function stepGlimpse(dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local ok = active()
		and gs:GetAttribute("Stage") == "Woods"
		and player:GetAttribute("Status") == "Alive"
		and not (ctx and ctx.Scares and ctx.Scares.isCameraLocked())
		and inWoods(cam.CFrame.Position)
	if glimpse then
		local head = glimpse:FindFirstChild("Head") :: BasePart?
		local at = if head then head.Position else glimpse:GetPivot().Position
		local to = at - cam.CFrame.Position
		local looking = to.Unit:Dot(cam.CFrame.LookVector) > math.cos(math.rad(7))
		if looking then
			glimpseLooked += dt
		end
		if not ok or glimpseLooked > 0.3 or to.Magnitude < 32 or os.clock() > glimpseUntil then
			endGlimpse()
			nextGlimpse = os.clock() + 70 + math.random() * 60
		end
		return
	end
	if ok and glimpses < 3 and os.clock() > nextGlimpse then
		nextGlimpse = os.clock() + 8 -- retry soon if no spot works from here
		tryGlimpse(cam)
	end
end

-- Init -------------------------------------------------------------------------------------------

-- The first task teaches you to read the objective panel: until the car's been looked over
-- (server Prologue's Car/Inspect), nobody gets more than gs "TetherRadius" studs from the car
-- (gs "Tether"). Held gently at the edge, with a nudge toward the panel; the server pulls back
-- anyone who slips past anyway.
local lastTetherNote = 0
local function stepTether()
	local center = gs:GetAttribute("Tether")
	local radius = gs:GetAttribute("TetherRadius")
	if typeof(center) ~= "Vector3" or typeof(radius) ~= "number" or player:GetAttribute("Status") ~= "Alive" then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.SeatPart or root.Anchored then
		return
	end
	local off = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z)
	local d = off.Magnitude
	if d <= radius then
		return
	end
	local out = off / d
	root.CFrame -= out * (d - radius)
	local v = root.AssemblyLinearVelocity
	local outward = v:Dot(out)
	if outward > 0 then
		root.AssemblyLinearVelocity = v - out * outward
	end
	if os.clock() - lastTetherNote > 6 then
		lastTetherNote = os.clock()
		ctx.HUD.notify("Not yet. Do what it says at the top left first.", Color3.fromRGB(255, 214, 150))
		ctx.HUD.pulseObjective()
	end
end

function Night.init(c)
	ctx = c
	Audio = c.Audio
	Kids.init(Audio)
	Car.init(Audio)
	Radio.init(ctx)

	Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any, d: any)
		if kind == "N1Note" then
			showNote(tostring(a), tostring(b), if typeof(d) == "string" then d else nil)
		elseif kind == "N1Whisper" then
			whisper(tostring(a), b, if typeof(d) == "number" then d else nil)
		end
	end)

	for _, m in CollectionService:GetTagged("N1Swing") do
		bindSwing(m)
	end
	CollectionService:GetInstanceAddedSignal("N1Swing"):Connect(bindSwing)
	for _, m in CollectionService:GetTagged("N1Spin") do
		bindSpin(m)
	end
	CollectionService:GetInstanceAddedSignal("N1Spin"):Connect(bindSpin)

	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		if next(swings) or next(spins) then
			local ok, err = pcall(stepPlayground, dt, t)
			if not ok then
				warn("[Night1] playground:", err)
				table.clear(swings)
				table.clear(spins)
			end
		end
		-- (Glimpses are off: the teacher appearing where he isn't broke the immersion.)
		if GLIMPSES then
			local ok, err = pcall(stepGlimpse, dt)
			if not ok then
				warn("[Night1] glimpse:", err)
				endGlimpse()
			end
		end
		if active() then
			pcall(stepTether)
		end
		acc += dt
		if acc > 0.25 then
			acc = 0
			pcall(stepCreek)
		end
	end)
	gs:GetAttributeChangedSignal("Phase"):Connect(function()
		if gs:GetAttribute("Phase") == "Intro" then
			-- A new round: the first glimpse comes a while in.
			glimpses = 0
			nextGlimpse = os.clock() + 80 + math.random() * 40
		end
		if not active() then
			endGlimpse()
			noteToken += 1
			if noteGui then
				noteGui.Enabled = false
			end
		end
	end)
end

return Night
