-- ModuleScript → Client.Nights.Career.Orbit
-- The orbital strike on your side (server Career/Orbit; the switch, the owner's words and every
-- number: ORBITAL_STRIKE and ORBIT in Shared.Nights.Career).
--   • Aiming, with the controller out (yours alone): a dashed line from the sky down to where a
--     strike would land (Shared.orbitMark from your click's own line: the server's rule, so what
--     you see is what it does), a thin ring as wide as the blast laid over whatever's there, and
--     a small one at its foot. All of it drawn wider the further off it is, so it reads from
--     anywhere. Where a strike can't be called (the sky, past its range, by base camp, off a job,
--     no beacon left, the brawl's wait), the line's red and thin with a cross at its foot and no
--     ring, and a click is a dead click and a blink of the square: nothing's sent, no words.
--   • Your click (client/Gun's Gun.onArsenalFor.Orbit, the shot already sent): the button goes
--     down, with a click.
--   • "CareerOrbit", "call", id, caller, mark, ground, when: a strike on its way, for everyone:
--     the line solid red, the ring red on the ground, beeps that quicken and a tone that rises, a
--     light in the sky over it, the caller's button and aerial lit; Shaft seconds before `when`
--     the shaft comes down.
--   • "CareerOrbit", "hit", id, mark, ground: it's landed. The blast's own look and boom are
--     Career/Grenades' "CareerBlast" (client Career/Throw); on top of it here: the flash, a ball
--     of fire, a shock ring along the ground and a dome, dust thrown out, a column of smoke that
--     stands Column seconds, burns on the ground for Scorch, a low boom and what rolls after it,
--     and the camera shaken by how near you are (ShakeReach).
--   • "CareerOrbit", "off", id: called off (the job ended first). "refused", why: yours wasn't
--     taken (the beacon's back): the dead click.
-- Inert with ORBITAL_STRIKE off.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Gun = require(script.Parent.Parent.Parent.Gun)

local Orbit = {}

local O: any = Shared.Orbit -- (nil with ORBITAL_STRIKE off: nothing below is reached)
local V: any = if O then O.Volume else {}
-- (The line's dashes: the first DASH studs long, each one after it DASH_GROW times the last, and
-- a gap GAP of its length after each: short where it lands, long up in the sky, so it's dashed
-- from close under it and from across the town.)
local DASH, DASH_GROW, GAP = 1.6, 1.07, 0.75
local RING = 48 -- pieces in the blast's ring
local AIM = Color3.fromRGB(150, 235, 255) -- (the line while you aim)
local CANT = Color3.fromRGB(255, 84, 70)
local RED = Color3.fromRGB(255, 44, 36) -- (a strike coming)
local LAMP = Color3.fromRGB(90, 255, 150) -- (the controller's lamp: ready)
local HOT = Color3.fromRGB(255, 236, 214)
local FIRE = Color3.fromRGB(255, 150, 70)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local UP = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder runs along its X: stood up)
local DENY_GAP = 0.3 -- seconds between two dead clicks
local DRAPE_GAP = 0.08 -- seconds between two layings of the aim's ring over what's there...
local DRAPE_MOVE = 0.75 -- ...and studs the mark has to have moved

local player = Players.LocalPlayer
local ctx: any = nil
local inited = false
local rng = Random.new()
local gs = Net.gameState()
local row: any = nil
local denyAt = -10
local pressAt = -10

local function tween(
	inst: Instance,
	time: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	dir: Enum.EasingDirection?
)
	TweenService
		:Create(inst, TweenInfo.new(time, style or Enum.EasingStyle.Linear, dir or Enum.EasingDirection.Out), props)
		:Play()
end

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

-- An unseen, anchored part to hang attachments, lights and particles on.
local function host(at: Vector3, life: number?): Part
	local p = Instance.new("Part")
	p.Name = "CareerOrbitFx"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	if life then
		Debris:AddItem(p, life)
	end
	return p
end

local function pin(h: Part, offset: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = offset
	a.Parent = h
	return a
end

local function line(a: Attachment, b: Attachment, color: Color3, clear: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(clear)
	beam.LightEmission = 0.3
	beam.LightInfluence = 0
	beam.Brightness = 1.2
	beam.Width0 = 0.3
	beam.Width1 = 0.3
	beam.Parent = a
	return beam
end

local function solid(name: string, kind: Enum.PartType, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = kind
	p.Material = material
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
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

-- The tops of things round `at`, `radius` out: RING heights, each over `at`'s own (a ring laid on
-- whatever's there). `skip`: what the lines pass through.
local drapeParams = RaycastParams.new()
drapeParams.FilterType = Enum.RaycastFilterType.Exclude
drapeParams.RespectCanCollide = true
drapeParams.IgnoreWater = true
local function drape(at: Vector3, radius: number, skip: { Instance }): { number }
	drapeParams.FilterDescendantsInstances = skip
	local heights: { number } = {}
	for i = 1, RING do
		local a = (i - 1) / RING * math.pi * 2
		local from = Vector3.new(at.X + math.cos(a) * radius, at.Y + 120, at.Z + math.sin(a) * radius)
		local hit = workspace:Raycast(from, Vector3.new(0, -260, 0), drapeParams)
		heights[i] = (if hit then hit.Position.Y - at.Y else 0) + 0.35
	end
	return heights
end

-- A ring of RING lines on `h`, `radius` out, at `heights` (nil: flat). Returns its points and lines.
local function ringOn(h: Part, radius: number, color: Color3, clear: number): ({ Attachment }, { Beam })
	local points: { Attachment } = {}
	local lines: { Beam } = {}
	for i = 1, RING do
		local a = (i - 1) / RING * math.pi * 2
		points[i] = pin(h, Vector3.new(math.cos(a) * radius, 0.35, math.sin(a) * radius))
	end
	for i = 1, RING do
		lines[i] = line(points[i], points[i % RING + 1], color, clear)
	end
	return points, lines
end

local function lay(points: { Attachment }, heights: { number })
	for i, a in points do
		local p = a.Position
		a.Position = Vector3.new(p.X, heights[i], p.Z)
	end
end

local function widths(lines: { Beam }, w: number)
	for _, b in lines do
		b.Width0 = w
		b.Width1 = w
	end
end

-- The controller in a player's hand ------------------------------------------------------------------

local function heldOf(p: any): Model?
	local c = typeof(p) == "Instance" and p:IsA("Player") and p.Character
	local m = c and c:FindFirstChild("Held" .. O.Id)
	return if m and m:IsA("Model") then m else nil
end

-- The button down, and up again.
local function press(p: any)
	local m = heldOf(p)
	if not m then
		return
	end
	for _, name in { "Button", "ButtonCap" } do
		local part = m:FindFirstChild(name)
		local w = part and part:FindFirstChild("HeldGrip")
		local rest, down = part and part:GetAttribute("Rest"), part and part:GetAttribute("Press")
		if w and w:IsA("Weld") and typeof(rest) == "CFrame" and typeof(down) == "CFrame" then
			tween(w, 0.06, { C0 = down }, Enum.EasingStyle.Quad)
			task.delay(0.24, function()
				if w.Parent then
					tween(w, 0.2, { C0 = rest }, Enum.EasingStyle.Quad)
				end
			end)
		end
	end
end

-- How many of `p`'s strikes are on their way: the button and the aerial's tip are lit while any is.
local litFor: { [Player]: number } = {}
-- The controller's lamp and the cross on its screen (the face its holder sees), one colour.
local function signal(m: Instance, color: Color3)
	for _, name in { "Lamp", "ScreenH", "ScreenV" } do
		local part = m:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Color = color
			local l = part:FindFirstChildOfClass("PointLight")
			if l then
				l.Color = color
			end
		end
	end
end

local function lit(p: any, on: boolean, flare: number?)
	local m = heldOf(p)
	if not m then
		return
	end
	local button, cap = m:FindFirstChild("Button"), m:FindFirstChild("ButtonCap")
	local tip = m:FindFirstChild("Tip")
	for _, part in { button, cap } do
		if part and part:IsA("BasePart") then
			part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			part.Color = if on then Color3.fromRGB(255, 58, 46) else Color3.fromRGB(214, 34, 34)
		end
	end
	signal(m, if on then RED else LAMP)
	local glow = button and button:FindFirstChildOfClass("PointLight")
	if glow then
		glow.Brightness = if on then 2.2 else 0
	end
	local tipLight = tip and tip:FindFirstChildOfClass("PointLight")
	if tipLight then
		tipLight.Range = if on then 9 else 4
		tipLight.Brightness = if on then (flare or 2.4) else 0.4
		if on and flare then
			tween(tipLight, 0.25, { Brightness = 2.4 })
		end
	end
end

-- Aiming ---------------------------------------------------------------------------------------------

-- Your own controller says it too, its lamp and the cross on its screen: green where a strike
-- can be called, red where it can't (a strike of yours on its way keeps them red).
local function lamp(can: boolean)
	if litFor[player] then
		return
	end
	local m = heldOf(player)
	if m then
		signal(m, if can then LAMP else CANT)
	end
end

local aim: {
	host: Part,
	dashes: { Beam },
	points: { Attachment },
	ring: { Beam },
	foot: CylinderHandleAdornment,
	cross: { Beam },
	shown: boolean,
	can: boolean,
	why: string?,
	at: Vector3?,
	drapedAt: Vector3?,
	drapedWhen: number,
	width: number,
}? =
	nil

local function buildAim()
	local h = host(Vector3.zero)
	h.Name = "CareerOrbitAim"
	local dashes: { Beam } = {}
	local y, len = 0.4, DASH
	while y < O.Sky do
		-- (fainter toward the sky)
		table.insert(
			dashes,
			line(pin(h, Vector3.new(0, y, 0)), pin(h, Vector3.new(0, y + len, 0)), AIM, 0.05 + 0.6 * y / O.Sky)
		)
		y += len * (1 + GAP)
		len *= DASH_GROW
	end
	local points, ring = ringOn(h, O.Radius, AIM, 0.3)
	local foot = Instance.new("CylinderHandleAdornment")
	foot.Name = "Foot"
	foot.Adornee = h
	foot.CFrame = CFrame.new(0, 0.3, 0) * CFrame.Angles(math.rad(90), 0, 0)
	foot.Height = 0.06
	foot.Radius = 2
	foot.InnerRadius = 1.7
	foot.Color3 = AIM
	foot.Transparency = 0.3
	foot.AlwaysOnTop = false
	foot.ZIndex = 1
	foot.Parent = h
	local cross: { Beam } = {}
	for _, turn in { 1, -1 } do
		table.insert(cross, line(pin(h, Vector3.new(-1, 0.4, -turn)), pin(h, Vector3.new(1, 0.4, turn)), CANT, 0.1))
	end
	aim = {
		host = h,
		dashes = dashes,
		points = points,
		ring = ring,
		foot = foot,
		cross = cross,
		shown = false, -- (neither yet: the first step says which)
		can = false,
		why = nil,
		at = nil,
		drapedAt = nil,
		drapedWhen = 0,
		width = 0,
	}
end

-- Where your click would start and point, as client/Gun.fire sends it and server/Gun.use takes it:
-- the camera's line; over the shoulder, from your head at whatever's under the crosshair; and
-- started where that line passes your head.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true
local function sight(): (Vector3?, Vector3?)
	local cam = workspace.CurrentCamera
	local c = player.Character
	local head = c and c:FindFirstChild("Head")
	if not (cam and c and head and head:IsA("BasePart")) then
		return nil, nil
	end
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	if ctx.Avatar.isShoulderView() then
		local start = origin + look * math.max(0, (head.Position - origin):Dot(look))
		sightParams.FilterDescendantsInstances = { c }
		local hit = workspace:Raycast(start, look * row.Range, sightParams)
		local target = if hit then hit.Position else start + look * row.Range
		local toTarget = target - head.Position
		if toTarget.Magnitude > 2 then
			look = toTarget.Unit
			origin = head.Position
		end
	end
	local from = head.Position
	if (origin - from).Magnitude < 24 then
		local onRay = origin + look * math.max(0, (from - origin):Dot(look))
		if (onRay - from).Magnitude < 1.5 then
			from = onRay
		end
	end
	return from, look
end

-- Is the controller out, in hands that could use it?
local function out(): boolean
	return ctx.Hotbar.equipped() == O.Id
		and player:GetAttribute("Status") == "Alive"
		and not player:GetAttribute("Ragdoll")
		and not player:GetAttribute("InCutscene")
		and Config.has(player, O.Id)
end

-- Why a click now would do nothing, apart from where it's aimed (nil: it would).
local function held(): string?
	if not heist() then
		return "job"
	end
	local readyAt = player:GetAttribute("OrbitReadyAt")
	if typeof(readyAt) == "number" and readyAt > workspace:GetServerTimeNow() then
		return "wait"
	end
	if not Config.endless(player, row) then
		local n = player:GetAttribute(row.AmmoAttr)
		if typeof(n) ~= "number" or n <= 0 then
			return "empty"
		end
	end
	return nil
end

local function showAim(on: boolean)
	local a = aim
	if not a or a.shown == on then
		return
	end
	a.shown = on
	for _, b in a.dashes do
		b.Enabled = on
	end
	for _, b in a.ring do
		b.Enabled = on and a.can
	end
	for _, b in a.cross do
		b.Enabled = on and not a.can
	end
	a.foot.Visible = on and a.can
end

local function aimStep()
	if not out() then
		if aim then
			aim.at = nil
			showAim(false)
		end
		return
	end
	if not aim then
		buildAim()
	end
	local a = aim :: any
	local from, look = sight()
	local cam = workspace.CurrentCamera
	if not (from and look and cam) then
		a.at = nil
		showAim(false)
		return
	end
	local skip: { Instance } = { player.Character :: Instance, cam }
	local mark, why, where = Shared.orbitMark(from, look, skip)
	why = why or held()
	local at = mark or where
	a.why = why
	a.at = if why then nil else mark
	if not at then
		showAim(false) -- (the open sky, nothing under it)
		return
	end
	local can = why == nil
	if a.can ~= can or not a.shown then
		a.can = can
		a.shown = false
		showAim(true)
		local color = ColorSequence.new(if can then AIM else CANT)
		for _, b in a.dashes do
			b.Color = color
		end
		lamp(can)
	end
	a.host.CFrame = CFrame.new(at)
	-- (As wide on your screen wherever it is: wider in studs the further off.)
	local d = (cam.CFrame.Position - at).Magnitude
	local w = math.clamp(d * 0.0075, 0.22, 3.4) * (if can then 1 else 1.15)
	if math.abs(w - a.width) > a.width * 0.04 then
		a.width = w
		widths(a.dashes, w)
		widths(a.ring, w * 0.55)
		widths(a.cross, w * 1.2)
		local r = math.clamp(d * 0.022, 1.6, 10)
		a.foot.Radius = r
		a.foot.InnerRadius = r * 0.86
		local half = r * 0.9
		for i, b in a.cross do
			local turn = if i == 1 then 1 else -1
			(b.Attachment0 :: Attachment).Position = Vector3.new(-half, 0.4, -half * turn);
			(b.Attachment1 :: Attachment).Position = Vector3.new(half, 0.4, half * turn)
		end
	end
	if can then
		local t = os.clock()
		if not a.drapedAt or (t - a.drapedWhen >= DRAPE_GAP and (a.drapedAt - at).Magnitude >= DRAPE_MOVE) then
			a.drapedAt = at
			a.drapedWhen = t
			lay(a.points, drape(at, O.Radius, skip))
		end
	end
end

-- A dead click: the controller's out and can't be used (no words: the square blinks).
local function deny()
	local t = os.clock()
	if t - denyAt < DENY_GAP then
		return
	end
	denyAt = t
	ctx.Audio.play("GunDry", { Volume = V.No, PlaybackSpeed = 0.8 })
	if typeof(ctx.Hotbar.blink) == "function" then
		ctx.Hotbar.blink(O.Id)
	end
end

-- UI/Hotbar's intercept: a click with the controller out where nothing can be called is a dead
-- click, and nothing's sent (no beacon's risked on the server's refusal, no cooldown's started).
local function intercept(repeated: boolean): boolean
	if not out() then
		return false
	end
	local a = aim
	if a and a.at then
		return false -- (a strike can be called there: the click's the gun's own)
	end
	if not repeated then
		deny()
	end
	return true
end

-- client/Gun's hook: your click with it out, the call already sent.
local function fired(_gun: any, _muzzle: Vector3, _origin: Vector3, _look: Vector3, empty: boolean)
	if empty then
		deny()
		return
	end
	pressAt = os.clock()
	press(player)
	ctx.Audio.play("CareerOrbitBeep", { Volume = V.Press, PlaybackSpeed = 0.7 })
end

-- A strike coming --------------------------------------------------------------------------------------

local coming: { [number]: { host: Part, conn: RBXScriptConnection?, by: any, alive: boolean, shaft: { Part } } } = {}

local function shake(amount: number, time: number)
	local start = os.clock()
	local name = "CareerOrbitShake" .. tostring(start)
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 4, function()
		local now = os.clock()
		local cam = workspace.CurrentCamera
		local scares = ctx and ctx.Scares
		if now - start >= time or not cam then
			RunService:UnbindFromRenderStep(name)
			return
		end
		if scares and typeof(scares.isCameraLocked) == "function" and scares.isCameraLocked() then
			return
		end
		local k = amount * (1 - (now - start) / time) ^ 2
		cam.CFrame *= CFrame.Angles(
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k * 0.5
		)
	end)
end

local function unlit(by: any)
	if typeof(by) == "Instance" and by:IsA("Player") then
		litFor[by] = math.max(0, (litFor[by] or 1) - 1)
		if litFor[by] == 0 then
			litFor[by] = nil
			lit(by, false)
			if by == player and aim then
				aim.shown = false -- (its lamp's the aim's again: the next step sets it)
			end
		end
	end
end

-- The countdown's own things gone (the shaft stays to fade: `keepShaft`).
local function finish(id: number, keepShaft: boolean?)
	local s = coming[id]
	if not s then
		return
	end
	coming[id] = nil
	s.alive = false
	if s.conn then
		s.conn:Disconnect()
	end
	unlit(s.by)
	if keepShaft then
		for _, p in s.shaft do
			p.Parent = workspace
			tween(
				p,
				0.55,
				{ Transparency = 1, Size = Vector3.new(p.Size.X, p.Size.Y * 2.6, p.Size.Z * 2.6) },
				Enum.EasingStyle.Quad
			)
			Debris:AddItem(p, 0.7)
		end
	end
	s.host:Destroy()
end

local function call(id: any, by: any, mark: any, ground: any, landAt: any)
	if type(id) ~= "number" or typeof(mark) ~= "Vector3" or typeof(ground) ~= "Vector3" or type(landAt) ~= "number" then
		return
	end
	finish(id)
	local left = math.clamp(landAt - workspace:GetServerTimeNow(), 0.25, O.Delay + 0.5)
	local h = host(mark)
	local s = { host = h, conn = nil :: RBXScriptConnection?, by = by, alive = true, shaft = {} :: { Part } }
	coming[id] = s
	-- The line, solid, and the ring on the ground.
	local beam = line(pin(h, Vector3.new(0, 0.3, 0)), pin(h, Vector3.new(0, O.Sky, 0)), RED, 0.1)
	beam.LightEmission = 0.7
	local points, ring = ringOn(h, O.Radius, RED, 0.2)
	local cam = workspace.CurrentCamera
	lay(points, drape(mark, O.Radius, { cam :: Instance }))
	local last = 0
	s.conn = RunService.RenderStepped:Connect(function()
		local c = workspace.CurrentCamera
		if not c then
			return
		end
		local w = math.clamp((c.CFrame.Position - mark).Magnitude * 0.012, 0.45, 5.5)
		if math.abs(w - last) > last * 0.04 then
			last = w
			beam.Width0 = w
			beam.Width1 = w * 1.6 -- (wider up where it comes from)
			widths(ring, w * 0.4)
		end
	end)
	-- The light it throws where it'll land, and the one in the sky.
	local glow = Instance.new("PointLight")
	glow.Color = RED
	glow.Range = 40
	glow.Brightness = 0.8
	glow.Shadows = false
	glow.Parent = pin(h, Vector3.new(0, 4, 0))
	tween(glow, left, { Brightness = 7 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local star = solid("Star", Enum.PartType.Ball, Color3.fromRGB(255, 120, 96), Enum.Material.Neon, h)
	star.Size = Vector3.one * 5
	star.CFrame = CFrame.new(mark + Vector3.new(0, O.Sky, 0))
	tween(star, left, { Size = Vector3.one * 34, Color = HOT }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	local twinkle = emitter(star, {
		Texture = SPARKLE,
		Color = ColorSequence.new(HOT, RED),
		LightEmission = 1,
		LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 26), NumberSequenceKeypoint.new(1, 70) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.3, 0.5),
		Speed = NumberRange.new(0, 0),
		Rotation = NumberRange.new(0, 360),
		Rate = 14,
	})
	twinkle.Enabled = true
	-- The caller's controller: the button and the tip lit.
	if typeof(by) == "Instance" and by:IsA("Player") then
		litFor[by] = (litFor[by] or 0) + 1
		lit(by, true)
		if by ~= player or os.clock() - pressAt > 0.8 then
			press(by) -- (yours went down at your click)
		end
	end
	-- The tone, rising, and the beeps, quickening.
	local audio = ctx.Audio
	local tone = audio.playAt(
		"CareerOrbitTone",
		h,
		{ Volume = V.Tone, PlaybackSpeed = 1.3, RollOffMaxDistance = 340, RollOffMinDistance = 24 }
	)
	if tone then
		tone.Looped = true
		tween(tone, left, { PlaybackSpeed = 3.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	task.spawn(function()
		local t0 = os.clock()
		local gap = 0.5
		while s.alive and os.clock() - t0 < left - 0.2 do
			local k = math.clamp((os.clock() - t0) / left, 0, 1)
			audio.playAt("CareerOrbitBeep", mark, {
				Volume = V.Beep,
				PlaybackSpeed = 1.7 + 1.1 * k,
				RollOffMaxDistance = 320,
				RollOffMinDistance = 24,
			})
			beam.Brightness = 5
			tween(beam, gap * 0.8, { Brightness = 2 })
			if litFor[by] then
				lit(by, true, 6)
			end
			task.wait(gap)
			gap = math.max(0.09, gap * 0.8)
		end
	end)
	-- The shaft, the last of it: white in red, down from the sky.
	task.delay(math.max(0, left - O.Shaft), function()
		if not s.alive then
			return
		end
		audio.playAt("CareerOrbitShaft", mark, {
			Volume = V.Shaft,
			PlaybackSpeed = 0.7,
			RollOffMaxDistance = 700,
			RollOffMinDistance = 40,
			FadeAfter = 1.4,
		})
		local top = mark.Y + O.Sky
		local core = solid("Shaft", Enum.PartType.Cylinder, HOT, Enum.Material.Neon, h)
		local sheath = solid("ShaftGlow", Enum.PartType.Cylinder, RED, Enum.Material.Neon, h)
		sheath.Transparency = 0.55
		s.shaft = { core, sheath }
		local t0 = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if not s.alive then
				conn:Disconnect() -- (landed, or called off: what's left of it is finish's)
				return
			end
			local k = math.clamp((os.clock() - t0) / O.Shaft, 0, 1)
			local low = top + (ground.Y - top) * k * k
			local mid = CFrame.new(mark.X, (top + low) / 2, mark.Z) * UP
			core.Size = Vector3.new(top - low, 4.5, 4.5)
			core.CFrame = mid
			sheath.Size = Vector3.new(top - low, 11, 11)
			sheath.CFrame = mid
			if k >= 1 then
				conn:Disconnect()
			end
		end)
	end)
	-- (Never left standing: a "hit" or an "off" that didn't come.)
	task.delay(left + 4, function()
		if coming[id] == s then
			finish(id)
		end
	end)
end

-- It landed ----------------------------------------------------------------------------------------------

local function screen(): ScreenGui
	local gui = player:WaitForChild("PlayerGui")
	local sg = gui:FindFirstChild("CareerOrbitFx")
	if sg and sg:IsA("ScreenGui") then
		return sg
	end
	local made = Instance.new("ScreenGui")
	made.Name = "CareerOrbitFx"
	made.IgnoreGuiInset = true
	made.ResetOnSpawn = false
	made.DisplayOrder = 5
	made.Parent = gui
	return made
end

-- The burns it leaves: one wide one under it and a scatter round it, each on whatever's there now.
local function scorch(ground: Vector3)
	local holder = Instance.new("Folder")
	holder.Name = "CareerOrbitScorch"
	holder.Parent = workspace
	Debris:AddItem(holder, O.Scorch + 1)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.RespectCanCollide = true
	local function patch(at: Vector3, across: number, clear: number, lift: number)
		local skip: { Instance } = { holder }
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(skip, p.Character)
			end
		end
		local spot: Vector3? = nil
		for _ = 1, 6 do
			params.FilterDescendantsInstances = skip
			local hit = workspace:Raycast(at + Vector3.new(0, 9, 0), Vector3.new(0, -40, 0), params)
			if not hit then
				break
			elseif hit.Instance.Anchored and hit.Normal.Y > 0.7 then
				spot = hit.Position
				break
			end
			table.insert(skip, hit.Instance) -- (a piece still coming down, the side of something)
		end
		if not spot then
			return
		end
		local p = solid("Burn", Enum.PartType.Cylinder, Color3.fromRGB(18, 16, 15), Enum.Material.SmoothPlastic, holder)
		p.Size = Vector3.new(0.06, across, across)
		p.CFrame = CFrame.new(spot + Vector3.new(0, 0.05 + lift, 0)) * UP
		p.Transparency = 1
		tween(p, 0.6, { Transparency = clear })
		task.delay(math.max(1, O.Scorch - 10), function()
			if p.Parent then
				tween(p, 10, { Transparency = 1 })
			end
		end)
	end
	-- (One burn is three rings, darker inward: a part has no soft edge of its own.)
	local function burn(at: Vector3, across: number, dark: number, lift: number)
		patch(at, across, 1 - dark * 0.3, lift)
		patch(at, across * 0.74, 1 - dark * 0.55, lift + 0.003)
		patch(at, across * 0.46, 1 - dark, lift + 0.006)
	end
	-- (The middle one no wider than a house's floor: it lies flat at one height, and a floor
	-- stands a step over its lawn. The scatter round it is each on its own ground.)
	burn(ground, O.Radius, 0.82, 0)
	-- (Round its rim, lobes that run into it and into one another: one ragged burn, not a disc
	-- with spots beside it. Then a few small ones flung further.)
	local LOBES = 12
	for i = 1, LOBES do
		local a = (i + rng:NextNumber(-0.35, 0.35)) / LOBES * math.pi * 2
		local r = O.Radius * rng:NextNumber(0.3, 0.6)
		burn(
			ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r),
			rng:NextNumber(13, 24),
			rng:NextNumber(0.4, 0.62),
			0.01 + i * 0.01
		)
	end
	for i = 1, 5 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = O.Radius * rng:NextNumber(0.72, 0.98)
		burn(
			ground + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r),
			rng:NextNumber(4, 8),
			rng:NextNumber(0.35, 0.5),
			0.14 + i * 0.01
		)
	end
end

local function hit(id: any, mark: any, ground: any)
	if typeof(mark) ~= "Vector3" or typeof(ground) ~= "Vector3" then
		return
	end
	if type(id) == "number" then
		finish(id, true)
	end
	local centre = ground + Vector3.new(0, O.Lift, 0)
	local radius = O.Radius
	local h = host(centre, O.Column + 16)
	local burst = TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	-- The flash: a light that dies in under a second.
	local flash = Instance.new("PointLight")
	flash.Color = Color3.fromRGB(255, 214, 170)
	flash.Brightness = 14
	flash.Range = 60
	flash.Shadows = false
	flash.Parent = pin(h, Vector3.new(0, 10, 0))
	tween(flash, 0.9, { Brightness = 0 }, Enum.EasingStyle.Quad)
	-- The ball of fire: white, out to most of its reach, orange, and gone into the smoke.
	local ball = solid("Fire", Enum.PartType.Ball, HOT, Enum.Material.Neon, h)
	ball.Size = Vector3.one * 8
	ball.CFrame = CFrame.new(centre)
	ball.Transparency = 0.05
	TweenService:Create(ball, burst, { Size = Vector3.one * radius * 1.1, Color = FIRE, Transparency = 0.35 }):Play()
	task.delay(0.34, function()
		tween(ball, 0.5, { Transparency = 1, Color = Color3.fromRGB(90, 60, 44), Size = Vector3.one * radius * 1.35 })
	end)
	-- Up where it struck, when that's well over the ground: a second, smaller.
	if mark.Y - centre.Y > O.Tall then
		local upper = solid("Fire", Enum.PartType.Ball, HOT, Enum.Material.Neon, h)
		upper.Size = Vector3.one * 6
		upper.CFrame = CFrame.new(mark)
		upper.Transparency = 0.05
		TweenService:Create(upper, burst, { Size = Vector3.one * radius * 0.7, Color = FIRE, Transparency = 0.4 })
			:Play()
		task.delay(0.34, function()
			tween(upper, 0.5, { Transparency = 1 })
		end)
	end
	-- The shock: a dome out past its reach, and a ring along the ground.
	local dome = solid("Shock", Enum.PartType.Ball, HOT, Enum.Material.ForceField, h)
	dome.Size = Vector3.one * 10
	dome.CFrame = CFrame.new(centre)
	dome.Transparency = -0.4
	tween(dome, 0.9, { Size = Vector3.one * radius * 2.5, Transparency = 1 }, Enum.EasingStyle.Quad)
	local glare = solid("ShockGlare", Enum.PartType.Cylinder, Color3.fromRGB(255, 214, 170), Enum.Material.Neon, h)
	glare.Size = Vector3.new(0.3, 8, 8)
	glare.CFrame = CFrame.new(ground + Vector3.new(0, 0.5, 0)) * UP
	glare.Transparency = 0.6
	tween(glare, 0.45, { Size = Vector3.new(0.3, radius * 2, radius * 2), Transparency = 1 }, Enum.EasingStyle.Quad)
	-- (The ring: one flat band, round whatever the camera's angle; segments read as paving.)
	local band = Instance.new("CylinderHandleAdornment")
	band.Name = "ShockRing"
	band.Adornee = h
	band.CFrame = CFrame.new(0, -O.Lift + 1, 0) * CFrame.Angles(math.rad(90), 0, 0)
	band.Height = 0.25
	band.Radius = 4
	band.InnerRadius = 3.4
	band.Color3 = Color3.fromRGB(255, 232, 204)
	band.Transparency = 0.15
	band.AlwaysOnTop = false
	band.ZIndex = 0
	band.Parent = h
	local t0 = os.clock()
	local wave: RBXScriptConnection
	wave = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0) / 0.85, 0, 1)
		local r = 4 + (radius * 1.45 - 4) * (1 - (1 - k) ^ 2)
		band.Radius = r
		band.InnerRadius = r - (1.2 + 2.2 * (1 - k)) -- (thick as it leaves, a line as it dies)
		band.Transparency = 0.15 + 0.85 * k
		if k >= 1 or not h.Parent then
			wave:Disconnect()
			band.Visible = false
		end
	end)
	-- Dust thrown out along the ground, sparks, and the column of smoke that stands after.
	local foot = pin(h, Vector3.new(0, -O.Lift + 1, 0))
	for i = 1, 12 do
		local a = i / 12 * math.pi * 2
		local spout = Instance.new("Attachment")
		spout.CFrame = CFrame.new(Vector3.new(math.cos(a) * 6, -O.Lift + 1.5, math.sin(a) * 6))
			* CFrame.lookAt(Vector3.zero, Vector3.new(math.cos(a), 0.12, math.sin(a)))
		spout.Parent = h
		emitter(spout, {
			Texture = SMOKE,
			Color = ColorSequence.new(Color3.fromRGB(128, 116, 100), Color3.fromRGB(92, 86, 80)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 5), NumberSequenceKeypoint.new(1, 17) }),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.35),
				NumberSequenceKeypoint.new(0.6, 0.6),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(2.4, 4.2),
			Speed = NumberRange.new(55, 95),
			SpreadAngle = Vector2.new(16, 7),
			EmissionDirection = Enum.NormalId.Front,
			Drag = 2.4,
			Acceleration = Vector3.new(0, 2.5, 0),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-25, 25),
			LightInfluence = 0.35, -- (lit a little by itself: it has to be seen at night)
		}):Emit(5)
	end
	emitter(foot, {
		Texture = SPARKLE,
		Color = ColorSequence.new(Color3.fromRGB(255, 208, 130)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.8, 2.2),
		Speed = NumberRange.new(60, 130),
		SpreadAngle = Vector2.new(75, 75),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, -workspace.Gravity * 0.35, 0),
		Drag = 0.8,
		LightEmission = 1,
	}):Emit(90)
	-- (The head of it: big, thrown up fast, slowing as it climbs.)
	emitter(foot, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(70, 62, 56), Color3.fromRGB(116, 110, 104)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 12), NumberSequenceKeypoint.new(1, 40) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(7, 11),
		Speed = NumberRange.new(70, 120),
		SpreadAngle = Vector2.new(14, 14),
		EmissionDirection = Enum.NormalId.Top,
		Drag = 1.1,
		Acceleration = Vector3.new(0, 3, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-14, 14),
		LightInfluence = 0.35, -- (lit a little by itself: it has to be seen at night)
	}):Emit(22)
	-- (And what goes on rising under it.)
	local column = emitter(foot, {
		Texture = SMOKE,
		Color = ColorSequence.new(Color3.fromRGB(96, 84, 74), Color3.fromRGB(128, 124, 120)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 9), NumberSequenceKeypoint.new(1, 30) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.6, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(6, 9),
		Speed = NumberRange.new(16, 26),
		SpreadAngle = Vector2.new(13, 13),
		EmissionDirection = Enum.NormalId.Top,
		Drag = 0.25,
		Acceleration = Vector3.new(0, 1.5, 0),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-12, 12),
		LightInfluence = 0.35, -- (lit a little by itself: it has to be seen at night)
		Rate = 9,
	})
	column.Enabled = true
	-- (What's still burning under it: embers going up, and their light on the smoke and the rubble.)
	local embers = emitter(foot, {
		Texture = SPARKLE,
		Color = ColorSequence.new(Color3.fromRGB(255, 170, 84), Color3.fromRGB(255, 96, 40)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(2.5, 5),
		Speed = NumberRange.new(8, 22),
		SpreadAngle = Vector2.new(38, 38),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 4, 0),
		Drag = 0.6,
		LightEmission = 1,
		Rate = 16,
	})
	embers.Enabled = true
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 146, 70)
	glow.Brightness = 3.2
	glow.Range = 54
	glow.Shadows = false
	glow.Parent = pin(h, Vector3.new(0, 4, 0))
	tween(glow, O.Column + 6, { Brightness = 0 }, Enum.EasingStyle.Quad)
	task.delay(O.Column, function()
		column.Enabled = false
		embers.Enabled = false
	end)
	-- What's heard: the low one under the blast's own boom, and what rolls away after.
	local audio = ctx.Audio
	audio.playAt("CareerOrbitBoom", centre, {
		Volume = V.Boom,
		PlaybackSpeed = 0.5,
		RollOffMaxDistance = 1400,
		RollOffMinDistance = 60,
	})
	task.delay(0.3, function()
		audio.playAt("CareerOrbitRumble", centre, {
			Volume = V.Rumble,
			PlaybackSpeed = 0.9,
			RollOffMaxDistance = 1600,
			RollOffMinDistance = 60,
		})
	end)
	-- The camera, by how near; and near it, the screen warmed a moment (never white, no words).
	local cam = workspace.CurrentCamera
	if cam then
		local d = (cam.CFrame.Position - centre).Magnitude
		local k = math.clamp(1 - d / O.ShakeReach, 0, 1)
		if k > 0 then
			shake(O.Shake * k * k + 0.004, 0.7 + 1.3 * k)
		end
		local near = 1 - d / (radius * 2.2)
		if near > 0 then
			local wash = Instance.new("Frame")
			wash.Name = "Strike"
			wash.Size = UDim2.fromScale(1, 1)
			wash.BorderSizePixel = 0
			wash.BackgroundColor3 = Color3.fromRGB(255, 226, 190)
			wash.BackgroundTransparency = 1 - 0.3 * math.min(near * 1.5, 1)
			wash.Active = false
			wash.Parent = screen()
			tween(wash, 0.7, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
			Debris:AddItem(wash, 0.8)
		end
	end
	task.delay(0.45, scorch, ground)
end

function Orbit.init(context: any)
	if inited or not O then
		return
	end
	inited = true
	ctx = context
	row = Config.Guns[O.Id]
	Gun.onArsenalFor.Orbit = fired
	if ctx.Hotbar and typeof(ctx.Hotbar.addIntercept) == "function" then
		ctx.Hotbar.addIntercept(intercept, 4) -- (after Carry, the spell book and the oxygen's fire)
	end
	RunService:BindToRenderStep("CareerOrbitAim", Enum.RenderPriority.Camera.Value + 6, function()
		local ok, err = pcall(aimStep)
		if not ok then
			warn("[Career Orbit] the aim:", err)
			RunService:UnbindFromRenderStep("CareerOrbitAim")
		end
	end)
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any)
		if kind ~= "CareerOrbit" then
			return
		end
		if what == "call" then
			call(a, b, c, d, e)
		elseif what == "hit" then
			hit(a, b, c)
		elseif what == "off" then
			if type(a) == "number" then
				finish(a)
			end
		elseif what == "refused" then
			deny()
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		litFor[p] = nil
	end)
end

return Orbit
