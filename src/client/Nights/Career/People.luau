-- ModuleScript → Client.Nights.Career.People
-- The career heist's people and creatures, client side (server: Nights/Career Residents, Cops,
-- Monsters; docs/CAREER.md part D):
--   Voices: a resident's "Help!" and the 911 call ("CareerPeople" "say": text-to-speech from
--   their head, a plain voice, pitched per person).
--   Phones (tag CareerPhone): the screen's glow while it's up; 9-1-1 on the keypad and the ringback,
--   cut dead the moment the call's stopped (PhoneUp false, the phone dropped or gone, its holder
--   knocked over, out cold or dead: BystanderDown / BystanderDead).
--   Cruisers (tag CareerCruiser): driven smoothly along the route the server gives them (Route,
--   RouteT0, RouteSpeed, RouteAccel: the same sums as Cops' `along`), the light bar flashing red
--   and blue (Lights), the siren (Siren) and the engine while it drives.
--   Shots: an officer's (CareerPeople "shot"): the pistol's crack, a muzzle flash, a faint tracer.
--   Cuffs: an officer has hold of you (CareerPeople "cuff", 0..1): the screen closes in and one
--   quiet line ("Pull away."); arrested ("arrest"), the ratchet and black.
--   Dogs (AnimRig "CareerDog": Night 4's woods dog, copied): walk, gallop, snarl, a low growl if
--   you creep up on one.
-- Phase 2 (P: security and the party):
--   Cameras (tag CareerCamera): the head sweeps on the server's clock (SweepBase, SweepT0,
--   SweepPeriod, SweepAngle: the same sums as server Cameras), a small red LED blinks, solid while
--   it has someone in view (Spotting); broken (Broken), it droops, sparks once and goes dark.
--   Speakers (tag CareerSpeaker): the party's music, from the speaker (Music = a Sounds name,
--   MusicT0 = when it started, Playing), muffled when there's a wall between you; it cuts dead
--   when the party panics or the speaker's broken.
--   Zip ties (prompts tagged CareerTiePrompt): shown only while you have zip ties.
--   Hits: your shot (GunFx) or your bat / axe swing landing on a camera or a speaker is told to
--   the server ("Drive" { career = "PHit" }), which checks it (server/Gun only tells clients
--   where its bullets land).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Holdup = require(ReplicatedStorage.Shared.CareerHoldup)

local People = {}

local player = Players.LocalPlayer
local Audio: any = nil

local VOICE_RANGE = 110
local LIGHTS_RANGE = 500
local PISTOL_END = 1.6 -- (the shot clip holds several: the first only, as client/Gun)

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Voices ------------------------------------------------------------------------------------------

-- A guard who's down, out cold, tied or dead makes no sound (server Career/Guards' RADIO_CUT:
-- "hush", his model, which carries GuardQuiet for as long as it lasts). What's playing from him
-- stops now: his radio (the CareerDispatch sound on his head) and his voice (its emitter); and
-- one of those that reaches him late, a line still being made when he fell, is stopped as it
-- arrives. Nothing else on him is touched (a blow's thud, the zip tie).
local hushed: { [Instance]: { RBXScriptConnection } } = {}

local function quiet(d: Instance)
	if d:IsA("Sound") then
		if d.Name == "CareerDispatch" then
			d:Stop()
			d:Destroy()
		end
	elseif d:IsA("AudioEmitter") and d.Name == "VoiceEmitter" then
		d:Destroy()
	end
end

local function hush(model: any)
	if typeof(model) ~= "Instance" then
		return
	end
	for _, d in model:GetDescendants() do
		quiet(d)
	end
	if hushed[model] then
		return
	end
	local conns: { RBXScriptConnection } = {}
	hushed[model] = conns
	local function done()
		if hushed[model] == conns and (model:GetAttribute("GuardQuiet") ~= true or not model.Parent) then
			hushed[model] = nil
			for _, c in conns do
				c:Disconnect()
			end
		end
	end
	table.insert(
		conns,
		model.DescendantAdded:Connect(function(d)
			if model:GetAttribute("GuardQuiet") == true then
				task.defer(quiet, d)
			end
		end)
	)
	table.insert(conns, model:GetAttributeChangedSignal("GuardQuiet"):Connect(done))
	table.insert(conns, model.AncestryChanged:Connect(done))
end

local function say(part: any, text: any, opts: any)
	if not Audio or typeof(part) ~= "Instance" or not part:IsA("BasePart") or typeof(text) ~= "string" then
		return
	end
	local who = part:FindFirstAncestorOfClass("Model")
	if who and who:GetAttribute("GuardQuiet") == true then
		return
	end
	if (part.Position - camPos()).Magnitude > VOICE_RANGE then
		return
	end
	-- (Their few lines, said all night by everyone: made once and kept, Audio's Keep; and heard
	-- out to VOICE_RANGE.)
	local voice = if typeof(opts) == "table" then table.clone(opts) else {}
	voice.Keep = true
	voice.Range = VOICE_RANGE
	Audio.speak(text, part, voice)
end

-- Phones ------------------------------------------------------------------------------------------

type Phone = { part: BasePart, light: PointLight?, taps: number, lastDial: number?, dial: Sound? }
local phones: { [BasePart]: Phone } = {}

-- The call's over: the phone's down (hidden, PhoneUp false: Residents' cancelDial), gone, or in the
-- hand of someone on the floor or dead.
local function hungUp(part: BasePart): boolean
	if not part:IsDescendantOf(workspace) or part:GetAttribute("PhoneUp") ~= true or part.Transparency >= 1 then
		return true
	end
	local m = part:FindFirstAncestorOfClass("Model")
	return m ~= nil and (m:GetAttribute("BystanderDown") == true or m:GetAttribute("BystanderDead") == true)
end

local function stopDial(ph: Phone)
	local s = ph.dial
	ph.dial = nil
	if s then
		s:Stop()
		s:Destroy()
	end
end

local function trackPhone(inst: Instance)
	if not inst:IsA("BasePart") or phones[inst] then
		return
	end
	local screen = inst:FindFirstChild("Screen") :: BasePart?
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 205, 255)
	light.Range = 7
	light.Brightness = 0
	light.Shadows = false
	light.Parent = screen or inst
	phones[inst] = { part = inst, light = light, taps = 0, lastDial = nil, dial = nil }
end

local function updatePhones()
	local t = workspace:GetServerTimeNow()
	local cam = camPos()
	for part, ph in phones do
		if not part.Parent then
			stopDial(ph)
			phones[part] = nil
			continue
		end
		if ph.dial and (not ph.dial.Parent or hungUp(part)) then
			stopDial(ph) -- (knocked down mid-call: not one more ring)
		end
		local up = part:GetAttribute("PhoneUp") == true
		local light = ph.light
		if light then
			light.Brightness = if up then 1.1 + math.sin(os.clock() * 3) * 0.1 else 0
		end
		local dial = part:GetAttribute("DialAt")
		if typeof(dial) == "number" and dial ~= ph.lastDial then
			ph.lastDial = dial
			ph.taps = 0
			stopDial(ph) -- (a new call: the last one's sound is done)
		end
		-- 9-1-1 on the keypad, then it rings (CareerDial911: one sound, heard through a window). The
		-- Sound is kept (Audio.playAt returns it) so the call can be cut off.
		if up and typeof(dial) == "number" and ph.taps < 1 and t >= dial and not hungUp(part) then
			ph.taps = 1
			if (part.Position - cam).Magnitude < 70 and Audio then
				ph.dial = Audio.playAt("CareerDial911", part, {
					Volume = 0.75,
					RollOffMinDistance = 5,
					RollOffMaxDistance = 55,
				})
			end
		end
	end
end

-- Cruisers ----------------------------------------------------------------------------------------

type Cruiser = {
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
local cruisers: { [Model]: Cruiser } = {}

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

local function poseAt(pts: { Vector3 }, cum: { number }, s: number, length: number): CFrame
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
	return CFrame.lookAt(p, p + d.Unit)
end

local function readRoute(c: Cruiser)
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

local function findBar(c: Cruiser)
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

local function trackCruiser(inst: Instance)
	if not inst:IsA("Model") or cruisers[inst] then
		return
	end
	local c: Cruiser = {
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
	findBar(c)
	cruisers[inst] = c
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

local function updateCruisers()
	local t = os.clock()
	local now = workspace:GetServerTimeNow()
	local cam = camPos()
	for model, c in cruisers do
		if not model.Parent then
			stopSound(c.siren)
			stopSound(c.engine)
			cruisers[model] = nil
			continue
		end
		c.root = c.root or model.PrimaryPart
		local root = c.root
		if not root then
			continue
		end
		if #c.red == 0 and #c.blue == 0 then
			findBar(c) -- (streamed in after it arrived)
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
				root.CFrame = poseAt(c.pts, c.cum, s, c.length)
			end
		end
		local near = (root.Position - cam).Magnitude < LIGHTS_RANGE
		-- The light bar: red, blue, a double flash each.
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
		-- The engine while it moves.
		if driving and not c.engine and Audio then
			c.engine = Audio.loopAt("CareerCruiser", root, {
				Volume = 0.55,
				PlaybackSpeed = 1.1,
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

-- `extra` (a homeowner's shotgun, server Career/HomeGuns): { Speed = the report's pitch, More =
-- { Vector3 }: where the rest of its pattern went, a line each }.
local function shot(from: any, to: any, hit: any, extra: any)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local pitch = if typeof(extra) == "table" and typeof(extra.Speed) == "number" then extra.Speed else 1
	if Audio then
		Audio.playAt("PistolShot", from, {
			Volume = 1,
			PlaybackSpeed = (0.96 + math.random() * 0.08) * pitch,
			PlaybackRegionsEnabled = true,
			PlaybackRegion = NumberRange.new(0, PISTOL_END),
			RollOffMinDistance = 20,
			RollOffMaxDistance = 600,
		})
	end
	local flashPart = fxPart(CFrame.new(from), Vector3.new(0.4, 0.4, 0.4))
	flashPart.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 214, 150)
	light.Range = 16
	light.Brightness = 4
	light.Parent = flashPart
	task.delay(0.06, function()
		flashPart:Destroy()
	end)
	local len = (to - from).Magnitude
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
	if typeof(extra) == "table" and typeof(extra.More) == "table" then
		for i, at in extra.More do
			local far = if typeof(at) == "Vector3" then (at - from).Magnitude else 0
			if i > 8 or far <= 1 then
				continue
			end
			local line = fxPart(CFrame.lookAt(from, at) * CFrame.new(0, 0, -far / 2), Vector3.new(0.04, 0.04, far))
			line.Material = Enum.Material.Neon
			line.Color = Color3.fromRGB(255, 226, 170)
			line.Transparency = 0.7
			TweenService:Create(line, TweenInfo.new(0.12), { Transparency = 1 }):Play()
			task.delay(0.15, function()
				line:Destroy()
			end)
		end
	end
	if hit ~= true and Audio then
		-- (A miss: something nearby takes it.)
		Audio.playAt("PropBump", to, { Volume = 0.25, PlaybackSpeed = 1.6, RollOffMaxDistance = 40 })
	end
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
	g.Name = "CareerCuffs"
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
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 1)
	track.Position = UDim2.new(0.5, 0, 1, -108)
	track.Size = UDim2.fromOffset(180, 2)
	track.BackgroundColor3 = Color3.fromRGB(232, 224, 210)
	track.BackgroundTransparency = 1
	track.BorderSizePixel = 0
	track.Parent = g
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = Color3.fromRGB(170, 40, 36)
	bar.BackgroundTransparency = 1
	bar.BorderSizePixel = 0
	bar.Parent = track
	g.Parent = player:WaitForChild("PlayerGui")
	cuffGui, cuffShade, cuffLine, cuffBar = g, shade, line, bar
end

local function cuff(progress: any)
	ensureCuffGui()
	local shade, line, bar = cuffShade :: Frame, cuffLine :: TextLabel, cuffBar :: Frame
	local track = bar.Parent :: Frame
	if typeof(progress) ~= "number" then
		TweenService:Create(shade, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(line, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(track, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bar, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		return
	end
	local k = math.clamp(progress, 0, 1)
	shade.BackgroundTransparency = 1 - (0.15 + 0.35 * k)
	line.TextTransparency = 0.1
	track.BackgroundTransparency = 0.7
	bar.BackgroundTransparency = 0.1
	bar.Size = UDim2.fromScale(k, 1)
end

local function arrested()
	cuff(nil)
	if Audio then
		Audio.play("CareerCuff", { Volume = 0.8, PlaybackSpeed = 1.05 })
	end
end

-- Dogs (from Night4/Fauna's dog) ----------------------------------------------------------------------

type Dog = {
	model: Model,
	root: BasePart?,
	head: BasePart?,
	motors: { [string]: Motor6D },
	phase: number,
	seed: number,
	nextSound: number,
}
local dogs: { [Model]: Dog } = {}

local function A(x: number, y: number, z: number): CFrame
	return CFrame.Angles(x, y, z)
end

local function trackDog(model: Instance)
	if not model:IsA("Model") or dogs[model] or model:GetAttribute("AnimRig") ~= "CareerDog" then
		return
	end
	local motors = {}
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			motors[d.Name] = d
		end
	end
	dogs[model] = {
		model = model,
		root = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") :: BasePart?,
		head = model:FindFirstChild("Head", true) :: BasePart?,
		motors = motors,
		phase = math.random() * 6,
		seed = math.random() * 100,
		nextSound = os.clock() + 2 + math.random() * 4,
	}
	model.DescendantAdded:Connect(function(d)
		local b = dogs[model]
		if b and d:IsA("Motor6D") then
			b.motors[d.Name] = d
		end
	end)
end

local function set(b: Dog, name: string, target: CFrame, k: number)
	local m = b.motors[name]
	if m then
		m.Transform = m.Transform:Lerp(target, k)
	end
end

local function dog(b: Dog, state: string, t: number, dt: number, speed: number, dist: number)
	local k = math.min(1, dt * 12)
	local chase = state == "Chase"
	local hurt = state == "Hurt"
	local move = math.clamp(speed / 14, 0, 1.3)
	b.phase += dt * (2 + speed * (if chase then 0.85 else 0.75))
	local ph = b.phase
	local sw = (if chase then 0.85 else 0.5) * move
	if chase and move > 0.3 then
		set(b, "FrontLeftHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "FrontRightHip", A(math.sin(ph + 0.45) * sw, 0, 0), k)
		set(b, "BackLeftHip", A(math.sin(ph + math.pi) * sw, 0, 0), k)
		set(b, "BackRightHip", A(math.sin(ph + math.pi + 0.45) * sw, 0, 0), k)
		set(b, "Root", CFrame.new(0, math.abs(math.sin(ph)) * 0.25, 0) * A(math.sin(ph) * 0.12, 0, 0), k)
	else
		set(b, "FrontLeftHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "BackRightHip", A(math.sin(ph) * sw, 0, 0), k)
		set(b, "FrontRightHip", A(-math.sin(ph) * sw, 0, 0), k)
		set(b, "BackLeftHip", A(-math.sin(ph) * sw, 0, 0), k)
		local breath = math.sin(t * (if move < 0.1 then 5 else 9) + b.seed) * 0.03
		set(b, "Root", CFrame.new(0, breath + math.abs(math.sin(ph)) * 0.06 * move, 0), k)
	end
	local head: CFrame
	local jaw: CFrame
	if hurt then
		head = A(-0.5, 0, 0.35)
		jaw = A(-0.35, 0, 0)
		set(b, "Root", A(0.15, 0, 0.3), math.min(1, dt * 20))
	elseif chase then
		head = A(-0.1 + math.sin(t * 9) * 0.06, 0, 0)
		jaw = A(-(0.15 + math.abs(math.sin(t * 8 + b.seed)) * 0.45), 0, 0)
	elseif state == "Stalk" then
		head = A(-0.42 + math.sin(t * 1.3 + b.seed) * 0.03, math.sin(t * 0.5 + b.seed) * 0.12, 0)
		jaw = A(-0.14, 0, 0)
	else
		head = A(-0.2 + math.sin(t * 0.8 + b.seed) * 0.1, math.sin(t * 0.45 + b.seed) * 0.6, 0)
		jaw = A(-0.08 - math.max(0, math.sin(t * 6)) * 0.05, 0, 0)
	end
	set(b, "Neck", head, k)
	set(b, "Jaw", jaw, k)
	local tail = if chase
		then A(-0.3, math.sin(t * 10) * 0.15, 0)
		elseif hurt then A(0.8, 0, 0)
		else A(0.55, math.sin(t * 1.5 + b.seed) * 0.25, 0)
	set(b, "Tail", tail, k)
	if ((state == "Idle" and dist < 24) or (state == "Stalk" and dist < 34)) and t > b.nextSound and Audio then
		b.nextSound = t + 5 + math.random() * 5
		Audio.playAt("CareerGrowl", b.head or b.root, {
			Volume = if state == "Stalk" then 0.45 else 0.35,
			PlaybackSpeed = 0.8 + math.random() * 0.1,
			RollOffMinDistance = 4,
			RollOffMaxDistance = 42,
		})
	end
end

local function updateDogs(dt: number)
	local t = os.clock()
	local cam = camPos()
	for model, b in dogs do
		if not model.Parent then
			dogs[model] = nil
			continue
		end
		local root = b.root
		if not root then
			b.root = model.PrimaryPart
			continue
		end
		local state = model:GetAttribute("MinionState") or "Idle"
		if state == "Dead" then
			continue
		end
		local dist = (root.Position - cam).Magnitude
		if dist > 160 then
			continue
		end
		local v = root.AssemblyLinearVelocity
		dog(b, state, t, dt, Vector3.new(v.X, 0, v.Z).Magnitude, dist)
	end
end

-- Cameras (phase 2, P) --------------------------------------------------------------------------------

type Cam = {
	part: BasePart,
	led: BasePart?,
	light: PointLight?,
	scan: SpotLight?,
	cone: { Beam }?, -- (the cone's cards: one, or CONE_STOPS' fan of CONE_SLICES)
	coneEnd: { Attachment }?, -- (each card's far end: CONE_STOPS moves it)
	coneAt: number, -- (os.clock of the fan's last cut)
	coneSeen: boolean?, -- (how see-through the cards were last set: idle or seeing)
	sparked: boolean,
}
local cams: { [BasePart]: Cam } = {}
local CAM_RANGE = 260
local LED_ON, LED_DIM = Color3.fromRGB(255, 40, 32), Color3.fromRGB(70, 16, 14)
-- The scan light (2026-12-14, the owner asked for security cameras that send the guards; the
-- town had them, and nobody had noticed): a working camera throws a dim red cone where it looks,
-- its own view (server Career/Cameras: CONE across, RANGE long), so the patch it watches sweeps
-- over the ground and the walls and you can step round it; brighter while it has someone. Only
-- on cameras within SCAN_NEAR of the view. CAMERA_SCAN false: the blinking LED alone, as before.
local CAMERA_SCAN = true
local SCAN_NEAR = 150
local SCAN_ANGLE = 50
local SCAN_RANGE = 45
local SCAN_IDLE, SCAN_SEEN = 4, 9
-- The cone in the air (the same day: a camera high on a wall, the mansion's at 14 studs, throws
-- its light's pool 50 studs out, past the light's reach, so nothing showed on the lawn). A faint
-- red haze the shape of its view, from the lens to RANGE out, always turned to the screen: you
-- see where it's looking from anywhere, and it thickens while it has someone. SCAN_CONE false:
-- the light alone. (How see-through it is, at the lens and at the far end: idle, then seeing.)
local SCAN_CONE = true
local CONE_IDLE, CONE_SEEN = { 0.9, 1 }, { 0.72, 0.97 }
-- 2026-12-14, later, the owner: "i see the security cameras have a red light where they scan,
-- ideally they shouldnt, maybe you can make that a perk that you can see where they're looking,
-- but also these lights shouldnt phase through walls as im seeing them do in the gas station".
-- Two things:
--   SCAN_NEEDS_PERK: the scan light and the cone are drawn only for a player who has bought
--   Camera sense (the "Spotter" upgrade, attr CareerSpotter). Without it a camera is its blinking
--   LED. false: everyone sees them, as that morning.
--   CONE_STOPS: the cone is a flat card in the air, and a card stops at nothing: in the gas
--   station it ran on through the back wall into the lot. Now it is a fan of CONE_SLICES narrow
--   cards side by side across the view, and each ends where a ray down its middle meets
--   something (not glass or anything else you see through), CONE_HZ times a second a camera: the
--   fan is the shape of what the camera can see, round a shelf and up to a wall. (One card cut
--   at the nearest of five rays was tried first: a camera turned toward the wall it hangs on
--   had an edge ray in that wall, and the whole cone shrank to nothing for half of every sweep.)
--   false: one card, its full length whatever is in the way. (The light itself has cast shadows
--   from the start: it was the card that went through.)
local SCAN_NEEDS_PERK = true
local SPOTTER_ATTR = "CareerSpotter" -- (Shared.upgradeAttr("Spotter"): the perk's level)
if SCAN_NEEDS_PERK then
	-- (A perk somebody paid for: a haze they can make out across a room, not the hint it was when
	-- everyone had it. Seen in the gas station at 0.9: the light's pool on the floor, no cone.)
	CONE_IDLE, CONE_SEEN = { 0.8, 0.95 }, { 0.6, 0.9 }
end
local CONE_STOPS = true
local CONE_HZ = 10
local CONE_SLICES = 5
local CONE_MIN = 0.5 -- studs: a slice is never shorter than this (its lens at a wall)
local coneParams = RaycastParams.new()
coneParams.FilterType = Enum.RaycastFilterType.Exclude
coneParams.IgnoreWater = true

local function hasSpotter(): boolean
	return not SCAN_NEEDS_PERK or (tonumber(player:GetAttribute(SPOTTER_ATTR)) or 0) > 0
end

-- How far along `dir` (a unit vector) from `from` the first thing that blocks a view is, up to
-- `reach`. What you can see through (glass, a doorway's invisible frame) doesn't.
local function clearReach(from: Vector3, dir: Vector3, reach: number): number
	local gone = 0
	for _ = 1, 4 do
		local hit = workspace:Raycast(from + dir * gone, dir * (reach - gone), coneParams)
		if not hit then
			return reach
		end
		local d = gone + hit.Distance
		if hit.Instance.Transparency <= 0.6 then
			return d
		end
		gone = d + 0.1
		if gone >= reach then
			return reach
		end
	end
	return gone
end

-- A slice of the cone's fan: the angle of its middle off the view's axis (radians, about the
-- LED's own up) and how wide it is across (radians). One slice: the whole cone.
local function sliceOf(i: number, n: number): (number, number)
	local across = math.rad(SCAN_ANGLE) / n
	return (i - (n + 1) / 2) * across, across
end

local function trackCamera(inst: Instance)
	local part: BasePart? = nil
	if inst:IsA("BasePart") then
		part = inst
	elseif inst:IsA("Model") then
		part = inst.PrimaryPart
	end
	if part and not cams[part] then
		cams[part] = {
			part = part,
			led = nil,
			light = nil,
			scan = nil,
			cone = nil,
			coneEnd = nil,
			coneAt = 0,
			sparked = false,
		}
	end
end

local function sparks(part: BasePart)
	local att = Instance.new("Attachment")
	att.Parent = part
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(255, 236, 180), Color3.fromRGB(255, 150, 60))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.09, 0)
	e.Lifetime = NumberRange.new(0.25, 0.6)
	e.Speed = NumberRange.new(6, 14)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(24)
	local flashLight = Instance.new("PointLight")
	flashLight.Color = Color3.fromRGB(255, 220, 160)
	flashLight.Range = 8
	flashLight.Brightness = 3
	flashLight.Parent = att
	task.delay(0.08, function()
		flashLight:Destroy()
	end)
	task.delay(1.5, function()
		att:Destroy()
	end)
end

local function ledOf(c: Cam): (BasePart, PointLight)
	local led, light = c.led, c.light
	if led and led.Parent and light then
		return led, light
	end
	local p = Instance.new("Part")
	p.Name = "CameraLED"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.16, 0.16, 0.16)
	p.Material = Enum.Material.SmoothPlastic
	p.Color = LED_DIM
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace
	local l = Instance.new("PointLight")
	l.Color = LED_ON
	l.Range = 3
	l.Brightness = 0
	l.Shadows = false
	l.Parent = p
	c.led, c.light = p, l
	if CAMERA_SCAN then
		-- (On the LED: it rides the head's frame, out in front of the lens, so nothing of the
		-- camera's own is in the cone's way. Its Front is the way the head looks.)
		local scan = Instance.new("SpotLight")
		scan.Name = "Scan"
		scan.Face = Enum.NormalId.Front
		scan.Color = LED_ON
		scan.Angle = SCAN_ANGLE
		scan.Range = SCAN_RANGE
		scan.Brightness = 0
		scan.Shadows = true
		scan.Parent = p
		c.scan = scan
		if SCAN_CONE then
			local a0 = Instance.new("Attachment")
			a0.Parent = p
			local n = if CONE_STOPS then CONE_SLICES else 1
			local cards, ends = {}, {}
			for i = 1, n do
				local turn, across = sliceOf(i, n)
				local a1 = Instance.new("Attachment")
				a1.Name = "ConeEnd"
				a1.Position = CFrame.Angles(0, turn, 0):VectorToWorldSpace(Vector3.new(0, 0, -SCAN_RANGE))
				a1.Parent = p
				local cone = Instance.new("Beam")
				cone.Name = "ScanCone"
				cone.Attachment0, cone.Attachment1 = a0, a1
				cone.FaceCamera = true
				cone.Segments = 1
				cone.Width0 = 0.3 / n
				cone.Width1 = 2 * SCAN_RANGE * math.tan(across / 2)
				cone.Color = ColorSequence.new(LED_ON)
				cone.LightEmission = 1
				cone.LightInfluence = 0
				cone.Transparency = NumberSequence.new(CONE_IDLE[1], CONE_IDLE[2])
				cone.Enabled = false
				cone.Parent = p
				cards[i], ends[i] = cone, a1
			end
			c.cone, c.coneEnd, c.coneSeen = cards, ends, false
		end
	end
	return p, l
end

local function updateCameras()
	local now = workspace:GetServerTimeNow()
	local t = os.clock()
	local cam = camPos()
	local spotter = hasSpotter()
	for part, c in cams do
		if not part.Parent then
			if c.led then
				c.led:Destroy()
			end
			cams[part] = nil
			continue
		end
		local base = part:GetAttribute("SweepBase")
		if typeof(base) ~= "CFrame" or (base.Position - cam).Magnitude > CAM_RANGE then
			if c.led then
				c.led:Destroy()
				c.led, c.light, c.scan, c.cone, c.coneEnd = nil, nil, nil, nil, nil
			end
			continue
		end
		local broken = part:GetAttribute("Broken") == true
		local cf: CFrame
		if broken then
			cf = base * CFrame.Angles(math.rad(-30), 0, math.rad(14)) -- (hanging off its mount)
			if not c.sparked then
				c.sparked = true
				sparks(part)
			end
		else
			c.sparked = false
			local t0 = part:GetAttribute("SweepT0")
			local period = part:GetAttribute("SweepPeriod")
			local sweep = part:GetAttribute("SweepAngle")
			local a = 0
			if typeof(t0) == "number" and typeof(period) == "number" and typeof(sweep) == "number" and period > 0 then
				a = math.rad(sweep) * math.sin(2 * math.pi * (now - t0) / period)
			end
			cf = CFrame.new(base.Position) * CFrame.fromAxisAngle(Vector3.yAxis, a) * base.Rotation
		end
		if part.Anchored then
			part.CFrame = cf -- (on this screen only: the server never turns it)
		end
		local led, light = ledOf(c)
		led.CFrame = cf * CFrame.new(part.Size.X * 0.32, part.Size.Y * 0.34, -part.Size.Z / 2 - 0.05)
		local spotting = part:GetAttribute("Spotting") == true
		local on = not broken and (spotting or (t % 1.4) < 0.12)
		led.Color = if on then LED_ON else LED_DIM
		led.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		light.Brightness = if on then 0.8 else 0
		local scan = c.scan
		if scan then
			-- (SCAN_NEEDS_PERK: only with Camera sense)
			local near = not broken and spotter and (base.Position - cam).Magnitude <= SCAN_NEAR
			scan.Enabled = near
			scan.Brightness = if spotting then SCAN_SEEN else SCAN_IDLE
			local cards, ends = c.cone, c.coneEnd
			if cards and ends then
				local fresh = c.coneSeen ~= spotting
				c.coneSeen = spotting
				local tr = if spotting then CONE_SEEN else CONE_IDLE
				for _, cone in cards do
					if cone.Enabled ~= near then
						cone.Enabled = near
					end
					if fresh then
						cone.Transparency = NumberSequence.new(tr[1], tr[2])
					end
				end
				if near and CONE_STOPS and t - c.coneAt >= 1 / CONE_HZ then
					c.coneAt = t
					-- (Its own gear only: the landmarks' cameras are parts in a "Security" folder
					-- under the building's model, so the nearest Model above one is the building.)
					local own = part.Parent
					local gear: Instance = if own and (own:IsA("Folder") or own.Name == "SecurityCamera")
						then own
						else part
					coneParams.FilterDescendantsInstances = { gear, led, player.Character :: Instance }
					local ledCF = led.CFrame
					for i, cone in cards do
						local turn, across = sliceOf(i, #cards)
						local way = CFrame.Angles(0, turn, 0):VectorToWorldSpace(Vector3.new(0, 0, -1))
						local len =
							math.max(CONE_MIN, clearReach(ledCF.Position, ledCF:VectorToWorldSpace(way), SCAN_RANGE))
						ends[i].Position = way * len
						cone.Width1 = 2 * len * math.tan(across / 2)
					end
				end
			end
		end
	end
end

-- Speakers (phase 2, P): the party's music ---------------------------------------------------------------

type Speaker = {
	part: BasePart,
	sound: Sound?,
	eq: EqualizerSoundEffect?,
	name: string?,
	nextLook: number,
	muffle: number,
	muffleTo: number,
}
local speakers: { [BasePart]: Speaker } = {}
local SPEAKER_RANGE = 230
-- (2026-12-16, the owner: "cut the party music and police music by 50%". It was 1.1.)
local MUSIC_VOLUME = 0.55

local occParams = RaycastParams.new()
occParams.FilterType = Enum.RaycastFilterType.Exclude
occParams.IgnoreWater = true

local function trackSpeaker(inst: Instance)
	if inst:IsA("BasePart") and not speakers[inst] then
		speakers[inst] = {
			part = inst,
			sound = nil,
			eq = nil,
			name = nil,
			nextLook = 0,
			muffle = 0,
			muffleTo = 0,
		}
	end
end

local function cutMusic(s: Speaker)
	if s.sound then
		s.sound:Destroy()
	end
	s.sound, s.eq, s.name = nil, nil, nil
end

local function ownOf(part: BasePart): { Instance }
	local list: { Instance } = { part }
	local parent = part.Parent
	if parent and parent:IsA("Model") and parent:GetExtentsSize().Magnitude < 12 then
		table.insert(list, parent)
	end
	return list
end

local function updateSpeakers(dt: number)
	local t = os.clock()
	local cam = camPos()
	for part, s in speakers do
		if not part.Parent then
			cutMusic(s)
			speakers[part] = nil
			continue
		end
		local name = part:GetAttribute("Music")
		local want = part:GetAttribute("Playing") == true
			and part:GetAttribute("Broken") ~= true
			and typeof(name) == "string"
			and (part.Position - cam).Magnitude < SPEAKER_RANGE
		if not want then
			if s.sound then
				cutMusic(s) -- (dead: the plug pulled)
			end
			continue
		end
		if not s.sound or s.name ~= name then
			cutMusic(s)
			if not Audio then
				continue
			end
			local snd = Audio.loopAt(name, part, {
				Volume = MUSIC_VOLUME,
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 14,
				RollOffMaxDistance = 190,
			})
			if not snd then
				continue
			end
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain = 2
			eq.MidGain = 0
			eq.HighGain = 0
			eq.Parent = snd
			s.sound, s.eq, s.name = snd, eq, name
			-- (In time with everyone else's: where the song is now.)
			task.spawn(function()
				if not snd.IsLoaded then
					snd.Loaded:Wait()
				end
				local t0 = part:GetAttribute("MusicT0")
				if snd.Parent and typeof(t0) == "number" and snd.TimeLength > 1 then
					snd.TimePosition = (workspace:GetServerTimeNow() - t0) % snd.TimeLength
				end
			end)
		end
		-- Through a wall it's the bass and a murmur.
		if t >= s.nextLook then
			s.nextLook = t + 0.3
			local ignore = ownOf(part)
			if player.Character then
				table.insert(ignore, player.Character)
			end
			occParams.FilterDescendantsInstances = ignore
			local hit = workspace:Raycast(cam, part.Position - cam, occParams)
			s.muffleTo = if hit and hit.Instance.Transparency < 0.6 then 1 else 0
		end
		s.muffle += (s.muffleTo - s.muffle) * math.min(1, dt * 4)
		local eq = s.eq
		if eq then
			eq.HighGain = -30 * s.muffle
			eq.MidGain = -12 * s.muffle
		end
		local snd = s.sound
		if snd then
			snd.Volume = MUSIC_VOLUME * (1 - 0.3 * s.muffle)
		end
	end
end

-- Zip ties (phase 2, P): the "Tie up" prompt, only for players who have any ----------------------------

local tiePrompts: { [ProximityPrompt]: boolean } = {}
local ZIP_ATTR = "CareerCount_ZipTie"

local function zipTies(): number
	local v = player:GetAttribute(ZIP_ATTR)
	return if typeof(v) == "number" then v else 0
end

-- (Not with both hands on something heavy: Career/Handling's CarryingHeavy.)
local function canTie(): boolean
	return zipTies() > 0 and player:GetAttribute("CarryingHeavy") ~= true
end

-- Holding up a cashier (server Career/Holdup): "Rob the register" on one with their hands up,
-- only for whoever has a gun (or anything Shared.CareerHoldup.ranged says) in their hand.
local robPrompts: { [ProximityPrompt]: boolean } = {}

local function canRob(): boolean
	return Holdup.ranged(player:GetAttribute("Equipped"))
		and player:GetAttribute("CarryingHeavy") ~= true
		and player:GetAttribute("CareerDowned") ~= true
end

local function trackTie(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		tiePrompts[inst] = true
		inst.Enabled = canTie()
	end
end

local function updateTies()
	local on = canTie()
	for p in tiePrompts do
		if p.Parent then
			p.Enabled = on
		else
			tiePrompts[p] = nil
		end
	end
end

local function updateRobs()
	local on = canRob()
	for p in robPrompts do
		if p.Parent then
			p.Enabled = on
		else
			robPrompts[p] = nil
		end
	end
end

local function trackRob(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		robPrompts[inst] = true
		updateRobs()
	end
end

-- Hits on cameras and speakers (phase 2, P) -------------------------------------------------------------

local function gadgets(): { BasePart }
	local list = {}
	for part in cams do
		if part.Parent and part:GetAttribute("Broken") ~= true then
			table.insert(list, part)
		end
	end
	for part in speakers do
		if part.Parent and part:GetAttribute("Broken") ~= true then
			table.insert(list, part)
		end
	end
	return list
end

local function report(part: BasePart, how: string)
	Net.Request:FireServer("Drive", { career = "PHit", part = part, how = how })
end

-- My shot (server/Gun's "GunFx" to everyone): did it pass through one?
local function onGunFx(shooter: any, _id: any, from: any, to: any)
	if shooter ~= player or typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local seg = to - from
	local len = seg.Magnitude
	if len < 0.1 then
		return
	end
	local dir = seg / len
	local best, bestAlong = nil, math.huge
	for _, part in gadgets() do
		local k = (part.Position - from):Dot(dir)
		if k < 0 or k > len + 1.5 then
			continue
		end
		local reach = math.max(part.Size.X, part.Size.Y, part.Size.Z) / 2 + 0.35
		if (part.Position - (from + dir * k)).Magnitude <= reach and k < bestAlong then
			best, bestAlong = part, k
		end
	end
	if best then
		report(best, "shot")
	end
end

-- My bat or axe swing (client Avatar.swing): one in reach in front of me?
local function onSwing()
	local e = player:GetAttribute("Equipped")
	if e ~= "Bat" and e ~= "CareerAxe" then
		return
	end
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	local camera = workspace.CurrentCamera
	if not head or not camera then
		return
	end
	local look = camera.CFrame.LookVector
	local best, bestD = nil, 8.5
	for _, part in gadgets() do
		local off = part.Position - head.Position
		local d = off.Magnitude
		if d < bestD and d > 0.1 and look:Dot(off.Unit) > 0.5 then
			best, bestD = part, d
		end
	end
	if best then
		report(best, "melee")
	end
end

-- Init ------------------------------------------------------------------------------------------------

function People.init(ctx)
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any)
		if kind ~= "CareerPeople" then
			return
		end
		local ok, err = pcall(function()
			if what == "say" then
				say(a, b, c)
			elseif what == "hush" then
				hush(a)
			elseif what == "shot" then
				shot(a, b, c, d)
			elseif what == "cuff" then
				cuff(a)
			elseif what == "arrest" then
				arrested()
			end
		end)
		if not ok then
			warn("[Career People]", what, err)
		end
	end)
	for _, p in CollectionService:GetTagged("CareerPhone") do
		trackPhone(p)
	end
	CollectionService:GetInstanceAddedSignal("CareerPhone"):Connect(trackPhone)
	for _, m in CollectionService:GetTagged("CareerCruiser") do
		trackCruiser(m)
	end
	CollectionService:GetInstanceAddedSignal("CareerCruiser"):Connect(function(m)
		task.defer(trackCruiser, m) -- (its parts arrive with it; a beat for the attributes)
	end)
	local minions = workspace:FindFirstChild("Minions")
	local function watch(folder: Instance)
		for _, m in folder:GetChildren() do
			trackDog(m)
		end
		folder.ChildAdded:Connect(function(m)
			task.defer(trackDog, m)
		end)
	end
	if minions then
		watch(minions)
	end
	workspace.ChildAdded:Connect(function(c)
		if c.Name == "Minions" and c:IsA("Folder") then
			watch(c)
		end
	end)
	-- Phase 2 (P): cameras, speakers, zip ties, hits.
	local function scanGadgets()
		for _, inst in CollectionService:GetTagged("CareerCamera") do
			trackCamera(inst)
		end
		for _, inst in CollectionService:GetTagged("CareerSpeaker") do
			trackSpeaker(inst)
		end
	end
	scanGadgets()
	CollectionService:GetInstanceAddedSignal("CareerCamera"):Connect(trackCamera)
	CollectionService:GetInstanceAddedSignal("CareerSpeaker"):Connect(trackSpeaker)
	-- A new town every heist (gs CareerTownSeed, server Career/init's rebuild): the old town's
	-- cameras and speakers drop out as their parts go (the update loops); the new ones come in by
	-- their tags, and a look over the tags again, now and once the rest has replicated, catches a
	-- camera model whose head arrived after its tag.
	Net.gameState():GetAttributeChangedSignal("CareerTownSeed"):Connect(function()
		scanGadgets()
		task.delay(3, scanGadgets)
	end)
	for _, inst in CollectionService:GetTagged("CareerTiePrompt") do
		trackTie(inst)
	end
	CollectionService:GetInstanceAddedSignal("CareerTiePrompt"):Connect(trackTie)
	player:GetAttributeChangedSignal(ZIP_ATTR):Connect(updateTies)
	for _, inst in CollectionService:GetTagged(Holdup.PROMPT_TAG) do
		trackRob(inst)
	end
	CollectionService:GetInstanceAddedSignal(Holdup.PROMPT_TAG):Connect(trackRob)
	CollectionService:GetInstanceRemovedSignal(Holdup.PROMPT_TAG):Connect(function()
		task.defer(updateRobs)
	end)
	for _, attr in { "Equipped", "CarryingHeavy", "CareerDowned" } do
		player:GetAttributeChangedSignal(attr):Connect(updateRobs)
	end
	player:GetAttributeChangedSignal("CarryingHeavy"):Connect(updateTies)
	Net.Event.OnClientEvent:Connect(function(kind: string, ...)
		if kind == "GunFx" then
			local ok, err = pcall(onGunFx, ...)
			if not ok then
				warn("[Career People] GunFx:", err)
			end
		end
	end)
	-- (Every swing goes through Avatar.swing: the bat, and the axe as a Swing item.)
	local Avatar = ctx.Avatar
	if typeof(Avatar) == "table" and typeof(Avatar.swing) == "function" and not Avatar._careerSwingHook then
		local swing = Avatar.swing
		Avatar._careerSwingHook = true
		Avatar.swing = function(...)
			swing(...)
			task.spawn(function()
				local ok, err = pcall(onSwing)
				if not ok then
					warn("[Career People] swing:", err)
				end
			end)
		end
	end
	RunService.RenderStepped:Connect(function(dt)
		updateCruisers()
		updatePhones()
		updateCameras()
		updateSpeakers(dt)
	end)
	RunService.Stepped:Connect(function(_, dt)
		updateDogs(dt)
	end)
end

return People
