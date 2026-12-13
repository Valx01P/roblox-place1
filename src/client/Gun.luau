-- The guns, client side (Config.Guns: the pistol and the rifle; server/Gun checks and resolves
-- every shot).
--   Your click (UI/Hotbar → Gun.fire): the shot's own feedback straight away, without waiting
--   on the server: the bang, a muzzle flash, the view and the arms kicking up (the rifle harder).
--   Empty, a dry click, and the offer of a box of rounds (UI/Confirm). Then "Use" goes up with
--   the camera's look and origin.
--   "GunFx" (one event to everyone, from server/Gun): a puff where it hit, for the shooter too.
--   Everyone else also sees the flash at the shooter's muzzle and a faint tracer, and hears the
--   shot from where it was fired.
--   The first time you take each one out, a hint.
--   The napalm launcher (Config.Guns .Flame, .Lob) sends the same "Use" each click (held: each
--   Cooldown), with a small kick and no bang; client/Flame draws its glob (yours at once from the
--   nozzle, everyone else's from server/Flame's "NapalmFx") and the burst where it comes down.
--   The minigun (.SpinUp, .Pellets): "Use" every tick it's held, from the first; its motor winds
--   up (MinigunSpin, rising) and only after SpinUp seconds does it fire, a burst a tick. The
--   server answers each with one "GunBurst" (shooter, id, from, hits: { to, what, normal,
--   victim }): a streak per round for everyone else (yours over the shoulder), one puff a tick.
--   Others hear its motor from "GunSpin" (while it winds up) and the bursts. Its rounds are its
--   own belt (gun.AmmoAttr), full every job: empty, a dry click and no box to buy. In hand it
--   slows you (gun.Slow), firing more (gun.FireSlow): Controls.weight.
--   The fire staff (.Bolt): "Use", the kick, and Gun.onBolt (client Career/Arms: the bolt you
--   see at once; everyone else's from the server's "CareerBolt").

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Controls = require(script.Parent.Controls)
local Flame = require(script.Parent.Flame)

local Gun = {}
-- The fire staff's click (gun, muzzle, origin, look): client Career/Arms draws your bolt.
Gun.onBolt = nil :: ((any, Vector3, Vector3, Vector3) -> ())?

local player = Players.LocalPlayer
local deps
local BRASS = Color3.fromRGB(230, 200, 140)
local FLASH = Color3.fromRGB(255, 214, 150)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- (built in)
local DUST = Color3.fromRGB(122, 116, 104)
local GORE = Color3.fromRGB(80, 18, 16)
local NEWS_RANGE = 120 -- "X shot Y" reaches the feed of those who could have seen it
local hinted: { [string]: boolean } = {}
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true

-- The view's kick: up fast, settled back by KICK_TIME, with a little roll to one side. How far
-- is the gun's own Kick (degrees).
local KICK_TIME = 0.26
local kickAt = -10
local kickSide = 1
local kickPitch = 0
local kickRoll = 0
local kickApplied = 0

-- The minigun's motor: whose is turning (yours too), since when, last told.
local SPIN_GAP = 0.3 -- (server/Gun's: a pause this long and it has to wind up again)
local SPIN_HOLD = 0.15 -- no click this long: you've let go, it winds down
local SPIN_HEARD = 0.4 -- someone else's: no word this long and it winds down
type Whir = { sound: Sound, id: string, since: number, last: number, spinUp: number, volume: number, hold: number }
local whirs: { [Player]: Whir } = {}
local mySpin = { id = "", since = 0, last = -10 }
local dryAt = -10
local dryHeard: { [Player]: number } = {}
local fed: { [string]: number } = {} -- (a burst's "X shot Y": once in a while, not every round)

local function rounds(gun): number
	local v = player:GetAttribute(gun.AmmoAttr or Config.AmmoAttr)
	return if typeof(v) == "number" then v else 0
end

-- The rifle-sized ones: a bigger flash.
local function bigGun(id: string): boolean
	return id == "Rifle" or id == "Minigun"
end

-- The shot's clip holds several: play its first only (a PlaybackRegion), and make sure it goes
-- even if Ended never comes (a positional one's holder with it).
local function shot(gun, at: Vector3?, props: { [string]: any }): Sound?
	props.Volume = (props.Volume or 1) * (gun.Volume or 1)
	props.PlaybackRegionsEnabled = true
	props.PlaybackRegion = NumberRange.new(0, gun.SoundEnd)
	local s = if at then deps.Audio.playAt(gun.Sound, at, props) else deps.Audio.play(gun.Sound, props)
	if s then
		task.delay(gun.SoundEnd + 3, function()
			local holder = s.Parent
			s:Destroy()
			if holder and holder:IsA("Attachment") and holder.Parent == workspace.Terrain then
				holder:Destroy()
			end
		end)
	end
	return s
end

-- A client-only effect holder: anchored and never in anyone's way.
local function fxPart(cf: CFrame, size: Vector3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = workspace
	return p
end

local function ramp(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

local function smoke(parent: BasePart, color: Color3, count: number, speed: NumberRange, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = SMOKE
	e.Color = ColorSequence.new(color)
	e.Transparency = ramp(0.4, 1)
	e.Size = ramp(size * 0.25, size)
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = speed
	e.SpreadAngle = Vector2.new(35, 35)
	e.EmissionDirection = Enum.NormalId.Front
	e.Drag = 4
	e.Acceleration = Vector3.new(0, 0.8, 0)
	e.LightInfluence = 0.85 -- (lit by the torches around it, not glowing in the dark)
	e.Rate = 0
	e.Parent = parent
	e:Emit(count)
end

-- Where the barrel of `p`'s gun `id` ends, as this client poses their arms.
local function muzzleOf(p: Player, id: string): Vector3?
	local c = p.Character
	local held = c and c:FindFirstChild("Held" .. id)
	local m = held and held:FindFirstChild("Muzzle", true)
	if m and m:IsA("BasePart") then
		return m.Position
	elseif m and m:IsA("Attachment") then
		return m.WorldPosition
	end
	return nil
end

Gun.muzzleOf = muzzleOf -- (client Career/Arms: where the fire staff's bolt leaves)

-- A hot flash and a breath of smoke at the muzzle, for a frame or two (the rifle's is bigger).
local function flash(at: Vector3, dir: Vector3, big: boolean)
	local size = if big then 0.55 else 0.38
	local p = fxPart(CFrame.lookAt(at, at + dir), Vector3.new(size, size, size))
	p.Shape = Enum.PartType.Ball
	p.Material = Enum.Material.Neon
	p.Color = FLASH
	p.Transparency = 0.15
	local light = Instance.new("PointLight")
	light.Color = FLASH
	light.Brightness = 6
	light.Range = 16
	light.Shadows = false
	light.Parent = p
	smoke(p, Color3.fromRGB(150, 146, 140), if big then 6 else 4, NumberRange.new(0.6, 1.6), if big then 1.4 else 1.1)
	task.delay(0.05, function()
		p.Transparency = 1
		light.Enabled = false
	end)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

-- What the bullet kicked up where it hit (a dark mist off anything that bleeds).
local function puff(at: Vector3, normal: Vector3?, color: Color3)
	local n = if typeof(normal) == "Vector3" and normal.Magnitude > 0.5 then normal.Unit else Vector3.yAxis
	local p = fxPart(CFrame.lookAt(at, at + n), Vector3.new(0.2, 0.2, 0.2))
	smoke(p, color, 10, NumberRange.new(3, 7), 1)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

-- A faint streak down the shot's path, gone in a blink.
local function tracer(from: Vector3, to: Vector3)
	local d = to - from
	if d.Magnitude < 1 then
		return
	end
	local p = fxPart(CFrame.lookAt(from + d / 2, to), Vector3.new(0.04, 0.04, d.Magnitude))
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 226, 170)
	p.Transparency = 0.55
	TweenService:Create(p, TweenInfo.new(0.09), { Transparency = 1 }):Play()
	task.delay(0.12, function()
		p:Destroy()
	end)
end

-- Your view and arms kicked up by a shot (gun.Kick degrees).
local function kick(gun)
	deps.Avatar.kick(player)
	kickAt = os.clock()
	kickSide = if math.random() < 0.5 then -1 else 1
	kickPitch = math.rad(gun.Kick or 0)
	kickRoll = math.rad((gun.Kick or 0) * 0.3)
end

-- Out of rounds: a dry click (not every tick of a held trigger), and the offer of a box; a belt
-- gun's is full again next job, so there's nothing to buy.
local function dry(gun)
	local t = os.clock()
	if t - dryAt < 0.35 then
		return
	end
	local fresh = t - dryAt > 3
	dryAt = t
	deps.Audio.play("GunDry", { Volume = 0.8 })
	if gun.AmmoAttr then
		if fresh then
			deps.HUD.notify("The belt's empty. A full one every job.", BRASS)
		end
	elseif CareerShared.inRound(player) then
		-- (a Career round sells only at the base computer: no offer here)
		if fresh then
			deps.HUD.notify("Out of rounds. The computer at base sells them.", BRASS)
		end
	elseif deps.Confirm then
		deps.Confirm.offer("Ammo", "use") -- "Out of rounds. Buy 12 for $30?"
	end
end

-- `p`'s minigun motor turning (yours: `since` your own wind-up; anyone else's from where they
-- stand, `at`). Kept going while told; tickWhirs winds it down after.
local function whir(p: Player, gun, at: BasePart?, since: number?)
	local t = os.clock()
	local w = whirs[p]
	if w and (w.id ~= gun.Id or not w.sound.Parent) then
		w.sound:Destroy()
		whirs[p] = nil
		w = nil
	end
	if not w then
		local mine = p == player
		local s = if mine
			then deps.Audio.loop("MinigunSpin", { Volume = 0, PlaybackSpeed = 0.6 })
			elseif at then deps.Audio.loopAt("MinigunSpin", at, {
				Volume = 0,
				PlaybackSpeed = 0.6,
				RollOffMinDistance = 12,
				RollOffMaxDistance = 160,
			})
			else nil
		if not s then
			return
		end
		w = {
			sound = s,
			id = gun.Id,
			since = since or t,
			last = t,
			spinUp = math.max(gun.SpinUp or 0.6, 0.1),
			volume = if mine then 0.3 else 0.55,
			hold = if mine then SPIN_HOLD else SPIN_HEARD,
		}
		whirs[p] = w
	end
	local ww = w :: Whir
	if since then
		ww.since = since
	end
	ww.last = t
end

-- Every frame: each motor's pitch up with its wind-up (0.6 to 1.6), and wound down once let go.
local function tickWhirs()
	local t = os.clock()
	for p, w in whirs do
		if t - w.last > w.hold or not w.sound.Parent then
			whirs[p] = nil
			local s = w.sound
			if s.Parent then
				TweenService:Create(s, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					PlaybackSpeed = 0.3,
					Volume = 0,
				}):Play()
			end
			task.delay(0.85, function()
				s:Destroy()
			end)
		else
			local k = math.clamp((t - w.since) / w.spinUp, 0, 1)
			w.sound.PlaybackSpeed = 0.6 + k
			w.sound.Volume = w.volume * (0.45 + 0.55 * k)
		end
	end
end

-- Controls.weight: a heavy gun in hand slows you (gun.Slow), more while it turns (gun.FireSlow).
local function weight(): number
	local id = player:GetAttribute("Equipped")
	local gun = if typeof(id) == "string" then Config.Guns[id] else nil
	if not gun or not gun.Slow then
		return 1
	end
	local w = whirs[player]
	if w and w.id == id then
		return gun.FireSlow or gun.Slow
	end
	return gun.Slow
end

-- Your click with gun `id` out (UI/Hotbar has already held it to the gun's cooldown and checked
-- you can act).
function Gun.fire(id: string)
	local gun = Config.Guns[id]
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	if not gun or not h or h.SeatPart or not cam or not Config.has(player, id) then
		return -- (the server won't take a shot from a seat either)
	end
	local look = cam.CFrame.LookVector
	local origin = cam.CFrame.Position
	local head = c:FindFirstChild("Head") :: BasePart?
	if head and deps.Avatar.isShoulderView() then
		-- Over the shoulder the camera's line runs beside you, not through your head (where the
		-- server casts from): aim from the head at whatever's under the crosshair instead.
		local start = origin + look * math.max(0, (head.Position - origin):Dot(look))
		aimParams.FilterDescendantsInstances = { c }
		local hit = workspace:Raycast(start, look * gun.Range, aimParams)
		local target = if hit then hit.Position else start + look * gun.Range
		local toTarget = target - head.Position
		if toTarget.Magnitude > 2 then
			look = toTarget.Unit
			origin = head.Position
		end
	end
	Net.Request:FireServer("Use", look, origin)
	if gun.Flame then
		if gun.Lob then
			-- (The glob you see at once, from the nozzle along the arc the server flies: client/Flame.)
			Flame.lob(gun, muzzleOf(player, id), origin, look)
			kick(gun)
		else
			Flame.fired(look) -- (the old stream, retired: no bang, no kick, while it's held)
		end
		return
	end
	if gun.Bolt then
		-- (The bolt you see at once, from the coal to the crosshair: client Career/Arms.)
		local fly = Gun.onBolt
		if fly then
			local ok, err = pcall(fly, gun, muzzleOf(player, id) or (origin + look * 2), origin, look)
			if not ok then
				warn("[Gun] the " .. id .. "'s bolt:", err)
			end
		end
		kick(gun)
		return
	end
	if gun.SpinUp then
		local t = os.clock()
		if mySpin.id ~= id or t - mySpin.last > SPIN_GAP then
			mySpin.id = id
			mySpin.since = t
		end
		mySpin.last = t
		whir(player, gun, nil, mySpin.since)
		if t - mySpin.since < gun.SpinUp then
			return -- (still winding up: the server holds its rounds too)
		end
	end
	if not gun.Unlimited and rounds(gun) <= 0 then
		dry(gun)
		return
	end
	shot(gun, nil, { Volume = 0.55, PlaybackSpeed = (0.97 + math.random() * 0.06) * (gun.Pitch or 1) })
	flash(muzzleOf(player, id) or (cam.CFrame.Position + look * 1.5), look, bigGun(id))
	kick(gun)
end

-- (shooter, gun id, from, to?, what, normal?, victimName?) from server/Gun. `what`: "Dry",
-- "Miss", "World", "Minion", "Friend", "Body", "Monster", "Bystander".
local function onFx(shooter: any, id: any, from: any, to: any, what: any, normal: any, victim: any)
	local gun = Config.Guns[id]
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or not gun or typeof(from) ~= "Vector3" then
		return
	end
	local mine = shooter == player
	if what == "Dry" then
		local t = os.clock()
		if not mine and t - (dryHeard[shooter] or -10) >= 0.35 then
			dryHeard[shooter] = t
			deps.Audio.playAt("GunDry", muzzleOf(shooter, id) or from, { Volume = 0.5, RollOffMaxDistance = 40 })
		end
		return
	end
	if not mine then
		-- (Your own shot already flashed and banged on the click.)
		local muzzle = muzzleOf(shooter, id)
		local start = if muzzle and (muzzle - from).Magnitude < 6 then muzzle else from
		local dir = if typeof(to) == "Vector3" and (to - start).Magnitude > 0.1
			then (to - start).Unit
			else Vector3.zAxis
		flash(start, dir, bigGun(id))
		if typeof(to) == "Vector3" then
			tracer(start, to)
		end
		deps.Avatar.kick(shooter)
		-- (Carries about as far as the noise the monster hears, and then some.)
		shot(gun, start, { Volume = 0.8, RollOffMinDistance = 30, RollOffMaxDistance = gun.Noise * 3.5 })
	end
	if mine and typeof(to) == "Vector3" and deps.Avatar.isShoulderView() then
		-- (Over the shoulder you can see the line it took: a faint streak from your muzzle.)
		local muzzle = muzzleOf(shooter, id)
		tracer(if muzzle and (muzzle - from).Magnitude < 6 then muzzle else from, to)
	end
	if typeof(to) == "Vector3" and what ~= "Miss" then
		puff(to, normal, if what == "Minion" then GORE else DUST)
	end
	if what == "Friend" and typeof(victim) == "string" then
		local cam = workspace.CurrentCamera
		if mine or (cam and (from - cam.CFrame.Position).Magnitude < NEWS_RANGE) then
			deps.HUD.feed(shooter.DisplayName .. " shot " .. victim .. "!")
		end
	end
end

-- A burst gun's tick from server/Gun ("GunBurst": shooter, gun id, from, { { to, what, normal?,
-- victim? } }): for everyone else the flash, the shot, a streak per round and the motor; for you
-- the streaks over the shoulder only. One puff a tick, where the first round struck something.
local function onBurst(shooter: any, id: any, from: any, hits: any)
	local gun = Config.Guns[id]
	if
		typeof(shooter) ~= "Instance"
		or not shooter:IsA("Player")
		or not gun
		or typeof(from) ~= "Vector3"
		or typeof(hits) ~= "table"
	then
		return
	end
	local mine = shooter == player
	local muzzle = muzzleOf(shooter, id)
	local start = if muzzle and (muzzle - from).Magnitude < 6 then muzzle else from
	if not mine then
		local first = hits[1]
		local to = if typeof(first) == "table" then first.to else nil
		local dir = if typeof(to) == "Vector3" and (to - start).Magnitude > 0.1
			then (to - start).Unit
			else Vector3.zAxis
		flash(start, dir, bigGun(id))
		deps.Avatar.kick(shooter)
		shot(gun, start, {
			Volume = 0.8,
			PlaybackSpeed = (0.97 + math.random() * 0.06) * (gun.Pitch or 1),
			RollOffMinDistance = 30,
			RollOffMaxDistance = gun.Noise * 3.5,
		})
		if gun.SpinUp then
			local c = shooter.Character
			local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			whir(shooter, gun, root, nil)
		end
	end
	local streaks = not mine or deps.Avatar.isShoulderView()
	local puffed = false
	local t = os.clock()
	for _, h in hits do
		if typeof(h) ~= "table" or typeof(h.to) ~= "Vector3" then
			continue
		end
		if streaks then
			tracer(start, h.to)
		end
		if not puffed and h.what ~= "Miss" then
			puffed = true
			puff(h.to, h.normal, if h.what == "Minion" then GORE else DUST)
		end
		if h.what == "Friend" and typeof(h.victim) == "string" and t - (fed[h.victim] or -10) > 3 then
			local cam = workspace.CurrentCamera
			if mine or (cam and (from - cam.CFrame.Position).Magnitude < NEWS_RANGE) then
				fed[h.victim] = t
				deps.HUD.feed(shooter.DisplayName .. " shot " .. h.victim .. "!")
			end
		end
	end
end

-- Someone else's minigun winding up ("GunSpin": shooter, gun id), a few times a second.
local function onSpin(shooter: any, id: any)
	local gun = Config.Guns[id]
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or shooter == player or not gun then
		return
	end
	local c = shooter.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	whir(shooter, gun, root, nil)
end

-- The view kick, after the camera's own update. Its pitch carries into the next frame (the
-- camera builds on its last look), so only the change since last frame is added: once it
-- settles you're aimed exactly where you were. Roll is rebuilt every frame, so it goes on whole.
local function kickView()
	local cam = workspace.CurrentCamera
	if not cam or cam.CameraType ~= Enum.CameraType.Custom or deps.Scares.isCameraLocked() then
		kickApplied = 0 -- (someone else has the camera: nothing of ours to take back)
		return
	end
	local e = os.clock() - kickAt
	local want = 0
	if e >= 0 and e < KICK_TIME then
		want = if e < 0.03 then e / 0.03 else (1 - (e - 0.03) / (KICK_TIME - 0.03)) ^ 2
	end
	if want == 0 and kickApplied == 0 then
		return
	end
	local pitch = CFrame.Angles(kickPitch * (want - kickApplied), 0, 0)
	cam.CFrame *= pitch * CFrame.Angles(0, 0, kickRoll * kickSide * want)
	kickApplied = want
end

local function onEquipped()
	local id = player:GetAttribute("Equipped")
	if typeof(id) ~= "string" or not Config.Guns[id] or hinted[id] then
		return
	end
	hinted[id] = true
	local info = Config.Items[id]
	deps.HUD.notify(info.Icon .. " " .. info.Hint, BRASS)
end

-- deps: { Audio, Avatar, HUD, Scares, Confirm }
function Gun.init(dependencies)
	deps = dependencies
	Flame.init(dependencies)
	Net.Event.OnClientEvent:Connect(function(kind: string, ...)
		if kind == "GunFx" then
			onFx(...)
		elseif kind == "GunBurst" then
			onBurst(...)
		elseif kind == "GunSpin" then
			onSpin(...)
		end
	end)
	Controls.weight = weight
	RunService.Heartbeat:Connect(tickWhirs)
	Players.PlayerRemoving:Connect(function(p)
		dryHeard[p] = nil
		local w = whirs[p]
		if w then
			whirs[p] = nil
			w.sound:Destroy()
		end
	end)
	player:GetAttributeChangedSignal("Equipped"):Connect(onEquipped)
	RunService:BindToRenderStep("GigglesGunKick", Enum.RenderPriority.Camera.Value + 2, kickView)
end

return Gun
