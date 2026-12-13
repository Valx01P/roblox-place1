-- ModuleScript → Client.Nights.Night2
-- Night 2, Widow's Reach Mine, client side (contract: docs/NIGHTS.md):
--   • the mine's area grade: near-black, cold, thin fog so beams and candlelight carry; cave reverb
--   • sound beds (deep rumble, a hum in the rock, dripping) plus the pool's trickle and the
--     shaft's wind in place, and one-shots: drips, settling rock, groaning timbers, and now and
--     then a click behind you that isn't anything
--   • everyone's candle: its light and flame follow `CandleLit`; it gutters and burns BLUE as
--     the Tallow Man comes near (the local one is a shadow-casting light on a client part)
--   • the Black Pool: wading slows you, splashes (everyone's), a black mirror of a surface
--   • prompts that say "Inspect" until you hold the right thing (or show the alternative action,
--     e.g. "Lever it over", while you hold the crowbar); the G "share light" prompt on friends
--   • the hazards' FX (server/Nights/Night2/Hazards): a loose roof's burst of grit as it cracks
--     and the shake when it lands; your flame shrinking as you walk into bad air
--   • the fuse wire's live end, from the last laid point to whoever's carrying the spool
--   • your camera's look direction for the server's beam test (Server.Nights.Night2.N2Look)
--   • blast, quake and knockdown FX; the creature itself lives in Creature.luau, the blindlings
--     (small, batable) in Blindlings.luau, the bat roosts' chittering in Roosts.luau (the lost
--     miners and the bats are EnemyRig bodies: they animate themselves / client/EnemyFX)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local NightReady = require(script.Parent.Parent.NightReady)
local Blindlings = require(script.Blindlings)
local Creature = require(script.Creature)
local Roosts = require(script.Roosts)

local Night = {}

local player = Players.LocalPlayer
local Layout = Shared.Layout
local gs = Net.gameState()

local ctx: any
local Audio: any

local function inMine(p: Vector3): boolean
	local a, b = Layout.Min, Layout.Max
	return p.X > a.X and p.X < b.X and p.Y > a.Y and p.Y < b.Y and p.Z > a.Z and p.Z < b.Z
end

local function inWater(p: Vector3): boolean
	for _, w in Layout.Water do
		if Vector2.new(p.X - w.Center.X, p.Z - w.Center.Z).Magnitude < w.Radius and p.Y < w.Top + 2.5 then
			return true
		end
	end
	return false
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function here(): boolean
	return gs:GetAttribute("Mode") == "Night2" and inMine(camPos())
end

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- A client-only anchored part (lights and emitters ride these; never under Terrain).
local function anchor(name: string, at: Vector3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	return p
end

-- Grade ----------------------------------------------------------------------------------------------

local function registerArea()
	ctx.Areas.register({
		name = "Night2Mine",
		contains = inMine,
		woods = 0,
		reverb = Enum.ReverbType.Cave,
		priority = 2,
		grade = {
			tint = Color3.new(0.9, 0.92, 0.97),
			saturation = -0.16,
			contrast = 0.16,
			brightness = -0.015,
			density = -0.1,
			haze = -1.25,
			fog = Color3.new(0.02, 0.022, 0.026),
			decay = Color3.new(0.015, 0.015, 0.018),
			ambient = 0.75,
			outdoor = Vector3.new(0.12, 0.13, 0.16),
			exposure = 0.05,
			bloom = 1.35,
			dof = 0,
			fogRate = 3,
			dustRate = 38,
		},
	})
end

-- Sound ----------------------------------------------------------------------------------------------

local beds: { { sound: Sound?, vol: number } } = {}
local placed: { { sound: Sound?, vol: number } } = {}

local function startBeds()
	local function bed(name: string, vol: number, speed: number?)
		local s = Audio.loop(name, { Volume = 0, PlaybackSpeed = speed or 1 })
		table.insert(beds, { sound = s, vol = vol })
	end
	bed("N2Rumble", 0.45, 0.8)
	bed("N2Hum", 0.16, 0.7)
	bed("N2DripBed", 0.32)
	local function at(name: string, pos: Vector3, vol: number, range: number, speed: number?)
		local holder = anchor("N2Sound_" .. name, pos)
		local s = Audio.loopAt(name, holder, {
			Volume = 0,
			PlaybackSpeed = speed or 1,
			RollOffMaxDistance = range,
			RollOffMinDistance = 8,
		})
		table.insert(placed, { sound = s, vol = vol })
	end
	at("N2Trickle", Layout.Pool + Vector3.new(0, 3, 0), 0.7, 80)
	at("N2Trickle", Layout.Pool + Vector3.new(24, 4, 14), 0.45, 50, 0.85)
	at("N2ShaftWind", Layout.Shaft + Vector3.new(0, 10, 0), 0.8, 110, 0.8)
	at("N2ShaftWind", Layout.Shaft + Vector3.new(0, 46, -24), 0.6, 60)
	at("N2ShaftWind", Layout.Origin + Vector3.new(-226, 14, 0), 0.35, 50, 0.6) -- the dead lift shaft
end

local nextDrip, nextRock, nextCreak, nextClick = 0, 0, 0, 0

local function oneShots(t: number)
	local p = camPos()
	if t > nextDrip then
		nextDrip = t + rand(1.8, 6)
		local at = p + Vector3.new(rand(-22, 22), rand(3, 9), rand(-22, 22))
		Audio.playAt(
			"N2Drip",
			at,
			{ Volume = rand(0.25, 0.6), PlaybackSpeed = rand(0.8, 1.25), RollOffMaxDistance = 40 }
		)
	end
	if t > nextRock then
		nextRock = t + rand(22, 55)
		local dir = Vector3.new(rand(-1, 1), 0, rand(-1, 1)).Unit
		local at = p + dir * rand(35, 70) + Vector3.new(0, rand(4, 12), 0)
		Audio.playAt(if math.random() < 0.6 then "N2Rocks" else "N2RockDrop", at, {
			Volume = rand(0.5, 0.9),
			PlaybackSpeed = rand(0.7, 0.95),
			RollOffMaxDistance = 120,
		})
	end
	if t > nextCreak then
		nextCreak = t + rand(14, 34)
		Audio.playAt("N2Creak", p + Vector3.new(rand(-18, 18), 6, rand(-18, 18)), {
			Volume = rand(0.3, 0.6),
			PlaybackSpeed = rand(0.6, 0.85),
			RollOffMaxDistance = 50,
		})
	end
	-- A knuckle-click right behind you. Usually nothing's there.
	if t > nextClick then
		nextClick = t + rand(45, 100)
		local head = Creature.headPosition()
		if not head or (head - p).Magnitude > 60 then
			local cam = workspace.CurrentCamera
			local back = if cam then -cam.CFrame.LookVector else Vector3.zAxis
			back = Vector3.new(back.X, 0, back.Z)
			back = if back.Magnitude > 0.1 then back.Unit else Vector3.zAxis
			Audio.playAt("N2Click", p + back * rand(7, 12) + Vector3.new(0, 4, 0), {
				Volume = 0.35,
				PlaybackSpeed = rand(0.7, 0.9),
				RollOffMaxDistance = 30,
			})
		end
	end
end

-- Candles --------------------------------------------------------------------------------------------

-- Each flame is two lights (local lights don't fall off with distance, so one big one lights a
-- flat disc): a dim wide spill plus a short warm core right around the hand.
type Candle = { flame: BasePart, light: PointLight, glow: PointLight?, mesh: SpecialMesh?, seed: number }
local candles: { [Model]: Candle | false } = {}
local viewLight: PointLight
local viewGlow: PointLight
local viewPart: Part
local BLUE = Color3.fromRGB(150, 190, 255)
local WARM = Color3.fromRGB(255, 166, 88)
local FLAME_WARM = Color3.fromRGB(230, 104, 28)
local FLAME_BLUE = Color3.fromRGB(70, 120, 255)

local function candleOf(c: Model): Candle?
	local cached = candles[c]
	if cached then
		if cached.flame.Parent then
			return cached
		end
		candles[c] = nil
	elseif cached == false then
		return nil
	end
	local held = c:FindFirstChild("HeldCandle")
	local flame = held and held:FindFirstChild("Flame")
	local light = flame and flame:FindFirstChild("CandleLight")
	if flame and flame:IsA("BasePart") and light and light:IsA("PointLight") then
		local glow = flame:FindFirstChild("CandleGlow")
		local cand = {
			flame = flame,
			light = light,
			glow = if glow and glow:IsA("PointLight") then glow else nil,
			mesh = flame:FindFirstChildOfClass("SpecialMesh"),
			seed = math.random() * 100,
		}
		candles[c] = cand
		return cand
	end
	return nil
end

-- How deep into bad air `pos` is: 1 inside a pocket, fading to 0 six studs out from its edge.
local function airAt(pos: Vector3): number
	local best = 0
	for _, z in Layout.BadAir or {} do
		if math.abs(pos.Y - z.Center.Y) < 12 then
			local d = Vector2.new(pos.X - z.Center.X, pos.Z - z.Center.Z).Magnitude
			best = math.max(best, math.clamp(1 - (d - z.Radius) / 6, 0, 1))
		end
	end
	return best
end

-- Brightness/colour for a candle at `pos`: it gutters and turns blue as the creature nears,
-- and shrinks (a little blue at its root) as it's carried into bad air.
local function candleLook(pos: Vector3, t: number, seed: number, sprint: boolean): (number, number)
	local head = Creature.headPosition()
	local near = 0
	if head then
		near = math.clamp(1 - ((head - pos).Magnitude - 8) / 32, 0, 1)
	end
	local air = airAt(pos)
	local amp = 0.08 + near * 0.45 + (if sprint then 0.25 else 0) + air * 0.3
	local n = math.noise(t * (7 + near * 10), seed) + math.noise(t * 23, seed + 7) * 0.35
	local k = math.clamp(1 + n * amp * 2 - near * 0.35 - air * 0.55, 0.12, 1.25)
	return k, math.max(near, air * 0.3)
end

local function updateCandles(t: number)
	local mine = here()
	local localOn = false
	for _, p in Players:GetPlayers() do
		local c = p.Character
		if not c then
			continue
		end
		local cand = candleOf(c)
		if not cand then
			if candles[c] == nil and c:FindFirstChild("HeldCandle") then
				candles[c] = false -- built but missing parts; don't keep searching
			end
			continue
		end
		local show = mine
			and p:GetAttribute("CandleLit") == true
			and (p:GetAttribute("Equipped") or "Flashlight") == "Candle"
			and p:GetAttribute("Status") == "Alive"
			and not p:GetAttribute("Hidden")
		local flameT = if show then 0 else 1
		if cand.flame.Transparency ~= flameT then
			cand.flame.Transparency = flameT
		end
		if show then
			local k, near = candleLook(cand.flame.Position, t, cand.seed, p:GetAttribute("Sprinting") == true)
			local col = WARM:Lerp(BLUE, near)
			cand.flame.Color = FLAME_WARM:Lerp(FLAME_BLUE, near)
			if cand.mesh then
				cand.mesh.Scale = Vector3.new(0.7 + k * 0.35, 1, 1)
			end
			if p == player then
				localOn = true
				viewPart.CFrame = CFrame.new(cand.flame.Position + Vector3.new(0, 0.35, 0))
				viewLight.Brightness = 1.3 * k
				viewLight.Range = 17 + k * 3 - near * 6
				viewLight.Color = col
				viewGlow.Brightness = 0.7 * k
				viewGlow.Range = 6.5 + k * 1.5 - near * 2
				viewGlow.Color = col
				cand.light.Enabled = false
				if cand.glow then
					cand.glow.Enabled = false
				end
			else
				cand.light.Enabled = true
				cand.light.Brightness = 1.15 * k
				cand.light.Range = 15 + k * 2 - near * 5
				cand.light.Color = col
				if cand.glow then
					cand.glow.Enabled = true
					cand.glow.Brightness = 0.6 * k
					cand.glow.Range = 6 + k * 1.5 - near * 2
					cand.glow.Color = col
				end
			end
		elseif cand.light.Enabled or (cand.glow and cand.glow.Enabled) then
			cand.light.Enabled = false
			if cand.glow then
				cand.glow.Enabled = false
			end
		end
	end
	viewLight.Enabled = localOn
	viewGlow.Enabled = localOn
end

-- Water ----------------------------------------------------------------------------------------------

local splashAt: { [Player]: number } = {}
local splashPart: Part
local splashFx: ParticleEmitter
local waterSaved: { [string]: any }? = nil

-- While you're down here the mine's rock gets its own (local) colours: Night 1 tints Rock and
-- Ground for the woods, far too dark to read by candlelight. Restored when you leave.
local ROCK_LOOK = {
	[Enum.Material.Rock] = Color3.fromRGB(104, 94, 84),
	[Enum.Material.Ground] = Color3.fromRGB(92, 78, 62),
	[Enum.Material.Slate] = Color3.fromRGB(96, 92, 86),
	[Enum.Material.Basalt] = Color3.fromRGB(62, 62, 66),
	[Enum.Material.Mud] = Color3.fromRGB(70, 58, 46),
}
local rockSaved: { [Enum.Material]: Color3 }? = nil

local function waterLook(on: boolean)
	local terrain = workspace.Terrain
	if on and not rockSaved then
		local saved = {}
		for m, col in ROCK_LOOK do
			saved[m] = terrain:GetMaterialColor(m)
			terrain:SetMaterialColor(m, col)
		end
		rockSaved = saved
	elseif not on and rockSaved then
		for m, col in rockSaved do
			terrain:SetMaterialColor(m, col)
		end
		rockSaved = nil
	end
	if on and not waterSaved then
		waterSaved = {
			WaterColor = terrain.WaterColor,
			WaterTransparency = terrain.WaterTransparency,
			WaterReflectance = terrain.WaterReflectance,
			WaterWaveSize = terrain.WaterWaveSize,
			WaterWaveSpeed = terrain.WaterWaveSpeed,
		}
		terrain.WaterColor = Color3.fromRGB(10, 13, 12)
		terrain.WaterTransparency = 0.25
		terrain.WaterReflectance = 0.7
		terrain.WaterWaveSize = 0.03
		terrain.WaterWaveSpeed = 2
	elseif not on and waterSaved then
		for k, v in waterSaved do
			(terrain :: any)[k] = v
		end
		waterSaved = nil
	end
end

local function updateWater(t: number)
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r and p:GetAttribute("Status") == "Alive" and inWater(r.Position) then
			local v = r.AssemblyLinearVelocity
			local speed = Vector3.new(v.X, 0, v.Z).Magnitude
			local gap = if p:GetAttribute("Sprinting") then 0.32 else 0.5
			if speed > 2 and t - (splashAt[p] or 0) > gap then
				splashAt[p] = t
				local feet = r.Position - Vector3.new(0, 2.6, 0)
				Audio.playAt(if math.random() < 0.5 then "N2Splash" else "N2Wade", feet, {
					Volume = if p == player then 0.55 else 0.8,
					PlaybackSpeed = rand(0.85, 1.15),
					RollOffMaxDistance = 70,
				})
				splashPart.CFrame = CFrame.new(feet + Vector3.new(0, 0.6, 0))
				splashFx:Emit(if p:GetAttribute("Sprinting") then 14 else 7)
			end
		end
	end
end

-- Prompts --------------------------------------------------------------------------------------------
-- Objective prompts carry what they need as attributes (Server.Nights.Night2.Objectives):
--   N2Need = item you must carry · N2Equip = item you must hold ·
--   N2AltEquip / N2AltAction / N2AltHold = a different action while holding that item.
-- The server sets the "ready" text; while you're not ready it reads "Inspect" with no hold.

type PromptInfo = { prompt: ProximityPrompt, action: string, hold: number, setAction: string?, setHold: number? }
local prompts: { PromptInfo } = {}

local function indexPrompts(root: Instance)
	for _, d in root:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			table.insert(prompts, { prompt = d, action = d.ActionText, hold = d.HoldDuration })
		end
	end
end

local function updatePrompts()
	local equipped = player:GetAttribute("Equipped") or "Flashlight"
	for _, info in prompts do
		local pr = info.prompt
		local need, equip, alt = pr:GetAttribute("N2Need"), pr:GetAttribute("N2Equip"), pr:GetAttribute("N2AltEquip")
		-- Anything that isn't what we last wrote came from the server: that's the ready version.
		if pr.ActionText ~= info.setAction then
			info.action = pr.ActionText
		end
		if pr.HoldDuration ~= info.setHold then
			info.hold = pr.HoldDuration
		end
		if need == nil and equip == nil and alt == nil then
			continue
		end
		local ready = (need == nil or Config.itemCount(player, need) > 0) and (equip == nil or equipped == equip)
		local action, hold = "Inspect", 0
		if alt ~= nil and equipped == alt then
			action, hold = pr:GetAttribute("N2AltAction") or info.action, pr:GetAttribute("N2AltHold") or info.hold
		elseif ready then
			action, hold = info.action, info.hold
		end
		info.setAction, info.setHold = action, hold
		if pr.ActionText ~= action then
			pr.ActionText = action
		end
		if pr.HoldDuration ~= hold then
			pr.HoldDuration = hold
		end
	end
end

-- G on a friend: light their candle from yours, or hand them some battery. Shown only when
-- there's something to share (the server checks the same things).
local function updateSharePrompts()
	local mine = Config.itemCount(player, "Candle") > 0 and player:GetAttribute("CandleLit") == true
	local battery = player:GetAttribute("Battery") or 0
	local alive = player:GetAttribute("Status") == "Alive"
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart")
		local pr = hrp and hrp:FindFirstChild("N2Share") :: ProximityPrompt?
		if not pr then
			continue
		end
		local action: string? = nil
		if p ~= player and alive and p:GetAttribute("Status") == "Alive" and not p:GetAttribute("Hidden") then
			if mine and Config.itemCount(p, "Candle") > 0 and not p:GetAttribute("CandleLit") then
				action = "Light their candle"
			elseif battery >= 30 and (p:GetAttribute("Battery") or 0) <= Config.BatteryMax - 5 then
				action = "Give battery"
			end
		end
		pr.Enabled = action ~= nil
		if action and pr.ActionText ~= action then
			pr.ActionText = action
		end
	end
end

-- The fuse wire's live end ------------------------------------------------------------------------------

local wireLive: Part? = nil
local roundFolder: Instance? = nil

local function updateWire()
	local by = roundFolder and roundFolder:GetAttribute("WireBy") or 0
	local from = roundFolder and roundFolder:GetAttribute("WireEnd")
	local carrier = by ~= 0 and Players:GetPlayerByUserId(by)
	local c = carrier and carrier.Character
	local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp or typeof(from) ~= "Vector3" then
		if wireLive then
			wireLive.Transparency = 1
		end
		return
	end
	if not wireLive then
		local w = anchor("N2WireLive", from)
		w.Shape = Enum.PartType.Cylinder
		w.Color = Color3.fromRGB(42, 36, 30)
		w.Material = Enum.Material.Fabric
		wireLive = w
	end
	local live = wireLive :: Part
	-- From the floor behind them up into their hands.
	local hand = (hrp :: BasePart).CFrame * Vector3.new(0.4, -0.6, -0.9)
	local d = hand - from
	if d.Magnitude < 0.1 or d.Magnitude > 40 then
		live.Transparency = 1
		return
	end
	live.Transparency = 0
	live.Size = Vector3.new(d.Magnitude, 0.08, 0.08)
	live.CFrame = CFrame.lookAt((hand + from) / 2, hand) * CFrame.Angles(0, math.rad(90), 0)
end

-- Shake, flash, knockdown ------------------------------------------------------------------------------

local shake = 0
local function addShake(amount: number)
	shake = math.max(shake, amount)
end

local dustPart: Part
local dustFx: ParticleEmitter

local function dustFall(n: number)
	dustPart.CFrame = CFrame.new(camPos() + Vector3.new(0, 6, 0))
	dustFx:Emit(n)
end

local function blastFx(at: Vector3)
	local d = (camPos() - at).Magnitude
	addShake(math.clamp(2.2 - d / 70, 0.2, 2.2))
	local flash = anchor("N2BlastFlash", at)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 200, 140)
	light.Range = 60
	light.Brightness = 10
	light.Shadows = true
	light.Parent = flash
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	-- Particles ignore local lights, so "lit" smoke in a dark mine renders as a black wall. Give the
	-- dust its own fire-tinted colour instead (LightInfluence 0) and keep it thin enough to see through.
	smoke.Color = ColorSequence.new(Color3.fromRGB(120, 74, 42), Color3.fromRGB(38, 34, 30))
	smoke.LightInfluence = 0
	smoke.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 16) })
	smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	smoke.Lifetime = NumberRange.new(4, 7)
	smoke.Speed = NumberRange.new(8, 22)
	smoke.SpreadAngle = Vector2.new(180, 180)
	smoke.Drag = 2.5
	smoke.Rate = 0
	smoke.Parent = flash
	smoke:Emit(28)
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / 0.7
		light.Brightness = 10 * math.max(0, 1 - k) ^ 2
		if k > 1 then
			conn:Disconnect()
		end
	end)
	task.delay(8, function()
		flash:Destroy()
	end)
	if d < 160 then
		dustFall(60)
		task.delay(0.8, dustFall, 40)
	end
	if d < 40 then
		ctx.HUD.flashRed(0.15)
	end
end

-- A loose slab cracking: grit bursts off it (and you feel it if you're under it).
local function crackFx(at: Vector3)
	local holder = anchor("N2CrackDust", at)
	local fx = Instance.new("ParticleEmitter")
	fx.Texture = "rbxasset://textures/particles/smoke_main.dds"
	fx.Color = ColorSequence.new(Color3.fromRGB(104, 96, 86))
	fx.LightInfluence = 0
	fx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.8) })
	fx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	fx.Lifetime = NumberRange.new(1.2, 2.4)
	fx.Speed = NumberRange.new(0.5, 3)
	fx.SpreadAngle = Vector2.new(60, 60)
	fx.Acceleration = Vector3.new(0, -9, 0)
	fx.EmissionDirection = Enum.NormalId.Bottom
	fx.Rate = 0
	fx.Parent = holder
	fx:Emit(36)
	task.delay(4, function()
		holder:Destroy()
	end)
	local d = (camPos() - at).Magnitude
	if d < 16 then
		addShake(0.35)
	end
end

local function rockfallFx(at: Vector3)
	local d = (camPos() - at).Magnitude
	addShake(math.clamp(1.4 - d / 22, 0, 1.4))
	if d < 30 then
		dustFall(24)
	end
	if d < 8 then
		ctx.HUD.flashRed(0.2)
	end
end

local function knocked(impulse: Vector3, duration: number, text: string)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not h or not r then
		return
	end
	h:ChangeState(Enum.HumanoidStateType.Physics)
	r.AssemblyLinearVelocity = impulse
	r.AssemblyAngularVelocity = Vector3.new(math.random(-5, 5), math.random(-3, 3), math.random(-5, 5))
	ctx.HUD.notify(text, Color3.fromRGB(255, 160, 120))
	ctx.HUD.flashRed(0.3)
	addShake(1.4)
	task.delay(duration, function()
		if h.Parent and h.Health > 0 then
			h:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end)
end

-- Init ------------------------------------------------------------------------------------------------

function Night.init(context)
	ctx = context
	Audio = context.Audio
	registerArea()
	Creature.init(Audio, Shared.MonsterName)
	Blindlings.init(Audio)
	Roosts.init(Audio)

	viewPart = anchor("N2CandleView", Vector3.new(0, -500, 0))
	viewLight = Instance.new("PointLight")
	viewLight.Color = WARM
	viewLight.Range = 16
	viewLight.Brightness = 1.2
	viewLight.Shadows = true
	viewLight.Enabled = false
	viewLight.Parent = viewPart
	viewGlow = Instance.new("PointLight")
	viewGlow.Name = "Glow"
	viewGlow.Color = WARM
	viewGlow.Range = 7
	viewGlow.Brightness = 0.7
	viewGlow.Shadows = false
	viewGlow.Enabled = false
	viewGlow.Parent = viewPart

	splashPart = anchor("N2Splash", Vector3.new(0, -500, 0))
	splashFx = Instance.new("ParticleEmitter")
	splashFx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	splashFx.Color = ColorSequence.new(Color3.fromRGB(150, 160, 160))
	splashFx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.16), NumberSequenceKeypoint.new(1, 0.04) })
	splashFx.Lifetime = NumberRange.new(0.35, 0.7)
	splashFx.Speed = NumberRange.new(4, 8)
	splashFx.SpreadAngle = Vector2.new(35, 35)
	splashFx.Acceleration = Vector3.new(0, -40, 0)
	splashFx.EmissionDirection = Enum.NormalId.Top
	splashFx.LightInfluence = 1
	splashFx.Rate = 0
	splashFx.Parent = splashPart

	dustPart = anchor("N2Dust", Vector3.new(0, -500, 0))
	dustPart.Size = Vector3.new(30, 1, 30)
	dustFx = Instance.new("ParticleEmitter")
	dustFx.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dustFx.Color = ColorSequence.new(Color3.fromRGB(120, 110, 100))
	dustFx.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) })
	dustFx.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) })
	dustFx.Lifetime = NumberRange.new(1.5, 3)
	dustFx.Speed = NumberRange.new(0, 1)
	dustFx.Acceleration = Vector3.new(0, -6, 0)
	dustFx.EmissionDirection = Enum.NormalId.Bottom
	dustFx.LightInfluence = 1
	dustFx.Rate = 0
	dustFx.Parent = dustPart

	task.spawn(startBeds)

	-- The map and its remote arrive with the initial replication.
	task.spawn(function()
		-- (all of it: the map may be built after you joined, client/NightReady)
		local root = NightReady.wait("Night2")
		local objectives = root:WaitForChild("Objectives", 30)
		if objectives then
			task.wait(1)
			indexPrompts(objectives)
		end
		roundFolder = root:WaitForChild("Round", 30)
		local look = root:WaitForChild("N2Look", 30) :: RemoteEvent?
		if not look then
			return
		end
		while true do
			task.wait(0.2)
			local cam = workspace.CurrentCamera
			if cam and gs:GetAttribute("Mode") == "Night2" and player:GetAttribute("Status") == "Alive" then
				look:FireServer(cam.CFrame.LookVector)
			end
		end
	end)

	Net.Event.OnClientEvent:Connect(function(kind: string, a, b, c)
		if kind == "N2Blast" and typeof(a) == "Vector3" then
			blastFx(a)
		elseif kind == "N2Quake" then
			addShake(typeof(a) == "number" and a or 0.6)
			Audio.play("N2Rocks", { Volume = 0.5, PlaybackSpeed = rand(0.6, 0.8) })
			dustFall(30)
		elseif kind == "N2Knock" and typeof(a) == "Vector3" then
			knocked(a, typeof(b) == "number" and b or 2, typeof(c) == "string" and c or "")
		elseif kind == "N2Crack" and typeof(a) == "Vector3" then
			crackFx(a)
		elseif kind == "N2Rockfall" and typeof(a) == "Vector3" then
			rockfallFx(a)
		elseif kind == "N2Choke" then
			ctx.HUD.flashRed(0.12)
			addShake(0.15)
		elseif kind == "N2Snuffed" and a == "cold" then
			-- Its breath, right against your ear.
			Audio.play("N2Breath", { Volume = 0.9, PlaybackSpeed = 0.38 })
		end
	end)

	-- Wading: slower in the water (Controls sets WalkSpeed in RenderStepped; this runs after).
	RunService.Stepped:Connect(function()
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if h and r and gs:GetAttribute("Mode") == "Night2" and inWater(r.Position) then
			h.WalkSpeed = math.min(h.WalkSpeed, Config.RunSpeed) * 0.55
		end
	end)

	-- Camera shake after the camera has updated.
	RunService:BindToRenderStep("N2Shake", Enum.RenderPriority.Camera.Value + 2, function(dt)
		if shake <= 0.01 then
			shake = 0
			return
		end
		local cam = workspace.CurrentCamera
		if cam then
			local t = os.clock()
			local k = shake * 0.035
			cam.CFrame *= CFrame.Angles(
				math.noise(t * 25, 1) * k,
				math.noise(t * 25, 2) * k,
				math.noise(t * 25, 3) * k * 0.5
			)
		end
		shake = math.max(0, shake - dt * 0.9)
	end)

	local lastWarn = 0
	local slow = 0
	RunService.RenderStepped:Connect(function(dt)
		local ok, err = pcall(function()
			local t = os.clock()
			local mine = here()
			updateCandles(t)
			if mine then
				updateWire()
			elseif wireLive then
				wireLive.Transparency = 1
			end
			slow += dt
			if slow < 0.25 then
				return
			end
			slow = 0
			-- Beds fade with being down here.
			for _, b in beds do
				if b.sound then
					b.sound.Volume += ((if mine then b.vol else 0) - b.sound.Volume) * 0.25
				end
			end
			for _, b in placed do
				if b.sound then
					b.sound.Volume = if mine then b.vol else 0
				end
			end
			waterLook(mine)
			updatePrompts()
			if mine then
				updateSharePrompts()
			end
			for c in candles do
				if not c.Parent then
					candles[c] = nil
				end
			end
			if mine then
				oneShots(t)
				updateWater(t)
			end
		end)
		if not ok and os.clock() - lastWarn > 5 then
			lastWarn = os.clock()
			warn("[Night2] client:", err)
		end
	end)

	Players.PlayerRemoving:Connect(function(p)
		splashAt[p] = nil
	end)
end

return Night
