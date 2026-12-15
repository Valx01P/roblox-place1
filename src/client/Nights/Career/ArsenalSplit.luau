-- ModuleScript → Client.Nights.Career.ArsenalSplit
-- The arsenal's shots breaking up, drawn (server Career/ArsenalSplit; the switch and every number:
-- ARSENAL_SPLIT and ARSENAL_SPLITS in Shared.Nights.Career). 2026-12-14, the owner: "also it'd be
-- cool of the plasma guns when shot split into smaller parts or something crazy, or lasers split
-- into multiple other beams". The parent shot is drawn where it always was (client Career/Energy
-- and Career/Cops); only what it breaks into is drawn here, in the parent's own colours so it
-- reads as the same shot going on:
--   "CareerArsenal", "rays", froms, tos, hits, hues   beams off a spot where a laser's bolt or a
--       prism's ray landed: a flash and a few sparks at the spot, then each beam thin and bright
--       from it, gone in an eighth of a second, a hot point where it ends (bigger on someone).
--       hues: 0 the laser guns' red (the server's PoliceLaserColor), 1 to 6 a prism ray's own
--       colour, 7 the prism's beam's
--   "CareerArsenal", "shot", id, from, vel, gravity, life, look   something thrown out of a
--       plasma blast, flown here along the path the server gave: "shard" (a caster bolt's: a
--       small green bolt and its tail), "bomblet" (the bomb's: a lit green ball, sparks off it),
--       "charge" (the plasma grenade's)
--   "CareerEnergy", "shotEnd", id     ...and where the server ended it (its stepper ends
--       everything that flies on that one event; Career/Energy drops the ids that aren't its own)
--   "CareerArsenal", "burst", at, radius   a shard's burst: a small green shell, sparks, a tick
-- (A bomblet's and a charge's blast are the plasma grenade's own burst: Career/Energy's "plasma".)
--
-- (The laser auto rifle's and the laser minigun's fragments are switched off, SPLIT_LASERS, the
-- owner: "those shouldnt split on impact": the "rays" that come now are the prism's.)
-- The laser guns put out fifteen and forty bolts a second, so nothing here is made per beam: the
-- beams, the points, the shells and the shards are parts kept and used again (a beam is two, a
-- point one), all moved by one render step that's bound only while something's up, and no more
-- than MAX_BEAMS beams are up at once (a beam over that isn't drawn; its hit is the server's and
-- lands all the same).
-- Debug: workspace's ArsenalSplitHold (seconds) leaves the beams up that long, to be looked at.
-- Inert with the switch off, and until something breaks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Split = {}

local MAX_BEAMS = 120
local BEAM_LIFE = 0.13 -- seconds a beam's seen
local SPOT_LIFE = 0.16 -- ...and the point where it ends, and the flash it left from
local SHELL_LIFE = 0.28 -- a shard's burst
local TICK_GAP = 0.06 -- seconds between two shard bursts' ticks (four land almost together)
local STEP = "CareerArsenalSplit"
local AMBER = Color3.fromRGB(255, 140, 50) -- (client Career/Cops' laser bolt, when the server names no colour)
local PLASMA = Color3.fromRGB(110, 255, 150) -- (client Career/Energy's)
local PLASMA_CORE = Color3.fromRGB(225, 255, 235)
local PRISM = Color3.fromRGB(255, 90, 215)
-- (Career/Energy's spectrum: the colours the prism's six rays are drawn in.)
local SPECTRUM = {
	Color3.fromRGB(255, 80, 95),
	Color3.fromRGB(255, 170, 70),
	Color3.fromRGB(255, 240, 110),
	Color3.fromRGB(110, 255, 150),
	Color3.fromRGB(90, 220, 255),
	Color3.fromRGB(190, 110, 255),
}
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local WHITE = Color3.new(1, 1, 1)
-- What flies, by its look: the ball's width, its tail's seconds, a light's range (0: none), sparks a second.
local FLYERS = {
	shard = { size = 0.42, tail = 0.16, light = 0, sparks = 0 },
	charge = { size = 0.7, tail = 0.3, light = 12, sparks = 0 },
	bomblet = { size = 1.5, tail = 0.6, light = 24, sparks = 80 },
}

local Audio: any = nil
local inited = false
local folder: Folder? = nil
local bound = false
local tickAt = -10
-- Up now, and kept for the next: a beam { core, halo, t0, life, clear }, a point { ball, light, t0,
-- life, size, bright }, a shell { ball, t0, radius }, a flyer { ball, tail, from, vel, gravity, t0,
-- life, kept }.
local beams: { any } = {}
local freeBeams: { any } = {}
local spots: { any } = {}
local freeSpots: { any } = {}
local shells: { any } = {}
local freeShells: { any } = {}
local flying: { [number]: any } = {}
local freeShards: { any } = {}
local emitters: { any } = {}
local emitterAt = 0
local drawn, dropped = 0, 0
local spent, steps = 0, 0 -- (seconds this module has run for, and its render steps)
local statsAt = 0

local function fxFolder(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "ArsenalSplitFx"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local function fxPart(shape: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = "Fx"
	p.Material = material or Enum.Material.Neon
	if shape then
		p.Shape = shape
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.Parent = fxFolder()
	return p
end

local step: () -> ()
local function bind()
	if not bound then
		bound = true
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, step)
	end
end

local function held(life: number): number
	local hold = workspace:GetAttribute("ArsenalSplitHold")
	return if type(hold) == "number" and hold > 0 then hold else life
end

-- A few sparks at `at`: one of a handful of emitters, taken in turn.
local function sparks(at: Vector3, color: Color3, n: number, size: number, speed: number)
	emitterAt = emitterAt % 10 + 1
	local e = emitters[emitterAt]
	if not e or not e.pin.Parent then
		local host = fxPart()
		local pin = Instance.new("Attachment")
		pin.Parent = host
		local em = Instance.new("ParticleEmitter")
		em.Texture = SPARKLE
		em.LightEmission = 1
		em.LightInfluence = 0
		em.Lifetime = NumberRange.new(0.1, 0.26)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Drag = 4
		em.Rate = 0
		em.Parent = pin
		e = { pin = pin, em = em }
		emitters[emitterAt] = e
	end
	e.pin.WorldPosition = at
	e.em.Color = ColorSequence.new(color)
	e.em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.em.Speed = NumberRange.new(speed * 0.4, speed)
	e.em:Emit(n)
end

-- A hot point at `at`, shrinking and going out over `life`; `range` > 0: it lights what's round it.
local function spot(at: Vector3, color: Color3, size: number, life: number, range: number)
	local s = table.remove(freeSpots)
	if not s then
		local ball = fxPart(Enum.PartType.Ball)
		local light = Instance.new("PointLight")
		light.Shadows = false
		light.Enabled = false
		light.Parent = ball
		s = { ball = ball, light = light }
	end
	s.ball.Color = color
	s.ball.Size = Vector3.one * size
	s.ball.CFrame = CFrame.new(at)
	s.ball.Transparency = 0
	s.light.Color = color
	s.light.Range = range
	s.light.Brightness = 3
	s.light.Enabled = range > 0
	s.t0, s.life, s.size = os.clock(), life, size
	table.insert(spots, s)
	bind()
end

-- One beam from `from` to `to`: a pale core `width` wide in a glow of `color`.
local function beam(from: Vector3, to: Vector3, color: Color3, width: number, life: number)
	local len = (to - from).Magnitude
	if len < 0.3 then
		return
	end
	if #beams >= MAX_BEAMS then
		dropped += 1
		return
	end
	drawn += 1
	local b = table.remove(freeBeams)
	if not b then
		b = { core = fxPart(), halo = fxPart() }
	end
	local up = if math.abs((to - from).Unit.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	local mid = CFrame.lookAt(from, to, up) * CFrame.new(0, 0, -len / 2)
	b.core.Color = color:Lerp(WHITE, 0.4)
	b.core.Size = Vector3.new(width, width, len)
	b.core.CFrame = mid
	b.core.Transparency = 0
	b.halo.Color = color
	b.halo.Size = Vector3.new(width * 3.2, width * 3.2, len)
	b.halo.CFrame = mid
	b.halo.Transparency = 0.4
	b.t0, b.life = os.clock(), life
	table.insert(beams, b)
	bind()
end

local function hueOf(hue: any): (Color3, number)
	if hue == 7 then
		return PRISM, 0.045
	elseif type(hue) == "number" and SPECTRUM[hue] then
		return SPECTRUM[hue], 0.045
	end
	local named = workspace:GetAttribute("PoliceLaserColor")
	return (if typeof(named) == "Color3" then named else AMBER), 0.035
end

local function rays(froms: any, tos: any, hits: any, hues: any)
	if type(froms) ~= "table" or type(tos) ~= "table" then
		return
	end
	local life = held(BEAM_LIFE)
	local spotLife = held(SPOT_LIFE)
	local last: Vector3? = nil
	for i, from in froms do
		local to = tos[i]
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
			local color, width = hueOf(if type(hues) == "table" then hues[i] else 0)
			if from ~= last then
				-- (Where it broke: the flash, once a spot however many beams leave it.)
				last = from
				spot(from, color:Lerp(WHITE, 0.5), 0.5, spotLife, 9)
				sparks(from, color, 5, 0.32, 14)
			end
			beam(from, to, color, width, life)
			local hit = if type(hits) == "table" then hits[i] else 0
			if hit == 2 then
				spot(to, color, 0.55, spotLife, 0)
			elseif hit == 1 then
				spot(to, color, 0.26, spotLife, 0)
			end
		end
	end
end

-- Something thrown out of a blast, in the air.
local function shot(id: any, from: any, vel: any, gravity: any, life: any, look: any)
	if type(id) ~= "number" or typeof(from) ~= "Vector3" or typeof(vel) ~= "Vector3" then
		return
	end
	local kind = FLYERS[look] or FLYERS.shard
	local kept = kind == FLYERS.shard
	local s = if kept then table.remove(freeShards) else nil
	if not s then
		local ball = fxPart(Enum.PartType.Ball)
		ball.Color = PLASMA
		ball.Size = Vector3.one * kind.size
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position, a1.Position = Vector3.new(0, kind.size * 0.4, 0), Vector3.new(0, -kind.size * 0.4, 0)
		a0.Parent, a1.Parent = ball, ball
		local tail = Instance.new("Trail")
		tail.Attachment0, tail.Attachment1 = a0, a1
		tail.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
		tail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		tail.Lifetime = kind.tail
		tail.LightEmission = 1
		tail.LightInfluence = 0
		tail.FaceCamera = true
		tail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })
		tail.Enabled = false
		tail.Parent = ball
		if kind.light > 0 then
			local glow = Instance.new("PointLight")
			glow.Color = PLASMA
			glow.Brightness = 4
			glow.Range = kind.light
			glow.Shadows = false
			glow.Parent = ball
		end
		if kind.sparks > 0 then
			local e = Instance.new("ParticleEmitter")
			e.Texture = SPARKLE
			e.Color = ColorSequence.new(PLASMA_CORE, PLASMA)
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
			e.Lifetime = NumberRange.new(0.2, 0.45)
			e.Speed = NumberRange.new(1, 6)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Rate = kind.sparks
			e.Parent = ball
		end
		s = { ball = ball, tail = tail }
	end
	s.ball.CFrame = CFrame.new(from)
	s.ball.Transparency = 0
	s.tail:Clear()
	s.tail.Enabled = true
	s.from, s.vel = from, vel
	s.gravity = if type(gravity) == "number" then gravity else 0
	s.t0 = os.clock()
	s.life = if type(life) == "number" then life else 1
	s.kept = kept
	local old = flying[id]
	flying[id] = s
	if old then
		old.ball:Destroy()
	end
	bind()
end

local function land(s: any)
	if s.kept and s.ball.Parent then
		s.ball.Transparency = 1
		s.tail.Enabled = false
		table.insert(freeShards, s)
	else
		s.ball:Destroy()
	end
end

local function shotEnd(id: any)
	local s = flying[id]
	if s then
		flying[id] = nil
		land(s)
	end
end

-- A shard's burst at `at`, out to `radius`.
local function burst(at: any, radius: any)
	if typeof(at) ~= "Vector3" or type(radius) ~= "number" then
		return
	end
	local s = table.remove(freeShells)
	if not s then
		s = { ball = fxPart(Enum.PartType.Ball, Enum.Material.ForceField) }
		s.ball.Color = PLASMA
	end
	s.ball.CFrame = CFrame.new(at)
	s.ball.Size = Vector3.one
	s.ball.Transparency = 0
	s.t0, s.radius = os.clock(), radius
	table.insert(shells, s)
	spot(at, PLASMA_CORE, 0.9, SPOT_LIFE, radius * 3)
	sparks(at, PLASMA, 9, 0.6, 16)
	local t = os.clock()
	if Audio and t - tickAt >= TICK_GAP then
		tickAt = t
		Audio.playAt("TeslaCrack", at, {
			Volume = 0.22,
			PlaybackSpeed = 1.5 + math.random() * 0.5,
			RollOffMaxDistance = 110,
		})
	end
	bind()
end

-- Everything that's up, moved on; what's done goes back to be used again.
function step()
	local t = os.clock()
	for i = #beams, 1, -1 do
		local b = beams[i]
		local k = (t - b.t0) / b.life
		if k >= 1 then
			b.core.Transparency = 1
			b.halo.Transparency = 1
			beams[i] = beams[#beams]
			beams[#beams] = nil
			table.insert(freeBeams, b)
		else
			b.core.Transparency = k * k
			b.halo.Transparency = 0.4 + 0.6 * k
		end
	end
	for i = #spots, 1, -1 do
		local s = spots[i]
		local k = (t - s.t0) / s.life
		if k >= 1 then
			s.ball.Transparency = 1
			s.light.Enabled = false
			spots[i] = spots[#spots]
			spots[#spots] = nil
			table.insert(freeSpots, s)
		else
			s.ball.Size = Vector3.one * s.size * (1 - 0.75 * k)
			s.ball.Transparency = k
			s.light.Brightness = 3 * (1 - k)
		end
	end
	for i = #shells, 1, -1 do
		local s = shells[i]
		local k = (t - s.t0) / SHELL_LIFE
		if k >= 1 then
			s.ball.Transparency = 1
			shells[i] = shells[#shells]
			shells[#shells] = nil
			table.insert(freeShells, s)
		else
			local out = 1 - (1 - k) * (1 - k)
			s.ball.Size = Vector3.one * (1 + (s.radius * 2 - 1) * out)
			s.ball.Transparency = k
		end
	end
	local any = false
	for id, s in flying do
		local k = t - s.t0
		if k > s.life + 0.4 or not s.ball.Parent then
			flying[id] = nil
			land(s)
		else
			any = true
			s.ball.CFrame = CFrame.new(s.from + s.vel * k - Vector3.new(0, 0.5 * s.gravity * k * k, 0))
		end
	end
	local idle = not any and #beams == 0 and #spots == 0 and #shells == 0
	steps += 1
	spent += os.clock() - t
	if idle or t - statsAt > 0.5 then
		-- (For whoever's measuring: beams drawn, beams left undrawn at the cap, parts kept, the
		-- milliseconds all of this has taken, and the render steps in that.)
		statsAt = t
		local f = fxFolder()
		f:SetAttribute("Drawn", drawn)
		f:SetAttribute("Dropped", dropped)
		f:SetAttribute("Kept", #f:GetChildren())
		f:SetAttribute("SpentMs", math.floor(spent * 1e5 + 0.5) / 100)
		f:SetAttribute("Steps", steps)
	end
	if idle then
		bound = false
		RunService:UnbindFromRenderStep(STEP)
	end
end

function Split.init(ctx: any)
	if inited or not Shared.ArsenalSplits then
		return
	end
	inited = true
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if kind ~= "CareerArsenal" and not (kind == "CareerEnergy" and what == "shotEnd") then
			return
		end
		local t0 = os.clock()
		local ok, err = pcall(function()
			if kind == "CareerEnergy" then
				shotEnd(a)
			elseif what == "rays" then
				rays(a, b, c, d)
			elseif what == "shot" then
				shot(a, b, c, d, e, f)
			elseif what == "burst" then
				burst(a, b)
			end
		end)
		spent += os.clock() - t0
		if not ok then
			warn("[Career ArsenalSplit]", what, err)
		end
	end)
end

return Split
