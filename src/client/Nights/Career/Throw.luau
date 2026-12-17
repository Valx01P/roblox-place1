-- ModuleScript → Client.Nights.Career.Throw
-- The grenade's aim, the blast and the torch on screen (server Career/Grenades and Tools; docs/
-- CAREER.md, phase 2, part C).
--   • Grenade out (CareerGrenade) and one left: hold click (R2) and a thin arc runs from your hand
--     to where it'll land first, with a ring there; let go and it's thrown ("Drive" { career =
--     "Grenade", start, look }). Right-click (B) puts the arm down. On touch: tap Use to aim, tap
--     again to throw. The arc uses the same Shared Grenades numbers, your own velocity and
--     workspace.Gravity as the server's ball, and skips the panes (it goes through glass).
--     Carry's Hotbar.intercept hands the press here (Throw.intercept) when it isn't Carry's own.
--     2026-12-16: the same line and ring, fainter, are Career/Carry's arc for what's in your
--     hands (Throw.line / Throw.lineOff; Shared.CareerCarry's ARC, where the owner's words are),
--     so the two read as one. A grenade being aimed has them first.
--   • "CareerBlast" (pos, radius): a short fireball and flash, smoke, sparks, the boom and what
--     comes down after, and the camera shaken by how close you were.
--   • Safes and steel doors ("CareerTorchable") with the "Torching" attribute: sparks and a hard
--     white flicker, at the model's TorchAt (a world CFrame facing out) if it has one, else on a
--     safe door's face.
--   • Phase 2d: the smoke bomb (CareerSmokeBomb) aims and throws the same way ("Drive" { kind =
--     "SmokeBomb" }). Its cloud: every part tagged "CareerSmoke" (attrs Radius, Time, Start =
--     server time) gets a thick grey cloud of big soft particles that swells for a few seconds,
--     stops coming at the end and thins away. A few hundred particles a cloud at most, fewer when
--     several are up at once.
--   • Phase 2e: the molotov (CareerMolotov) aims and throws the same way ("Drive" { kind =
--     "Molotov" }); its arc stops at the first pane (it breaks there). Its burst: client
--     Career/Arms.
-- Inert unless GameState.Mode == "Career".

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the arc a thrown thing leaves)

local Throw = {}

-- What's thrown with the arc: the hotbar item → its gear (and the server's kind).
local THROWN: { [string]: string } = {
	CareerGrenade = "Grenade",
	CareerSmokeBomb = "SmokeBomb",
	CareerMolotov = "Molotov", -- (phase 2e: Career/Arms)
}
if Shared.Arsenal then
	-- (The arsenal's plasma grenade: aimed and thrown the same way; server Career/Arsenal takes it.)
	THROWN[Shared.Arsenal.Grenade.item] = Shared.Arsenal.Grenade.id
end
local SMOKE_TAG = "CareerSmoke"
local SMOKE_GROW = 3 -- (the server's: seconds to full size)
local SMOKE_COLOR = Color3.fromRGB(132, 132, 130)
local G = Shared.Grenades or { Speed = 85, Loft = 12, Forward = 1.6, Fuse = 2.5, Radius = 14 }
local CARRY = 1 -- (the server's: × your own velocity it leaves your hand with)
local SEGMENTS = 28
local STEP = 1 / 30
local MAX_TIME = 3
local ARC_COLOR = Color3.fromRGB(232, 226, 212)
local HINT_COLOR = Color3.fromRGB(226, 218, 204)
local WINDOW_TAG = "CareerWindow"
local SAFE_TAG = "CareerSafe"
local TORCHABLE_TAG = "CareerTorchable"

local player = Players.LocalPlayer
local gs = Net.gameState()
local ctx: any = nil

local aiming = false
local aimBy: "mouse" | "pad" | "touch" | nil = nil
local beams: { Beam } = {}
local points: { Attachment } = {}
local ring: CylinderHandleAdornment? = nil
local ringPart: BasePart? = nil
local hint: TextLabel? = nil

local function here(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

local function equipped(): string
	local hb = ctx and ctx.Hotbar
	if hb and typeof(hb.equipped) == "function" then
		return hb.equipped()
	end
	return player:GetAttribute("Equipped") or ""
end

local function count(gear: string?): number
	if not gear then
		return 0
	end
	local f = Shared.count
	if typeof(f) == "function" then
		local ok, n = pcall(f, player, gear)
		if ok and typeof(n) == "number" then
			return n
		end
	end
	local n = player:GetAttribute("CareerCount_" .. gear)
	return if typeof(n) == "number" then n else 0
end

local function canThrow(): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return here()
		and gs:GetAttribute("CareerPhase") == "Heist"
		and player:GetAttribute("Status") == "Alive"
		and h ~= nil
		and h.Health > 0
		and h.SeatPart == nil
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("Hidden")
		and not player:GetAttribute("CareerDowned")
		and THROWN[equipped()] ~= nil
		and count(THROWN[equipped()]) > 0
end

local function head(): BasePart?
	local c = player.Character
	return c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

local function look(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.LookVector else Vector3.zAxis
end

-- The arc ------------------------------------------------------------------------------------------

local function build()
	if #points > 0 then
		return
	end
	local terrain = workspace.Terrain
	for i = 1, SEGMENTS + 1 do
		local a = Instance.new("Attachment")
		a.Name = "CareerArc" .. i
		a.Parent = terrain
		points[i] = a
	end
	for i = 1, SEGMENTS do
		local b = Instance.new("Beam")
		b.Attachment0 = points[i]
		b.Attachment1 = points[i + 1]
		b.Width0 = 0.09
		b.Width1 = 0.09
		b.FaceCamera = true
		b.Segments = 1
		b.Color = ColorSequence.new(ARC_COLOR)
		-- (fainter toward the end)
		local t0 = 0.35 + 0.45 * (i - 1) / SEGMENTS
		local t1 = 0.35 + 0.45 * i / SEGMENTS
		b.Transparency = NumberSequence.new(t0, t1)
		b.LightEmission = 0.3
		b.Enabled = false
		b.Parent = points[i]
		beams[i] = b
	end
	local p = Instance.new("Part")
	p.Name = "CareerAimRing"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Parent = workspace.CurrentCamera
	ringPart = p
	local r = Instance.new("CylinderHandleAdornment")
	r.Name = "Ring"
	r.Adornee = p
	r.Radius = 1.3
	r.InnerRadius = 1.05
	r.Height = 0.04
	r.Color3 = ARC_COLOR
	r.Transparency = 0.35
	r.AlwaysOnTop = false
	r.ZIndex = 1
	r.Visible = false
	r.Parent = p
	ring = r
end

-- How see-through the line and the ring are: the grenade's own, or `extra` fainter (Carry's).
local faint = 0
local function arcStyle(extra: number)
	if extra == faint then
		return
	end
	faint = extra
	for i, b in beams do
		local t0 = 0.35 + 0.45 * (i - 1) / SEGMENTS + extra
		local t1 = 0.35 + 0.45 * i / SEGMENTS + extra
		b.Transparency = NumberSequence.new(math.min(t0, 0.97), math.min(t1, 0.97))
	end
	if ring then
		ring.Transparency = math.min(0.35 + extra, 0.9)
	end
end

local function showArc(on: boolean)
	for _, b in beams do
		b.Enabled = false
	end
	if ring then
		ring.Visible = false
	end
	if hint then
		hint.Visible = on
	end
end

local function params(): RaycastParams
	local ignore: { Instance } = {}
	if player.Character then
		table.insert(ignore, player.Character)
	end
	-- (A molotov breaks on the glass, so its arc stops there; the others go through.)
	if THROWN[equipped()] ~= "Molotov" then
		for _, pane in CollectionService:GetTagged(WINDOW_TAG) do
			table.insert(ignore, pane)
		end
	end
	local cam = workspace.CurrentCamera
	if cam then
		table.insert(ignore, cam)
	end
	local q = RaycastParams.new()
	q.FilterType = Enum.RaycastFilterType.Exclude
	q.FilterDescendantsInstances = ignore
	q.RespectCanCollide = true
	return q
end

-- Where it goes (the server's ball, the same numbers): the path up to its first touch.
local function trace(): ({ Vector3 }, RaycastResult?)
	local h = head()
	local path = {}
	if not h then
		return path, nil
	end
	local dir = look()
	local pos = h.Position + dir * (G.Forward or 1.6)
	local vel = dir * (G.Speed or 85) + Vector3.new(0, G.Loft or 12, 0)
	local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if r then
		vel += r.AssemblyLinearVelocity * CARRY -- (you're going somewhere too: flying, fast)
	end
	local g = Vector3.new(0, -workspace.Gravity, 0)
	local q = params()
	table.insert(path, pos)
	local t = 0
	while t < MAX_TIME do
		local nextVel = vel + g * STEP
		local nextPos = pos + (vel + nextVel) * 0.5 * STEP
		local hit = workspace:Raycast(pos, nextPos - pos, q)
		if hit then
			table.insert(path, hit.Position)
			return path, hit
		end
		table.insert(path, nextPos)
		pos, vel = nextPos, nextVel
		t += STEP
	end
	return path, nil
end

-- The line over `path` and the ring where it ends, flat on what it meets there (`at` and its
-- `normal`; nil: no ring).
local function lay(path: { Vector3 }, at: Vector3?, normal: Vector3?)
	-- (SEGMENTS beams over the path, evenly by index)
	local n = #path
	for i = 1, SEGMENTS + 1 do
		local f = (i - 1) / SEGMENTS * (n - 1) + 1
		local lo = math.floor(f)
		local hi = math.min(lo + 1, n)
		local k = f - lo
		points[i].WorldPosition = path[lo]:Lerp(path[hi], k)
	end
	for _, b in beams do
		b.Enabled = true
	end
	if ring and ringPart then
		if at and normal then
			ringPart.CFrame = CFrame.lookAt(at + normal * 0.06, at + normal * 1.06)
			ring.Visible = true
		else
			ring.Visible = false
		end
	end
end

local function drawArc()
	local path, hit = trace()
	if #path < 2 then
		showArc(false)
		return
	end
	arcStyle(0)
	lay(path, if hit then hit.Position else nil, if hit then hit.Normal else nil)
end

-- Career/Carry's arc for what's in your hands (Shared.CareerCarry's ARC): `path`, the ring at
-- `at`, `extra` more see-through than the grenade's. False: not drawn (a grenade's being aimed).
function Throw.line(path: { Vector3 }, at: Vector3?, normal: Vector3?, extra: number): boolean
	if aiming or #path < 2 then
		return false
	end
	build()
	arcStyle(extra)
	lay(path, at, normal)
	return true
end

function Throw.lineOff()
	if aiming then
		return
	end
	for _, b in beams do
		b.Enabled = false
	end
	if ring then
		ring.Visible = false
	end
end

local function stopAim()
	aiming = false
	aimBy = nil
	showArc(false)
end

local function throwNow()
	if not aiming then
		return
	end
	stopAim()
	if not canThrow() then
		return
	end
	local h = head()
	if not h then
		return
	end
	local dir = look()
	Net.Request:FireServer("Drive", {
		career = "Grenade",
		kind = THROWN[equipped()],
		start = h.Position + dir * (G.Forward or 1.6),
		look = dir,
	})
	local avatar = ctx and ctx.Avatar
	if avatar and typeof(avatar.swing) == "function" then
		avatar.swing()
	end
end

-- Carry's hotbar intercept hands each press on here: true if it's the grenade's (or the smoke
-- bomb's).
function Throw.intercept(repeated: boolean): boolean
	if not here() or THROWN[equipped()] == nil then
		if aiming then
			stopAim()
		end
		return false
	end
	if repeated then
		return aiming
	end
	if aiming then
		if aimBy == "touch" then
			throwNow() -- (touch: the second tap throws)
		end
		return true
	end
	if not canThrow() then
		return false -- (none left: the hotbar says so)
	end
	build()
	aiming = true
	local last = UserInputService:GetLastInputType()
	aimBy = if last == Enum.UserInputType.Touch
		then "touch"
		elseif last.Name:sub(1, 7) == "Gamepad" then "pad"
		else "mouse"
	if hint then
		hint.Text = if aimBy == "touch"
			then "Tap Use again · throw"
			elseif aimBy == "pad" then "Release · throw     B · cancel"
			else "Release · throw     Right-click · cancel"
	end
	showArc(true)
	return true
end

function Throw.isAiming(): boolean
	return aiming
end

-- The blast ----------------------------------------------------------------------------------------

local function tween(inst: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Linear), props):Play()
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local shakeUntil = 0
local shakeAmp = 0
local function shake(amount: number, time: number)
	local t = os.clock()
	if amount <= shakeAmp * math.max(0, (shakeUntil - t) / time) then
		return
	end
	shakeAmp = amount
	shakeUntil = t + time
	local start = t
	RunService:UnbindFromRenderStep("CareerBlastShake")
	RunService:BindToRenderStep("CareerBlastShake", Enum.RenderPriority.Camera.Value + 3, function()
		local now = os.clock()
		local cam = workspace.CurrentCamera
		local scares = ctx and ctx.Scares
		if now >= shakeUntil or not cam then
			shakeAmp = 0
			RunService:UnbindFromRenderStep("CareerBlastShake")
			return
		end
		if scares and typeof(scares.isCameraLocked) == "function" and scares.isCameraLocked() then
			return
		end
		local k = shakeAmp * (1 - (now - start) / time) ^ 2
		cam.CFrame *= CFrame.Angles(
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k * 0.5
		)
	end)
end

-- (The oxygen's fireballs come ten a second, 2026-12-13: a blast within BLAST_CROWD of the last
-- goes lighter: no shadows off its flash, a third of the smoke and sparks, a quieter boom and no
-- debris coming down after it.)
local BLAST_CROWD = 0.3
local lastBlast = -99

local function blast(pos: Vector3, radius: number)
	local crowded = os.clock() - lastBlast < BLAST_CROWD
	lastBlast = os.clock()
	local holder = Instance.new("Part")
	holder.Name = "CareerBlast"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.CFrame = CFrame.new(pos)
	holder.Parent = workspace
	game:GetService("Debris"):AddItem(holder, 9)
	-- The flash.
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 196, 130)
	light.Brightness = 9
	light.Range = 46
	light.Shadows = not crowded
	light.Parent = holder
	tween(light, 0.55, { Brightness = 0 }, Enum.EasingStyle.Quad)
	-- The fireball: quick, then gone into the smoke.
	local ball = Instance.new("Part")
	ball.Name = "Fire"
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = Color3.fromRGB(255, 150, 70)
	ball.Size = Vector3.new(1.5, 1.5, 1.5)
	ball.CFrame = CFrame.new(pos)
	ball.Transparency = 0.1
	ball.Parent = holder
	local size = math.clamp(radius * 0.7, 6, 12)
	tween(ball, 0.22, { Size = Vector3.new(size, size, size), Transparency = 0.55 }, Enum.EasingStyle.Quad)
	task.delay(0.22, function()
		if ball.Parent then
			tween(ball, 0.25, { Transparency = 1, Color = Color3.fromRGB(80, 60, 50) })
		end
	end)
	local att = Instance.new("Attachment")
	att.Parent = holder
	local smoke = emitter(att, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(64, 60, 56), Color3.fromRGB(110, 106, 100)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3),
			NumberSequenceKeypoint.new(1, 11),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(2.5, 4.5),
		Speed = NumberRange.new(6, 16),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, 3, 0),
		Drag = 2.5,
		RotSpeed = NumberRange.new(-30, 30),
		Rotation = NumberRange.new(0, 360),
		LightInfluence = 1,
	})
	local sparks = emitter(att, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(255, 200, 120)),
		Size = NumberSequence.new(0.25, 0),
		Lifetime = NumberRange.new(0.4, 1.1),
		Speed = NumberRange.new(30, 60),
		SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.3, 0),
		Drag = 1,
		LightEmission = 1,
	})
	local dust = emitter(att, {
		Texture = "rbxasset://textures/particles/smoke_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(120, 108, 92)),
		Size = NumberSequence.new(1.5, 4),
		Transparency = NumberSequence.new(0.4, 1),
		Lifetime = NumberRange.new(1, 2),
		Speed = NumberRange.new(18, 30),
		SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.15, 0),
		Drag = 3,
	})
	smoke:Emit(if crowded then 9 else 26)
	sparks:Emit(if crowded then 15 else 45)
	dust:Emit(if crowded then 5 else 16)
	-- The sound: the boom, then what comes down.
	local audio = ctx and ctx.Audio
	if audio then
		local volume = if crowded then 1.1 else 1.6
		audio.playAt("CareerBlast", pos, { Volume = volume, RollOffMaxDistance = 600, RollOffMinDistance = 20 })
		if not crowded then
			task.delay(0.35, function()
				audio.playAt("CareerBlastDebris", pos, { Volume = 0.8, RollOffMaxDistance = 220 })
			end)
		end
	end
	-- The shake, by how close.
	local h = head()
	if h then
		local d = (h.Position - pos).Magnitude
		local k = math.clamp(1 - d / 140, 0, 1)
		if k > 0 then
			shake(0.09 * k * k + 0.01, 0.5 + 0.6 * k)
		end
	end
end

-- The torch at a safe ------------------------------------------------------------------------------

local torches: { [Model]: { Instance } } = {}

local function torchOn(safe: Model)
	if torches[safe] then
		return
	end
	local door = safe:FindFirstChild("Door", true)
	local at: BasePart? = if door and door:IsA("BasePart")
		then door
		elseif safe.PrimaryPart then safe.PrimaryPart
		else nil
	if not at then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "CareerTorchFx"
	local spot = safe:GetAttribute("TorchAt")
	if typeof(spot) == "CFrame" then
		att.Parent = at
		att.WorldCFrame = spot -- (the server's: the lock, on the torcher's side)
	else
		-- (on the door's face, toward the outside: its -Z, where the dial is; a small offset)
		att.Position = Vector3.new(at.Size.X * 0.32, 0.2, -at.Size.Z / 2 - 0.05)
		att.Parent = at
	end
	local sparks = emitter(att, {
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(255, 236, 190), Color3.fromRGB(255, 150, 60)),
		Size = NumberSequence.new(0.12, 0),
		Lifetime = NumberRange.new(0.25, 0.7),
		Speed = NumberRange.new(6, 14),
		SpreadAngle = Vector2.new(55, 55),
		EmissionDirection = Enum.NormalId.Front,
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.4, 0),
		LightEmission = 1,
		Rate = 70,
	})
	sparks.Enabled = true
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(214, 228, 255)
	light.Range = 14
	light.Brightness = 3
	light.Shadows = true
	light.Parent = att
	torches[safe] = { att }
	task.spawn(function()
		while torches[safe] and att.Parent do
			light.Brightness = 2 + math.random() * 3
			task.wait(0.04 + math.random() * 0.06)
		end
	end)
end

local function torchOff(safe: Model)
	local list = torches[safe]
	torches[safe] = nil
	for _, x in list or {} do
		x:Destroy()
	end
end

local watched: { [Instance]: boolean } = {}
local function watchSafe(safe: Instance)
	if not safe:IsA("Model") or watched[safe] then
		return
	end
	watched[safe] = true
	local function sync()
		if safe:GetAttribute("Torching") then
			torchOn(safe)
		else
			torchOff(safe)
		end
	end
	safe:GetAttributeChangedSignal("Torching"):Connect(sync)
	-- (A new town every heist: the old one's safes and doors go with it, and so does their entry.)
	safe.AncestryChanged:Connect(function()
		if not safe:IsDescendantOf(game) then
			watched[safe] = nil
			torchOff(safe)
		end
	end)
	sync()
end

-- Smoke ------------------------------------------------------------------------------------------

local smokes: { [Instance]: { emitters: { ParticleEmitter }, rates: { number }, volume: BasePart } } = {}

local function smokeEmitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = emitter(parent, props)
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-8, 8)
	e.LightInfluence = 0.55
	e.LightEmission = 0
	e.Enabled = true
	return e
end

-- (several clouds up at once: each one thinner in particles, the same in size)
local function smokeShare(): number
	local n = 0
	for _ in smokes do
		n += 1
	end
	return 1 / math.max(1, n / 3)
end

local function rebalanceSmoke()
	local k = smokeShare()
	for _, s in smokes do
		for i, e in s.emitters do
			if e.Enabled then
				e.Rate = s.rates[i] * k
			end
		end
	end
end

local function endSmoke(cloud: Instance)
	local s = smokes[cloud]
	if not s then
		return
	end
	smokes[cloud] = nil
	for _, e in s.emitters do
		e.Enabled = false
	end
	-- (what's in the air drifts off on its own lifetime)
	game:GetService("Debris"):AddItem(s.volume, 10)
	rebalanceSmoke()
end

local function startSmoke(cloud: Instance)
	if smokes[cloud] or not cloud:IsA("BasePart") then
		return
	end
	local radius = tonumber(cloud:GetAttribute("Radius")) or G.SmokeRadius or 18
	local time = tonumber(cloud:GetAttribute("Time")) or G.SmokeTime or 25
	local start = tonumber(cloud:GetAttribute("Start")) or workspace:GetServerTimeNow()
	local age = workspace:GetServerTimeNow() - start
	if age >= time - 1 then
		return
	end
	-- The volume it comes out of: low and wide, a little above where the can went off.
	local full = Vector3.new(radius * 1.7, radius * 0.9, radius * 1.7)
	local volume = Instance.new("Part")
	volume.Name = "CareerSmokeVolume"
	volume.Anchored = true
	volume.CanCollide = false
	volume.CanQuery = false
	volume.CanTouch = false
	volume.CastShadow = false
	volume.Transparency = 1
	volume.CFrame = cloud.CFrame * CFrame.new(0, radius * 0.15, 0)
	volume.Size = if age >= SMOKE_GROW then full else Vector3.new(4, 3, 4)
	volume.Parent = workspace.CurrentCamera -- (ours alone: it outlives the server's part a moment)
	local body = smokeEmitter(volume, {
		Color = ColorSequence.new(SMOKE_COLOR, SMOKE_COLOR:Lerp(Color3.new(0, 0, 0), 0.12)),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 9),
			NumberSequenceKeypoint.new(1, 18),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0.05),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(7, 9),
		Speed = NumberRange.new(0.3, 1.4),
		Drag = 1.2,
		Acceleration = Vector3.new(0, 0.25, 0),
	})
	local wisps = smokeEmitter(volume, {
		Color = ColorSequence.new(SMOKE_COLOR:Lerp(Color3.new(1, 1, 1), 0.08)),
		Size = NumberSequence.new(4, 9),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(4, 6),
		Speed = NumberRange.new(1, 3),
		Drag = 0.8,
		Acceleration = Vector3.new(0, 0.6, 0),
	})
	-- (thick enough to hide in: a wall of it, not a haze; lower graphics settings cut it again)
	local rates = { 32, 10 }
	local emitters = { body, wisps }
	smokes[cloud] = { emitters = emitters, rates = rates, volume = volume }
	rebalanceSmoke()
	-- Swelling: the volume grows to its size (a late joiner sees it already full).
	if age < SMOKE_GROW then
		tween(volume, SMOKE_GROW - age, { Size = full }, Enum.EasingStyle.Quad)
		body:Emit(30)
	else
		body:Emit(110) -- (already thick)
		wisps:Emit(20)
	end
	-- Toward the end nothing more comes, and what's there thins away by the time it's done.
	local stopIn = (time - age) - 8.5
	task.delay(math.max(0, stopIn), function()
		local s = smokes[cloud]
		if s then
			for _, e in s.emitters do
				e.Enabled = false
			end
		end
	end)
	task.delay(math.max(0, time - age) + 0.5, function()
		endSmoke(cloud)
	end)
	cloud.AncestryChanged:Connect(function()
		if not cloud:IsDescendantOf(game) then
			endSmoke(cloud)
		end
	end)
end

-- Init ---------------------------------------------------------------------------------------------

local function makeHint()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CareerThrow"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 3
	local label = Instance.new("TextLabel")
	label.Name = "Hint"
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.new(0.5, 0, 0.5, 62) -- (under Carry's own hint)
	label.Size = UDim2.fromOffset(360, 18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.Gotham
	label.TextSize = 13
	label.TextColor3 = HINT_COLOR
	label.TextTransparency = 0.3
	label.TextStrokeTransparency = 0.85
	label.Text = ""
	label.Visible = false
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	hint = label
end

function Throw.init(c: any)
	ctx = c
	makeHint()
	if Trails.On then
		-- (client/Trails' GUN_TRAILS: a player's thrown ball, server Career/Grenades', leaves its
		-- arc in the air behind it. The officers' don't: Thrower 0.)
		local function thrown(ball: Instance)
			local by = ball:GetAttribute("Thrower")
			if ball:IsA("BasePart") and type(by) == "number" and by ~= 0 then
				local colors = Trails.Colors
				local plasma = ball:GetAttribute("Look") == "Plasma"
				local fire = ball:GetAttribute("Kind") == "Molotov"
				Trails.follow(
					ball,
					if plasma then colors.PlasmaGrenade elseif fire then colors.Napalm else colors.Grenade,
					2.5,
					1
				)
			end
		end
		CollectionService:GetInstanceAddedSignal("CareerThrown"):Connect(thrown)
		for _, ball in CollectionService:GetTagged("CareerThrown") do
			thrown(ball)
		end
	end
	UserInputService.InputEnded:Connect(function(input)
		if not aiming then
			return
		end
		if
			(aimBy == "mouse" and input.UserInputType == Enum.UserInputType.MouseButton1)
			or (aimBy == "pad" and input.KeyCode == Enum.KeyCode.ButtonR2)
		then
			throwNow()
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if
			aiming
			and (input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonB)
		then
			stopAim()
		end
	end)
	RunService.RenderStepped:Connect(function()
		if not aiming then
			return
		end
		if not canThrow() then
			stopAim()
			return
		end
		drawArc()
	end)
	player.CharacterAdded:Connect(stopAim)
	Net.Event.OnClientEvent:Connect(function(kind: any, a: any, b: any)
		if kind == "CareerBlast" and typeof(a) == "Vector3" then
			local ok, err = pcall(blast, a, if typeof(b) == "number" then b else G.Radius or 14)
			if not ok then
				warn("[Career] blast fx:", err)
			end
		end
	end)
	for _, s in CollectionService:GetTagged(SAFE_TAG) do
		watchSafe(s)
	end
	CollectionService:GetInstanceAddedSignal(SAFE_TAG):Connect(watchSafe)
	for _, d in CollectionService:GetTagged(TORCHABLE_TAG) do
		watchSafe(d)
	end
	CollectionService:GetInstanceAddedSignal(TORCHABLE_TAG):Connect(watchSafe)
	-- Smoke clouds.
	for _, cloud in CollectionService:GetTagged(SMOKE_TAG) do
		task.spawn(startSmoke, cloud)
	end
	CollectionService:GetInstanceAddedSignal(SMOKE_TAG):Connect(function(cloud)
		task.defer(startSmoke, cloud) -- (its attributes are there by then)
	end)
end

return Throw
