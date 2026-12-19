--!strict
-- client/Trails: what a shot leaves in the air behind it, so that anyone watching can see where
-- it came from and where it went. The owner, 2026-12-17: "all the brawl weapons and guns in
-- general should leave some kind of trail, that also helps us see where they went".
--
-- GUN_TRAILS below is the whole of it: off, every call here does nothing and every gun is drawn
-- as it was (each caller keeps its old drawing beside its call).
--
-- Two things, for the two kinds of shot:
--
--   Trails.shot(from, to, color, life?)
--       A shot that lands at once (a pistol's, a rifle's, a laser's): a line of the gun's colour
--       from `from` to `to`, gone in `life` seconds (LINE_LIFE). One call a shot; nothing to end.
--
--   local h = Trails.behind(part, color, wide?, life?)      once, when the round's part is made
--   Trails.wake(h)                                          as it leaves (its part already there)
--   Trails.rest(h)                                          as it ends (before its part is parked)
--       A round that is seen flying (a shell, an orb, a rocket): a ribbon of the gun's colour
--       behind its part, along the way it flew (round a bend, off a wall), each stud of it gone
--       `life` seconds after the round passed. `wide`: the widest it gets, in studs.
--   Trails.follow(part, color, wide?, life?)
--       The three at once, for a round whose part is made for one flight and destroyed after:
--       it ends with its part.
--
-- Every one takes nil for its handle and does nothing (what `behind` returns with the switch off).
--
-- How wide: by how far it is from the eye, not a set size. A line is PX studs wide for every stud
-- it is from the camera at each end (a few pixels on the screen at 50 studs and at 2,000), and a
-- ribbon is looked at again several times a second as its round flies: its head by how far the
-- round is, its tail by how far the place the round was a moment ago is, and where it passes
-- nearest the eye no wider than NEAR_CAP of how far that is. So a shot across the town can be
-- seen, and one that passes beside you is a thread, not a wall. A line that passes near the eye
-- on its way is made in two pieces, thin where it passes.
--
-- Your own: nothing of it bright by your eye. A line starts a little down its way and comes in
-- from clear over its first LEAD studs; a ribbon starts when its round is NEAR studs out.
--
-- What it costs: LINES lines and TAILS ribbons on show at the most, all made once and used again
-- (a line past the cap takes the oldest one's place; a round past the cap flies without a ribbon).
-- One step runs while anything is out: a line's fade is STEPS property sets in its whole life, and
-- SLICE ribbons a frame are looked at for their width.

local RunService = game:GetService("RunService")

local CineView = require(script.Parent.CineView) -- (the cinematic view: the eye is its far lens)

-- The switch. Off: nothing here is made, and every gun is drawn as it was before 2026-12-17.
local GUN_TRAILS = true

local Trails = {}
Trails.On = GUN_TRAILS

-- The colours of the guns that had none of their own (the brawl's guns have theirs in Shared's
-- CareerBrawlGuns and CareerBrawlWeird; the arsenal's are their bolts').
Trails.Colors = {
	Pistol = Color3.fromRGB(255, 190, 60), -- brass
	Rifle = Color3.fromRGB(255, 110, 40), -- orange
	Shotgun = Color3.fromRGB(255, 222, 130), -- straw (a line a pellet)
	Minigun = Color3.fromRGB(255, 235, 60), -- yellow
	Napalm = Color3.fromRGB(255, 120, 30),
	FireStaff = Color3.fromRGB(255, 96, 40),
	Grenade = Color3.fromRGB(214, 220, 228), -- pale grey: a thrown thing's arc
	PlasmaGrenade = Color3.fromRGB(110, 255, 150),
	Other = Color3.fromRGB(255, 226, 170),
}

local LINES = 128 -- lines on show at once
local LINE_LIFE = 0.8 -- seconds
local STEPS = 10 -- the steps a line fades in
local SEE = 0.15 -- a fresh line's transparency
local PX = 0.005 -- a line's width in studs for every stud from the eye (4 pixels or so at 1080p)
local THIN, WIDE = 0.04, 7 -- studs: the least and the most a line is wide
local NEAR = 12 -- studs from the eye: a shot that starts nearer than this is your own
local SKIP, LEAD = 3, 10 -- studs: your own line starts this far down its way, and comes in over this many
local EMIT = 0.3 -- how much of it is added to what's behind it (low: it keeps its colour at noon)
local BRIGHT = 1.3

local TAILS = 360 -- ribbons followed at once
local TAIL_LIFE = 0.9 -- seconds
local TAIL_PX = 0.0065 -- a ribbon's width at its head for every stud from the eye
local TAIL_END = 0.5 -- ...and at its tail, this much of that
local NEAR_CAP = 0.03 -- the widest it is where it passes nearest the eye, for every stud from the eye there
local TAIL_THIN = 0.12 -- studs
local TAIL_WIDE = 4 -- studs: the widest, unless its caller says
local LEVELS = 15 -- the widths a ribbon steps through
local GROW = 1.3 -- each one this much wider than the last
local SLICE = 32 -- ribbons looked at in a frame

local host: Part? = nil
local lines: { any } = {}
local nextLine = 0
local linesOut = 0
local tails: { any } = {}
local cursor = 0
local conn: RBXScriptConnection? = nil

-- A line's transparency at each step of its fade: the same all along it (PLAIN), or in from
-- clear at its start (SOFT: your own, which starts by your eye).
local PLAIN: { NumberSequence } = table.create(STEPS)
local SOFT: { NumberSequence } = table.create(STEPS)
-- A ribbon's width from its head at one level to its tail at another: made the first time it's
-- wanted (TAPER[head][tail]).
local TAPER: { { NumberSequence } } = table.create(LEVELS)
local TAIL_SEE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(0.6, 0.55),
	NumberSequenceKeypoint.new(1, 1),
})
if GUN_TRAILS then
	for k = 1, STEPS do
		local see = SEE + (1 - SEE) * ((k - 1) / STEPS) ^ 1.6
		PLAIN[k] = NumberSequence.new(see)
		SOFT[k] = NumberSequence.new(1, see)
	end
	for level = 1, LEVELS do
		TAPER[level] = {}
	end
end

local function taper(head: number, tail: number): NumberSequence
	local seq = TAPER[head][tail]
	if not seq then
		seq = NumberSequence.new(TAIL_THIN * GROW ^ (head - 1), TAIL_THIN * GROW ^ (tail - 1))
		TAPER[head][tail] = seq
	end
	return seq
end

local function levelOf(w: number): number
	return math.clamp(math.floor(math.log(math.max(w, TAIL_THIN) / TAIL_THIN) / math.log(GROW) + 1.5), 1, LEVELS)
end

-- Where the eye is. (In Studio, a test's picture taken through tools/studio/cover_cam.luau is
-- drawn from that camera, which is in place only while the frame is drawn: its CoverCF is the
-- eye then, so the picture shows what somebody standing there would see.)
local STUDIO = RunService:IsStudio()
local function eye(): Vector3
	local cam = workspace.CurrentCamera
	if not cam then
		return Vector3.zero
	end
	if STUDIO and cam:GetAttribute("CoverMode") == "world" then
		local cf = cam:GetAttribute("CoverCF")
		if typeof(cf) == "CFrame" then
			return cf.Position
		end
	end
	-- (client/CineView's cinematic view puts its far lens in the camera only while a frame is
	-- drawn: between frames the camera is the game's own, by your shoulder. The eye is the lens,
	-- so your own shot is drawn from the gun as anybody's is and is as wide as the lens sees it.)
	return CineView.eye(cam)
end

-- (In Studio, a test turns the whole of it off and on in one playtest, to weigh a frame with it
-- against one without: workspace's attribute GunTrailsOff. The switch above is the game's.)
local function paused(): boolean
	return STUDIO and workspace:GetAttribute("GunTrailsOff") == true
end

local function hostPart(): Part
	local h = host
	if h and h.Parent then
		return h
	end
	local p = Instance.new("Part")
	p.Name = "GunTrails"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.identity
	p.Parent = workspace
	host = p
	-- (A new host: what was on the old one went with it.)
	table.clear(lines)
	nextLine = 0
	linesOut = 0
	return p
end

local step: (dt: number) -> ()

local function arm()
	if not conn then
		conn = RunService.Heartbeat:Connect(function(dt: number)
			step(dt)
		end)
	end
end

-- Lines ------------------------------------------------------------------------------------------

local function newLine(): any
	local h = hostPart()
	local a0 = Instance.new("Attachment")
	a0.Parent = h
	local a1 = Instance.new("Attachment")
	a1.Parent = h
	local b = Instance.new("Beam")
	b.Name = "GunTrailLine"
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.FaceCamera = true
	b.Segments = 1
	b.LightEmission = EMIT
	b.LightInfluence = 0
	b.Brightness = BRIGHT
	b.Enabled = false
	b.Parent = h
	return { a0 = a0, a1 = a1, beam = b, on = false, t0 = 0, life = LINE_LIFE, step = 0, soft = false }
end

-- One piece of a line: the next of the LINES (the oldest's place, with all of them out).
local function piece(a: Vector3, b: Vector3, wa: number, wb: number, color: ColorSequence, life: number, soft: boolean)
	hostPart()
	nextLine = nextLine % LINES + 1
	local l = lines[nextLine]
	if not l then
		l = newLine()
		lines[nextLine] = l
	end
	if not l.on then
		linesOut += 1
	end
	l.a0.WorldPosition = a
	l.a1.WorldPosition = b
	local beam: Beam = l.beam
	beam.Width0 = wa
	beam.Width1 = wb
	beam.Color = color
	beam.Transparency = if soft then SOFT[1] else PLAIN[1]
	beam.Enabled = true
	l.on = true
	l.t0 = os.clock()
	l.life = life
	l.step = 1
	l.soft = soft
end

local function width(d: number): number
	return math.clamp(PX * d, THIN, WIDE)
end

function Trails.shot(from: Vector3, to: Vector3, color: Color3, life: number?)
	if not GUN_TRAILS or paused() then
		return
	end
	local d = to - from
	local len = d.Magnitude
	if len < 3 then
		return
	end
	local dir = d / len
	local cam = eye()
	local seq = ColorSequence.new(color)
	local lasts = life or LINE_LIFE
	if (from - cam).Magnitude < NEAR then
		-- (Your own: it starts a little down its way and comes in from clear, then the rest.)
		local skip = math.min(SKIP, len * 0.3)
		from += dir * skip
		len -= skip
		local mid = from + dir * math.min(LEAD, len * 0.5)
		local wm = width((mid - cam).Magnitude)
		piece(from, mid, width((from - cam).Magnitude), wm, seq, lasts, true)
		piece(mid, to, wm, width((to - cam).Magnitude), seq, lasts, false)
		arm()
		return
	end
	local d0, d1 = (from - cam).Magnitude, (to - cam).Magnitude
	-- (Where it passes nearest the eye: in two pieces, thin there, if that's well along it.)
	local along = math.clamp((cam - from):Dot(dir), 0, len)
	local mid = from + dir * along
	local dm = (mid - cam).Magnitude
	if along > len * 0.06 and along < len * 0.94 and dm < math.min(d0, d1) * 0.7 then
		local wm = width(dm)
		piece(from, mid, width(d0), wm, seq, lasts, false)
		piece(mid, to, wm, width(d1), seq, lasts, false)
	else
		piece(from, to, width(d0), width(d1), seq, lasts, false)
	end
	arm()
end

-- Ribbons ----------------------------------------------------------------------------------------

local function newTail(h: any): Trail
	local t = Instance.new("Trail")
	t.Name = "GunTrail"
	t.Attachment0 = h.a0
	t.Attachment1 = h.a1
	t.Lifetime = h.life
	t.Color = h.color
	t.Transparency = TAIL_SEE
	t.WidthScale = taper(1, 1)
	t.LightEmission = EMIT
	t.LightInfluence = 0
	t.FaceCamera = true
	t.MinLength = 1.5
	t.Enabled = false
	t.Parent = h.part
	return t
end

function Trails.behind(part: BasePart, color: Color3, wide: number?, life: number?): any
	if not GUN_TRAILS then
		return nil
	end
	-- (Two marks a stud apart: its width is then what its WidthScale says, in studs.)
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = part
	local h: any = {
		part = part,
		a0 = a0,
		a1 = a1,
		color = ColorSequence.new(color),
		life = life or TAIL_LIFE,
		most = wide or TAIL_WIDE,
		trails = {},
		cur = 1,
		level = 0, -- (its head's level and its tail's, as one number)
		at = 0, -- (its place among `tails`; 0: not out)
		hold = false,
		restAt = -math.huge,
		-- (Where its round was, a third of its life apart: `was1` the longest ago, where its
		-- tail is, near enough.)
		was1 = Vector3.zero,
		was2 = Vector3.zero,
		was3 = Vector3.zero,
		wasAt = 0,
	}
	h.trails[1] = newTail(h)
	return h
end

-- How wide ribbon `h` is now, by how far its round is from the eye; and one held back for being
-- by the eye starts once it's clear.
local function look(h: any, cam: Vector3, now: number)
	local pos: Vector3 = h.part.Position
	if now - h.wasAt >= h.life / 3 then
		h.wasAt = now
		h.was1, h.was2, h.was3 = h.was2, h.was3, pos
	end
	local tail: Vector3 = h.was1
	local d = (pos - cam).Magnitude
	local dTail = (tail - cam).Magnitude
	-- (How near the eye it passes between the two.)
	local run = pos - tail
	local len2 = run:Dot(run)
	local k = if len2 > 0.01 then math.clamp((cam - tail):Dot(run) / len2, 0, 1) else 0
	local wHead = math.min(TAIL_PX * d, h.most)
	local wTail = math.min(TAIL_PX * TAIL_END * dTail, h.most)
	local wNear = wTail + (wHead - wTail) * k
	local cap = NEAR_CAP * (tail + run * k - cam).Magnitude
	if wNear > cap then
		wHead *= cap / wNear
		wTail *= cap / wNear
	end
	local head = levelOf(wHead)
	local last = levelOf(wTail)
	local level = head * 100 + last
	local t: Trail = h.trails[h.cur]
	if level ~= h.level then
		h.level = level
		t.WidthScale = taper(head, last)
	end
	if h.hold and d >= NEAR then
		h.hold = false
		h.was1, h.was2, h.was3 = pos, pos, pos -- (its ribbon starts here)
		h.wasAt = now
		t.Enabled = true
	end
end

local function drop(h: any)
	local i = h.at
	if i > 0 then
		local last = tails[#tails]
		tails[i] = last
		last.at = i
		tails[#tails] = nil
		h.at = 0
	end
end

function Trails.wake(h: any)
	if not h or paused() then
		return
	end
	local now = os.clock()
	local t: Trail = h.trails[h.cur]
	if h.at > 0 then
		t.Enabled = false -- (out already: a new flight starts a new ribbon)
		h.restAt = now
	end
	if now - h.restAt < h.life then
		-- (Its last ribbon is still fading where that flight ended: the other one, and that
		-- one is left to fade.)
		h.cur = 3 - h.cur
		t = h.trails[h.cur]
		if not t then
			t = newTail(h)
			h.trails[h.cur] = t
		end
	end
	t:Clear()
	if h.at == 0 then
		if #tails >= TAILS then
			return -- (the cap: this one flies without)
		end
		table.insert(tails, h)
		h.at = #tails
	end
	h.level = 0
	h.hold = true
	local pos: Vector3 = h.part.Position
	h.was1, h.was2, h.was3 = pos, pos, pos
	h.wasAt = now
	look(h, eye(), now)
	arm()
end

function Trails.rest(h: any)
	if not h or h.at == 0 then
		return
	end
	local t: Trail = h.trails[h.cur]
	t.Enabled = false
	h.hold = false
	h.restAt = os.clock()
	drop(h)
end

function Trails.follow(part: BasePart, color: Color3, wide: number?, life: number?): any
	local h = Trails.behind(part, color, wide, life)
	Trails.wake(h)
	return h
end

-- What's out: lines and ribbons (the test's).
function Trails.out(): (number, number)
	return linesOut, #tails
end

-- The step -----------------------------------------------------------------------------------------

function step(_dt: number)
	local now = os.clock()
	if linesOut > 0 then
		for _, l in lines do
			if l.on then
				local k = math.floor((now - l.t0) / l.life * STEPS) + 1
				if k > STEPS then
					l.on = false
					l.beam.Enabled = false
					linesOut -= 1
				elseif k ~= l.step then
					l.step = k
					l.beam.Transparency = if l.soft then SOFT[k] else PLAIN[k]
				end
			end
		end
	end
	local n = #tails
	if n > 0 then
		local cam = eye()
		for _ = 1, math.min(n, SLICE) do
			cursor += 1
			if cursor > #tails then
				cursor = 1
			end
			local h = tails[cursor]
			if not h then
				break
			end
			if h.part.Parent then
				look(h, cam, now)
			else
				drop(h) -- (its part's gone, and its ribbon with it)
			end
		end
	end
	if linesOut <= 0 and #tails == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

return Trails
