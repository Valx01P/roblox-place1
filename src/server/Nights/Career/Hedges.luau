--!strict
-- Career/Hedges: a car through a hedge.
--
-- 2026-12-15, the owner: "for some reason we cant run the car thru a bush fence LOL, fix that".
-- A hedge (one long clipped box named "Hedge": a rich yard's, the park's, a landmark's) was a wall
-- to a car. The park's always: it's nobody's building, so Ram never asked Demolish about it. A
-- yard's and a landmark's off a job or met at a crawl; on a job a car was let through one, which
-- stood there whole behind it (Demolish never moves a hedge). Seen in Studio before this: a sedan
-- into the park's hedge at 40 studs/s (30 mph) stopped dead and bounced back.
--
-- THROUGH on: a hedge gives to a car at any speed, anywhere, on a job or off (Ram.onKnock asks
-- here first). The car's own shape is cut out of it: what its body sweeps going across, SIDE
-- studs wider each side. The piece it met goes; what's left of that piece either side stands as
-- hedges of their own (named Hedge, in the same place in the tree; an end under STUB studs
-- isn't left standing), the leaf blocks that no longer have hedge under them go with it, bits
-- of it are thrown the car's way with a puff of torn leaf, and it's heard: a rustle. It costs the
-- car SLOW of its speed and no wear (Ram: with Shared.Vehicles' SOFT_WEAR on, a wall's, as a
-- fence), and the car's own knock is heard as something light.
-- The gap stays for the job: people walk through it, and the next car needn't cut it again. The
-- hedge is whole again at a job's start and at 7 AM, with the rest of what cars knocked down
-- (Ram's restore), and forgotten with its town (Ram's forget).
-- THROUGH off: Ram never asks, and a hedge is what it was to a car.
--
-- Debug: `night ram hedge` (how many hedges cars have cut, in how many pieces they stand, how
-- many leaf blocks are gone).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)

local Hedges = {}

Hedges.THROUGH = true
Hedges.NAME = "Hedge" -- (Neighborhood's, LandmarkKit.hedge's)

local SLOW = 0.1 -- of the car's speed, gone
local SIDE = 0.9 -- studs: the gap's that much wider than what the car sweeps, each side
local STUB = 1.6 -- studs: an end shorter than this isn't left standing
local OVER = 0.5 -- studs: a leaf block may stand that far past its hedge's end (as built: 0.4)
local LEAN = 2.5 -- studs along a stud across, at the most: how far a slanting car's gap is drawn out
local HEADED = 1 -- studs/s: slower, which way it's going isn't known (its footprint is cut)
-- What's thrown: bits of hedge (so many a gap, sized small..big, gone after `life` s)...
local BIT = { least = 4, most = 10, every = 1.5, small = 0.6, big = 1.3, life = 4, up = 9, carry = 0.55, side = 6 }
-- ...and a puff of torn leaf (the server's own emitters, on for `time`: a burst by Emit is only
-- seen where it's called). And heard, once in RUSTLE_GAP s.
local BURST = { time = 0.2, rate = 150, life = 2.2 }
local RUSTLE = { "StalkBrush1", "StalkBrush2", "StalkBrush3" }
local RUSTLE_GAP = 0.25
local FOLDER = "CareerHedgeBits"

type Piece = { lo: number, hi: number } -- along the hedge as built, from its middle
type Leaf = { part: BasePart, lo: number, hi: number, transparency: number }
type Rec = {
	main: BasePart, -- the hedge as built (hidden once it's cut: its pieces are copies)
	cf: CFrame,
	size: Vector3,
	alongX: boolean,
	transparency: number,
	collide: boolean,
	query: boolean,
	touch: boolean,
	shadow: boolean,
	pieces: { [BasePart]: Piece }, -- what stands of it
	leaves: { Leaf },
	cuts: number,
}

local recs: { [BasePart]: Rec } = {} -- by the hedge as built
local pieceOf: { [BasePart]: Rec } = {} -- by that, and by every piece standing
local rng = Random.new()
local rustled = 0

local function along(rec: Rec, v: Vector3): number
	return if rec.alongX then v.X else v.Z
end

local function across(rec: Rec, v: Vector3): number
	return if rec.alongX then v.Z else v.X
end

-- The hedge `part` is, or is a piece of (taken as it stands the first time a car meets it).
local function know(part: BasePart): Rec?
	local rec = pieceOf[part]
	if rec then
		return rec
	elseif part.Name ~= Hedges.NAME then
		return nil
	end
	local size = part.Size
	local alongX = size.X > size.Z
	local half = (if alongX then size.X else size.Z) / 2
	rec = {
		main = part,
		cf = part.CFrame,
		size = size,
		alongX = alongX,
		transparency = part.Transparency,
		collide = part.CanCollide,
		query = part.CanQuery,
		touch = part.CanTouch,
		shadow = part.CastShadow,
		pieces = { [part] = { lo = -half, hi = half } },
		leaves = {},
		cuts = 0,
	}
	for _, c in part:GetChildren() do
		if c:IsA("BasePart") then
			local u = along(rec, rec.cf:PointToObjectSpace(c.Position))
			local h = along(rec, c.Size) / 2
			table.insert(rec.leaves, { part = c, lo = u - h, hi = u + h, transparency = c.Transparency })
		end
	end
	recs[part] = rec
	pieceOf[part] = rec
	return rec
end

-- A piece of `rec` from `lo` to `hi`: a copy of the hedge as built, that long, where it stood.
local function stand(rec: Rec, lo: number, hi: number)
	local p = rec.main:Clone()
	p:ClearAllChildren() -- (its leaves stay the hedge's own: trim)
	local len, mid = hi - lo, (lo + hi) / 2
	p.Size = if rec.alongX then Vector3.new(len, rec.size.Y, rec.size.Z) else Vector3.new(rec.size.X, rec.size.Y, len)
	p.CFrame = rec.cf * (if rec.alongX then CFrame.new(mid, 0, 0) else CFrame.new(0, 0, mid))
	p.Transparency = rec.transparency
	p.CanCollide = rec.collide
	p.CanQuery = rec.query
	p.CanTouch = rec.touch
	p.CastShadow = rec.shadow
	p.Parent = rec.main.Parent
	rec.pieces[p] = { lo = lo, hi = hi }
	pieceOf[p] = rec
end

-- Its leaf blocks: seen while there's a piece under the whole of one.
local function trim(rec: Rec)
	for _, leaf in rec.leaves do
		if not leaf.part.Parent then
			continue
		end
		local on = false
		for _, piece in rec.pieces do
			if leaf.lo >= piece.lo - OVER and leaf.hi <= piece.hi + OVER then
				on = true
				break
			end
		end
		leaf.part.Transparency = if on then leaf.transparency else 1
	end
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local function folder(): Instance
	local f = workspace:FindFirstChild(FOLDER)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER
		f.Parent = workspace
	end
	return f
end

-- What's seen and heard of a gap from `a` to `b`, cut by something going `dir` at `speed`.
local function thrown(rec: Rec, a: number, b: number, dir: Vector3, speed: number)
	local main = rec.main
	local thick, tall = across(rec, rec.size) / 2, rec.size.Y / 2
	local function at(u: number, y: number, w: number): Vector3
		return (rec.cf * (if rec.alongX then CFrame.new(u, y, w) else CFrame.new(w, y, u))).Position
	end
	local side = dir:Cross(Vector3.yAxis)
	local holder = folder()
	local n = math.clamp(math.floor((b - a) / BIT.every), BIT.least, BIT.most)
	for _ = 1, n do
		local s = rng:NextNumber(BIT.small, BIT.big)
		local bit = Instance.new("Part")
		bit.Name = "HedgeBit"
		bit.Size = Vector3.new(s, s * rng:NextNumber(0.6, 1), s * rng:NextNumber(0.7, 1.1))
		bit.CFrame = CFrame.new(
			at(rng:NextNumber(a, b), rng:NextNumber(-tall, tall) * 0.8, rng:NextNumber(-thick, thick))
		) * CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		bit.Color = shade(main.Color, rng:NextNumber(0.85, 1.2))
		bit.Material = main.Material
		bit.TopSurface = Enum.SurfaceType.Smooth
		bit.BottomSurface = Enum.SurfaceType.Smooth
		bit.CanQuery = false -- (no car, shot or sight line meets one)
		bit.CanTouch = false
		bit.CastShadow = false
		bit.CustomPhysicalProperties = PhysicalProperties.new(0.2, 0.8, 0.1)
		bit.Parent = holder
		bit.AssemblyLinearVelocity = dir * math.max(6, speed * BIT.carry * rng:NextNumber(0.6, 1.2))
			+ Vector3.new(0, BIT.up * rng:NextNumber(0.6, 1.4), 0)
			+ side * rng:NextNumber(-BIT.side, BIT.side)
		bit.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
		pcall(function()
			bit:SetNetworkOwner(nil)
		end)
		Debris:AddItem(bit, BIT.life)
	end
	for _, k in { 0.3, 0.7 } do
		local from = at(a + (b - a) * k, 0, 0)
		local att = Instance.new("Attachment")
		att.Name = "CareerHedgeLeaves"
		att.Parent = workspace.Terrain
		att.WorldCFrame = CFrame.lookAt(from, from + dir + Vector3.new(0, 0.45, 0))
		local e = Instance.new("ParticleEmitter")
		-- (A puff of torn leaf, lit by itself: seen in Studio, small flecks in the hedge's own
		-- green, lit by the night, couldn't be seen at all.)
		e.Texture = "rbxasset://textures/particles/smoke_main.dds"
		e.Color = ColorSequence.new(shade(main.Color, 1.7), shade(main.Color, 1.2))
		e.Size = NumberSequence.new(0.8, 1.8)
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(0.6, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = NumberRange.new(0.7, 1.4)
		e.Speed = NumberRange.new(math.max(8, speed * 0.3), math.max(16, speed * 0.65))
		e.SpreadAngle = Vector2.new(65, 50)
		e.EmissionDirection = Enum.NormalId.Front
		e.Drag = 2.5
		e.Acceleration = Vector3.new(0, -5, 0)
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-60, 60)
		e.LightInfluence = 0
		e.Rate = BURST.rate
		e.Parent = att
		task.delay(BURST.time, function()
			e.Enabled = false
		end)
		Debris:AddItem(att, BURST.life)
	end
	local now = os.clock()
	if now - rustled >= RUSTLE_GAP then
		rustled = now
		Net.Event:FireAllClients("Sfx", RUSTLE[rng:NextInteger(1, #RUSTLE)], at((a + b) / 2, 0, 0), {
			Volume = 0.9 * math.clamp(0.6 + speed / 60, 0.6, 1.2),
			PlaybackSpeed = rng:NextNumber(0.95, 1.15),
			RollOffMinDistance = 12,
			RollOffMaxDistance = 160,
		})
	end
end

-- Ram.onKnock's: `part`, a hedge or a piece of one, in the way of `car` going `vel` (flat), met
-- `at`. The share of its speed the car loses going through; nil: it's no hedge of ours (a wall,
-- by Ram's own rules).
function Hedges.cut(part: BasePart, car: Model, vel: Vector3, at: Vector3): number?
	if not Hedges.THROUGH then
		return nil
	end
	local rec = know(part)
	if not rec then
		return nil
	end
	local piece = rec.pieces[part]
	if not piece then
		return 0 -- (the hedge as built, cut already: nothing of it's there)
	end
	local box, body = car:GetBoundingBox()
	local flat = Vector3.new(vel.X, 0, vel.Z)
	local speed = flat.Magnitude
	local dir = Vector3.new(box.LookVector.X, 0, box.LookVector.Z)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.zAxis
	-- (How far along it goes for each stud across: 0 square on, and for one whose way isn't known.)
	local slope = 0
	if speed >= HEADED then
		dir = flat.Unit
		local d = rec.cf:VectorToObjectSpace(dir)
		local du, dw = along(rec, d), across(rec, d)
		slope = if math.abs(dw) > 1e-3 then math.clamp(du / dw, -LEAN, LEAN) else LEAN * math.sign(du)
	end
	-- The gap: where each corner of the body crosses the hedge's two faces, and where it met it.
	local thick = across(rec, rec.size) / 2
	local hit = along(rec, rec.cf:PointToObjectSpace(at))
	local a, b = hit - 1, hit + 1
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = rec.cf:PointToObjectSpace((box * CFrame.new(sx * body.X / 2, 0, sz * body.Z / 2)).Position)
			local u, w = along(rec, p), across(rec, p)
			for _, face in { -thick, thick } do
				local x = u + slope * (face - w)
				a, b = math.min(a, x), math.max(b, x)
			end
		end
	end
	a, b = math.max(a - SIDE, piece.lo), math.min(b + SIDE, piece.hi)
	if a - piece.lo < STUB then
		a = piece.lo
	end
	if piece.hi - b < STUB then
		b = piece.hi
	end
	-- The piece it met goes (the hedge as built is kept, hidden: restore), and its ends stand.
	rec.pieces[part] = nil
	rec.cuts += 1
	if part == rec.main then
		part.Transparency = 1
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
	else
		pieceOf[part] = nil
		part:Destroy()
	end
	if a > piece.lo then
		stand(rec, piece.lo, a)
	end
	if b < piece.hi then
		stand(rec, b, piece.hi)
	end
	trim(rec)
	thrown(rec, a, b, dir, speed)
	return SLOW
end

-- Every hedge a car cut, whole again as built (a job's start, 7 AM). `freeCar`: the cars' own
-- module, told the hedge as built is solid to them again.
function Hedges.restore(freeCar: any?)
	for main, rec in recs do
		for p in rec.pieces do
			if p ~= main then
				p:Destroy()
			end
		end
		if main.Parent then
			main.Transparency = rec.transparency
			main.CanCollide = rec.collide
			main.CanQuery = rec.query
			main.CanTouch = rec.touch
			main.CastShadow = rec.shadow
			for _, leaf in rec.leaves do
				if leaf.part.Parent then
					leaf.part.Transparency = leaf.transparency
				end
			end
			if freeCar and typeof(freeCar.through) == "function" then
				pcall(freeCar.through, main, false)
			end
		end
	end
	table.clear(recs)
	table.clear(pieceOf)
	local f = workspace:FindFirstChild(FOLDER)
	if f then
		f:ClearAllChildren()
	end
end

-- A new town: the old one's hedges went with it.
function Hedges.forget()
	table.clear(recs)
	table.clear(pieceOf)
end

-- (`night ram hedge`)
function Hedges.stats(): string
	local cut, pieces, cuts, gone = 0, 0, 0, 0
	for _, rec in recs do
		if rec.cuts > 0 then
			cut += 1
			cuts += rec.cuts
		end
		for _ in rec.pieces do
			pieces += 1
		end
		for _, leaf in rec.leaves do
			if leaf.part.Parent and leaf.part.Transparency >= 1 and leaf.transparency < 1 then
				gone += 1
			end
		end
	end
	return string.format(
		"hedges through %s · %d cut by cars (%d gaps), standing in %d pieces, %d leaf blocks gone",
		if Hedges.THROUGH then "on" else "off",
		cut,
		cuts,
		pieces,
		gone
	)
end

return Hedges
