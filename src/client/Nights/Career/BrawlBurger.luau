-- ModuleScript → StarterPlayerScripts.Client.Nights.Career.BrawlBurger
-- What the town brawl's cheeseburger gun looks and sounds like (Shared.BrawlBurger: the switch,
-- the row, the numbers; server Career/BrawlBurger decides where every burger goes and who it
-- lands on). Loaded and init(ctx)'d by client Nights/Career; nothing is made until a burger
-- flies, everything is put away when the brawl ends, and nothing runs while none is in the air.
--
-- Drawn from what the server sends, in order:
--   • "fire": a pull's burgers. Each is the store's burger (ReplicatedStorage's copy of it, one
--     mesh: Shared's Model) taken from a pool, thrown from the gun's muzzle onto the line the
--     server tested (from the eyes: the two meet a few dozen studs out) at the row's Speed,
--     tumbling. Where the server said it ends on the world it's gone, and leaves what a round
--     leaves: client/Gun's own mark on what it struck (its `hole`, a burger's size) and a puff
--     of crumbs. Nothing stays on the ground.
--   • "ate": these landed on somebody: gone there, in crumbs and a little cheese.
--   • "clear": the brawl's over.
-- ALIVE burgers at the most at once on this client (past that the oldest in the air, the
-- furthest off, gives its place to the new one; the server still flies it), every one of them
-- moved by a single BulkMoveTo a frame. The sounds are the
-- game's own (Shared.Sounds), pitched: no new asset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Burger = require(ReplicatedStorage.Shared.BrawlBurger)
local Gun = require(script.Parent.Parent.Parent.Gun)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the ribbon a burger leaves in the air)

local BrawlBurger = {}

local FOLDER = "BrawlBurgerFx"
local PUFF = "rbxasset://textures/particles/smoke_main.dds" -- (client/Gun's own puff)
local AWAY = CFrame.new(0, 30000, 0) -- where a pooled burger waits
local ALIVE = 320 -- burgers in the air at once here, at the most
-- client/Trails' GUN_TRAILS: one burger in this many leaves a ribbon of the cheese's yellow behind
-- it (some 7 a second from one gun, 40 in the air at the most: there are 55 burgers a second, and
-- a ribbon each would be every ribbon the game follows).
local RIBBONS = 8
local RIBBON_WIDE = 3 -- studs, at the most
local farOf: { [BasePart]: any } = {} -- a pooled burger's ribbon, made the first time it flies with one
local MEET = 45 -- studs out by which a burger thrown from the muzzle is on the line from the eyes
local SPIN_LOW, SPIN_HIGH = 5, 11 -- radians a second it tumbles
local MARK = 2.6 -- × a round's hole: what a burger leaves on a wall
local MARK_SEEN = 250 -- (client/Gun's HOLE_SEEN: no mark further off than this)
local CRUMBS_SEEN = 500 -- studs from the camera: further off, no crumbs either
local HEARD = 0.07 -- seconds between two splats heard, at the least
local C = Burger.Colors
-- The sounds: Shared.Sounds' key, how many voices take turns, the level, the pitch (low to high),
-- how far it carries.
local VOICES: { [string]: any } = {
	Throw = { sound = "Swing", n = 3, volume = 0.16, low = 1.5, high = 2, far = 160 },
	Splat = { sound = "Slap", n = 4, volume = 0.3, low = 0.62, high = 0.9, far = 220 },
	Bite = { sound = "SnackEat", n = 2, volume = 0.5, low = 1.1, high = 1.4, far = 160 },
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
-- Everything that's been made, while there's anything: { folder, host, free, made, rigs, voices }.
-- nil between brawls.
local fx: any = nil
local conn: RBXScriptConnection? = nil
-- The burgers in the air: each { id, part, from, dir, dist, t0, off, axis, turn, rate, n?, p? }.
local air: { any } = {}
local byId: { [number]: any } = {}
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}
local heard = 0
local oldest = 0 -- (no burger with an id under this is in the air)
local thrown: { [any]: number } = {} -- a shooter → when their last pull was heard
-- (For whoever's measuring: burgers drawn, those cut short or not drawn at the cap, the most in the air, the
-- milliseconds a frame's moving of them took. On the folder as attributes, about once a second.)
local count = { Drawn = 0, Dropped = 0, Most = 0, Frames = 0, Ms = 0, Worst = 0 }
local told = 0

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- What things are made of ------------------------------------------------------------------------

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function state(): any
	if fx then
		return fx
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace
	-- (Everything that isn't a burger hangs off this one: marks set by WorldPosition.)
	local host = Instance.new("Part")
	host.Name = "Host"
	host.Anchored = true
	host.CanCollide = false
	host.CanQuery = false
	host.CanTouch = false
	host.CastShadow = false
	host.Transparency = 1
	host.Size = Vector3.one
	host.CFrame = CFrame.identity
	host.Parent = folder
	fx = { folder = folder, host = host, free = {}, made = 0, rigs = {}, voices = {} }
	return fx
end

local function pin(s: any, name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = s.host
	return a
end

-- A burger for the pool: the store's, Shared's Scale times its size.
local function newBurger(s: any): BasePart?
	local t = ReplicatedStorage:FindFirstChild(Burger.Model)
	if not t or not t:IsA("BasePart") then
		return nil
	end
	local p = t:Clone()
	p.Name = "Burger"
	p.Size *= Burger.Scale
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = AWAY
	p.Parent = s.folder
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Texture = PUFF
	e.LightEmission = 0
	e.LightInfluence = 0.85 -- (lit by what's around it, not glowing in the dark: client/Gun's puff)
	e.EmissionDirection = Enum.NormalId.Front
	e.SpreadAngle = Vector2.new(60, 60)
	e.Rotation = NumberRange.new(0, 360)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- What only ever bursts where it's put: a few of each, used in turn.
local RIGS: { [string]: any } = {
	Crumbs = {
		n = 6,
		make = function(s: any)
			local a = pin(s, "Crumbs")
			return {
				att = a,
				-- (A round's puff, a burger's size and a bun's colour...)
				burst = emitter(a, {
					Color = ColorSequence.new(C.Bun),
					Size = fade(0.5, 2.2),
					Transparency = fade(0.35, 1),
					Lifetime = NumberRange.new(0.35, 0.7),
					Speed = NumberRange.new(4, 10),
					Drag = 4,
					Acceleration = Vector3.new(0, 0.8, 0),
				}),
				-- (...and the bits: cheese and lettuce, thrown further, falling.)
				more = emitter(a, {
					Color = ColorSequence.new(C.Cheese, C.Lettuce),
					Size = fade(0.3, 0.14),
					Transparency = fade(0, 0.6),
					Lifetime = NumberRange.new(0.3, 0.6),
					Speed = NumberRange.new(10, 26),
					Drag = 1.5,
					Acceleration = Vector3.new(0, -70, 0),
				}),
			}
		end,
	},
}

local function crumbs(s: any, at: Vector3, away: Vector3?)
	local r = s.rigs.Crumbs
	if not r then
		r = { list = {}, at = 0 }
		s.rigs.Crumbs = r
	end
	local def = RIGS.Crumbs
	r.at = r.at % def.n + 1
	local x = r.list[r.at]
	if not x then
		x = def.make(s)
		r.list[r.at] = x
	end
	-- (Off the face it struck: the emitters throw down the mark's look.)
	local n = if away and away.Magnitude > 0.5 then away.Unit else Vector3.yAxis
	x.att.WorldCFrame = CFrame.lookAt(at, at + n, if math.abs(n.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
	x.burst:Emit(4)
	x.more:Emit(4)
end

local function sound(s: any, name: string, at: Vector3)
	local def = VOICES[name]
	local v = s.voices[name]
	if not v then
		v = { list = {}, at = 0 }
		s.voices[name] = v
	end
	v.at = v.at % def.n + 1
	local voice = v.list[v.at]
	if not voice then
		local id = Sounds[def.sound]
		if typeof(id) ~= "string" or id == "" then
			return
		end
		local a = pin(s, name)
		local snd = Instance.new("Sound")
		snd.Name = name
		snd.SoundId = id
		snd.Volume = def.volume
		snd.RollOffMode = Enum.RollOffMode.InverseTapered
		snd.RollOffMinDistance = 12
		snd.RollOffMaxDistance = def.far
		snd.Parent = a
		voice = { att = a, sound = snd }
		v.list[v.at] = voice
	end
	voice.att.WorldPosition = at
	voice.sound.PlaybackSpeed = rng:NextNumber(def.low, def.high)
	voice.sound:Play()
end

local function report(s: any)
	s.folder:SetAttribute("Drawn", count.Drawn)
	s.folder:SetAttribute("Dropped", count.Dropped)
	s.folder:SetAttribute("Most", count.Most)
	s.folder:SetAttribute("Made", s.made)
	s.folder:SetAttribute("InTheAir", #air)
	s.folder:SetAttribute(
		"MsAFrame",
		if count.Frames > 0 then math.floor(count.Ms / count.Frames * 1000 + 0.5) / 1000 else 0
	)
	s.folder:SetAttribute("WorstMs", math.floor(count.Worst * 100 + 0.5) / 100)
end

-- Everything gone: the brawl's over (or the server said so).
local function shut()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	table.clear(air)
	table.clear(byId)
	table.clear(thrown)
	table.clear(farOf)
	oldest = 0
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
	end
end

-- The burgers in the air ---------------------------------------------------------------------------

-- Where burger `b` is `s` studs along: on the server's line, less what's left of the way in
-- from the muzzle it was thrown from.
local function spot(b: any, s: number): Vector3
	return b.from + b.dir * s + b.off * math.max(0, 1 - s / MEET)
end

-- What burger `b` leaves at `at`, where it ended. `world`: on something solid (the part and its
-- face, when the server knew them): crumbs, a splat, a round's mark. Not: on somebody.
local function land(s: any, b: any, at: Vector3, world: boolean)
	byId[b.id] = nil
	local cam = workspace.CurrentCamera
	local gap = if cam then (at - cam.CFrame.Position).Magnitude else 0
	if gap > CRUMBS_SEEN then
		return
	end
	crumbs(s, at, if world then b.n else -b.dir)
	local t = os.clock()
	if t - heard >= HEARD then
		heard = t
		sound(s, if world then "Splat" else "Bite", at)
	end
	if world and b.p and b.n and gap <= MARK_SEEN then
		Gun.hole(b.p, at, b.n, MARK)
	end
end

local function step()
	local s = fx
	if not s then
		return
	end
	local t0 = os.clock()
	local n = 0
	local i = 1
	while i <= #air do
		local b = air[i]
		local along = (t0 - b.t0) * b.speed
		if b.done or along >= b.dist then
			if not b.done and b.dist < b.reach then
				land(s, b, b.from + b.dir * b.dist, true)
			end
			-- (Out of the air: back to the pool, for the next. One that got to the end of its
			-- reach with nothing in the way is just gone; one whose burger was taken for a
			-- newer one has nothing to put back.)
			if byId[b.id] == b then
				byId[b.id] = nil
			end
			if not b.taken then
				Trails.rest(b.far) -- (its ribbon stays where it flew and fades there)
				table.insert(s.free, b.part)
				n += 1
				movedParts[n] = b.part
				movedTo[n] = AWAY
			end
			air[i] = air[#air]
			air[#air] = nil
		else
			n += 1
			movedParts[n] = b.part
			movedTo[n] = CFrame.new(spot(b, along)) * CFrame.fromAxisAngle(b.axis, b.turn + b.rate * (t0 - b.t0))
			i += 1
		end
	end
	for k = n + 1, #movedParts do
		movedParts[k] = nil
		movedTo[k] = nil
	end
	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local ms = (os.clock() - t0) * 1000
	count.Frames += 1
	count.Ms += ms
	count.Worst = math.max(count.Worst, ms)
	if t0 - told > 1 or #air == 0 then
		told = t0
		report(s)
	end
	if #air == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

local function wake()
	if not conn then
		conn = RunService.RenderStepped:Connect(step)
	end
end

-- A pull's burgers ("fire"): `first` the first one's id, `from` the eyes the server tested them
-- from, `muzzle` where the gun's end is, `list` each one's way, how far, and what it ends on.
local function onFire(shooter: any, first: any, from: any, muzzle: any, list: any)
	if type(first) ~= "number" or typeof(from) ~= "Vector3" or typeof(muzzle) ~= "Vector3" or type(list) ~= "table" then
		return
	end
	local s = state()
	local row = Burger.Row
	local t = os.clock()
	local start: Vector3 = muzzle
	if shooter == player then
		start = Gun.muzzleOf(player, row.Id) or muzzle -- (yours: from the gun as you're holding it)
	elseif t - (thrown[shooter or false] or -10) >= 0.12 then
		thrown[shooter or false] = t
		sound(s, "Throw", muzzle)
	end
	for i, h in list do
		if type(h) ~= "table" or typeof(h.d) ~= "Vector3" or type(h.s) ~= "number" then
			continue
		end
		local part: BasePart? = nil
		if #air >= ALIVE then
			-- (Full: the oldest in the air, the furthest gone, gives up its burger to this one.)
			while oldest < first and not byId[oldest] do
				oldest += 1
			end
			local was = byId[oldest]
			if not was or was.done then
				count.Dropped += 1
				continue
			end
			byId[oldest] = nil
			was.done, was.taken = true, true
			Trails.rest(was.far)
			part = was.part
			count.Dropped += 1
		else
			part = table.remove(s.free)
		end
		if not part then
			part = newBurger(s)
			if not part then
				count.Dropped += 1
				continue
			end
			s.made += 1
		end
		local axis = rng:NextUnitVector()
		local b = {
			id = first + i - 1,
			part = part,
			from = from,
			dir = h.d.Unit,
			dist = h.s,
			reach = row.Range - 0.5,
			speed = row.Speed,
			t0 = t,
			off = start - from,
			axis = axis,
			turn = rng:NextNumber(0, math.pi * 2),
			rate = rng:NextNumber(SPIN_LOW, SPIN_HIGH),
			n = if typeof(h.n) == "Vector3" then h.n else nil,
			p = if typeof(h.p) == "Instance" then h.p else nil,
			done = false,
			taken = false,
			far = nil :: any,
		}
		if Trails.On and b.id % RIBBONS == 0 then
			local far = farOf[part]
			if not far then
				far = Trails.behind(part, C.Cheese, RIBBON_WIDE)
				farOf[part] = far
			end
			part.CFrame = CFrame.new(start) -- (still parked till the step moves it: its ribbon starts here)
			Trails.wake(far)
			b.far = far
		end
		table.insert(air, b)
		byId[b.id] = b
		count.Drawn += 1
	end
	count.Most = math.max(count.Most, #air)
	wake()
end

-- These landed on somebody ("ate"): each gone where the server says, `at[i]` studs along.
local function onAte(ids: any, at: any)
	local s = fx
	if not s or type(ids) ~= "table" or type(at) ~= "table" then
		return
	end
	for i, id in ids do
		local b = byId[id]
		local along = at[i]
		if b and not b.done and type(along) == "number" then
			b.done = true
			land(s, b, b.from + b.dir * along, false)
		end
	end
end

-- client/Gun's hook, on your own click: (gun, muzzle, origin, look, empty). The burgers come with
-- the server's word; the throw is heard and felt at once.
local function fired(gun: any, muzzle: Vector3, _origin: Vector3, _look: Vector3, _empty: boolean)
	if not running() then
		return
	end
	local t = os.clock()
	if t - (thrown[player] or -10) >= 0.12 then
		thrown[player] = t
		sound(state(), "Throw", muzzle)
	end
	Gun.kick(gun)
end

function BrawlBurger.init(_ctx: any)
	if inited or not Burger.On then
		return
	end
	inited = true
	Gun.onArsenalFor[Burger.Row.Arsenal] = fired
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any)
		if kind ~= Burger.Event then
			return
		end
		if what == "clear" then
			shut()
		elseif what == "fire" and running() then
			local ok, err = pcall(onFire, a, b, c, d, e)
			if not ok then
				warn("[Career BrawlBurger]", err)
			end
		elseif what == "ate" then
			onAte(a, b)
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

return BrawlBurger
