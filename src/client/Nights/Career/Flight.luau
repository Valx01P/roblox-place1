-- ModuleScript → Client.Nights.Career.Flight
-- Your own body in the air: the one flight everything that flies you uses (100% oxygen, client
-- Career/Oxygen; the packs, client Career/Packs). It was the oxygen's own until 2026-12-14, moved
-- here whole so a pack flies exactly as the oxygen does, with its own numbers (a Spec):
--   • Flying: a LinearVelocity and an AlignOrientation on your root, PlatformStand on. Forward goes
--     where the camera looks (up and down too), back and the sides by the camera; Space / A rises
--     and C / Ctrl / B sinks (touch: Up and Down buttons). Speed studs/s flat out, Ramp s to get
--     there; let go and you hang there, drifting a little. No higher than Ceiling over the ground
--     under you, and the town's edges push back. The body leans into it (less in first person).
--     Free look (Left Alt held, client/FreeLook): forward, back and the sides go by the look you
--     had at the press instead, the view and the aim free (the body still turns with the view).
--   • Down: at your feet with nothing held for LAND_HOLD s, you're on them (Flight.step lets go).
--     Flight.takeoff says when to go up again: a jump (Space, A), or off a roof.
--   • One flight at a time: engaging another Spec lets go of the one that had you first.
-- Whoever flies you decides when (its own "armed": a dose, a pack that's on) and calls
-- Flight.engage, Flight.step every frame while Flight.is(spec), and Flight.disengage.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local FreeLook = require(script.Parent.Parent.Parent.FreeLook)

local Flight = {}

-- What the air does to a flight (Shared.BrawlWeather's WIND_PUSH): studs/s added to your own
-- speed, by how far your feet are over the ground. Client Career/BrawlWeather sets it while a
-- hurricane blows in a town brawl and takes it away after; nil the rest of the time.
Flight.drift = nil :: ((above: number) -> Vector3)?

-- What flies you, and how: the names it goes by on your root and in ContextActionService, and
-- its numbers (Shared's Oxygen, or a pack's in Shared.Packs).
export type Spec = {
	Name: string, -- the attachment's and both constraints' name on your root
	Up: string, -- ContextActionService's action for Space / A...
	Down: string, -- ...and for C / Ctrl / B
	Speed: number, -- studs/s flat out, along your look
	Rise: number, -- studs/s straight up or down
	Ramp: number, -- seconds to full speed
	Ceiling: number, -- studs over the ground under you
	Lean: number, -- degrees the body tips into it flat out, third person...
	LeanFP: number, -- ...and first
	Wind: string?, -- the air past you: a sound of the game's, looped, by your speed
}
-- A frame's own word on it (all optional).
export type Step = {
	left: number?, -- seconds of it left (the oxygen's dose): the last of them bring you down...
	warn: number?, -- ...from this many seconds out at the least (more when you're high)
	speed: number?, -- flat out, this frame, instead of the Spec's (a boost)
	ramp: number?, -- ...and seconds to get there
	lean: number?, -- degrees of lean at that speed, third person
	thrust: boolean?, -- with nothing held, forward along your look all the same (a boost)
	stun: boolean?, -- nothing you hold counts (staggered)
	coast: boolean?, -- ...and you're carried on the way you were going, as fast as you were (a crash's stagger)
	tilt: CFrame?, -- your body thrown about by this much more, this frame (a wobble)
	gust: number?, -- the air past you this much louder, this frame (a ride's run)...
	gustPitch: number?, -- ...and higher
}

local player = Players.LocalPlayer
local ctx: any = nil

local PRIORITY = 3000 -- (over the jump and the crouch: sunk while you fly)
local LIFT = 0.8 -- s rising off the ground as it takes you up
local LIFT_SPEED = 9
local REARM = 1 -- s on the ground before going off a roof takes you up again
local OFF_EDGE = 4 -- studs of drop under you that count as off a roof
local LAND_HOLD = 0.2 -- s at your feet, no input, before you're down
local DECEL = 1.4 -- × the ramp's rate when slowing
local TURN = 18 -- AlignOrientation responsiveness
local EDGE = 60 -- studs in from the town's box where it pushes you back
local BOX = {
	x0 = Shared.Origin.X - 1000,
	x1 = Shared.Origin.X + 1000,
	z0 = Shared.Origin.Z - 1000,
	z1 = Shared.Origin.Z + 1000,
}
local DESCENT_MIN, DESCENT_MAX = 6, 95 -- studs/s the last seconds bring you down at
local SOFT = 12 -- studs over your feet: the last of it slow
local FIRST_PERSON = 1.6 -- studs from the head: the camera's in it

-- State --------------------------------------------------------------------------------------------

local cur: Spec? = nil -- what's flying you (nil: you're not)
local att: Attachment? = nil
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil
local vel = Vector3.zero
local vertical = { up = false, down = false }
local liftUntil = 0
local jumpAt = -99
local landedAt = -99
local groundedFor = 0
local yaw = Vector3.new(0, 0, -1)
local wind: Sound? = nil
local lastDrop = 0 -- (the root's height over the ground, this frame's: step's)
local inputNow = false -- (something was held, this frame: step's)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = false

local function bodyOf(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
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

-- Studs from the root down to whatever's under it (the world's, not you), and how high the root
-- stands over your feet.
local function heights(c: Model, h: Humanoid, r: BasePart): (number, number)
	rayParams.FilterDescendantsInstances = { c }
	local hit = workspace:Raycast(r.Position, Vector3.new(0, -2000, 0), rayParams)
	local drop = if hit then r.Position.Y - hit.Position.Y else r.Position.Y - 2
	local stand = if h.RigType == Enum.HumanoidRigType.R15 then h.HipHeight + r.Size.Y / 2 else 3
	return drop, stand
end
Flight.heights = heights

local function firstPerson(c: Model): boolean
	local cam = workspace.CurrentCamera
	local head = c:FindFirstChild("Head") :: BasePart?
	return cam ~= nil and head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < FIRST_PERSON
end
Flight.firstPerson = firstPerson

local function bind(spec: Spec)
	local function onUp(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		vertical.up = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return Enum.ContextActionResult.Sink
	end
	local function onDown(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		vertical.down = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return Enum.ContextActionResult.Sink
	end
	ContextActionService:BindActionAtPriority(spec.Up, onUp, true, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	ContextActionService:BindActionAtPriority(
		spec.Down,
		onDown,
		true,
		PRIORITY,
		Enum.KeyCode.C,
		Enum.KeyCode.LeftControl,
		Enum.KeyCode.ButtonB
	)
	pcall(function()
		ContextActionService:SetTitle(spec.Up, "Up")
		ContextActionService:SetTitle(spec.Down, "Down")
		ContextActionService:SetPosition(spec.Up, UDim2.new(1, -130, 1, -310)) -- (over Run)
		ContextActionService:SetPosition(spec.Down, UDim2.new(1, -250, 1, -310)) -- (over Crouch)
	end)
end

local function unbind(spec: Spec)
	ContextActionService:UnbindAction(spec.Up)
	ContextActionService:UnbindAction(spec.Down)
	vertical.up, vertical.down = false, false
end

-- Is `spec` what's flying you (no `spec`: is anything)?
function Flight.is(spec: Spec?): boolean
	return cur ~= nil and (spec == nil or cur == spec)
end

-- Let go: the constraints gone, your legs back (on them at your feet, falling from anywhere else).
function Flight.disengage()
	local spec = cur
	if not spec then
		return
	end
	cur = nil
	for _, x in { lv, ao, att } :: { Instance? } do
		if x then
			x:Destroy()
		end
	end
	att, lv, ao = nil, nil, nil
	unbind(spec)
	if wind then
		wind:Destroy()
		wind = nil
	end
	landedAt = os.clock()
	local c, h, r = bodyOf()
	if c and h and r and h.Health > 0 then
		h.PlatformStand = false
		-- (Not in a seat: a car boarded mid-flight, the scooter. A state change would pop you out.)
		local seated = h.SeatPart ~= nil or h.Sit or player:GetAttribute("Riding") ~= nil
		if
			not seated
			and not player:GetAttribute("Ragdoll")
			and not player:GetAttribute("CareerDowned")
			and not r.Anchored
		then
			local drop, stand = heights(c, h, r)
			pcall(function()
				h:ChangeState(
					if drop <= stand + 1 then Enum.HumanoidStateType.GettingUp else Enum.HumanoidStateType.Freefall
				)
			end)
		end
	end
end

-- `spec` has you from here. `lift`: up off the ground first (LIFT s of it), from a standstill;
-- else caught as you are, with the speed you had. False with no body to fly.
function Flight.engage(spec: Spec, lift: boolean): boolean
	local c, h, r = bodyOf()
	if not c or not h or not r then
		return false
	end
	if cur == spec then
		return true
	elseif cur then
		Flight.disengage() -- (one at a time: the other had you)
	end
	cur = spec
	local a = Instance.new("Attachment")
	a.Name = spec.Name
	a.Parent = r
	local v = Instance.new("LinearVelocity")
	v.Name = spec.Name
	v.Attachment0 = a
	v.RelativeTo = Enum.ActuatorRelativeTo.World
	v.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	v.MaxForce = math.max(r.AssemblyMass, 1) * (workspace.Gravity + 600)
	local start = r.AssemblyLinearVelocity
	vel = if lift then Vector3.zero else Vector3.new(start.X, math.max(start.Y, -20), start.Z)
	v.VectorVelocity = vel
	v.Parent = r
	local o = Instance.new("AlignOrientation")
	o.Name = spec.Name
	o.Mode = Enum.OrientationAlignmentMode.OneAttachment
	o.Attachment0 = a
	o.Responsiveness = TURN
	o.MaxTorque = math.max(r.AssemblyMass, 1) * 4000
	local look = r.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	yaw = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	o.CFrame = CFrame.lookAt(Vector3.zero, yaw)
	o.Parent = r
	att, lv, ao = a, v, o
	h.PlatformStand = true
	liftUntil = if lift then os.clock() + LIFT else 0
	groundedFor = 0
	bind(spec)
	local A = ctx and ctx.Audio
	if spec.Wind and A and typeof(A.loop) == "function" and not wind then
		local ok, s = pcall(A.loop, spec.Wind, { Volume = 0, PlaybackSpeed = 0.3 })
		wind = if ok then s else nil
	end
	return true
end

-- Toward `target` from `from` by at most `step`.
local function toward(from: Vector3, target: Vector3, step: number): Vector3
	local d = target - from
	local m = d.Magnitude
	return if m <= step then target else from + d / m * step
end

-- A frame of it (the caller's, every frame while Flight.is(spec)). False once it's let go of you:
-- down on your feet, or nothing left to fly.
function Flight.step(dt: number, o: Step?): boolean
	local spec = cur
	local c, h, r = bodyOf()
	local cam = workspace.CurrentCamera
	local v, a = lv, ao
	if not spec or not c or not h or not r or not cam or not v or not a or not v.Parent then
		Flight.disengage()
		return false
	end
	local t = os.clock()
	local drop, stand = heights(c, h, r)
	lastDrop = drop
	local above = drop - stand -- (feet over the ground)
	v.MaxForce = math.max(r.AssemblyMass, 1) * (workspace.Gravity + 600) -- (loot picked up on the way)
	local top = (o and o.speed) or spec.Speed
	local mv = moveVector()
	local look = cam.CFrame.LookVector
	local by = FreeLook.frame() or cam.CFrame -- (free look: the look at the press)
	local dir = by.LookVector * -mv.Z + by.RightVector * mv.X
	if dir.Magnitude > 1 then
		dir = dir.Unit
	end
	local vert = (if vertical.up then 1 else 0) - (if vertical.down then 1 else 0)
	if o and o.coast and vel.Magnitude > 1 then
		dir, vert = vel / math.max(top, vel.Magnitude), 0 -- (as fast as you're going now: no faster, no slower)
	elseif o and (o.stun or o.coast) then
		dir, vert = Vector3.zero, 0
	elseif o and o.thrust and dir.Magnitude < 0.08 then
		dir = by.LookVector
	end
	local left = o and o.left
	local ending = false
	if left then
		local warnFor = math.max((o and o.warn) or 0, drop / 70 + 1.5)
		ending = left < warnFor
	end
	if ending then
		dir *= 0.6
	end
	local target = dir * top + Vector3.new(0, vert * spec.Rise, 0)
	if target.Magnitude > top then
		target = target.Unit * top
	end
	local input = dir.Magnitude > 0.08 or vert ~= 0
	inputNow = input
	if t < liftUntil then
		target = Vector3.new(target.X, math.max(target.Y, LIFT_SPEED), target.Z)
		input = true
	elseif not input then
		-- (hanging in the air: a slow drift, a little bob)
		target = Vector3.new(math.noise(t * 0.25, 1.7) * 2.4, math.sin(t * 1.4) * 0.5, math.noise(t * 0.25, 8.3) * 2.4)
	end
	-- The last seconds: down to the ground, whatever you do.
	if ending and left then
		local need = math.clamp(math.max(above, 0) / math.max(left - 2, 0.3), DESCENT_MIN, DESCENT_MAX)
		if above < SOFT then
			need = math.min(need, math.max(3, above * 0.9))
		end
		target = Vector3.new(target.X, -need, target.Z)
	end
	-- Not over the ceiling; slow toward the ground; the town's edges push back.
	if above > spec.Ceiling - 30 and target.Y > 0 then
		target = Vector3.new(target.X, target.Y * math.clamp((spec.Ceiling - above) / 30, 0, 1), target.Z)
	end
	if above > spec.Ceiling then
		target = Vector3.new(target.X, math.min(target.Y, -(above - spec.Ceiling) * 2), target.Z)
	end
	if above < 6 and target.Y < 0 then
		target = Vector3.new(target.X, math.max(target.Y, -math.max(3, above * 2.5)), target.Z)
	end
	local p = r.Position
	local push = Vector3.new(
		math.max(0, BOX.x0 + EDGE - p.X) - math.max(0, p.X - (BOX.x1 - EDGE)),
		0,
		math.max(0, BOX.z0 + EDGE - p.Z) - math.max(0, p.Z - (BOX.z1 - EDGE))
	)
	if push.Magnitude > 0 then
		target += push * 1.5
	end
	-- Ramp toward it (faster to slow down than to speed up).
	local rate = top / math.max((o and o.ramp) or spec.Ramp, 0.05)
	if target.Magnitude < vel.Magnitude then
		rate *= DECEL
	end
	vel = toward(vel, target, rate * dt)
	-- (A hurricane in the town brawl, Shared.BrawlWeather's WIND_PUSH: what the air adds, over and
	-- above your own speed. Your own speed, `vel`, is what everything else here goes by.)
	local carried = if Flight.drift then Flight.drift(above) else nil
	v.VectorVelocity = if carried then vel + carried else vel
	-- Facing where the camera looks (flat), leaning into the way you go.
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.05 then
		yaw = flat.Unit
	end
	local base = CFrame.lookAt(Vector3.zero, yaw)
	local hv = Vector3.new(vel.X, 0, vel.Z)
	local fwd = math.clamp(hv:Dot(yaw) / top, -1, 1)
	local side = math.clamp(hv:Dot(base.RightVector) / top, -1, 1)
	local lean = math.rad(if firstPerson(c) then spec.LeanFP else (o and o.lean) or spec.Lean)
	a.CFrame = base * CFrame.Angles(-fwd * lean, 0, -side * lean * 0.35) * ((o and o.tilt) or CFrame.identity)
	-- The wind past you.
	if wind then
		local k = math.clamp(vel.Magnitude / spec.Speed, 0, 1)
		wind.Volume = 0.32 * k + ((o and o.gust) or 0)
		wind.PlaybackSpeed = 0.3 + 0.25 * k + ((o and o.gustPitch) or 0)
	end
	-- Down: at your feet, nothing held (the last seconds: whatever's held), not lifting off.
	local settled = above <= 0.6 and vel.Y <= 0.5 and t >= liftUntil and (ending or not input)
	groundedFor = if settled then groundedFor + dt else 0
	if groundedFor >= LAND_HOLD then
		Flight.disengage()
		return false
	end
	return true
end

-- Not flying, and free to: should it take you up now? `fresh`: it only just came on (up off the
-- ground you stand on; caught as you are in the air). Otherwise a jump takes you up, as does
-- going off a roof. Nil: not now. Else Flight.engage's `lift`.
function Flight.takeoff(c: Model, h: Humanoid, r: BasePart, fresh: boolean): boolean?
	local t = os.clock()
	local drop, stand = heights(c, h, r)
	if fresh then
		return drop <= stand + 1.5
	elseif t - jumpAt < 0.35 then
		jumpAt = -99
		return true
	elseif drop > stand + OFF_EDGE and t - landedAt > REARM and h.FloorMaterial == Enum.Material.Air then
		return false
	end
	return nil
end

-- The speed it's asking of your body (studs/s), and a hand on it (a crash takes some off).
function Flight.velocity(): Vector3
	return vel
end

function Flight.setVelocity(v: Vector3)
	vel = v
	if lv then
		lv.VectorVelocity = v
	end
end

-- The root's height over the ground under it, as the last step saw it.
function Flight.drop(): number
	return lastDrop
end

-- Was anything held (a way to go, up or down) in the last step?
function Flight.steering(): boolean
	return inputNow
end

function Flight.init(c: any)
	if ctx then
		return
	end
	ctx = c or {}
	UserInputService.JumpRequest:Connect(function()
		jumpAt = os.clock()
	end)
	player.CharacterAdded:Connect(function()
		-- (a new body: the old one's constraints went with it)
		local spec = cur
		cur = nil
		att, lv, ao = nil, nil, nil
		vel = Vector3.zero
		if spec then
			unbind(spec)
		end
		if wind then
			wind:Destroy()
			wind = nil
		end
		landedAt = os.clock()
	end)
end

return Flight
