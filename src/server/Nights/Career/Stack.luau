-- ModuleScript → Server.Nights.Career.Stack
-- Things stood in a space by themselves, tidily (2026-12-16; Shared.CareerHaul, where the owner's
-- words are): a car's trunk emptied into the truck's cargo box by the drop-off bay (Career/TruckLoad),
-- a bag emptied into the sell crate at base camp (Career/Storage).
--
-- Stack.place(K, entries, space) → the models stood, their entries (the same order), the entries
-- there was no room for.
--   • The space is a box in a frame of its own (`frame`, `lo` .. `hi` there: `lo.Y` is its floor's
--     top). It's measured on a grid of CELL studs: over each cell how high what's there already
--     reaches (anything a ray would meet, and every loot model's whole looks), and how low what
--     hangs over it comes (a lamp, a shelf: nothing of the space's own that starts in its upper
--     half is stood on).
--   • Each entry becomes the loot model it is (Loot.spawnAt, the value it carries kept), measured
--     by its whole looks, and is set where it rests lowest: on the floor while there's floor, then
--     on what's there, the least air under it. Among equals: from the `lo.Z` end (`fromFar`: the
--     other), against the `hi.X` side (`toLow`: the other). Upright, facing `face` (radians about
--     the frame's Y), or a quarter turn from it where that's the only way it fits.
--   • Anchored where it stands, as every loot model at rest is: nothing falls, nothing's thrown.
--   • What doesn't fit anywhere isn't made at all: its entry comes back, for the caller to keep.
-- One call is one go, no yield: nothing is half done when it returns.

local CollectionService = game:GetService("CollectionService")

local Stack = {}

local CELL = 0.25 -- studs: the grid's
local GAP = 0.08 -- studs between two things side by side, and round what's there already
local PARK = 600 -- studs over the space: where a thing is made and measured before it's stood
local LOOT_TAG = "CareerLoot"

export type Space = {
	frame: CFrame,
	lo: Vector3,
	hi: Vector3,
	heist: boolean, -- Loot.spawnAt's folder: the heist's, or the base camp's
	skip: { Instance }?, -- what takes no room
	face: number?,
	fromFar: boolean?,
	toLow: boolean?,
}

type Grid = { nx: number, nz: number, floor: { number }, roof: { number } }

-- The box (`cf`, `size`) as one along `frame`'s axes: its least and greatest corners there.
local function span(cf: CFrame, size: Vector3, frame: CFrame): (Vector3, Vector3)
	local rel = frame:ToObjectSpace(cf)
	local half = size / 2
	local r, u, l = rel.RightVector, rel.UpVector, rel.LookVector
	local h = Vector3.new(
		math.abs(r.X) * half.X + math.abs(u.X) * half.Y + math.abs(l.X) * half.Z,
		math.abs(r.Y) * half.X + math.abs(u.Y) * half.Y + math.abs(l.Y) * half.Z,
		math.abs(r.Z) * half.X + math.abs(u.Z) * half.Y + math.abs(l.Z) * half.Z
	)
	return rel.Position - h, rel.Position + h
end

local function isLoot(p: Instance): boolean
	local node: Instance? = p
	while node and node ~= workspace do
		if CollectionService:HasTag(node, LOOT_TAG) then
			return true
		end
		node = node.Parent
	end
	return false
end

-- The space as it is now: the floor and the roof over every cell.
local function survey(space: Space): Grid
	local lo, hi = space.lo, space.hi
	local nx = math.max(1, math.floor((hi.X - lo.X) / CELL + 1e-4))
	local nz = math.max(1, math.floor((hi.Z - lo.Z) / CELL + 1e-4))
	local g: Grid = { nx = nx, nz = nz, floor = table.create(nx * nz, lo.Y), roof = table.create(nx * nz, hi.Y) }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = space.skip or {}
	local upper = lo.Y + (hi.Y - lo.Y) * 0.5
	for _, p in workspace:GetPartBoundsInBox(space.frame * CFrame.new((lo + hi) / 2), hi - lo, params) do
		if p == workspace.Terrain or (p.Transparency >= 1 and not p.CanCollide) then
			continue
		end
		local a, b = span(p.CFrame, p.Size, space.frame)
		if b.Y <= lo.Y + 0.02 or a.Y >= hi.Y then
			continue -- (the floor itself; or all of it over the space)
		end
		local hangs = a.Y >= upper and not isLoot(p)
		local i0 = math.clamp(math.floor((a.X - GAP - lo.X) / CELL), 0, nx - 1)
		local i1 = math.clamp(math.floor((b.X + GAP - lo.X) / CELL), 0, nx - 1)
		local k0 = math.clamp(math.floor((a.Z - GAP - lo.Z) / CELL), 0, nz - 1)
		local k1 = math.clamp(math.floor((b.Z + GAP - lo.Z) / CELL), 0, nz - 1)
		if b.X + GAP < lo.X or a.X - GAP > hi.X or b.Z + GAP < lo.Z or a.Z - GAP > hi.Z then
			continue
		end
		for i = i0, i1 do
			for k = k0, k1 do
				local at = i * nz + k + 1
				if hangs then
					g.roof[at] = math.min(g.roof[at], a.Y)
				else
					g.floor[at] = math.max(g.floor[at], b.Y)
				end
			end
		end
	end
	return g
end

-- `m`'s whole looks about its pivot, along the pivot's own axes: the least and greatest corners.
local function looks(m: Model): (Vector3, Vector3)
	local pivot = m:GetPivot()
	local a = Vector3.new(math.huge, math.huge, math.huge)
	local b = -a
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Transparency < 1 or d.CanCollide) then
			local lo, hi = span(d.CFrame, d.Size, pivot)
			a = a:Min(lo)
			b = b:Max(hi)
		end
	end
	if a.X == math.huge then
		return Vector3.new(-0.5, 0, -0.5), Vector3.new(0.5, 1, 0.5)
	end
	return a, b
end

-- Its footprint turned `yaw` about the pivot: x0, x1, z0, z1.
local function turned(a: Vector3, b: Vector3, yaw: number): (number, number, number, number)
	local c, s = math.cos(yaw), math.sin(yaw)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, x in { a.X, b.X } do
		for _, z in { a.Z, b.Z } do
			local rx, rz = x * c + z * s, -x * s + z * c
			x0, x1 = math.min(x0, rx), math.max(x1, rx)
			z0, z1 = math.min(z0, rz), math.max(z1, rz)
		end
	end
	return x0, x1, z0, z1
end

-- Where a thing `w` by `d` and `tall` rests best: the cell of its least corner, what it rests on
-- and its score (less is better), or nil when it fits nowhere.
local function seat(g: Grid, space: Space, w: number, d: number, tall: number): (number?, number?, number?, number?)
	local cw = math.ceil((w + GAP) / CELL - 1e-4)
	local cd = math.ceil((d + GAP) / CELL - 1e-4)
	if cw > g.nx or cd > g.nz then
		return nil, nil, nil, nil
	end
	local nz = g.nz
	local floor, roof = g.floor, g.roof
	local ground = space.lo.Y
	local bestI, bestK, bestRest, bestScore = nil, nil, nil, math.huge
	local kFrom, kTo, kStep = 0, g.nz - cd, 1
	if space.fromFar then
		kFrom, kTo, kStep = g.nz - cd, 0, -1
	end
	local iFrom, iTo, iStep = g.nx - cw, 0, -1
	if space.toLow then
		iFrom, iTo, iStep = 0, g.nx - cw, 1
	end
	for k = kFrom, kTo, kStep do
		for i = iFrom, iTo, iStep do
			local rest, top, sum = -math.huge, math.huge, 0
			for ii = i, i + cw - 1 do
				local row = ii * nz + 1
				for kk = k, k + cd - 1 do
					local f = floor[row + kk]
					if f > rest then
						rest = f
					end
					sum += f
					local r = roof[row + kk]
					if r < top then
						top = r
					end
				end
			end
			if rest + tall > top or rest + tall > space.hi.Y then
				continue
			end
			local air = rest - sum / (cw * cd) -- (the air under it, on average)
			local score = math.floor((rest - ground + air * 0.6) * 20 + 0.5)
			if score < bestScore then
				bestI, bestK, bestRest, bestScore = i, k, rest, score
				if score == 0 then
					return bestI, bestK, bestRest, bestScore -- (bare floor, the first there is: none better)
				end
			end
		end
	end
	return bestI, bestK, bestRest, bestScore
end

function Stack.place(K: any, entries: { any }, space: Space): ({ Model }, { any }, { any })
	local models: { Model } = {}
	local stood: { any } = {}
	local left: { any } = {}
	if #entries == 0 then
		return models, stood, left
	end
	local g = survey(space)
	local frame = space.frame
	local face = space.face or 0
	local park = CFrame.new((frame * CFrame.new(0, PARK, 0)).Position) * frame.Rotation
	for _, e in entries do
		local ok, m = pcall(K.Loot.spawnAt, e, park, { heist = space.heist })
		if not ok or typeof(m) ~= "Instance" or not m:IsA("Model") then
			table.insert(left, e)
			continue
		end
		local a, b = looks(m)
		local tall = b.Y - a.Y
		local best: { yaw: number, i: number, k: number, rest: number, x0: number, z0: number }? = nil
		local bestScore = math.huge
		for _, yaw in { face, face + math.pi / 2 } do
			local x0, x1, z0, z1 = turned(a, b, yaw)
			local i, k, rest, score = seat(g, space, x1 - x0, z1 - z0, tall)
			if i and k and rest and score and score < bestScore then
				best = { yaw = yaw, i = i, k = k, rest = rest, x0 = x0, z0 = z0 }
				bestScore = score
			end
		end
		if not best then
			m:Destroy()
			table.insert(left, e)
			continue
		end
		local x0, x1, z0, z1 = turned(a, b, best.yaw)
		local cw = math.ceil((x1 - x0 + GAP) / CELL - 1e-4)
		local cd = math.ceil((z1 - z0 + GAP) / CELL - 1e-4)
		-- (its least corner half a gap inside its cells' own)
		local px = space.lo.X + best.i * CELL + GAP / 2 - x0
		local pz = space.lo.Z + best.k * CELL + GAP / 2 - z0
		m:PivotTo(frame * CFrame.new(px, best.rest - a.Y, pz) * CFrame.Angles(0, best.yaw, 0))
		local top = best.rest + tall
		for i = best.i, best.i + cw - 1 do
			for k = best.k, best.k + cd - 1 do
				g.floor[i * g.nz + k + 1] = top
			end
		end
		table.insert(models, m)
		table.insert(stood, e)
	end
	return models, stood, left
end

-- (Studio: how full a space is. The share of its floor with something on it, and how high the
-- highest thing in it reaches over its floor.)
function Stack.fill(space: Space): (number, number)
	local g = survey(space)
	local used, high = 0, 0
	for _, f in g.floor do
		if f > space.lo.Y + 0.02 then
			used += 1
			high = math.max(high, f - space.lo.Y)
		end
	end
	return used / #g.floor, high
end

return Stack
