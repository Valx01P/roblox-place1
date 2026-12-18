-- ModuleScript → Client.Nights.Career.BrawlBolt
-- The town brawl's lightning gun on your side (the switch, the row, every number and the bolt's
-- shape: Shared.BrawlBolt; what a shot does: server Career/BrawlBolt). Inert with the switch off,
-- and nothing is made until one is fired in a brawl.
--   • Your click (client/Gun's Gun.onArsenalFor, after it has sent the shot): the flash at the
--     fork, the crack and the kick, at once. The bolt itself is drawn off the server's word,
--     yours as everybody's, so it's seen where it truly went.
--   • The server's "bolt" (kind Shared.BrawlBolt.Event): the same tree made here from its seed
--     (Shared's `tree`), cut where the server says each branch stopped, and drawn the Tesla
--     gun's way (client Career/ArsenalTesla): jagged between the server's knees, a pale core in a
--     green glow, struck twice in a quarter of a second along two paths (lightning's flicker),
--     a flash at the gun, sparks where a branch struck the world or a fighter and where it
--     forked, a crack and thunder.
-- Massive, and cheap by construction. A bolt with nothing in its way is some 15,000 studs of
-- lightning, so it's laid with a few hundred straight PIECES of six fixed lengths: short and
-- thin by the gun (nothing wide across the eyes of whoever fired it), long and thick far out,
-- where it has to be seen from the other side of town; a branch's last pieces step down, so it
-- ends in a point. A piece is one neon part with a glow (a Beam) pinned to its two ends, made
-- once, kept in a pool (`cap` of each; with a pool all in use a piece is simply not drawn) and
-- parked far overhead between bolts. Laying a bolt, striking it again and parking it are one
-- workspace:BulkMoveTo each: nothing is made, sized or coloured per shot once the pools have
-- filled. The frame's step runs only while a bolt is lit, and the lot (the folder
-- workspace.BrawlBoltFx) is destroyed when the brawl ends or the server says "clear". The
-- sounds are the game's own (Shared.Sounds), pitched: no new asset.
-- The corners drawn between two knees sit at most SWAY_MOST studs off the stretch the server
-- tested, under its Touch: nobody is struck by lightning that's drawn somewhere else.
-- Debug: workspace's BrawlBoltHold (seconds) leaves a bolt lit that long, for a picture of it,
-- and BrawlBoltEye (a Vector3) draws it as for somebody looking from there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Bolt = require(ReplicatedStorage.Shared.BrawlBolt)
local Gun = require(script.Parent.Parent.Parent.Gun)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the line a bolt leaves in the air)

local BrawlBolt = {}

local FOLDER = "BrawlBoltFx"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local AWAY = CFrame.new(0, 30000, 0) -- where a pooled piece waits between bolts
-- (Shared's BOLT_RATE: three times the bolts, each seen for less and none struck twice, the
-- cracks quieter and a thunder no more often than the slower gun's.)
local FAST: boolean = Bolt.Fast == true
local LIFE: number = Bolt.Life or 0.26 -- seconds a bolt is seen...
local AGAIN: number? = Bolt.Again -- ...and how far into that it's struck again along a new path (nil: it isn't)
local LAP = 0.9 -- of a piece's length from one corner to the next: each laps over the last a little
local SWAY = 0.2 -- of a piece's length that a corner sits off the straight stretch, at the most...
local SWAY_MOST = 3.5 -- ...and never more than these studs (under the server's Touch)
local TAU = math.pi * 2
local C = Bolt.Colors

-- The pieces: `len` studs long, used out to `to` studs off (`lay`: from the gun along the bolt,
-- or from your eye, whichever is more), the core `core` studs thick in a glow `glow` wide, `cap`
-- of them at once, `near` in the deeper green. (A bolt with the whole sky to itself is some 470
-- pieces, two thirds of them the two longest; one that strikes the ground in front of you is
-- about 230. A fighter has one bolt lit, two for a moment at BOLT_RATE's pace, so the caps are
-- several fighters' at once.)
local PIECES = {
	{ len = 4, to = 14, core = 0.12, glow = 0.55, cap = 160, near = true },
	{ len = 8, to = 60, core = 0.3, glow = 1.3, cap = 220, near = true },
	{ len = 16, to = 180, core = 0.6, glow = 2.6, cap = 320 },
	{ len = 26, to = 450, core = 1.05, glow = 4.4, cap = 520 },
	{ len = 36, to = 1000, core = 1.9, glow = 7.5, cap = 1200 },
	{ len = 56, to = math.huge, core = 3, glow = 11, cap = 900 },
}
-- The glow: a flat band this clear, and no brighter. (At LightEmission 1 a band this wide is a
-- white sheet under the bloom: it has to stay green.)
local GLOW_CLEAR = 0.62
local GLOW_EMIT = 0.3
local GLOW_BRIGHT = 1
local LIGHTS = 6 -- flashes lit at once
local ENDS = 8 -- branches of one bolt that spark where they struck the world
local FORKS = 6 -- ...and forks of one that spark where they split
-- The sounds: Shared.Sounds' key, how many voices take turns, the level, the pitch (low to high),
-- the clip's first seconds only, how far it carries, and `gap`: the least seconds between two
-- of it heard here.
local VOICES: { [string]: any } = {
	Crack = {
		sound = "TeslaCrack",
		n = 3,
		volume = if FAST then 0.24 else 0.34,
		low = 0.55,
		high = 0.7,
		far = 420,
	},
	Snap = { sound = "TeslaCrack", n = 3, volume = if FAST then 0.16 else 0.22, low = 1.5, high = 1.9, far = 300 },
	Thunder = {
		sound = "Thunder",
		n = 3,
		volume = 0.26,
		low = 1.5,
		high = 1.9,
		cut = 2.6,
		far = 900,
		gap = if FAST then 0.33 else nil,
	},
}

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
-- Everything that's been made, while there's anything: { folder, host, pools, bolts, lights,
-- rigs, voices }. nil between brawls.
local fx: any = nil
local conn: RBXScriptConnection? = nil
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}
-- (For whoever's measuring: bolts drawn, pieces laid, pieces left undrawn at a cap, the
-- milliseconds laying them took. On the folder as attributes when the last bolt goes out.)
local count = { Bolts = 0, Pieces = 0, Dropped = 0, Ms = 0, Worst = 0 }

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- What things are made of ------------------------------------------------------------------------

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function pin(s: any, name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = s.host
	return a
end

-- One piece of pool `i`: the core, and the glow between its two ends.
local function newPiece(s: any, i: number): Part
	local P = PIECES[i]
	local p = Instance.new("Part")
	p.Name = "Bolt" .. i
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = if P.near then C.Near else C.Core
	p.Size = Vector3.new(P.core, P.core, P.len)
	p.CFrame = AWAY
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0, P.len / 2)
	a1.Position = Vector3.new(0, 0, -P.len / 2)
	a0.Parent, a1.Parent = p, p
	local glow = Instance.new("Beam")
	glow.Attachment0, glow.Attachment1 = a0, a1
	glow.Color = ColorSequence.new(C.Glow)
	glow.Transparency = NumberSequence.new(GLOW_CLEAR)
	glow.LightEmission = GLOW_EMIT
	glow.LightInfluence = 0
	glow.Brightness = GLOW_BRIGHT
	glow.Width0 = P.glow
	glow.Width1 = P.glow
	glow.FaceCamera = true
	glow.Segments = 1
	glow.Parent = p
	p.Parent = s.folder
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Texture = SPARKLE
	e.LightEmission = 0.8
	e.LightInfluence = 0
	e.Color = ColorSequence.new(C.Core, C.Glow)
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- What only ever bursts where it's put: a few of each, used in turn.
local RIGS: { [string]: { n: number, make: (s: any) -> any } } = {
	-- (The flash at the fork of the gun.)
	Muzzle = {
		n = 5,
		make = function(s: any): any
			local a = pin(s, "Muzzle")
			return {
				att = a,
				burst = emitter(a, {
					Size = fade(1.6, 0),
					Lifetime = NumberRange.new(0.05, 0.12),
					Speed = NumberRange.new(10, 26),
					SpreadAngle = Vector2.new(30, 30),
				}),
			}
		end,
	},
	-- (Where a branch struck the world, or split.)
	Spark = {
		n = 14,
		make = function(s: any): any
			local a = pin(s, "Spark")
			return {
				att = a,
				burst = emitter(a, {
					Color = ColorSequence.new(C.Core, C.Deep),
					Size = fade(1.1, 0),
					Lifetime = NumberRange.new(0.15, 0.4),
					Speed = NumberRange.new(14, 40),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 3,
					Acceleration = Vector3.new(0, -30, 0),
				}),
			}
		end,
	},
	-- (A fighter struck: a burst round them.)
	Struck = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "Struck")
			return {
				att = a,
				burst = emitter(a, {
					Size = fade(2.4, 0),
					Lifetime = NumberRange.new(0.12, 0.3),
					Speed = NumberRange.new(10, 28),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 4,
				}),
			}
		end,
	},
}

-- State ------------------------------------------------------------------------------------------

local function state(): any
	if fx then
		return fx
	end
	local folder = Instance.new("Folder")
	folder.Name = FOLDER
	folder.Parent = workspace
	-- (Everything that isn't a piece hangs off this one: marks set by WorldPosition.)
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
	local pools = {}
	for i in PIECES do
		pools[i] = { free = {}, made = 0 }
	end
	fx = {
		folder = folder,
		host = host,
		pools = pools,
		bolts = {},
		lights = {},
		freeLights = {},
		rigs = {},
		voices = {},
	}
	return fx
end

local function report(s: any)
	s.folder:SetAttribute("Bolts", count.Bolts)
	s.folder:SetAttribute("Pieces", count.Pieces)
	s.folder:SetAttribute("Dropped", count.Dropped)
	s.folder:SetAttribute("Ms", math.floor(count.Ms * 100 + 0.5) / 100)
	s.folder:SetAttribute("WorstMs", math.floor(count.Worst * 100 + 0.5) / 100)
	local made = 0
	for _, pool in s.pools do
		made += pool.made
	end
	s.folder:SetAttribute("Made", made)
end

-- Everything gone: the brawl's over (or the server said so).
local function shut()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
	end
end

local function rig(s: any, name: string): any
	local r = s.rigs[name]
	if not r then
		r = { list = {}, at = 0 }
		s.rigs[name] = r
	end
	local def = RIGS[name]
	r.at = r.at % def.n + 1
	local x = r.list[r.at]
	if not x then
		x = def.make(s)
		r.list[r.at] = x
	end
	return x
end

local function burst(s: any, name: string, at: Vector3, n: number)
	local r = rig(s, name)
	r.att.WorldPosition = at
	r.burst:Emit(n)
end

local function sound(s: any, name: string, at: Vector3)
	local def = VOICES[name]
	local v = s.voices[name]
	if not v then
		v = { list = {}, at = 0, last = 0 }
		s.voices[name] = v
	end
	if def.gap then
		local now = os.clock()
		if now - v.last < def.gap then
			return
		end
		v.last = now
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
		snd.RollOffMinDistance = 20
		snd.RollOffMaxDistance = def.far
		if def.cut then
			snd.PlaybackRegionsEnabled = true
			snd.PlaybackRegion = NumberRange.new(0, def.cut)
		end
		snd.Parent = a
		voice = { att = a, sound = snd }
		v.list[v.at] = voice
	end
	voice.att.WorldPosition = at
	voice.sound.PlaybackSpeed = rng:NextNumber(def.low, def.high)
	voice.sound:Play()
end

local step: () -> ()

local function wake()
	if not conn then
		conn = RunService.RenderStepped:Connect(function()
			step()
		end)
	end
end

-- A light at `at` that fades out over `life`.
local function flash(s: any, at: Vector3, range: number, bright: number, life: number)
	local l = table.remove(s.freeLights)
	if not l then
		if #s.lights >= LIGHTS then
			return
		end
		local a = pin(s, "Flash")
		local light = Instance.new("PointLight")
		light.Color = C.Glow
		light.Shadows = false
		light.Enabled = false
		light.Parent = a
		l = { att = a, light = light }
	end
	l.att.WorldPosition = at
	l.light.Range = range
	l.light.Brightness = bright
	l.light.Enabled = true
	l.t0, l.life, l.bright = os.clock(), life, bright
	table.insert(s.lights, l)
	wake()
end

-- A bolt leaving the gun at `at` down `dir`: the flash at its fork and the crack (your own: on
-- the click; anybody else's: when the server says).
local function shotFx(s: any, at: Vector3, dir: Vector3, mine: boolean)
	local r = rig(s, "Muzzle")
	local up = if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	-- (An attachment's emitter throws along its +Y: turned down the barrel.)
	r.att.WorldCFrame = CFrame.lookAt(at, at + dir, up) * CFrame.Angles(-math.pi / 2, 0, 0)
	-- (Your own is a couple of studs from your eye: small, or it hides who you're aiming at.)
	r.burst.Size = if mine then fade(0.5, 0) else fade(1.6, 0)
	r.burst:Emit(if mine then 3 else 9)
	flash(s, at, 40, 4, LIFE)
	sound(s, "Crack", at)
	sound(s, "Snap", at)
	sound(s, "Thunder", at)
end

-- Laying a bolt ----------------------------------------------------------------------------------

-- A unit vector square to `dir`, any way round it.
local function across(dir: Vector3): Vector3
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local over = side:Cross(dir).Unit
	local a = rng:NextNumber(0, TAU)
	return side * math.cos(a) + over * math.sin(a)
end

-- Which pieces `far` studs off (below), with `rest` studs of this branch still to lay.
local function pieceFor(far: number, rest: number): number
	local i = 1
	while i < #PIECES and far >= PIECES[i].to do
		i += 1
	end
	-- (The last of a branch step down: no piece runs on past where it ended, and it ends in a point.)
	while i > 1 and PIECES[i].len > rest * 1.15 do
		i -= 1
	end
	return i
end

-- Branch `pts` (its knees as far as it got) laid as pieces: a corner every piece's length along
-- it, each a little off the stretch it's on, the last where the branch ended. Which pieces: by
-- how far off that part of it is, the greater of its distance from the gun along the bolt (the
-- branch starts `gone` studs out) and from `eye`, whoever's looking: thin under the shooter's
-- eye, thick across town from anyone. `kinds` and `cfs` take each piece's pool and where it
-- lies, in order (the same count and order every time for the same branch and eye: striking it
-- again moves the same pieces).
local function lay(pts: { Vector3 }, gone: number, eye: Vector3, kinds: { number }?, cfs: { CFrame }, n: number): number
	local lens = table.create(#pts - 1)
	local total = 0
	for k = 2, #pts do
		lens[k - 1] = (pts[k] - pts[k - 1]).Magnitude
		total += lens[k - 1]
	end
	local s = 0
	local seg, segAt = 1, 0 -- the stretch `s` is on, and how far along the branch it starts
	local on = pts[1] -- (where `s` is on the stretches themselves)
	local prev = pts[1]
	while total - s > 1 do
		local rest = total - s
		local i = pieceFor(math.max(gone + s, (on - eye).Magnitude), rest)
		local P = PIECES[i]
		s += math.min(P.len * LAP, rest)
		while seg < #lens and segAt + lens[seg] < s do
			segAt += lens[seg]
			seg += 1
		end
		local a, b = pts[seg], pts[seg + 1]
		on = a + (b - a) * math.clamp((s - segAt) / math.max(lens[seg], 0.01), 0, 1)
		local at = on
		if total - s > 1 and lens[seg] > 0.01 then
			at += across((b - a) / lens[seg]) * (rng:NextNumber(0.3, 1) * math.min(P.len * SWAY, SWAY_MOST))
		end
		local d = at - prev
		local m = d.Magnitude
		local dir = if m > 0.05 then d / m else Vector3.zAxis
		n += 1
		if kinds then
			kinds[n] = i
		end
		-- (Its far end on the corner: whatever it has over laps back along itself.)
		local mid = at - dir * (P.len / 2)
		cfs[n] = CFrame.lookAt(mid, mid + dir, if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
		prev = at
	end
	return n
end

-- Every branch of bolt `b` laid: `cfs` filled (and `kinds`, the first time). Returns how many.
local function layAll(b: any, kinds: { number }?, cfs: { CFrame }): number
	local n = 0
	for _, limb in b.limbs do
		n = lay(limb.pts, limb.gone, b.eye, kinds, cfs, n)
	end
	return n
end

-- Bolt `b`'s pieces to where `cfs` says (or all of them away).
local function move(b: any, cfs: { CFrame }?)
	table.clear(movedParts)
	table.clear(movedTo)
	local n = 0
	for i, part in b.parts do
		if part then
			n += 1
			movedParts[n] = part
			movedTo[n] = if cfs then cfs[i] else AWAY
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Every frame, while a bolt's lit ------------------------------------------------------------------

function step()
	local s = fx
	if not s then
		return
	end
	local now = os.clock()
	local bolts = s.bolts
	for i = #bolts, 1, -1 do
		local b = bolts[i]
		local age = now - b.t0
		if age >= b.life then
			move(b, nil)
			for k, part in b.parts do
				if part then
					table.insert(s.pools[b.kinds[k]].free, part)
				end
			end
			bolts[i] = bolts[#bolts]
			bolts[#bolts] = nil
		elseif AGAIN and age >= AGAIN and not b.again then
			-- (The same bolt along a new path: lightning's flicker.)
			b.again = true
			local t = os.clock()
			layAll(b, nil, b.cfs)
			move(b, b.cfs)
			count.Ms += (os.clock() - t) * 1000
		end
	end
	local lights = s.lights
	for i = #lights, 1, -1 do
		local l = lights[i]
		local a = (now - l.t0) / l.life
		if a >= 1 then
			l.light.Enabled = false
			table.insert(s.freeLights, l)
			lights[i] = lights[#lights]
			lights[#lights] = nil
		else
			l.light.Brightness = l.bright * (1 - a)
		end
	end
	if conn and #bolts == 0 and #lights == 0 then
		conn:Disconnect()
		conn = nil
		report(s)
	end
end

-- The server's word ------------------------------------------------------------------------------

local TRAIL_LIFE = 0.5 -- seconds the line a bolt's trunk took hangs (client/Trails' GUN_TRAILS)

local function onBolt(shooter: any, seed: any, from: any, look: any, muzzle: any, cuts: any, stood: any)
	if
		type(seed) ~= "number"
		or typeof(from) ~= "Vector3"
		or typeof(look) ~= "Vector3"
		or typeof(muzzle) ~= "Vector3"
		or typeof(cuts) ~= "buffer"
	then
		return
	end
	local t = os.clock()
	local s = state()
	local mine = shooter == player
	local start: Vector3 = muzzle
	if mine then
		start = Gun.muzzleOf(player, Bolt.Row.Id) or muzzle -- (yours: from the gun as you're holding it)
	else
		shotFx(s, muzzle, look, false)
	end
	local list = Bolt.trimmed(Bolt.tree(seed, from, look), cuts)
	-- Each branch that left: its knees as far as it got, and how far out along the bolt it starts
	-- (its parent's own start and the stretches up to the knee it leaves from).
	local limbs: { any } = {}
	local out: { [number]: number } = {}
	local ends, forks = 0, 0
	local trunkEnd: Vector3? = nil
	for i, br in list do
		local pts: { Vector3 } = br.points
		if #pts < 2 then
			continue
		end
		local gone = 0
		if br.parent > 0 then
			local parent = list[br.parent].points
			gone = out[br.parent] or 0
			for k = 2, math.min(br.knee, #parent) do
				gone += (parent[k] - parent[k - 1]).Magnitude
			end
			if forks < FORKS then
				forks += 1
				burst(s, "Spark", pts[1], 5)
			end
		else
			pts[1] = start -- (the trunk is tested from your eyes and seen from the gun)
			trunkEnd = trunkEnd or pts[#pts]
		end
		out[i] = gone
		table.insert(limbs, { pts = pts, gone = gone })
		-- (Stopped by something: sparks off it.)
		if buffer.readu16(cuts, (i - 1) * 2) ~= Bolt.Whole and ends < ENDS then
			ends += 1
			burst(s, "Spark", pts[#pts], 10)
		end
	end
	if trunkEnd then
		-- (client/Trails' GUN_TRAILS: the way its trunk went, a straight line of its green that
		-- hangs after the flash. Short-lived: it fires eight times a second.)
		Trails.shot(start, trunkEnd, C.Glow, TRAIL_LIFE)
	end
	local hold = workspace:GetAttribute("BrawlBoltHold")
	local eye = workspace:GetAttribute("BrawlBoltEye")
	local cam = workspace.CurrentCamera
	local b: any = {
		t0 = t,
		eye = if typeof(eye) == "Vector3" then eye elseif cam then cam.CFrame.Position else start,
		life = if type(hold) == "number" and hold > 0 then hold else LIFE,
		limbs = limbs,
		kinds = {},
		cfs = {},
		parts = {},
		again = false,
	}
	local n = layAll(b, b.kinds, b.cfs)
	for i = 1, n do
		local pool = s.pools[b.kinds[i]]
		local part: any = table.remove(pool.free)
		if not part and pool.made < PIECES[b.kinds[i]].cap then
			pool.made += 1
			part = newPiece(s, b.kinds[i])
		end
		b.parts[i] = part or false
		if not part then
			count.Dropped += 1
		end
	end
	move(b, b.cfs)
	table.insert(s.bolts, b)
	if type(stood) == "table" then
		for i, at in stood do
			if i > RIGS.Struck.n or typeof(at) ~= "Vector3" then
				break
			end
			burst(s, "Struck", at, 14)
			if i == 1 then
				flash(s, at, 30, 4, LIFE)
			end
		end
	end
	wake()
	local ms = (os.clock() - t) * 1000
	count.Bolts += 1
	count.Pieces += n
	count.Ms += ms
	count.Worst = math.max(count.Worst, ms)
end

-- client/Gun's hook: your click with it out, the shot already sent.
local function fired(gun: any, muzzle: Vector3, _origin: Vector3, look: Vector3, _empty: boolean)
	if not running() then
		return
	end
	shotFx(state(), muzzle, look, true)
	Gun.kick(gun)
end

function BrawlBolt.init(_ctx: any)
	if inited or not Bolt.On then
		return
	end
	inited = true
	Gun.onArsenalFor[Bolt.Row.Arsenal] = fired
	Net.Event.OnClientEvent:Connect(
		function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any, g: any)
			if kind ~= Bolt.Event then
				return
			end
			if what == "clear" then
				shut()
			elseif what == "bolt" and running() then
				local ok, err = pcall(onBolt, a, b, c, d, e, f, g)
				if not ok then
					warn("[Career BrawlBolt]", err)
				end
			end
		end
	)
	local function check()
		if not running() then
			shut()
		end
	end
	gs:GetAttributeChangedSignal("CareerBrawl"):Connect(check)
	gs:GetAttributeChangedSignal("CareerPhase"):Connect(check)
end

return BrawlBolt
