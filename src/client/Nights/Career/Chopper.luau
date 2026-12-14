-- ModuleScript → Client.Nights.Career.Chopper
-- The station's helicopter, stolen and flown, client side (server Career/Chopper builds it, flies
-- it and says what it meets; Shared.Nights.Career's HELI_STEAL, every number in Shared.Chopper).
-- 2026-12-14, the owner: "so you can rob the helicopter and fly it around".
--   • Every one that can be flown (tag CareerChopper): its rotors turn (the body's RotorSpin and
--     TailSpin joints), up over SpinUp seconds and down over SpinDown as its model's Rotor
--     attribute says, the blur of them fading in; its engine (the body's two loops: the same
--     stand-ins the police helicopter has) rises and falls with them, for everyone in earshot;
--     its lights come on, the strobe and the beacon blinking.
--   • In one: the pilot's keys → Net.Request:FireServer("Drive", { career = "Chopper", f, t, u }):
--     W / S or the stick nose first / tail first, A / D or the stick turn, SPACE (RT) up, C or
--     CTRL (LT) down; E (X) gets anyone out, and SPACE too from any seat but the pilot's. No
--     jumping, no other prompt. The view pulls back behind it (Zoom studs; the wheel takes it
--     from ZoomMin to ZoomMax) and turns with it. A panel bottom right, as a car's: speed, how
--     high, what's left of it, the keys.
--   • The key where it lies (tag CareerChopperKey): its "Take" is out of reach on this screen with
--     a building between it and your head (Shared.walled, the loot's rule; the server refuses
--     the same).
-- With HELI_STEAL off nothing carries either tag, and this file does nothing.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)

local Chopper = {}

local H = Shared.Chopper
local TAG = H.Tag
local KEY_TAG = "CareerChopperKey"
local KEY_REACH = 5 -- (the server's: the key's "Take")
local ROTOR = 34 -- rad/s at full speed (the police helicopter's: the disc is the blur of them)
local TAIL = 70
local SEND_EVERY = 0.3 -- the pilot's keepalive (the server lets go after 2 s of silence)
local PRIORITY = 3600 -- above the hotbar (as a car's keys)
local ZOOM_AFTER = 0.35 -- seconds in the seat before the view pulls back (client/Avatar sets a seat's own range first)

local player = Players.LocalPlayer
local deps: any = {}

type View = {
	model: Model,
	root: BasePart?,
	rotor: Motor6D?,
	tail: Motor6D?,
	rotor0: CFrame,
	tail0: CFrame,
	discs: { BasePart },
	loops: { Sound },
	lamps: { BasePart },
	strobe: BasePart?,
	beacon: BasePart?,
	speed: number, -- 0 still .. 1 lifting
	turn: number, -- the rotor's angle, in seconds at full speed
}
local views: { [Model]: View } = {}

local function approach(x: number, target: number, step: number): number
	return if math.abs(target - x) <= step then target else x + math.sign(target - x) * step
end

-- Every one in sight ---------------------------------------------------------------------------------

local function track(m: Instance)
	if not m:IsA("Model") or views[m] then
		return
	end
	views[m] = {
		model = m,
		root = nil,
		rotor = nil,
		tail = nil,
		rotor0 = CFrame.identity,
		tail0 = CFrame.identity,
		discs = {},
		loops = {},
		lamps = {},
		strobe = nil,
		beacon = nil,
		speed = 0,
		turn = 0,
	}
end

local function lamp(p: BasePart?, on: boolean)
	if not p then
		return
	end
	p.Transparency = 0
	p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic -- (unlit: a dull lens)
	local l = p:FindFirstChildOfClass("PointLight")
	if l then
		l.Enabled = on
	end
end

-- Shut down, on this screen: its engine quiet, its lights out, the blur gone.
local function still(v: View)
	for _, s in v.loops do
		if s.Parent then
			s:Stop()
		end
	end
	for _, d in v.discs do
		if d.Parent then
			d.Transparency = 1
		end
	end
	for _, p in v.lamps do
		lamp(p, false)
	end
	lamp(v.strobe, false)
	lamp(v.beacon, false)
end

local function untrack(m: Instance)
	local v = m:IsA("Model") and views[m]
	if v then
		views[m] = nil
		still(v)
	end
end

-- (Its parts come a beat after it: looked for till they're all here.)
local function resolve(v: View): boolean
	if v.root and v.rotor and v.tail then
		return true
	end
	local m = v.model
	local root = m:FindFirstChild("Body")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local rotor, tail = root:FindFirstChild("RotorSpin"), root:FindFirstChild("TailSpin")
	if not rotor or not rotor:IsA("Motor6D") or not tail or not tail:IsA("Motor6D") then
		return false
	end
	v.root, v.rotor, v.tail = root, rotor, tail
	v.rotor0, v.tail0 = rotor.C0, tail.C0
	table.clear(v.discs)
	table.clear(v.loops)
	table.clear(v.lamps)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Disc" then
			table.insert(v.discs, d)
		elseif d:IsA("BasePart") and (d.Name == "NavPort" or d.Name == "NavStarboard") then
			table.insert(v.lamps, d)
		elseif d:IsA("BasePart") and d.Name == "Strobe" then
			v.strobe = d
		elseif d:IsA("BasePart") and d.Name == "Beacon" then
			v.beacon = d
		elseif d:IsA("Sound") and d.Parent == root then
			table.insert(v.loops, d)
		end
	end
	return true
end

local function animate(dt: number)
	local now = os.clock()
	for m, v in views do
		if not m.Parent then
			views[m] = nil
			continue
		end
		if not resolve(v) then
			continue
		end
		local target = if m:GetAttribute("Rotor") == true then 1 else 0
		local was = v.speed
		v.speed = approach(v.speed, target, dt / (if target > v.speed then H.SpinUp else H.SpinDown))
		if v.speed <= 0 then
			if was > 0 then
				still(v)
			end
			continue
		end
		v.turn += dt * v.speed
		local rotor, tail = v.rotor :: Motor6D, v.tail :: Motor6D
		rotor.C0 = v.rotor0 * CFrame.Angles(v.turn * ROTOR, 0, 0)
		tail.C0 = v.tail0 * CFrame.Angles(v.turn * TAIL, 0, 0)
		local blur = math.clamp((v.speed - 0.35) / 0.5, 0, 1)
		for _, d in v.discs do
			d.Transparency = 1 - 0.13 * blur
		end
		for _, s in v.loops do
			local rotors = s.Name == "Rotors"
			s.Volume = (if rotors then 1.6 else 0.35) * v.speed
			s.PlaybackSpeed = if rotors then 0.55 + 1.2 * v.speed else 0.9 + 1.5 * v.speed
			if not s.IsPlaying then
				s:Play()
			end
		end
		for _, p in v.lamps do
			lamp(p, true)
		end
		lamp(v.strobe, now % 1.1 < 0.09)
		lamp(v.beacon, now % 1 < 0.5)
	end
end

-- In one -----------------------------------------------------------------------------------------------

-- The helicopter the local player sits in, and which seat (1 = the pilot's).
local function mySeat(): (Model?, number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local s = h and h.Health > 0 and h.SeatPart
	if not s then
		return nil, 0
	end
	local idx = s:GetAttribute("ChopperSeat")
	local m = s.Parent
	if typeof(idx) ~= "number" or not m or not m:IsA("Model") or not views[m] then
		return nil, 0
	end
	return m, idx
end

local controls: any = nil
local function moveVector(): Vector3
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
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and typeof(v) == "Vector3" then
			return v
		end
	end
	return Vector3.zero
end

local function keyAxis(neg: { Enum.KeyCode }, pos: { Enum.KeyCode }): number
	local v = 0
	for _, k in neg do
		if UserInputService:IsKeyDown(k) then
			v -= 1
			break
		end
	end
	for _, k in pos do
		if UserInputService:IsKeyDown(k) then
			v += 1
			break
		end
	end
	return v
end
local KEYS_BACK = { Enum.KeyCode.S, Enum.KeyCode.Down }
local KEYS_FWD = { Enum.KeyCode.W, Enum.KeyCode.Up }
local KEYS_LEFT = { Enum.KeyCode.A, Enum.KeyCode.Left }
local KEYS_RIGHT = { Enum.KeyCode.D, Enum.KeyCode.Right }

local held = { up = 0, down = 0 }
local pending = { exit = false }
local payload = { career = "Chopper", f = 0, t = 0, u = 0, exit = false }
local lastSent = { f = 0, t = 0, u = 0, at = 0 }
local bound = false
local seatNow = 0

local function sink(): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

local function pressed(state: Enum.UserInputState, input: InputObject): number
	if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		return 0
	end
	-- (A trigger says how far it's pulled; a key is all the way.)
	if input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		return math.clamp(input.Position.Z, 0, 1)
	end
	return 1
end

local function bindControls()
	if bound then
		return
	end
	bound = true
	ContextActionService:BindActionAtPriority("ChopperUp", function(_, state, input)
		held.up = pressed(state, input)
		-- (Space gets you out of any seat but the pilot's, as it does of a car's.)
		if seatNow ~= 1 and state == Enum.UserInputState.Begin and input.KeyCode == Enum.KeyCode.Space then
			pending.exit = true
		end
		return sink()
	end, true, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonR2)
	ContextActionService:BindActionAtPriority("ChopperDown", function(_, state, input)
		held.down = pressed(state, input)
		return sink()
	end, true, PRIORITY, Enum.KeyCode.C, Enum.KeyCode.LeftControl, Enum.KeyCode.ButtonL2)
	ContextActionService:BindActionAtPriority("ChopperExit", function(_, state)
		if state == Enum.UserInputState.Begin then
			pending.exit = true
		end
		return sink()
	end, true, PRIORITY, Enum.KeyCode.E, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("ChopperUp", "Up")
	ContextActionService:SetTitle("ChopperDown", "Down")
	ContextActionService:SetTitle("ChopperExit", "Get out")
	ContextActionService:SetPosition("ChopperUp", UDim2.new(1, -110, 1, -190))
	ContextActionService:SetPosition("ChopperDown", UDim2.new(1, -110, 1, -110))
	ContextActionService:SetPosition("ChopperExit", UDim2.new(1, -190, 1, -150))
end

local function unbindControls()
	if not bound then
		return
	end
	bound = false
	for _, name in { "ChopperUp", "ChopperDown", "ChopperExit" } do
		ContextActionService:UnbindAction(name)
	end
	held.up, held.down = 0, 0
	pending.exit = false
end

local function locked(): boolean
	return deps.Scares ~= nil and typeof(deps.Scares.isCameraLocked) == "function" and deps.Scares.isCameraLocked()
end

local function sendInput(pilot: boolean, now: number)
	local f, t, u = 0, 0, 0
	local busy = locked() or UserInputService:GetFocusedTextBox() ~= nil
	if pilot and not busy then
		local mv = moveVector()
		f, t = -mv.Z, mv.X
		if math.abs(f) < 0.15 then
			f = keyAxis(KEYS_BACK, KEYS_FWD)
		end
		if math.abs(t) < 0.15 then
			t = keyAxis(KEYS_LEFT, KEYS_RIGHT)
		end
		u = held.up - held.down
		f = math.clamp(math.floor(f * 20 + 0.5) / 20, -1, 1)
		t = math.clamp(math.floor(t * 20 + 0.5) / 20, -1, 1)
		u = math.clamp(math.floor(u * 20 + 0.5) / 20, -1, 1)
	end
	local exit = pending.exit and not busy
	pending.exit = false
	if not pilot and not exit then
		return
	end
	local changed = f ~= lastSent.f or t ~= lastSent.t or u ~= lastSent.u or exit
	if not changed and (not pilot or now - lastSent.at < SEND_EVERY) then
		return
	end
	payload.f, payload.t, payload.u, payload.exit = f, t, u, exit
	Net.Request:FireServer("Drive", payload)
	lastSent.f, lastSent.t, lastSent.u, lastSent.at = f, t, u, now
end

-- The view ------------------------------------------------------------------------------------------------

local cam = { valid = false, face = false, yaw = 0 }
local inside: Model? = nil
local insideAt = 0
local zoomed = false
local savedPrompts: number? = nil

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function setRange(lo: number, hi: number)
	-- (Order matters: Min may never exceed Max, even for a moment.)
	if lo > player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = hi
		player.CameraMinZoomDistance = lo
	else
		player.CameraMinZoomDistance = lo
		player.CameraMaxZoomDistance = hi
	end
end

-- Behind it, and round with it: all of its turn goes into the view, and what the mouse or the
-- stick adds on top stays.
local function cameraStep()
	local camera = workspace.CurrentCamera
	local model = inside
	local root = model and model.PrimaryPart
	if not camera or not model or not root or locked() then
		cam.valid = false
		return
	end
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local c = camera.CFrame
	if cam.face then
		-- (Just in: looking the way it points, a little down on it.)
		cam.face = false
		local flatLook = Vector3.new(look.X, 0, look.Z)
		flatLook = if flatLook.Magnitude > 0.1 then flatLook.Unit else Vector3.zAxis
		camera.CFrame = CFrame.lookAt(c.Position, c.Position + flatLook - Vector3.new(0, 0.28, 0))
	elseif cam.valid then
		camera.CFrame = CFrame.new(c.Position) * CFrame.Angles(0, wrap(yaw - cam.yaw), 0) * c.Rotation
	end
	cam.yaw, cam.valid = yaw, true
end

local function setInside(model: Model?)
	if model == inside then
		return
	end
	inside = model
	insideAt = os.clock()
	zoomed = false
	cam.valid = false
	cam.face = model ~= nil
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if model then
		bindControls()
		if h then
			h:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
		-- No other prompt while you're in (a door's, a pickup's).
		if savedPrompts == nil then
			savedPrompts = ProximityPromptService.MaxPromptsVisible
		end
		ProximityPromptService.MaxPromptsVisible = 0
	else
		unbindControls()
		if h then
			h:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		if savedPrompts ~= nil then
			ProximityPromptService.MaxPromptsVisible = savedPrompts
			savedPrompts = nil
		end
		-- (The view's own range comes back with the seat's end: client/Avatar.)
	end
end

-- The panel -----------------------------------------------------------------------------------------------

local hud: { [string]: any } = {}
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
local heightAt, height = 0, 0
local yoursUntil = 0 -- (the panel says it's theirs till then: flown off the roof for the first time)
local ground: number? = nil

local function buildHud()
	local gui = Theme.screen("ChopperHUD", 6)
	local touch = Theme.isTouch()
	local panel = Theme.panel({
		Name = "Panel",
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16, 0, 70) else UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(if touch then 236 else 300, 104),
		Visible = false,
		Parent = gui,
	})
	hud.speed = Theme.label({
		Name = "Speed",
		Position = UDim2.fromOffset(14, 6),
		Size = UDim2.fromOffset(110, 48),
		Font = Theme.Bold,
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "0",
		Parent = panel,
	})
	Theme.label({
		Name = "Unit",
		Position = UDim2.fromOffset(130, 24),
		Size = UDim2.fromOffset(60, 24),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = Vehicles.SpeedUnit,
		Parent = panel,
	})
	hud.height = Theme.label({
		Name = "Height",
		Position = UDim2.fromOffset(196, 12),
		Size = UDim2.new(1, -210, 0, 18),
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	local back = Theme.new("Frame", {
		Name = "Hull",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 0, 6),
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		Parent = panel,
	})
	Theme.corner(back, 3)
	hud.hull = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Battery,
		BorderSizePixel = 0,
		Parent = back,
	})
	Theme.corner(hud.hull, 3)
	hud.status = Theme.label({
		Name = "Status",
		Position = UDim2.fromOffset(14, 66),
		Size = UDim2.new(1, -28, 0, 18),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = panel,
	})
	hud.hint = Theme.label({
		Name = "Hint",
		Position = UDim2.fromOffset(14, 84),
		Size = UDim2.new(1, -28, 0, 16),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	hud.panel = panel
	hud.touch = touch
end

local function updateHud(model: Model?, idx: number, now: number)
	local panel = hud.panel
	if not panel then
		return
	end
	local root = model and model.PrimaryPart
	local v = model and views[model]
	local show = model ~= nil and root ~= nil and v ~= nil and not locked()
	panel.Visible = show
	if not show or not model or not root or not v then
		return
	end
	hud.speed.Text = tostring(math.floor(root.AssemblyLinearVelocity.Magnitude * Vehicles.SpeedScale + 0.5))
	if now - heightAt > 0.2 then
		heightAt = now
		groundParams.FilterDescendantsInstances = { workspace.Terrain }
		local g = workspace:Raycast(root.Position, Vector3.new(0, -2000, 0), groundParams)
		if g then
			ground = g.Position.Y -- (past the town's edge there's none under it: the last it had)
		end
		height = if ground then math.max(0, root.Position.Y - 4.75 - ground) else 0
	end
	hud.height.Text = string.format("%d UP", math.floor(height + 0.5))
	local hp = model:GetAttribute("Hp")
	hp = if typeof(hp) == "number" then math.clamp(hp, 0, 1) else 1
	hud.hull.Size = UDim2.fromScale(hp, 1)
	hud.hull.BackgroundColor3 = if hp <= H.SmokeBelow then Theme.Colors.BatteryLow else Theme.Colors.Battery
	local pilot = idx == 1
	hud.status.Text = if now < yoursUntil
		then "Yours now: by the car next job"
		elseif v.speed < 1 and model:GetAttribute("Rotor") == true then "Rotors running up"
		elseif hp <= H.SmokeBelow then "Smoke from the engine"
		elseif height >= H.Ceiling - 5 then "As high as it goes"
		else ""
	local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	hud.hint.Text = if hud.touch
		then ""
		elseif not pilot then (if pad then "X get out" else "E / SPACE get out")
		elseif pad then "Stick fly and turn · RT up · LT down · X out"
		else "W S fly · A D turn · SPACE up · C down · E out"
end

-- The key behind a wall ------------------------------------------------------------------------------------

local wallAt = 0
local function wallWatch(now: number)
	if now - wallAt < 0.2 then
		return
	end
	wallAt = now
	local keys = CollectionService:GetTagged(KEY_TAG)
	if #keys == 0 then
		return
	end
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	-- (Seated or down, a prompt's reach is client/Reach's to hold back and give back.)
	if
		not c
		or not head
		or not head:IsA("BasePart")
		or Seated.vehicle(c) ~= nil
		or player:GetAttribute("Status") == "Dead"
		or player:GetAttribute("CareerDowned") == true
	then
		return
	end
	for _, m in keys do
		local handle = m:IsA("Model") and m.PrimaryPart
		local p = handle and handle:FindFirstChild("TakePrompt")
		if handle and p and p:IsA("ProximityPrompt") then
			local walled = (handle.Position - head.Position).Magnitude < 30
				and Shared.walled(head.Position, handle.Position, { c :: Instance, m })
			local reach = if walled then 0 else KEY_REACH
			if p.MaxActivationDistance ~= reach then
				p.MaxActivationDistance = reach
			end
		end
	end
end

-- Init ------------------------------------------------------------------------------------------------------

function Chopper.init(ctx: { [string]: any }?)
	if not H.On then
		return
	end
	deps = ctx or {}
	buildHud()
	for _, m in CollectionService:GetTagged(TAG) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	player.CharacterAdded:Connect(function()
		setInside(nil)
	end)
	-- (Theirs for good, the moment it's flown off the roof: the panel says so for a few seconds.)
	player:GetAttributeChangedSignal(H.Attr):Connect(function()
		if player:GetAttribute(H.Attr) == true and inside then
			yoursUntil = os.clock() + 8
		end
	end)
	RunService.Stepped:Connect(function()
		local now = os.clock()
		local model, idx = mySeat()
		seatNow = idx
		setInside(model)
		if model then
			sendInput(idx == 1, now)
			if not zoomed and now - insideAt > ZOOM_AFTER then
				zoomed = true
				setRange(H.Zoom, H.Zoom)
				task.delay(0.2, function()
					if inside == model then
						setRange(H.ZoomMin, H.ZoomMax)
					end
				end)
			end
		end
		updateHud(model, idx, now)
		wallWatch(now)
	end)
	RunService.RenderStepped:Connect(animate)
	RunService:BindToRenderStep("ChopperView", Enum.RenderPriority.Camera.Value + 3, cameraStep)
end

return Chopper
