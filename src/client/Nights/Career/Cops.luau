-- ModuleScript → Client.Nights.Career.Cops
-- The police, client side (server: Nights/Career/Cops and Police; docs/CAREER.md parts D and K):
--   Cars (tag CareerPoliceCar: cruisers and the strong units' SUVs): driven smoothly along the
--   route the server gives them (Route, RouteT0, RouteSpeed, RouteAccel: the same sums as Cops'
--   `along`; RouteReverse: backing up, nose the other way), the red and blue lamps (BarRed /
--   BarBlue) flashing while Lights is on, the siren (Siren) and the engine while it drives. One
--   that loses the tag (stolen: the same model, a FreeCar now) is let go of, its lamps dark.
--   Shots ("CareerCops" "shot", from, to, hit, gun): the pistol's or the rifle's crack, a muzzle
--   flash (a light and a brief spark) and a faint tracer, out of the officer's barrel (`from` is
--   his gun's muzzle: server Career/Armed).
--   Radio ("radio", part): a short, quiet burst of dispatch chatter from an officer's shoulder or a
--   car (sound only).
--   Cuffs ("cuff", 0..1 | nil): an officer has hold of you, the screen closes in, one quiet line
--   ("Pull away."); arrested ("arrest"), the ratchet and black.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local CopsFx = {}

local player = Players.LocalPlayer
local Audio: any = nil

local TAG = "CareerPoliceCar"
local LIGHTS_RANGE = 500
local RADIO_RANGE = 60
local SHOT = {
	Pistol = { sound = "PistolShot", stop = 1.6, volume = 1 }, -- (the clip holds several: the first only)
	Rifle = { sound = "RifleShot", stop = 0.9, volume = 0.8 },
}

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A one-shot that goes even if Ended never comes (a playback region's end may not fire it).
local function oneShot(name: string, where: Vector3 | BasePart, props: { [string]: any }, life: number)
	if not Audio then
		return
	end
	local s = Audio.playAt(name, where, props)
	if s then
		task.delay(life, function()
			local holder = s.Parent
			s:Destroy()
			if holder and holder:IsA("Attachment") and holder.Parent == workspace.Terrain then
				holder:Destroy()
			end
		end)
	end
end

-- Cars ------------------------------------------------------------------------------------------------

type Car = {
	model: Model,
	root: BasePart?,
	pts: { Vector3 }?,
	cum: { number }?,
	length: number,
	routeStr: string?,
	siren: Sound?,
	engine: Sound?,
	red: { BasePart },
	blue: { BasePart },
}
local cars: { [Model]: Car } = {}

-- (The same sums as server Cops: distance along the route at time t.)
local function along(length: number, t: number, v: number, a: number): number
	local ta = v / a
	local da = 0.5 * a * ta * ta
	if 2 * da > length then
		ta = math.sqrt(length / a)
		local peak = a * ta
		if t <= ta then
			return 0.5 * a * math.max(t, 0) ^ 2
		end
		local t2 = math.min(t - ta, ta)
		return math.min(length, length / 2 + peak * t2 - 0.5 * a * t2 * t2)
	end
	local tc = (length - 2 * da) / v
	if t <= ta then
		return 0.5 * a * math.max(t, 0) ^ 2
	elseif t <= ta + tc then
		return da + v * (t - ta)
	end
	local t3 = math.min(t - ta - tc, ta)
	return math.min(length, da + v * tc + v * t3 - 0.5 * a * t3 * t3)
end

local function pointAt(pts: { Vector3 }, cum: { number }, s: number): Vector3
	if s <= 0 then
		return pts[1]
	end
	for i = 2, #pts do
		if cum[i] >= s then
			local seg = cum[i] - cum[i - 1]
			local k = if seg > 0 then (s - cum[i - 1]) / seg else 0
			return pts[i - 1]:Lerp(pts[i], k)
		end
	end
	return pts[#pts]
end

local function poseAt(pts: { Vector3 }, cum: { number }, s: number, length: number, reverse: boolean): CFrame
	local p = pointAt(pts, cum, s)
	local a = pointAt(pts, cum, math.max(0, s - 2))
	local b = pointAt(pts, cum, math.min(length, s + 4))
	local d = flat(b - a)
	if d.Magnitude < 0.05 then
		d = flat(pts[#pts] - pts[math.max(1, #pts - 1)])
	end
	if d.Magnitude < 0.05 then
		d = Vector3.new(0, 0, -1)
	end
	return CFrame.lookAt(p, p + (if reverse then -d.Unit else d.Unit))
end

local function readRoute(c: Car)
	local raw = c.model:GetAttribute("Route")
	if raw == c.routeStr then
		return
	end
	c.routeStr = raw
	c.pts, c.cum, c.length = nil, nil, 0
	if typeof(raw) ~= "string" then
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or typeof(list) ~= "table" or #list < 6 then
		return
	end
	local pts = {}
	for i = 1, #list - 2, 3 do
		table.insert(pts, Vector3.new(list[i], list[i + 1], list[i + 2]))
	end
	local cum = { 0 }
	for i = 2, #pts do
		cum[i] = cum[i - 1] + (pts[i] - pts[i - 1]).Magnitude
	end
	c.pts, c.cum, c.length = pts, cum, cum[#cum]
end

local function findLamps(c: Car)
	table.clear(c.red)
	table.clear(c.blue)
	for _, d in c.model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "BarRed" then
			table.insert(c.red, d)
		elseif d:IsA("BasePart") and d.Name == "BarBlue" then
			table.insert(c.blue, d)
		end
	end
end

local function track(inst: Instance)
	if not inst:IsA("Model") or cars[inst] then
		return
	end
	local c: Car = {
		model = inst,
		root = inst.PrimaryPart,
		pts = nil,
		cum = nil,
		length = 0,
		routeStr = nil,
		siren = nil,
		engine = nil,
		red = {},
		blue = {},
	}
	findLamps(c)
	cars[inst] = c
end

local RED_ON, RED_OFF = Color3.fromRGB(255, 60, 60), Color3.fromRGB(120, 20, 22)
local BLUE_ON, BLUE_OFF = Color3.fromRGB(70, 110, 255), Color3.fromRGB(20, 34, 120)

local function flash(parts: { BasePart }, on: boolean, onColor: Color3, offColor: Color3)
	for _, p in parts do
		p.Color = if on then onColor else offColor
		p.Material = if on then Enum.Material.Neon else Enum.Material.Glass
		local l = p:FindFirstChild("Flash") :: PointLight?
		if l then
			l.Brightness = if on then 3 else 0
		end
	end
end

local function stopSound(s: Sound?)
	if s then
		s:Destroy()
	end
end

-- No police car any more: the tag's off it (driven off by a survivor, server Cops' steal: the same
-- model is a FreeCar from there, and its Lights are its headlights). Its lamps go dark and it's
-- let be.
local function untrack(inst: Instance)
	local c = cars[inst :: Model]
	if not c then
		return
	end
	cars[inst :: Model] = nil
	stopSound(c.siren)
	stopSound(c.engine)
	flash(c.red, false, RED_ON, RED_OFF)
	flash(c.blue, false, BLUE_ON, BLUE_OFF)
end

local function updateCars()
	local t = os.clock()
	local now = workspace:GetServerTimeNow()
	local cam = camPos()
	for model, c in cars do
		if not model.Parent then
			stopSound(c.siren)
			stopSound(c.engine)
			cars[model] = nil
			continue
		end
		c.root = c.root or model.PrimaryPart
		local root = c.root
		if not root then
			continue
		end
		if #c.red == 0 and #c.blue == 0 then
			findLamps(c) -- (streamed in after it arrived)
		end
		-- Driving: smooth along the route (the server sets the same pose ten times a second).
		readRoute(c)
		local driving = c.pts ~= nil
		if c.pts and c.cum then
			local v = model:GetAttribute("RouteSpeed")
			local a = model:GetAttribute("RouteAccel")
			local t0 = model:GetAttribute("RouteT0")
			if typeof(v) == "number" and typeof(a) == "number" and typeof(t0) == "number" and v > 0 and a > 0 then
				local s = along(c.length, now - t0, v, a)
				root.CFrame = poseAt(c.pts, c.cum, s, c.length, model:GetAttribute("RouteReverse") == true)
			end
		end
		local near = (root.Position - cam).Magnitude < LIGHTS_RANGE
		-- The lamps: red, blue, a double flash each.
		if model:GetAttribute("Lights") == true and near then
			local ph = (t * 2.2) % 1
			local redOn = (ph < 0.12) or (ph > 0.2 and ph < 0.32)
			local blueOn = (ph > 0.5 and ph < 0.62) or (ph > 0.7 and ph < 0.82)
			flash(c.red, redOn, RED_ON, RED_OFF)
			flash(c.blue, blueOn, BLUE_ON, BLUE_OFF)
		else
			flash(c.red, false, RED_ON, RED_OFF)
			flash(c.blue, false, BLUE_ON, BLUE_OFF)
		end
		-- The siren, on the way in.
		local sirenOn = model:GetAttribute("Siren") == true
		if sirenOn and not c.siren and Audio then
			c.siren = Audio.loopAt("Siren", root, {
				Volume = 0.9,
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 30,
				RollOffMaxDistance = 700,
			})
		elseif not sirenOn and c.siren then
			stopSound(c.siren)
			c.siren = nil
		end
		-- The engine while it moves (the SUV's a little lower).
		if driving and not c.engine and Audio then
			c.engine = Audio.loopAt("CareerCruiser", root, {
				Volume = 0.55,
				PlaybackSpeed = if model:GetAttribute("PoliceKind") == "SUV" then 0.92 else 1.1,
				RollOffMinDistance = 10,
				RollOffMaxDistance = 160,
			})
		elseif not driving and c.engine then
			stopSound(c.engine)
			c.engine = nil
		end
	end
end

-- Shots -------------------------------------------------------------------------------------------

local function fxPart(cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Parent = workspace
	return p
end

local function shot(from: any, to: any, hit: any, gun: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local g = SHOT[if typeof(gun) == "string" then gun else "Pistol"] or SHOT.Pistol
	oneShot(g.sound, from, {
		Volume = g.volume,
		PlaybackSpeed = 0.96 + math.random() * 0.08,
		PlaybackRegionsEnabled = true,
		PlaybackRegion = NumberRange.new(0, g.stop),
		RollOffMinDistance = 20,
		RollOffMaxDistance = 600,
	}, g.stop + 3)
	local len = (to - from).Magnitude
	local down = if len > 0.01 then CFrame.lookAt(from, to) else CFrame.new(from) -- (down the shot)
	local flashPart = fxPart(down, Vector3.new(0.4, 0.4, 0.4))
	flashPart.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 150)
	light.Range = 16
	light.Brightness = 4
	light.Parent = flashPart
	-- (The spark: a small hot flare just out of the barrel, a frame or three.)
	local spark = fxPart(down * CFrame.new(0, 0, -0.22), Vector3.new(0.16, 0.16, 0.4))
	spark.Material = Enum.Material.Neon
	spark.Color = Color3.fromRGB(255, 205, 130)
	spark.Transparency = 0.25
	task.delay(0.05, function()
		spark:Destroy()
	end)
	task.delay(0.06, function()
		flashPart:Destroy()
	end)
	if len > 1 then
		local tracer = fxPart(CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2), Vector3.new(0.05, 0.05, len))
		tracer.Material = Enum.Material.Neon
		tracer.Color = Color3.fromRGB(255, 226, 170)
		tracer.Transparency = 0.55
		TweenService:Create(tracer, TweenInfo.new(0.12), { Transparency = 1 }):Play()
		task.delay(0.15, function()
			tracer:Destroy()
		end)
	end
	if hit ~= true then
		-- (A miss: something nearby takes it.)
		oneShot("PropBump", to, { Volume = 0.25, PlaybackSpeed = 1.6, RollOffMaxDistance = 40 }, 2)
	end
end

-- Radio chatter: a couple of seconds of the dispatch clip, quiet, close to the officer only.
local function radio(part: any)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then
		return
	end
	if (part.Position - camPos()).Magnitude > RADIO_RANGE then
		return
	end
	local start = math.random() * 4
	oneShot("CareerDispatch", part, {
		Volume = 0.22,
		PlaybackSpeed = 0.97 + math.random() * 0.06,
		PlaybackRegionsEnabled = true,
		PlaybackRegion = NumberRange.new(start, start + 2.2 + math.random() * 1.2),
		RollOffMinDistance = 3,
		RollOffMaxDistance = 28,
	}, 5)
end

-- Cuffs ---------------------------------------------------------------------------------------------

local cuffGui: ScreenGui? = nil
local cuffShade: Frame? = nil
local cuffLine: TextLabel? = nil
local cuffBar: Frame? = nil

local function ensureCuffGui()
	if cuffGui and cuffGui.Parent then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CareerCopsCuffs"
	g.IgnoreGuiInset = true
	g.ResetOnSpawn = false
	g.DisplayOrder = 40
	local shade = Instance.new("Frame")
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 1
	shade.BorderSizePixel = 0
	shade.Parent = g
	local line = Instance.new("TextLabel")
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.new(0.5, 0, 1, -120)
	line.Size = UDim2.fromOffset(400, 30)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.Oswald
	line.TextSize = 24
	line.TextColor3 = Color3.fromRGB(232, 224, 210)
	line.TextTransparency = 1
	line.Text = "Pull away."
	line.Parent = g
	local track_ = Instance.new("Frame")
	track_.AnchorPoint = Vector2.new(0.5, 1)
	track_.Position = UDim2.new(0.5, 0, 1, -108)
	track_.Size = UDim2.fromOffset(180, 2)
	track_.BackgroundColor3 = Color3.fromRGB(232, 224, 210)
	track_.BackgroundTransparency = 1
	track_.BorderSizePixel = 0
	track_.Parent = g
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(170, 40, 36)
	bar.BackgroundTransparency = 1
	bar.BorderSizePixel = 0
	bar.Parent = track_
	g.Parent = player:WaitForChild("PlayerGui")
	cuffGui, cuffShade, cuffLine, cuffBar = g, shade, line, bar
end

local function cuff(progress: any)
	ensureCuffGui()
	local shade, line, bar = cuffShade :: Frame, cuffLine :: TextLabel, cuffBar :: Frame
	local track_ = bar.Parent :: Frame
	if typeof(progress) ~= "number" then
		TweenService:Create(shade, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(line, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(track_, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bar, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		return
	end
	local k = math.clamp(progress, 0, 1)
	shade.BackgroundTransparency = 1 - (0.15 + 0.35 * k)
	line.TextTransparency = 0.1
	track_.BackgroundTransparency = 0.7
	bar.BackgroundTransparency = 0.1
	bar.Size = UDim2.fromScale(k, 1)
end

local function arrested()
	cuff(nil)
	if Audio then
		Audio.play("CareerCuff", { Volume = 0.8, PlaybackSpeed = 1.05 })
	end
end

-- Init ------------------------------------------------------------------------------------------------

function CopsFx.init(ctx)
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any)
		if kind ~= "CareerCops" then
			return
		end
		local ok, err = pcall(function()
			if what == "shot" then
				shot(a, b, c, d)
			elseif what == "radio" then
				radio(a)
			elseif what == "cuff" then
				cuff(a)
			elseif what == "arrest" then
				arrested()
			end
		end)
		if not ok then
			warn("[Career Cops]", what, err)
		end
	end)
	for _, m in CollectionService:GetTagged(TAG) do
		track(m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(m)
		task.defer(track, m) -- (its parts arrive with it; a beat for the attributes)
	end)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	RunService.RenderStepped:Connect(updateCars)
end

return CopsFx
