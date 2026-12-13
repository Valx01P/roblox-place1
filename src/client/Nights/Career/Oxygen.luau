-- ModuleScript → Client.Nights.Career.Oxygen
-- 100% oxygen's flight and fire, your own (server Career/Oxygen; docs/CAREER.md, "As built (oxygen,
-- demolition)"). The server takes the breath and writes CareerOxygenAt / CareerOxygenUntil; this
-- flies you while it's on:
--   • Up: Shared.Oxygen.Breath after the breath your feet leave the ground. Later in the dose, back
--     on the ground: a jump (Space, A) takes you up again, as does going off a roof.
--   • Flying: a LinearVelocity and an AlignOrientation on your root, PlatformStand on. Forward goes
--     where the camera looks (up and down too), back and the sides by the camera; Space / A rises
--     and C / Ctrl / B sinks (touch: Up and Down buttons). Speed studs/s flat out, Ramp s to get
--     there; let go and you hang there, drifting a little. No higher than Ceiling over the ground
--     under you, and the town's edges push back. The body leans into it (less in first person).
--     Free look (Left Alt held, client/FreeLook): forward, back and the sides go by the look you
--     had at the press instead, the view and the aim free (the body still turns with the view).
--   • The last Warn seconds (more when you're high: time to get down): breaths short and laboured,
--     the screen's edges greying, and you're brought down to the ground, gently. Land on your feet.
--   • It ends cleanly (the constraints gone, your legs back) when the dose does, on a new body,
--     ragdolled, downed, in a cutscene, seated, held or hidden, or frozen in place. Worn off up
--     there, you fall (server Career/Body counts that one).
--   • Fire from the fingertips: flying with the flashlight or the bat in hand, the hotbar's click
--     (mouse, R2, the touch Use button; UI/Hotbar.addIntercept, after Carry and the book) is a
--     fireball from your left hand to the crosshair, as far off as that is (Range, the town's edge:
--     Shared.fireReach), drawn here at once (client/Flame.fireball) and sent as a "Drive"
--     { career = "Oxygen", fire = true, ... }. Tapped, ClickGap apart at the least; held down, one
--     every Cooldown. E throws it too (tapped or held), when E has nothing else to work (a prompt
--     in reach: client/Reach.busy), as it uses any weapon in hand (UI/Hotbar).
-- Inert until the server gives you a dose: Career only.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Flame = require(script.Parent.Parent.Parent.Flame)
local FreeLook = require(script.Parent.Parent.Parent.FreeLook)
local Reach = require(script.Parent.Parent.Parent.Reach)

local Oxygen = {}

local O = Shared.Oxygen
local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil
local inited = false

local ACT_UP = "CareerOxygenUp"
local ACT_DOWN = "CareerOxygenDown"
local PRIORITY = 3000 -- (over the jump and the crouch: sunk while you fly)
local BLOCKED = {
	"Ragdoll",
	"CareerDowned",
	"Hidden",
	"InCutscene",
	"Grabbed",
	"Riding",
	"FreeCarSeat",
	"AtComputer",
	"Crawling",
}
local LIFT = 0.8 -- s rising off the ground at the breath's end
local LIFT_SPEED = 9
local REARM = 1 -- s on the ground before going off a roof takes you up again
local OFF_EDGE = 4 -- studs of drop under you that count as off a roof
local LAND_HOLD = 0.2 -- s at your feet, no input, before you're down
local DECEL = 1.4 -- × the ramp's rate when slowing
local LEAN_TP = 68 -- degrees, flat out, third person
local LEAN_FP = 18 -- ...first person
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
local FIRE_KEY = Enum.KeyCode.E -- (throws fire too, as it uses a weapon in hand: UI/Hotbar's USE_KEY)
local WINDOW_TAG = "CareerWindow" -- (a fireball goes through the glass: the server breaks each pane)
local GREY = Color3.fromRGB(38, 38, 40)
local QUIET = Color3.fromRGB(220, 212, 196)

-- State --------------------------------------------------------------------------------------------

local flying = false
local att: Attachment? = nil
local lv: LinearVelocity? = nil
local ao: AlignOrientation? = nil
local vel = Vector3.zero
local vertical = { up = false, down = false }
local liftUntil = 0
local pendingLift = false
local jumpAt = -99
local landedAt = -99
local groundedFor = 0
local yaw = Vector3.new(0, 0, -1)
local held = false -- (the click, or E, held down: it keeps firing)
local lastFire = -99
local hinted = false
local wind: Sound? = nil
local nextBreath = 0
local panted = false
local edges: ScreenGui? = nil
local edgeFrames: { Frame } = {}
local fog: Frame? = nil
local grade: ColorCorrectionEffect? = nil
local lastDrop = 0 -- (the root's height over the ground, this frame's: fly's)
local maskHidden = false

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true
rayParams.IgnoreWater = false

local function audio(): any
	return ctx and ctx.Audio
end

local function play(name: string, props: { [string]: any })
	local A = audio()
	if A and typeof(A.play) == "function" then
		pcall(A.play, name, props)
	end
end

local function bodyOf(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	return c, h, r
end

local function now(): number
	return workspace:GetServerTimeNow()
end

local function untilT(): number?
	local u = player:GetAttribute("CareerOxygenUntil")
	return if typeof(u) == "number" then u else nil
end

local function breathEnd(): number
	local at = player:GetAttribute("CareerOxygenAt")
	return if typeof(at) == "number" then at + O.Breath else 0
end

-- The dose is on, you're past the breath, and nothing has hold of you.
local function armed(): boolean
	if gs:GetAttribute("Mode") ~= "Career" or player:GetAttribute("Status") ~= "Alive" then
		return false
	end
	if not Shared.oxygenActive(player) or now() < breathEnd() then
		return false
	end
	for _, a in BLOCKED do
		if player:GetAttribute(a) then
			return false
		end
	end
	local _, h, r = bodyOf()
	return h ~= nil and r ~= nil and h.Health > 0 and not r.Anchored and h.SeatPart == nil and not h.Sit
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

local function firstPerson(c: Model): boolean
	local cam = workspace.CurrentCamera
	local head = c:FindFirstChild("Head") :: BasePart?
	return cam ~= nil and head ~= nil and (cam.CFrame.Position - head.Position).Magnitude < FIRST_PERSON
end

-- The screen: grey edges, the mask's fog ------------------------------------------------------------

local function screen()
	if edges and edges.Parent then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "CareerOxygen"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Enabled = false
	table.clear(edgeFrames)
	local specs = {
		{ size = UDim2.fromScale(0.26, 1), pos = UDim2.fromScale(0, 0), rot = 0 },
		{ size = UDim2.fromScale(0.26, 1), pos = UDim2.fromScale(0.74, 0), rot = 180 },
		{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0), rot = 90 },
		{ size = UDim2.fromScale(1, 0.3), pos = UDim2.fromScale(0, 0.7), rot = 270 },
	}
	for _, s in specs do
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = GREY
		f.BackgroundTransparency = 1
		f.Size = s.size
		f.Position = s.pos
		local g = Instance.new("UIGradient")
		g.Rotation = s.rot
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.55, 0.7),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = f
		f.Parent = gui
		table.insert(edgeFrames, f)
	end
	local m = Instance.new("Frame")
	m.Name = "Fog"
	m.BorderSizePixel = 0
	m.BackgroundColor3 = Color3.fromRGB(222, 234, 230)
	m.BackgroundTransparency = 1
	m.AnchorPoint = Vector2.new(0.5, 1)
	m.Position = UDim2.fromScale(0.5, 1)
	m.Size = UDim2.fromScale(0.8, 0.32)
	local g = Instance.new("UIGradient")
	g.Rotation = 270
	g.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.6, 0.85),
		NumberSequenceKeypoint.new(1, 1),
	})
	g.Parent = m
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = m
	m.Parent = gui
	fog = m
	gui.Parent = player:WaitForChild("PlayerGui")
	edges = gui
end

-- k 0..1 of grey at the edges (and the colour going out of things); `mist` 0..1 of the mask's fog.
local function shade(k: number, mist: number)
	if k <= 0.001 and mist <= 0.001 then
		if edges then
			edges.Enabled = false
		end
		if grade then
			grade:Destroy()
			grade = nil
		end
		return
	end
	screen()
	local gui = edges :: ScreenGui
	gui.Enabled = true
	for _, f in edgeFrames do
		f.BackgroundTransparency = 1 - 0.85 * k
	end
	if fog then
		fog.BackgroundTransparency = 1 - 0.32 * mist
	end
	if k > 0.001 then
		if not grade or not grade.Parent then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "CareerOxygenGrey"
			cc.Parent = Lighting
			grade = cc
		end
		local cc = grade :: ColorCorrectionEffect
		cc.Saturation = -0.65 * k
		cc.Brightness = -0.04 * k
		cc.Contrast = 0.05 * k
	elseif grade then
		grade:Destroy()
		grade = nil
	end
end

-- Flight ------------------------------------------------------------------------------------------------

local function bind()
	local function onUp(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		vertical.up = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return Enum.ContextActionResult.Sink
	end
	local function onDown(_: string, state: Enum.UserInputState): Enum.ContextActionResult
		vertical.down = state == Enum.UserInputState.Begin or state == Enum.UserInputState.Change
		return Enum.ContextActionResult.Sink
	end
	ContextActionService:BindActionAtPriority(ACT_UP, onUp, true, PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
	ContextActionService:BindActionAtPriority(
		ACT_DOWN,
		onDown,
		true,
		PRIORITY,
		Enum.KeyCode.C,
		Enum.KeyCode.LeftControl,
		Enum.KeyCode.ButtonB
	)
	pcall(function()
		ContextActionService:SetTitle(ACT_UP, "Up")
		ContextActionService:SetTitle(ACT_DOWN, "Down")
		ContextActionService:SetPosition(ACT_UP, UDim2.new(1, -130, 1, -310)) -- (over Run)
		ContextActionService:SetPosition(ACT_DOWN, UDim2.new(1, -250, 1, -310)) -- (over Crouch)
	end)
end

local function unbind()
	ContextActionService:UnbindAction(ACT_UP)
	ContextActionService:UnbindAction(ACT_DOWN)
	vertical.up, vertical.down = false, false
end

local function hint()
	if hinted then
		return
	end
	hinted = true
	local HUD = ctx and ctx.HUD
	if not HUD or typeof(HUD.notify) ~= "function" then
		return
	end
	local kind = UserInputService:GetLastInputType()
	local text
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		text = "Look where you want to go. The stick takes you there; Up and Down. Use throws fire."
	elseif kind.Name:sub(1, 7) == "Gamepad" then
		text = "Look where you want to go. The stick takes you there, A up, B down. R2 throws fire."
			.. " Click the right stick in to fly on while you aim round."
	else
		text = "Look where you want to go. W takes you there, Space up, C down. Click or E throws fire."
			.. " Hold Alt to fly on while you aim round."
	end
	pcall(HUD.notify, text, QUIET)
end

local function engage(lift: boolean)
	local c, h, r = bodyOf()
	if flying or not c or not h or not r then
		return
	end
	flying = true
	local a = Instance.new("Attachment")
	a.Name = "CareerOxygenFly"
	a.Parent = r
	local v = Instance.new("LinearVelocity")
	v.Name = "CareerOxygenFly"
	v.Attachment0 = a
	v.RelativeTo = Enum.ActuatorRelativeTo.World
	v.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	v.MaxForce = math.max(r.AssemblyMass, 1) * (workspace.Gravity + 600)
	local start = r.AssemblyLinearVelocity
	vel = if lift then Vector3.zero else Vector3.new(start.X, math.max(start.Y, -20), start.Z)
	v.VectorVelocity = vel
	v.Parent = r
	local o = Instance.new("AlignOrientation")
	o.Name = "CareerOxygenFly"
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
	bind()
	local A = audio()
	if A and typeof(A.loop) == "function" and not wind then
		local ok, s = pcall(A.loop, "CareerOxygenWind", { Volume = 0, PlaybackSpeed = 0.3 })
		wind = if ok then s else nil
	end
	hint()
end

local function disengage()
	if not flying then
		return
	end
	flying = false
	held = false
	for _, x in { lv, ao, att } :: { Instance? } do
		if x then
			x:Destroy()
		end
	end
	att, lv, ao = nil, nil, nil
	unbind()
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

-- Toward `target` from `from` by at most `step`.
local function toward(from: Vector3, target: Vector3, step: number): Vector3
	local d = target - from
	local m = d.Magnitude
	return if m <= step then target else from + d / m * step
end

local function fly(dt: number)
	local c, h, r = bodyOf()
	local cam = workspace.CurrentCamera
	local v, o = lv, ao
	if not c or not h or not r or not cam or not v or not o or not v.Parent then
		disengage()
		return
	end
	local t = os.clock()
	local left = (untilT() or now()) - now()
	local drop, stand = heights(c, h, r)
	lastDrop = drop
	local above = drop - stand -- (feet over the ground)
	v.MaxForce = math.max(r.AssemblyMass, 1) * (workspace.Gravity + 600) -- (loot picked up on the way)
	local mv = moveVector()
	local look = cam.CFrame.LookVector
	local by = FreeLook.frame() or cam.CFrame -- (free look: the look at the press)
	local dir = by.LookVector * -mv.Z + by.RightVector * mv.X
	if dir.Magnitude > 1 then
		dir = dir.Unit
	end
	local warnFor = math.max(O.Warn, drop / 70 + 1.5)
	local ending = left < warnFor
	if ending then
		dir *= 0.6
	end
	local vert = (if vertical.up then 1 else 0) - (if vertical.down then 1 else 0)
	local target = dir * O.Speed + Vector3.new(0, vert * O.Rise, 0)
	if target.Magnitude > O.Speed then
		target = target.Unit * O.Speed
	end
	local input = dir.Magnitude > 0.08 or vert ~= 0
	if t < liftUntil then
		target = Vector3.new(target.X, math.max(target.Y, LIFT_SPEED), target.Z)
		input = true
	elseif not input then
		-- (hanging in the air: a slow drift, a little bob)
		target = Vector3.new(math.noise(t * 0.25, 1.7) * 2.4, math.sin(t * 1.4) * 0.5, math.noise(t * 0.25, 8.3) * 2.4)
	end
	-- The last seconds: down to the ground, whatever you do.
	if ending then
		local need = math.clamp(math.max(above, 0) / math.max(left - 2, 0.3), DESCENT_MIN, DESCENT_MAX)
		if above < SOFT then
			need = math.min(need, math.max(3, above * 0.9))
		end
		target = Vector3.new(target.X, -need, target.Z)
	end
	-- Not over the ceiling; slow toward the ground; the town's edges push back.
	if above > O.Ceiling - 30 and target.Y > 0 then
		target = Vector3.new(target.X, target.Y * math.clamp((O.Ceiling - above) / 30, 0, 1), target.Z)
	end
	if above > O.Ceiling then
		target = Vector3.new(target.X, math.min(target.Y, -(above - O.Ceiling) * 2), target.Z)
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
	local rate = O.Speed / math.max(O.Ramp, 0.05)
	if target.Magnitude < vel.Magnitude then
		rate *= DECEL
	end
	vel = toward(vel, target, rate * dt)
	v.VectorVelocity = vel
	-- Facing where the camera looks (flat), leaning into the way you go.
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.05 then
		yaw = flat.Unit
	end
	local base = CFrame.lookAt(Vector3.zero, yaw)
	local hv = Vector3.new(vel.X, 0, vel.Z)
	local fwd = math.clamp(hv:Dot(yaw) / O.Speed, -1, 1)
	local side = math.clamp(hv:Dot(base.RightVector) / O.Speed, -1, 1)
	local fp = firstPerson(c)
	local lean = math.rad(if fp then LEAN_FP else LEAN_TP)
	o.CFrame = base * CFrame.Angles(-fwd * lean, 0, -side * lean * 0.35)
	-- The wind past you.
	if wind then
		local k = math.clamp(vel.Magnitude / O.Speed, 0, 1)
		wind.Volume = 0.32 * k
		wind.PlaybackSpeed = 0.3 + 0.25 * k
	end
	-- Down: at your feet, nothing held (the last seconds: whatever's held), not lifting off.
	local settled = above <= 0.6 and vel.Y <= 0.5 and t >= liftUntil and (ending or not input)
	groundedFor = if settled then groundedFor + dt else 0
	if groundedFor >= LAND_HOLD then
		disengage()
	end
end

-- Fire from the fingertips ------------------------------------------------------------------------------

local function fingertip(c: Model): Vector3?
	local hand = (c:FindFirstChild("LeftHand") or c:FindFirstChild("Left Arm")) :: BasePart?
	if not hand or not hand:IsA("BasePart") then
		local head = c:FindFirstChild("Head") :: BasePart?
		return head and head.Position
	end
	return (hand.CFrame * CFrame.new(0, -hand.Size.Y / 2 - 0.15, 0)).Position
end

local function canFire(): boolean
	if not flying then
		return false
	end
	local hotbar = ctx and ctx.Hotbar
	local item = if hotbar and typeof(hotbar.equipped) == "function" then hotbar.equipped() else "Flashlight"
	return item == "Flashlight" or item == "Bat"
end

local function shoot(gap: number)
	local t = os.clock()
	if t - lastFire < gap then
		return
	end
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local cam = workspace.CurrentCamera
	if not c or not head or not cam then
		return
	end
	local from = fingertip(c)
	if not from then
		return
	end
	lastFire = t
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	-- Where it'll land, near enough as the server casts it: through every player and the glass, as
	-- far as its Range or the town's edge.
	local skip: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(skip, p.Character)
		end
	end
	for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
		table.insert(skip, pane)
	end
	rayParams.FilterDescendantsInstances = skip
	local reach = Shared.fireReach(origin, look, (origin - head.Position).Magnitude + O.Range)
	local hit = workspace:Raycast(origin, look * reach, rayParams)
	local to = if hit then hit.Position else origin + look * reach
	pcall(Flame.fireball, from, to, O.BoltSpeed)
	Net.Request:FireServer("Drive", {
		career = "Oxygen",
		fire = true,
		look = look,
		origin = origin,
		head = head.Position,
		hand = from,
	})
end

-- (UI/Hotbar.addIntercept: the click, flying with empty hands. `repeated`: not a fresh click but
-- the hotbar's own repeat of one held down, or E, with the bat in hand: the held pace.)
local function mine(repeated: boolean): boolean
	if not canFire() then
		return false
	end
	if repeated then
		shoot(O.Cooldown)
	else
		held = true
		shoot(O.ClickGap)
	end
	return true
end

-- Is E down as the fire's key: nothing typed into, and no prompt in reach for it to work first?
local function keyDown(): boolean
	return UserInputService:IsKeyDown(FIRE_KEY)
		and UserInputService:GetFocusedTextBox() == nil
		and not Reach.busy(FIRE_KEY)
end

local function stillHeld(): boolean
	if not held then
		return false
	end
	local C = ctx and ctx.Controls
	if C and ((C.isCursorFree and C.isCursorFree()) or (C.isMenuOpen and C.isMenuOpen())) then
		return false
	end
	local mouse = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	local pad = false
	pcall(function()
		pad = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR2)
	end)
	-- (The hotbar's own word on it too: the touch Use button, E with a weapon in hand.)
	local hotbar = ctx and ctx.Hotbar
	local bar = hotbar ~= nil and typeof(hotbar.isHeld) == "function" and hotbar.isHeld() == true
	held = mouse or pad or bar or keyDown() -- (let go: a touch tap is one fireball)
	return held
end

-- E pressed, flying with empty hands: a fireball, and more while it's held. (With the bat in hand
-- the hotbar sends E through `mine` as well: lastFire keeps the two to one fireball.)
local function onKey(input: InputObject, processed: boolean)
	if processed or input.KeyCode ~= FIRE_KEY or not canFire() or Reach.busy(FIRE_KEY) then
		return
	end
	local C = ctx and ctx.Controls
	if C and ((C.isCursorFree and C.isCursorFree()) or (C.isMenuOpen and C.isMenuOpen())) then
		return
	end
	held = true
	shoot(O.ClickGap)
end

-- The breath you hear, and the screen ------------------------------------------------------------------

local function breathing(c: Model?)
	local u = untilT()
	if not u or not Shared.oxygenActive(player) then
		panted = false
		shade(0, 0)
		return
	end
	local n = now()
	local left = u - n
	local drop = lastDrop
	if not flying then
		local _, h, r = bodyOf()
		drop = if c and h and r then heights(c, h, r) else 0
	end
	local warnFor = math.max(O.Warn, drop / 70 + 1.5)
	local k = if left < warnFor then math.clamp(1 - left / warnFor, 0, 1) else 0
	local t = os.clock()
	if n >= breathEnd() and t >= nextBreath then
		if k > 0 then
			nextBreath = t + 1.1 - 0.35 * k
			play(if math.random() < 0.5 then "CareerOxygenInhale" else "CareerOxygenExhale", {
				Volume = 0.16 + 0.2 * k,
				PlaybackSpeed = 0.82 + math.random() * 0.12,
			})
		else
			nextBreath = t + 3.2 + math.random() * 0.6
			play("CareerOxygenExhale", { Volume = 0.1, PlaybackSpeed = 0.88 + math.random() * 0.08 })
		end
	end
	if left < 3 and not panted then
		panted = true
		play("CareerOxygenPant", { Volume = 0.26, PlaybackSpeed = 0.9 })
	end
	-- (The mask's fog in first person: a breath's mist at the bottom of the view; the mask itself
	-- out of your eyes.)
	local mist = 0
	local fp = c ~= nil and firstPerson(c)
	if fp then
		local phase = (math.sin(t * (if k > 0 then 5.5 else 2)) + 1) / 2
		mist = 0.35 + 0.65 * phase
	end
	local mask = c and c:FindFirstChild("CareerOxygenMask")
	if mask and (fp or maskHidden) then
		maskHidden = fp
		for _, p in mask:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = if fp then 1 else 0
			end
		end
	end
	shade(k, mist)
end

-- The loop ----------------------------------------------------------------------------------------------

local function step(dt: number)
	local c, h, r = bodyOf()
	if flying then
		if not armed() then
			disengage()
		else
			fly(dt)
			if flying and stillHeld() and canFire() then
				shoot(O.Cooldown)
			end
		end
	elseif c and h and r and armed() then
		local t = os.clock()
		local drop, stand = heights(c, h, r)
		if pendingLift then
			pendingLift = false
			engage(drop <= stand + 1.5)
		elseif t - jumpAt < 0.35 then
			jumpAt = -99
			engage(true)
		elseif drop > stand + OFF_EDGE and t - landedAt > REARM and h.FloorMaterial == Enum.Material.Air then
			engage(false)
		end
	end
	if not flying then
		held = false
	end
	breathing(c)
end

-- Contract ----------------------------------------------------------------------------------------------

function Oxygen.init(c: any)
	if inited then
		return
	end
	inited = true
	ctx = c
	player:GetAttributeChangedSignal("CareerOxygenAt"):Connect(function()
		-- (a fresh breath: up you go once it's taken)
		pendingLift = typeof(player:GetAttribute("CareerOxygenAt")) == "number"
		nextBreath = 0
		panted = false
	end)
	player:GetAttributeChangedSignal("CareerOxygenUntil"):Connect(function()
		panted = false
	end)
	UserInputService.JumpRequest:Connect(function()
		jumpAt = os.clock()
	end)
	UserInputService.InputBegan:Connect(onKey)
	player.CharacterAdded:Connect(function()
		-- (a new body: the old one's constraints went with it)
		flying = false
		att, lv, ao = nil, nil, nil
		vel = Vector3.zero
		unbind()
		if wind then
			wind:Destroy()
			wind = nil
		end
		held = false
		pendingLift = false
		landedAt = os.clock()
	end)
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("[Career/Oxygen] client:", err)
			pcall(disengage)
		end
	end)
	-- The click (hotbar), after whatever's there (client Carry first).
	local hotbar = c and c.Hotbar
	if not hotbar then
		return
	end
	hotbar.addIntercept(mine, 3)
end

return Oxygen
