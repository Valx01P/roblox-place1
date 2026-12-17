-- ModuleScript → Client.Nights.Career.BrawlGuns
-- The town brawl's own guns on your side (the switch, the rows and every number:
-- Shared.CareerBrawlGuns; what a shot does: server Career/BrawlGuns). Inert with the switch off,
-- and nothing is made until one of them is fired in a brawl.
--   • Your click (client/Gun's Gun.onArsenalFor, after it has sent the shot): the muzzle's flash,
--     the shot's sound and the kick, at once. What flies is drawn off the server's word, yours as
--     everybody's: so a round, a shell or a bolt is seen where it truly went.
--   • The server's events (kind Shared.CareerBrawlGuns.Event; listed in server Career/BrawlGuns),
--     each weapon in its own colour (Shared's Colors), bright enough to read across town by night
--     or by day (neon parts and trails, not only light):
--       the flak cannon     red: a lit shell with a trail down its line, then its burst: smoke, a
--                           fireball, shrapnel, a shell of light out to its reach, a flash, a thump
--       the scatter gun     green: every round a streak crossing the sky at RoundSpeed (one in
--                           four of them white-hot), a spark where it struck
--       the nova            violet: a shell bursting off the shooter and a streak down every
--                           bolt's line to where the server's cast ended it
--       the seeker          cyan: an orb with a wake, turned after its target here by the server's
--                           own steering (Shared's `turn`), then its burst and an arc of lightning
--                           to each rival it jumped to
--       the napalm minigun  orange: its barrels turning (the held model's Motor6D), every round a
--                           burning streak with a tail of flame, a lick of fire where it lands;
--                           the patches it leaves and whoever it set alight burn till the server's
--                           time for them is up. With Shared's NAPALM_MG_BLASTS every round
--                           is a ball of burning napalm that bursts where it ends as the
--                           launcher's glob does (a swell of flame, fire, gobs of it thrown out,
--                           smoke, a flash), and the fire it leaves stands as wide as the
--                           launcher's patch
-- Cheap by construction: everything seen or heard is one of a fixed number of instances made once
-- and used again (CAPS below), parked far overhead between uses and moved in one
-- workspace:BulkMoveTo a frame. With every pool in use a new effect is simply not drawn. Nothing is
-- made per shot, the frame's step runs only while something is in the air or burning, and the
-- lot (the folder workspace.BrawlGunsFx) is destroyed when the brawl ends or the server says
-- "clear". The sounds are the game's own (Shared.Sounds), pitched: no new asset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local BG = require(ReplicatedStorage.Shared.CareerBrawlGuns)
local Gun = require(script.Parent.Parent.Parent.Gun)

local BrawlGuns = {}

local FOLDER = "BrawlGunsFx"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local AWAY = CFrame.new(0, 30000, 0) -- where a pooled part waits between uses
local LATE = 0.6 -- seconds past its time a shell or an orb is kept for the server's word, then dropped
local QUIET = 0.2 -- seconds after a napalm minigun's last tick that its roar stops and its barrels slow
local SPIN = 30 -- radians a second its barrels turn at, firing
local NOVA_CLEAR, NOVA_CLEAR_MINE = 3, 10 -- studs from a nova's middle that its bolts are first drawn: anybody's, yours
local NEON = Enum.Material.Neon
local C = BG.Colors
local ROW: { [string]: any } = BG.Row

-- How many of each there can be at once (four fighters firing one of these each fit inside them).
local CAPS: { [string]: number } = {
	tracer = 128, -- the scatter gun's rounds in the air
	bolt = 320, -- the nova's
	ember = 72, -- the napalm minigun's
	glob = 40, -- ...and its blasts in the air (Shared's NAPALM_MG_BLASTS)
	swell = 14, -- a blast's swell of flame
	bed = 44, -- the fire a blast leaves, the launcher's patch wide (the server keeps to 10 a fighter)
	shell = 20,
	orb = 40,
	ball = 10, -- a burst's shell of light
	light = 10,
	arc = 4,
	patch = 36, -- fire left burning (the server keeps to 8 a fighter)
	burn = 6, -- fighters alight
	roar = 5, -- napalm miniguns heard at once
}
-- The sounds: Shared.Sounds' key, how many voices take turns, the level, the pitch (low to high),
-- the clip's first seconds only (`cut`: the gun clips hold several shots), how far it carries.
local VOICES: { [string]: any } = {
	FlakFire = { sound = "PistolShot", n = 3, volume = 0.3, low = 0.62, high = 0.72, cut = 1.6, far = 260 },
	FlakBurst = { sound = "CareerBlast", n = 4, volume = 0.3, low = 1.8, high = 2.2, far = 320 },
	Scatter = { sound = "RifleShot", n = 4, volume = 0.15, low = 1.35, high = 1.5, cut = 0.3, far = 220 },
	Nova = { sound = "TeslaCrack", n = 3, volume = 0.36, low = 1.0, high = 1.2, far = 240 },
	NovaOut = { sound = "Swing", n = 3, volume = 0.26, low = 0.55, high = 0.65, far = 200 },
	SeekFire = { sound = "Swing", n = 3, volume = 0.28, low = 1.25, high = 1.45, far = 180 },
	SeekBurst = { sound = "TeslaCrack", n = 4, volume = 0.34, low = 1.9, high = 2.3, far = 240 },
	NapalmPop = { sound = "RifleShot", n = 4, volume = 0.09, low = 0.72, high = 0.82, cut = 0.3, far = 200 },
	-- (A blast's whoomph: the launcher's own, quieter, there being fourteen of them a second.)
	NapalmBurst = { sound = "Swing", n = 4, volume = 0.2, low = 0.4, high = 0.47, far = 220 },
}
-- A blast of the napalm minigun's (Shared's NAPALM_MG_BLASTS), thinned so a stream of them from
-- every fighter at once stays cheap: all of it (the swell, the gobs, the smoke) for one every
-- BLAST_FULL seconds and the fire alone for the ones between; a flash of light and a whoomph no
-- more often than BLAST_LIGHT and BLAST_HEARD; and at most BED_LIT of the fires they leave carry
-- a light of their own.
local BLAST_FULL = 0.045
local BLAST_LIGHT = 0.1
local BLAST_HEARD = 0.14
local BED_LIT = 6
local BLAST_SWELL = { 0.6, 2.5, 0.3 } -- its swell of flame: studs out at first, at the last, seconds (the launcher's)
local ROAR = { sound = "FlameLoop", volume = 0.3, speed = 0.9, far = 200 } -- (a napalm minigun firing)

local player = Players.LocalPlayer
local gs = Net.gameState()
local rng = Random.new()
local inited = false
-- Everything that's been made, while there's anything: { folder, host, pools, rigs, voices, and
-- what's in use: streaks, shells, orbs, balls, lights, arcs, patches, burns, roars, spins }. nil
-- between brawls.
local fx: any = nil
local conn: RBXScriptConnection? = nil
local spinConns: { RBXScriptConnection } = {}
local spheres: { [number]: { Vector3 } } = {}
local movedParts: { BasePart } = {}
local movedTo: { CFrame } = {}

local function running(): boolean
	return gs:GetAttribute("CareerBrawl") == true and gs:GetAttribute("CareerPhase") == "Heist"
end

-- What things are made of ------------------------------------------------------------------------

local function fade(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function blend(a: Color3, b: Color3, c: Color3?): ColorSequence
	if c then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, a),
			ColorSequenceKeypoint.new(0.4, b),
			ColorSequenceKeypoint.new(1, c),
		})
	end
	return ColorSequence.new(a, b)
end

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	p.CFrame = AWAY
	return p
end

-- A particle emitter that only ever bursts (Rate 0) unless told otherwise.
local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.LightEmission = 1
	e.LightInfluence = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function pin(s: any, name: string): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	a.Parent = s.host
	return a
end

-- A ribbon behind a part: between two marks across it.
local function trail(part: BasePart, half: number, life: number, color: ColorSequence): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, half, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -half, 0)
	a1.Parent = part
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Lifetime = life
	t.Color = color
	t.Transparency = fade(0.15, 1)
	t.WidthScale = fade(1, 0.2)
	t.LightEmission = 0.8
	t.LightInfluence = 0
	t.FaceCamera = true
	t.MinLength = 0.2
	t.Enabled = false
	t.Parent = part
	return t
end

-- Flames standing on a mark: what a patch and a fighter alight are made of.
local function flames(a: Attachment, size: number, rate: number, wide: number): ParticleEmitter
	return emitter(a, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
		Size = fade(size, size * 0.2),
		Transparency = fade(0.1, 1),
		Lifetime = NumberRange.new(0.45, 0.85),
		Speed = NumberRange.new(3, 6.5),
		SpreadAngle = Vector2.new(wide, wide),
		Acceleration = Vector3.new(0, 5, 0),
		Rotation = NumberRange.new(-20, 20),
		LightEmission = 0.9,
		Rate = rate,
		Enabled = false,
	})
end

-- Flames off the whole of a bed (a part: server/Flame's own for a patch, so a fire of the napalm
-- minigun's stands as wide as the launcher's).
local function bedFlames(part: BasePart, rate: number, size: number, life: number): ParticleEmitter
	return emitter(part, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
		Size = fade(size, size * 0.25),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.2, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(life * 0.6, life),
		Speed = NumberRange.new(2, 5),
		SpreadAngle = Vector2.new(18, 18),
		EmissionDirection = Enum.NormalId.Top,
		Acceleration = Vector3.new(0, 5, 0),
		RotSpeed = NumberRange.new(-60, 60),
		Rotation = NumberRange.new(0, 360),
		Rate = rate,
		Enabled = false,
	})
end

local FLASH_MINE, FLASH_THEIRS = fade(0.42, 0), fade(1.4, 0) -- (a muzzle's flash: yours, anybody else's)

-- The pooled things: made when there's none free, up to CAPS of each. (One with a trail is a
-- table with its `part` and `trail`; a bare streak is the part itself.)
local MAKE: { [string]: (s: any) -> any } = {}

function MAKE.tracer(s: any): any
	local p = newPart("Tracer", Vector3.new(0.22, 0.22, 8), C.Tracer, NEON)
	p.Parent = s.folder
	return p
end

function MAKE.bolt(s: any): any
	local p = newPart("Bolt", Vector3.new(0.3, 0.3, 5), C.NovaGlow:Lerp(C.Nova, 0.3), NEON)
	p.Parent = s.folder
	return p
end

function MAKE.ember(s: any): any
	local p = newPart("Ember", Vector3.new(0.46, 0.46, 3.2), C.Napalm:Lerp(C.NapalmDeep, 0.35), NEON)
	local t = trail(p, 0.4, 0.14, blend(C.Napalm, C.NapalmDeep))
	p.Parent = s.folder
	return { part = p, trail = t }
end

-- A blast of the napalm minigun's in the air (Shared's NAPALM_MG_BLASTS): a ball of burning napalm
-- wrapped in its own flames, as the launcher's glob is.
function MAKE.glob(s: any): any
	local p = newPart("Glob", Vector3.new(1.3, 1.3, 1.3), C.Napalm:Lerp(C.NapalmCore, 0.4), NEON, Enum.PartType.Ball)
	local t = trail(p, 0.62, 0.16, blend(C.NapalmCore, C.Napalm, C.NapalmDeep))
	local wrap = emitter(p, {
		Texture = FIRE,
		Color = blend(C.NapalmCore, C.Napalm),
		Size = fade(2.1, 0.7),
		Transparency = fade(0.15, 1),
		Lifetime = NumberRange.new(0.1, 0.2),
		Speed = NumberRange.new(0.5, 2),
		SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		LockedToPart = true,
		Rate = 36,
		Enabled = false,
	})
	p.Parent = s.folder
	return { part = p, trail = t, wrap = wrap }
end

-- ...its swell of flame as it bursts...
function MAKE.swell(s: any): any
	local p = newPart("Swell", Vector3.one, C.Napalm, NEON, Enum.PartType.Ball)
	p.Parent = s.folder
	return p
end

-- ...and the fire it leaves: a bed the launcher's patch wide with flames off the whole of it, a
-- few tall ones, embers, and a light over it (lit for BED_LIT of them at the most).
function MAKE.bed(s: any): any
	local p = newPart("FireBed", Vector3.new(3.2, 0.6, 3.2), Color3.new(), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	local up = Instance.new("Attachment")
	up.Position = Vector3.new(0, 2.5, 0)
	up.Parent = p
	local light = Instance.new("PointLight")
	light.Color = C.Napalm
	light.Range = 26
	light.Brightness = 1.8
	light.Shadows = false
	light.Enabled = false
	light.Parent = up
	local bed = {
		part = p,
		light = light,
		lit = false,
		fire = bedFlames(p, 24, 2.4, 1.2),
		tongues = bedFlames(p, 7, 3.6, 1.5),
		sparks = emitter(p, {
			Texture = SPARKLE,
			Color = ColorSequence.new(C.NapalmCore),
			Size = fade(0.16, 0.04),
			Lifetime = NumberRange.new(1.2, 2.4),
			Speed = NumberRange.new(3, 7),
			SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Top,
			Acceleration = Vector3.new(0, 2, 0),
			Drag = 1,
			Rate = 4,
			Enabled = false,
		}),
	}
	p.Parent = s.folder
	return bed
end

function MAKE.shell(s: any): any
	local p = newPart("Shell", Vector3.new(0.7, 0.7, 0.7), C.Flak, NEON, Enum.PartType.Ball)
	local t = trail(p, 0.32, 0.22, blend(C.FlakCore, C.Flak, Color3.fromRGB(110, 100, 96)))
	p.Parent = s.folder
	return { part = p, trail = t }
end

function MAKE.orb(s: any): any
	local p = newPart("Orb", Vector3.new(1.6, 1.6, 1.6), C.Seeker, NEON, Enum.PartType.Ball)
	local t = trail(p, 0.65, 0.4, blend(C.SeekerCore, C.Seeker))
	local wake = emitter(p, {
		Texture = SPARKLE,
		Color = ColorSequence.new(C.SeekerCore),
		Size = fade(0.6, 0),
		Lifetime = NumberRange.new(0.25, 0.45),
		Speed = NumberRange.new(0, 1.5),
		SpreadAngle = Vector2.new(180, 180),
		Rate = 26,
		Enabled = false,
	})
	p.Parent = s.folder
	return { part = p, trail = t, wake = wake }
end

function MAKE.ball(s: any): any
	local p = newPart("Burst", Vector3.one, C.Flak, Enum.Material.ForceField, Enum.PartType.Ball)
	p.Parent = s.folder
	return p
end

function MAKE.light(s: any): any
	local a = pin(s, "Flash")
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Enabled = false
	light.Parent = a
	return { att = a, light = light }
end

-- A bolt of lightning in six corners: a core and a glow between each two.
function MAKE.arc(s: any): any
	local atts: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, 6 do
		atts[i] = pin(s, "Arc")
	end
	for i = 1, 5 do
		for _, wide in { false, true } do
			local b = Instance.new("Beam")
			b.Attachment0 = atts[i]
			b.Attachment1 = atts[i + 1]
			b.Color = ColorSequence.new(if wide then C.Seeker else C.SeekerCore)
			b.Width0 = if wide then 1.2 else 0.28
			b.Width1 = b.Width0
			b.Transparency = NumberSequence.new(if wide then 0.7 else 0)
			b.LightEmission = 1
			b.LightInfluence = 0
			b.Brightness = 3
			b.FaceCamera = true
			b.Segments = 1
			b.Enabled = false
			b.Parent = s.host
			table.insert(beams, b)
		end
	end
	return { atts = atts, beams = beams }
end

-- A patch of fire: flames on a mark, and embers off them.
function MAKE.patch(s: any): any
	local a = pin(s, "Patch")
	return {
		att = a,
		fire = flames(a, 2.6, 20, 22),
		sparks = emitter(a, {
			Texture = SPARKLE,
			Color = ColorSequence.new(C.NapalmCore),
			Size = fade(0.22, 0),
			Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(4, 9),
			SpreadAngle = Vector2.new(35, 35),
			Acceleration = Vector3.new(0, 3, 0),
			Drag = 1,
			Rate = 6,
			Enabled = false,
		}),
	}
end

-- A fighter alight: flames that go where they go.
function MAKE.burn(s: any): any
	local a = pin(s, "Alight")
	return { att = a, fire = flames(a, 2.2, 30, 70) }
end

-- A napalm minigun's roar while it fires.
function MAKE.roar(s: any): any
	local id = Sounds[ROAR.sound]
	local a = pin(s, "Roar")
	local snd = Instance.new("Sound")
	snd.Name = "Roar"
	snd.SoundId = if typeof(id) == "string" then id else ""
	snd.Looped = true
	snd.Volume = ROAR.volume
	snd.PlaybackSpeed = ROAR.speed
	snd.RollOffMode = Enum.RollOffMode.InverseTapered
	snd.RollOffMinDistance = 12
	snd.RollOffMaxDistance = ROAR.far
	snd.Parent = a
	return { att = a, sound = snd }
end

-- What only ever bursts where it's put: a few of each, used in turn.
local RIGS: { [string]: { n: number, make: (s: any) -> any } } = {
	Muzzle = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "Muzzle")
			return {
				att = a,
				flash = emitter(a, {
					Texture = SPARKLE,
					Size = fade(1.4, 0),
					Lifetime = NumberRange.new(0.04, 0.1),
					Speed = NumberRange.new(8, 22),
					SpreadAngle = Vector2.new(24, 24),
				}),
			}
		end,
	},
	Spark = {
		n = 10,
		make = function(s: any): any
			local a = pin(s, "Spark")
			return {
				att = a,
				sparks = emitter(a, {
					Texture = SPARKLE,
					Size = fade(0.55, 0),
					Lifetime = NumberRange.new(0.12, 0.3),
					Speed = NumberRange.new(8, 22),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 4,
				}),
			}
		end,
	},
	-- (A lick of fire where a napalm round lands.)
	Lick = {
		n = 8,
		make = function(s: any): any
			local a = pin(s, "Lick")
			return {
				att = a,
				fire = emitter(a, {
					Texture = FIRE,
					Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
					Size = fade(1.9, 0.3),
					Transparency = fade(0.1, 1),
					Lifetime = NumberRange.new(0.18, 0.36),
					Speed = NumberRange.new(4, 12),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
					LightEmission = 0.9,
				}),
			}
		end,
	},
	-- (A blast of the napalm minigun's going off, Shared's NAPALM_MG_BLASTS: the launcher's burst.)
	Blast = {
		n = 12,
		make = function(s: any): any
			local a = pin(s, "NapalmBlast")
			return {
				att = a,
				fire = emitter(a, {
					Texture = FIRE,
					Color = blend(C.NapalmCore, C.Napalm, C.NapalmDeep),
					Size = fade(2.6, 0.5),
					Transparency = fade(0.05, 1),
					Lifetime = NumberRange.new(0.3, 0.7),
					Speed = NumberRange.new(5, 12),
					SpreadAngle = Vector2.new(75, 75),
					Acceleration = Vector3.new(0, 9, 0),
					Drag = 2.5,
					RotSpeed = NumberRange.new(-120, 120),
					Rotation = NumberRange.new(0, 360),
				}),
				-- (Burning gobs of it thrown out, falling back.)
				gobs = emitter(a, {
					Texture = FIRE,
					Color = blend(C.Napalm, C.NapalmDeep),
					Size = fade(0.8, 0.3),
					Transparency = fade(0.1, 0.9),
					Lifetime = NumberRange.new(0.6, 1.1),
					Speed = NumberRange.new(12, 22),
					SpreadAngle = Vector2.new(60, 60),
					Acceleration = Vector3.new(0, -workspace.Gravity * 0.35, 0),
					Drag = 0.6,
				}),
				smoke = emitter(a, {
					Texture = SMOKE,
					Color = ColorSequence.new(Color3.fromRGB(44, 40, 38)),
					Size = fade(1.5, 5.5),
					Transparency = fade(0.45, 1),
					Lifetime = NumberRange.new(1.2, 2.2),
					Speed = NumberRange.new(1.5, 4),
					SpreadAngle = Vector2.new(50, 50),
					Acceleration = Vector3.new(0, 3, 0),
					Drag = 1.2,
					LightEmission = 0,
					LightInfluence = 1,
				}),
			}
		end,
	},
	Flak = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "FlakBurst")
			return {
				att = a,
				smoke = emitter(a, {
					Texture = SMOKE,
					Color = blend(Color3.fromRGB(150, 140, 136), Color3.fromRGB(64, 60, 60)),
					Size = fade(3, 8.5),
					Transparency = fade(0.3, 1),
					Lifetime = NumberRange.new(0.7, 1.3),
					Speed = NumberRange.new(3, 9),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 2,
					Rotation = NumberRange.new(0, 360),
					RotSpeed = NumberRange.new(-40, 40),
					LightEmission = 0.15,
					LightInfluence = 0.25,
				}),
				fire = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.FlakCore, C.Flak),
					Size = fade(5.5, 1),
					Lifetime = NumberRange.new(0.12, 0.22),
					Speed = NumberRange.new(2, 9),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
				}),
				shrapnel = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.FlakCore, C.Flak),
					Size = fade(0.45, 0),
					Lifetime = NumberRange.new(0.35, 0.7),
					Speed = NumberRange.new(35, 70),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 2.5,
					Acceleration = Vector3.new(0, -30, 0),
				}),
			}
		end,
	},
	Seek = {
		n = 6,
		make = function(s: any): any
			local a = pin(s, "SeekBurst")
			return {
				att = a,
				ring = emitter(a, {
					Texture = SPARKLE,
					Color = blend(C.SeekerCore, C.Seeker),
					Size = fade(0.85, 0),
					Lifetime = NumberRange.new(0.25, 0.5),
					Speed = NumberRange.new(14, 26),
					SpreadAngle = Vector2.new(180, 180),
					Drag = 3,
				}),
				core = emitter(a, {
					Texture = SPARKLE,
					Color = ColorSequence.new(C.SeekerCore),
					Size = fade(4.5, 0),
					Lifetime = NumberRange.new(0.1, 0.18),
					Speed = NumberRange.new(0, 2),
					SpreadAngle = Vector2.new(180, 180),
					Rotation = NumberRange.new(0, 360),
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
	-- (Everything that isn't a part of its own hangs off this one: marks set by WorldPosition.)
	local host = newPart("Host", Vector3.one, Color3.new(), Enum.Material.SmoothPlastic)
	host.Transparency = 1
	host.CFrame = CFrame.identity
	host.Parent = folder
	fx = {
		folder = folder,
		host = host,
		pools = {},
		rigs = {},
		voices = {},
		streaks = {},
		shells = {},
		orbs = {},
		balls = {},
		lights = {},
		arcs = {},
		patches = {}, -- the server's id → { patch, untilT }
		burns = {}, -- a fighter's root → { burn, untilT }
		roars = {}, -- a shooter (or "nobody") → { roar, last }
		spins = {}, -- a shooter → { motor, angle, speed, last }
		tracers = 0,
		lit = 0, -- (how many of the napalm minigun's fires carry a light: BED_LIT at the most)
		blastAt = -1, -- (when a blast last got all of its look, its light, its sound)
		blastLit = -1,
		blastHeard = -1,
	}
	return fx
end

-- Everything gone: the brawl's over (or the server dropped what was in the air).
local function shut()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	for _, c in spinConns do
		c:Disconnect()
	end
	table.clear(spinConns)
	local s = fx
	fx = nil
	if s then
		s.folder:Destroy()
	end
end

local function take(s: any, name: string): any?
	local pool = s.pools[name]
	if not pool then
		pool = { free = {}, made = 0 }
		s.pools[name] = pool
	end
	local n = #pool.free
	if n > 0 then
		local x = pool.free[n]
		pool.free[n] = nil
		return x
	end
	if pool.made >= CAPS[name] then
		return nil
	end
	pool.made += 1
	return MAKE[name](s)
end

local function give(s: any, name: string, x: any)
	table.insert(s.pools[name].free, x)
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

-- A frame facing down `dir`, at the origin (add a point to put it there).
local function facing(dir: Vector3): CFrame
	return CFrame.lookAt(Vector3.zero, dir, if math.abs(dir.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
end

-- Effects ----------------------------------------------------------------------------------------

local step: (dt: number) -> ()

local function wake()
	if not conn then
		conn = RunService.RenderStepped:Connect(function(dt)
			step(dt)
		end)
	end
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
		snd.RollOffMinDistance = 14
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

local function spark(s: any, at: Vector3, color: Color3, n: number)
	local r = rig(s, "Spark")
	r.att.WorldPosition = at
	r.sparks.Color = ColorSequence.new(color)
	r.sparks:Emit(n)
end

local function flash(s: any, at: Vector3, color: Color3, range: number, bright: number, life: number)
	local l = take(s, "light")
	if not l then
		return
	end
	l.att.WorldPosition = at
	l.light.Color = color
	l.light.Range = range
	l.light.Brightness = bright
	l.light.Enabled = true
	table.insert(s.lights, { rig = l, t0 = os.clock(), life = life, bright = bright })
	wake()
end

-- A shell of light out from `at`: `r0` studs to `r1` over `life`, fading as it goes.
-- (`pool`, `clear`: which pooled ball and how clear it is at first: a burst's shell of light, or
-- "swell", a napalm blast's swell of flame.)
local function ball(
	s: any,
	at: Vector3,
	color: Color3,
	r0: number,
	r1: number,
	life: number,
	pool: string?,
	clear: number?
)
	local from = pool or "ball"
	local p = take(s, from)
	if not p then
		return
	end
	local c0 = clear or 0.1
	p.Color = color
	p.Size = Vector3.one * (r0 * 2)
	p.Transparency = c0
	p.CFrame = CFrame.new(at)
	table.insert(s.balls, { part = p, t0 = os.clock(), life = life, r0 = r0, r1 = r1, pool = from, clear = c0 })
	wake()
end

-- The corners of arc `a` laid from `from` to `to`, each off the line a little.
local function lay(a: any, from: Vector3, to: Vector3)
	local d = to - from
	local len = d.Magnitude
	local dir = if len > 0.01 then d / len else Vector3.yAxis
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local up = side:Cross(dir).Unit
	local n = #a.atts
	for i, att in a.atts do
		local p = from + d * ((i - 1) / (n - 1))
		if i > 1 and i < n then
			local turn = rng:NextNumber(0, math.pi * 2)
			p += (side * math.cos(turn) + up * math.sin(turn)) * rng:NextNumber(0.3, 1) * math.min(len * 0.08, 3)
		end
		att.WorldPosition = p
	end
end

local function arc(s: any, from: Vector3, to: Vector3)
	local a = take(s, "arc")
	if not a then
		return
	end
	lay(a, from, to)
	for _, b in a.beams do
		b.Enabled = true
	end
	table.insert(s.arcs, { arc = a, t0 = os.clock(), life = 0.2, from = from, to = to, again = false })
	wake()
end

-- A streak from `from` down `dir` for `len` studs at `speed`: one of `pool`'s (`tail` studs
-- long), parked again when its head gets there. `land(s, at)`: what it does where it ends.
local function streak(
	s: any,
	pool: string,
	from: Vector3,
	dir: Vector3,
	len: number,
	speed: number,
	tail: number,
	land: ((s: any, at: Vector3) -> ())?
): BasePart?
	local item = take(s, pool)
	if not item then
		return nil
	end
	local part: BasePart = if typeof(item) == "Instance" then item else item.part
	local rot = facing(dir)
	if typeof(item) ~= "Instance" then
		part.CFrame = rot + from
		item.trail:Clear()
		item.trail.Enabled = true
		if item.wrap then
			item.wrap.Enabled = true
		end
	end
	table.insert(s.streaks, {
		item = item,
		part = part,
		pool = pool,
		from = from,
		dir = dir,
		rot = rot,
		len = len,
		t0 = os.clock(),
		speed = speed,
		tail = tail,
		land = land,
	})
	return part
end

-- A napalm minigun firing at `at`: its roar kept going, and (a player's) its barrels turning.
local function roar(s: any, shooter: any, at: Vector3)
	local key = if typeof(shooter) == "Instance" then shooter else "nobody"
	local now = os.clock()
	local k = s.roars[key]
	if not k then
		local r = take(s, "roar")
		if r then
			k = { roar = r }
			s.roars[key] = k
		end
	end
	if k then
		k.last = now
		k.roar.att.WorldPosition = at
		if not k.roar.sound.IsPlaying then
			k.roar.sound:Play()
		end
	end
	local c = if typeof(shooter) == "Instance" and shooter:IsA("Player") then shooter.Character else nil
	local held = c and c:FindFirstChild("Held" .. ROW.BrawlNapalm.Id)
	local motor = held and held:FindFirstChild(BG.Spin, true)
	if motor and motor:IsA("Motor6D") then
		local spin = s.spins[shooter]
		if not spin then
			spin = { angle = 0, speed = 0 }
			s.spins[shooter] = spin
		end
		spin.motor = motor
		spin.last = now
		if #spinConns == 0 then
			-- (A Motor6D's Transform only counts set before physics, and is set again after it over
			-- whatever else posed the body this frame: client Career/Packs' rotor.)
			table.insert(
				spinConns,
				RunService.Stepped:Connect(function(_, dt)
					local live = fx
					local t = os.clock()
					for who, k2 in if live then live.spins else {} do
						local want = if t - k2.last < QUIET then SPIN else 0
						k2.speed += (want - k2.speed) * math.min(1, dt * 6)
						if not k2.motor.Parent or (want == 0 and k2.speed < 0.4) then
							live.spins[who] = nil
						else
							k2.angle = (k2.angle + k2.speed * dt) % (math.pi * 2)
							k2.motor.Transform = CFrame.Angles(k2.angle, 0, 0)
						end
					end
					if not live or not next(live.spins) then
						for _, c2 in spinConns do
							c2:Disconnect()
						end
						table.clear(spinConns)
					end
				end)
			)
			table.insert(
				spinConns,
				RunService.Heartbeat:Connect(function()
					for _, k2 in if fx then fx.spins else {} do
						if k2.motor.Parent then
							k2.motor.Transform = CFrame.Angles(k2.angle, 0, 0)
						end
					end
				end)
			)
		end
	end
	wake()
end

-- A shot leaving a muzzle at `at` down `dir`: its flash and its sound (your own: on the click;
-- anybody else's: when the server says).
local function shotFx(s: any, id: string, at: Vector3, dir: Vector3, shooter: any)
	local color, n, range, bright, life = C.Tracer, 5, 10, 2.5, 0.05
	if id == "BrawlFlak" then
		color, n, range, bright, life = C.Flak, 9, 16, 4, 0.08
		sound(s, "FlakFire", at)
	elseif id == "BrawlScatter" then
		sound(s, "Scatter", at)
	elseif id == "BrawlNova" then
		color, n, range, bright, life = C.NovaGlow, 8, 14, 3, 0.1
		sound(s, "Nova", at)
		sound(s, "NovaOut", at)
	elseif id == "BrawlSeeker" then
		color, n, range, bright, life = C.Seeker, 7, 12, 3, 0.08
		sound(s, "SeekFire", at)
	elseif id == "BrawlNapalm" then
		color, n, range, bright, life = C.Napalm, 5, 12, 3, 0.05
		sound(s, "NapalmPop", at)
		roar(s, shooter, at)
	end
	local r = rig(s, "Muzzle")
	-- (An attachment's emitter throws along its +Y: turned down the barrel.)
	r.att.WorldCFrame = (facing(dir) + at) * CFrame.Angles(-math.pi / 2, 0, 0)
	r.flash.Color = ColorSequence.new(color)
	-- (Your own is a couple of studs from your eye: small, or it hides who you're aiming at.)
	local mine = shooter == player
	r.flash.Size = if mine then FLASH_MINE else FLASH_THEIRS
	r.flash:Emit(if mine then math.min(n, 3) else n)
	flash(s, at, color, range, bright, life)
end

local function endShell(s: any, id: number)
	local k = s.shells[id]
	if k then
		s.shells[id] = nil
		k.shell.trail.Enabled = false
		k.shell.part.CFrame = AWAY
		give(s, "shell", k.shell)
	end
end

local function endOrb(s: any, id: number)
	local k = s.orbs[id]
	if k then
		s.orbs[id] = nil
		k.orb.trail.Enabled = false
		k.orb.wake.Enabled = false
		k.orb.part.CFrame = AWAY
		give(s, "orb", k.orb)
	end
end

local function endPatch(s: any, id: number)
	local k = s.patches[id]
	if k then
		s.patches[id] = nil
		k.patch.fire.Enabled = false
		k.patch.sparks.Enabled = false
		if k.pool == "bed" then
			-- (A blast's fire, Shared's NAPALM_MG_BLASTS: its flames die away where they stand, and
			-- the bed is taken up once they have.)
			local bed = k.patch
			bed.tongues.Enabled = false
			if bed.lit then
				bed.lit = false
				bed.light.Enabled = false
				s.lit -= 1
			end
			local folder = s.folder
			task.delay(1.6, function()
				if fx == s and folder.Parent then
					bed.part.CFrame = AWAY
					give(s, "bed", bed)
				end
			end)
			return
		end
		give(s, "patch", k.patch)
	end
end

local function endBurn(s: any, root: any)
	local k = s.burns[root]
	if k then
		s.burns[root] = nil
		k.burn.fire.Enabled = false
		give(s, "burn", k.burn)
	end
end

-- Every frame, while there's anything -------------------------------------------------------------

function step(dt: number)
	local s = fx
	if not s then
		return
	end
	local now = os.clock()
	local n = 0
	table.clear(movedParts)
	table.clear(movedTo)
	local streaks = s.streaks
	for i = #streaks, 1, -1 do
		local k = streaks[i]
		local head = (now - k.t0) * k.speed
		n += 1
		movedParts[n] = k.part
		if head >= k.len then
			movedTo[n] = AWAY
			if k.item ~= k.part then
				k.item.trail.Enabled = false
				if k.item.wrap then
					k.item.wrap.Enabled = false
				end
			end
			give(s, k.pool, k.item)
			if k.land then
				k.land(s, k.from + k.dir * k.len)
			end
			streaks[i] = streaks[#streaks]
			streaks[#streaks] = nil
		else
			-- (its middle: half its length behind its head, and never behind where it left from)
			movedTo[n] = k.rot + (k.from + k.dir * math.max(head - k.tail * 0.5, math.min(k.tail, k.len) * 0.5))
		end
	end
	for id, k in s.shells do
		local t = now - k.t0
		if t > k.life + LATE then
			endShell(s, id)
		else
			n += 1
			movedParts[n] = k.shell.part
			movedTo[n] = CFrame.new(k.from + k.vel * math.min(t, k.life))
		end
	end
	for id, k in s.orbs do
		if now - k.t0 > k.life + LATE then
			endOrb(s, id)
		else
			local target: BasePart? = k.target
			if target and target.Parent then
				local want = target.Position - k.pos
				if want.Magnitude > 0.5 then
					k.dir = BG.turn(k.dir, want.Unit, k.turn * dt)
				end
			end
			if now - k.t0 < k.life then
				k.pos += k.dir * (k.speed * dt)
			end
			n += 1
			movedParts[n] = k.orb.part
			movedTo[n] = CFrame.new(k.pos)
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(movedParts, movedTo, Enum.BulkMoveMode.FireCFrameChanged)
	end
	local balls = s.balls
	for i = #balls, 1, -1 do
		local k = balls[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.part.CFrame = AWAY
			give(s, k.pool, k.part)
			balls[i] = balls[#balls]
			balls[#balls] = nil
		else
			local r = k.r0 + (k.r1 - k.r0) * (1 - (1 - a) * (1 - a))
			k.part.Size = Vector3.one * (r * 2)
			k.part.Transparency = k.clear + (1 - k.clear) * a
		end
	end
	local lights = s.lights
	for i = #lights, 1, -1 do
		local k = lights[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			k.rig.light.Enabled = false
			give(s, "light", k.rig)
			lights[i] = lights[#lights]
			lights[#lights] = nil
		else
			k.rig.light.Brightness = k.bright * (1 - a)
		end
	end
	local arcs = s.arcs
	for i = #arcs, 1, -1 do
		local k = arcs[i]
		local a = (now - k.t0) / k.life
		if a >= 1 then
			for _, b in k.arc.beams do
				b.Enabled = false
			end
			give(s, "arc", k.arc)
			arcs[i] = arcs[#arcs]
			arcs[#arcs] = nil
		elseif a >= 0.5 and not k.again then
			k.again = true
			lay(k.arc, k.from, k.to) -- (struck again along a new path: lightning's flicker)
		end
	end
	for id, k in s.patches do
		if now >= k.untilT then
			endPatch(s, id)
		end
	end
	for root, k in s.burns do
		if now >= k.untilT or not root.Parent then
			endBurn(s, root)
		else
			k.burn.att.WorldPosition = root.Position
		end
	end
	local loud = false
	for _, k in s.roars do
		if k.roar.sound.IsPlaying then
			if now - k.last > QUIET then
				k.roar.sound:Stop()
			else
				loud = true
			end
		end
	end
	if
		conn
		and not loud
		and #streaks == 0
		and #balls == 0
		and #lights == 0
		and #arcs == 0
		and not next(s.shells)
		and not next(s.orbs)
		and not next(s.patches)
		and not next(s.burns)
	then
		conn:Disconnect()
		conn = nil
	end
end

-- The server's word ------------------------------------------------------------------------------

local function isPart(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("BasePart")
end

local function onFlak(id: any, shooter: any, from: any, vel: any, life: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" or type(life) ~= "number" then
		return
	end
	local s = state()
	if shooter ~= player and vel.Magnitude > 1 then
		shotFx(s, "BrawlFlak", from, vel.Unit, shooter)
	end
	endShell(s, id)
	local shell = take(s, "shell")
	if not shell then
		return
	end
	shell.part.CFrame = CFrame.new(from)
	shell.trail:Clear()
	shell.trail.Enabled = true
	s.shells[id] = { shell = shell, from = from, vel = vel, t0 = os.clock(), life = life }
	wake()
end

local function onFlakEnd(id: any, at: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	endShell(s, id)
	local row = ROW.BrawlFlak
	local r = rig(s, "Flak")
	r.att.WorldPosition = at
	r.smoke:Emit(6)
	r.fire:Emit(5)
	r.shrapnel:Emit(18)
	ball(s, at, C.Flak, 1.5, row.Radius * 0.85, 0.26)
	flash(s, at, C.Flak, 36, 6, 0.22)
	sound(s, "FlakBurst", at)
end

-- Where a round of the scatter gun's ended: a spark, hot if it was on someone.
local function sparkBody(s: any, at: Vector3)
	spark(s, at, C.TracerHot, 6)
end

local function sparkWall(s: any, at: Vector3)
	spark(s, at, C.Tracer, 4)
end

-- ...and one of the napalm minigun's: a lick of fire.
local function lick(s: any, at: Vector3)
	local r = rig(s, "Lick")
	r.att.WorldPosition = at
	r.fire:Emit(4)
end

-- ...or, with Shared's NAPALM_MG_BLASTS, a blast going off as the launcher's glob does: a swell
-- of flame, fire, gobs of it thrown out and smoke, a flash and a whoomph (thinned: BLAST_FULL).
local function burstAt(s: any, at: Vector3)
	local now = os.clock()
	local r = rig(s, "Blast")
	r.att.WorldPosition = at
	if now - s.blastAt < BLAST_FULL then
		r.fire:Emit(5)
		return
	end
	s.blastAt = now
	r.fire:Emit(10)
	r.gobs:Emit(5)
	r.smoke:Emit(2)
	ball(s, at, C.Napalm, BLAST_SWELL[1], BLAST_SWELL[2], BLAST_SWELL[3], "swell", 0.3)
	if now - s.blastLit >= BLAST_LIGHT then
		s.blastLit = now
		flash(s, at, C.Napalm, 26, 4, 0.35)
	end
	if now - s.blastHeard >= BLAST_HEARD then
		s.blastHeard = now
		sound(s, "NapalmBurst", at)
	end
end

-- Rounds drawn from a muzzle to where each ended (the scatter gun's, the napalm minigun's).
local function onRounds(id: string, pool: string, tail: number, shooter: any, muzzle: any, ends: any, bodies: any)
	if typeof(muzzle) ~= "Vector3" or type(ends) ~= "table" then
		return
	end
	local s = state()
	local row = ROW[id]
	local from = muzzle
	if shooter == player then
		from = Gun.muzzleOf(player, id) or muzzle -- (yours: from the gun as you're holding it)
	end
	local flesh = if type(bodies) == "number" then bodies else 0
	local fiery = id == "BrawlNapalm"
	local first: Vector3? = nil
	for i, to in ends do
		if i > 16 or typeof(to) ~= "Vector3" then
			break
		end
		local d = to - from
		local len = d.Magnitude
		if len > 2 then
			local dir = d / len
			first = first or dir
			local land = nil
			if fiery then
				land = if len >= row.Range - 3 then nil elseif row.Blast then burstAt else lick
			elseif bit32.btest(flesh, bit32.lshift(1, i - 1)) then
				land = sparkBody
			elseif len < row.Range - 3 then
				land = sparkWall
			end
			local p = streak(s, pool, from, dir, len, row.RoundSpeed, tail, land)
			if not p then
				break
			end
			if not fiery then
				s.tracers += 1
				p.Color = if s.tracers % 4 == 0 then C.TracerHot else C.Tracer
			end
		end
	end
	if shooter ~= player and first then
		shotFx(s, id, from, first, shooter)
	end
	wake()
end

local function onNova(shooter: any, centre: any, turn: any, lens: any)
	local row = ROW.BrawlNova
	local n = row.Bolts
	if typeof(centre) ~= "Vector3" or typeof(turn) ~= "CFrame" or typeof(lens) ~= "buffer" or buffer.len(lens) < n then
		return
	end
	local s = state()
	-- (Your own leaves from the middle of you, where your eye is: its bolts are first drawn well
	-- clear of your head and it has no shell of light, or every nova would white out your view.)
	local mine = shooter == player
	local clear = if mine then NOVA_CLEAR_MINE else NOVA_CLEAR
	if mine then
		flash(s, centre, C.NovaGlow, 20, 2, 0.2)
	else
		shotFx(s, row.Id, centre, Vector3.yAxis, shooter)
		ball(s, centre, C.NovaGlow, 1, 11, 0.3)
		flash(s, centre, C.NovaGlow, 32, 5, 0.25)
	end
	local lines = spheres[n]
	if not lines then
		lines = BG.sphere(n)
		spheres[n] = lines
	end
	local sparks = 0
	local function wall(s2: any, at: Vector3)
		spark(s2, at, C.NovaGlow, 5)
	end
	for i = 1, n do
		local len = buffer.readu8(lens, i - 1) / 2
		if len > clear + 2 then
			-- (One that stopped on a wall sparks there: ten of them at the most.)
			local land = nil
			if len < row.Reach - 1 and sparks < 10 then
				sparks += 1
				land = wall
			end
			local dir = turn:VectorToWorldSpace(lines[i])
			if not streak(s, "bolt", centre + dir * clear, dir, len - clear, row.Speed, 5, land) then
				break
			end
		end
	end
	wake()
end

local function onSeek(id: any, shooter: any, from: any, way: any, life: any, target: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(way) ~= "Vector3" or type(life) ~= "number" then
		return
	end
	local s = state()
	local row = ROW.BrawlSeeker
	if shooter ~= player then
		shotFx(s, row.Id, from, way, shooter)
	end
	endOrb(s, id)
	local orb = take(s, "orb")
	if not orb then
		return
	end
	orb.part.CFrame = CFrame.new(from)
	orb.trail:Clear()
	orb.trail.Enabled = true
	orb.wake.Enabled = true
	s.orbs[id] = {
		orb = orb,
		pos = from,
		dir = way,
		t0 = os.clock(),
		life = life,
		speed = row.Speed,
		turn = math.rad(row.Turn),
		target = if isPart(target) then target else nil,
	}
	wake()
end

local function onSeekAim(id: any, at: any, _way: any, target: any)
	local s = fx
	local k = s and s.orbs[id]
	if k then
		k.target = if isPart(target) then target else nil
		if typeof(at) == "Vector3" then
			k.pos = k.pos:Lerp(at, 0.35) -- (towards where the server has it, gently)
		end
	end
end

local function onSeekEnd(id: any, at: any, arcs: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" then
		return
	end
	local s = state()
	endOrb(s, id)
	local row = ROW.BrawlSeeker
	local r = rig(s, "Seek")
	r.att.WorldPosition = at
	r.ring:Emit(18)
	r.core:Emit(3)
	ball(s, at, C.Seeker, 1, row.Radius, 0.24)
	flash(s, at, C.Seeker, 26, 5, 0.2)
	sound(s, "SeekBurst", at)
	if type(arcs) == "table" then
		for i, to in arcs do
			if i > CAPS.arc or typeof(to) ~= "Vector3" then
				break
			end
			arc(s, at, to)
			spark(s, to, C.Seeker, 10)
		end
	end
end

local function onPatch(id: any, at: any, seconds: any)
	if type(id) ~= "number" or typeof(at) ~= "Vector3" or type(seconds) ~= "number" then
		return
	end
	local s = state()
	local k = s.patches[id]
	if not k and ROW.BrawlNapalm.Blast then
		-- (A blast's fire, Shared's NAPALM_MG_BLASTS: a bed the launcher's patch wide.)
		local bed = take(s, "bed")
		if not bed then
			return
		end
		bed.part.CFrame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
		bed.fire.Enabled = true
		bed.tongues.Enabled = true
		bed.sparks.Enabled = true
		if s.lit < BED_LIT then
			s.lit += 1
			bed.lit = true
			bed.light.Enabled = true
		end
		k = { patch = bed, pool = "bed" }
		s.patches[id] = k
	elseif not k then
		local p = take(s, "patch")
		if not p then
			return
		end
		p.att.WorldPosition = at
		p.fire.Enabled = true
		p.sparks.Enabled = true
		k = { patch = p }
		s.patches[id] = k
	end
	k.untilT = os.clock() + seconds
	wake()
end

local function onAlight(root: any, seconds: any)
	if not isPart(root) or type(seconds) ~= "number" then
		return
	end
	local s = state()
	local k = s.burns[root]
	if not k then
		local b = take(s, "burn")
		if not b then
			return
		end
		b.att.WorldPosition = root.Position
		b.fire.Enabled = true
		k = { burn = b }
		s.burns[root] = k
	end
	k.untilT = os.clock() + seconds
	wake()
end

-- client/Gun's hook: your click with one of these out, the shot already sent.
local function fired(gun: any, muzzle: Vector3, _origin: Vector3, look: Vector3, _empty: boolean)
	if not running() then
		return
	end
	shotFx(state(), gun.Id, muzzle, look, player)
	Gun.kick(gun)
end

function BrawlGuns.init(_ctx: any)
	if inited or not BG.On then
		return
	end
	inited = true
	for _, row in BG.Rows do
		Gun.onArsenalFor[row.Arsenal] = fired
	end
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if kind ~= BG.Event then
			return
		end
		if what == "clear" then
			shut()
			return
		elseif not running() then
			return -- (a word that came in after the brawl ended: nothing's drawn for it)
		end
		if what == "flak" then
			onFlak(a, b, c, d, e)
		elseif what == "flakEnd" then
			onFlakEnd(a, b)
		elseif what == "scatter" then
			onRounds("BrawlScatter", "tracer", 8, a, b, c, d)
		elseif what == "napalm" then
			if ROW.BrawlNapalm.Blast then
				onRounds("BrawlNapalm", "glob", 1.3, a, b, c, d) -- (Shared's NAPALM_MG_BLASTS)
			else
				onRounds("BrawlNapalm", "ember", 3.2, a, b, c, d)
			end
		elseif what == "nova" then
			onNova(a, b, c, d)
		elseif what == "spark" then
			if typeof(a) == "Vector3" then
				spark(state(), a, C.Nova, 12)
			end
		elseif what == "seek" then
			onSeek(a, b, c, d, e, f)
		elseif what == "seekAim" then
			onSeekAim(a, b, c, d)
		elseif what == "seekEnd" then
			onSeekEnd(a, b, c)
		elseif what == "patch" then
			onPatch(a, b, c)
		elseif what == "patchEnd" then
			if fx and type(a) == "number" then
				endPatch(fx, a)
			end
		elseif what == "alight" then
			onAlight(a, b)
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

return BrawlGuns
