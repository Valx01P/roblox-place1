-- ModuleScript → Client.Nights.Career.Helicopter
-- The police helicopter, client side (server Career/Helicopter, which builds it, flies it and says
-- what it does). 2026-12-14, the owner: "a police helicopter that will shine a light on you".
-- Every frame, for each one in the air (tag CareerPoliceHeli): its rotors turn (the body's
-- RotorSpin and TailSpin joints), its lamp swings onto whoever its light is on (the Gimbal joint,
-- toward the model's Target), and the light itself is put where it falls: `Spot`, the beam's far
-- end, on the first solid thing between the lamp and them (a roof, when they're indoors), and
-- `LightHead`, the SpotLight that casts the shadows, HEAD_REACH studs back up the beam from
-- there (a light reaches 60 studs; the helicopter flies higher than that). The fin's strobe and
-- the belly's beacon blink. Hit for the last time (attr Down) the rotors run down as it falls.
-- None of it is seen by the server or matters to the game: with this file gone the helicopter
-- still flies, and its light steps to its place ten times a second.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local TAG = "CareerPoliceHeli"
local ROTOR = 34 -- rad/s (five and a half turns a second: the disc is the blur of them)
local TAIL = 70
local HEAD_REACH = 46 -- studs up the beam from where it lands that the light's head rides
local SWING = 7 -- (how fast the lamp comes onto a new place: 1/s)

local Heli = {}

type Craft = {
	model: Model,
	root: BasePart?,
	rotor: Motor6D?,
	tail: Motor6D?,
	gimbal: Motor6D?,
	rotor0: CFrame,
	tail0: CFrame,
	mount: Vector3,
	head: BasePart?,
	spot: BasePart?,
	target: ObjectValue?,
	strobe: BasePart?,
	beacon: BasePart?,
	turn: number, -- (the rotor's angle, in seconds at full speed)
	speed: number, -- (1: full; running down to 0 once it's hit for the last time)
	aim: Vector3?,
}

local crafts: { [Model]: Craft } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function track(m: Instance)
	if not m:IsA("Model") or crafts[m] then
		return
	end
	crafts[m] = {
		model = m,
		root = nil,
		rotor = nil,
		tail = nil,
		gimbal = nil,
		rotor0 = CFrame.identity,
		tail0 = CFrame.identity,
		mount = Vector3.zero,
		head = nil,
		spot = nil,
		target = nil,
		strobe = nil,
		beacon = nil,
		turn = 0,
		speed = 1,
		aim = nil,
	}
end

-- (Its parts come a beat after it: looked for till they're all here.)
local function resolve(c: Craft): boolean
	if c.root and c.rotor and c.tail and c.gimbal and c.head and c.spot then
		return true
	end
	local m = c.model
	local root = m:FindFirstChild("Body")
	if not root or not root:IsA("BasePart") then
		return false
	end
	c.root = root
	local function joint(name: string): Motor6D?
		local j = root:FindFirstChild(name)
		return if j and j:IsA("Motor6D") then j else nil
	end
	if not c.rotor then
		c.rotor = joint("RotorSpin")
		if c.rotor then
			c.rotor0 = c.rotor.C0
		end
	end
	if not c.tail then
		c.tail = joint("TailSpin")
		if c.tail then
			c.tail0 = c.tail.C0
		end
	end
	if not c.gimbal then
		c.gimbal = joint("Gimbal")
		if c.gimbal then
			c.mount = c.gimbal.C0.Position
		end
	end
	local function loose(name: string): BasePart?
		local p = m:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p else nil
	end
	c.head = c.head or loose("LightHead")
	c.spot = c.spot or loose("Spot")
	c.strobe = c.strobe or loose("Strobe")
	c.beacon = c.beacon or loose("Beacon")
	local value = m:FindFirstChild("Target")
	c.target = if value and value:IsA("ObjectValue") then value else nil
	return c.rotor ~= nil and c.tail ~= nil and c.gimbal ~= nil and c.head ~= nil and c.spot ~= nil
end

local function blink(p: BasePart?, on: boolean)
	if not p then
		return
	end
	p.Transparency = if on then 0 else 0.7
	local l = p:FindFirstChildOfClass("PointLight")
	if l then
		l.Enabled = on
	end
end

local function update(dt: number)
	local now = os.clock()
	for m, c in crafts do
		if not m.Parent then
			crafts[m] = nil
			continue
		end
		if not resolve(c) then
			continue
		end
		local root = c.root :: BasePart
		local down = m:GetAttribute("Down") == true
		c.speed = if down then math.max(0, c.speed - dt * 0.3) else 1
		c.turn += dt * c.speed
		local rotor, tail, gimbal = c.rotor :: Motor6D, c.tail :: Motor6D, c.gimbal :: Motor6D
		rotor.C0 = c.rotor0 * CFrame.Angles(c.turn * ROTOR, 0, 0)
		tail.C0 = c.tail0 * CFrame.Angles(c.turn * TAIL, 0, 0)
		blink(c.strobe, not down and now % 1.1 < 0.09)
		blink(c.beacon, not down and now % 1 < 0.5)
		if down then
			continue
		end
		-- The lamp, onto them (or ahead and down, with nobody to light).
		local from = root.CFrame * c.mount
		local to = from + root.CFrame.LookVector * 30 - Vector3.new(0, 40, 0)
		local onto = c.target and c.target.Value
		if onto and onto:IsA("BasePart") and onto.Parent then
			to = onto.Position - Vector3.new(0, 2.5, 0)
		end
		local aim = c.aim or to
		aim = aim:Lerp(to, 1 - math.exp(-dt * SWING))
		c.aim = aim
		local off = aim - from
		if off.Magnitude < 1 then
			continue
		end
		local dir = off.Unit
		gimbal.C0 = root.CFrame:ToObjectSpace(CFrame.lookAt(from, aim))
		-- Where it falls: the first solid thing on the way (past every body).
		local ignore: { Instance } = { m }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(ignore, p.Character)
			end
		end
		params.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, off + dir * 4, params)
		local lands = if hit then hit.Position else aim
		local head, spot = c.head :: BasePart, c.spot :: BasePart
		head.CFrame = CFrame.lookAt(lands - dir * math.min((lands - from).Magnitude, HEAD_REACH), lands)
		spot.CFrame = CFrame.new(lands)
	end
end

function Heli.init(_ctx: any)
	for _, m in CollectionService:GetTagged(TAG) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(track)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(m: Instance)
		if m:IsA("Model") then
			crafts[m] = nil
		end
	end)
	RunService.RenderStepped:Connect(update)
end

return Heli
