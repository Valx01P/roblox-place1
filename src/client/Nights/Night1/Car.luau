-- ModuleScript → Client.Nights.Night1.Car
-- The family car, client side (the server drives it: Server.Nights.Night1.Car):
--   • the driver's throttle: W / S, a gamepad stick or the touch thumbstick → "Drive" requests
--   • no jumping out once it's moving (the "Riding" attribute)
--   • the outside prompts only from outside, the key and the glovebox only from a seat (updateSeated)
--   • its sound: the start, an idle loop that climbs with speed, the tyres on the road
--   • the wheels turning (local Motor6D transforms on the server-built tyre joints)

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Car = {}

local WHEEL_RADIUS = 1.3
local TOP_SPEED = 58
local START_TO_IDLE = 2.6 -- seconds into the start clip when the idle loop takes over

local player = Players.LocalPlayer
local Audio: any
local car: Model? = nil
local root: BasePart? = nil
local motors: { Motor6D } = {}
local idle: Sound? = nil
local road: Sound? = nil
local startClip: Sound? = nil
local runningSince = 0
local spin = 0
local sent = 0
local controls: any = nil
local blocked = false

local function findCar(): Model?
	local map = workspace:FindFirstChild("Map")
	local found = map and map:FindFirstChild("FamilyCar", true)
	return if found and found:IsA("Model") then found else nil
end

local function bind(model: Model)
	car = model
	root = model.PrimaryPart
	table.clear(motors)
	local function found(d: Instance)
		if d:IsA("Motor6D") and d.Name == "Spin" then
			table.insert(motors, d)
		end
	end
	for _, d in model:GetDescendants() do
		found(d)
	end
	model.DescendantAdded:Connect(found)
end

local function inCar(): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local s = h and h.SeatPart
	return s ~= nil and car ~= nil and s:IsDescendantOf(car)
end

local function input(): number
	-- The control module's move vector covers keyboard, gamepad and touch alike.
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

local function setVolume(s: Sound?, v: number)
	if not s then
		return
	end
	s.Volume = v
	if v <= 0.01 and s.IsPlaying then
		s:Pause()
	elseif v > 0.01 and not s.IsPlaying then
		s:Resume()
	end
end

local function engineChanged()
	local model = car
	if not model or not root then
		return
	end
	local running = model:GetAttribute("Engine") == "Running"
	if running then
		if not idle then
			idle = Audio.loopAt("N1CarIdle", root, { Volume = 0, RollOffMaxDistance = 220, RollOffMinDistance = 12 })
			road = Audio.loopAt("N1CarRoad", root, { Volume = 0, RollOffMaxDistance = 160, RollOffMinDistance = 10 })
		end
		-- (Joining with it already running: straight to the idle.)
		local fresh = os.clock() - runningSince > 30
		runningSince = os.clock() - (if fresh then 0 else START_TO_IDLE)
		if fresh then
			startClip = Audio.playAt("N1CarStart", root, { Volume = 1.1, RollOffMaxDistance = 400 })
		end
	else
		for _, s in { idle, road, startClip } do
			if s then
				s:Destroy()
			end
		end
		idle, road, startClip = nil, nil, nil
		runningSince = 0
	end
end

local function setJumpBlock(on: boolean)
	if on == blocked then
		return
	end
	blocked = on
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if h then
		h:SetStateEnabled(Enum.HumanoidStateType.Jumping, not on)
	end
	if on then
		ContextActionService:BindActionAtPriority("GigglesStayInCar", function()
			return Enum.ContextActionResult.Sink
		end, false, 3500, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	else
		ContextActionService:UnbindAction("GigglesStayInCar")
	end
end

-- Sitting in it ------------------------------------------------------------------------------------
-- The prompts round the outside (a door's "Get in", the bonnet, the tyre, the boot...) are for
-- whoever's out there, and the key and the glovebox for whoever's sitting in it: each is out of
-- reach on this screen from the other place (their reach is 0 here only: the server never changes
-- it after it makes them; it checks the seat itself too). Getting out is SPACE, as jumping out of
-- any seat: no prompt for it.
local OUTSIDE = { "DriverDoor", "PassengerDoor", "EngineSpot", "TyreSpot", "BatterySpot", "FuelSpot", "TrunkSpot" }
local INSIDE = { "IgnitionSpot", "GloveboxSpot" }
local placed: { [ProximityPrompt]: boolean } = {} -- prompt → true if it's for sitting in the car
local reach: { [ProximityPrompt]: number } = {}

local function findPrompts()
	table.clear(placed)
	local model = car
	if not model then
		return
	end
	for _, list in { OUTSIDE, INSIDE } do
		for _, name in list do
			local spot = model:FindFirstChild(name)
			for _, p in if spot then spot:GetChildren() else {} do
				if p:IsA("ProximityPrompt") then
					placed[p] = list == INSIDE
				end
			end
		end
	end
end

local function updateSeated()
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local s = if h and h.Health > 0 then h.SeatPart else nil
	local seated = s ~= nil and car ~= nil and s:IsDescendantOf(car)
	for p, forSeat in placed do
		local away = seated ~= forSeat
		if away and reach[p] == nil then
			reach[p] = p.MaxActivationDistance
			p.MaxActivationDistance = 0
		elseif not away and reach[p] ~= nil then
			p.MaxActivationDistance = reach[p]
			reach[p] = nil
		end
	end
end

function Car.init(audio)
	Audio = audio
	task.spawn(function()
		while not car do
			local found = findCar()
			if found then
				bind(found)
				findPrompts()
				found.DescendantAdded:Connect(function(d)
					if d:IsA("ProximityPrompt") then
						findPrompts()
					end
				end)
				found:GetAttributeChangedSignal("Engine"):Connect(engineChanged)
				engineChanged()
				break
			end
			task.wait(2)
		end
	end)
	player:GetAttributeChangedSignal("Riding"):Connect(function()
		setJumpBlock(player:GetAttribute("Riding") == true)
	end)
	player.CharacterAdded:Connect(function()
		blocked = false
		ContextActionService:UnbindAction("GigglesStayInCar")
	end)

	RunService.Stepped:Connect(function(_, dt)
		local r = root
		if not car or not r then
			return
		end
		updateSeated()
		-- The throttle while you're in it (W at the wheel also turns the key).
		local want = if inCar() then input() else 0
		if want ~= sent then
			sent = want
			Net.Request:FireServer("Drive", want)
		end
		-- Wheels and sound follow the car's (replicated) speed.
		local vel = if r.Anchored then Vector3.zero else r.AssemblyLinearVelocity
		local forward = vel:Dot(r.CFrame.LookVector)
		local speed = math.abs(forward)
		spin = (spin + forward / WHEEL_RADIUS * dt) % (math.pi * 2)
		for _, m in motors do
			m.Transform = CFrame.Angles(-spin, 0, 0)
		end

		if idle then
			local k = math.clamp(speed / TOP_SPEED, 0, 1)
			local since = os.clock() - runningSince
			local fadeIn = math.clamp((since - START_TO_IDLE) / 1.5, 0, 1)
			setVolume(idle, (0.55 + 0.35 * k) * fadeIn)
			idle.PlaybackSpeed = 0.92 + 0.6 * k
			setVolume(road, 0.7 * math.clamp(speed / 30, 0, 1))
			if road then
				road.PlaybackSpeed = 0.8 + 0.4 * k
			end
			local clip = startClip
			if clip and since > START_TO_IDLE then
				clip.Volume = math.max(0, 1.1 * (1 - (since - START_TO_IDLE) / 1.5))
				if clip.Volume <= 0 then
					clip:Destroy()
					startClip = nil
				end
			end
		end
	end)
end

return Car
