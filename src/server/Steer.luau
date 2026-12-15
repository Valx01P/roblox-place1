-- ModuleScript → ServerScriptService.Server.Steer
-- Walkers' local avoidance (server/Minions, server/Monster, Career/Creatures): parked cars and fire
-- on the ground, leg by leg, from flat boxes and circles (no casts; the only rays are a stuck
-- walker's two for a sidestep). Neither can be left to a path: a car's colliders are welded to its
-- root (and off while it drives), the navmesh lags a new fire, and a straight run's one ray from
-- the root slips over a bonnet, past a corner or through glass nothing queries.
--   Cars: every model tagged FreeCar, CareerPoliceCar or SteerAround (Career's old cars), while any
--     of its parts collides (one that's driving has its colliders off: it runs you down, there's
--     nothing to walk round), or while its attr Standing is set (FreeCar's: awake, so its colliders
--     are off, but stopped or crawling, too slow to run anyone down: walked round like a parked
--     one, not into). Its footprint: the box of its visible and colliding parts, flat in its own
--     frame, kept up as it moves (every SYNC seconds).
--   Fire: every BasePart tagged FIRE_TAG (server/Flame's patches, a yard's fire pit), a circle of
--     its Radius attribute (else half its width). Flame also gives a patch a FIRE_LABEL
--     PathfindingModifier: a path agent with Costs = Steer.costs() pays FIRE_COST a stud through it.
--
--   Steer.around(from, to, opts?) -> (leg, how?, side?, key?)   where to walk instead of straight at
--       `to`: round the first parked car in the way (its corner on the shorter side), then off any
--       fire (the heading nearest the leg's that keeps out of it LOOK studs ahead). how: "car" |
--       "fire" | "boxed" (fire every way: on through it) | nil (the way's clear). side (1 | -1) and
--       key (the car, or "fire"): the way round and what it went round; hand them back as opts.side
--       / opts.key and it keeps to that side (round a car unless the other's much shorter; round
--       fire till that side's shut: forget the key once it's clear of fire).
--     opts: radius (the walker's), foot (its feet's height; default from.Y - 3), fire (true: it
--       keeps out of fire), goal (whoever it's after: a car they're up on or a fire they're standing
--       in is no reason to go round), side, key, force (true: only `side`, round that key).
--   Steer.outside(pos, opts?) -> Vector3   pos, or the nearest spot beside the parked car it's in
--       (and with opts.fire, out of the fire): somewhere to walk to that isn't inside one
--   Steer.blocked(pos, opts?) -> boolean   in a parked car's box (or, with opts.fire, a fire)
--   Steer.sidestep(from, toward, side, params?) -> (Vector3, number)   a step aside for a walker
--       that's stuck: to `side` (right of the way it was going is 1) unless the other's clearer
--       (two rays), a little back; and the side it took
--   Steer.costs(costs?) -> { [string]: number }   a path agent's Costs, with the fire's in
--   Steer.report() -> string   parked cars / cars, and fires (Studio: GigglesDebug steer)

local CollectionService = game:GetService("CollectionService")

local Steer = {}

local CAR_TAGS = { "FreeCar", "CareerPoliceCar", "SteerAround" }
local FIRE_TAG = "GroundFire"
local FIRE_LABEL = "Fire"
-- A path's cost a stud through a patch: round it unless that's far longer; through the cheapest
-- if there's no way round (a ring of fire), so a path is never refused for it.
local FIRE_COST = 30
local SYNC = 0.25 -- (the cars: solid or not, and where, this often)
local CAR_PAD = 0.4 -- studs past the walker's radius it keeps off a car's box...
local CORNER = 1.6 -- ...and past that again, where it turns a corner
local FIRE_PAD = 0.6 -- studs past a fire's radius (plus half the walker's) it keeps out
local FIRE_Y = 6 -- (a fire this far above or below doesn't count: Flame's own reach)
local LOOK = 8 -- studs ahead a heading is checked for fire
local HEADINGS = 16
local STEP = 6 -- a sidestep, at most
local SKEW = 1.25 -- (the other side's cost, against the side it's been going)

Steer.FIRE_TAG = FIRE_TAG
Steer.FIRE_LABEL = FIRE_LABEL
Steer.FIRE_COST = FIRE_COST

-- (x, z: its middle, as numbers: cf's own are slow to read, and every walker reads every car's.)
type Rect = { cf: CFrame, x: number, z: number, hx: number, hz: number, y0: number, y1: number, r: number }
type Car = {
	model: Model,
	parts: { BasePart },
	lo: Vector3?, -- the parts' box, in the model's pivot space
	hi: Vector3?,
	dirty: boolean, -- a part added since (a wreck's hull): measure again
	pivot: CFrame?, -- where the footprint was taken
	rect: Rect?,
	solid: boolean,
	conn: RBXScriptConnection?,
}
type Fire = { part: BasePart, at: Vector3, x: number, y: number, z: number, r: number }

local cars: { [Model]: Car } = {}
local fires: { [BasePart]: Fire } = {}
local lastSync = -math.huge
local NO_OPTS = {}

-- The box's corners, as signs.
local CORNERS = {
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
}
-- A footprint's corners in order round it (each one's neighbours are i ± 1).
local SX = { 1, -1, -1, 1 }
local SZ = { 1, 1, -1, -1 }

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function dist(ax: number, az: number, bx: number, bz: number): number
	local dx, dz = bx - ax, bz - az
	return math.sqrt(dx * dx + dz * dz)
end

-- Registry -------------------------------------------------------------------------------------

local function addCar(inst: Instance)
	if not inst:IsA("Model") or cars[inst] then
		return
	end
	local c: Car = {
		model = inst,
		parts = {},
		lo = nil,
		hi = nil,
		dirty = true,
		pivot = nil,
		rect = nil,
		solid = false,
		conn = nil,
	}
	c.conn = inst.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			c.dirty = true
		end
	end)
	cars[inst] = c
end

local function dropCar(inst: Instance)
	local c = cars[inst :: Model]
	if not c then
		return
	end
	if inst:IsDescendantOf(game) then
		for _, tag in CAR_TAGS do
			if CollectionService:HasTag(inst, tag) then
				return -- (still a car by another tag)
			end
		end
	end
	if c.conn then
		c.conn:Disconnect()
	end
	cars[inst :: Model] = nil
end

local function addFire(inst: Instance)
	if not inst:IsA("BasePart") then
		return
	end
	local r = inst:GetAttribute("Radius")
	local at = inst.Position
	fires[inst] = {
		part = inst,
		at = at,
		x = at.X,
		y = at.Y,
		z = at.Z,
		r = if typeof(r) == "number" then r else math.max(inst.Size.X, inst.Size.Z) / 2,
	}
end

local function dropFire(inst: Instance)
	fires[inst :: BasePart] = nil
end

for _, tag in CAR_TAGS do
	CollectionService:GetInstanceAddedSignal(tag):Connect(addCar)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(dropCar)
	for _, inst in CollectionService:GetTagged(tag) do
		addCar(inst)
	end
end
CollectionService:GetInstanceAddedSignal(FIRE_TAG):Connect(addFire)
CollectionService:GetInstanceRemovedSignal(FIRE_TAG):Connect(dropFire)
for _, inst in CollectionService:GetTagged(FIRE_TAG) do
	addFire(inst)
end

-- Footprints -----------------------------------------------------------------------------------

-- Its parts (visible, colliding or queried: a car's own helpers are none of those) and their box.
local function rebuild(c: Car)
	c.dirty = false
	c.pivot = nil
	c.rect = nil
	local pivot = c.model:GetPivot()
	local lo: Vector3? = nil
	local hi: Vector3? = nil
	local parts = {}
	for _, d in c.model:GetDescendants() do
		if
			d:IsA("BasePart")
			and (d.CanCollide or d.CanQuery or d.Transparency < 1)
			and not d:IsA("Seat")
			and not d:IsA("VehicleSeat")
			and d.Size.Magnitude < 80
		then
			table.insert(parts, d)
			local rel = pivot:ToObjectSpace(d.CFrame)
			local half = d.Size / 2
			for _, k in CORNERS do
				local p = rel * (half * k)
				lo = if lo then lo:Min(p) else p
				hi = if hi then hi:Max(p) else p
			end
		end
	end
	c.parts = parts
	c.lo, c.hi = lo, hi
end

-- The box laid flat: its corners in a frame turned only about Y (a wreck on its roof or side
-- included), and the heights it spans.
local function footprint(pivot: CFrame, lo: Vector3, hi: Vector3): Rect
	local look = flat(pivot.LookVector)
	if look.Magnitude < 0.3 then
		look = flat(pivot.UpVector) -- (stood on its nose)
	end
	if look.Magnitude < 0.01 then
		look = Vector3.zAxis
	end
	local o = Vector3.new(pivot.X, 0, pivot.Z)
	local f = CFrame.lookAt(o, o + look.Unit)
	local mid, half = (lo + hi) / 2, (hi - lo) / 2
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	local y0, y1 = math.huge, -math.huge
	for _, k in CORNERS do
		local w = pivot * (mid + half * k)
		local l = f:PointToObjectSpace(Vector3.new(w.X, 0, w.Z))
		x0, x1 = math.min(x0, l.X), math.max(x1, l.X)
		z0, z1 = math.min(z0, l.Z), math.max(z1, l.Z)
		y0, y1 = math.min(y0, w.Y), math.max(y1, w.Y)
	end
	local hx, hz = (x1 - x0) / 2, (z1 - z0) / 2
	local cf = f * CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	local at = cf.Position
	return {
		cf = cf,
		x = at.X,
		z = at.Z,
		hx = hx,
		hz = hz,
		y0 = y0,
		y1 = y1,
		r = math.sqrt(hx * hx + hz * hz),
	}
end

local function refresh(c: Car)
	if c.dirty then
		rebuild(c)
	end
	local solid = c.model:GetAttribute("Standing") == true -- (awake and no faster than a crawl: FreeCar)
	if not solid then
		for _, p in c.parts do
			if p.CanCollide then
				solid = true
				break
			end
		end
	end
	-- (Out in the world: not a template in storage.)
	c.solid = solid and c.lo ~= nil and c.model:IsDescendantOf(workspace)
	if not c.solid then
		return
	end
	local pivot = c.model:GetPivot()
	local was = c.pivot
	if
		was
		and c.rect
		and (was.Position - pivot.Position).Magnitude < 0.05
		and was.LookVector:Dot(pivot.LookVector) > 0.9999
		and was.UpVector:Dot(pivot.UpVector) > 0.9999
	then
		return
	end
	c.pivot = pivot
	c.rect = footprint(pivot, c.lo :: Vector3, c.hi :: Vector3)
end

local function sync()
	local t = os.clock()
	if t - lastSync < SYNC then
		return
	end
	lastSync = t
	for _, c in cars do
		if not pcall(refresh, c) then
			c.solid = false
		end
	end
end

-- Flat geometry ----------------------------------------------------------------------------------

local function loc(r: Rect, p: Vector3): (number, number)
	local l = r.cf:PointToObjectSpace(Vector3.new(p.X, 0, p.Z))
	return l.X, l.Z
end

local function world(r: Rect, x: number, z: number, y: number): Vector3
	local w = r.cf:PointToWorldSpace(Vector3.new(x, 0, z))
	return Vector3.new(w.X, y, w.Z)
end

-- (Liang–Barsky, one side of the box at a time.)
local function clip(p: number, q: number, t0: number, t1: number): (number, number)
	if math.abs(p) < 1e-9 then
		if q < 0 then
			return 1, 0
		end
		return t0, t1
	end
	local r = q / p
	if p < 0 then
		if r > t1 then
			return 1, 0
		end
		return math.max(t0, r), t1
	end
	if r < t0 then
		return 1, 0
	end
	return t0, math.min(t1, r)
end

-- The part of a → b (0..1) inside the box |x| < hx, |z| < hz: t0 < t1 when it goes through it.
local function span(ax: number, az: number, bx: number, bz: number, hx: number, hz: number): (number, number)
	local dx, dz = bx - ax, bz - az
	local t0, t1 = 0, 1
	t0, t1 = clip(-dx, ax + hx, t0, t1)
	t0, t1 = clip(dx, hx - ax, t0, t1)
	t0, t1 = clip(-dz, az + hz, t0, t1)
	t0, t1 = clip(dz, hz - az, t0, t1)
	return t0, t1
end

local function crosses(ax: number, az: number, bx: number, bz: number, hx: number, hz: number): boolean
	local t0, t1 = span(ax, az, bx, bz, hx, hz)
	return t1 - t0 > 1e-4
end

-- A point inside the box (pressed up against the car), out onto its nearest face.
local function faceOut(x: number, z: number, hx: number, hz: number): (number, number)
	if math.abs(x) < hx and math.abs(z) < hz then
		if hx - math.abs(x) < hz - math.abs(z) then
			return (if x < 0 then -1 else 1) * (hx + 0.05), z
		end
		return x, (if z < 0 then -1 else 1) * (hz + 0.05)
	end
	return x, z
end

local function segDist(ax: number, az: number, bx: number, bz: number, px: number, pz: number): number
	local dx, dz = bx - ax, bz - az
	local l2 = dx * dx + dz * dz
	local t = if l2 > 1e-6 then math.clamp(((px - ax) * dx + (pz - az) * dz) / l2, 0, 1) else 0
	return dist(ax + dx * t, az + dz * t, px, pz)
end

-- Does a → a + (dx, dz) come within R of (cx, cz)?
local function enters(ax: number, az: number, dx: number, dz: number, cx: number, cz: number, R: number): boolean
	local fx, fz = ax - cx, az - cz
	local A = dx * dx + dz * dz
	if fx * fx + fz * fz <= R * R then
		return true
	end
	if A < 1e-6 then
		return false
	end
	local t = math.clamp(-(fx * dx + fz * dz) / A, 0, 1)
	local qx, qz = fx + dx * t, fz + dz * t
	return qx * qx + qz * qz < R * R
end

-- Which side of a → b the point c is (1: to its right, as Steer.sidestep's right; -1: left).
local function sideOf(ax: number, az: number, bx: number, bz: number, cx: number, cz: number): number
	return if (bx - ax) * (cz - az) - (bz - az) * (cx - ax) >= 0 then 1 else -1
end

-- Cars ---------------------------------------------------------------------------------------------

local near: { Rect } = {}
local nearCar: { Model } = {}

-- The parked cars by the leg a → b (or by a: a heading off fire), at the walker's height.
local function gather(a: Vector3, b: Vector3, foot: number, pad: number)
	table.clear(near)
	table.clear(nearCar)
	local ax, az, bx, bz = a.X, a.Z, b.X, b.Z
	for model, c in cars do
		local r = c.rect
		if
			c.solid
			and r
			and foot < r.y1 - 0.8 -- (not up on it)
			and foot > r.y0 - 5
			and (
				segDist(ax, az, bx, bz, r.x, r.z) < r.r + pad + CORNER + 1
				or dist(ax, az, r.x, r.z) < r.r + pad + LOOK
			)
		then
			table.insert(near, r)
			table.insert(nearCar, model)
		end
	end
end

local function inAnother(p: Vector3, pad: number, but: Rect): boolean
	for _, r in near do
		if r ~= but then
			local x, z = loc(r, p)
			if math.abs(x) < r.hx + pad and math.abs(z) < r.hz + pad then
				return true
			end
		end
	end
	return false
end

-- Whoever it's after is up on it (the roof, the bonnet): nothing to go round (Minions' Out of reach).
local function onIt(r: Rect, goal: Vector3): boolean
	if goal.Y < r.y1 - 0.5 then
		return false
	end
	local x, z = loc(r, goal)
	return math.abs(x) < r.hx + 1.5 and math.abs(z) < r.hz + 1.5
end

-- The corner of r to make for, going a → b: of those it can see, the one on the shortest way round
-- (that corner, then b, or the next corner along and then b); not one inside another car.
local function corner(r: Rect, a: Vector3, b: Vector3, pad: number, side: number?, force: boolean?): (Vector3?, number?)
	local tx, tz = r.hx + pad, r.hz + pad
	local ax, az = loc(r, a)
	ax, az = faceOut(ax, az, tx, tz)
	local bx, bz = loc(r, b)
	bx, bz = faceOut(bx, bz, tx, tz) -- (someone right up against it: round to their side)
	local cx, cz = tx + CORNER, tz + CORNER
	local best: Vector3? = nil
	local bestCost, bestSide = math.huge, nil
	for i = 1, 4 do
		local x, z = SX[i] * cx, SZ[i] * cz
		local dA = dist(ax, az, x, z)
		if dA < 1.2 or crosses(ax, az, x, z, tx, tz) then
			continue -- (there already, or out of sight round the box)
		end
		local w = world(r, x, z, a.Y)
		if inAnother(w, pad, r) then
			continue
		end
		local cost = dA
		if not crosses(x, z, bx, bz, tx, tz) then
			cost += dist(x, z, bx, bz)
		else
			local around = math.huge
			for _, j in { i % 4 + 1, (i + 2) % 4 + 1 } do
				local nx, nz = SX[j] * cx, SZ[j] * cz
				if not crosses(nx, nz, bx, bz, tx, tz) then
					around = math.min(around, dist(x, z, nx, nz) + dist(nx, nz, bx, bz))
				end
			end
			cost += if around < math.huge then around else dist(x, z, bx, bz) + 2 * (cx + cz)
		end
		local s = sideOf(ax, az, bx, bz, x, z)
		if side and s ~= side then
			if force then
				continue
			end
			cost *= SKEW
		end
		if cost < bestCost then
			best, bestCost, bestSide = w, cost, s
		end
	end
	return best, bestSide
end

-- Does a → b go through any near car (in from a face it's pressed up against)?
local function anyCar(a: Vector3, b: Vector3, pad: number): boolean
	for _, r in near do
		local tx, tz = r.hx + pad, r.hz + pad
		local ax, az = loc(r, a)
		ax, az = faceOut(ax, az, tx, tz)
		local bx, bz = loc(r, b)
		if crosses(ax, az, bx, bz, tx, tz) then
			return true
		end
	end
	return false
end

-- Fire ---------------------------------------------------------------------------------------------

local hotX: { number } = {}
local hotZ: { number } = {}
local hotR: { number } = {}
local hotN = 0

local function blockR(f: Fire, radius: number): number
	return f.r + FIRE_PAD + radius * 0.5
end

-- The fires that matter for a leg of `len` from a: in reach of it, at its height, not one it's
-- standing in (any way's out) and not one whoever it's after is standing in (in it goes).
local function gatherFire(a: Vector3, len: number, radius: number, goal: Vector3?)
	hotN = 0
	local ax, ay, az = a.X, a.Y, a.Z
	local gx, gz = if goal then goal.X else 0, if goal then goal.Z else 0
	for _, f in fires do
		if math.abs(f.y - ay) < FIRE_Y then
			local R = blockR(f, radius)
			local dd = dist(ax, az, f.x, f.z)
			if dd >= R and dd < len + R + LOOK and not (goal and dist(gx, gz, f.x, f.z) < R + 0.5) then
				hotN += 1
				hotX[hotN], hotZ[hotN], hotR[hotN] = f.x, f.z, R
			end
		end
	end
end

local function fireOn(ax: number, az: number, dx: number, dz: number): boolean
	for i = 1, hotN do
		if enters(ax, az, dx, dz, hotX[i], hotZ[i], hotR[i]) then
			return true
		end
	end
	return false
end

local function inFire(p: Vector3, radius: number): boolean
	local px, py, pz = p.X, p.Y, p.Z
	for _, f in fires do
		if math.abs(f.y - py) < FIRE_Y and dist(px, pz, f.x, f.z) < blockR(f, radius) then
			return true
		end
	end
	return false
end

-- API ----------------------------------------------------------------------------------------------

function Steer.around(from: Vector3, to: Vector3, opts: { [string]: any }?): (Vector3, string?, number?, any)
	local o = opts or NO_OPTS
	if flat(to - from).Magnitude < 0.3 then
		return to, nil, nil, nil
	end
	sync()
	local radius = o.radius or 1.2
	local foot = o.foot or (from.Y - 3)
	local pad = radius + CAR_PAD
	local goal: Vector3? = o.goal
	local leg = to
	local how: string?, side: number?, key: any = nil, nil, nil
	gather(from, to, foot, pad)
	-- The first parked car in the way: round it.
	local first: Rect? = nil
	local firstCar: Model? = nil
	local firstT = math.huge
	for i, r in near do
		if goal and onIt(r, goal) then
			continue
		end
		local tx, tz = r.hx + pad, r.hz + pad
		local ax, az = loc(r, from)
		ax, az = faceOut(ax, az, tx, tz)
		local bx, bz = loc(r, to)
		bx, bz = faceOut(bx, bz, tx, tz) -- (right up against its far side: round it, then in)
		local t0, t1 = span(ax, az, bx, bz, tx, tz)
		if t1 - t0 > 1e-4 and t0 < firstT then
			first, firstCar, firstT = r, nearCar[i], t0
		end
	end
	if first then
		local keep = if o.key == firstCar then o.side else nil
		local p, s = corner(first, from, to, pad, keep, o.force)
		if not p and keep and o.force then
			p, s = corner(first, from, to, pad, nil, nil) -- (no way round on that side after all)
		end
		if p then
			leg, how, side, key = p, "car", s, firstCar
		end
	end
	-- Fire on that leg: the heading nearest it that keeps out of every fire (and every car).
	if o.fire then
		local lx, lz = leg.X - from.X, leg.Z - from.Z
		local len = math.sqrt(lx * lx + lz * lz)
		gatherFire(from, len, radius, goal)
		if hotN > 0 and len > 0.3 and fireOn(from.X, from.Z, lx, lz) then
			local base = math.atan2(lz, lx)
			local step = 2 * math.pi / HEADINGS
			local keep = if o.key == "fire" then o.side else nil
			local function pick(only: boolean?): number?
				local bestK: number? = nil
				local bestScore = -math.huge
				for i = 0, HEADINGS - 1 do
					local k = (i + 1) // 2 * (if i % 2 == 1 then 1 else -1) -- (0, 1, -1, 2, -2 ... 8)
					local s = if k > 0 then 1 elseif k < 0 then -1 else 0
					if only and s ~= 0 and s ~= keep then
						continue
					end
					local ang = base + k * step
					local hx, hz = math.cos(ang) * LOOK, math.sin(ang) * LOOK
					if not fireOn(from.X, from.Z, hx, hz) and not anyCar(from, from + Vector3.new(hx, 0, hz), pad) then
						local score = math.cos(k * step) - (if keep and s ~= 0 and s ~= keep then 0.3 else 0)
						if score > bestScore then
							bestK, bestScore = k, score
						end
					end
				end
				return bestK
			end
			-- (Kept to the side it's been going round on, whatever: a long wall's far end looks worse
			-- than turning back, all the way along it. The other way only once there's none.)
			local bestK = pick(keep ~= nil)
			if bestK == nil and keep then
				bestK = pick(false)
			end
			if bestK == nil then
				how = "boxed" -- (fire every way: on through it)
			elseif bestK ~= 0 then
				local ang = base + bestK * step
				leg = from + Vector3.new(math.cos(ang), 0, math.sin(ang)) * LOOK
				how, side, key = "fire", if bestK > 0 then 1 else -1, "fire"
			end
		end
	end
	return leg, how, side, key
end

function Steer.outside(pos: Vector3, opts: { [string]: any }?): Vector3
	local o = opts or NO_OPTS
	sync()
	local radius = o.radius or 1.2
	local pad = radius + CAR_PAD + 0.5
	local p = pos
	local px, py, pz = p.X, p.Y, p.Z
	for _, c in cars do
		local r = c.rect
		if c.solid and r and py < r.y1 + 1 and py > r.y0 - 5 and dist(px, pz, r.x, r.z) < r.r + pad then
			local x, z = loc(r, p)
			local tx, tz = r.hx + pad, r.hz + pad
			if math.abs(x) < tx and math.abs(z) < tz then
				x, z = faceOut(x, z, tx, tz)
				p = world(r, x, z, py)
				px, pz = p.X, p.Z
			end
		end
	end
	if o.fire then
		for _, f in fires do
			local R = blockR(f, radius)
			if math.abs(f.y - py) < FIRE_Y and dist(px, pz, f.x, f.z) < R then
				local off = Vector3.new(px - f.x, 0, pz - f.z)
				local u = if off.Magnitude > 0.05 then off.Unit else Vector3.xAxis
				p = Vector3.new(f.x, py, f.z) + u * (R + 0.8)
				px, pz = p.X, p.Z
			end
		end
	end
	return p
end

function Steer.blocked(pos: Vector3, opts: { [string]: any }?): boolean
	local o = opts or NO_OPTS
	sync()
	local radius = o.radius or 1.2
	local pad = radius * 0.5 -- (a path hugging a car's side is fine: only one into it)
	local px, py, pz = pos.X, pos.Y, pos.Z
	for _, c in cars do
		local r = c.rect
		if c.solid and r and py < r.y1 + 1 and py > r.y0 - 5 and dist(px, pz, r.x, r.z) < r.r + pad then
			local x, z = loc(r, pos)
			if math.abs(x) < r.hx + pad and math.abs(z) < r.hz + pad then
				return true
			end
		end
	end
	return o.fire == true and inFire(pos, radius)
end

function Steer.sidestep(from: Vector3, toward: Vector3, side: number, params: RaycastParams?): (Vector3, number)
	local fwd = flat(toward - from)
	fwd = if fwd.Magnitude > 0.05 then fwd.Unit else Vector3.zAxis
	local right = Vector3.new(-fwd.Z, 0, fwd.X)
	local function room(dir: Vector3): number
		local hit = workspace:Raycast(from, dir * STEP, params)
		return if hit then hit.Distance else STEP
	end
	local s = if side < 0 then -1 else 1
	local a, b = room(right * s), room(-right * s)
	if b > a + 1 then
		s, a = -s, b
	end
	return from + right * s * math.max(a - 1.2, 1.5) - fwd * 1.2, s
end

function Steer.costs(costs: { [string]: number }?): { [string]: number }
	local c = if costs then table.clone(costs) else {}
	if c[FIRE_LABEL] == nil then
		c[FIRE_LABEL] = FIRE_COST
	end
	-- (Career/CopsIndoor's labels on shut doors: a way through for an officer, who opens them; a
	-- wall, as ever, to whoever asks here.)
	c.CopDoor, c.CopForce = math.huge, math.huge
	return c
end

function Steer.report(): string
	sync()
	local n, parked, f = 0, 0, 0
	for _, c in cars do
		n += 1
		if c.solid then
			parked += 1
		end
	end
	for _ in fires do
		f += 1
	end
	return string.format("%d cars (%d parked, steered round) · %d fires", n, parked, f)
end

return Steer
