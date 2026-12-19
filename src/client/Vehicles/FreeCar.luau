-- ModuleScript → StarterPlayerScripts.Client.Vehicles.FreeCar
-- The free-roam cars, client side (the server drives them: Server.Vehicles.FreeCar):
--   • the driver's controls → Net.Request:FireServer("Drive", { car = true, ... }): W/S or the
--     triggers (RT gas, LT brake/reverse) or the touch thumbstick, A/D or the stick to steer,
--     LEFT SHIFT / A handbrake, L / d-pad down lights, H / Y horn, SPACE / E / X (anyone) to get out
--   • in a car: first person (Client.Avatar locks it), the view turns with the car, leans a
--     little with it, shakes on rough ground and jolts on a crash or a hard landing; no jumping,
--     no other prompts (a locker's would yank you out of a moving car)
--   • every car in earshot: engine (the start clip into the idle loop, pitched by speed), tyres by
--     surface, the shallows, skids, horn, crashes, splashes and bubbles; the wheels spin, steer and
--     follow the ground
--   • the speedo (bottom right) while you're inside
--   • a shell marked HideFromInside (the armored SUV's body) hidden from its riders in first person

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Theme = require(script.Parent.Parent.UI.Theme)

local FreeCar = {}

local SOUNDS = Vehicles.Sounds
local TAG = "FreeCar"
local EARSHOT = 230 -- further than this: no sounds, wheels left alone
local WHEEL_RAYS = 120 -- wheels follow the ground within this
local START_TO_IDLE = 2.6 -- seconds into the start clip when the idle takes over
local SEND_EVERY = 0.3 -- keepalive while driving (the server lets go after 2 s of silence)
local PRIORITY = 3600 -- above the hotbar / Night 1's stay-in-the-car block

local player = Players.LocalPlayer
local deps: any = {}

type Wheel = { m: Motor6D, front: boolean, radius: number, dy: number }
type View = {
	model: Model,
	wheels: { Wheel },
	spinF: number,
	spinR: number,
	loops: { [string]: Sound }?,
	startAt: number,
	startClip: Sound?,
	engineSince: number,
	engineWas: boolean,
	hornWas: boolean,
	bubbles: ParticleEmitter?,
	conn: RBXScriptConnection,
	vel: Vector3, -- (measured: see `measure`)
	lastPos: Vector3?,
	lastT: number,
}
local views: { [Model]: View } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function refreshFilter()
	local list = {}
	for model in views do
		table.insert(list, model)
	end
	rayParams.FilterDescendantsInstances = list
end

-- Sounds -------------------------------------------------------------------------------------------

local function makeSound(name: string, parent: Instance, volume: number, speed: number?, looped: boolean): Sound
	local s = Instance.new("Sound")
	s.Name = "FreeCar" .. name
	s.SoundId = SOUNDS[name] or ""
	s.Volume = volume
	s.PlaybackSpeed = speed or 1
	s.Looped = looped
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = EARSHOT
	s.Parent = parent
	return s
end

local function oneShot(name: string, where: any, volume: number, speed: number?, far: number?): Sound?
	if not SOUNDS[name] then
		return nil
	end
	local holder: Instance
	if typeof(where) == "Vector3" then
		local att = Instance.new("Attachment")
		att.WorldPosition = where
		att.Parent = workspace.Terrain
		holder = att
	elseif typeof(where) == "Instance" and where:IsA("BasePart") then
		holder = where
	else
		return nil
	end
	local s = makeSound(name, holder, volume, speed, false)
	s.RollOffMaxDistance = far or 300
	s:Play()
	local function done()
		s:Destroy()
		if holder:IsA("Attachment") then
			holder:Destroy()
		end
	end
	s.Ended:Once(done)
	local cut = Vehicles.SoundCut[name]
	if cut then
		-- Only the first part: once the clip's length is known, fade out at the cut.
		task.spawn(function()
			local t0 = os.clock()
			while s.Parent and s.TimeLength <= 0 and os.clock() - t0 < 3 do
				task.wait()
			end
			if not s.Parent or s.TimeLength <= 0 then
				return
			end
			local stopAt = s.TimeLength * cut
			while s.Parent and s.IsPlaying and s.TimePosition < stopAt - 0.15 * s.PlaybackSpeed do
				task.wait()
			end
			if not s.Parent then
				return
			end
			local v = s.Volume
			for i = 1, 6 do
				s.Volume = v * (1 - i / 6)
				task.wait(0.025)
			end
			if s.Parent then
				s:Stop()
				done()
			end
		end)
	end
	return s
end

local function setVolume(s: Sound?, v: number)
	if not s then
		return
	end
	s.Volume = v
	if v <= 0.01 then
		if s.IsPlaying then
			s:Pause()
		end
	elseif not s.IsPlaying then
		s:Resume()
	end
end

local function dropSounds(v: View)
	if v.loops then
		for _, s in v.loops do
			s:Destroy()
		end
		v.loops = nil
	end
	if v.bubbles then
		local att = v.bubbles.Parent
		if att then
			att:Destroy()
		end
		v.bubbles = nil
	end
end

local function ensureSounds(v: View, root: BasePart)
	if v.loops and v.loops.engine.Parent == root then
		return
	end
	dropSounds(v)
	v.loops = {
		engine = makeSound("Idle", root, 0, 1, true),
		road = makeSound("Road", root, 0, 1, true),
		gravel = makeSound("Gravel", root, 0, 1, true),
		water = makeSound("Water", root, 0, 1, true),
		skid = makeSound("Skid", root, 0, 1, true),
		horn = makeSound("Horn", root, 0, 1, true),
		bubbles = makeSound("Bubbles", root, 0, 1, true),
		gurgle = makeSound("Gurgle", root, 0, 1, true),
	}
	local att = Instance.new("Attachment")
	att.Name = "FreeCarBubbles"
	att.Position = Vector3.new(0, 4.5, 0)
	att.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(200, 225, 235))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.7) })
	e.Lifetime = NumberRange.new(0.8, 1.6)
	e.Speed = NumberRange.new(4, 8)
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 30
	e.LightEmission = 0.1
	e.Enabled = false
	e.Parent = att
	v.bubbles = e
end

local function splashFx(at: Vector3, big: boolean)
	local att = Instance.new("Attachment")
	att.WorldPosition = at
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(190, 210, 215))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if big then 1.6 else 0.8),
		NumberSequenceKeypoint.new(1, 3),
	})
	e.Lifetime = NumberRange.new(0.6, 1.3)
	e.Speed = NumberRange.new(if big then 18 else 8, if big then 32 else 14)
	e.SpreadAngle = Vector2.new(60, 60)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, -45, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(if big then 60 else 18)
	task.delay(3, function()
		att:Destroy()
	end)
end

-- Cars ---------------------------------------------------------------------------------------------

local function track(inst: Instance)
	if not inst:IsA("Model") or views[inst] then
		return
	end
	local model = inst :: Model
	local v: View = {
		model = model,
		wheels = {},
		spinF = 0,
		spinR = 0,
		loops = nil,
		startAt = -100,
		startClip = nil,
		engineSince = -100,
		engineWas = false,
		hornWas = false,
		bubbles = nil,
		conn = nil :: any,
		vel = Vector3.zero,
		lastPos = nil,
		lastT = 0,
	}
	local function found(d: Instance)
		if d:IsA("Motor6D") and d.Name == "FreeCarWheel" then
			table.insert(v.wheels, {
				m = d,
				front = d:GetAttribute("Front") == true,
				radius = d:GetAttribute("Radius") or 1.3,
				dy = 0,
			})
		end
	end
	for _, d in model:GetDescendants() do
		found(d)
	end
	v.conn = model.DescendantAdded:Connect(found)
	views[model] = v
	refreshFilter()
end

-- The body rides rigid Align constraints, which leave AssemblyLinearVelocity at zero, so its
-- velocity is measured from how far it moved (a few times a second, smoothed; a teleport resets it).
local MEASURE_EVERY = 1 / 15
local function measure(v: View, root: BasePart, now: number)
	local pos = root.Position
	local last = v.lastPos
	if not last then
		v.lastPos, v.lastT = pos, now
		return
	end
	local dt = now - v.lastT
	if dt < MEASURE_EVERY then
		return
	end
	local raw = (pos - last) / dt
	if dt > 0.5 or raw.Magnitude > 250 then
		raw = Vector3.zero
	end
	v.vel = v.vel:Lerp(raw, 0.6)
	if v.vel.Magnitude < 0.05 then
		v.vel = Vector3.zero
	end
	v.lastPos, v.lastT = pos, now
end

local function velOf(model: Model?): Vector3
	local v = model and views[model]
	return if v then v.vel else Vector3.zero
end

local function untrack(inst: Instance)
	local v = views[inst :: Model]
	if not v then
		return
	end
	views[inst :: Model] = nil
	v.conn:Disconnect()
	dropSounds(v)
	refreshFilter()
end

local function carModelOf(part: Instance): Model?
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and views[node :: Model] then
			return node :: Model
		end
		node = node.Parent
	end
	return nil
end

-- The FreeCar seat the local player sits in (and its car, and which seat: 1 = the driver's).
local function mySeat(): (BasePart?, Model?, number)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local s = h and h.Health > 0 and h.SeatPart
	if not s then
		return nil, nil, 0
	end
	local idx = s:GetAttribute("FreeCarSeat")
	if typeof(idx) ~= "number" then
		return nil, nil, 0
	end
	local model = carModelOf(s)
	if not model then
		return nil, nil, 0
	end
	return s, model, idx
end

local function updateWheels(v: View, root: BasePart, dt: number, near: boolean)
	local model = v.model
	local cf = root.CFrame
	local vel = v.vel
	local forward = vel:Dot(cf.LookVector)
	local steer = model:GetAttribute("Steer") or 0
	local locked = model:GetAttribute("Handbrake") == true and model:GetAttribute("Air") ~= true
	local radius = model:GetAttribute("Radius") or 1.3
	v.spinF = (v.spinF + forward / radius * dt) % (math.pi * 2)
	if not locked then
		v.spinR = (v.spinR + forward / radius * dt) % (math.pi * 2)
	end
	local up = cf.UpVector
	for _, w in v.wheels do
		local m = w.m
		if near then
			local hub = cf:PointToWorldSpace(m.C0.Position)
			local hit = workspace:Raycast(hub + up * 0.6, up * -(w.radius + 2.2), rayParams)
			local target = if hit then math.clamp((hit.Position - hub):Dot(up) + w.radius, -0.6, 0.35) else -0.6
			w.dy += (target - w.dy) * math.min(1, dt * 18)
		end
		m.Transform = CFrame.new(0, w.dy, 0)
			* CFrame.Angles(0, if w.front then -steer else 0, 0)
			* CFrame.Angles(-(if w.front then v.spinF else v.spinR), 0, 0)
	end
end

local function updateSound(v: View, root: BasePart, now: number, inside: boolean)
	ensureSounds(v, root)
	local L = v.loops :: { [string]: Sound }
	local model = v.model
	local speed = v.vel.Magnitude
	local maxSpeed = model:GetAttribute("MaxSpeed") or 62
	local k = math.clamp(speed / maxSpeed, 0, 1)
	local engine = model:GetAttribute("Engine") == true
	local sinking = model:GetAttribute("Sinking") == true
	local thr = math.abs(model:GetAttribute("Throttle") or 0)
	if engine and not v.engineWas then
		v.engineSince = now
	end
	v.engineWas = engine
	-- The engine: out of the start clip (if it was cranked here), else straight in.
	local fade = 0
	if engine then
		local sinceStart = now - v.startAt
		if sinceStart < START_TO_IDLE + 1.2 then
			fade = math.clamp((sinceStart - START_TO_IDLE) / 1.2, 0, 1)
		else
			fade = math.clamp((now - v.engineSince) / 0.6, 0, 1)
		end
	end
	-- (A small engine, by the model's own SoundVol and EnginePitch: Career/Moped's. A car has neither.
	-- Its tyres, its skid, its horn and its landing are as much quieter, below.)
	local small = model:GetAttribute("SoundVol") or 1
	setVolume(L.engine, (0.5 + 0.35 * k + 0.12 * thr) * fade * small)
	L.engine.PlaybackSpeed = (0.9 + 0.65 * k + 0.08 * thr) * (model:GetAttribute("EnginePitch") or 1)
	local clip = v.startClip
	if clip then
		local since = now - v.startAt
		if since > START_TO_IDLE then
			clip.Volume = math.max(0, 1.1 * (1 - (since - START_TO_IDLE) / 1.2))
			if clip.Volume <= 0 then
				clip:Destroy()
				v.startClip = nil
			end
		end
	end
	-- Tyres on whatever it's rolling over.
	local surface = model:GetAttribute("Surface") or "Road"
	local rolling = if model:GetAttribute("Air") == true or sinking then 0 else math.clamp(speed / 30, 0, 1)
	setVolume(L.road, if surface == "Road" then 0.6 * rolling * small else 0)
	L.road.PlaybackSpeed = 0.8 + 0.4 * k
	local gv, gp = 0, 1
	if surface == "Gravel" then
		gv, gp = 0.75, 1
	elseif surface == "Grass" then
		gv, gp = 0.45, 0.85
	elseif surface == "Mud" then
		gv, gp = 0.6, 0.65
	end
	setVolume(L.gravel, gv * rolling * small)
	L.gravel.PlaybackSpeed = gp * (0.85 + 0.3 * k)
	local shallow = model:GetAttribute("Water") == "Shallow"
	setVolume(L.water, if shallow then 0.15 + 0.75 * math.clamp(speed / 20, 0, 1) else 0)
	local skidding = (model:GetAttribute("Handbrake") == true or model:GetAttribute("Sliding") == true)
		and speed > 8
		and rolling > 0
	setVolume(
		L.skid,
		if skidding then (if surface == "Road" then 0.5 else 0.25) * math.clamp(speed / 30, 0.3, 1) * small else 0
	)
	L.skid.PlaybackSpeed = if surface == "Road" then 1 else 0.7
	-- The horn (from the top on each press).
	local horn = model:GetAttribute("Horn") == true
	if horn and not v.hornWas then
		L.horn.TimePosition = 0
		L.horn.PlaybackSpeed = model:GetAttribute("EnginePitch") or 1 -- (a moped's is higher)
	end
	v.hornWas = horn
	setVolume(L.horn, if horn then 0.9 * small else 0)
	-- Going down.
	setVolume(L.bubbles, if sinking then (if inside then 1 else 0.7) else 0)
	setVolume(L.gurgle, if sinking and inside then 0.8 else 0)
	if v.bubbles then
		v.bubbles.Enabled = sinking
	end
end

-- Driving ----------------------------------------------------------------------------------------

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

local pedals = { gas = 0, brake = 0 }
local held = { handbrake = false, horn = false }
local pending = { lights = false, exit = false }
local payload = { car = true, throttle = 0, steer = 0, brake = false, horn = false, lights = false, exit = false }
local lastSent = { throttle = 0, steer = 0, brake = false, horn = false, at = 0 }
local bound = false
local wasDriver = false

local function sink(): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

local function bindControls()
	if bound then
		return
	end
	bound = true
	-- (Left Shift, not Space: Space gets you out, as it does of any seat. 2026-12-13, the owner:
	-- "you should be able to press space to hop out of your car".)
	ContextActionService:BindActionAtPriority("FreeCarHandbrake", function(_, state)
		held.handbrake = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return sink()
	end, true, PRIORITY, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonA)
	ContextActionService:BindActionAtPriority("FreeCarPedals", function(_, state, input)
		local v = if state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel
			then 0
			else math.clamp(input.Position.Z, 0, 1)
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			pedals.gas = v
		else
			pedals.brake = v
		end
		return sink()
	end, false, PRIORITY, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
	ContextActionService:BindActionAtPriority("FreeCarHorn", function(_, state)
		held.horn = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return sink()
	end, true, PRIORITY, Enum.KeyCode.H, Enum.KeyCode.ButtonY)
	ContextActionService:BindActionAtPriority("FreeCarLights", function(_, state)
		if state == Enum.UserInputState.Begin then
			pending.lights = true
		end
		return sink()
	end, true, PRIORITY, Enum.KeyCode.L, Enum.KeyCode.DPadDown)
	ContextActionService:BindActionAtPriority("FreeCarExit", function(_, state)
		if state == Enum.UserInputState.Begin then
			pending.exit = true
		end
		return sink()
	end, true, PRIORITY, Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("FreeCarHandbrake", "Brake")
	ContextActionService:SetTitle("FreeCarHorn", "Horn")
	ContextActionService:SetTitle("FreeCarLights", "Lights")
	ContextActionService:SetTitle("FreeCarExit", "Get out")
	ContextActionService:SetPosition("FreeCarHandbrake", UDim2.new(1, -110, 1, -110))
	ContextActionService:SetPosition("FreeCarHorn", UDim2.new(1, -190, 1, -80))
	ContextActionService:SetPosition("FreeCarLights", UDim2.new(1, -190, 1, -160))
	ContextActionService:SetPosition("FreeCarExit", UDim2.new(1, -110, 1, -190))
end

local function unbindControls()
	if not bound then
		return
	end
	bound = false
	for _, name in { "FreeCarHandbrake", "FreeCarPedals", "FreeCarHorn", "FreeCarLights", "FreeCarExit" } do
		ContextActionService:UnbindAction(name)
	end
	pedals.gas, pedals.brake = 0, 0
	held.handbrake, held.horn = false, false
	pending.lights, pending.exit = false, false
end

local function sendInput(driver: boolean, now: number)
	local locked = deps.Scares and deps.Scares.isCameraLocked() or false
	local throttle, steer = 0, 0
	local brake, horn = false, false
	if driver and not locked and not UserInputService:GetFocusedTextBox() then
		local mv = moveVector()
		throttle = -mv.Z
		steer = mv.X
		if math.abs(throttle) < 0.15 then
			throttle = keyAxis(KEYS_BACK, KEYS_FWD)
		end
		if math.abs(steer) < 0.15 then
			steer = keyAxis(KEYS_LEFT, KEYS_RIGHT)
		end
		local trig = pedals.gas - pedals.brake
		if math.abs(trig) > 0.05 then
			throttle = trig
		end
		throttle = math.clamp(math.floor(throttle * 20 + 0.5) / 20, -1, 1)
		steer = math.clamp(math.floor(steer * 20 + 0.5) / 20, -1, 1)
		brake = held.handbrake
		horn = held.horn
	end
	local exit = pending.exit and not locked
	local lights = pending.lights and driver and not locked
	pending.exit, pending.lights = false, false
	if not driver and not exit then
		return
	end
	local changed = throttle ~= lastSent.throttle
		or steer ~= lastSent.steer
		or brake ~= lastSent.brake
		or horn ~= lastSent.horn
		or exit
		or lights
	if not changed and (not driver or now - lastSent.at < SEND_EVERY) then
		return
	end
	payload.throttle, payload.steer, payload.brake, payload.horn = throttle, steer, brake, horn
	payload.lights, payload.exit = lights, exit
	Net.Request:FireServer("Drive", payload)
	lastSent.throttle, lastSent.steer, lastSent.brake, lastSent.horn = throttle, steer, brake, horn
	lastSent.at = now
end

-- The view ---------------------------------------------------------------------------------------

local cam = { valid = false, face = false, yaw = 0, pitch = 0, joltAt = -100, joltPower = 0, joltPitch = 0 }

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function jolt(power: number)
	-- (a fresh one replaces a weaker fading one)
	local t = os.clock() - cam.joltAt
	local left = cam.joltPower * math.exp(-t * 5)
	if power > left then
		cam.joltAt = os.clock()
		cam.joltPower = power
	end
end

-- A store model's shell that's solid from the inside (the armored SUV's: its body, with the roof
-- rack and the windows on it, drawn over the windscreen from in the cab: attr HideFromInside on
-- the part, set on the template) is hidden from whoever sits in it, in first person. Zoomed out:
-- the whole car again.
local hiddenShells: { BasePart } = {}
local hiddenIn: Model? = nil
local function insideShells(model: Model?)
	if model ~= hiddenIn then
		for _, p in hiddenShells do
			if p.Parent then
				p.LocalTransparencyModifier = 0
			end
		end
		table.clear(hiddenShells)
		hiddenIn = model
		if model then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") and d:GetAttribute("HideFromInside") == true then
					table.insert(hiddenShells, d)
				end
			end
		end
	end
	for _, p in hiddenShells do
		p.LocalTransparencyModifier = 1
	end
end

local function shellStep()
	local camera = workspace.CurrentCamera
	local _, model = mySeat()
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	local inside = model ~= nil
		and camera ~= nil
		and head ~= nil
		and (camera.CFrame.Position - head.Position).Magnitude < 1.5
	insideShells(if inside then model else nil)
end

local function cameraStep()
	local camera = workspace.CurrentCamera
	local _, model = mySeat()
	local root = model and model.PrimaryPart
	if not camera or not model or not root or (deps.Scares and deps.Scares.isCameraLocked()) then
		cam.valid = false
		return
	end
	local cf = root.CFrame
	local look = cf.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local pitch = math.asin(math.clamp(look.Y, -1, 1))
	local roll = math.asin(math.clamp(cf.RightVector.Y, -1, 1))
	local now = os.clock()
	-- Persistent: turn with the car (all of its yaw, half its pitch). The camera keeps whatever
	-- look direction it's left with, so these stick; mouse / stick look-around still works on top.
	local t = now - cam.joltAt
	local jp = cam.joltPower * math.exp(-t * 5) * math.sin(t * 26) * 0.07
	local c = camera.CFrame
	if cam.face then
		-- Just got in: look out through the windscreen (a little down at the road), not wherever
		-- you were looking when you sat down.
		cam.face = false
		c = CFrame.lookAt(c.Position, c.Position + look - cf.UpVector * 0.12)
	elseif cam.valid then
		local dYaw = wrap(yaw - cam.yaw)
		local dPitch = (pitch - cam.pitch) * 0.5 + (jp - cam.joltPitch)
		local rot = CFrame.Angles(0, dYaw, 0) * c.Rotation
		rot = CFrame.fromAxisAngle(rot.RightVector, dPitch) * rot
		c = CFrame.new(c.Position) * rot
	end
	cam.yaw, cam.pitch, cam.joltPitch, cam.valid = yaw, pitch, jp, true
	-- Per frame only (they don't stick): a lean with the body, the road through the seat, the jolt.
	local speed = velOf(model).Magnitude
	local rough = model:GetAttribute("Rough") or 0.3
	local shake = rough * math.clamp(speed / 40, 0, 1)
	local n = now * (6 + speed * 0.18)
	local bobY = math.noise(n, 1.3) * 0.05 * shake
	local bobRoll = math.noise(n, 7.1) * 0.006 * shake
	local jr = cam.joltPower * math.exp(-t * 5) * math.sin(t * 21) * 0.035
	local jy = cam.joltPower * math.exp(-t * 6) * math.sin(t * 18) * -0.22
	camera.CFrame = c * CFrame.Angles(0, 0, roll * 0.6 + bobRoll + jr) + Vector3.new(0, bobY + jy, 0)
end

-- The speedo ---------------------------------------------------------------------------------------

local hud: { [string]: any } = {}

local function buildHud()
	local gui = Theme.screen("FreeCarHUD", 6)
	local touch = Theme.isTouch()
	local panel = Theme.panel({
		Name = "Speedo",
		AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(1, 1),
		Position = if touch then UDim2.new(1, -16, 0, 70) else UDim2.new(1, -24, 1, -24),
		Size = UDim2.fromOffset(if touch then 236 else 300, 104),
		Visible = false,
		Parent = gui,
	})
	local speed = Theme.label({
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
	local fuelBack = Theme.new("Frame", {
		Name = "Fuel",
		Position = UDim2.fromOffset(14, 58),
		Size = UDim2.new(1, -28, 0, 6),
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		Parent = panel,
	})
	Theme.corner(fuelBack, 3)
	local fuelFill = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Battery,
		BorderSizePixel = 0,
		Parent = fuelBack,
	})
	Theme.corner(fuelFill, 3)
	local status = Theme.label({
		Name = "Status",
		Position = UDim2.fromOffset(14, 66),
		Size = UDim2.new(1, -28, 0, 18),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
		Parent = panel,
	})
	local hint = Theme.label({
		Name = "Hint",
		Position = UDim2.fromOffset(14, 84),
		Size = UDim2.new(1, -28, 0, 16),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "",
		Parent = panel,
	})
	-- The engine's health (a car that wears: CarHP 0..1), top right.
	local engineLabel = Theme.label({
		Name = "EngineLabel",
		Position = UDim2.fromOffset(196, 14),
		Size = UDim2.new(1, -210, 0, 16),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Colors.Muted,
		Text = "ENGINE",
		Visible = false,
		Parent = panel,
	})
	local engineBack = Theme.new("Frame", {
		Name = "Engine",
		Position = UDim2.fromOffset(196, 32),
		Size = UDim2.new(1, -210, 0, 6),
		BackgroundColor3 = Theme.Colors.PanelLight,
		BorderSizePixel = 0,
		Visible = false,
		Parent = panel,
	})
	Theme.corner(engineBack, 3)
	local engineFill = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Colors.Battery,
		BorderSizePixel = 0,
		Parent = engineBack,
	})
	Theme.corner(engineFill, 3)
	hud.gui, hud.panel, hud.speed, hud.fuel, hud.status, hud.hint = gui, panel, speed, fuelFill, status, hint
	hud.engineLabel, hud.engineBack, hud.engine = engineLabel, engineBack, engineFill
	hud.touch = touch
end

local function updateHud(model: Model?, seatIndex: number)
	local panel = hud.panel
	if not panel then
		return
	end
	local root = model and model.PrimaryPart
	local show = model ~= nil and root ~= nil and not (deps.Scares and deps.Scares.isCameraLocked())
	panel.Visible = show
	if not show or not model or not root then
		return
	end
	hud.speed.Text = tostring(math.floor(velOf(model).Magnitude * Vehicles.SpeedScale + 0.5))
	local fuel = model:GetAttribute("Fuel") or 1
	hud.fuel.Size = UDim2.fromScale(math.clamp(fuel, 0, 1), 1)
	hud.fuel.BackgroundColor3 = if fuel < 0.15 then Theme.Colors.BatteryLow else Theme.Colors.Battery
	local hp = model:GetAttribute("CarHP")
	local wears = typeof(hp) == "number"
	hud.engineLabel.Visible = wears
	hud.engineBack.Visible = wears
	if wears then
		hud.engine.Size = UDim2.fromScale(math.clamp(hp, 0, 1), 1)
		hud.engine.BackgroundColor3 = if hp < 0.35 then Theme.Colors.BatteryLow else Theme.Colors.Battery
	end
	local driver = seatIndex == 1
	local status
	if model:GetAttribute("Sinking") == true then
		status = "Water's coming in. GET OUT."
	elseif model:GetAttribute("Wrecked") == true then
		status = "The engine's dead"
	elseif model:GetAttribute("Engine") ~= true then
		status = if driver then "Engine off · W to start it" else "Engine off"
	elseif fuel < 0.15 then
		status = "Running on fumes"
	elseif wears and hp < 0.35 then
		status = "Smoke from under the bonnet"
	else
		status = if model:GetAttribute("Lights") == true then "Headlights on: you can be seen" else "Lights off"
	end
	hud.status.Text = status
	local pad = UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled
	hud.hint.Text = if hud.touch
		then ""
		elseif not driver then (if pad then "X get out" else "E get out")
		elseif pad then "RT/LT drive · A handbrake · Down lights · Y horn · X out"
		else "SHIFT handbrake · L lights · H horn · SPACE / E out"
end

-- Inside / outside ---------------------------------------------------------------------------------

local inside: Model? = nil
local savedPrompts: number? = nil
local tint: ColorCorrectionEffect? = nil

-- From inside, the tinted glass (dark Glass at ~0.7) would black out a night road: see through it
-- on this screen only (everyone outside still sees the tint).
--
-- 2026-12-14, the owner: "when i get in a car, the outside gets a little darker, it's weird".
-- Two things did it. Only parts of the material Glass were cleared, and that is one car's
-- windows (the family car's): the pickups', the SUV's, the minivan's and the sedan's are dark
-- plastic or metal panes at 0.5 to 0.6 (named glass, Glass, LF_door_glass...), so from the wheel
-- you looked at the road through a half-dark pane. And what was cleared kept a fifth of its
-- tint. Now every window pane of the car you sit in is gone on your own screen: the street out
-- of the windscreen is the street you see standing next to the car. SEE_OUT_CLEAR = false: the
-- old rule and the old 0.8.
local SEE_OUT_CLEAR = true
local function isPane(d: BasePart): boolean
	if math.max(d.Size.X, d.Size.Y, d.Size.Z) < 3 then
		return false -- (the lenses and the dash glow flip between Glass and Neon: big glass only)
	end
	if d.Material == Enum.Material.Glass then
		return true
	end
	if not SEE_OUT_CLEAR or d.Transparency < 0.2 or d.Transparency >= 1 then
		return false
	end
	local name = string.lower(d.Name)
	if not (string.find(name, "glass", 1, true) or string.find(name, "window", 1, true)) then
		return false
	end
	-- (not a lamp's cover: light_glass, light_tail_glass, bumper_glass)
	return not (string.find(name, "light", 1, true) or string.find(name, "bumper", 1, true))
end
local function clearGlass(model: Model?, on: boolean)
	if not model then
		return
	end
	local clear = if SEE_OUT_CLEAR then 1 else 0.8
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and isPane(d) then
			d.LocalTransparencyModifier = if on then clear else 0
		end
	end
end

local function setInside(model: Model?)
	if model == inside then
		return
	end
	clearGlass(inside, false)
	clearGlass(model, true)
	inside = model
	cam.valid = false
	cam.face = model ~= nil
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if model then
		bindControls()
		if h then
			h:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		end
		-- No other prompt while you're in (a locker's, a pickup's): they'd teleport you out of it.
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
	end
end

local function updateTint(model: Model?)
	local under = model ~= nil and model:GetAttribute("Sinking") == true
	if under and not tint then
		local camera = workspace.CurrentCamera
		if camera then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "FreeCarUnderwater"
			cc.TintColor = Color3.fromRGB(130, 170, 175)
			cc.Brightness = -0.12
			cc.Contrast = -0.1
			cc.Saturation = -0.3
			cc.Parent = camera
			tint = cc
		end
	elseif not under and tint then
		tint:Destroy()
		tint = nil
	end
end

-- Events from the server ------------------------------------------------------------------------------

local function onEvent(sub: string, model: Model?, a: any, b: any, d: any)
	if typeof(model) ~= "Instance" then
		return
	end
	local root = model.PrimaryPart
	local mine = inside == model
	local v = views[model]
	if sub == "Crash" then
		local speed = tonumber(b) or 20
		-- (`d`: a share of the volume, into something light: Shared.Vehicles.Wreck.LightCrash.)
		local vol = math.clamp(speed / 40, 0.4, 1.3) * (if typeof(d) == "number" then d else 1)
		vol *= model:GetAttribute("SoundVol") or 1 -- (a moped's: Career/Moped)
		vol *= Vehicles.Wreck.CrashVol -- (Shared.Vehicles' CRASH_HALF: "50% quieter")
		oneShot("Crash", if typeof(a) == "Vector3" then a else root, vol, 1, 350)
		if mine then
			jolt(math.clamp(speed / 35, 0.3, 1.2))
		end
	elseif sub == "Scrape" then
		local s = tonumber(a) or 4
		local vol = math.clamp(s / 20, 0.2, 0.8) * (if typeof(b) == "number" then b else 1) -- (`b`: as a crash's `d`)
		vol *= Vehicles.Wreck.CrashVol -- (CRASH_HALF)
		oneShot("Bump", root, vol, 0.9 + math.random() * 0.2)
		if mine then
			jolt(math.clamp(s / 60, 0.05, 0.25))
		end
	elseif sub == "Land" then
		local s = tonumber(a) or 12
		oneShot("Land", root, math.clamp(s / 30, 0.3, 1.1) * (model:GetAttribute("SoundVol") or 1))
		if mine then
			jolt(if s > Vehicles.Car.LandHard then math.clamp(s / 40, 0.5, 1) else math.clamp(s / 60, 0.1, 0.35))
		end
	elseif sub == "Splash" then
		local at = if typeof(a) == "Vector3" then a elseif root then root.Position else nil
		if at then
			local deep = d == true
			oneShot(if deep then "Splash" else "SplashSmall", at, if deep then 1.3 else 0.8, 1, 300)
			splashFx(at, deep)
			if mine and deep then
				jolt(0.8)
			end
		end
	elseif sub == "Door" then
		if model:GetAttribute("SoundVol") == nil then -- (a moped has no door to shut: Career/Moped)
			oneShot("Door", if typeof(a) == "Vector3" then a else root, 0.7)
		end
	elseif sub == "Start" then
		if v and root then
			if v.startClip then
				v.startClip:Destroy()
			end
			v.startClip = oneShot("Start", root, 1.1, 1, 400)
			v.startAt = os.clock()
		end
	elseif sub == "CrankFail" then
		oneShot("CrankFail", root, 1, 1, 300)
	elseif sub == "Stall" then
		oneShot("CrankFail", root, 0.8, 0.9, 250)
	elseif sub == "Thud" then
		oneShot("Thud", if typeof(a) == "Vector3" then a else root, 1)
		if mine then
			jolt(0.25)
		end
	elseif sub == "Rattle" then
		oneShot("Rattle", if typeof(a) == "Vector3" then a else root, 0.9)
	end
end

-- Init -------------------------------------------------------------------------------------------------

function FreeCar.init(ctx: { [string]: any }?)
	deps = ctx or {}
	buildHud()
	for _, m in CollectionService:GetTagged(TAG) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	Net.Event.OnClientEvent:Connect(function(kind: string, sub: any, model: any, a: any, b: any, d: any)
		if kind == "FreeCar" and typeof(sub) == "string" then
			onEvent(sub, model, a, b, d)
		end
	end)
	player.CharacterAdded:Connect(function()
		setInside(nil)
	end)

	RunService.Stepped:Connect(function(_, dt)
		local now = os.clock()
		local _, model, idx = mySeat()
		setInside(model)
		if model then
			local driver = idx == 1
			if driver ~= wasDriver then
				wasDriver = driver
				lastSent.at = 0
			end
			sendInput(driver, now)
		else
			wasDriver = false
		end
		updateHud(model, idx)
		updateTint(model)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		for m, v in views do
			local root = m.PrimaryPart
			if not root or not m.Parent then
				continue
			end
			measure(v, root, now)
			local dist = (root.Position - eye).Magnitude
			if dist > EARSHOT then
				if v.loops then
					dropSounds(v)
				end
				continue
			end
			updateWheels(v, root, dt, dist < WHEEL_RAYS)
			updateSound(v, root, now, m == model)
		end
	end)
	RunService:BindToRenderStep("FreeCarView", Enum.RenderPriority.Camera.Value + 3, cameraStep)
	RunService:BindToRenderStep("FreeCarShell", Enum.RenderPriority.Camera.Value + 4, shellStep)
end

return FreeCar
