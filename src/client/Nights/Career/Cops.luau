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
--   2026-12-14, the tiers (server Career/CopTiers): "AK", the automatic rifle's burst, and
--   "Minigun", a Super SWAT's: each of its rounds drawn as two (a second crack and tracer a
--   twentieth of a second on, a little off the first), so ten a second sound like the motor
--   they are. Before a volley its motor winds up ("spin", part, seconds): the players' minigun's
--   whir from his gun, rising, for that long. That whir is the tell: rounds follow it.
--   2026-12-14, the laser guns (server Career/Lasers; the owner: "a laser mini gun ... a regular
--   laser auto rifle"): "LaserMinigun", and the elite's "LaserRifle" (bursts of three, as the AK's).
--   No crack, flash or tracer: each round is a thin bright bolt of light from the gun to where it
--   went, a white core in an amber glow, gone in a seventh of a second, a short hard tick for its
--   sound and a hot spot where it ends (brighter where it landed on someone). The owner, the same
--   day: "the laser rifle lasers would be red ... the laser mini gun ... would also be red": the
--   server names the colour (workspace's PoliceLaserColor, server Career/Lasers' LASER_RED) and the
--   bolt is that all through, its core only a little paler; nothing named, the amber one as it was.
--   Radio ("radio", part): a short, quiet burst of dispatch chatter from an officer's shoulder or a
--   car (sound only).
--   Cuffs ("cuff", 0..1 | nil): an officer has hold of you, the screen closes in, one quiet line
--   ("Pull away."); arrested ("arrest"), the ratchet and black.
--   On your feet you can fight them ("cuff", 0..1, need, counted, gap: server Cops' struggle):
--   BREAK FREE and a bar, as when a monster has you (UI/Struggle's look and keys). Mash Space (A on
--   a gamepad, the button on touch) to fill it before the line under it, the cuffs closing, runs
--   out. Each press goes to the server to be counted ({ career = "Cuffs" }); it says when you're
--   free ("cuff", nil, as for any other end).

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(script.Parent.Parent.Parent.UI.Theme)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the line a player's bolt leaves)

local CopsFx = {}

local player = Players.LocalPlayer
local Audio: any = nil

local TAG = "CareerPoliceCar"
local LIGHTS_RANGE = 500
local RADIO_RANGE = 60
local SHOT = {
	Pistol = { sound = "PistolShot", stop = 1.6, volume = 1 }, -- (the clip holds several: the first only)
	Rifle = { sound = "RifleShot", stop = 0.9, volume = 0.8 },
	-- (2026-12-14, POLICE_TIERS: the automatic rifle some SWAT carry. A burst is three of these a
	-- tenth of a second apart, so each is a little quieter than the one aimed round.)
	AK = { sound = "RifleShot", stop = 0.9, volume = 0.62 },
	-- (The players' minigun's own: the rifle's crack cut short, higher and quieter. twin: each
	-- round drawn as two.)
	Minigun = { sound = "RifleShot", stop = 0.3, volume = 0.3, speed = 1.2, twin = true },
	-- (The laser minigun: `laser`, its bolts' colour. A stand-in for its sound: the Tesla gun's
	-- crack, its first fifth of a second, pitched up to a tick.)
	LaserMinigun = {
		sound = "TeslaCrack",
		stop = 0.2,
		volume = 0.3,
		speed = 3.2,
		twin = true,
		laser = Color3.fromRGB(255, 140, 50),
	},
	-- (The laser auto rifle: three of these to a burst, as the AK's; the same stand-in, lower.)
	LaserRifle = {
		sound = "TeslaCrack",
		stop = 0.25,
		volume = 0.45,
		speed = 2.3,
		laser = Color3.fromRGB(255, 140, 50),
	},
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

-- A laser gun's bolt: a thin white core in a glow of `color` from `from` to `to`, a light at the
-- gun and a hot spot where it ends.
local function bolt(from: Vector3, to: Vector3, hit: boolean, color: Color3)
	local len = (to - from).Magnitude
	if len < 0.5 then
		return
	end
	-- (The server's colour for them, when it names one: a red beam, red to its core.)
	local named = workspace:GetAttribute("PoliceLaserColor")
	local red = typeof(named) == "Color3"
	if red then
		color = named
	end
	local mid = CFrame.lookAt(from, to) * CFrame.new(0, 0, -len / 2)
	local core = fxPart(mid, Vector3.new(0.06, 0.06, len))
	core.Material = Enum.Material.Neon
	core.Color = if red then color:Lerp(Color3.new(1, 1, 1), 0.35) else Color3.new(1, 0.96, 0.88)
	local halo = fxPart(mid, Vector3.new(0.2, 0.2, len))
	halo.Material = Enum.Material.Neon
	halo.Color = color
	halo.Transparency = if red then 0.3 else 0.55
	local spot = fxPart(CFrame.new(to), Vector3.one * (if hit then 0.9 else 0.45))
	spot.Shape = Enum.PartType.Ball
	spot.Material = Enum.Material.Neon
	spot.Color = color
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = if hit then 14 else 8
	light.Brightness = 3
	light.Shadows = false
	light.Parent = spot
	local muzzle = fxPart(CFrame.new(from), Vector3.one * 0.3)
	muzzle.Transparency = 1
	local glint = Instance.new("PointLight")
	glint.Color = color
	glint.Range = 12
	glint.Brightness = 3
	glint.Shadows = false
	glint.Parent = muzzle
	local fade = TweenInfo.new(0.14)
	TweenService:Create(core, fade, { Transparency = 1 }):Play()
	TweenService:Create(halo, fade, { Transparency = 1 }):Play()
	TweenService:Create(spot, TweenInfo.new(0.22), { Transparency = 1, Size = Vector3.one * 0.1 }):Play()
	task.delay(0.07, function()
		muzzle:Destroy()
	end)
	task.delay(0.16, function()
		core:Destroy()
		halo:Destroy()
	end)
	task.delay(0.24, function()
		spot:Destroy()
	end)
end

local function shot(from: any, to: any, hit: any, gun: any, twin: boolean?)
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then
		return
	end
	local g: any = SHOT[if typeof(gun) == "string" then gun else "Pistol"] or SHOT.Pistol
	if g.twin and not twin then
		-- (The minigun's other barrel: the same round again a beat on, a little off the first.)
		local off = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
		task.delay(0.05, shot, from, to + off, false, gun, true)
	end
	oneShot(g.sound, from, {
		Volume = g.volume,
		PlaybackSpeed = (0.96 + math.random() * 0.08) * (g.speed or 1),
		PlaybackRegionsEnabled = true,
		PlaybackRegion = NumberRange.new(0, g.stop),
		RollOffMinDistance = 20,
		RollOffMaxDistance = 600,
	}, g.stop + 3)
	if g.laser then
		bolt(from, to, hit == true, g.laser) -- (light, not a round: no flash, no tracer, nothing struck)
		return
	end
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
	if hit ~= true and not twin and (not g.twin or math.random() < 0.35) then
		-- (A miss: something nearby takes it. A minigun's: one in three of them heard.)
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

-- A minigun's motor winding up on an officer ("spin", part, seconds): the players' own whir
-- (MinigunSpin), rising, for that long.
local function spin(part: any, seconds: any)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or typeof(seconds) ~= "number" or not Audio then
		return
	end
	if (part.Position - camPos()).Magnitude > 220 then
		return
	end
	local s = Audio.loopAt("MinigunSpin", part, {
		Volume = 0.1,
		PlaybackSpeed = 0.6,
		RollOffMinDistance = 12,
		RollOffMaxDistance = 170,
	})
	if not s then
		return
	end
	local life = math.clamp(seconds, 0.2, 8)
	TweenService:Create(s, TweenInfo.new(math.min(0.9, life), Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Volume = 0.6,
		PlaybackSpeed = 1.6,
	}):Play()
	task.delay(life, function()
		if s.Parent then
			TweenService:Create(s, TweenInfo.new(0.5), { Volume = 0, PlaybackSpeed = 0.7 }):Play()
		end
		task.delay(0.55, function()
			s:Destroy()
		end)
	end)
end

-- Cuffs ---------------------------------------------------------------------------------------------

local cuffGui: ScreenGui? = nil
local cuffShade: Frame? = nil
local cuffLine: TextLabel? = nil
local cuffBar: Frame? = nil

-- The struggle: BREAK FREE, the bar your presses fill and, under it, the line the closing cuffs
-- run down. UI/Struggle's panel in everything you see and press, but drawn here: nothing holds
-- you while the cuffs go on, so nothing of it takes a click or the camera (you can still run and
-- swing), and the bar is the server's count, with your own presses on it at once.
local MASH_ACTION = "CareerCuffsMash"
local MASH_AFTER_ACTION = "CareerCuffsMashAfter"
local MASH_PRIORITY = 3000 -- (over the jump, as UI/Struggle's: Space and A are the mash while it's up)
local MASH_AFTER = 0.35 -- seconds Space stays the mash's once it's over (a press or two run on: no hop)
local MASH_GAP = 1 / 12 -- (presses closer together than this don't count: the server sends its own)
local CUFF_SILENCE = 0.8 -- seconds without a word about the cuffs (ten a second come): they're off

local mashFrame: Frame? = nil
local mashHint: TextLabel? = nil
local mashFill: Frame? = nil
local mashTime: Frame? = nil
local mashTap: TextButton? = nil
local mashOn = false
local mashNeed, mashCount, mashGap, mashLast = 1, 0, MASH_GAP, 0
local mashSeq = 0 -- (the latest end: its unbind is the one that counts)
local cuffSeq = 0 -- (the latest word: CUFF_SILENCE runs from it)

local function mashDraw()
	local fill = mashFill
	if fill then
		fill.Size = UDim2.fromScale(math.clamp(mashCount / mashNeed, 0, 1), 1)
	end
end

-- A press: off to be counted, and on the bar at once. One closer than mashGap to the last
-- wouldn't count there, so it doesn't here (the bar never gets ahead of what the server will
-- count). Past a full bar they still go: the server's the one that says you're free.
local function mashPress()
	local t = os.clock()
	if not mashOn or t - mashLast < mashGap then
		return
	end
	mashLast = t
	mashCount = math.min(mashCount + 1, mashNeed)
	Net.Request:FireServer("Drive", { career = "Cuffs" })
	mashDraw()
end

local function mashKey(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then
		mashPress()
	end
	return Enum.ContextActionResult.Sink
end

local function mashSink(): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

-- The bar up (or kept up): `need` presses, `counted` of them the server's so far.
local function mashOpen(need: number, counted: any, gap: any)
	local frame, hint, tap = mashFrame, mashHint, mashTap
	if not frame or not hint or not tap then
		return
	end
	if not mashOn then
		mashOn = true
		mashCount, mashLast = 0, 0
		local touch = Theme.isTouch()
		hint.Text = if touch
			then "TAP AS FAST AS YOU CAN"
			elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then "MASH Ⓐ"
			else "MASH [SPACE]"
		tap.Visible = touch
		frame.Visible = true
		ContextActionService:UnbindAction(MASH_AFTER_ACTION)
		ContextActionService:BindActionAtPriority(
			MASH_ACTION,
			mashKey,
			false,
			MASH_PRIORITY,
			Enum.KeyCode.Space,
			Enum.KeyCode.ButtonA
		)
	end
	mashNeed = math.max(1, need)
	mashGap = if typeof(gap) == "number" then gap else MASH_GAP
	if typeof(counted) == "number" then
		mashCount = math.max(mashCount, math.min(counted, mashNeed))
	end
	mashDraw()
end

-- The bar down, the keys given back: Space a moment later (MASH_AFTER), so the last of the
-- mashing isn't a jump.
local function mashClose()
	if not mashOn then
		return
	end
	mashOn = false
	if mashFrame then
		mashFrame.Visible = false
	end
	ContextActionService:UnbindAction(MASH_ACTION)
	mashSeq += 1
	local mine = mashSeq
	ContextActionService:BindActionAtPriority(
		MASH_AFTER_ACTION,
		mashSink,
		false,
		MASH_PRIORITY,
		Enum.KeyCode.Space,
		Enum.KeyCode.ButtonA
	)
	task.delay(MASH_AFTER, function()
		if mashSeq == mine then
			ContextActionService:UnbindAction(MASH_AFTER_ACTION)
		end
	end)
end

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
	-- The struggle's prompt, over the shade (UI/Struggle's own places, sizes and colours).
	local mash = Theme.new("Frame", {
		Name = "Mash",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 5,
		Parent = g,
	})
	Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.56),
		Size = UDim2.fromScale(0.8, 0.07),
		Font = Theme.Title,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		TextStrokeTransparency = 0.3,
		Text = "BREAK FREE!",
		ZIndex = 6,
		Parent = mash,
	})
	local hint = Theme.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.67),
		Size = UDim2.fromScale(0.6, 0.05),
		Font = Theme.Bold,
		TextScaled = true,
		TextColor3 = Theme.Colors.Text,
		TextStrokeTransparency = 0.4,
		Text = "",
		ZIndex = 6,
		Parent = mash,
	})
	local back = Theme.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.78),
		Size = UDim2.fromScale(0.42, 0.035),
		BackgroundColor3 = Color3.fromRGB(20, 8, 8),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = mash,
	})
	Theme.corner(back, 6)
	Theme.stroke(back, Color3.fromRGB(120, 30, 28), 2)
	local fill = Theme.new("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.fromRGB(230, 60, 48),
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = back,
	})
	Theme.corner(fill, 6)
	-- How long there is: a thin line under the bar, running out as the cuffs close.
	local timeBack = Theme.new("Frame", {
		Position = UDim2.new(0, 0, 1, 6),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = back,
	})
	local timeLine = Theme.new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(240, 220, 200),
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = timeBack,
	})
	local tap = Theme.new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.84, 0.58),
		Size = UDim2.fromScale(0.22, 0.22),
		BackgroundColor3 = Color3.fromRGB(150, 18, 16),
		AutoButtonColor = true,
		Font = Theme.Title,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(255, 235, 225),
		Text = "TAP!",
		Visible = false,
		ZIndex = 8,
		Parent = mash,
	})
	Theme.new("UIAspectRatioConstraint", { AspectRatio = 1, Parent = tap })
	Theme.corner(tap, 400)
	tap.Activated:Connect(mashPress)
	g.Parent = player:WaitForChild("PlayerGui")
	cuffGui, cuffShade, cuffLine, cuffBar = g, shade, line, bar
	mashFrame, mashHint, mashFill, mashTime, mashTap = mash, hint, fill, timeLine, tap
end

-- progress: how far the cuffs have closed (nil: they're off). need: the presses it takes to break
-- free, while there's a struggle (counted: the server's so far; gap: how close together two count).
local function cuff(progress: any, need: any, counted: any, gap: any)
	ensureCuffGui()
	local shade, line, bar = cuffShade :: Frame, cuffLine :: TextLabel, cuffBar :: Frame
	local track_ = bar.Parent :: Frame
	cuffSeq += 1
	if typeof(progress) ~= "number" then
		mashClose()
		TweenService:Create(shade, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(line, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
		TweenService:Create(track_, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(bar, TweenInfo.new(0.4), { BackgroundTransparency = 1 }):Play()
		return
	end
	-- (No word for CUFF_SILENCE: they're off, whatever became of the message that said so. Nothing
	-- stays on the screen, and Space is the jump again.)
	local mine = cuffSeq
	task.delay(CUFF_SILENCE, function()
		if cuffSeq == mine then
			cuff(nil)
		end
	end)
	local k = math.clamp(progress, 0, 1)
	shade.BackgroundTransparency = 1 - (0.15 + 0.35 * k)
	if typeof(need) == "number" then
		-- Something to fight with: the prompt has it all (the cuffs closing are its line).
		local was = mashOn
		mashOpen(need, counted, gap)
		local left = UDim2.fromScale(1 - k, 1)
		local timeLine = mashTime :: Frame
		if was then
			TweenService:Create(timeLine, TweenInfo.new(0.1, Enum.EasingStyle.Linear), { Size = left }):Play()
		else
			timeLine.Size = left
		end
		line.TextTransparency = 1
		track_.BackgroundTransparency = 1
		bar.BackgroundTransparency = 1
	else
		mashClose()
		line.TextTransparency = 0.1
		track_.BackgroundTransparency = 0.7
		bar.BackgroundTransparency = 0.1
		bar.Size = UDim2.fromScale(k, 1)
	end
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
	local linedAt = 0
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any)
		if kind ~= "CareerCops" then
			return
		end
		local ok, err = pcall(function()
			if what == "shot" then
				shot(a, b, c, d)
				-- (client/Trails' GUN_TRAILS. `e`: it's a player's, server Career/Arsenal's laser
				-- rifle or laser minigun. Its line hangs in the bolt's colour; the minigun's, a
				-- dozen a second at the most and shorter-lived.)
				local g: any = if typeof(d) == "string" then SHOT[d] else nil
				local now = os.clock()
				if e == true and Trails.On and g and typeof(a) == "Vector3" and typeof(b) == "Vector3" then
					if not g.twin then
						Trails.shot(a, b, g.laser or Trails.Colors.Other)
					elseif now - linedAt >= 0.08 then
						linedAt = now
						Trails.shot(a, b, g.laser or Trails.Colors.Other, 0.45)
					end
				end
			elseif what == "spin" then
				spin(a, b)
			elseif what == "radio" then
				radio(a)
			elseif what == "cuff" then
				cuff(a, b, c, d)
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
