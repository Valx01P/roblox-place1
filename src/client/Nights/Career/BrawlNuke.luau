-- ModuleScript → StarterPlayerScripts.Client.Nights.Career.BrawlNuke
-- What the town brawl's nuke looks and sounds like (Shared.BrawlNuke: the switch, the numbers,
-- the bomb's shape; server Career/BrawlNuke decides when it falls, where, and what it does).
-- Loaded and init(ctx)'d by client Nights/Career; nothing is made until one is dropped, and
-- everything is put away when the brawl ends.
--
-- Drawn from what the server sends:
--   • "drop": the bomb (Shared's shape, N.Long studs of it, built once) stood in the sky over the
--     ground the server named and brought down by the server's clock, nose first, turning slowly,
--     with a lamp on its tail that blinks and a dot over it that is seen through the night's haze
--     from anywhere in town. A siren, and a tone that falls as it does.
--   • "boom": the bomb's gone. A flash over the screen (warm, never white for long), a ball of fire,
--     the shockwave (a thin shell and a ring of dust that run out at N.Wave studs a second, with
--     a burst of dust and fire at each building as it gets there: the server hides the building at
--     the same moment), a mushroom cloud that climbs to N.Cloud studs, glows, darkens and thins
--     away after N.CloudFor seconds, the ground burnt under it, the whole town lit orange for a
--     few seconds, the camera shaken (at the blast, again as the shockwave passes you, and a long
--     low tremble), and the booms.
--   • "clear": the brawl's over, or it never landed: all of it gone.
-- Every part here is this client's own: still, touched by nothing, in nobody's way. The sounds
-- are the game's own (Shared.Sounds), pitched: no new asset.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Nuke = require(ReplicatedStorage.Shared.BrawlNuke)

local BrawlNuke = {}

local N: any = Nuke.N
local FOLDER = "BrawlNukeFx"
local GLOW = "BrawlNukeGlow"
local SHAKE = "BrawlNukeShake"
local PUFF = "rbxasset://textures/particles/smoke_main.dds" -- (client/Gun's own puff)
local AWAY = CFrame.new(0, 30000, 0) -- where what isn't showing waits
local UP = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder stood on end
local NEON = Enum.Material.Neon
local BALL = Enum.PartType.Ball
local CYL = Enum.PartType.Cylinder

-- The cloud's colours as it cools: { seconds after the blast, the colour by night, by day }.
-- Two of each, because a glowing part is drawn much hotter in a day brawl's grade than under the
-- night's (which is duller, and hazed): by day the night's colours all came out one flat lemon
-- yellow, and its dark reds a bright blood red. So the day's are darker and greyer ones, picked
-- off swatches photographed by day. `sunny` says which, at the blast.
local COOL: { { any } } = {
	{ 0, Color3.fromRGB(255, 222, 168), Color3.fromRGB(191, 166, 126) },
	{ 1.6, Color3.fromRGB(255, 166, 64), Color3.fromRGB(186, 102, 36) },
	{ 5, Color3.fromRGB(244, 120, 40), Color3.fromRGB(166, 80, 34) },
	{ 13, Color3.fromRGB(204, 86, 30), Color3.fromRGB(112, 72, 50) },
	{ 24, Color3.fromRGB(132, 58, 34), Color3.fromRGB(86, 68, 58) },
	{ 34, Color3.fromRGB(84, 48, 38), Color3.fromRGB(64, 54, 48) },
}
local SOOT = Color3.fromRGB(52, 38, 34) -- what each ball of it is shaded toward, by its own share
local HOT = { Color3.fromRGB(255, 232, 190), Color3.fromRGB(191, 174, 142) } -- the fireball: by night, by day
local FIRE = { Color3.fromRGB(255, 138, 48), Color3.fromRGB(183, 90, 30) }
local DUST = Color3.fromRGB(150, 132, 112)
local CLIMB = 7 -- seconds the cloud takes to stand
local THIN = 8 -- seconds it takes to thin away, after N.CloudFor
local LOBES, SKIRT, SURGE = 8, 6, 16 -- the balls round the cap, under it, and round its foot
local BANK = 0.3 -- how clear the foot's bank of dust is (the rest of the cloud is fire: solid)
local RING = 20 -- puffs of dust round the shockwave's ring
-- What's heard: Shared.Sounds' key, the level, the pitch, seconds after the blast.
local BOOMS: { { any } } = {
	{ "CareerOrbitBoom", 2.2, 0.36, 0 },
	{ "CareerBlast", 1.6, 0.5, 0.12 },
	{ "CareerOrbitRumble", 1.5, 0.55, 0.35 },
	{ "CareerBlastDebris", 1, 0.6, 0.9 },
	{ "CareerOrbitRumble", 1.1, 0.38, 3.2 },
}
-- The camera: { seconds after the blast (nil: as the shockwave reaches you), how hard, how long }.
local JOLT = { 0.1, 2.8 }
local PASS = { 0.065, 1.9 }
local TREMBLE = { 0.012, 10 }

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
local ctx: any = nil
-- Everything that's been made, while there's anything: { folder, bomb?, cloud?, ... }. nil between
-- brawls.
local fx: any = nil
local fallConn: RBXScriptConnection? = nil
local boomConn: RBXScriptConnection? = nil
local shakes: { { t0: number, amount: number, time: number } } = {}
local shaking = false
-- (For whoever's measuring: the milliseconds a frame of this took, on the folder, about once a
-- second.)
local count = { Frames = 0, Ms = 0, Worst = 0 }
local told = 0

-- A brawl, and the ride home from one (a nuke that wins the match is still going off as the
-- screen goes black: the server's "clear" puts it away once it has).
local function running(): boolean
	local phase = gs:GetAttribute("CareerPhase")
	return (phase == "Heist" and gs:GetAttribute("CareerBrawl") == true) or (phase == "Return" and fx ~= nil)
end

-- What things are made of ------------------------------------------------------------------------

local function state(): any
	if fx then
		return fx
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace
	local host = Instance.new("Part")
	host.Name = "Host"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.Transparency = 1
	host.Size = Vector3.one
	host.CFrame = CFrame.identity
	host.Parent = folder
	fx = { folder = folder, host = host }
	return fx
end

local function solid(name: string, shape: Enum.PartType, color: Color3, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.one
	p.CFrame = AWAY
	p.Parent = parent
	return p
end

local function pin(s: any, name: string, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = s.host
	a.WorldPosition = at
	return a
end

-- A sound of the game's own, heard the same everywhere (it's the whole town's): nil if it isn't
-- there.
local function voice(s: any, name: string, volume: number, pitch: number, looped: boolean?): Sound?
	local id = (Sounds :: any)[name]
	if typeof(id) ~= "string" or id == "" then
		return nil
	end
	local snd = Instance.new("Sound")
	snd.Name = name
	snd.SoundId = id
	snd.Volume = volume
	snd.PlaybackSpeed = pitch
	snd.Looped = looped == true
	snd.Parent = s.folder
	return snd
end

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function grow(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function report(s: any)
	s.folder:SetAttribute("Frames", count.Frames)
	s.folder:SetAttribute(
		"MsAFrame",
		if count.Frames > 0 then math.floor(count.Ms / count.Frames * 1000 + 0.5) / 1000 else 0
	)
	s.folder:SetAttribute("WorstMs", math.floor(count.Worst * 100 + 0.5) / 100)
end

local function timed(began: number)
	local ms = (os.clock() - began) * 1000
	count.Frames += 1
	count.Ms += ms
	count.Worst = math.max(count.Worst, ms)
	local s = fx
	if s and os.clock() - told > 1 then
		told = os.clock()
		report(s)
	end
end

-- The camera -------------------------------------------------------------------------------------

local function unshake()
	table.clear(shakes)
	if shaking then
		shaking = false
		RunService:UnbindFromRenderStep(SHAKE)
	end
end

local function shake(amount: number, time: number)
	table.insert(shakes, { t0 = os.clock(), amount = amount, time = time })
	if shaking then
		return
	end
	shaking = true
	RunService:BindToRenderStep(SHAKE, Enum.RenderPriority.Camera.Value + 4, function()
		local now = os.clock()
		local k = 0
		for i = #shakes, 1, -1 do
			local sh = shakes[i]
			local left = 1 - (now - sh.t0) / sh.time
			if left <= 0 then
				table.remove(shakes, i)
			else
				k += sh.amount * left * left
			end
		end
		local cam = workspace.CurrentCamera
		if #shakes == 0 or not cam then
			unshake()
			return
		end
		local scares = ctx and ctx.Scares
		if scares and typeof(scares.isCameraLocked) == "function" and scares.isCameraLocked() then
			return
		end
		cam.CFrame *= CFrame.Angles(
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k,
			(math.random() - 0.5) * k * 0.5
		)
	end)
end

-- Everything gone -------------------------------------------------------------------------------

local function stopFall()
	if fallConn then
		fallConn:Disconnect()
		fallConn = nil
	end
	local s = fx
	if not s then
		return
	end
	s.falling = nil
	local b = s.bomb
	if b then
		for _, p in b.parts do
			p.CFrame = AWAY
		end
		b.dot.Enabled = false
		for _, snd in b.sounds do
			snd:Stop()
		end
	end
end

local function shut()
	stopFall()
	if boomConn then
		boomConn:Disconnect()
		boomConn = nil
	end
	unshake()
	local glow = Lighting:FindFirstChild(GLOW)
	if glow then
		glow:Destroy()
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	local wash = gui and gui:FindFirstChild(FOLDER)
	if wash then
		wash:Destroy()
	end
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
	end
end

-- The fall ---------------------------------------------------------------------------------------

local function bombOf(s: any): any
	if s.bomb then
		return s.bomb
	end
	local model = Instance.new("Model")
	model.Name = "Bomb"
	model.Parent = s.folder
	local parts, frames = Nuke.build(N.Long, model)
	local lamp: BasePart? = nil
	for _, p in parts do
		p.CFrame = AWAY
		if p.Name == "Lamp" then
			lamp = p
		end
	end
	-- (A dot over the tail lamp, the same size on the screen however far off: the night's haze
	-- takes a far part to nothing, and this is how it's found in the sky.)
	local dot = Instance.new("BillboardGui")
	dot.Name = "Dot"
	dot.Size = UDim2.fromOffset(18, 18)
	dot.LightInfluence = 0
	dot.AlwaysOnTop = false
	dot.Enabled = false
	dot.Adornee = lamp
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.Size = UDim2.fromScale(1, 1)
	disc.BackgroundColor3 = Color3.fromRGB(255, 70, 50)
	disc.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = disc
	disc.Parent = dot
	dot.Parent = model
	-- (...and its outline, for the same reason: drawn over the haze, behind whatever's in front.)
	local line = Instance.new("Highlight")
	line.Name = "Line"
	line.DepthMode = Enum.HighlightDepthMode.Occluded
	line.FillColor = Color3.fromRGB(255, 214, 170)
	line.FillTransparency = 0.62
	line.OutlineColor = Color3.fromRGB(255, 232, 196)
	line.OutlineTransparency = 0.15
	line.Adornee = model
	line.Parent = model
	local sounds: { Sound } = {}
	local siren = voice(s, "Siren", 0.32, 0.82, true)
	local tone = voice(s, "CareerOrbitTone", 0.1, 2.6, true)
	if siren then
		table.insert(sounds, siren)
	end
	if tone then
		table.insert(sounds, tone)
	end
	s.bomb = {
		model = model,
		parts = parts,
		frames = frames,
		to = table.create(#parts, AWAY),
		lamp = lamp,
		disc = disc,
		dot = dot,
		siren = siren,
		tone = tone,
		sounds = sounds,
	}
	return s.bomb
end

local function fallStep()
	local began = os.clock()
	local s = fx
	local f = s and s.falling
	if not s or not f or not running() then
		stopFall()
		return
	end
	local b = s.bomb
	local now = workspace:GetServerTimeNow()
	local t = now - f.t0
	local fall = f.landAt - f.t0
	if t > fall + 1.5 then
		stopFall() -- (no word of the blast: it never landed)
		return
	end
	local k = math.clamp(t / fall, 0, 1)
	local nose = Nuke.noseAt(f.ground, t, fall)
	local base = CFrame.new(nose)
		* CFrame.Angles(math.sin(t * 0.9) * 0.03, 0, math.cos(t * 0.7) * 0.03)
		* CFrame.Angles(0, t * 0.3, 0)
	for i, frame in b.frames do
		b.to[i] = base * frame
	end
	workspace:BulkMoveTo(b.parts, b.to, Enum.BulkMoveMode.FireCFrameChanged)
	-- (The lamp: quicker as it nears the ground.)
	local lit = (t * (1.6 + 5 * k)) % 1 < 0.5
	if b.lit ~= lit then
		b.lit = lit
		b.disc.BackgroundTransparency = if lit then 0 else 0.75
		if b.lamp then
			b.lamp.Color = if lit then Color3.fromRGB(255, 70, 50) else Color3.fromRGB(90, 24, 20)
		end
	end
	if b.tone then
		b.tone.PlaybackSpeed = 2.6 - 1.7 * k
		b.tone.Volume = 0.1 + 0.3 * k
	end
	timed(began)
end

-- The blast --------------------------------------------------------------------------------------

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = PUFF
	e.Enabled = false
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Everything a blast is drawn with, made once and parked between blasts.
local function cloudOf(s: any): any
	if s.cloud then
		return s.cloud
	end
	local folder = s.folder
	local c: any = { parts = {}, to = {}, balls = {} }
	local function add(p: BasePart): number
		table.insert(c.parts, p)
		table.insert(c.to, AWAY)
		return #c.parts
	end
	c.ball = solid("Fireball", BALL, HOT[1], NEON, folder)
	c.shell = solid("Shockwave", BALL, Color3.fromRGB(255, 238, 220), Enum.Material.ForceField, folder)
	c.stem = solid("Stem", CYL, HOT[1], NEON, folder)
	c.stemAt = add(c.stem)
	-- { index, kind, its place round the ring (0..1) }
	local function ball(kind: string, turn: number)
		-- (The foot's is dust the blast pushed out along the ground, lit by nothing of its own.)
		local dust = kind == "surge"
		local p = solid("Cloud", BALL, HOT[1], if dust then Enum.Material.SmoothPlastic else NEON, folder)
		table.insert(c.balls, {
			at = add(p),
			part = p,
			kind = kind,
			turn = turn,
			wide = rng:NextNumber(0.85, 1.15),
			far = rng:NextNumber(0.82, 1.18),
			-- (How far toward soot it's shaded, so the cloud isn't one flat colour.)
			shade = if dust then rng:NextNumber(0.15, 0.5) else rng:NextNumber(0, 0.22),
		})
	end
	ball("core", 0)
	ball("crown", 0)
	for i = 1, LOBES do
		ball("lobe", i / LOBES)
	end
	for i = 1, SKIRT do
		ball("skirt", i / SKIRT)
	end
	for i = 1, SURGE do
		ball("surge", i / SURGE)
	end
	-- The burnt ground: three rings, darker inward (a part has no soft edge of its own).
	c.burns = {}
	for i, spec in { { 2, 0.62 }, { 1.45, 0.45 }, { 0.9, 0.28 } } do
		local p = solid("Burn", CYL, Color3.fromRGB(16, 14, 13), Enum.Material.SmoothPlastic, folder)
		p.Size = Vector3.new(0.1, N.Ball * spec[1], N.Ball * spec[1])
		p.Transparency = 1
		table.insert(c.burns, { part = p, clear = spec[2], lift = 0.1 + i * 0.04 })
	end
	-- The ring of dust that runs out with the shockwave.
	c.ring = {}
	for i = 1, RING do
		local a = pin(s, "Ring", Vector3.zero)
		local e = emitter(a, {
			Color = ColorSequence.new(DUST, Color3.fromRGB(92, 82, 74)),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Size = grow(26, 70),
			Lifetime = NumberRange.new(1.4, 2.2),
			Speed = NumberRange.new(6, 16),
			SpreadAngle = Vector2.new(180, 180),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-30, 30),
			Acceleration = Vector3.new(0, 5, 0),
			LightInfluence = 0.35,
			LightEmission = 0.12,
			Rate = 7,
		})
		table.insert(c.ring, { pin = a, emitter = e, turn = i / RING })
	end
	s.cloud = c
	return c
end

-- How much of the day's colours to draw with: 0 by night, 1 in a day brawl (GameState BrawlDay,
-- server Career/Brawl's). Not by Lighting's exposure: measured 0.36 by night and 0.42 by day, and
-- the brightness key (K) moves it further than that.
local function sunny(): number
	return if gs:GetAttribute("BrawlDay") == true then 1 else 0
end

local function coolTo(e: number, day: number): Color3
	for i = 2, #COOL do
		if e <= COOL[i][1] then
			local a, b = COOL[i - 1], COOL[i]
			local k = math.clamp((e - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2]:Lerp(b[2], k):Lerp(a[3]:Lerp(b[3], k), day)
		end
	end
	local z = COOL[#COOL]
	return z[2]:Lerp(z[3], day)
end

-- The buildings, with the second the shockwave reaches each (the server's own sum). `rest`:
-- called before each (a big building's box is a millisecond or two to take: all of them at the
-- blast itself was a frame of 70 ms, so they're taken one a frame while the bomb falls).
local function buildingsFrom(ground: Vector3, rest: (() -> ())?): { any }
	local list = {}
	local map = workspace:FindFirstChild("Map")
	local root = map and map:FindFirstChild("Career")
	local hood = root and root:FindFirstChild("Neighborhood")
	for _, src in
		{ hood and hood:FindFirstChild("Houses") or false, root and root:FindFirstChild("Landmarks") or false }
	do
		if typeof(src) == "Instance" then
			for _, m in src:GetChildren() do
				if m:IsA("Model") then
					if rest then
						rest()
					end
					local cf, size = Nuke.boxOf(m)
					local flat = Vector3.new(cf.Position.X - ground.X, 0, cf.Position.Z - ground.Z)
					local d = math.max(0, flat.Magnitude - math.min(size.X, size.Z) / 2)
					table.insert(list, { at = d / N.Wave, where = cf.Position, size = size })
				end
			end
		end
	end
	table.sort(list, function(a: any, b: any)
		return a.at < b.at
	end)
	return list
end

-- A building going: dust, and the fire in it.
local function burst(s: any, b: any)
	local a = pin(s, "Burst", b.where + Vector3.new(0, b.size.Y * 0.1, 0))
	local across = math.clamp(math.max(b.size.X, b.size.Z), 40, 120)
	local dust = emitter(a, {
		Color = ColorSequence.new(DUST, Color3.fromRGB(70, 64, 60)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.6, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Size = grow(across * 0.3, across * 0.75),
		Lifetime = NumberRange.new(2.4, 4.2),
		Speed = NumberRange.new(across * 0.15, across * 0.45),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-25, 25),
		Drag = 1.2,
		Acceleration = Vector3.new(0, 6, 0),
		LightInfluence = 0.3,
		LightEmission = 0.15,
	})
	local fire = emitter(a, {
		Color = ColorSequence.new(HOT[1], FIRE[1]),
		Transparency = fade(0.15, 1),
		Size = grow(across * 0.2, across * 0.5),
		Lifetime = NumberRange.new(0.5, 1),
		Speed = NumberRange.new(across * 0.1, across * 0.3),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		LightInfluence = 0,
		LightEmission = 0.8,
	})
	dust:Emit(9)
	fire:Emit(5)
	task.delay(5, function()
		a:Destroy()
	end)
end

local function wash()
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local sg = gui:FindFirstChild(FOLDER)
	if not sg then
		local made = Instance.new("ScreenGui")
		made.Name = FOLDER
		made.IgnoreGuiInset = true
		made.ResetOnSpawn = false
		made.DisplayOrder = 5
		made.Parent = gui
		sg = made
	end
	local frame = Instance.new("Frame")
	frame.Name = "Flash"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Color3.fromRGB(255, 238, 208)
	frame.BackgroundTransparency = 0.06
	frame.Active = false
	frame.Parent = sg
	local t = TweenService:Create(
		frame,
		TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	t.Completed:Once(function()
		frame:Destroy()
	end)
	t:Play()
end

local function glow()
	local old = Lighting:FindFirstChild(GLOW)
	if old then
		old:Destroy()
	end
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = GLOW
	cc.Brightness = 0.22
	cc.Contrast = 0.12
	cc.TintColor = Color3.fromRGB(255, 204, 156)
	cc.Parent = Lighting
	local t = TweenService:Create(
		cc,
		TweenInfo.new(9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Brightness = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) }
	)
	t.Completed:Once(function()
		cc:Destroy()
	end)
	t:Play()
end

local function boomStep()
	local began = os.clock()
	local s = fx
	local b = s and s.boom
	if not s or not b or not running() then
		if boomConn then
			boomConn:Disconnect()
			boomConn = nil
		end
		return
	end
	local c = s.cloud
	local g: Vector3 = b.ground
	local e = os.clock() - b.t0
	-- The ball of fire.
	if e < 4.2 then
		local k = 1 - (1 - math.clamp(e / 1.7, 0, 1)) ^ 3
		local across = 40 + (N.Ball * 2 - 40) * k
		c.ball.Size = Vector3.one * across
		c.ball.CFrame = CFrame.new(g + Vector3.new(0, across * 0.18, 0))
		c.ball.Color = HOT[1]:Lerp(HOT[2], b.day):Lerp(FIRE[1]:Lerp(FIRE[2], b.day), math.clamp(e / 2.2, 0, 1))
		c.ball.Transparency = if e < 1.7 then 0.04 else 0.04 + 0.96 * math.clamp((e - 1.7) / 2.5, 0, 1)
	elseif not b.ballGone then
		b.ballGone = true
		c.ball.CFrame = AWAY
	end
	-- The shockwave: its shell, its ring of dust, and each building as it's reached.
	local r = e * N.Wave
	if r < N.Reach then
		c.shell.Size = Vector3.one * math.max(2, r * 2)
		c.shell.CFrame = CFrame.new(g)
		c.shell.Transparency = 0.6 + 0.4 * (r / N.Reach) ^ 2
		for _, d in c.ring do
			local a = d.turn * math.pi * 2
			d.pin.WorldPosition = g + Vector3.new(math.cos(a) * r, 10, math.sin(a) * r)
		end
	elseif not b.waveGone then
		b.waveGone = true
		c.shell.CFrame = AWAY
		for _, d in c.ring do
			d.emitter.Enabled = false
		end
	end
	while b.next <= #b.buildings and b.buildings[b.next].at <= e do
		burst(s, b.buildings[b.next])
		b.next += 1
	end
	if not b.passed and r >= b.away then
		b.passed = true
		shake(PASS[1], PASS[2])
	end
	-- The cloud.
	local k = 1 - (1 - math.clamp(e / CLIMB, 0, 1)) ^ 2
	local high = math.max(N.Cloud * k, 4)
	local thin = math.clamp((e - N.CloudFor) / THIN, 0, 1)
	local roll = e * 0.05
	c.stem.Size = Vector3.new(high, 60 + 36 * k, 60 + 36 * k)
	c.to[c.stemAt] = CFrame.new(g + Vector3.new(0, high / 2, 0)) * UP
	local top = g + Vector3.new(0, high, 0)
	for _, ball in c.balls do
		local a = (ball.turn + roll * (if ball.kind == "skirt" then -1 else 1)) * math.pi * 2
		local across: number, at: Vector3
		if ball.kind == "core" then
			across, at = 150 + 210 * k, top
		elseif ball.kind == "crown" then
			across, at = 110 + 150 * k, top + Vector3.new(0, 50 + 60 * k, 0)
		elseif ball.kind == "lobe" then
			local out = 60 + 112 * k
			across, at = (90 + 130 * k) * ball.wide, top + Vector3.new(math.cos(a) * out, -34 * k, math.sin(a) * out)
		elseif ball.kind == "skirt" then
			local out = 46 + 44 * k
			across, at = (56 + 62 * k) * ball.wide, g + Vector3.new(math.cos(a) * out, high * 0.56, math.sin(a) * out)
		else
			local out = (70 + 190 * k) * ball.far
			across, at = (40 + 50 * k) * ball.wide, g + Vector3.new(math.cos(a) * out, 4 + 6 * k, math.sin(a) * out)
		end
		ball.part.Size = Vector3.one * across
		c.to[ball.at] = CFrame.new(at)
	end
	workspace:BulkMoveTo(c.parts, c.to, Enum.BulkMoveMode.FireCFrameChanged)
	-- (Its colour and its thinning, a few times a second: nobody sees more.)
	if e - b.tinted > 0.12 then
		b.tinted = e
		local color = coolTo(e, b.day)
		c.stem.Color = color
		c.stem.Transparency = thin
		for _, ball in c.balls do
			if ball.kind == "surge" then
				ball.part.Color = DUST:Lerp(SOOT, ball.shade):Lerp(color, 0.2)
				ball.part.Transparency = BANK + (1 - BANK) * thin
			else
				ball.part.Color = color:Lerp(SOOT, ball.shade)
				ball.part.Transparency = thin
			end
		end
	end
	timed(began)
	if thin >= 1 then
		-- Over: parked, till the next one.
		for i, p in c.parts do
			p.CFrame = AWAY
			c.to[i] = AWAY
		end
		c.ball.CFrame = AWAY
		c.shell.CFrame = AWAY
		s.boom = nil
		if boomConn then
			boomConn:Disconnect()
			boomConn = nil
		end
		report(s)
	end
end

-- The server's word of one dropped.
local function onDrop(_id: any, _by: any, ground: any, t0: any, landAt: any)
	if typeof(ground) ~= "Vector3" or type(t0) ~= "number" or type(landAt) ~= "number" or landAt <= t0 then
		return
	end
	local s = state()
	local b = bombOf(s)
	s.falling = { ground = ground, t0 = t0, landAt = landAt }
	-- (What the blast will want, made and measured now: the cloud's parts, the buildings' boxes.)
	cloudOf(s)
	s.sized = nil
	task.spawn(function()
		local list = buildingsFrom(ground, task.wait)
		if fx == s and s.falling and s.falling.ground == ground then
			s.sized = { ground = ground, list = list }
		end
	end)
	b.dot.Enabled = true
	b.lit = nil
	for _, snd in b.sounds do
		snd.TimePosition = 0
		snd:Play()
	end
	if not fallConn then
		fallConn = RunService.RenderStepped:Connect(fallStep)
	end
end

local function onBoom(_id: any, ground: any, when: any)
	if typeof(ground) ~= "Vector3" then
		return
	end
	stopFall()
	local s = state()
	local c = cloudOf(s)
	-- (Late word of it: drawn from where it would be by now.)
	local late = if type(when) == "number" then math.clamp(workspace:GetServerTimeNow() - when, 0, 3) else 0
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else ground
	s.boom = {
		ground = ground,
		t0 = os.clock() - late,
		buildings = if s.sized and s.sized.ground == ground then s.sized.list else buildingsFrom(ground),
		next = 1,
		away = Vector3.new(eye.X - ground.X, 0, eye.Z - ground.Z).Magnitude,
		tinted = -1,
		day = sunny(),
	}
	for _, p in c.parts do
		p.Transparency = 0
	end
	for _, ball in c.balls do
		if ball.kind == "surge" then
			ball.part.Transparency = BANK
		end
	end
	c.ball.Transparency = 0.04
	for _, burn in c.burns do
		burn.part.CFrame = CFrame.new(ground + Vector3.new(0, burn.lift, 0)) * UP
		burn.part.Transparency = 1
		TweenService:Create(burn.part, TweenInfo.new(1.5), { Transparency = burn.clear }):Play()
	end
	for _, d in c.ring do
		d.emitter.Enabled = true
	end
	wash()
	glow()
	shake(JOLT[1], JOLT[2])
	shake(TREMBLE[1], TREMBLE[2])
	for _, spec in BOOMS do
		task.delay(spec[4], function()
			if fx == s and s.boom then
				local snd = voice(s, spec[1], spec[2], spec[3])
				if snd then
					snd.Ended:Once(function()
						snd:Destroy()
					end)
					snd:Play()
				end
			end
		end)
	end
	if not boomConn then
		boomConn = RunService.RenderStepped:Connect(boomStep)
	end
end

function BrawlNuke.init(ctx_: any)
	if inited or not Nuke.On then
		return
	end
	inited = true
	ctx = ctx_
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any)
		if kind ~= N.Event then
			return
		end
		if what == "clear" then
			shut()
		elseif what == "drop" and running() then
			local ok, err = pcall(onDrop, a, b, c, d, e)
			if not ok then
				warn("[Career BrawlNuke]", err)
			end
		elseif what == "boom" and running() then
			local ok, err = pcall(onBoom, a, b, c)
			if not ok then
				warn("[Career BrawlNuke]", err)
			end
		end
	end)
	local function check()
		if not running() then
			shut()
		end
	end
	gs:GetAttributeChangedSignal("CareerBrawl"):Connect(check)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(check)
end

return BrawlNuke
