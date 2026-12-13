-- ModuleScript → Client.CarHealth
-- A car's health, over its roof, while it's being hurt (2026-12-13, the owner: "when i shoot at
-- cars, i dont see an hp bar on top of a lot of them, so i dont know how close i am to exploding
-- them"). Any model tagged FreeCar, CareerPoliceCar or CareerPump that carries the attribute CarHP (0..1 of
-- its health: server Vehicles/FreeCar's `hurt` for a car that wears, Career/Cops' `carHurt` for
-- the police's): each time it drops, a bar shows over that car for SHOW seconds, green down to
-- red, and then goes. Nothing over a car that's whole and let be; gone with the car, or a moment
-- after it's wrecked. Yours from the driver's seat as well as everyone else's.
-- To take it out: this file and its line in Main.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CarHealth = {}

-- (A gas pump takes a few rounds too: Career/Pumps. So does a rusty old car: Career/Wrecks.)
local TAGS = { "FreeCar", "CareerPoliceCar", "CareerPump", "CareerOldCar" }
local ATTR = "CarHP"
local SHOW = 6 -- seconds a bar stays after the last blow
local GONE = 1.5 -- ...after the one that wrecked it
local RANGE = 260 -- studs it can be seen from
local WIDTH, HEIGHT = 120, 10 -- pixels
local FULL = Color3.fromRGB(96, 200, 110)
local HALF = Color3.fromRGB(232, 190, 72)
local LOW = Color3.fromRGB(214, 62, 52)

type Bar = { gui: BillboardGui, fill: Frame, hideAt: number }

local player = Players.LocalPlayer
local bars: { [Instance]: Bar } = {}
local last: { [Instance]: number } = {}
local watching: { [Instance]: RBXScriptConnection } = {}
local inited = false

local function colorOf(k: number): Color3
	if k >= 0.5 then
		return HALF:Lerp(FULL, (k - 0.5) * 2)
	end
	return LOW:Lerp(HALF, k * 2)
end

local function drop(model: Instance)
	local b = bars[model]
	if b then
		bars[model] = nil
		b.gui:Destroy()
	end
end

local function build(model: Model): Bar?
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return nil
	end
	local cf, size = model:GetBoundingBox()
	local gui = Instance.new("BillboardGui")
	gui.Name = "CarHealth"
	gui.Adornee = part
	gui.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	-- (Over the roof, wherever its main part sits in it.)
	gui.StudsOffsetWorldSpace = Vector3.new(0, cf.Position.Y + size.Y / 2 - part.Position.Y + 1.4, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = RANGE
	gui.ResetOnSpawn = false
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(12, 10, 12)
	back.BackgroundTransparency = 0.3
	back.BorderSizePixel = 0
	back.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(0, 0, 0)
	stroke.Transparency = 0.2
	stroke.Thickness = 1
	stroke.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Position = UDim2.fromOffset(1, 1)
	fill.Size = UDim2.new(1, -2, 1, -2)
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, fill = fill, hideAt = 0 }
end

local function show(model: Model, hp: number)
	local b = bars[model]
	if not b then
		b = build(model)
		if not b then
			return
		end
		bars[model] = b
	end
	local k = math.clamp(hp, 0, 1)
	b.fill.Size = UDim2.new(k, if k > 0 then -2 else 0, 1, -2)
	b.fill.BackgroundColor3 = colorOf(k)
	b.hideAt = os.clock() + (if k <= 0 then GONE else SHOW)
end

local function changed(model: Model)
	local hp = model:GetAttribute(ATTR)
	if typeof(hp) ~= "number" then
		last[model] = nil
		drop(model)
		return
	end
	local was = last[model] or 1
	last[model] = hp
	-- (Hurt: there it is. Mended while it's up: it says so.)
	if hp < was - 1e-4 or bars[model] then
		show(model, hp)
	end
end

local function watch(inst: Instance)
	if watching[inst] or not inst:IsA("Model") then
		return
	end
	local hp = inst:GetAttribute(ATTR)
	last[inst] = if typeof(hp) == "number" then hp else nil
	watching[inst] = inst:GetAttributeChangedSignal(ATTR):Connect(function()
		changed(inst)
	end)
end

local function unwatch(inst: Instance)
	local c = watching[inst]
	if c then
		c:Disconnect()
		watching[inst] = nil
	end
	last[inst] = nil
	drop(inst)
end

function CarHealth.init()
	if inited then
		return
	end
	inited = true
	for _, tag in TAGS do
		for _, inst in CollectionService:GetTagged(tag) do
			watch(inst)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
			for _, other in TAGS do
				if other ~= tag and CollectionService:HasTag(inst, other) then
					return -- (still a car by its other tag)
				end
			end
			unwatch(inst)
		end)
	end
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local t = os.clock()
		for model, b in bars do
			if not model:IsDescendantOf(workspace) or t >= b.hideAt then
				drop(model)
			end
		end
	end)
end

return CarHealth
