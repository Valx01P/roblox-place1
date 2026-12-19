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
--   • Its guns (Shared's CHOPPER_GUNS, Shared.Chopper.Guns; the model's Guns attribute). At the
--     stick of an armed one: the click (a pad's right trigger; "Fire" on a touch screen) is the
--     fire button, held → the same "Drive" request with fire and aim (the point the view's
--     middle is on, from the helicopter on), sent every AIM_EVERY while it's held. A pad's up
--     and down move to RB and LB. The view is lifted Guns.View of its distance, so its middle
--     is clear of the helicopter, and a ring marks where the rounds will go: the view's middle,
--     or the edge of the pods' arc if that's past it (Guns.bear, the server's rule). The panel
--     grows a row: the pods' heat (the model's Heat and Hot), and the fire button's name.
--     Every volley, anyone's (the server's "ChopperGuns": model, { { to, what, normal? } } in
--     muzzle order): a red streak from each muzzle, a flash at it, a spark where a round
--     struck, the shot. With CHOPPER_GUNS off: none of it, the keys and the view as before.
--   • Steered by the view (Shared.Chopper.LookFly; 2026-12-15, the owner: "also i know how to go
--     higher on the airplane, but not lower, maybe make it like flying the helicopter backpack").
--     The pilot's "Drive" carries `look` too, the way their view looks, and the server flies it
--     by that as the pack flies you (client Career/Flight): W / the stick forward goes where
--     you look, up and down too, S the other way, the nose comes round to the view, A / D or the
--     stick sideways slide it, SPACE and C / CTRL are straight up and down as before (a pad: A
--     and B as well, the pack's). So the pilot's view is free: it isn't carried round with the
--     helicopter (a passenger's still is), it starts level, and it's lifted as at the guns, so
--     where it's going is clear of it. Sent as the view turns, LOOK_EVERY at the most. Left Alt
--     held (the pack's free look, which a seat shuts off): it keeps the line it had at the
--     press, and the view and the guns' aim are free of it. The view's middle is the guns' aim
--     as it was, so it flies at what it aims at; let go of W and it hangs there, nose to the
--     aim. The hint reads as the pack's. `false`: the keys, the view and the hint as before.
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

local TweenService = game:GetService("TweenService")

local Chopper = {}

local H = Shared.Chopper
local GUNS = H.Guns
local ARMED = type(GUNS) == "table" and GUNS.On == true -- (Shared's CHOPPER_GUNS)
local AIM_EVERY = 0.1 -- the pilot's aim, while the trigger's held
local STREAK = Color3.fromRGB(255, 64, 48) -- a round's streak (red, as the police's own)
local TAG = H.Tag
local KEY_TAG = "CareerChopperKey"
local KEY_REACH = 5 -- (the server's: the key's "Take")
local ROTOR = 34 -- rad/s at full speed (the police helicopter's: the disc is the blur of them)
local TAIL = 70
local SEND_EVERY = 0.3 -- the pilot's keepalive (the server lets go after 2 s of silence)
local LOOK = H.LookFly == true -- (the pilot's view steers it: Shared's CHOPPER.LookFly)
local LOOK_EVERY = 0.05 -- the pilot's look, while the view's turning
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
	muzzles: { Attachment }, -- its pods' (GunPodL's, GunPodR's), if it has them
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
		muzzles = {},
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
	table.clear(v.muzzles)
	for _, name in { "GunPodL", "GunPodR" } do
		local pod = m:FindFirstChild(name)
		local muzzle = pod and pod:FindFirstChild("Muzzle")
		if muzzle and muzzle:IsA("Attachment") then
			table.insert(v.muzzles, muzzle)
		end
	end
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
			-- (H.Loud: the share of what they were built at, as the server's own. Without it the
			-- one that's flown was at the full 1.6 and 0.35 whatever the server had halved.)
			s.Volume = (if rotors then 1.6 else 0.35) * (H.Loud or 1) * v.speed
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
local KEYS_LEFT_ONLY = { Enum.KeyCode.A }
local KEYS_RIGHT_ONLY = { Enum.KeyCode.D }

local held = { up = 0, down = 0, fire = false }
local pending = { exit = false }
local payload: { [string]: any } =
	{ career = "Chopper", f = 0, t = 0, u = 0, exit = false, fire = false, aim = nil, look = nil }
local lastSent = { f = 0, t = 0, u = 0, at = 0, fire = false, look = nil :: Vector3? }
local steer = { lock = nil :: Vector3? } -- (LookFly: the look kept while Left Alt's held)
local bound = false
local seatNow = 0
local gunner = false -- at the stick of an armed one: the fire button, the lifted view, the aim mark
local aimPoint: Vector3? = nil -- the point the view's middle is on (the render step's)

-- Has it guns to fire (CHOPPER_GUNS, and its pods on it)?
local function armed(model: Model?): boolean
	return ARMED and model ~= nil and model:GetAttribute("Guns") == true
end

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

-- `guns`: at the stick of an armed one. The right trigger is its fire button then, and up and
-- down are the bumpers.
local function bindControls(guns: boolean)
	if bound then
		return
	end
	bound = true
	local ups = { Enum.KeyCode.Space, if guns then Enum.KeyCode.ButtonR1 else Enum.KeyCode.ButtonR2 }
	local downs = {
		Enum.KeyCode.C,
		Enum.KeyCode.LeftControl,
		if guns then Enum.KeyCode.ButtonL1 else Enum.KeyCode.ButtonL2,
	}
	if LOOK then
		-- (LookFly: a pad's A and B too, the pack's up and down.)
		table.insert(ups, Enum.KeyCode.ButtonA)
		table.insert(downs, Enum.KeyCode.ButtonB)
	end
	ContextActionService:BindActionAtPriority("ChopperUp", function(_, state, input)
		held.up = pressed(state, input)
		-- (Space gets you out of any seat but the pilot's, as it does of a car's.)
		if seatNow ~= 1 and state == Enum.UserInputState.Begin and input.KeyCode == Enum.KeyCode.Space then
			pending.exit = true
		end
		return sink()
	end, true, PRIORITY, table.unpack(ups))
	ContextActionService:BindActionAtPriority("ChopperDown", function(_, state, input)
		held.down = pressed(state, input)
		return sink()
	end, true, PRIORITY, table.unpack(downs))
	if guns then
		ContextActionService:BindActionAtPriority("ChopperFire", function(_, state)
			if state == Enum.UserInputState.Begin then
				held.fire = true
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				held.fire = false
			end
			return sink()
		end, true, PRIORITY, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
		ContextActionService:SetTitle("ChopperFire", "Fire")
		ContextActionService:SetPosition("ChopperFire", UDim2.new(1, -270, 1, -110))
	end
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
	for _, name in { "ChopperUp", "ChopperDown", "ChopperExit", "ChopperFire" } do
		ContextActionService:UnbindAction(name)
	end
	held.up, held.down, held.fire = 0, 0, false
	pending.exit = false
	steer.lock = nil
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
			-- (LookFly: A and D alone slide it. The arrows turn the view, as they always do, and
			-- the view turns it.)
			t = if LOOK then keyAxis(KEYS_LEFT_ONLY, KEYS_RIGHT_ONLY) else keyAxis(KEYS_LEFT, KEYS_RIGHT)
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
	-- (LookFly) The way the view looks goes with the keys: the line forward flies, and where its
	-- nose comes round to. Left Alt held: the look it had at the press, and the view's free.
	local look: Vector3? = nil
	local camera = workspace.CurrentCamera
	if LOOK and pilot and camera then
		if busy then
			look = lastSent.look
		else
			local view = camera.CFrame.LookVector
			steer.lock = if UserInputService:IsKeyDown(Enum.KeyCode.LeftAlt) then steer.lock or view else nil
			look = steer.lock or view
		end
	end
	local was = lastSent.look
	local turned = look ~= nil and (was == nil or look:Dot(was) < 0.99996) -- (half a degree)
	-- (The fire button: held, the aim goes with it, and often enough to follow the view.)
	local fire = pilot and gunner and held.fire and not busy and aimPoint ~= nil
	local changed = f ~= lastSent.f or t ~= lastSent.t or u ~= lastSent.u or exit or fire ~= lastSent.fire
	local every = if fire then AIM_EVERY else SEND_EVERY
	if turned then
		every = math.min(every, LOOK_EVERY)
	end
	if not changed and (not pilot or now - lastSent.at < every) then
		return
	end
	payload.f, payload.t, payload.u, payload.exit = f, t, u, exit
	payload.fire, payload.aim = fire, if fire then aimPoint else nil
	payload.look = look
	Net.Request:FireServer("Drive", payload)
	lastSent.f, lastSent.t, lastSent.u, lastSent.at, lastSent.fire = f, t, u, now, fire
	lastSent.look = look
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
	-- (LookFly: the pilot's view steers it, so the view isn't carried round with it, it would
	-- chase itself; it starts level, the line that flies level; and it's lifted as at the guns,
	-- so where it's going is clear of it. A passenger's view is as it was.)
	local steers = LOOK and seatNow == 1
	if cam.face then
		-- (Just in: looking the way it points, a little down on it.)
		cam.face = false
		local flatLook = Vector3.new(look.X, 0, look.Z)
		flatLook = if flatLook.Magnitude > 0.1 then flatLook.Unit else Vector3.zAxis
		camera.CFrame = CFrame.lookAt(c.Position, c.Position + flatLook - Vector3.new(0, if steers then 0 else 0.28, 0))
	elseif cam.valid and not steers then
		camera.CFrame = CFrame.new(c.Position) * CFrame.Angles(0, wrap(yaw - cam.yaw), 0) * c.Rotation
	end
	cam.yaw, cam.valid = yaw, true
	-- (At the guns: the view lifted, so its middle, where they aim, is clear of the helicopter. The
	-- camera's own update puts it back behind its subject every frame: nothing builds up.)
	if (gunner or steers) and GUNS.View > 0 then
		local cf = camera.CFrame
		camera.CFrame = cf + cf.UpVector * ((cf.Position - camera.Focus.Position).Magnitude * GUNS.View)
	end
end

-- The aim ---------------------------------------------------------------------------------------------------

local hud: { [string]: any } = {}
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.RespectCanCollide = true
aimParams.IgnoreWater = true

-- At the guns, after the view's set: the point its middle is on (from the helicopter on: nothing
-- between the view and it is aimed at; Range off if there's nothing), and the ring where the
-- rounds will go: that point, unless it's past the pods' arc or something stands between the
-- pods and it.
local function aimStep()
	local camera = workspace.CurrentCamera
	local model = inside
	local root = model and model.PrimaryPart
	local v = model and views[model]
	local ring = hud.ring
	if not gunner or not camera or not model or not root or not v or #v.muzzles == 0 or locked() then
		aimPoint = nil
		if ring then
			ring.Visible = false
		end
		return
	end
	local cf = camera.CFrame
	local look = cf.LookVector
	local start = cf.Position + look * math.max(0, (root.Position - cf.Position):Dot(look))
	aimParams.FilterDescendantsInstances = { model, player.Character :: Instance }
	local hit = workspace:Raycast(start, look * GUNS.Range, aimParams)
	local p = if hit then hit.Position else start + look * GUNS.Range
	aimPoint = p
	if not ring then
		return
	end
	local from = Vector3.zero
	for _, a in v.muzzles do
		from += a.WorldPosition / #v.muzzles
	end
	local d = p - from
	local shown = p
	if d.Magnitude > 1 then
		-- (Held to the arc, and stopped by what's between the pods and there: a roof's edge under
		-- it, a wall the view sees over.)
		local reach = GUNS.bear(d.Unit, root.CFrame.LookVector) * d.Magnitude
		local stop = workspace:Raycast(from, reach, aimParams)
		shown = if stop then stop.Position else from + reach
	end
	local s = camera:WorldToViewportPoint(shown)
	ring.Visible = s.Z > 0
	ring.Position = UDim2.fromOffset(s.X, s.Y)
	local hot = model:GetAttribute("Hot") == true
	hud.ringStroke.Color = if hot then Theme.Colors.BatteryLow else Color3.new(1, 1, 1)
end

-- A volley, anyone's: a streak from each muzzle to where its round ended, a flash at the muzzle,
-- a spark where it struck, and the shot. The streak is a ribbon that faces the view (bright and
-- the same width from any side), a pair of pins on the terrain used again and again.
type Streak = { a: Attachment, b: Attachment, beam: Beam }
local spare: { Streak } = {}
local STREAK_LIFE = 0.09 -- seconds one's seen (a volley every Gap: the fire reads as one line)

local function streak(from: Vector3, to: Vector3)
	local s = table.remove(spare)
	if not s then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = a, b
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0, beam.Width1 = 0.34, 0.22
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Color = ColorSequence.new(STREAK)
		beam.Transparency = NumberSequence.new(0.1, 0.35)
		a.Parent, b.Parent, beam.Parent = workspace.Terrain, workspace.Terrain, workspace.Terrain
		s = { a = a, b = b, beam = beam }
	end
	local one = s :: Streak
	one.a.WorldPosition, one.b.WorldPosition = from, to
	one.beam.Enabled = true
	task.delay(STREAK_LIFE, function()
		one.beam.Enabled = false
		table.insert(spare, one)
	end)
end

local function glow(at: Vector3, size: number, color: Color3, life: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = 0.15
	p.Size = Vector3.new(size, size, size)
	p.Position = at
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(life), { Transparency = 1 }):Play()
	task.delay(life + 0.03, function()
		p:Destroy()
	end)
end

local function onGuns(model: any, hits: any)
	local v = typeof(model) == "Instance" and views[model]
	if not v or typeof(hits) ~= "table" or not resolve(v) then
		return
	end
	for i, h in hits do
		local muzzle = v.muzzles[i]
		if not muzzle or typeof(h) ~= "table" or typeof(h.to) ~= "Vector3" then
			continue
		end
		local from = muzzle.WorldPosition
		local d = h.to - from
		if d.Magnitude < 1 then
			continue
		end
		streak(from, h.to)
		glow(from, 0.8, Color3.fromRGB(255, 190, 120), 0.05)
		if h.what ~= "Miss" then
			glow(h.to, 0.7, Color3.fromRGB(255, 150, 90), 0.12)
		end
	end
	local audio = deps.Audio
	local root = v.root
	if audio and typeof(audio.playAt) == "function" and root then
		-- (The rifle's shot, its first report only, pitched down: the clip holds several.)
		local snd = audio.playAt("RifleShot", root, {
			Volume = 0.3 * (H.Quiet or 1), -- (Shared's HELI_HALF_AGAIN)
			PlaybackSpeed = 0.78 + math.random() * 0.06,
			PlaybackRegionsEnabled = true,
			PlaybackRegion = NumberRange.new(0, 0.3),
			RollOffMinDistance = 40,
			RollOffMaxDistance = GUNS.Noise * 3.5,
		})
		if snd then
			task.delay(0.7, function()
				snd:Destroy()
			end)
		end
	end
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
		bindControls(seatNow == 1 and armed(model))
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
		Size = UDim2.new(1, -20, 0, 16), -- (to 6 px of the edge: the LookFly line is 269 px of it, and wrapped it would lose its end)
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	-- At the guns: their heat, and the fire button's name; and the ring where the rounds will go.
	if ARMED then
		local row = Theme.new("Frame", {
			Name = "Guns",
			Position = UDim2.fromOffset(14, 68),
			Size = UDim2.new(1, -28, 0, 14),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = panel,
		})
		Theme.label({
			Name = "Name",
			Size = UDim2.fromOffset(40, 14),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Theme.Colors.Muted,
			Text = "GUNS",
			Parent = row,
		})
		local heatBack = Theme.new("Frame", {
			Name = "Heat",
			Position = UDim2.fromOffset(42, 5),
			Size = UDim2.new(1, -122, 0, 4),
			BackgroundColor3 = Theme.Colors.PanelLight,
			BorderSizePixel = 0,
			Parent = row,
		})
		Theme.corner(heatBack, 2)
		hud.heat = Theme.new("Frame", {
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Color3.fromRGB(255, 150, 60),
			BorderSizePixel = 0,
			Parent = heatBack,
		})
		Theme.corner(hud.heat, 2)
		hud.fire = Theme.label({
			Name = "Fire",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(74, 14),
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = Theme.Colors.Muted,
			Text = "",
			Parent = row,
		})
		hud.guns = row
		local ring = Theme.new("Frame", {
			Name = "Aim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(22, 22),
			BackgroundTransparency = 1,
			Visible = false,
			Parent = gui,
		})
		Theme.corner(ring, 11)
		hud.ringStroke = Theme.stroke(ring, Color3.new(1, 1, 1), 1.5, 0.35)
		local dot = Theme.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(3, 3),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Parent = ring,
		})
		Theme.corner(dot, 2)
		hud.ring = ring
	end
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
	local guns = pilot and armed(model)
	local hot = guns and model:GetAttribute("Hot") == true
	hud.status.Text = if now < yoursUntil
		then "Yours now: by the car next job"
		elseif v.speed < 1 and model:GetAttribute("Rotor") == true then "Rotors running up"
		elseif hot then "Guns too hot: cooling"
		elseif hp <= H.SmokeBelow then "Smoke from the engine"
		elseif height >= H.Ceiling - 5 then "As high as it goes"
		elseif pilot and steer.lock then "Free look: holding its line"
		else ""
	local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	hud.hint.Text = if hud.touch
		then ""
		elseif not pilot then (if pad then "X get out" else "E / SPACE get out")
		elseif LOOK then (if pad
			then "Stick: where you look · A up · B down · X out"
			else "W where you look · Space up · C down · E out") -- (as the pack's line: client Career/Packs)
		elseif pad then (if guns
			then "Stick fly and turn · RB up · LB down · X out"
			else "Stick fly and turn · RT up · LT down · X out")
		else "W S fly · A D turn · SPACE up · C down · E out"
	-- (At the guns the panel's a row taller: their heat, and the fire button's name.)
	local row = hud.guns
	if row then
		row.Visible = guns
		panel.Size = UDim2.fromOffset(panel.Size.X.Offset, if guns then 120 else 104)
		hud.status.Position = UDim2.fromOffset(14, if guns then 82 else 66)
		hud.hint.Position = UDim2.fromOffset(14, if guns then 100 else 84)
		if guns then
			local heat = model:GetAttribute("Heat")
			heat = if typeof(heat) == "number" then math.clamp(heat, 0, 1) else 0
			hud.heat.Size = UDim2.fromScale(if hot then 1 else heat, 1)
			hud.heat.BackgroundColor3 = if hot or heat >= 0.75
				then Theme.Colors.BatteryLow
				else Color3.fromRGB(255, 150, 60)
			hud.fire.Text = if hud.touch then "" elseif pad then "RT fire" else "CLICK fire"
		end
	end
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
	if ARMED then
		-- (The window's lost focus: the release never comes, and nothing should go on firing.)
		UserInputService.WindowFocusReleased:Connect(function()
			held.fire = false
		end)
		-- Everyone's volleys; and a test's hand on the fire button (the server's debug `career
		-- chopper trigger <secs>`: held that long, as the click is).
		Net.Event.OnClientEvent:Connect(function(kind: string, a: any, b: any)
			if kind == "ChopperGuns" then
				onGuns(a, b)
			elseif kind == "ChopperKey" and a == "fire" and gunner then
				held.fire = true
				task.delay(tonumber(b) or 1, function()
					held.fire = false
				end)
			end
		end)
	end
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
		gunner = idx == 1 and armed(model)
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
	RunService:BindToRenderStep("ChopperView", Enum.RenderPriority.Camera.Value + 3, function()
		cameraStep()
		if ARMED then
			aimStep()
		end
	end)
end

return Chopper
