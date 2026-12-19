-- The guns, client side (Config.Guns: the pistol and the rifle; server/Gun checks and resolves
-- every shot).
--   Your click (UI/Hotbar → Gun.fire): the shot's own feedback straight away, without waiting
--   on the server: the bang, a muzzle flash, the view and the arms kicking up (the rifle harder).
--   Empty, a dry click, and the offer of a box of rounds (UI/Confirm). Then "Use" goes up with
--   the camera's look and origin.
--   "GunFx" (one event to everyone, from server/Gun): a puff where it hit, for the shooter too.
--   Everyone else also sees the flash at the shooter's muzzle and a faint tracer, and hears the
--   shot from where it was fired.
--   A round that struck the world (a wall, a floor, a door, a prop, a car: "World", with the
--   part it struck) leaves a bullet hole there, on every client: see "Bullet holes" below.
--   A gun with a magazine (Config.Guns .Mag: the pistol) fires that many, then it's changed: R
--   (UI/Hotbar → Gun.reload) or the click on an empty one, .Reload seconds with nothing fired.
--   How often Gun.fire is called is UI/Hotbar's business: each tap (down to the gun's Cooldown),
--   and by itself while the button is held (Config.holdGap).
--   The first time you take each one out, a hint.
--   The napalm launcher (Config.Guns .Flame, .Lob) sends the same "Use" each click (held: each
--   Cooldown), with a small kick and no bang; client/Flame draws its glob (yours at once from the
--   nozzle, everyone else's from server/Flame's "NapalmFx") and the burst where it comes down.
--   The flamethrower (.Flame, no .Lob; its own item again, 2026-12-13): "Use" every Cooldown while
--   it's held, no bang and no kick; client/Flame draws its stream (Flame.fired, others' "FlameFx").
--   The minigun (.SpinUp, .Pellets): "Use" every tick it's held, from the first; its motor winds
--   up (MinigunSpin, rising) and only after SpinUp seconds does it fire, a burst a tick. The
--   server answers each with one "GunBurst" (shooter, id, from, hits: { to, what, normal,
--   victim }): a streak per round for everyone else (yours over the shoulder), one puff a tick.
--   Others hear its motor from "GunSpin" (while it winds up) and the bursts. Its rounds are its
--   own belt (gun.AmmoAttr), full every job: empty, a dry click and no box to buy. In hand it
--   slows you (gun.Slow), firing more (gun.FireSlow): Controls.weight.
--   The fire staff (.Bolt): "Use", the kick, and Gun.onBolt (client Career/Arms: the bolt you
--   see at once; everyone else's from the server's "CareerBolt").
--   The AK-47's recoil shoves you (AK_KICK; 2026-12-14, the owner: "if the ak47 had recoil so if
--   you shot it, you get pushed back a bit, so in theory you could shoot at the ground kind of to
--   move up in the air"). Every round you fire pushes your body the opposite way to the shot,
--   AK_KICK studs/s (a change of speed: your weight doesn't come into it), here on your own
--   client, which simulates your body. About eight and a half rounds a second (Config.Guns.Rifle's
--   Cooldown 0.11, at 60 frames a second) is 255 studs/s² of push against the world's 196 of
--   gravity: aimed more than about 50° below level the up share beats your weight and holding the
--   trigger climbs (measured: 28 studs up in a second aimed as far down as the camera goes, 80°;
--   15 at 60°; a hop at 45°). The push never takes you past
--   AK_KICK_TOP studs/s the way it pushes. With your feet on the ground only AK_KICK_GROUND of its
--   level share gets through (a level burst slides you back a little; in the air it's all of it)
--   and none of a push down into the ground. On foot only: not in a seat (no shot from one),
--   not on the scooter, not knocked flat, down or in something's grip. Nothing softens the
--   landing: server Career/Body takes a fall's health as from any drop.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's shot is drawn from the clone)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: Quick hands' reload)
local Controls = require(script.Parent.Controls)
local Flame = require(script.Parent.Flame)
local Trails = require(script.Parent.Trails) -- (GUN_TRAILS: the line a shot leaves in the air)

local Gun = {}

-- The AK-47's recoil shoves the shooter (the header): studs/s of push a round, against the aim.
-- 0: no shove at all, as it was till 2026-12-14.
local AK_KICK = 30
local AK_KICK_TOP = 40 -- studs/s: no round pushes you past this along its push
local AK_KICK_GROUND = 0.6 -- of its level share, with your feet on the ground

-- The fire staff's click (gun, muzzle, origin, look): client Career/Arms draws your bolt.
Gun.onBolt = nil :: ((any, Vector3, Vector3, Vector3) -> ())?
-- A night's own gun (Config.Guns .Arsenal: Career's ARSENAL), set by client Career/Arsenal: (gun,
-- muzzle, origin, look, dry) on your click, once "Use" has gone and the wind-up and the magazine are
-- counted. `dry`: its cell's empty. What you see and hear of it at once is all the hook's.
Gun.onArsenal = nil :: ((any, Vector3, Vector3, Vector3, boolean) -> ())?
-- ...and a row's own hook in its place, by its Arsenal word (client Career/Orbit's "Orbit": the
-- same arguments), whichever of the two modules starts first and with or without the other.
Gun.onArsenalFor = {} :: { [string]: (any, Vector3, Vector3, Vector3, boolean) -> () }

-- 2026-12-17, the owner: "something else that's also been annoying me, is when im flying super
-- fast, sometimes my shots come from a position i just left, which looks buggy".
-- Why (measured flying a broom at its 210 studs/s, `career brawlguns gap`): what flies is drawn
-- off the server's word of it, and the server's word of where it left is where the SERVER has
-- your head, which is where you were a moment ago: 30 to 40 studs behind you at that speed, and
-- 50 to 60 behind by the time its word is back and drawn. A round's streak took that start
-- whenever it was more than 6 studs from your gun; a brawl shell, orb and nova always did. (And
-- a start read off your gun as the word came in was a frame's flight, 5 studs, behind the gun
-- that frame went on to draw: the brawl's scatter gun and napalm minigun.)
-- With this on, YOUR OWN shots are drawn from your own gun as you hold it in the frame they're
-- first drawn: never from the server's start. The server's word of your own shot waits for this
-- frame's render step (Gun.late: after the camera and your arms are placed), and then
--   • a round's streak (here, and the brawl's scatter gun and napalm minigun) starts at your muzzle;
--   • a brawl shell or orb starts at your muzzle and slides onto the path the server is flying it
--     along over its first moments, so it still bursts where the server says;
--   • a nova leaves from the middle of you as you are.
-- Nothing about who is hit changes: the server casts and decides exactly as it did, from where
-- it has you, and what everybody else sees of your shots is what they saw.
-- `false`: your own shots drawn as they were (the server's start for a shell, an orb and a nova;
-- for a streak whenever your muzzle is more than 6 studs from it), in the frame the word comes.
local OWN_SHOT_ORIGIN = true
Gun.OwnShotOrigin = OWN_SHOT_ORIGIN

local player = Players.LocalPlayer
local deps
local STUDIO = RunService:IsStudio()
local BRASS = Color3.fromRGB(230, 200, 140)
local FLASH = Color3.fromRGB(255, 214, 150)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- (built in)
local DUST = Color3.fromRGB(122, 116, 104)
local GORE = Color3.fromRGB(80, 18, 16)
local NEWS_RANGE = 120 -- "X shot Y" reaches the feed of those who could have seen it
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

-- The magazine (a gun with .Mag: Config.magRounds; server/Gun keeps it) ----------------------------
-- R (UI/Hotbar → Gun.reload), or the click on an empty one, changes it: .Reload seconds with
-- nothing fired, a click as it comes out and another as the slide goes home. What's in it is
-- counted down here shot by shot (`spent`) so a held trigger stops on the last round and not a
-- shot or two after, when the server's count arrives.
local reloading = { id = nil :: string?, till = 0 }
local spent = { id = "", left = 0, at = -10 }

-- Rounds in `gun`'s magazine; nil for one without, or that never runs out in your hands.
local function magNow(gun): number?
	local m = Config.magRounds(player, gun)
	if m and spent.id == gun.Id and os.clock() - spent.at < 0.5 then
		return math.min(m, spent.left)
	end
	return m
end

local function reloadSound(gun, at: Vector3?, still: (() -> boolean)?, who: Player?)
	local function click(pitch: number, volume: number)
		if at then
			deps.Audio.playAt("GunDry", at, { Volume = volume * 0.6, PlaybackSpeed = pitch, RollOffMaxDistance = 40 })
		else
			deps.Audio.play("GunDry", { Volume = volume, PlaybackSpeed = pitch })
		end
	end
	click(0.82, 0.7)
	-- (Shared.CareerPerks' Reload, "Quick hands": the change is that much shorter, as the server's.)
	local seconds = Perks.reload(who or player, gun.Reload or 1.4)
	task.delay(math.max(math.min(0.2, seconds * 0.6), seconds - 0.3), function()
		if not still or still() then
			click(1.22, 0.8)
		end
	end)
end

-- Is gun `id`'s magazine being changed right now?
function Gun.isReloading(id: string): boolean
	return reloading.id == id and os.clock() < reloading.till
end

local function beginReload(id: string, gun)
	local till = os.clock() + Perks.reload(player, gun.Reload or 1.4)
	reloading.id, reloading.till = id, till
	reloadSound(gun, nil, function()
		return reloading.id == id and reloading.till == till
	end)
end

-- R with gun `id` out, or the click on an empty magazine. True if a change began (not: no
-- magazine, one being changed already, a full one, nothing in the pocket to fill it from).
function Gun.reload(id: string): boolean
	local gun = Config.Guns[id]
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if
		not gun
		or not Config.reloadable(player, gun) -- (a magazine; not one only Shared.Economy gave an endless gun)
		or not h
		or h.Health <= 0
		or not Config.has(player, id)
		or Gun.isReloading(id)
		or player:GetAttribute("Brawl") == true -- (Career's town brawl: no gun reloads there)
	then
		return false
	end
	local mag = magNow(gun)
	if mag and mag >= math.min(Config.magSize(player, gun), rounds(gun)) then
		return false
	end
	beginReload(id, gun)
	Net.Request:FireServer("Reload")
	return true
end

-- The rifle-sized ones: a bigger flash.
local function bigGun(id: string): boolean
	return id == "Rifle" or id == "Minigun" or id == "Shotgun"
end

-- The shot's clip holds several: play its first only (a PlaybackRegion), and make sure it goes
-- even if Ended never comes (a positional one's holder with it).
local function shot(gun, at: Vector3?, props: { [string]: any }): Sound?
	props.Volume = (props.Volume or 1) * (gun.Volume or 1) * Clones.loud(gun)
	if props.Volume <= 0 then
		return nil -- (a clone ring's clone, a gun that fires many times a second: the wearer's is the one heard)
	end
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
	local c = Clones.held(p) or p.Character -- (a clone ring's clone is firing: its body's)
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

-- OWN_SHOT_ORIGIN: `fn` run in this frame's render step, once the camera and your arms are where
-- this frame draws them (after client/Avatar's and the brawl rides' steps), so a muzzle read in it
-- is the one you see. The server's events come in before a frame's render steps: nothing waits a
-- frame. (Nothing rendering, a window put away: run at once once many are waiting.)
local lateQueue: { () -> () } = {}
local function runLate()
	if #lateQueue == 0 then
		return
	end
	local q = lateQueue
	lateQueue = {}
	for _, fn in q do
		local ok, err = pcall(fn)
		if not ok then
			warn("[Gun] a shot's drawing failed:", err)
		end
	end
end

function Gun.late(fn: () -> ())
	-- (The clone ring: drawn then as whoever's shot it is now, a clone's or your own.)
	table.insert(lateQueue, Clones.later(fn))
	if #lateQueue > 200 then
		runLate()
	end
end

-- (Is anything waiting for it? What comes after must wait its turn behind it.)
function Gun.lateWaiting(): boolean
	return #lateQueue > 0
end

-- Studio's check on where your own shots are drawn from (the server's debug `career brawlguns
-- gap`): how far each one's drawn start was from your gun's muzzle (`middle`: from the middle of
-- you) as this frame draws it. Gun.drawnFrom notes one; it's measured at the end of the frame's
-- render steps. Nothing outside Studio.
local gapOf: { [string]: { n: number, last: number, most: number, sum: number } } = {}
local gapWaiting: { { id: string, from: Vector3, middle: boolean } } = {}

function Gun.drawnFrom(id: string, from: Vector3, middle: boolean?)
	if STUDIO then
		table.insert(gapWaiting, { id = id, from = from, middle = middle == true })
	end
end

local function gapStep()
	if #gapWaiting == 0 then
		return
	end
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	for _, w in gapWaiting do
		local at: Vector3? = nil
		if w.middle then
			at = if root and root:IsA("BasePart") then root.Position else nil
		else
			at = muzzleOf(player, w.id)
		end
		if at then
			local gap = (w.from - at).Magnitude
			local g = gapOf[w.id]
			if not g then
				g = { n = 0, last = 0, most = 0, sum = 0 }
				gapOf[w.id] = g
			end
			g.n += 1
			g.last = gap
			g.most = math.max(g.most, gap)
			g.sum += gap
		end
	end
	table.clear(gapWaiting)
end

-- What's been measured, a line a gun; `reset`: and from now.
function Gun.gaps(reset: boolean?): { string }
	local lines = {}
	for id, g in gapOf do
		table.insert(
			lines,
			string.format(
				"%s: %d drawn · from the muzzle %.1f studs on average, %.1f at the most, %.1f the last",
				id,
				g.n,
				g.sum / math.max(g.n, 1),
				g.most,
				g.last
			)
		)
	end
	table.sort(lines)
	if reset then
		table.clear(gapOf)
	end
	return lines
end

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

local BURST_LINE = 0.45 -- seconds a burst gun's line hangs (client/Trails' GUN_TRAILS)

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

-- The line gun `id`'s round took from `from` to `to`. client/Trails' GUN_TRAILS: a line of the
-- gun's colour that hangs for a moment (`life` seconds: a fast gun's, shorter); with that off, the
-- old faint streak.
local function line(id: string, from: Vector3, to: Vector3, life: number?)
	if Trails.On then
		Trails.shot(from, to, (Trails.Colors :: any)[id] or Trails.Colors.Other, life)
	else
		tracer(from, to)
	end
end

-- Bullet holes -------------------------------------------------------------------------------------
-- Where a round struck the world (server/Gun sends the part with a "World" hit: a wall, a floor,
-- a door, a prop, a car; never a body or a creature, and not the terrain), a small dark mark flat
-- on the surface: Career/Handling's hole picture on a thin unseen plate, tinted dark (pale on a
-- dark surface). This client's own and only for show: HOLE_CAP at once (the oldest makes way),
-- each fading out after HOLE_LIFE. The plate's welded to what it's on, so it rides a door that
-- swings or a car that drives off, and it's put away the moment that's gone. Plates are made once
-- and used again. (workspace.BulletHoles; its attribute Showing counts the ones on show.)
local HOLE_IMAGE = "rbxassetid://109253863923026" -- (Career/Handling's: white on transparent)
local HOLE_CAP = 60
local HOLE_LIFE = 40 -- seconds whole
local HOLE_FADE = 5 -- then this long going
local HOLE_SIZE = 0.5 -- studs across, give or take a fifth
local HOLE_SEEN = 250 -- studs from the camera: further off, none is made
local HOLE_THIN = 0.4 -- nothing narrower than this the second way takes one (a pipe, a rail)
local HOLE_DARK = Color3.fromRGB(24, 21, 19)
local HOLE_PALE = Color3.fromRGB(178, 172, 160)
type Hole = { part: Part, decal: Decal, weld: Weld, on: BasePart?, born: number }
local holes: { Hole } = {} -- the ones on show, oldest first
local spareHoles: { Hole } = {}
local holeFolder: Folder? = nil

local function newHole(): Hole
	local folder = holeFolder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "BulletHoles"
		folder.Parent = workspace
		holeFolder = folder
	end
	local p = Instance.new("Part")
	p.Name = "BulletHole"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	p.Transparency = 1
	p.Size = Vector3.new(HOLE_SIZE, HOLE_SIZE, 0.05)
	local d = Instance.new("Decal")
	d.Texture = HOLE_IMAGE
	d.Face = Enum.NormalId.Front
	d.Transparency = 1
	d.Parent = p
	local w = Instance.new("Weld")
	w.Name = "HoleMount"
	w.Part1 = p
	w.Parent = p
	p.Parent = folder
	return { part = p, decal = d, weld = w, on = nil, born = 0 }
end

-- Out of sight, held still and ready to use again (one something broke is dropped for good).
local function freeHole(h: Hole)
	h.on = nil
	if not h.part.Parent or h.weld.Parent ~= h.part then
		h.part:Destroy()
		return
	end
	h.part.Anchored = true
	h.weld.Part0 = nil
	h.decal.Transparency = 1
	table.insert(spareHoles, h)
end

local function countHoles()
	if holeFolder then
		holeFolder:SetAttribute("Showing", #holes)
	end
end

-- A hole in `on` at `at`, flat on the face the round came in by (`scale` times a round's: what
-- a cheeseburger leaves, client Career/BrawlBurger).
local function hole(on: any, at: Vector3, normal: any, scale: number?)
	if
		typeof(on) ~= "Instance"
		or not on:IsA("BasePart")
		or on:IsA("Terrain")
		or not on:IsDescendantOf(workspace)
		or typeof(normal) ~= "Vector3"
		or normal.Magnitude < 0.5
	then
		return
	end
	local n = normal.Unit
	local cam = workspace.CurrentCamera
	if cam and (at - cam.CFrame.Position).Magnitude > HOLE_SEEN then
		return
	end
	if on.Transparency >= 0.9 then
		-- (Unseen: to a round, only a car's hull is. Its sides sit near enough on the bodywork; its
		-- top doesn't, and a mark there would hang in the air over the bonnet.)
		local car = on:FindFirstAncestorOfClass("Model")
		while car and not CollectionService:HasTag(car, "FreeCar") do
			car = car:FindFirstAncestorOfClass("Model")
		end
		if not car or math.abs(n.Y) > 0.5 then
			return
		end
	end
	local s = on.Size
	if s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z) < HOLE_THIN then
		return
	end
	local h = table.remove(spareHoles)
	if not h and #holes >= HOLE_CAP then
		local oldest = table.remove(holes, 1) :: Hole
		freeHole(oldest)
		h = table.remove(spareHoles)
	end
	local use: Hole = if h and h.part.Parent then h else newHole()
	local size = HOLE_SIZE * (scale or 1) * (0.8 + math.random() * 0.4)
	local up = if math.abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt(at + n * 0.03, at + n * 1.03, up) * CFrame.Angles(0, 0, math.random() * math.pi * 2)
	local c = on.Color
	local dark = c.R * 0.299 + c.G * 0.587 + c.B * 0.114 < 0.2
	use.part.Size = Vector3.new(size, size, 0.05)
	use.part.CFrame = cf
	use.weld.C0 = on.CFrame:ToObjectSpace(cf)
	use.weld.Part0 = on
	use.part.Anchored = false
	use.decal.Color3 = if dark then HOLE_PALE else HOLE_DARK
	use.decal.Transparency = 0.05
	use.on = on
	use.born = os.clock()
	table.insert(holes, use)
	countHoles()
end

Gun.hole = hole -- (client Career/BrawlBurger: where a burger lands, the mark a round leaves)

-- Every frame: a hole whose time's up fades and is put away; one whose surface has gone, at once.
local function tickHoles()
	if #holes == 0 then
		return
	end
	local t = os.clock()
	local before = #holes
	for i = before, 1, -1 do
		local h = holes[i]
		local on = h.on
		local age = t - h.born
		if
			age >= HOLE_LIFE + HOLE_FADE
			or not on
			or h.weld.Part0 ~= on
			or h.weld.Parent ~= h.part
			or not on:IsDescendantOf(workspace)
		then
			table.remove(holes, i)
			freeHole(h)
		elseif age > HOLE_LIFE then
			h.decal.Transparency = 0.05 + 0.95 * (age - HOLE_LIFE) / HOLE_FADE
		end
	end
	if #holes ~= before then
		countHoles()
	end
end

-- Your view and arms kicked up by a shot (gun.Kick degrees).
local function kick(gun)
	deps.Avatar.kick(player)
	kickAt = os.clock()
	kickSide = if math.random() < 0.5 then -1 else 1
	kickPitch = math.rad(gun.Kick or 0)
	kickRoll = math.rad((gun.Kick or 0) * 0.3)
end

Gun.kick = kick -- (client Career/Arsenal: its guns kick when the shot leaves, not on the click)

-- A round of the AK-47 leaving along `look`: you're shoved the other way (AK_KICK, the header).
local function shove(id: string, c: Model, h: Humanoid, look: Vector3)
	if AK_KICK <= 0 or id ~= "Rifle" then
		return
	end
	local root = c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if
		not root
		or root.Anchored
		or h.Health <= 0
		or h.SeatPart
		or h.Sit
		or h.PlatformStand
		or player:GetAttribute("Ragdoll")
		or player:GetAttribute("CareerDowned")
		or player:GetAttribute("CareerScooter") == true -- (on the scooter: client Career/Scooter has the body)
		or player:GetAttribute("Grabbed")
	then
		return
	end
	local push = -look * AK_KICK
	if h.FloorMaterial ~= Enum.Material.Air then
		-- (Feet planted: most of a level push is held, and there's nothing to be pushed down into.)
		push = Vector3.new(push.X * AK_KICK_GROUND, math.max(push.Y, 0), push.Z * AK_KICK_GROUND)
	end
	local size = push.Magnitude
	if size < 0.01 then
		return
	end
	local dir = push / size
	local v = root.AssemblyLinearVelocity
	local add = math.clamp(AK_KICK_TOP - v:Dot(dir), 0, size)
	if add > 0 then
		root.AssemblyLinearVelocity = v + dir * add
	end
end

-- The shotgun's action worked after a shot (Config.Guns .Pump seconds after it; Career's
-- SHOTGUN_FOR_SALE): the pump and its bars (server/Gun's "Pump..." parts of the held gun) slide
-- back and home, with a click and a clack: yours in your ears, anyone else's from their gun.
-- Only for show, and only here: the welds are moved on this client and put back where they were.
local PUMP_TRAVEL = 0.2 -- studs
local PUMP_TIME = 0.11 -- seconds each way
local pumpHome: { [Weld]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local function pump(p: Player, gun, at: Vector3?)
	local wait = gun.Pump
	if typeof(wait) ~= "number" then
		return
	end
	local function click(pitch: number, volume: number)
		if at then
			deps.Audio.playAt("GunDry", at, { Volume = volume * 0.6, PlaybackSpeed = pitch, RollOffMaxDistance = 50 })
		else
			deps.Audio.play("GunDry", { Volume = volume, PlaybackSpeed = pitch })
		end
	end
	task.delay(wait, function()
		local c = p.Character
		local held = c and c:FindFirstChild("Held" .. gun.Id)
		local welds: { Weld } = {}
		for _, d in if held then held:GetChildren() else {} do
			local w = if d:IsA("BasePart") and string.sub(d.Name, 1, 4) == "Pump"
				then d:FindFirstChild("HeldGrip")
				else nil
			if w and w:IsA("Weld") then
				pumpHome[w] = pumpHome[w] or w.C0
				table.insert(welds, w)
			end
		end
		local info = TweenInfo.new(PUMP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		click(1.5, 0.5)
		for _, w in welds do
			TweenService:Create(w, info, { C0 = pumpHome[w] * CFrame.new(0, 0, PUMP_TRAVEL) }):Play()
		end
		task.wait(PUMP_TIME + 0.03)
		click(1.25, 0.6)
		for _, w in welds do
			if w.Parent then
				TweenService:Create(w, info, { C0 = pumpHome[w] }):Play()
			end
		end
	end)
end

-- Out of rounds: a dry click (not every tick of a held trigger), and the offer of a box; a belt
-- gun's is full again next job, so there's nothing to buy. `quiet`: no offer (anything but a
-- fresh click: E is the buy confirm's "yes", and a held trigger shouldn't open a panel).
local function dry(gun, quiet: boolean?)
	local t = os.clock()
	if t - dryAt < 0.35 then
		return
	end
	local fresh = t - dryAt > 3
	dryAt = t
	deps.Audio.play("GunDry", { Volume = 0.8 })
	-- (Shared.Economy's AMMO: rounds are bought at the truck's computer, and the hotbar's count says
	-- the rest: no line on the screen. Off a job, where there's no store, the pistol's box is still
	-- offered. The lines below are the old ones: a belt was full again every job.)
	if Config.Economy.AMMO then
		if not gun.AmmoAttr and not CareerShared.inRound(player) and deps.Confirm and not quiet then
			deps.Confirm.offer("Ammo", "use")
		end
		return
	end
	if gun.AmmoAttr then
		if fresh then
			deps.HUD.notify("The belt's empty. A full one every job.", BRASS)
		end
	elseif CareerShared.inRound(player) then
		-- (a Career round sells only at the base computer: no offer here)
		if fresh then
			deps.HUD.notify("Out of rounds. The computer at base sells them.", BRASS)
		end
	elseif deps.Confirm and not quiet then
		deps.Confirm.offer("Ammo", "use") -- "Out of rounds. Buy 12 for $30?"
	elseif fresh then
		deps.HUD.notify("Out of rounds. Click to buy a box.", BRASS)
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

-- Your click with gun `id` out (UI/Hotbar has already held it to the gun's pace and checked you
-- can act). `quiet`: not a fresh click (E, a held-down repeat): an empty gun only clicks.
function Gun.fire(id: string, quiet: boolean?)
	local gun = Config.Guns[id]
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local cam = workspace.CurrentCamera
	-- (But from a moped's saddle, Career/Moped's GunSeat: a drive-by.)
	local seat = h and h.SeatPart
	if not gun or not h or (seat and not seat:GetAttribute("GunSeat")) or not cam or not Config.has(player, id) then
		return -- (the server won't take a shot from a seat either)
	end
	if Gun.isReloading(id) then
		return -- (the magazine's out of it)
	end
	local mag = magNow(gun)
	if mag and mag <= 0 and rounds(gun) > 0 then
		Gun.reload(id) -- (the click on an empty one changes it)
		return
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
	-- (Shared.Economy's AMMO: the fire guns and the staff run dry too, and stop on the last of a
	-- magazine. They never did: always endless before it.)
	if (gun.Flame or gun.Bolt) and not Config.endless(player, gun) then
		if rounds(gun) <= 0 then
			dry(gun, quiet)
			return
		end
		if mag then
			spent.id, spent.left, spent.at = id, mag - 1, os.clock()
		end
	end
	if gun.Flame then
		if gun.Lob then
			-- (The glob you see at once, from the nozzle along the arc the server flies: client/Flame.)
			Flame.lob(gun, muzzleOf(player, id), origin, look)
			kick(gun)
		else
			Flame.fired(look) -- (the flamethrower's stream: no bang, no kick, while it's held)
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
	if gun.Arsenal then
		local empty = not Config.endless(player, gun) and rounds(gun) <= 0
		if mag and not empty then
			-- (a magazine Shared.Economy gave a spin-up gun empties a tick's worth at a time)
			spent.id, spent.left, spent.at =
				id, mag - (if gun.MagNew then math.max(1, gun.Pellets or 1) else 1), os.clock()
		end
		local fire = Gun.onArsenalFor[gun.Arsenal] or Gun.onArsenal
		if fire then
			local ok, err = pcall(fire, gun, muzzleOf(player, id) or (origin + look * 2), origin, look, empty)
			if not ok then
				warn("[Gun] the " .. id .. "'s shot:", err)
			end
		end
		return
	end
	if not Config.endless(player, gun) and rounds(gun) <= 0 then
		dry(gun, quiet)
		return
	end
	if mag then
		-- (a magazine Shared.Economy gave a spin-up gun empties a tick's worth at a time)
		spent.id, spent.left, spent.at = id, mag - (if gun.MagNew then math.max(1, gun.Pellets or 1) else 1), os.clock()
	end
	shot(gun, nil, { Volume = 0.55, PlaybackSpeed = (0.97 + math.random() * 0.06) * (gun.Pitch or 1) })
	flash(muzzleOf(player, id) or (cam.CFrame.Position + look * 1.5), look, bigGun(id))
	kick(gun)
	shove(id, c, h, look)
	pump(player, gun, nil)
end

-- (shooter, gun id, from, to?, what, normal?, victimName?, part?) from server/Gun. `what`: "Dry",
-- "Miss", "World", "Minion", "Friend", "Body", "Monster", "Bystander". `part`: what a "World"
-- round struck (a hole in it).
local function onFx(shooter: any, id: any, from: any, to: any, what: any, normal: any, victim: any, part: any)
	local gun = Config.Guns[id]
	if typeof(shooter) ~= "Instance" or not shooter:IsA("Player") or not gun or typeof(from) ~= "Vector3" then
		return
	end
	local mine = shooter == player and not Clones.firing(shooter) -- (your clone's is drawn as anyone's)
	if what == "Reload" then
		-- (Yours began on the key; the server's own start, a click that got to it on an empty
		-- magazine, begins it here too.)
		if not mine then
			reloadSound(gun, muzzleOf(shooter, id) or from, nil, shooter)
		elseif not Gun.isReloading(id) then
			beginReload(id, gun)
		end
		return
	end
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
			line(id, start, to)
		end
		deps.Avatar.kick(shooter)
		-- (Carries about as far as the noise the monster hears, and then some.)
		shot(gun, start, { Volume = 0.8, RollOffMinDistance = 30, RollOffMaxDistance = gun.Noise * 3.5 })
	end
	if mine and typeof(to) == "Vector3" and (Trails.On or deps.Avatar.isShoulderView()) then
		-- (Over the shoulder you can see the line it took: a faint streak from your muzzle.
		-- OWN_SHOT_ORIGIN: from your muzzle wherever the server has you. With client/Trails'
		-- GUN_TRAILS the line is drawn in first person too: it starts clear of your eye.)
		local muzzle = muzzleOf(shooter, id)
		local start = if muzzle and (OWN_SHOT_ORIGIN or (muzzle - from).Magnitude < 6) then muzzle else from
		line(id, start, to)
		Gun.drawnFrom(id, start)
	end
	if typeof(to) == "Vector3" and what ~= "Miss" then
		puff(to, normal, if what == "Minion" then GORE else DUST)
		if what == "World" then
			hole(part, to, normal)
		end
	end
	if what == "Friend" and typeof(victim) == "string" then
		local cam = workspace.CurrentCamera
		if mine or (cam and (from - cam.CFrame.Position).Magnitude < NEWS_RANGE) then
			deps.HUD.feed(shooter.DisplayName .. " shot " .. victim .. "!")
		end
	end
end

-- A burst gun's tick from server/Gun ("GunBurst": shooter, gun id, from, { { to, what, normal?,
-- victim?, part? } }): for everyone else the flash, the shot, a streak per round and the motor;
-- for you the streaks over the shoulder only. One puff a tick, where the first round struck
-- something; a hole for every round that struck the world.
-- `fan` (Shared.CareerPerks' Multishot, server/Gun): 1, a multiplied burst: a line for every hit
-- sent (the server sends only as many as may be drawn). 2, the fan round a single round whose own
-- "GunFx" has said the shot already: lines, puffs and holes only, no second flash or report.
local function onBurst(shooter: any, id: any, from: any, hits: any, fan: any)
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
	local mine = shooter == player and not Clones.firing(shooter) -- (your clone's is drawn as anyone's)
	local muzzle = muzzleOf(shooter, id)
	-- (OWN_SHOT_ORIGIN: yours from your muzzle wherever the server has you.)
	local start = if muzzle and ((mine and OWN_SHOT_ORIGIN) or (muzzle - from).Magnitude < 6) then muzzle else from
	if not mine and fan ~= 2 then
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
		pump(shooter, gun, start)
	end
	local streaks = not mine or Trails.On or deps.Avatar.isShoulderView()
	if mine and streaks then
		Gun.drawnFrom(id, start)
	end
	local puffed = false
	local lined = false
	local t = os.clock()
	for _, h in hits do
		if typeof(h) ~= "table" or typeof(h.to) ~= "Vector3" then
			continue
		end
		if streaks and Trails.On and (not lined or gun.Shot or fan) then
			-- (client/Trails' GUN_TRAILS: one line a tick, short-lived: it fires 25 times a second.
			-- The shotgun, .Shot: a line a pellet, one shell a second.)
			lined = true
			line(id, start, h.to, BURST_LINE)
		elseif streaks and (not mine or deps.Avatar.isShoulderView()) then
			tracer(start, h.to)
		end
		if not puffed and h.what ~= "Miss" then
			puffed = true
			puff(h.to, h.normal, if h.what == "Minion" then GORE else DUST)
		end
		if h.what == "World" then
			hole(h.part, h.to, h.normal)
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

-- deps: { Audio, Avatar, HUD, Scares, Confirm }
function Gun.init(dependencies)
	deps = dependencies
	Flame.init(dependencies)
	Net.Event.OnClientEvent:Connect(function(kind: string, ...)
		if OWN_SHOT_ORIGIN and (kind == "GunFx" or kind == "GunBurst") and (...) == player then
			-- (Your own shot's word: drawn in this frame's render step, from the gun as it's held then.)
			local args = table.pack(...)
			Gun.late(function()
				if kind == "GunFx" then
					onFx(table.unpack(args, 1, args.n))
				else
					onBurst(table.unpack(args, 1, args.n))
				end
			end)
		elseif kind == "GunFx" then
			onFx(...)
		elseif kind == "GunBurst" then
			onBurst(...)
		elseif kind == "GunSpin" then
			onSpin(...)
		end
	end)
	-- (Put away half done, the magazine's as it was: the server's rule.)
	player:GetAttributeChangedSignal("Equipped"):Connect(function()
		if reloading.id and player:GetAttribute("Equipped") ~= reloading.id then
			reloading.id = nil
		end
	end)
	Controls.weight = weight
	RunService.Heartbeat:Connect(tickWhirs)
	RunService.Heartbeat:Connect(tickHoles)
	Players.PlayerRemoving:Connect(function(p)
		dryHeard[p] = nil
		local w = whirs[p]
		if w then
			whirs[p] = nil
			w.sound:Destroy()
		end
	end)
	RunService:BindToRenderStep("GigglesGunKick", Enum.RenderPriority.Camera.Value + 2, kickView)
	RunService:BindToRenderStep("GigglesGunLate", Enum.RenderPriority.Camera.Value + 14, runLate)
	if STUDIO then
		RunService:BindToRenderStep("GigglesGunGap", Enum.RenderPriority.Camera.Value + 20, gapStep)
	end
end

return Gun
