-- ModuleScript → Client.Nights.Career.Moped
-- Mopeds, this player's side (docs/CAREER.md; Shared's MOPEDS, 2026-12-15, the owner: "we should
-- have like mopeds in the game around houses sometimes, that you can steal ... you can ride it
-- around sort of like a car and you can shoot from it"). Server Career/Moped stands them and
-- decides everything; a moped is a FreeCar, so the keys, the camera, the speedo and the sounds are
-- client Vehicles/FreeCar's. What's here is what a car hasn't got:
--   • The moving parts, on the joints the server put in (Motor6D.Transform, set here on every
--     client, never replicated): both wheels roll with its speed, the fork and the bars turn with
--     its steering (the model's Steer), the whole of it leans into a corner (more the faster and
--     the tighter, Moped.Lean at the most) and whoever's on it leans with it, and parked (the
--     engine off, stood still) it's over on its side stand (Moped.StandLean), which folds up when
--     the engine's on.
--   • Whose prompt is whose. The server makes them switched off; each client switches on its own:
--     "Ride" (E) only for someone who may ride it (the crew's own: anyone; a town's: the perk),
--     "Get on" (E) behind a rider, "Carry" on a town's with nobody on it, which is on G when
--     "Ride" is up too, and reads "Too heavy" for someone who can't lift a heavy thing on a job
--     (Shared.heavyLevel). Nothing's written on the screen but those.
--   • Getting off: the step to the spot the server chose beside it (MopedOff), made here, or this
--     machine leaves its player stood on the saddle.
--   • The rider's hands: whoever's at the bars with nothing in their hands holds them (the
--     shoulders and elbows posed after the Animator, as client Avatar poses an arm).
-- With the switch off (Shared.Moped nil) this does nothing.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Moped = {}

local M: any = Shared.Moped
local player = Players.LocalPlayer
local gs = Net.gameState()

local LEAN_PER = 0.00125 -- radians of lean a radian of steering, a (stud/s)² of speed
local STAND_FOLD = math.rad(86) -- how far the stand swings up
local RADIUS = 0.68 -- a wheel's (Career/MopedLook)
local REFRESH = 0.2 -- seconds between looks at the prompts

type View = {
	model: Model,
	root: BasePart,
	lean: Motor6D,
	steer: Motor6D,
	wheelF: Motor6D,
	wheelR: Motor6D,
	stand: Motor6D,
	seat1: Seat,
	seat2: Seat?,
	ride: ProximityPrompt?,
	getOn: ProximityPrompt?,
	carry: ProximityPrompt?,
	grips: { [string]: BasePart }, -- "Left" / "Right": the bars' two grips
	last: Vector3?,
	speed: number,
	spin: number,
	leanA: number,
	standA: number,
	turn: number,
}

local views: { [Model]: View } = {}
local waiting: { [Model]: boolean } = {}

local function motorOf(model: Model, part: string, name: string): Motor6D?
	local p = model:FindFirstChild(part)
	local m = p and p:FindFirstChild(name)
	return if m and m:IsA("Motor6D") then m else nil
end

-- A moped's joints and prompts, once they've all come over (nil till then).
local function look(model: Model): View?
	local root = model.PrimaryPart
	local lean = motorOf(model, "Frame", "MopedLean")
	local steer = motorOf(model, "Fork", "MopedSteer")
	local wheelF = motorOf(model, "RollF", "MopedWheelF")
	local wheelR = motorOf(model, "RollR", "MopedWheelR")
	local stand = motorOf(model, "Stand", "MopedStand")
	local seat1 = model:FindFirstChild("DriveSeat")
	local grip = model:FindFirstChild("MopedGrip")
	if not (root and lean and steer and wheelF and wheelR and stand and grip and seat1 and seat1:IsA("Seat")) then
		return nil
	end
	local seat2 = model:FindFirstChild("Pillion")
	local grips: { [string]: BasePart } = {}
	for _, c in model:GetChildren() do
		if c.Name == "Grip" and c:IsA("BasePart") then
			grips[if c:GetAttribute("Side") == -1 then "Left" else "Right"] = c
		end
	end
	local function promptOf(name: string): ProximityPrompt?
		local p = grip:FindFirstChild(name)
		return if p and p:IsA("ProximityPrompt") then p else nil
	end
	return {
		model = model,
		root = root,
		lean = lean,
		steer = steer,
		wheelF = wheelF,
		wheelR = wheelR,
		stand = stand,
		seat1 = seat1,
		seat2 = if seat2 and seat2:IsA("Seat") then seat2 else nil,
		ride = promptOf("Ride"),
		getOn = promptOf("GetOn"),
		carry = promptOf("Carry"),
		grips = grips,
		last = nil,
		speed = 0,
		spin = 0,
		leanA = M.StandLean,
		standA = 0,
		turn = 0,
	}
end

local function approach(x: number, target: number, rate: number, dt: number): number
	return x + (target - x) * math.min(1, dt * rate)
end

local function animate(v: View, dt: number)
	local model = v.model
	local cf = v.root.CFrame
	local pos = cf.Position
	local vel = if v.last then (pos - v.last) / math.max(dt, 1e-3) else Vector3.zero
	v.last = pos
	v.speed = approach(v.speed, math.clamp(vel:Dot(cf.LookVector), -120, 120), 12, dt)
	local engine = model:GetAttribute("Engine") == true
	local parked = not engine and math.abs(v.speed) < 1.5
	local steer = tonumber(model:GetAttribute("Steer")) or 0
	v.turn = approach(v.turn, steer, 14, dt)
	-- (Into the corner: to the right is a turn about -Z here. Parked, over to the left, on the stand.)
	local want = if parked
		then M.StandLean
		else math.clamp(-v.turn * v.speed * math.abs(v.speed) * LEAN_PER, -M.Lean, M.Lean)
	v.leanA = approach(v.leanA, want, if parked then 4 else 7, dt)
	v.standA = approach(v.standA, if parked then 0 else 1, 9, dt)
	v.spin = (v.spin + v.speed / RADIUS * dt) % (math.pi * 2)
	v.lean.Transform = CFrame.Angles(0, 0, v.leanA)
	v.steer.Transform = CFrame.Angles(0, -v.turn, 0)
	local roll = CFrame.Angles(-v.spin, 0, 0)
	v.wheelF.Transform = roll
	v.wheelR.Transform = roll
	v.stand.Transform = CFrame.Angles(STAND_FOLD * v.standA, 0, 0)
end

-- Prompts ------------------------------------------------------------------------------------------

local function set(p: ProximityPrompt, key: string, value: any)
	if (p :: any)[key] ~= value then
		(p :: any)[key] = value
	end
end

local function refresh(v: View)
	local onJob = gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
	local free = onJob
		and player:GetAttribute("Status") == "Alive"
		and player:GetAttribute("CareerDowned") ~= true
		and player:GetAttribute("CarryingHeavy") ~= true
		and player:GetAttribute("Riding") == nil
		and not player:GetAttribute("Hidden")
	local s1 = v.seat1.Occupant ~= nil
	local s2 = v.seat2 ~= nil and v.seat2.Occupant ~= nil
	local crew = v.model:GetAttribute("Moped") == "Crew"
	local perk = (tonumber(player:GetAttribute(Shared.upgradeAttr(M.Perk))) or 0) > 0
	local rides = free and not s1 and (crew or perk)
	if v.ride then
		set(v.ride, "Enabled", rides)
		set(v.ride, "ObjectText", if crew then "Your crew's moped" else "Moped")
	end
	if v.getOn then
		set(v.getOn, "Enabled", free and s1 and not s2 and v.seat2 ~= nil)
	end
	if v.carry then
		set(v.carry, "Enabled", free and not s1 and not s2)
		set(v.carry, "ActionText", if Shared.heavyLevel(player) >= 1 then "Carry" else "Too heavy")
		set(v.carry, "KeyboardKeyCode", if rides then Enum.KeyCode.G else Enum.KeyCode.E)
		set(v.carry, "GamepadKeyCode", if rides then Enum.KeyCode.ButtonY else Enum.KeyCode.ButtonX)
	end
end

-- Hands on the bars ----------------------------------------------------------------------------------
-- Each free hand is put on its own grip, wherever the bars have turned to: a two-bone reach from
-- the arm's own lengths, the elbow down and out (client Avatar's reach for a gun, with a point for
-- a target). Either kind of joint: a Motor6D or the newer AnimationConstraint.

type Arm = { sh: any, el: any, wr: any }
local arms: { [Model]: { [string]: Arm } } = setmetatable({}, { __mode = "k" }) :: any

local function armOf(char: Model, side: string): Arm?
	local known = arms[char]
	local arm = known and known[side]
	if arm and arm.sh.Parent and arm.el.Parent and arm.wr.Parent then
		return arm
	end
	local found: { [string]: any } = {}
	for _, d in char:GetDescendants() do
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			found[d.Name] = d
		end
	end
	local sh, el, wr = found[side .. "Shoulder"], found[side .. "Elbow"], found[side .. "Wrist"]
	if not (sh and el and wr) then
		return nil
	end
	known = known or {}
	arms[char] = known
	known[side] = { sh = sh, el = el, wr = wr }
	return known[side]
end

-- A joint's frame on each side, and the world frame of what it hangs from
-- (Part1 = from * f0 * Transform * f1:Inverse()).
local function frames(j: any): (CFrame?, CFrame?, CFrame?)
	if j:IsA("Motor6D") then
		local p0 = j.Part0
		return j.C0, j.C1, if p0 then p0.CFrame else nil
	end
	local a0, a1 = j.Attachment0, j.Attachment1
	local p0 = a0 and a0.Parent
	if a0 and a1 and p0 and p0:IsA("BasePart") then
		return a0.CFrame, a1.CFrame, p0.CFrame
	end
	return nil, nil, nil
end

-- The smallest turn taking unit direction `u` onto unit direction `w`.
local function turn(u: Vector3, w: Vector3): CFrame
	local axis = u:Cross(w)
	local s = axis.Magnitude
	if s < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, u:Dot(w)))
end

-- The turn about unit `axis` that brings `from` onto `to`, both seen square to the axis.
local function twist(axis: Vector3, from: Vector3, to: Vector3): CFrame
	local f = from - axis * from:Dot(axis)
	local t = to - axis * to:Dot(axis)
	if f.Magnitude < 1e-4 or t.Magnitude < 1e-4 then
		return CFrame.identity
	end
	f, t = f.Unit, t.Unit
	return CFrame.fromAxisAngle(axis, math.atan2(f:Cross(t):Dot(axis), f:Dot(t)))
end

-- `arm`'s hand onto world point `target`, its elbow toward `pole` (in the torso's own frame).
local function reach(arm: Arm, target: Vector3, pole: Vector3)
	local s0, s1, torso = frames(arm.sh)
	local e0, e1 = frames(arm.el)
	local w0, w1 = frames(arm.wr)
	if not (s0 and s1 and torso and e0 and e1 and w0 and w1) then
		return
	end
	local base = torso * s0 -- the shoulder's joint frame before its Transform
	local S = base.Position
	local upper = e0.Position - s1.Position -- shoulder pivot → elbow pivot (upper arm space)
	local fore = w0.Position - e1.Position -- elbow pivot → wrist pivot (forearm space)
	local a, b = upper.Magnitude, fore.Magnitude
	if a < 0.05 or b < 0.05 then
		return
	end
	local away = target - S
	local wrist = target - (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * w1.Position.Magnitude
	local to = wrist - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.002) -- (out of reach: straight at it)
	local dir = if to.Magnitude > 1e-3 then to.Unit else -torso.UpVector
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local out = torso:VectorToWorldSpace(pole)
	out -= dir * out:Dot(dir)
	out = if out.Magnitude > 1e-3 then out.Unit else -torso.UpVector
	local E = S + dir * (a * cosA) + out * (a * math.sqrt(1 - cosA * cosA))
	local W = S + dir * d
	-- (The shoulder: the upper arm onto S → E, twisted so its X, the elbow's hinge, is square to
	-- the arm's plane. The elbow: the forearm onto E → W.)
	local along = base:VectorToObjectSpace(E - S).Unit
	local tS = turn(s1:VectorToObjectSpace(upper).Unit, along)
	local hinge = along:Cross(base:VectorToObjectSpace(W - E))
	if hinge.Magnitude > 1e-3 then
		local x = tS:VectorToWorldSpace(s1:VectorToObjectSpace(Vector3.xAxis))
		tS = twist(along, x, hinge.Unit) * tS
	end
	local elbow = base * tS * s1:Inverse() * e0
	local tE = turn(e1:VectorToObjectSpace(fore).Unit, elbow:VectorToObjectSpace(W - E).Unit)
	arm.sh.Transform = tS
	arm.el.Transform = tE
	arm.wr.Transform = CFrame.identity
end

local function hands(v: View)
	local h = v.seat1.Occupant
	local char = h and h.Parent
	if not char or not char:IsA("Model") then
		return
	end
	local who = Players:GetPlayerFromCharacter(char)
	local item = if who then who:GetAttribute("Equipped") or "Flashlight" else Config.Hands
	if Config.Guns[item] or (who and who:GetAttribute("Ragdoll")) then
		return -- (a gun's in them: client Avatar has both arms)
	end
	for side, grip in v.grips do
		-- (the flashlight's the left hand's, anything else the right's: the other holds the bars)
		local busy = if side == "Left" then item == "Flashlight" else item ~= Config.Hands and item ~= "Flashlight"
		local arm = if busy or not grip.Parent then nil else armOf(char, side)
		if arm then
			local x = if side == "Left" then -0.5 else 0.5
			reach(arm, grip.Position + grip.CFrame.UpVector * 0.02, Vector3.new(x, -1, 0.3))
		end
	end
end

-- Init -------------------------------------------------------------------------------------------------

function Moped.init(_ctx: any)
	if not M then
		return
	end
	local function track(inst: Instance)
		if inst:IsA("Model") then
			waiting[inst] = true
		end
	end
	local function untrack(inst: Instance)
		waiting[inst :: Model] = nil
		views[inst :: Model] = nil
	end
	for _, m in CollectionService:GetTagged(M.Tag) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(M.Tag):Connect(track)
	CollectionService:GetInstanceRemovedSignal(M.Tag):Connect(untrack)
	local acc = 0
	RunService.RenderStepped:Connect(function(dt)
		for model in waiting do
			if not model.Parent then
				waiting[model] = nil
			else
				local v = look(model)
				if v then
					waiting[model] = nil
					views[model] = v
				end
			end
		end
		acc += dt
		local due = acc >= REFRESH
		if due then
			acc = 0
		end
		for model, v in views do
			if not model.Parent or not v.root.Parent then
				views[model] = nil
				continue
			end
			animate(v, dt)
			if due then
				refresh(v)
			end
		end
	end)
	-- Getting off. The server stands us beside it and hands our body back in the same breath; this
	-- machine hasn't heard of that step yet and would keep us where we sat, stood on the saddle
	-- (server Career/Moped's stepOff has what was seen). So the server says where (MopedOff), and
	-- once the seat has let go the step is made here.
	player:GetAttributeChangedSignal("MopedOff"):Connect(function()
		local to = player:GetAttribute("MopedOff")
		local char = player.Character
		local h = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if typeof(to) ~= "Vector3" or not char or not h or not root or not root:IsA("BasePart") then
			return
		end
		local t0 = os.clock()
		while h.SeatPart and os.clock() - t0 < 0.5 do
			RunService.Heartbeat:Wait()
		end
		if h.SeatPart or player:GetAttribute("MopedOff") ~= to or (root.Position - to).Magnitude > 8 then
			return
		end
		char:PivotTo(CFrame.new(to) * root.CFrame.Rotation)
		root.AssemblyLinearVelocity = Vector3.zero -- (stood up off the saddle: it had them going up)
	end)
	-- (After the Animator, as client Avatar's own pose: the arms it left alone.)
	RunService.Stepped:Connect(function()
		for _, v in views do
			if v.seat1.Occupant then
				hands(v)
			end
		end
	end)
end

return Moped
