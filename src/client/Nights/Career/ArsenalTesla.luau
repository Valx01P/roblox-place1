-- ModuleScript → Client.Nights.Career.ArsenalTesla
-- A player's Tesla gun, where it isn't drawn as an officer's is (client Career/Energy's "arc").
-- 2026-12-14, the owner: "the tesla coil gun should also go crazier and have longer range".
--   "CareerArsenal", "arc", from, bolts, sides, crack, grow?   a wild discharge (TESLA_WILD in
--       Shared.Nights.Career; server Career/Arsenal's `tesla`). `bolts` as Energy's "arc" takes
--       them ({ { corner, ... }, ... }: straight runs between the server's knees); `sides` the side
--       bolts thrown off those knees ({ { knee, end }, ... }); `crack` how many times an officer's
--       gun's the flash and the crack at the muzzle are. Each bolt is jagged between its knees,
--       tight at the muzzle and looser as it goes, small forks off its corners; a side bolt is
--       thinner and tapers out. All of it is struck twice in a fifth of a second, along two
--       paths, as an officer's is: lightning's flicker.
--       `grow` (TESLA_GROW, the same day, the owner: "when you charge the tesla gun like click
--       hold, the electric burst should be increasing as from the point its shot, so like it
--       spreads out from where it was fired"): the held discharge grows out of the muzzle. Its
--       front runs outward `grow` studs a second and a ribbon is seen once the front is at it;
--       the bolts are thicker the farther out they are (GROW_SWELL); while the front runs the
--       discharge is struck again every GROW_STRIKE seconds along a new path, as far as it has
--       got; the sparks at a bolt's end fly as the front gets there; and once it's all out it's
--       struck whole a last time and fades. Without `grow` (a click's one bolt; TESLA_GROW off)
--       all of it is seen at once, as it was.
--   "CareerArsenal", "forks", froms, tos, hits, muzzle?, grow?   the arcs a discharge's bolts fork into
--       (ARSENAL_SPLIT; server Career/ArsenalSplit's Split.forks), one an index: a small flash
--       where arcs leave (once a spot), each arc a thin jagged run a moment after the bolts,
--       tapering; sparks where it struck (hits 2), a few where it ended on the world (1), and
--       tapered to nothing where it died out in the air (0). `muzzle` and `grow`: the
--       discharge is growing, and each arc is seen as its front gets to where the arc leaves.
-- Lightning is a great many short ribbons (a wild discharge is some five hundred, twice), so none
-- is made per discharge: they're kept and used again, switched off by one render step that's
-- bound only while some are up, and never more than MAX_RIBBONS at once (one over that isn't
-- drawn). The first are made over the frames of the first charge a player's Tesla gun starts
-- ("CareerEnergy" "charge" on a held gun), not in the frame of its first discharge.
-- Debug: workspace's ArsenalSplitHold (seconds) leaves a discharge up that long, struck once;
-- workspace's ArsenalTeslaSlow (a number over 1) slows a growing discharge's front that many times.
-- Inert with ARSENAL off, or with TESLA_WILD off and the Tesla gun out of ARSENAL_SPLITS, and
-- until one of these comes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Trails = require(script.Parent.Parent.Parent.Trails) -- (GUN_TRAILS: the line a discharge leaves)

local Tesla = {}

local ARC = Color3.fromRGB(205, 235, 255) -- a bolt's core (client Career/Energy's)
local ARC_GLOW = Color3.fromRGB(95, 140, 255) -- ...and the glow round it
local LIFE = 0.2 -- seconds a discharge is seen (drawn twice in that)
local SWAY = 0.5 -- of a jag: how far a corner sits off the straight run
local FORK = 0.14 -- chance a corner of a bolt throws a small fork
local JAG_START = 1.5 -- studs between a bolt's corners in its first stretch, out of the coil...
local JAG_NEAR = 2.6 -- ...in the next...
local JAG_FAR = 5.2 -- ...and FAR studs out (looser as it goes: fewer ribbons where they're small)
local FAR = 110
local WIDTH = 0.15 -- a bolt's core (its glow four times that)
local THIN = 0.3 -- of that where it leaves the coil, full a stretch out
local SIDE = 0.1 -- a side bolt's, where it leaves
local FORKED = 0.085 -- an arc's, where it leaves (ARSENAL_SPLIT)
local FORK_LAG = 0.045 -- seconds after the bolts that their arcs are seen
local GROW_STRIKE = LIFE * 0.45 -- (TESLA_GROW) seconds between two strikes of a discharge that's growing
local GROW_SWELL = 0.9 -- ...and how much wider than at the coil its bolts are FAR studs out (1 + this)
local GROW_LAST = 0.3 -- ...and how long a strike is left up at the most, should the next not come
local MAX_RIBBONS = 1800
local WARM = 700 -- ribbons made ahead, WARM_STEP a frame
local WARM_STEP = 50
local STEP = "CareerArsenalTesla"
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local CORE_SEQ = ColorSequence.new(ARC)
local GLOW_SEQ = ColorSequence.new(ARC_GLOW)
local SOLID = NumberSequence.new(0)
local SOFT = NumberSequence.new(0.8)

local Audio: any = nil
local inited = false
local rng = Random.new()
local folder: Folder? = nil
local hostPart: Part? = nil
local bound = false
local warming = false
local made, dropped = 0, 0
local spent, steps = 0, 0 -- (seconds this module has run for, and its render steps: for whoever's measuring)
-- A ribbon { beam, a0, a1, glow, dies, dimAt }: up now, and kept for the next.
local up: { any } = {}
local free: { any } = {}
-- A flash { ball, light, t0, life, size, bright }.
local flashes: { any } = {}
local freeFlashes: { any } = {}
local emitters: { any } = {}
local emitterAt = 0
-- (TESLA_GROW) What's being drawn now is growing out of `from`: its front has run `speed` studs
-- a second since `t0`, and a ribbon is seen once the front is at its near end. `stop`: one the
-- front isn't at by then isn't drawn (it's the next strike's); `shift`: each lives its time from
-- when it's seen, not from now; `swell`: wider the farther out; `wave`: which strike its ribbons
-- are (`over`). nil: everything at once.
local grow: any = nil

local function fxFolder(): Folder
	local f = folder
	if not f or not f.Parent then
		f = Instance.new("Folder")
		f.Name = "ArsenalTeslaFx"
		f.Parent = workspace
		folder = f
	end
	return f :: Folder
end

local function fxPart(): Part
	local p = Instance.new("Part")
	p.Name = "Fx"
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

-- The one part every ribbon's ends are pinned to: at the world's middle and never moved, so an
-- end's Position is where it is in the world.
local function host(): Part
	local h = hostPart
	if not h or not h.Parent then
		h = fxPart()
		h.CFrame = CFrame.new()
		hostPart = h
		-- (Whatever was pinned to the last one went with it.)
		table.clear(up)
		table.clear(free)
		made = 0
	end
	return h :: Part
end

local step: () -> ()
local function bind()
	if not bound then
		bound = true
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Last.Value, step)
	end
end

local function newRibbon(): any?
	if made >= MAX_RIBBONS then
		return nil
	end
	local h = host()
	made += 1
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Parent, a1.Parent = h, h
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a0, a1
	beam.Color = CORE_SEQ
	beam.Transparency = SOLID
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Enabled = false
	beam.Parent = h
	return { beam = beam, a0 = a0, a1 = a1, glow = false }
end

-- One straight ribbon from `a` to `b`, `w0` wide at `a` and `w1` at `b` (`glow`: the wide soft one
-- round a core that size), up till `dies`, dimmed and thinned from `dimAt`.
local function ribbon(a: Vector3, b: Vector3, glow: boolean, w0: number, w1: number, dies: number, dimAt: number?)
	host()
	local born: number? = nil
	local g = grow
	if g then
		local d = (a - g.from).Magnitude
		local at = g.t0 + d / g.speed
		if at >= g.stop then
			return
		end
		if at > g.now then
			born = at
			if g.shift then
				dies += at - g.now
				dimAt = if dimAt then dimAt + (at - g.now) else nil
			end
		end
		if g.swell then
			w0 *= 1 + GROW_SWELL * math.clamp(d / FAR, 0, 1)
			w1 *= 1 + GROW_SWELL * math.clamp((b - g.from).Magnitude / FAR, 0, 1)
		end
	end
	local r = table.remove(free) or newRibbon()
	if not r then
		dropped += 1
		return
	end
	r.a0.Position = a
	r.a1.Position = b
	local beam: Beam = r.beam
	if r.glow ~= glow then
		r.glow = glow
		beam.Color = if glow then GLOW_SEQ else CORE_SEQ
		beam.Transparency = if glow then SOFT else SOLID
	end
	local k = if glow then 4 else 1
	beam.Width0 = w0 * k
	beam.Width1 = w1 * k
	beam.Brightness = 3
	beam.Enabled = born == nil
	r.dies, r.dimAt, r.born, r.wave = dies, dimAt, born, if g then g.wave else nil
	table.insert(up, r)
end

-- The first ribbons, made a few a frame.
local function warm()
	if warming or made >= WARM then
		return
	end
	warming = true
	task.spawn(function()
		while made < WARM do
			for _ = 1, WARM_STEP do
				local r = newRibbon()
				if r then
					table.insert(free, r)
				end
			end
			RunService.Heartbeat:Wait()
		end
		warming = false
	end)
end

-- A unit vector square to `dir`, any way round it.
local function across(dir: Vector3): Vector3
	local side = dir:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.05 then side.Unit else Vector3.xAxis
	local over = side:Cross(dir).Unit
	local a = rng:NextNumber(0, math.pi * 2)
	return side * math.cos(a) + over * math.sin(a)
end

-- One jagged run from `a` to `b`: a corner every `jag` studs, each off the straight line; `w0` wide
-- where it starts and `w1` where it ends. Returns its corners.
local function strand(
	a: Vector3,
	b: Vector3,
	jag: number,
	w0: number,
	w1: number,
	glow: boolean,
	dies: number,
	dimAt: number?
): { Vector3 }
	local len = (b - a).Magnitude
	local n = math.max(1, math.ceil(len / jag))
	local dir = if len > 0.01 then (b - a).Unit else Vector3.zAxis
	local corners = { a }
	local last = a
	for i = 1, n do
		local at = if i == n then b else a + (b - a) * (i / n) + across(dir) * rng:NextNumber(-1, 1) * jag * SWAY
		local wa, wb = w0 + (w1 - w0) * (i - 1) / n, w0 + (w1 - w0) * i / n
		ribbon(last, at, false, wa, wb, dies, dimAt)
		if glow then
			ribbon(last, at, true, wa, wb, dies, dimAt)
		end
		corners[i + 1] = at
		last = at
	end
	return corners
end

-- A bolt along the server's knees, with its small forks.
local function bolt(points: { Vector3 }, dies: number, dimAt: number?)
	local gone = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local k = math.clamp(gone / FAR, 0, 1)
		-- (Thin and tight where it leaves the coil: lightning out of a point, and no white bar
		-- across the eyes of whoever fired it.)
		local jag = if i == 1 then JAG_START else JAG_NEAR + (JAG_FAR - JAG_NEAR) * k
		local corners = strand(a, b, jag, if i == 1 then WIDTH * THIN else WIDTH, WIDTH, true, dies, dimAt)
		for j = 2, #corners - 1 do
			if rng:NextNumber() < FORK then
				-- (A fork: off to one side and on a few studs, thin, tapering out.)
				local along = (corners[j + 1] - corners[j - 1]).Unit
				local out = (along + across(along) * rng:NextNumber(0.5, 1.1)).Unit
				strand(corners[j], corners[j] + out * rng:NextNumber(3, 8), 1.8, 0.07, 0.01, false, dies, dimAt)
			end
		end
		gone += (b - a).Magnitude
	end
end

-- A few sparks at `at`: one of a handful of emitters, taken in turn.
local function sparks(at: Vector3, n: number, size: number, speed: number)
	emitterAt = emitterAt % 12 + 1
	local e = emitters[emitterAt]
	if not e or not e.pin.Parent then
		local pin = Instance.new("Attachment")
		pin.Parent = host()
		local em = Instance.new("ParticleEmitter")
		em.Texture = SPARKLE
		em.Color = CORE_SEQ
		em.LightEmission = 1
		em.LightInfluence = 0
		em.Lifetime = NumberRange.new(0.12, 0.3)
		em.SpreadAngle = Vector2.new(180, 180)
		em.Drag = 4
		em.Rate = 0
		em.Parent = pin
		e = { pin = pin, em = em }
		emitters[emitterAt] = e
	end
	e.pin.Position = at
	e.em.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.em.Speed = NumberRange.new(speed * 0.35, speed)
	e.em:Emit(n)
end

-- A burst of light at `at`: a pale ball that swells to `size` studs, clearing as it goes, gone in
-- `life`, and a light out to `range`.
local function flash(at: Vector3, size: number, range: number, bright: number, life: number)
	local f = table.remove(freeFlashes)
	if not f or not f.ball.Parent then
		local ball = fxPart()
		ball.Shape = Enum.PartType.Ball
		ball.Material = Enum.Material.Neon
		ball.Color = ARC
		local light = Instance.new("PointLight")
		light.Color = ARC_GLOW
		light.Shadows = false
		light.Enabled = false
		light.Parent = ball
		f = { ball = ball, light = light }
	end
	f.ball.CFrame = CFrame.new(at)
	f.ball.Size = Vector3.one * size * 0.3
	f.ball.Transparency = 0.35
	f.light.Range = range
	f.light.Brightness = bright
	f.light.Enabled = range > 0
	f.t0, f.life, f.size, f.bright = os.clock(), life, size, bright
	table.insert(flashes, f)
	bind()
end

local function held(): number?
	local hold = workspace:GetAttribute("ArsenalSplitHold")
	return if type(hold) == "number" and hold > 0 then hold else nil
end

-- What's over goes back to be used again.
local function reap(t: number)
	for i = #up, 1, -1 do
		local r = up[i]
		if t >= r.dies then
			r.beam.Enabled = false
			up[i] = up[#up]
			up[#up] = nil
			table.insert(free, r)
		elseif r.born then
			-- (TESLA_GROW: the front's at it.)
			if t >= r.born then
				r.born = nil
				r.beam.Enabled = true
			end
		elseif r.dimAt and t >= r.dimAt then
			r.dimAt = nil
			r.beam.Brightness = 1.2
			r.beam.Width0 *= 0.6
			r.beam.Width1 *= 0.6
		end
	end
end

function step()
	local t = os.clock()
	reap(t)
	for i = #flashes, 1, -1 do
		local f = flashes[i]
		local k = (t - f.t0) / f.life
		if k >= 1 then
			f.ball.Transparency = 1
			f.light.Enabled = false
			flashes[i] = flashes[#flashes]
			flashes[#flashes] = nil
			table.insert(freeFlashes, f)
		else
			f.ball.Size = Vector3.one * f.size * (0.3 + 0.7 * math.sqrt(k))
			f.ball.Transparency = 0.35 + 0.65 * k
			f.light.Brightness = f.bright * (1 - k)
		end
	end
	steps += 1
	spent += os.clock() - t
	if #up == 0 and #flashes == 0 then
		bound = false
		RunService:UnbindFromRenderStep(STEP)
		-- (For whoever's measuring: ribbons made, ribbons left undrawn at the cap, the
		-- milliseconds all of this has taken, and the render steps in that.)
		local f = fxFolder()
		f:SetAttribute("Made", made)
		f:SetAttribute("Dropped", dropped)
		f:SetAttribute("SpentMs", math.floor(spent * 1e5 + 0.5) / 100)
		f:SetAttribute("Steps", steps)
	end
end

-- The ribbons of `wave` (a growing discharge's strike before the one about to be drawn) are over
-- now: one strike handed straight to the next, never two up at once and no dark frame between.
local function over(wave: any, t: number)
	if wave then
		for _, r in up do
			if r.wave == wave then
				r.dies = 0
			end
		end
	end
	reap(t)
end

-- (Debug) A growing discharge's front, slowed: workspace's ArsenalTeslaSlow.
local function slowed(speed: any): any
	local k = workspace:GetAttribute("ArsenalTeslaSlow")
	return if type(speed) == "number" and type(k) == "number" and k > 1 then speed / k else speed
end

-- `fn(...)` drawn growing (`g`: see `grow`), and nothing after it.
local function growing(g: any, fn: (...any) -> (), ...: any)
	grow = g
	local ok, err = pcall(fn, ...)
	grow = nil
	if not ok then
		warn("[Career ArsenalTesla] growing", err)
	end
end

-- A wild discharge.
local function arc(from: any, bolts: any, sides: any, crack: any, speed: any)
	if typeof(from) ~= "Vector3" or type(bolts) ~= "table" then
		return
	end
	local big = if type(crack) == "number" then crack else 1
	speed = slowed(speed)
	local function draw(dies: number, dimAt: number?, ends: boolean)
		for _, points in bolts do
			if type(points) == "table" and #points >= 2 then
				bolt(points, dies, dimAt)
				if ends then
					sparks(points[#points], 7, 0.45, 18)
				end
			end
		end
		for _, side in if type(sides) == "table" then sides else {} do
			if type(side) == "table" and #side >= 2 then
				strand(side[1], side[2], 2.1, SIDE, 0.02, true, dies, dimAt)
			end
		end
		bind()
	end
	local t = os.clock()
	local hold = held()
	if hold then
		flash(from, 0.9 * big, 30 * big, 7 * big, LIFE * 0.7)
		draw(t + hold, nil, true)
		return
	end
	if type(speed) == "number" and speed > 0 then
		-- (TESLA_GROW: out of the muzzle, as far as the front has got each strike.)
		local far = 0
		for _, points in bolts do
			if type(points) == "table" and #points >= 2 then
				for _, p in points do
					far = math.max(far, (p - from).Magnitude)
				end
				task.delay((points[#points] - from).Magnitude / speed, sparks, points[#points], 7, 0.45, 18)
			end
		end
		for _, side in if type(sides) == "table" then sides else {} do
			if type(side) == "table" and #side >= 2 then
				far = math.max(far, (side[2] - from).Magnitude)
			end
		end
		local whole = far / speed
		-- (The ball at the muzzle as ever, a moment; its light for as long as the discharge grows.)
		flash(from, 0.9 * big, 30 * big, 7 * big, LIFE * 0.7)
		flash(from, 0.05, 30 * big, 5 * big, whole + LIFE * 0.7)
		sparks(from, math.floor(14 * big), 0.5, 26)
		local wave: any = nil
		local function strike(k: number)
			local now = os.clock()
			over(wave, now)
			wave = {}
			local stop = t + math.min((k + 1) * GROW_STRIKE, whole)
			local g = { from = from, t0 = t, speed = speed, now = now, stop = stop, swell = true, wave = wave }
			growing(g, draw, stop + GROW_LAST, nil, false)
			spent += os.clock() - now
		end
		strike(0)
		for k = 1, math.ceil(whole / GROW_STRIKE) - 1 do
			task.delay(k * GROW_STRIKE, strike, k)
		end
		task.delay(whole, function()
			-- (All of it out: struck whole a last time, and fading.)
			local now = os.clock()
			over(wave, now)
			local g = { from = from, t0 = t, speed = speed, now = now, stop = math.huge, swell = true }
			growing(g, draw, now + LIFE * 0.75, now + LIFE * 0.4, false)
			spent += os.clock() - now
		end)
	else
		flash(from, 0.9 * big, 30 * big, 7 * big, LIFE * 0.7)
		draw(t + LIFE * 0.45, nil, true)
		sparks(from, math.floor(14 * big), 0.5, 26)
		task.delay(LIFE * 0.45, function()
			-- (The same bolts, struck again along a new path: lightning's flicker.)
			local now = os.clock()
			reap(now)
			draw(now + LIFE * 0.6, now + LIFE * 0.35, false)
			spent += os.clock() - now
		end)
	end
	if Audio then
		Audio.playAt("TeslaCrack", from, {
			Volume = math.min(0.9 * big, 1.6),
			PlaybackSpeed = rng:NextNumber(1.15, 1.45),
			RollOffMaxDistance = 240 * big,
		})
		Audio.playAt("TeslaCrack", from, {
			Volume = 0.6,
			PlaybackSpeed = rng:NextNumber(1.9, 2.4),
			RollOffMaxDistance = 240,
		})
		Audio.playAt("Thunder", from, { Volume = 0.22 * big, PlaybackSpeed = 2.2, RollOffMaxDistance = 240 * big })
	end
end

-- The arcs a discharge's bolts forked into.
local function forks(froms: any, tos: any, hits: any, muzzle: any, speed: any)
	if type(froms) ~= "table" or type(tos) ~= "table" then
		return
	end
	-- (TESLA_GROW: the discharge these left is growing out of `muzzle`; an arc is seen, and
	-- flashes and sparks, as the front gets to where it leaves its bolt.)
	speed = slowed(speed)
	local grows = typeof(muzzle) == "Vector3" and type(speed) == "number" and speed > 0
	local t0 = os.clock()
	-- Seconds from now till the front is at `at` (0: not growing, or it's there).
	local function till(at: Vector3): number
		return if grows then math.max(0, t0 + (at - muzzle).Magnitude / speed - os.clock()) else 0
	end
	local function draw(dies: number, dimAt: number?, first: boolean)
		local last: Vector3? = nil
		for i, from in froms do
			local to = tos[i]
			if typeof(from) == "Vector3" and typeof(to) == "Vector3" then
				local hit = if type(hits) == "table" then hits[i] else 0
				strand(from, to, 1.9, FORKED, if hit == 0 then 0.01 else 0.045, true, dies, dimAt)
				if first then
					local wait = till(from)
					if from ~= last then
						-- (Where the bolt broke: the flash, once a spot however many arcs leave it.)
						last = from
						if wait > 0 then
							task.delay(wait, flash, from, 1.2, 14, 4, LIFE * 0.6)
							task.delay(wait, sparks, from, 6, 0.35, 14)
						else
							flash(from, 1.2, 14, 4, LIFE * 0.6)
							sparks(from, 6, 0.35, 14)
						end
					end
					if hit == 2 or hit == 1 then
						local n, size, fast = 3, 0.3, 10
						if hit == 2 then
							n, size, fast = 8, 0.4, 16
						end
						if wait > 0 then
							task.delay(wait, sparks, to, n, size, fast)
						else
							sparks(to, n, size, fast)
						end
					end
				end
			end
		end
		bind()
	end
	-- (`late`: this strike's front is that many seconds behind the discharge's own.)
	local function strike(late: number, dies: number, dimAt: number?, first: boolean)
		if grows then
			local now = os.clock()
			local g = { from = muzzle, t0 = t0 + late, speed = speed, now = now, stop = math.huge, shift = true }
			growing(g, draw, dies, dimAt, first)
		else
			draw(dies, dimAt, first)
		end
	end
	local hold = held()
	if hold then
		draw(os.clock() + hold, nil, true)
		return
	end
	task.delay(FORK_LAG, function()
		local t = os.clock()
		if grows then
			-- (Growing: each arc struck once as the front gets to it, a little longer, and fading.
			-- Twice would be two sets of ribbons waiting on the front at once.)
			strike(FORK_LAG, t + LIFE * 0.8, t + LIFE * 0.45, true)
		else
			strike(FORK_LAG, t + LIFE * 0.45, nil, true)
		end
		local at = froms[1]
		if Audio and typeof(at) == "Vector3" then
			task.delay(till(at), Audio.playAt, "TeslaCrack", at, {
				Volume = 0.4,
				PlaybackSpeed = rng:NextNumber(2.3, 2.9),
				RollOffMaxDistance = 160,
			})
		end
		if not grows then
			task.delay(LIFE * 0.45, function()
				local now = os.clock()
				reap(now)
				draw(now + LIFE * 0.6, now + LIFE * 0.35, false)
				spent += os.clock() - now
			end)
		end
		spent += os.clock() - t
	end)
end

function Tesla.init(ctx: any)
	if inited or not Shared.Arsenal then
		return
	end
	-- (With TESLA_WILD off and no arcs to draw, nothing of a player's Tesla gun is drawn here:
	-- it isn't even listened for.)
	local mine = Shared.ArsenalSplits ~= nil and Shared.ArsenalSplits.TeslaGun ~= nil
	for _, row in Shared.Arsenal.Guns do
		if row.Id == "TeslaGun" and row.Wild then
			mine = true
		end
	end
	if not mine then
		return
	end
	inited = true
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any)
		if kind == "CareerEnergy" then
			-- (A player's Tesla gun charging: the ribbons its discharge will want.)
			if what == "charge" and typeof(a) == "Instance" and a.Name == "HeldTeslaGun" then
				warm()
			end
			return
		elseif kind ~= "CareerArsenal" then
			return
		end
		local t0 = os.clock()
		local ok, err = pcall(function()
			if what == "arc" then
				arc(a, b, c, d, e)
				if Trails.On and typeof(a) == "Vector3" and type(b) == "table" then
					-- (client/Trails' GUN_TRAILS: from the muzzle to where each of its bolts
					-- ended, a line that hangs after the lightning has gone.)
					for i, points in b do
						local last = if type(points) == "table" then points[#points] else nil
						if i > 4 or typeof(last) ~= "Vector3" then
							break
						end
						Trails.shot(a, last, ARC_GLOW, 0.7)
					end
				end
			elseif what == "forks" then
				forks(a, b, c, d, e)
			end
		end)
		spent += os.clock() - t0
		if not ok then
			warn("[Career ArsenalTesla]", what, err)
		end
	end)
end

return Tesla
