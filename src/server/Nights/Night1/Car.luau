-- ModuleScript → ServerScriptService.Server.Nights.Night1.Car
-- Night 1's other way out: fix the family car and drive it away.
--   • the night starts IN it (Car.boardAll): nose-first against a tree, the radio still playing.
--     The driver's first try at the key fails, and you get out to look at it
--   • what the crash broke is rolled each round (CarDamages: 1 Easy · 2 Normal · 3 Hard) out of a
--     FLAT front tyre (the spare's in the boot, the jack isn't), a snapped FAN BELT (it smoked
--     out), an empty TANK and a flat BATTERY (no lights, no radio, the starter just clicks).
--     You find out by looking: the bonnet, the tyres, the fuel needle
--   • the JACK lies on the floor of the yard's maintenance shed (Pike's keys); the FAN BELT hangs
--     on a nail in the boiler room (the boiler key): behind the same doors the phone route opens.
--     A GAS CAN is in one of the old buses at the bus yard, a camper's spare BATTERY at the
--     campsite (Night1's fillRound puts them in containers there)
--   • fitting them: hold E at the tyre with the jack, at the bonnet with the belt, at the fuel cap
--     with the can. Two of you can do one each at once; all of it is heard
--   • starting it: from the driver's seat (hold W, or the key), and LOUD. the monster hears it. It dies once
--     or twice before it catches
--   • the ride: everyone gets in (four seats), the driver holds W. The car waits for the others
--     (RIDE_GRACE seconds) unless everyone alive is aboard. The server drives it along a fixed
--     path (back out of the trees, up the trail, east along the road) and owns its physics, so
--     everyone sees it move smoothly; whoever's still in it far enough down the road ESCAPES.
-- Night1 (init.luau) calls build / reset / stop / onPlayerDied / onRequest / gates and reads
-- sideText / sideWhere for the HUD.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Car = {}

local RIDE_GRACE = 20 -- seconds the car waits for everyone once it's running
local TYRE_HOLD = 5.5
local BELT_HOLD = 4
local FUEL_HOLD = 4.5
local BATTERY_HOLD = 5
local TRY_NOISE = 110 -- a dead engine turning over (the real start is CRANK_NOISE)
local CRANK_HOLD = 1.2
local CRANK_NOISE = 9999 -- (the monster is told directly too)
local IDLE_NOISE = 60
local WORK_NOISE = 32 -- (jacking, fitting: it carries a bit)
local DONE_NOISE = 75 -- the wheel brace on the last nut, the bonnet slammed shut
local RIDE_GROUP = "Ride"
-- Driving (studs, seconds).
local DS = 1 -- path sample spacing
local ACCEL = 13
local COAST = 6
local BRAKE = 28
local PLAN_BRAKE = 16 -- what the speed plan assumes for curves ahead
local LATERAL = 13 -- cornering limit
local MAX_REVERSE = 7
local MAX_TRAIL = 24
local MAX_ROAD = 58
local ESCAPE_BEFORE_END = 170
-- The way out: back out from the tree, swinging the tail west (B is relative to the parked car),
-- then forward up the trail to the road and east along the eastbound lane.
local REVERSE_TO = Vector3.new(-9, 0, 9)
local ROUTE = {
	Vector3.new(-190, 0, -291),
	Vector3.new(-185, 0, -252),
	Vector3.new(-177, 0, -215),
	Vector3.new(-170, 0, -191),
	Vector3.new(-163, 0, -178),
	Vector3.new(-149, 0, -171.5),
	Vector3.new(-120, 0, -171),
	Vector3.new(-40, 0, -171),
	Vector3.new(100, 0, -171),
	Vector3.new(250, 0, -171),
	Vector3.new(420, 0, -171),
	Vector3.new(600, 0, -171),
}
local BELT_FALLBACK = CFrame.new(-119.3, 5.9, -52) * CFrame.Angles(0, math.rad(90), 0)

local Game
local info: { [string]: any }? = nil
local hideSpot: any = nil -- (the back of the wagon: see carHide)
local token = 0
local DAMAGES = { "tyre", "belt", "fuel", "battery" }
local repaired = { tyre = false, belt = false, fuel = false, battery = false }
local needs = { tyre = true, belt = true, fuel = false, battery = false } -- what this round's crash broke
-- Each fault: the part that fixes it, how the HUD names it, where it is, and what's done.
local PARTS = {
	tyre = { item = "Jack", name = "jack", where = "maintenance shed", done = "tire done" },
	belt = { item = "FanBelt", name = "fan belt", where = "boiler room", done = "belt done" },
	fuel = { item = "GasCan", name = "gas can", where = "bus yard", done = "tank done" },
	battery = { item = "CarBattery", name = "battery", where = "campsite", done = "battery done" },
}
local inspected = { bonnet = false, tyres = false, fuel = false }
-- Turning the key before it's fixed: how it fails is a clue (and it never says it twice running).
local TRY_LINES = {
	battery = {
		"Click. Click. Not even the dash lights. Dead BATTERY.",
		"The key turns. Nothing. Not one light. Dead BATTERY.",
		"Click... click... The dash stays black. Flat BATTERY.",
	},
	fuel = {
		"It turns over but won't catch. Needle on E: the tank's EMPTY.",
		"Rrr-rrr-rrr... nothing. The needle won't leave E. The TANK's EMPTY.",
		"It cranks and cranks. Gas stink everywhere. The TANK's empty.",
	},
	belt = {
		"It catches! Then the hood SHRIEKS, smoke pours out, and it dies.",
		"It roars, screams under the hood, and chokes out in smoke.",
		"It starts, rattling. Smoke boils out of the hood. You kill it.",
	},
	tyre = {
		"It starts! But it slumps and drags left. A TIRE's gone.",
		"The engine's fine. The car limps sideways on a FLAT.",
	},
	none = { "It catches, shudders... and dies." },
}
local engine = "Off" -- Off | Running | Gone
local cranking = false
local cranks, needCranks = 0, 1
local startedAt = 0
local riding = false
local finished = false
local throttle: { [Player]: number } = {}
local riders: { [Player]: Seat } = {}
local lastWait: { [Player]: number } = {}
local pickups: { [string]: { model: Model?, prompt: ProximityPrompt?, gate: string?, home: CFrame } } = {}
local dropped: { Instance } = {}
local prompts: { [string]: ProximityPrompt } = {}
local parked: CFrame, level: CFrame
local levelPose: any = nil
local flatC1: CFrame? = nil -- the front-left tyre motor's own offset
local ride: { [string]: any }? = nil
local path: { [string]: any }? = nil
local working: { [string]: Player? } = {}
local resetting = false -- (Car.reset clears the seats: nobody gets walked to a door)
local puddle: BasePart? = nil -- gasoline under a holed tank (only when it's EMPTY)
-- The model's own lamp lenses (glowing Neon in the template): lit only when their lamp is.
local lenses: { { part: BasePart, kind: string } } = {}
local lastTry: string? = nil -- (the last thing turning the key said: never twice running)

-- Helpers ---------------------------------------------------------------------------------------

local function notify(player: Player?, text: string, color: Color3?)
	Game.Objectives.notify(player, text, color)
end

local function sfx(name: string, where: Vector3 | BasePart, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, where, props)
end

local function alive(player: Player): boolean
	return Game.Survivors.isAlive(player)
end

local function humanoidOf(player: Player): Humanoid?
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function seatOf(player: Player): Seat?
	local h = humanoidOf(player)
	local s = h and h.SeatPart
	if s and info and s:IsDescendantOf(info.Model) then
		return s :: Seat
	end
	return nil
end

local function occupantOf(seat: Seat): Player?
	local h = seat.Occupant
	return h and Players:GetPlayerFromCharacter(h.Parent)
end

local function fixed(): boolean
	for _, k in DAMAGES do
		if needs[k] and not repaired[k] then
			return false
		end
	end
	return true
end

-- Has anyone looked the car over yet (the bonnet and the tyres)?
local function revealed(): boolean
	return inspected.bonnet and inspected.tyres
end

-- Night1 (the opening, Prologue) listens: "tried" (the key turned), "inspected" (looked over).
Car.hooks = {} :: { [string]: (...any) -> () }
local function hook(name: string, ...)
	local fn = Car.hooks[name]
	if fn then
		task.spawn(fn, ...)
	end
end

local function makePrompt(parent: Instance, action: string, object: string, hold: number, dist: number?)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = dist or 7
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Poses: the car sat on the terrain under its four wheels ------------------------------------

local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include

local function groundAt(x: number, z: number): number
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(Vector3.new(x, 220, z), Vector3.new(0, -500, 0), groundRay)
	return if hit then hit.Position.Y else 2
end

type Pose = { x: number, y: number, z: number, yaw: number, pitch: number, roll: number }

local function yawOf(facing: Vector3): number
	return math.atan2(-facing.X, -facing.Z)
end

local function fit(x: number, z: number, yaw: number, drops: { [string]: number }?): Pose
	local wheels = (info :: any).Wheels
	local flat = CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0)
	local h: { [string]: number } = {}
	for name, off in wheels do
		local p = flat:PointToWorldSpace(off)
		h[name] = groundAt(p.X, p.Z) - (drops and drops[name] or 0)
	end
	local front, rear = (h.FL + h.FR) / 2, (h.RL + h.RR) / 2
	local left, right = (h.FL + h.RL) / 2, (h.FR + h.RR) / 2
	local base = wheels.RL.Z - wheels.FL.Z
	return {
		x = x,
		y = rear + (front - rear) * (wheels.RL.Z / base) - 0.06,
		z = z,
		yaw = yaw,
		pitch = math.atan2(front - rear, base),
		roll = math.atan2(right - left, wheels.FR.X - wheels.FL.X),
	}
end

local function poseCF(p: Pose): CFrame
	return CFrame.new(p.x, p.y, p.z)
		* CFrame.Angles(0, p.yaw, 0)
		* CFrame.Angles(p.pitch, 0, 0)
		* CFrame.Angles(0, 0, p.roll)
end

-- The route -------------------------------------------------------------------------------------

local function hermite(p0: Vector3, p1: Vector3, m0: Vector3, m1: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return p0 * (2 * t3 - 3 * t2 + 1) + m0 * (t3 - 2 * t2 + t) + p1 * (-2 * t3 + 3 * t2) + m1 * (t3 - t2)
end

-- A smooth curve through `points` (y ignored) leaving along `startDir` and arriving along
-- `endDir` (or the last chord): unit tangents scaled by each segment's length, so the long road
-- straights stay straight. Appends { p, reverse } at ~0.5-stud steps.
local function curve(out: { any }, points: { Vector3 }, startDir: Vector3, endDir: Vector3?, reverse: boolean)
	local n = #points
	local tangents = {}
	for i = 1, n do
		if i == 1 then
			tangents[i] = startDir.Unit
		elseif i == n then
			tangents[i] = if endDir then endDir.Unit else (points[n] - points[n - 1]).Unit
		else
			tangents[i] = (points[i + 1] - points[i - 1]).Unit
		end
	end
	for i = 1, n - 1 do
		local a, b = points[i], points[i + 1]
		local d = (b - a).Magnitude
		local steps = math.max(4, math.ceil(d / 0.5))
		for k = if #out == 0 then 0 else 1, steps do
			table.insert(out, { p = hermite(a, b, tangents[i] * d, tangents[i + 1] * d, k / steps), reverse = reverse })
		end
	end
end

local function buildPath(start: Pose): { [string]: any }
	local p0 = Vector3.new(start.x, 0, start.z)
	local facing = Vector3.new(-math.sin(start.yaw), 0, -math.cos(start.yaw))
	local b = p0 + REVERSE_TO
	local dense = {}
	curve(dense, { p0, b }, -facing, Vector3.new(-1, 0, 0), true)
	local forward = { b }
	for _, p in ROUTE do
		table.insert(forward, p)
	end
	curve(dense, forward, Vector3.new(1, 0, 0), nil, false)

	-- Resample every DS studs: position, facing and the leg.
	local samples = {}
	local function push(p: Vector3, dir: Vector3, reverse: boolean)
		local f = if reverse then -dir else dir
		table.insert(samples, { p = p, facing = f, reverse = reverse })
	end
	push(dense[1].p, (dense[2].p - dense[1].p).Unit, true)
	local carry = 0
	for i = 2, #dense do
		local a, b2 = dense[i - 1].p, dense[i].p
		local seg = (b2 - a).Magnitude
		if seg < 1e-4 then
			continue
		end
		local dir = (b2 - a) / seg
		local along = DS - carry
		while along <= seg do
			push(a + dir * along, dir, dense[i].reverse)
			along += DS
		end
		carry = seg - (along - DS)
	end

	-- Speed plan: leg caps, the stop to shift out of reverse, curves, the end of the road.
	local n = #samples
	local vmax = table.create(n, 0)
	for i, s in samples do
		local cap = if s.reverse then MAX_REVERSE else MAX_TRAIL
		if not s.reverse and math.abs(s.p.Z + 171) < 5 and s.p.X > -150 then
			cap = MAX_ROAD
		end
		local a = samples[math.max(1, i - 2)].facing
		local c = samples[math.min(n, i + 2)].facing
		local turn = math.acos(math.clamp(a:Dot(c), -1, 1))
		local span = (math.min(n, i + 2) - math.max(1, i - 2)) * DS
		if turn > 1e-3 and span > 0 then
			cap = math.min(cap, math.sqrt(LATERAL / (turn / span)))
		end
		local nextS = samples[i + 1]
		if s.reverse and nextS and not nextS.reverse then
			cap = 1 -- stop and shift into drive
		end
		vmax[i] = cap
	end
	vmax[n] = 0
	for i = n - 1, 1, -1 do
		vmax[i] = math.min(vmax[i], math.sqrt(vmax[i + 1] ^ 2 + 2 * PLAN_BRAKE * DS))
	end

	-- Poses on the ground, smoothed (5-stud window) so the bumps don't shake the car.
	local raw = {}
	local lastYaw = start.yaw
	for i, s in samples do
		local yaw = yawOf(s.facing)
		while yaw - lastYaw > math.pi do
			yaw -= 2 * math.pi
		end
		while yaw - lastYaw < -math.pi do
			yaw += 2 * math.pi
		end
		lastYaw = yaw
		raw[i] = fit(s.p.X, s.p.Z, yaw)
	end
	local poses = {}
	for i = 1, n do
		local acc = { y = 0, pitch = 0, roll = 0 }
		local count = 0
		for j = math.max(1, i - 2), math.min(n, i + 2) do
			acc.y += raw[j].y
			acc.pitch += raw[j].pitch
			acc.roll += raw[j].roll
			count += 1
		end
		poses[i] = {
			x = raw[i].x,
			y = acc.y / count,
			z = raw[i].z,
			yaw = raw[i].yaw,
			pitch = acc.pitch / count,
			roll = acc.roll / count,
		}
	end
	local length = (n - 1) * DS
	return {
		samples = samples,
		poses = poses,
		vmax = vmax,
		length = length,
		escapeAt = math.max(length * 0.6, length - ESCAPE_BEFORE_END),
	}
end

local function lerpPose(a: Pose, b: Pose, t: number): Pose
	return {
		x = a.x + (b.x - a.x) * t,
		y = a.y + (b.y - a.y) * t,
		z = a.z + (b.z - a.z) * t,
		yaw = a.yaw + (b.yaw - a.yaw) * t,
		pitch = a.pitch + (b.pitch - a.pitch) * t,
		roll = a.roll + (b.roll - a.roll) * t,
	}
end

local function sampleAt(list: { any }, s: number): (number, number)
	local f = math.clamp(s / DS, 0, #list - 1)
	local i = math.floor(f)
	return i + 1, f - i
end

local function poseAt(s: number): CFrame
	local p = path :: any
	local i, t = sampleAt(p.poses, s)
	local j = math.min(i + 1, #p.poses)
	local cf = poseCF(lerpPose(p.poses[i], p.poses[j], t))
	if s < 4 then
		cf = level:Lerp(cf, s / 4) -- ease off the parked pose
	end
	return cf
end

local function vmaxAt(s: number): number
	local p = path :: any
	local i, t = sampleAt(p.vmax, s)
	local j = math.min(i + 1, #p.vmax)
	return p.vmax[i] + (p.vmax[j] - p.vmax[i]) * t
end

-- The car's state -------------------------------------------------------------------------------

local function setLights(mode: string)
	local car = info :: any
	-- "Dim": a dying battery's glow and the hazards · "On": the engine's running ·
	-- "Dead": a flat battery, nothing at all
	for _, l in car.Headlights do
		local on = l:GetAttribute("OnBrightness") or 1
		local dim = l:GetAttribute("DimBrightness") or on * 0.3
		l.Brightness = if mode == "On" then on elseif mode == "Dead" then 0 else dim
		l.Range = (l:GetAttribute("OnRange") or 40) * (if mode == "On" then 1 else 0.6)
		l.Enabled = l.Brightness > 0
	end
	for _, l in car.TailLights do
		l.Enabled = mode == "On"
	end
	if car.Dash then
		car.Dash.Enabled = mode == "On"
	end
	for _, lens in lenses do
		local lit = if lens.kind == "head" then mode ~= "Dead" elseif lens.kind == "tail" then mode == "On" else false -- (reversing lamps: never, parked or on the road)
		lens.part.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
	end
	for _, part in car.Hazards do
		if mode == "On" or mode == "Dead" then
			part:RemoveTag("Blinker")
			part.Material = Enum.Material.SmoothPlastic
			local l = part:FindFirstChildWhichIsA("Light", true)
			if l then
				l.Enabled = false
			end
		else
			-- (Lit first: the client's blinker takes the part's look when tagged as its "on".)
			part.Material = Enum.Material.Neon
			local l = part:FindFirstChildWhichIsA("Light", true)
			if l then
				l.Enabled = true
			end
			part:AddTag("Blinker")
		end
	end
end

local function setFlat(flat: boolean)
	local car = info :: any
	local tyre = car.Tyre :: BasePart?
	if tyre then
		-- Flat: the rubber squashed and bulging under a rim that's sunk low in it (the tyre
		-- rides up on its motor so its top stays in the arch).
		local s = car.TyreSize
		tyre.Size = if flat then Vector3.new(s.X * 1.2, s.Y * 0.8, s.Z * 1.05) else s
		local motor = car.Motors and car.Motors.FL
		if motor then
			flatC1 = flatC1 or motor.C1
			motor.C1 = if flat then (flatC1 :: CFrame) * CFrame.new(0, -s.Y * 0.05, 0) else flatC1 :: CFrame
		end
	end
	car.Root.CFrame = if flat then parked else level
end

local function setPromptStates()
	local car = info
	if not car then
		return
	end
	local idle = not riding and engine == "Off"
	-- First you look (the bonnet, the tyres), then you can fix what you found.
	prompts.Bonnet.Enabled = idle and not inspected.bonnet
	prompts.Tyres.Enabled = idle and not inspected.tyres
	prompts.Tyre.Enabled = idle and inspected.tyres and needs.tyre and not repaired.tyre
	prompts.Belt.Enabled = idle and inspected.bonnet and needs.belt and not repaired.belt
	prompts.Battery.Enabled = idle and inspected.bonnet and needs.battery and not repaired.battery
	prompts.Fuel.Enabled = idle and (inspected.fuel or inspected.bonnet) and needs.fuel and not repaired.fuel
	local driver, passenger = prompts.Driver, prompts.Passenger
	driver.Enabled = not riding and engine ~= "Gone"
	-- The key, in front of whoever's at the wheel (the door prompt's off to your side in here).
	local key = prompts.Ignition
	key.Enabled = not riding and engine == "Off"
	if fixed() then
		key.ActionText, key.HoldDuration = "Start engine", CRANK_HOLD
	else
		key.ActionText, key.HoldDuration = "Try the engine", 0.6
	end
	passenger.Enabled = not riding and engine ~= "Gone"
	-- (The door only seats you: the key is the Ignition prompt, or W, from behind the wheel.)
	local free = car.Driver and not car.Driver.Occupant
	if engine == "Running" and free then
		driver.ActionText, driver.HoldDuration = "Drive", 0.25
	else
		driver.ActionText, driver.HoldDuration = "Get in", 0.25
	end
end

-- The HUD's second line (gs "SideObjective") and where its markers point.
function Car.sideText(stage: string): string?
	if not info or finished or engine == "Gone" then
		return nil
	end
	if riding then
		return nil
	elseif engine == "Running" then
		return "The car's running: get in (driver: hold W)"
	elseif fixed() then
		return "The car's fixed: driver, hold W to start it (loud)"
	elseif stage == "Escape" or not revealed() then
		return nil -- (nobody knows what's wrong with it yet: the opening's objective says look)
	end
	local bits = {}
	for _, k in DAMAGES do
		local part = PARTS[k]
		if not needs[k] then
			continue
		elseif repaired[k] then
			table.insert(bits, part.done)
			continue
		end
		local held = false
		for _, p in Game.Survivors.alivePlayers() do
			held = held or Config.has(p, part.item)
		end
		table.insert(bits, if held then part.name .. ": to the car" else part.name .. " (" .. part.where .. ")")
	end
	return "Or fix the car: " .. table.concat(bits, " · ")
end

function Car.sideWhere(_stage: string): { any }
	local out = {}
	local car = info
	if not car or riding or finished or engine == "Gone" then
		return out
	end
	if engine == "Running" or fixed() then
		table.insert(out, car.Spots.DriverDoor)
		return out
	end
	local function held(item: string): boolean
		for _, p in Game.Survivors.alivePlayers() do
			if Config.has(p, item) then
				return true
			end
		end
		return false
	end
	if not revealed() then
		return out
	end
	local spot = { tyre = car.Spots.Tyre, belt = car.Spots.Engine, fuel = car.Spots.Fuel, battery = car.Spots.Battery }
	for _, k in DAMAGES do
		if needs[k] and not repaired[k] and held(PARTS[k].item) then
			table.insert(out, spot[k])
		end
	end
	return out
end

local function refresh()
	setPromptStates()
	Game.Objectives.refresh()
end

-- Pickups: the jack and the fan belt -----------------------------------------------------------

local function buildJack(cf: CFrame): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "CarJack"
	local paint = Color3.fromRGB(122, 34, 28)
	local steel = Color3.fromRGB(70, 70, 72)
	local function p(name: string, size: Vector3, at: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = cf * at
		part.Color = color
		part.Material = mat
		if shape then
			part.Shape = shape
		end
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = true
		part.Parent = m
		return part
	end
	-- A scissor jack folded half-way: base plate, the four arms, the saddle and the screw.
	local base = p("Base", Vector3.new(1.7, 0.12, 0.5), CFrame.new(0, 0.06, 0), steel, Enum.Material.CorrodedMetal)
	for _, side in { -1, 1 } do
		p(
			"ArmLow",
			Vector3.new(0.85, 0.1, 0.36),
			CFrame.new(side * 0.36, 0.3, 0) * CFrame.Angles(0, 0, side * math.rad(-34)),
			paint,
			Enum.Material.Metal
		)
		p(
			"ArmHigh",
			Vector3.new(0.85, 0.1, 0.36),
			CFrame.new(side * 0.36, 0.78, 0) * CFrame.Angles(0, 0, side * math.rad(34)),
			paint,
			Enum.Material.Metal
		)
	end
	p("Saddle", Vector3.new(0.5, 0.1, 0.42), CFrame.new(0, 1.04, 0), steel, Enum.Material.CorrodedMetal)
	p(
		"Screw",
		Vector3.new(2.1, 0.09, 0.09),
		CFrame.new(0.15, 0.54, 0),
		Color3.fromRGB(150, 146, 136),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local glint = Instance.new("PointLight")
	glint.Color = Color3.fromRGB(255, 220, 170)
	glint.Range = 4
	glint.Brightness = 0.4
	glint.Shadows = false
	glint.Parent = base
	m.PrimaryPart = base
	return m, base
end

local function buildBelt(cf: CFrame, hanging: boolean): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = "FanBelt"
	local rubber = Color3.fromRGB(24, 23, 22)
	local first: BasePart? = nil
	-- A loop of rubber: hanging from a nail it falls into a long oval, on the floor it's round.
	local rx, ry = if hanging then 0.42 else 0.75, if hanging then 1.05 else 0.75
	local n = 16
	local function at(k: number): Vector3
		local a = k / n * math.pi * 2
		return if hanging
			then Vector3.new(0, -ry + math.cos(a) * ry, math.sin(a) * rx)
			else Vector3.new(math.sin(a) * rx, 0.05, math.cos(a) * ry)
	end
	for k = 0, n - 1 do
		local a, b = cf:PointToWorldSpace(at(k)), cf:PointToWorldSpace(at(k + 1))
		local seg = Instance.new("Part")
		seg.Name = "Belt"
		seg.Size = Vector3.new(0.14, 0.06, (b - a).Magnitude + 0.04)
		seg.CFrame = CFrame.lookAt((a + b) / 2, b, cf.LookVector)
		seg.Color = rubber
		seg.Material = Enum.Material.Rubber
		seg.Anchored = true
		seg.CanCollide = false
		seg.Parent = m
		first = first or seg
	end
	if hanging then
		local nail = Instance.new("Part")
		nail.Name = "Nail"
		nail.Shape = Enum.PartType.Cylinder
		nail.Size = Vector3.new(0.35, 0.07, 0.07)
		nail.CFrame = cf * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, math.rad(90), 0)
		nail.Color = Color3.fromRGB(90, 86, 80)
		nail.Material = Enum.Material.CorrodedMetal
		nail.Anchored = true
		nail.CanCollide = false
		nail.Parent = m
	end
	local glint = Instance.new("PointLight")
	glint.Color = Color3.fromRGB(255, 220, 170)
	glint.Range = 4
	glint.Brightness = 0.35
	glint.Shadows = false
	glint.Parent = first
	m.PrimaryPart = first
	return m, first :: BasePart
end

-- The finds from containers (the gas can, the battery) only become props when someone drops one.
local function boxProp(name: string, cf: CFrame, pieces: { { any } }): (Model, BasePart)
	local m = Instance.new("Model")
	m.Name = name
	local main: BasePart? = nil
	for _, d in pieces do
		local part = Instance.new("Part")
		part.Name = d[1]
		part.Size = d[2]
		part.CFrame = cf * d[3]
		part.Color = d[4]
		part.Material = d[5]
		part.Anchored = true
		part.CanCollide = false
		part.Parent = m
		main = main or part
	end
	local glint = Instance.new("PointLight")
	glint.Color = Color3.fromRGB(255, 220, 170)
	glint.Range = 4
	glint.Brightness = 0.35
	glint.Shadows = false
	glint.Parent = main
	m.PrimaryPart = main
	return m, main :: BasePart
end

local function buildGasCan(cf: CFrame): (Model, BasePart)
	local red, dark = Color3.fromRGB(150, 28, 22), Color3.fromRGB(40, 36, 34)
	return boxProp("GasCan", cf, {
		{ "Body", Vector3.new(1.1, 1.35, 0.55), CFrame.new(0, 0.68, 0), red, Enum.Material.Metal },
		{ "Handle", Vector3.new(0.7, 0.14, 0.18), CFrame.new(-0.1, 1.45, 0), red, Enum.Material.Metal },
		{
			"Spout",
			Vector3.new(0.18, 0.4, 0.18),
			CFrame.new(0.42, 1.5, 0) * CFrame.Angles(0, 0, math.rad(-30)),
			dark,
			Enum.Material.Metal,
		},
	})
end

local function buildBattery(cf: CFrame): (Model, BasePart)
	local black = Color3.fromRGB(28, 28, 30)
	return boxProp("CarBattery", cf, {
		{ "Case", Vector3.new(1.3, 0.9, 0.7), CFrame.new(0, 0.45, 0), black, Enum.Material.Plastic },
		{
			"Plus",
			Vector3.new(0.16, 0.14, 0.16),
			CFrame.new(0.42, 0.97, 0),
			Color3.fromRGB(170, 30, 26),
			Enum.Material.Metal,
		},
		{
			"Minus",
			Vector3.new(0.16, 0.14, 0.16),
			CFrame.new(-0.42, 0.97, 0),
			Color3.fromRGB(60, 60, 62),
			Enum.Material.Metal,
		},
		{
			"Strap",
			Vector3.new(0.9, 0.05, 0.12),
			CFrame.new(0, 0.93, 0),
			Color3.fromRGB(46, 44, 42),
			Enum.Material.Fabric,
		},
	})
end

local function onTaken(player: Player, item: string)
	local info_ = Config.Items[item]
	Game.Items.give(player, item)
	notify(
		player,
		string.format("Got the %s %s. Take it to the CAR.", info_.Icon, info_.Name),
		Color3.fromRGB(255, 220, 150)
	)
	refresh()
end

-- A pickup at `cf` (the shed / boiler room spot, or where somebody dropped it).
local function spawnPickup(item: string, cf: CFrame, gate: string?, home: boolean): Model
	local m, part
	if item == "Jack" then
		m, part = buildJack(cf)
	elseif item == "GasCan" then
		m, part = buildGasCan(cf)
	elseif item == "CarBattery" then
		m, part = buildBattery(cf)
	else
		m, part = buildBelt(cf, home)
	end
	m.Parent = workspace
	local prompt = makePrompt(part, "Take", Config.Items[item].Name, 0.3, 8)
	local myToken = token
	prompt.Triggered:Connect(function(player)
		if myToken ~= token or not alive(player) or not m.Parent then
			return
		end
		if gate and not Game.Objectives.flags[gate] then
			return -- (behind a locked door)
		end
		m:Destroy()
		sfx("Pickup", cf.Position, { Volume = 0.5 })
		onTaken(player, item)
	end)
	if home then
		pickups[item] = { model = m, prompt = prompt, gate = gate, home = cf }
	else
		table.insert(dropped, m)
	end
	return m
end

-- Night1's reach(): pickups behind a locked door wake up when it opens.
function Car.gates()
	for _, p in pickups do
		if p.prompt and p.model and p.model.Parent then
			p.prompt.Enabled = p.gate == nil or Game.Objectives.flags[p.gate] == true
		end
	end
end

-- Seats -----------------------------------------------------------------------------------------

local function sit(player: Player, order: { Seat }): boolean
	local h = humanoidOf(player)
	if not h or h.Health <= 0 or not alive(player) then
		return false
	end
	if seatOf(player) then
		return true
	end
	for _, s in order do
		if s and not s.Occupant then
			s.Disabled = false
			s:Sit(h)
			-- Straight into the seat: the weld alone can't drag an anchored root in (a cutscene
			-- freezes everyone the moment it starts, the opening one right after boarding).
			local weld = s:FindFirstChild("SeatWeld") :: Weld?
			local root = h.RootPart
			if weld and root and weld.Part1 == root then
				root.CFrame = s.CFrame * weld.C0 * weld.C1:Inverse()
			end
			sfx("N1CarDoor", s.Position, { Volume = 0.7 })
			return true
		end
	end
	notify(player, "No room left in the car.", Color3.fromRGB(255, 200, 120))
	return false
end

local function seatOrder(side: string): { Seat }
	local car = info :: any
	local by = {}
	for _, s in car.Seats do
		by[s.Name] = s
	end
	if side == "Driver" then
		return { by.DriveSeat }
	elseif side == "Left" then
		return { by.Passenger1, by.Passenger3, by.Passenger2 }
	end
	return { by.Passenger3, by.Passenger2, by.Passenger1, by.DriveSeat }
end

local function setGroup(player: Player, group: string)
	local c = player.Character
	for _, d in if c then c:GetDescendants() else {} do
		if d:IsA("BasePart") then
			d.CollisionGroup = group
		end
	end
end

-- Starting it ----------------------------------------------------------------------------------

local tryDepart: (player: Player, tell: boolean) -> () -- (after depart)

local function engineLoop(myToken: number)
	local tick = 0
	while myToken == token and engine == "Running" and not riding do
		task.wait(0.5)
		tick += 1
		local car = info
		if not car or myToken ~= token or engine ~= "Running" or riding then
			break
		end
		if tick % 4 == 0 then
			Game.Noise.emit(car.Root.Position, IDLE_NOISE, "Car")
		end
		-- A driver already holding W goes as soon as it's allowed.
		local driver = occupantOf(car.Driver)
		if driver and (throttle[driver] or 0) > 0.1 then
			tryDepart(driver, false)
		end
	end
end

-- Turning the key before it's fixed: it fails, and how it fails tells you something.
local function tryEngine(player: Player)
	local car = info :: any
	cranking = true
	local myToken = token
	Game.Noise.emit(car.Root.Position, TRY_NOISE, "Car", player)
	-- What you'd notice first: no power at all, then no fuel, then the belt, then the wheel.
	local worst = "none"
	for _, k in { "battery", "fuel", "belt", "tyre" } do
		if needs[k] and not repaired[k] then
			worst = k
			break
		end
	end
	if worst == "battery" then
		sfx("N1CarClick", car.Root, { Volume = 1 })
	elseif worst == "belt" then
		sfx("N1CarCrank", car.Root, { Volume = 1.2, RollOffMaxDistance = 300 })
		sfx("N1Steam", car.Spots.Engine, { Volume = 0.7, PlaybackSpeed = 0.8 })
		-- A gout of smoke from the bonnet as the belt-less engine screams.
		local smoke = car.Smoke :: Smoke
		smoke.Opacity, smoke.RiseVelocity = 0.45, 5
		task.delay(3, function()
			smoke.Opacity, smoke.RiseVelocity = 0.1, 2
		end)
	else
		sfx("N1CarCrank", car.Root, { Volume = 1.2, RollOffMaxDistance = 300 })
	end
	if worst == "fuel" then
		inspected.fuel = true
	end
	local lines = TRY_LINES[worst]
	local why = lines[math.random(1, #lines)]
	if why == lastTry and #lines > 1 then
		why = lines[(table.find(lines, why) :: number) % #lines + 1]
	end
	lastTry = why
	if not revealed() then
		why ..= " Get out (SPACE) and check the car."
	end
	notify(player, why, Color3.fromRGB(255, 170, 90))
	for _, p in Game.Survivors.alivePlayers() do
		if p ~= player then
			notify(p, player.DisplayName .. " tried the engine. " .. why, Color3.fromRGB(255, 170, 90))
		end
	end
	hook("tried", player)
	setPromptStates()
	task.delay(2.6, function()
		if myToken == token then
			cranking = false
		end
	end)
end

local function crank(player: Player)
	local car = info :: any
	if cranking or engine ~= "Off" then
		return
	end
	local occupant = occupantOf(car.Driver)
	if occupant and occupant ~= player then
		notify(player, occupant.DisplayName .. " is in the driver's seat.", Color3.fromRGB(255, 200, 120))
		return
	end
	-- (The key, only from behind the wheel: not by leaning in from outside.)
	local was = seatOf(player)
	if not was then
		return
	elseif was ~= car.Driver then
		notify(player, "Get in the DRIVER'S seat to turn the key.", Color3.fromRGB(255, 200, 120))
		return
	end
	if not fixed() then
		tryEngine(player)
		return
	end
	cranking = true
	local myToken = token
	local at = car.Root.Position
	Game.Noise.emit(at, CRANK_NOISE, "Car", player)
	if Game.Monster.state() ~= "Inactive" then
		Game.Monster.hunt(at) -- that carries for miles
	end
	if cranks < needCranks then
		cranks += 1
		sfx("N1CarCrank", car.Root, { Volume = 1.3, RollOffMaxDistance = 500 })
		notify(player, "It coughs... and dies. Hold W to try again!", Color3.fromRGB(255, 170, 90))
		task.delay(2.4, function()
			if myToken == token then
				cranking = false
				setPromptStates()
			end
		end)
		setPromptStates()
		return
	end
	engine = "Running"
	cranking = false
	startedAt = os.clock()
	car.Model:SetAttribute("Engine", "Running")
	setLights("On")
	Game.Round.reward(player, Config.Rewards.Generator, "Car started")
	notify(
		nil,
		player.DisplayName .. " started the car! GET IN. The driver says when it goes.",
		Color3.fromRGB(150, 230, 160)
	)
	Net.Event:FireAllClients("Feed", player.DisplayName .. " started the car. Something heard it too.")
	refresh()
	task.spawn(engineLoop, myToken)
end

-- The ride ------------------------------------------------------------------------------------

local function escapeRider(player: Player)
	local car = info :: any
	riders[player] = nil
	throttle[player] = nil
	player:SetAttribute("Riding", nil)
	local s = seatOf(player)
	if s then
		local weld = s:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
	Game.Nights.escape(player, car.Model, "Tail lights, trees, then nothing. Willow Creek is behind you.", "N1CarIdle")
end

-- Drop the ride's driving loop and constraints (finished, stopped or reset).
local function clearRide()
	local r = ride
	-- Anchored first: without its constraints (and with its colliders off) it would drop
	-- through the world.
	local car = info
	if car and car.Root.Parent then
		car.Root.Anchored = true
	end
	if r then
		r.conn:Disconnect()
		for _, inst in { r.align, r.orient, r.att } do
			inst:Destroy()
		end
		ride = nil
	end
end

local function finishRide()
	local car = info :: any
	clearRide()
	finished = true
	engine = "Gone"
	car.Model:SetAttribute("Engine", "Off")
	if car.Root.Parent then
		car.Root.Anchored = true
	end
	refresh()
end

local function currentThrottle(): number
	local car = info :: any
	local driver = occupantOf(car.Driver)
	if driver and alive(driver) then
		return throttle[driver] or 0
	end
	-- Nobody at the wheel: anyone aboard can drive it (lean over and floor it).
	local best, any = 0, false
	for p in riders do
		if alive(p) and seatOf(p) then
			any = true
			best = math.max(best, throttle[p] or 0)
		end
	end
	return if any then best else 1 -- empty (everyone out of it): it rolls on down the road
end

local function step(dt: number)
	local r = ride :: any
	local car = info :: any
	-- Keep everyone aboard: a passenger who slips out is put back in their seat. The dead are let go.
	for _, seat in car.Seats do
		local p = occupantOf(seat)
		if p and not alive(p) then
			local weld = seat:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
		end
	end
	for p, seat in riders do
		if not alive(p) then
			riders[p] = nil
			p:SetAttribute("Riding", nil)
			if p.Character then
				setGroup(p, "Default")
			end
		elseif not seatOf(p) then
			local h = humanoidOf(p)
			if h and not seat.Occupant then
				seat:Sit(h)
			end
		end
	end
	local thr = currentThrottle()
	local v = r.v
	if thr > 0.1 then
		v += ACCEL * dt
	elseif thr < -0.1 then
		v -= BRAKE * dt
	else
		v -= COAST * dt
	end
	v = math.clamp(v, 0, vmaxAt(r.s))
	-- (Never quite stop at the shift: the plan dips to ~1 there.)
	if thr > 0.1 and v < 1 and r.s < (path :: any).length - 1 then
		v = 1
	end
	r.v = v
	r.s = math.min(r.s + v * dt, (path :: any).length)
	local cf = poseAt(r.s)
	r.align.Position = cf.Position
	r.orient.CFrame = cf
	local i = sampleAt((path :: any).samples, r.s)
	local reverse = (path :: any).samples[i].reverse
	if car.Model:GetAttribute("Reverse") ~= reverse then
		car.Model:SetAttribute("Reverse", reverse)
	end
	if r.s >= (path :: any).escapeAt then
		for p in riders do
			if alive(p) and seatOf(p) then
				escapeRider(p)
			end
		end
	end
	if r.s >= (path :: any).length - 0.05 then
		finishRide()
	end
end

local function depart()
	local car = info :: any
	if riding or engine ~= "Running" then
		return
	end
	riding = true
	if car.Dome then
		car.Dome.Enabled = false
	end
	-- Whoever's hiding in the back comes along (in a free seat), or climbs out.
	local hider = hideSpot and hideSpot.Occupant
	if hider then
		local free = false
		for _, s in car.Seats do
			free = free or not s.Occupant
		end
		Game.Survivors.unhide(hider, free)
		if free then
			sit(hider, seatOrder("Right"))
		end
	end
	if hideSpot then
		hideSpot.Prompt.Enabled = false
	end
	path = path or buildPath(levelPose :: Pose)
	for _, s in car.Seats do
		local p = occupantOf(s)
		if p and not alive(p) then
			-- (a body still belted in would anchor the car where it stands)
			local weld = s:FindFirstChild("SeatWeld")
			if weld then
				weld:Destroy()
			end
		elseif p then
			riders[p] = s
			p:SetAttribute("Riding", true)
			setGroup(p, RIDE_GROUP)
		end
	end
	for _, c in car.Colliders do
		c.CanCollide = false
	end
	local root = car.Root :: BasePart
	local att = Instance.new("Attachment")
	att.Name = "RideAttachment"
	att.Parent = root
	local align = Instance.new("AlignPosition")
	align.Mode = Enum.PositionAlignmentMode.OneAttachment
	align.Attachment0 = att
	align.RigidityEnabled = true
	align.MaxForce = math.huge
	align.MaxVelocity = math.huge
	align.Position = root.Position
	align.Parent = root
	local orient = Instance.new("AlignOrientation")
	orient.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orient.Attachment0 = att
	orient.RigidityEnabled = true
	orient.MaxTorque = math.huge
	orient.MaxAngularVelocity = math.huge
	orient.CFrame = root.CFrame
	orient.Parent = root
	root.Anchored = false
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	car.Model:SetAttribute("Riding", true)
	ride = { s = 0, v = 0, align = align, orient = orient, att = att, conn = RunService.Heartbeat:Connect(step) }
	setPromptStates()
	Game.Objectives.refresh()
	-- The only way out just left: nobody caught from here on (or waiting to get up) gets back up.
	Game.Round.lastCall()
	local left = 0
	for _, p in Game.Survivors.alivePlayers() do
		if not riders[p] then
			left += 1
			notify(p, "The car's leaving without you...", Color3.fromRGB(255, 90, 80))
		end
	end
	if left == 0 then
		Net.Event:FireAllClients("Feed", "Everyone's in the car.")
	end
end

-- The driver wants to go: everyone alive is in, or they've waited long enough for the rest.
function tryDepart(player: Player, tell: boolean)
	if riding or engine ~= "Running" or not alive(player) then
		return
	end
	local everyone = true
	for _, p in Game.Survivors.alivePlayers() do
		if not seatOf(p) then
			everyone = false
			break
		end
	end
	local waited = os.clock() - startedAt
	if everyone or waited >= RIDE_GRACE then
		depart()
	elseif tell and os.clock() - (lastWait[player] or 0) > 2.5 then
		lastWait[player] = os.clock()
		notify(
			player,
			string.format("Waiting for the others (%ds). Keep holding W to go.", math.ceil(RIDE_GRACE - waited)),
			Color3.fromRGB(255, 220, 150)
		)
	end
end

-- Requests and prompts ------------------------------------------------------------------------

function Car.onRequest(player: Player, action: string, value: any)
	if action ~= "Drive" or not info or typeof(value) ~= "number" or value ~= value then
		return
	end
	throttle[player] = math.clamp(value, -1, 1)
	local car = info :: any
	if riding or value <= 0.1 or not alive(player) or occupantOf(car.Driver) ~= player then
		return
	end
	if engine == "Off" then
		-- At the wheel, W turns the key again (the door prompt's behind you from in here).
		crank(player)
		return
	elseif engine ~= "Running" then
		return
	end
	tryDepart(player, true)
end

local function wirePrompts()
	local car = info :: any
	local green = Color3.fromRGB(150, 230, 160)
	prompts.Bonnet = makePrompt(car.Spots.Engine, "Check the hood", "Engine", 1.2)
	prompts.Tyres = makePrompt(car.Spots.Tyre, "Check the tires", "Wheels", 0.9)
	prompts.Tyre = makePrompt(car.Spots.Tyre, "Change tire", "Flat tire", TYRE_HOLD)
	prompts.Belt = makePrompt(car.Spots.Engine, "Fit fan belt", "Engine", BELT_HOLD)
	prompts.Battery = makePrompt(car.Spots.Battery, "Swap the battery", "Battery", BATTERY_HOLD)
	prompts.Fuel = makePrompt(car.Spots.Fuel, "Fill the tank", "Fuel cap", FUEL_HOLD)
	prompts.Driver = makePrompt(car.Spots.DriverDoor, "Get in", "Driver's door", 0.25, 6.5)
	prompts.Ignition = makePrompt(car.Spots.Ignition, "Try the engine", "Ignition", 0.6, 3.2)
	prompts.Passenger = makePrompt(car.Spots.PassengerDoor, "Get in", "Passenger door", 0.25, 6.5)

	local missingText: { [string]: string } = {}
	local function job(key: string, prompt: ProximityPrompt, missing: string, sound: string)
		local item = PARTS[key].item
		missingText[key] = missing
		prompt:SetAttribute("Needs", item) -- (without it, E says what's missing at once: client/Needs)
		prompt.PromptButtonHoldBegan:Connect(function(player)
			if not alive(player) or repaired[key] then
				return
			end
			if not Config.has(player, item) then
				notify(player, missing, Color3.fromRGB(255, 200, 120))
				return
			end
			working[key] = player
			local at = (prompt.Parent :: BasePart).Position
			Net.Event:FireAllClients("SfxStart", "car" .. key .. player.UserId, sound, at, { Volume = 0.8 })
			Game.Noise.emit(at, WORK_NOISE, "Car", player)
		end)
		prompt.PromptButtonHoldEnded:Connect(function(player)
			Net.Event:FireAllClients("SfxStop", "car" .. key .. player.UserId)
			if working[key] == player then
				working[key] = nil
			end
		end)
	end
	job("tyre", prompts.Tyre, "Flat. The spare's in the trunk, but you need a JACK.", "Crank")
	job("belt", prompts.Belt, "The FAN BELT's snapped. You need a new one.", "Rummage")
	job("battery", prompts.Battery, "Dead flat. You need another car BATTERY.", "Rummage")
	job("fuel", prompts.Fuel, "Bone dry. You need a GAS CAN.", "N1CarPour")

	-- A fix done: the part goes in, it's LOUD (the brace on the last nut, the bonnet slammed).
	local function fixedUp(key: string, player: Player, prompt: ProximityPrompt, what: string, after: () -> ())
		if not repaired[key] and alive(player) and not Config.has(player, PARTS[key].item) then
			notify(player, missingText[key], Color3.fromRGB(255, 200, 120))
			return
		end
		if repaired[key] or not alive(player) or not Game.Items.take(player, PARTS[key].item) then
			return
		end
		repaired[key] = true
		Net.Event:FireAllClients("SfxStop", "car" .. key .. player.UserId)
		after()
		local at = prompt.Parent :: BasePart
		sfx("N1CarHood", at, { Volume = 0.9, PlaybackSpeed = 0.9 })
		Game.Noise.emit(at.Position, DONE_NOISE, "Car", player)
		Game.Round.reward(player, Config.Rewards.Fuse, what)
		notify(nil, player.DisplayName .. " " .. what .. "." .. (if fixed() then " The car's FIXED." else ""), green)
		refresh()
	end
	prompts.Tyre.Triggered:Connect(function(player)
		fixedUp("tyre", player, prompts.Tyre, "changed the tire", function()
			setFlat(false)
		end)
	end)
	prompts.Belt.Triggered:Connect(function(player)
		fixedUp("belt", player, prompts.Belt, "fitted the fan belt", function()
			car.Smoke.Enabled = false
		end)
	end)
	prompts.Battery.Triggered:Connect(function(player)
		fixedUp("battery", player, prompts.Battery, "swapped in the battery", function()
			setLights("Dim") -- (the hazards come back on, and the radio works again)
			hook("powered")
		end)
	end)
	prompts.Fuel.Triggered:Connect(function(player)
		fixedUp("fuel", player, prompts.Fuel, "filled the tank", function() end)
	end)

	-- Looking it over: what's wrong is news to everyone (it's said out loud).
	local function looked()
		hook("inspected", revealed())
		refresh()
	end
	prompts.Bonnet.Triggered:Connect(function(player)
		if inspected.bonnet or not alive(player) then
			return
		end
		inspected.bonnet = true
		sfx("N1CarHood", car.Spots.Engine, { Volume = 0.8 })
		local found = {}
		if needs.belt then
			table.insert(found, "the FAN BELT's snapped (that's the smoke)")
		end
		if needs.battery then
			table.insert(found, "the BATTERY's dead, a terminal cracked off")
		end
		if needs.fuel then
			inspected.fuel = true
			table.insert(found, "the TANK's EMPTY")
		end
		local text = if #found > 0
			then "" .. table.concat(found, "; ") .. "."
			else "steam and a cracked headlight, but the engine looks okay."
		notify(nil, player.DisplayName .. " checked the hood: " .. text, Color3.fromRGB(255, 220, 150))
		looked()
	end)
	prompts.Tyres.Triggered:Connect(function(player)
		if inspected.tyres or not alive(player) then
			return
		end
		inspected.tyres = true
		local text = if needs.tyre
			then "Front left's FLAT. The spare's in the trunk, but there's no JACK."
			else "Scraped and muddy, but the tires held."
		if needs.fuel and not repaired.fuel then
			-- (All the way round: there's a dark puddle under the back.)
			inspected.fuel = true
			text ..= " And gas is pooling underneath: the TANK's holed and EMPTY."
		end
		notify(nil, player.DisplayName .. " checked the tires. " .. text, Color3.fromRGB(255, 220, 150))
		looked()
	end)

	prompts.Driver.Triggered:Connect(function(player)
		if not alive(player) or riding then
			return
		end
		if engine ~= "Gone" then
			local free = info and info.Driver and not info.Driver.Occupant
			if sit(player, seatOrder(if free then "Driver" else "Left")) and free then
				notify(
					player,
					if engine == "Running"
						then "Hold W to drive."
						elseif fixed() then "Hold W to start it. It's LOUD."
						else "Hold W (or E) to turn the key.",
					green
				)
			end
		end
		setPromptStates()
	end)
	prompts.Ignition.Triggered:Connect(function(player)
		if alive(player) and not riding and engine == "Off" then
			crank(player)
		end
	end)
	prompts.Passenger.Triggered:Connect(function(player)
		if not alive(player) or riding then
			return
		end
		sit(player, seatOrder("Right"))
		setPromptStates()
	end)
	-- The dome light: on with a door opening (someone getting in or out), off a few seconds
	-- later, and never on the road (nobody drives with the cabin lit: the headlights are it).
	local domeToken = 0
	local function dome()
		if not car.Dome then
			return
		end
		domeToken += 1
		local mine = domeToken
		car.Dome.Enabled = not riding and not (needs.battery and not repaired.battery)
		task.delay(5, function()
			if mine == domeToken and car.Dome then
				car.Dome.Enabled = false
			end
		end)
	end
	for _, s in car.Seats do
		local was: Humanoid? = nil
		s:GetPropertyChangedSignal("Occupant"):Connect(function()
			local prev = was
			was = s.Occupant
			dome()
			setPromptStates()
			-- Getting out (SPACE): out of your own door, not up onto the roof.
			if prev and not s.Occupant and not riding and not resetting and prev.Health > 0 then
				local char = prev.Parent :: Model?
				local root = car.Root :: BasePart
				local lp = root.CFrame:PointToObjectSpace(s.Position)
				local side = if lp.X >= 0 then 1 else -1
				local out = root.CFrame:PointToWorldSpace(Vector3.new(side * 5.6, 3.2, lp.Z))
				local facing = root.CFrame.RightVector * side
				task.defer(function()
					if char and char.Parent then
						char:PivotTo(CFrame.lookAt(out, out + Vector3.new(facing.X, 0, facing.Z)))
					end
				end)
			end
			local p = occupantOf(s)
			if p and s == car.Driver and engine == "Running" and not riding then
				notify(p, "Hold W to drive.", Color3.fromRGB(150, 230, 160))
			end
		end)
	end
end

-- Lifecycle -------------------------------------------------------------------------------------

local function beltSpot(): CFrame
	-- The boiler room's west wall, found by feel (a raycast) so the nail sits on the plaster.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace.Terrain }
	local from = Vector3.new(-112, 5.9, -52)
	local hit = workspace:Raycast(from, Vector3.new(-14, 0, 0), params)
	if hit and hit.Normal.X > 0.7 then
		return CFrame.lookAt(hit.Position + hit.Normal * 0.06, hit.Position + hit.Normal)
	end
	return BELT_FALLBACK
end

local beltHome: CFrame? = nil

-- One more place to hide out here: flat in the back of the wagon, watching the trail through
-- the tailgate window (a hiding place like the school's lockers: Survivors.registerLockers).
local function carHide(): any
	local car = info :: any
	local root = car.Root :: BasePart
	local door = Instance.new("Part")
	door.Name = "HideSpot"
	door.Size = Vector3.new(1, 1, 1)
	door.CFrame = root.CFrame * CFrame.new(4.3, 3, 6.3)
	door.Transparency = 1
	door.CanCollide = false
	door.CanQuery = false
	door.CanTouch = false
	door.CastShadow = false
	door.Massless = true
	door.Anchored = false
	door.Parent = car.Model
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = door
	weld.Parent = door
	local prompt = makePrompt(door, "Hide", "Back of the car", 0, 5)
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = door
	eye.WorldCFrame = root.CFrame * CFrame.new(0.5, 3.8, 8.4) * CFrame.Angles(0, math.pi, 0)
	car.Model:SetAttribute("HideSound", "N1CarDoor")
	car.Model:SetAttribute("Occupied", false)
	return {
		Model = car.Model,
		Prompt = prompt,
		-- Lying on your back, head to the tailgate.
		Inside = root.CFrame * CFrame.new(0, 2.9, 6.2) * CFrame.Angles(math.rad(90), 0, 0),
		Exit = root.CFrame * CFrame.new(5.8, 3, 5.6),
		Eye = eye,
	}
end

-- No grass blades up through the floor: wherever the car sits or drives, the turf under and
-- beside it (a car's width plus a voxel either side) becomes bare earth. Mud, asphalt and the
-- shape of the ground are left alone.
-- A dark sheen of gasoline in the dirt under the tank (shown when the tank's been holed).
local function buildPuddle(root: BasePart): BasePart?
	local at = root.CFrame:PointToWorldSpace(Vector3.new(-1.6, 0, 6.6))
	local g = groundAt(at.X, at.Z)
	if g ~= g or g < -100 then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = "FuelPuddle"
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(0.05, 3.4, 2.6)
	p.CFrame = CFrame.new(at.X, g + 0.03, at.Z) * CFrame.Angles(0, math.rad(31), math.rad(90))
	p.Color = Color3.fromRGB(20, 18, 16)
	p.Material = Enum.Material.Glass
	p.Reflectance = 0.18
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p:SetAttribute("Floating", true) -- (a film on the ground: the audit's float check skips it)
	p.Parent = (info :: any).Model
	return p
end

local GRASSES = { Enum.Material.Grass, Enum.Material.LeafyGrass }
local function bareEarth(at: Vector3, half: Vector3)
	local t = workspace.Terrain
	local region = Region3.new(at - half, at + half):ExpandToGrid(4)
	for _, m in GRASSES do
		t:ReplaceMaterial(region, 4, m, Enum.Material.Ground)
	end
end
local function clearGrass(p: { [string]: any }, car: { [string]: any })
	bareEarth(car.Root.Position, Vector3.new(14, 7, 14))
	local last: Vector3? = nil
	for _, pose in p.poses do
		local at = Vector3.new(pose.x, pose.y, pose.z)
		if not last or (at - last).Magnitude >= 3 then
			last = at
			bareEarth(at, Vector3.new(8, 7, 8))
		end
	end
end

function Car.build(game_)
	Game = game_
	info = Game.Map.Woods.Car
	if not info then
		warn("[Night1.Car] no car in the woods: the car route is off")
		return
	end
	pcall(function()
		PhysicsService:RegisterCollisionGroup(RIDE_GROUP)
	end)
	PhysicsService:CollisionGroupSetCollidable(RIDE_GROUP, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(RIDE_GROUP, RIDE_GROUP, false)
	local root = (info :: any).Root :: BasePart
	local start = root.CFrame
	local look = start.LookVector
	local yaw = yawOf(Vector3.new(look.X, 0, look.Z).Unit)
	local flatPose = fit(start.X, start.Z, yaw, { FL = (info :: any).FlatDrop })
	levelPose = fit(start.X, start.Z, yaw)
	parked = poseCF(flatPose)
	level = poseCF(levelPose :: Pose)
	for _, c in (info :: any).Colliders do
		c:SetAttribute("Collides", c.CanCollide)
	end
	-- Two more places to work on it: the fuel cap (behind the rear wheel, driver's side) and
	-- the battery (under the bonnet, driver's side).
	local function extraSpot(name: string, offset: Vector3): BasePart
		local p = Instance.new("Part")
		p.Name = name
		p.Size = Vector3.new(1, 1, 1)
		p.CFrame = root.CFrame * CFrame.new(offset)
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Parent = (info :: any).Model
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
		return p
	end
	local spots = (info :: any).Spots
	spots.Fuel = extraSpot("FuelSpot", Vector3.new(-4.3, 3.3, 7.3))
	spots.Battery = extraSpot("BatterySpot", Vector3.new(-2.3, 4.1, -8.4))
	-- (Just right of the steering column, where the key is: only the driver's in reach.)
	spots.Ignition = extraSpot("IgnitionSpot", Vector3.new(-1.15, 3.85, -1.9))
	puddle = buildPuddle(root)
	local isHazard = {}
	for _, h in (info :: any).Hazards do
		isHazard[h] = true
	end
	for _, d in (info :: any).Model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon and not isHazard[d] then
			local n = string.lower(d.Name)
			local kind = if string.find(n, "^headlight")
				then "head"
				elseif string.find(n, "^tail") or string.find(n, "^brake") then "tail"
				elseif string.find(n, "^rev") then "rev"
				else nil
			if kind then
				table.insert(lenses, { part = d, kind = kind })
			end
		end
	end
	wirePrompts()
	path = buildPath(levelPose :: Pose)
	clearGrass(path :: any, info :: any)
	hideSpot = carHide()
	Game.Survivors.registerLockers({ hideSpot })
	Players.PlayerRemoving:Connect(function(p)
		throttle[p] = nil
		riders[p] = nil
		lastWait[p] = nil
	end)
end

function Car.reset(difficulty: { [string]: any }?)
	token += 1
	resetting = true
	task.delay(0.5, function() -- (seat changes arrive deferred)
		resetting = false
	end)
	local car = info :: any
	if not car then
		return
	end
	clearRide()
	for p in riders do
		p:SetAttribute("Riding", nil)
		if p.Character then
			setGroup(p, "Default")
		end
	end
	table.clear(riders)
	table.clear(throttle)
	table.clear(working)
	-- What the crash broke this time (more on harder modes).
	local count = math.clamp(math.floor((difficulty and difficulty.CarDamages) or 2), 1, #DAMAGES)
	local pool = table.clone(DAMAGES)
	for i = #pool, 2, -1 do
		local j = math.random(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	for _, k in DAMAGES do
		repaired[k] = false
		needs[k] = false
	end
	for i = 1, count do
		needs[pool[i]] = true
	end
	for k in inspected do
		inspected[k] = false
	end
	engine, cranking, riding, finished = "Off", false, false, false
	cranks = 0
	needCranks = math.random(1, 2)
	for _, s in car.Seats do
		local weld = s:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		s.Disabled = true
	end
	car.Root.Anchored = true
	car.Root.AssemblyLinearVelocity = Vector3.zero
	car.Root.AssemblyAngularVelocity = Vector3.zero
	for _, c in car.Colliders do
		c.CanCollide = c:GetAttribute("Collides") ~= false
	end
	setFlat(needs.tyre)
	if hideSpot and not hideSpot.Occupant then
		hideSpot.Prompt.Enabled = true
	end
	if car.Dome then
		car.Dome.Enabled = false
	end
	car.Smoke.Enabled = needs.belt
	if puddle then
		puddle.Transparency = if needs.fuel then 0.12 else 1
	end
	lastTry = nil
	setLights(if needs.battery then "Dead" else "Dim")
	car.Model:SetAttribute("Engine", "Off")
	car.Model:SetAttribute("Riding", false)
	car.Model:SetAttribute("Reverse", false)

	for _, p in pickups do
		if p.model then
			p.model:Destroy()
		end
	end
	table.clear(pickups)
	for _, m in dropped do
		m:Destroy()
	end
	table.clear(dropped)
	local shed = Game.Map.Woods.JanitorShed
	if needs.tyre and shed and shed.JackSpot then
		spawnPickup("Jack", shed.JackSpot, "shedOpen", true)
	end
	if needs.belt then
		beltHome = beltHome or beltSpot()
		spawnPickup("FanBelt", beltHome :: CFrame, "boilerOpen", true)
	end
	Car.gates()
	setPromptStates()
end

function Car.stop()
	token += 1
	clearRide()
end

-- Somebody died with a car part: it drops where they fell.
function Car.onPlayerDied(player: Player, position: Vector3?)
	throttle[player] = nil
	if riders[player] then
		riders[player] = nil
		player:SetAttribute("Riding", nil)
	end
	-- (Coming back with a life to spare, they keep what they had: Round.isRespawning.)
	local keeps = Game.Round.isRespawning(player)
	for i, item in { "Jack", "FanBelt", "GasCan", "CarBattery" } do
		if Config.has(player, item) and not keeps then
			player:SetAttribute(Config.itemAttr(item), nil)
			if position and info then
				local cf = CFrame.new(position.X, position.Y - 2.6, position.Z) * CFrame.Angles(0, math.random() * 6, 0)
				spawnPickup(item, cf * CFrame.new(math.cos(i * 1.6) * 1.4, 0, math.sin(i * 1.6) * 1.4), nil, false)
				notify(
					nil,
					player.DisplayName .. " dropped the " .. Config.Items[item].Name .. "!",
					Color3.fromRGB(255, 220, 150)
				)
			end
		end
	end
	if info then
		refresh()
	end
end

-- What this round's crash broke (Night1's fillRound hides the parts to match).
function Car.needs(key: string): boolean
	return needs[key] == true and not repaired[key]
end

-- Has anyone looked yet ("bonnet", "tyres", "fuel")?
function Car.looked(key: string): boolean
	return inspected[key] == true
end

-- Is there any power (the radio, the dome light)? Not with a dead battery.
function Car.powered(): boolean
	return not (needs.battery and not repaired.battery)
end

-- Where this round hid a part ("bus yard", "campsite"...): the HUD names it once it's known.
function Car.setWhere(key: string, place: string)
	if PARTS[key] then
		PARTS[key].where = place
	end
end

-- The opening, with a dead battery: the hazards are still going when the shot starts, then they
-- stutter and die `after` seconds in (and stay dead).
function Car.lightsOut(after: number)
	if not info or not (needs.battery and not repaired.battery) then
		return
	end
	local myToken = token
	setLights("Dim")
	task.delay(after, function()
		for _, flick in { { "Dead", 0.12 }, { "Dim", 0.09 }, { "Dead", 0.3 }, { "Dim", 0.06 }, { "Dead", 0 } } do
			if myToken ~= token or not (needs.battery and not repaired.battery) then
				return
			end
			setLights(flick[1] :: string)
			task.wait(flick[2] :: number)
		end
	end)
end

-- The opening: everybody starts in the car (driver first), the way they crashed.
function Car.boardAll(list: { Player })
	if not info or riding then
		return
	end
	for i, p in list do
		sit(p, if i == 1 then seatOrder("Driver") else seatOrder("Right"))
	end
	setPromptStates()
end

-- Studio playtest automation (Night1's debug table).
Car.debug = {
	give = function(player: Player)
		local got = {}
		for _, k in DAMAGES do
			if needs[k] and not repaired[k] then
				Game.Items.give(player, PARTS[k].item)
				table.insert(got, PARTS[k].item)
			end
		end
		refresh()
		return table.concat(got, " + ")
	end,
	look = function()
		inspected.bonnet, inspected.tyres, inspected.fuel = true, true, true
		hook("inspected", true)
		refresh()
		return needs
	end,
	fix = function()
		for _, k in DAMAGES do
			repaired[k] = true
		end
		inspected.bonnet, inspected.tyres = true, true
		setFlat(false)
		if info then
			info.Smoke.Enabled = false
			setLights("Dim")
		end
		refresh()
		return "fixed"
	end,
	start = function(player: Player)
		needCranks = 0
		Car.debug.fix()
		crank(player)
		return engine
	end,
	go = function(player: Player)
		if engine ~= "Running" then
			Car.debug.start(player)
		end
		startedAt = -math.huge
		throttle[player] = 1
		Car.onRequest(player, "Drive", 1)
		return { riding = riding, length = path and path.length }
	end,
	damage = function(_, list: any)
		for _, k in DAMAGES do
			needs[k] = string.find(tostring(list or ""), k, 1, true) ~= nil
			repaired[k] = false
		end
		setFlat(needs.tyre)
		if info then
			info.Smoke.Enabled = needs.belt
		end
		if puddle then
			puddle.Transparency = if needs.fuel then 0.12 else 1
		end
		setLights(if needs.battery then "Dead" else "Dim")
		refresh()
		return needs
	end,
	state = function()
		return {
			needs = needs,
			repaired = repaired,
			inspected = inspected,
			engine = engine,
			riding = riding,
			s = ride and ride.s,
			v = ride and ride.v,
			length = path and path.length,
		}
	end,
}

return Car
