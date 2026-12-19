-- ModuleScript → Server.Nights.Career.Neighborhood (folder-module)
-- The rural town (Career's heist), in the Career box (x 3000..5000, z -1000..1000; origin
-- (4000, 0, 0)): a different one every heist (docs/CAREER.md phase 2d, "T: a seeded town").
-- Contracts: docs/CAREER.md ("B → everyone", phase 2's "T + L → everyone", "As built (phase 2, T)").
--   • Layout.luau plans the town for a seed: pure data, checked offline over thousands of seeds.
--     Which of their 2–3 sites the landmarks take (and the roads that come with them), the lots
--     and what stands on each, the street lights and signs, the open ground and the wild ground.
--     This module builds that plan: terrain, roads, lamps, houses (Houses.luau), the vacant lots,
--     the park, the woods, the road graph, and the plots it hands agent L (Landmarks.luau).
--   • Always: Maple Loop with Mill Road across it, County Road 9 out east past the lay-by (where
--     the truck parks) and the field; one Mansion, Police station, Apartments, Abandoned house,
--     shop (TechShop, JewelryStore or Boutique), gas station and park; base camp's corner (local
--     x 600..950, z 600..950) left flat for Career/Base.
--   • Street lights every LIGHT_GAP along every road, two at each junction, round the turning
--     circles: warm sodium, one wide cone each, every one lit (the user wants the town well lit).
--     Only the abandoned house's lane has its one unsteady lamp, at the dark end.
--   • Re-entrant: `Neighborhood.destroy(root)` takes the town down (its folder and L's); a build
--     fills the box's terrain again first (all but base camp's corner, once Base is there) and
--     refills `out` in place. Nothing is kept here between builds: a build's working set is its
--     own `Town` record.
-- Local coordinates: world = O + (x, y, z). The ground is terrain: filled to y 0, so its surface
-- (and every "ground" Y below) is measured once the terrain is in (≈ 2).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local Parts = require(script.Parts)
local Houses = require(script.Houses)
local OutLooks = require(script.OutLooks)
local HomeGuns = require(script.Parent.HomeGuns) -- (an armed owner's yard sign, and which lots have one)
local GreenLooks = require(script.GreenLooks)
local Furniture = require(script.Furniture)
local Layout = require(script.Layout)
local Field = require(script.Field)
local Nature = require(script.Parent.Parent.Parent.Map.Nature)
local Search = require(script.Parent.Parent.Parent.Search)

local Neighborhood = {}

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

type Rect = Layout.Rect
type Plan = Layout.Plan

local O = Vector3.new(4000, 0, 0)
local REGION = Layout.REGION
local ROAD_HALF = Layout.ROAD_HALF
local SHOULDER = Layout.SHOULDER
local FL = Houses.FL
local PLAY, BASE, FIELD, LAYBY, RAILS = Layout.PLAY, Layout.BASE, Layout.FIELD, Layout.LAYBY, Layout.RAILS
local MILL_Z = Layout.MILL_Z
local POLICE_IN = Layout.POLICE_IN
local inRect = Layout.inRect
-- Base camp's corner of the box (x, z ≥ this): Career/Base grounds it, and again after a rebuild,
-- so a rebuild's terrain fill leaves it alone.
local BASE_CORNER = 580

-- White edge lines down both sides of every road in town (2026-12-13: a look to try; the strips
-- are planned by Layout.edgeLines). `false` gives exactly the roads as they were before: County
-- Road 9's edge lines only, from past the lay-by on.
local EDGE_LINES_EVERYWHERE = true
-- Two bands of twine round each hay bale in the field (2026-12-14, the look pass: a bale was one
-- plain cylinder). `false`: the bales as they were.
local BALE_TWINE = true
-- The field by the lay-by filled in (2026-12-14, the owner: "another thing, part of the map like
-- next to the truck, there's like a big empty field dude"): a farm track through the fence's gap,
-- a lean-to and its yard, a power line, windrows of bales, a hedgerow down the far sides, and
-- clumps of trees on the bare lawn north of the road (Neighborhood/Field.luau has the list).
-- `false`: the field exactly as it was (the rows, the fence along the road, nine bales). Field
-- draws from dice of its own, so nothing else in the town moves either way.
local FIELD_FILLED = true

-- Street lamps: one shadowless sodium cone each (the 4.5 / 125° was tuned live 2026-12-11; the
-- range now reaches the cone's edge at full strength, since local lights don't fall off before
-- 0.75 × range). Corner lamps throw wider for the junctions; the park's are lower and gentler.
type LampSpec = { range: number, angle: number, brightness: number }
local LAMP: LampSpec = { range = 52, angle = 125, brightness = 4.5 }
local CORNER_LAMP: LampSpec = { range = 58, angle = 140, brightness = 4.5 }
local PARK_LAMP: LampSpec = { range = 40, angle = 150, brightness = 3.5 }

-- One build's working set: nothing in it outlives the build but what's handed out on `out`.
type Town = {
	plan: Plan,
	G: number, -- the ground's surface Y (measured once the terrain's in)
	streetLights: { BasePart }, -- (out.StreetLights)
	rocks: { CFrame }, -- (out.Rocks)
	keepOut: { Rect }, -- the lots, the plots, the park (local AABBs): the woods keep out of them
	seed: number, -- (the field's own dice are seeded from it: Neighborhood/Field)
}

local function V2(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function W(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function hash(x: number, z: number): number
	local n = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return n - math.floor(n)
end

local function grow(r: Rect, m: number): Rect
	return { x0 = r.x0 - m, x1 = r.x1 + m, z0 = r.z0 - m, z1 = r.z1 + m }
end

-- Terrain ---------------------------------------------------------------------------------------------

local Terrain = workspace.Terrain
local PAVED = {
	[M.Asphalt] = true,
	[M.Concrete] = true,
	[M.Pebble] = true,
	[M.Pavement] = true,
}

-- Repaints the top soil layer over a local rectangle: `pick(x, z, current)` returns the new
-- material or nil (leave it). (Fill-paint barely lands: see the engine notes; this rewrites voxels.)
local function paint(
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	pick: (number, number, Enum.Material) -> Enum.Material?
)
	x0, z0 = math.max(x0, -REGION), math.max(z0, -REGION)
	x1, z1 = math.min(x1, REGION), math.min(z1, REGION)
	-- Chunked so each read/write stays small.
	local step = 128
	local cx = x0
	while cx < x1 do
		local cz = z0
		while cz < z1 do
			local ax, az = cx, cz
			local bx, bz = math.min(cx + step, x1), math.min(cz + step, z1)
			local lo = O + Vector3.new(math.floor(ax / 4) * 4, -4, math.floor(az / 4) * 4)
			local hi = O + Vector3.new(math.ceil(bx / 4) * 4, 0, math.ceil(bz / 4) * 4)
			if hi.X - lo.X >= 4 and hi.Z - lo.Z >= 4 then
				local region = Region3.new(lo, hi)
				local mats, occ = Terrain:ReadVoxels(region, 4)
				local changed = false
				for i = 1, #mats do
					local column, filled = mats[i][1], occ[i][1]
					local x = lo.X - O.X + (i - 0.5) * 4
					for k = 1, #column do
						if filled[k] > 0 then
							local z = lo.Z - O.Z + (k - 0.5) * 4
							local m = pick(x, z, column[k])
							if m and m ~= column[k] then
								column[k] = m
								changed = true
							end
						end
					end
				end
				if changed then
					Terrain:WriteVoxels(region, 4, mats, occ)
				end
			end
			cz += step
		end
		cx += step
	end
end

-- Paint a rotated rectangle: centre c, unit right r / forward f (local XZ), half sizes.
local function paintBox(
	c: Vector2,
	r: Vector2,
	f: Vector2,
	hw: number,
	hd: number,
	pick: (number, number, Enum.Material) -> Enum.Material?
)
	local reach = math.sqrt(hw * hw + hd * hd) + 4
	paint(c.X - reach, c.Y - reach, c.X + reach, c.Y + reach, function(x, z, cur)
		local d = V2(x, z) - c
		if math.abs(d:Dot(r)) <= hw and math.abs(d:Dot(f)) <= hd then
			return pick(x, z, cur)
		end
		return nil
	end)
end

local function shoulder(x: number, z: number): Enum.Material
	return if hash(x, z) < 0.55 then M.Pebble else M.Ground
end

local function paintRoads(plan: Plan)
	for _, s in plan.segs do
		local r = s.road
		local walk = if r.sidewalks then 5 else 0
		local pad = ROAD_HALF + SHOULDER + walk + 4
		local x0, x1 = math.min(s.a.X, s.b.X) - pad, math.max(s.a.X, s.b.X) + pad
		local z0, z1 = math.min(s.a.Y, s.b.Y) - pad, math.max(s.a.Y, s.b.Y) + pad
		paint(x0, z0, x1, z1, function(x, z, cur)
			local d = Layout.segDist(V2(x, z), s.a, s.b)
			if d <= ROAD_HALF then
				-- (A worn road: patches of gravel and bare earth through the asphalt.)
				if r.worn and hash(x * 0.7, z * 1.3) < 0.12 then
					return shoulder(x, z)
				end
				return M.Asphalt
			elseif d <= ROAD_HALF + walk and not PAVED[cur] then
				return M.Concrete
			elseif d <= ROAD_HALF + walk + SHOULDER and not PAVED[cur] then
				return shoulder(x, z)
			end
			return nil
		end)
	end
	for _, ct in plan.courts do
		local reach = ct.r + SHOULDER + 4
		paint(ct.c.X - reach, ct.c.Y - reach, ct.c.X + reach, ct.c.Y + reach, function(x, z, cur)
			local d = (V2(x, z) - ct.c).Magnitude
			if d <= ct.r then
				if ct.gravel then
					return if hash(x, z) < 0.75 then M.Pebble else M.Ground
				end
				return M.Asphalt
			elseif d <= ct.r + SHOULDER and not PAVED[cur] then
				return shoulder(x, z)
			end
			return nil
		end)
	end
end

local function inCore(plan: Plan, x: number, z: number, m: number?): boolean
	for _, r in plan.core do
		if inRect(r, x, z, m) then
			return true
		end
	end
	return false
end

-- The bare box: ground 20 deep, its top layer grass (fill top y 0: the walking surface sits ≈ 2),
-- and nothing above it (a rebuild's old hills). `keepBase`: leave base camp's corner to Base.
local function fillGround(keepBase: boolean)
	local blocks: { Rect } = if keepBase
		then {
			{ x0 = -REGION, x1 = BASE_CORNER, z0 = -REGION, z1 = REGION },
			{ x0 = BASE_CORNER, x1 = REGION, z0 = -REGION, z1 = BASE_CORNER },
		}
		else { { x0 = -REGION, x1 = REGION, z0 = -REGION, z1 = REGION } }
	for _, b in blocks do
		local mid = W((b.x0 + b.x1) / 2, 0, (b.z0 + b.z1) / 2)
		local w, d = b.x1 - b.x0, b.z1 - b.z0
		Terrain:FillBlock(CFrame.new(mid + Vector3.new(0, 16, 0)), Vector3.new(w, 32, d), M.Air)
		Terrain:FillBlock(CFrame.new(mid + Vector3.new(0, -14, 0)), Vector3.new(w, 20, d), M.Ground)
		Terrain:FillBlock(CFrame.new(mid + Vector3.new(0, -2, 0)), Vector3.new(w, 4, d), M.Grass)
	end
end

-- Park layout (planned before the terrain: its paths and beds are painted) ----------------------------

local PLAZA_R = 18 -- the paved circle round the fountain
local RING_R = 52 -- the ring path's middle
local PATH_W = 3.5 -- a path's half width
local BED_AT = 33 -- the flower beds, on the diagonals
local BED_R = 4.6

type ParkPlan = {
	c: Vector2,
	hw: number,
	hd: number,
	site: string,
	feature: string, -- "gazebo" | "playground"
	spot: Vector2, -- (its middle, in one corner)
	toMid: Vector2, -- (unit: from it toward the fountain)
	lamps: { Vector2 },
	benches: { { p: Vector2, face: Vector2 } },
	bins: { Vector2 },
	beds: { Vector2 },
	bushes: { Vector2 },
	trees: { Vector2 },
}

-- The park fills its block (Layout's `plan.park`): the fountain in a paved plaza, a ring path, a
-- path straight through between the two roads it lies between (always z: both sites sit between
-- the loop and Mill Road), lawns, trees, beds, benches, bins, a gazebo or a small playground in
-- one corner with a path out to it, lamps along the paths and by the corner.
local function parkLayout(p: { [string]: any }, rng: Random): ParkPlan
	local c: Vector2 = p.c
	local hw, hd = p.size.X / 2, p.size.Y / 2
	local sx = if rng:NextNumber() < 0.5 then -1 else 1
	local sz = if rng:NextNumber() < 0.5 then -1 else 1
	local spot = c + V2(sx * (hw - 30), sz * (hd - 30))
	local toMid = (c - spot).Unit
	local pk: ParkPlan = {
		c = c,
		hw = hw,
		hd = hd,
		site = p.site,
		feature = if rng:NextNumber() < 0.5 then "gazebo" else "playground",
		spot = spot,
		toMid = toMid,
		lamps = {},
		benches = {},
		bins = {},
		beds = {},
		bushes = {},
		trees = {},
	}
	local side = PATH_W + 2.5
	for k = 0, 3 do
		local a = math.pi / 4 + k * math.pi / 2
		local dir = V2(math.cos(a), math.sin(a))
		-- (The ring's lamps sit a little off the diagonals: clear of the path out to the corner.)
		local la = a + math.rad(12)
		table.insert(pk.lamps, c + V2(math.cos(la), math.sin(la)) * (RING_R + side))
		table.insert(pk.beds, c + dir * BED_AT)
		table.insert(pk.benches, { p = c + dir * (PLAZA_R - 2.5), face = -dir })
		local rb = c + dir * (RING_R - side)
		table.insert(pk.benches, { p = rb, face = dir })
		table.insert(pk.bins, rb + V2(-dir.Y, dir.X) * 4.5)
	end
	-- (Along the paths, between the plaza and the ring; and one by the corner's path.)
	for _, q in { V2(side, 31), V2(-side, -31), V2(31, -side), V2(-31, side) } do
		table.insert(pk.lamps, c + q)
	end
	local across = V2(-toMid.Y, toMid.X)
	table.insert(pk.lamps, spot + toMid * 16 + across * 4)
	table.insert(pk.bins, spot + toMid * 12 - across * 4)
	-- Bushes in the other three corners (cover).
	for _, s in { V2(-1, -1), V2(1, -1), V2(-1, 1), V2(1, 1) } do
		if s.X ~= sx or s.Y ~= sz then
			table.insert(pk.bushes, c + V2(s.X * (hw - 8), s.Y * (hd - 8)))
		end
	end
	-- Trees on the outer lawns: clear of the paths, the lamps, the bushes and the corner.
	for _ = 1, 260 do
		if #pk.trees >= 11 then
			break
		end
		local q = V2(rng:NextNumber(-hw + 10, hw - 10), rng:NextNumber(-hd + 10, hd - 10))
		local at = c + q
		local ok = q.Magnitude > RING_R + 12
			and math.abs(q.X) > PATH_W + 9
			and math.abs(q.Y) > PATH_W + 9
			and (at - spot).Magnitude > 26
		for _, o in pk.trees do
			ok = ok and (o - at).Magnitude >= 18
		end
		for _, o in pk.lamps do
			ok = ok and (o - at).Magnitude >= 9
		end
		for _, o in pk.bushes do
			ok = ok and (o - at).Magnitude >= 9
		end
		if ok then
			table.insert(pk.trees, at)
		end
	end
	return pk
end

-- The park's ground: paved paths (the through path runs on to the road's edge), soil in the beds,
-- bark under the playground, and the rest mown lawn.
local function paintPark(pk: ParkPlan)
	local c = pk.c
	local dir = (pk.spot - c).Unit
	local spurA, spurB = c + dir * RING_R, pk.spot - dir * 9
	local playground = pk.feature == "playground"
	paint(c.X - pk.hw, c.Y - pk.hd - 8, c.X + pk.hw, c.Y + pk.hd + 8, function(x, z, cur)
		if cur == M.Asphalt or cur == M.Concrete then
			return nil
		end
		local p = V2(x, z)
		local q = p - c
		if math.abs(q.X) <= PATH_W then
			return if math.abs(q.Y) <= pk.hd + 6 then M.Pavement else nil
		end
		if math.abs(q.X) > pk.hw or math.abs(q.Y) > pk.hd then
			return nil
		end
		local d = q.Magnitude
		if d <= PLAZA_R or math.abs(d - RING_R) <= PATH_W or (math.abs(q.Y) <= PATH_W and d <= RING_R) then
			return M.Pavement
		end
		if Layout.segDist(p, spurA, spurB) <= 2.2 then
			return M.Pavement
		end
		for _, b in pk.beds do
			if (p - b).Magnitude <= BED_R then
				return M.Ground
			end
		end
		if (p - pk.spot).Magnitude <= (if playground then 14 else 9) then
			return if playground then M.Ground else M.Pavement
		end
		return M.Grass
	end)
end

-- Terrain: the ground, hills out in the woods, the roads, the lay-by, the field, the rail line's
-- ballast, the abandoned plot's weeds, the park.
local function terrain(town: Town, rng: Random, pk: ParkPlan, keepBase: boolean)
	local plan = town.plan
	fillGround(keepBase)
	-- Low hills out in the woods, clear of the town, the roads, the plots, the rails and base camp.
	local hills = 0
	for _ = 1, 120 do
		if hills >= 14 then
			break
		end
		local r = rng:NextNumber(70, 150)
		local h = rng:NextNumber(5, 14)
		local reach = math.sqrt(math.max(0, r * r - (r - h) ^ 2))
		local x = rng:NextNumber(PLAY.x0 + reach * 0.5, PLAY.x1 - reach * 0.5)
		local z = rng:NextNumber(PLAY.z0 + reach * 0.5, PLAY.z1 - reach * 0.5)
		local clear = not inCore(plan, x, z, reach + 30)
			and Layout.roadDist(plan, x, z) > reach + 40
			and not inRect(BASE, x, z, reach + 40)
			and not (x > RAILS.x0 - reach and x < RAILS.x1 + reach and math.abs(z - RAILS.z) < reach + 12)
			and math.abs(x) + reach < REGION
			and math.abs(z) + reach < REGION
		if clear then
			for _, k in town.keepOut do
				if inRect(k, x, z, reach + 30) then
					clear = false
					break
				end
			end
		end
		if clear then
			Terrain:FillBall(O + Vector3.new(x, -r + h, z), r, M.Ground)
			local lo = O + Vector3.new(x - reach - 4, -8, z - reach - 4)
			Terrain:ReplaceMaterial(
				Region3.new(lo, lo + Vector3.new(reach * 2 + 8, h + 12, reach * 2 + 8)):ExpandToGrid(4),
				4,
				M.Ground,
				if rng:NextNumber() < 0.5 then M.Grass else M.LeafyGrass
			)
			hills += 1
		end
	end
	-- Leaf litter and bare earth on the woods floor.
	for _ = 1, 70 do
		local x, z = rng:NextNumber(PLAY.x0, PLAY.x1), rng:NextNumber(PLAY.z0, PLAY.z1)
		if not inCore(plan, x, z, 30) and Layout.roadDist(plan, x, z) > 40 and not inRect(BASE, x, z, 60) then
			local w, d = rng:NextInteger(8, 28) * 4, rng:NextInteger(8, 28) * 4
			local lo = O + Vector3.new(math.floor((x - w / 2) / 4) * 4, -4, math.floor((z - d / 2) / 4) * 4)
			Terrain:ReplaceMaterial(
				Region3.new(lo, lo + Vector3.new(w, 4, d)),
				4,
				M.Grass,
				if rng:NextNumber() < 0.75 then M.LeafyGrass else M.Ground
			)
		end
	end
	paintRoads(plan)
	-- The lay-by (gravel), the field's ploughed rows, the rail line's ballast.
	paint(LAYBY.x0, LAYBY.z0, LAYBY.x1, LAYBY.z1, function(x, z, cur)
		if inRect(LAYBY, x, z) and cur ~= M.Asphalt then
			return if hash(x, z) < 0.8 then M.Pebble else M.Ground
		end
		return nil
	end)
	paint(FIELD.x0, FIELD.z0, FIELD.x1, FIELD.z1, function(x, z)
		if not inRect(FIELD, x, z) then
			return nil
		end
		local row = (x - FIELD.x0) % 12
		if row < 5 then
			return if hash(x, z) < 0.15 then M.LeafyGrass else M.Ground
		end
		return if hash(x, z) < 0.3 then M.Mud else M.LeafyGrass
	end)
	if FIELD_FILLED then
		Field.ground(paint, hash, PAVED) -- (the farm track and the yard's trodden ground)
	end
	paint(RAILS.x0, RAILS.z - 5, RAILS.x1, RAILS.z + 5, function(x, z, cur)
		if math.abs(z - RAILS.z) <= 4 and not PAVED[cur] then
			return if hash(x, z) < 0.7 then M.Pebble else M.Ground
		end
		return nil
	end)
	-- The abandoned house's plot, gone to weeds (the other plots are paved by their builders).
	local weeds = plan.plots.Abandoned
	if weeds then
		local b = weeds.box
		paintBox(b.c, b.r, b.f, b.hw, b.hd, function(x, z, cur)
			if cur == M.Asphalt then
				return nil
			end
			return if hash(x, z) < 0.3 then M.Ground else M.LeafyGrass
		end)
	end
	paintPark(pk)
end

-- Measured once the terrain has settled (rays miss terrain written the same frame).
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include

local function groundAt(town: Town, x: number, z: number): number
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local hit = workspace:Raycast(O + Vector3.new(x, 120, z), Vector3.new(0, -200, 0), groundRay)
	return if hit then hit.Position.Y else town.G
end

-- Road furniture -----------------------------------------------------------------------------------------

local function nearStop(plan: Plan, p: Vector2, d: number): boolean
	for _, j in plan.stops do
		if (p - j).Magnitude < d then
			return true
		end
	end
	return false
end

local function lines(town: Town, parent: Instance, r: Layout.Road)
	local G = town.G
	local pts = r.points
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		local dir = (b - a) / len
		if r.lines then
			local s = 4
			while s + 6 < len do
				local mid = a + dir * (s + 3)
				if not nearStop(town.plan, mid, ROAD_HALF + 10) then
					deco(
						parent,
						Vector3.new(0.45, 0.06, 6),
						CFrame.lookAt(W(mid.X, G + 0.03, mid.Y), W(mid.X + dir.X, G + 0.03, mid.Y + dir.Y)),
						C.Yellow,
						M.SmoothPlastic,
						{ Name = "Line" }
					)
				end
				s += 14
			end
		end
		-- (County Road 9's white edge lines, out of town: from the lay-by's stretch on. Every
		-- road's are `edgeLines`, below, when EDGE_LINES_EVERYWHERE is on.)
		if r.edges and i > 1 and not EDGE_LINES_EVERYWHERE then
			local n = V2(-dir.Y, dir.X)
			for _, side in { -1, 1 } do
				local m = (a + b) / 2 + n * side * (ROAD_HALF - 0.8)
				deco(
					parent,
					Vector3.new(0.4, 0.06, len),
					CFrame.lookAt(W(m.X, G + 0.03, m.Y), W(m.X + dir.X, G + 0.03, m.Y + dir.Y)),
					C.White,
					M.SmoothPlastic,
					{ Name = "EdgeLine" }
				)
			end
		end
	end
end

-- EDGE_LINES_EVERYWHERE: the white line down both edges of every road, in the strips Layout
-- plans (they stop at a junction's corners, turn the bends and ring the asphalt turning circles).
-- The same parts as County Road 9's always were: no collision, no shadow.
local function edgeLines(town: Town, parent: Instance)
	local y = town.G + 0.03
	for _, s in Layout.edgeLines(town.plan) do
		local mid = (s.a + s.b) / 2
		deco(
			parent,
			Vector3.new(Layout.EDGE_W, 0.06, (s.b - s.a).Magnitude),
			CFrame.lookAt(W(mid.X, y, mid.Y), W(s.b.X, y, s.b.Y)),
			C.White,
			M.SmoothPlastic,
			{ Name = "EdgeLine" }
		)
	end
end

-- A sodium street light on the shoulder at `l.p`, its arm reaching over the road along `toRoad`.
-- `mood` "unsteady": lit, but the client keeps it stuttering (the abandoned house's lane).
local function streetLight(town: Town, parent: Instance, l: Layout.Lamp)
	local spec = if l.corner then CORNER_LAMP else LAMP
	local p, toRoad = l.p, l.toRoad
	local m = Parts.model("StreetLight", parent)
	local base = W(p.X, town.G - 0.4, p.Y)
	local h = 18
	Parts.post(m, base, h + 0.4, 0.7, C.Pole, M.Metal)
	local reach = 5
	local tip = base + Vector3.new(toRoad.X * reach, h + 0.4, toRoad.Y * reach)
	Parts.beam(m, base + Vector3.new(0, h + 0.2, 0), tip, 0.35, 0.35, C.Pole, M.Metal)
	local look = CFrame.lookAt(tip, tip + Vector3.new(toRoad.X, 0, toRoad.Y))
	local head = part(m, Vector3.new(1.6, 0.6, 3), look * CFrame.new(0, -0.1, -0.8), C.Lamp, M.Metal, {
		Name = "Head",
		CastShadow = false,
	})
	deco(m, Vector3.new(1.2, 0.12, 2.2), look * CFrame.new(0, -0.45, -0.8), C.Sodium, M.Neon, { Name = "Lens" })
	CollectionService:AddTag(head, "CareerStreetLight")
	table.insert(town.streetLights, head)
	if l.mood == "unsteady" then
		head:SetAttribute("Unsteady", true)
	end
	-- Down onto the road: one wide sodium cone (no shadows: it's outside). The neon lens is the
	-- glow you see from down the street. (Every one lit: the user wants the town well lit.)
	Parts.spotLight(head, Enum.NormalId.Bottom, spec.range, spec.angle, spec.brightness, C.Sodium, false)
	OutLooks.streetLight(m, W(p.X, town.G, p.Y), h, Vector3.new(toRoad.X, 0, toRoad.Y), reach, look) -- (its footing, base and head: OutLooks' "streetlight")
	Parts.breakable(m, "Lamp") -- (a car takes it down, and its light with it: Career/Ram)
end

local function signBlades(blade: BasePart, text: string, color: Color3)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 1
		gui.Parent = blade
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = string.upper(text)
		label.TextScaled = true
		label.Font = Enum.Font.SourceSansBold
		label.TextColor3 = color
		label.Parent = gui
	end
end

local function sign(town: Town, parent: Instance, s: { [string]: any })
	local G = town.G
	local p: Vector2 = s.p
	local m = Parts.model("StreetSign", parent)
	Parts.post(m, W(p.X, G - 0.4, p.Y), 9.6, 0.3, C.Steel, M.Metal)
	local brackets: { CFrame } = {} -- (OutLooks' "streetlight": where each blade meets the post)
	for i, text in s.names do
		local blade = part(
			m,
			Vector3.new(5.6, 0.9, 0.12),
			CFrame.new(W(p.X, G + 8.6 - (i - 1) * 1.1, p.Y)) * CFrame.Angles(0, s.yaw + (i - 1) * math.pi / 2, 0),
			Color3.fromRGB(40, 92, 60),
			M.Metal,
			{ Name = "Blade" }
		)
		signBlades(blade, text, Color3.fromRGB(226, 230, 224))
		table.insert(brackets, blade.CFrame) -- (OutLooks' "streetlight")
	end
	OutLooks.streetSign(m, W(p.X, G, p.Y), 9.2, brackets) -- (a footing, a cap, a clamp over and under each blade: OutLooks' "streetlight")
	Parts.breakable(m, "Sign")
end

-- Houses -------------------------------------------------------------------------------------------------

local SIDINGS = {
	white = Color3.fromRGB(206, 204, 196),
	blue = Color3.fromRGB(124, 146, 168),
	yellow = Color3.fromRGB(198, 178, 112),
	green = Color3.fromRGB(124, 146, 112),
	red = Color3.fromRGB(138, 64, 54),
	grey = Color3.fromRGB(128, 130, 132),
	tan = Color3.fromRGB(172, 150, 118),
	brick = Color3.fromRGB(132, 74, 60),
	cream = Color3.fromRGB(204, 190, 160),
	["dark blue"] = Color3.fromRGB(88, 102, 124),
	["pale green"] = Color3.fromRGB(162, 180, 158),
	brown = Color3.fromRGB(112, 88, 66),
	sage = Color3.fromRGB(140, 154, 130),
	-- (the Hood's, sun-bleached and grimy)
	["faded blue"] = Color3.fromRGB(116, 126, 134),
	["faded green"] = Color3.fromRGB(120, 128, 106),
	["dirty white"] = Color3.fromRGB(168, 164, 148),
	rust = Color3.fromRGB(124, 84, 66),
	["peeling grey"] = Color3.fromRGB(134, 134, 128),
	["stained yellow"] = Color3.fromRGB(168, 154, 112),
}
local PAINTS = {
	Color3.fromRGB(214, 206, 190),
	Color3.fromRGB(200, 196, 178),
	Color3.fromRGB(196, 186, 170),
	Color3.fromRGB(186, 192, 180),
	Color3.fromRGB(206, 196, 176),
	Color3.fromRGB(190, 184, 190),
}
local DINGY = {
	Color3.fromRGB(176, 166, 140),
	Color3.fromRGB(160, 156, 134),
	Color3.fromRGB(150, 146, 128),
}
local DOORS = {
	Color3.fromRGB(120, 52, 46),
	Color3.fromRGB(52, 64, 88),
	Color3.fromRGB(210, 206, 196),
	Color3.fromRGB(110, 78, 52),
	Color3.fromRGB(58, 74, 58),
}

-- A lot's frame (y 0: the caller lifts it to the ground) and its house's size, from the plan's
-- geometry (Layout.lotGeom: frame-local +Z away from the road). A house with a basement is
-- nudged (≤ 2 studs) so the basement's box lands on the terrain's 4-stud voxel grid: the carve
-- is exact and the ground round the house stays whole.
local function lotFrame(lot): (CFrame, Vector2)
	local g = lot.geom
	local pos = W(g.c.X, 0, g.c.Y)
	local frame = CFrame.lookAt(pos, pos + Vector3.new(g.f.X, 0, g.f.Y))
	local r = lot.basement and Houses.basementRect(lot.template, lot.mirror)
	if r then
		local a = frame * Vector3.new(r.x0, 0, r.z0)
		local b = frame * Vector3.new(r.x1, 0, r.z1)
		local minX, minZ = math.min(a.X, b.X), math.min(a.Z, b.Z)
		frame += Vector3.new(math.round(minX / 4) * 4 - minX, 0, math.round(minZ / 4) * 4 - minZ)
	end
	return frame, g.size
end

-- Clears the terrain out of a basement's box: whole voxels from y -8 up through the surface
-- layer (the top voxel can hold a sliver of fill that would sit across the top of the stairs).
local function carveBasement(lot)
	local r = lot.basement and Houses.basementRect(lot.template, lot.mirror)
	if not r then
		return
	end
	local frame = lotFrame(lot)
	local a = frame * Vector3.new(r.x0, 0, r.z0)
	local b = frame * Vector3.new(r.x1, 0, r.z1)
	local function snap(v: number): number
		return math.round(v / 4) * 4
	end
	local lo = Vector3.new(snap(math.min(a.X, b.X)), -8, snap(math.min(a.Z, b.Z)))
	local hi = Vector3.new(snap(math.max(a.X, b.X)), 4, snap(math.max(a.Z, b.Z)))
	Terrain:FillRegion(Region3.new(lo, hi), 4, M.Air)
end

local function toLocal2(frame: CFrame, x: number, z: number): Vector2
	local p = frame * Vector3.new(x, 0, z) - O
	return V2(p.X, p.Z)
end

-- Paint a lot's driveway, front walk (concrete) and footprint (bare earth: no grass blades
-- poking up through the floors). Gravel drives at the plain homes, concrete at the rich ones,
-- dirt at the run-down ones (and their yards gone to weeds).
local function paintLot(lot)
	local frame, size = lotFrame(lot)
	local w, d = size.X, size.Y
	local r2 = V2(frame.RightVector.X, frame.RightVector.Z)
	local f2 = V2(-frame.LookVector.X, -frame.LookVector.Z) -- frame-local +Z (toward the back)
	local edge = lot.geom.edge
	local dx, dz = Layout.driveway(lot, size)
	local kind = lot.kind
	paintBox(toLocal2(frame, dx, (edge + dz) / 2), r2, f2, 5, (dz - edge) / 2 + 1, function(x, z)
		if kind == "Rich" then
			return M.Concrete
		elseif kind == "Hood" then
			return if hash(x, z) < 0.5 then M.Ground else M.Mud
		end
		return if hash(x, z) < 0.85 then M.Pebble else M.Ground
	end)
	local porchX = Layout.porchX(lot)
	local stepZ = -d / 2 - 0.4 - 6.5 - 1.4
	paintBox(toLocal2(frame, porchX, (edge + stepZ) / 2), r2, f2, 1.6, (stepZ - edge) / 2 + 0.5, function(x, z)
		return if kind == "Hood" and hash(x, z) < 0.3 then M.Ground else M.Concrete
	end)
	local k = Layout.KINDS[kind]
	if kind == "Hood" then
		paintBox(
			toLocal2(frame, 0, (edge + d / 2 + k.back) / 2),
			r2,
			f2,
			w / 2 + k.side,
			(d / 2 + k.back - edge) / 2,
			function(x, z, cur)
				if PAVED[cur] or cur == M.Mud or cur == M.Ground then
					return nil
				end
				return if hash(x, z) < 0.6 then M.LeafyGrass else nil
			end
		)
	end
	local x0, x1 = -w / 2 - 2, w / 2 + 2
	if lot.garage then
		if lot.mirror then
			x0 = -w / 2 - 30
		else
			x1 = w / 2 + 30
		end
	end
	local zBack = if kind == "Party" then 31 else d / 2 + 11
	local zFront = -d / 2 - 9
	paintBox(
		toLocal2(frame, (x0 + x1) / 2, (zFront + zBack) / 2),
		r2,
		f2,
		(x1 - x0) / 2,
		(zBack - zFront) / 2,
		function(_x, _z, cur)
			return if PAVED[cur] then nil else M.Ground
		end
	)
end

local function fence(parent: Instance, frame: CFrame, a: Vector2, b: Vector2, ground: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local n = math.max(1, math.floor(len / 16 + 0.5))
	local tops: { CFrame } = {}
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		local base = (frame * CFrame.new(p.X, 0, p.Y)).Position
		part(
			parent,
			Vector3.new(0.6, 4.4, 0.6),
			CFrame.new(base.X, ground + 1.8, base.Z),
			C.Fence,
			M.Wood,
			{ Name = "Post" }
		)
		table.insert(tops, CFrame.new(base.X, ground + 4, base.Z))
	end
	OutLooks.fenceCaps(parent, tops, 0.6, "wood", C.Fence) -- (a cap on each post)
	local pa = (frame * CFrame.new(a.X, 0, a.Y)).Position
	local pb = (frame * CFrame.new(b.X, 0, b.Y)).Position
	for _, y in { 1.6, 3.2 } do
		Parts.beam(
			parent,
			Vector3.new(pa.X, ground + y, pa.Z),
			Vector3.new(pb.X, ground + y, pb.Z),
			0.3,
			0.45,
			C.Fence,
			M.Wood,
			{
				Name = "Rail",
			}
		)
	end
end

-- A sagging chain-link run (the Hood): steel posts, the mesh as one see-through panel a span.
local function chainlink(parent: Instance, frame: CFrame, a: Vector2, b: Vector2, ground: number, rng: Random)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local n = math.max(1, math.floor(len / 12 + 0.5))
	local tops: { CFrame } = {}
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		local base = (frame * CFrame.new(p.X, 0, p.Y)).Position
		local lean = CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06))
		part(parent, Vector3.new(0.3, 5, 0.3), CFrame.new(base.X, ground + 2.3, base.Z) * lean, C.Chainlink, M.Metal, {
			Name = "Post",
		})
		table.insert(tops, CFrame.new(base.X, ground + 2.3, base.Z) * lean * CFrame.new(0, 2.5, 0))
	end
	OutLooks.fenceCaps(parent, tops, 0.3, "steel", C.Chainlink) -- (a domed cap and a band on each post)
	local pa = (frame * CFrame.new(a.X, 0, a.Y)).Position
	local pb = (frame * CFrame.new(b.X, 0, b.Y)).Position
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + 2.2, pa.Z),
		Vector3.new(pb.X, ground + 2.2, pb.Z),
		0.08,
		4.2,
		C.Chainlink,
		M.DiamondPlate,
		{
			Name = "Mesh",
			Transparency = 0.55,
			CastShadow = false,
		}
	)
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + 4.4, pa.Z),
		Vector3.new(pb.X, ground + 4.4, pb.Z),
		0.15,
		0.15,
		C.Chainlink,
		M.Metal,
		{
			Name = "Rail",
		}
	)
end

-- A tall board fence (the party's back yard): one solid run of boards and a post every 8.
local function privacyFence(parent: Instance, frame: CFrame, a: Vector2, b: Vector2, ground: number)
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local pa = (frame * CFrame.new(a.X, 0, a.Y)).Position
	local pb = (frame * CFrame.new(b.X, 0, b.Y)).Position
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + 3, pa.Z),
		Vector3.new(pb.X, ground + 3, pb.Z),
		0.4,
		6,
		C.Fence,
		M.WoodPlanks,
		{
			Name = "Boards",
		}
	)
	local n = math.max(1, math.floor(len / 8 + 0.5))
	local tops: { CFrame } = {}
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		local base = (frame * CFrame.new(p.X, 0, p.Y)).Position
		part(parent, Vector3.new(0.7, 6.6, 0.7), CFrame.new(base.X, ground + 3.1, base.Z), C.DarkWood, M.Wood, {
			Name = "Post",
		})
		table.insert(tops, CFrame.new(base.X, ground + 6.4, base.Z))
	end
	OutLooks.fenceCaps(parent, tops, 0.7, "wood", C.DarkWood)
end

-- A brick wall run (the rich lots) from a to b (frame-local), capped. `iron`: wrought pickets on
-- top, and an unseen guard above them (to 9.6) so the front can't be jumped: you come in by the
-- gate, or over the plain side and back walls.
local function brickWall(parent: Instance, frame: CFrame, a: Vector2, b: Vector2, ground: number, iron: boolean)
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local pa = (frame * CFrame.new(a.X, 0, a.Y)).Position
	local pb = (frame * CFrame.new(b.X, 0, b.Y)).Position
	local h = 3.2
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + h / 2 - 0.3, pa.Z),
		Vector3.new(pb.X, ground + h / 2 - 0.3, pb.Z),
		1,
		h + 0.6,
		C.BrickWall,
		M.Brick,
		{
			Name = "Wall",
		}
	)
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + h + 0.15, pa.Z),
		Vector3.new(pb.X, ground + h + 0.15, pb.Z),
		1.3,
		0.3,
		C.Cap,
		M.Concrete,
		{
			Name = "Cap",
			CanCollide = false,
			CastShadow = false,
		}
	)
	if not iron then
		return
	end
	local dir = (pb - pa).Unit
	local n = math.max(1, math.floor(len / 2.6))
	local heads: { Vector3 } = {}
	for i = 1, n - 1 do
		local p = pa + dir * (len * i / n)
		deco(
			parent,
			Vector3.new(0.18, 3, 0.18),
			CFrame.new(p + Vector3.new(0, ground - p.Y + h + 1.8, 0)),
			C.Iron,
			M.Metal,
			{
				Name = "Picket",
			}
		)
		table.insert(heads, Vector3.new(p.X, ground + h + 3.3, p.Z))
	end
	-- (OutLooks' "ironfence": a ball on each picket and a low rail)
	OutLooks.ironwork(parent, Vector3.new(pa.X, ground + h, pa.Z), Vector3.new(pb.X, ground + h, pb.Z), heads)
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + h + 3.1, pa.Z),
		Vector3.new(pb.X, ground + h + 3.1, pb.Z),
		0.2,
		0.2,
		C.Iron,
		M.Metal,
		{
			Name = "IronRail",
			CanCollide = false,
		}
	)
	Parts.beam(
		parent,
		Vector3.new(pa.X, ground + h + 3.2, pa.Z),
		Vector3.new(pb.X, ground + h + 3.2, pb.Z),
		0.6,
		6.4,
		C.Iron,
		M.SmoothPlastic,
		{
			Name = "Guard",
			Transparency = 1,
			CanQuery = false,
			CastShadow = false,
		}
	)
end

local function pier(parent: Instance, frame: CFrame, x: number, z: number, ground: number, lamp: boolean): BasePart?
	local p = (frame * CFrame.new(x, 0, z)).Position
	part(parent, Vector3.new(1.9, 5, 1.9), CFrame.new(p.X, ground + 2.2, p.Z), C.BrickWall, M.Brick, { Name = "Pier" })
	deco(parent, Vector3.new(2.3, 0.35, 2.3), CFrame.new(p.X, ground + 4.85, p.Z), C.Cap, M.Concrete, { Name = "Cap" })
	-- (OutLooks' "gatepier": a plinth, a necking, and the globe's collar, bands and cap)
	OutLooks.pier(parent, CFrame.new(p.X, ground, p.Z), lamp)
	if lamp then
		return deco(parent, Vector3.new(0.9, 0.9, 0.9), CFrame.new(p.X, ground + 5.5, p.Z), C.Bulb, M.Neon, {
			Name = "PierLamp",
			Shape = Enum.PartType.Ball,
		})
	end
	return nil
end

-- A Creator Store model set down on `cf`, at most `maxLen` long (nil without the template).
local function storeProp(path: string, parent: Instance, cf: CFrame, height: number?, maxLen: number?): Model?
	local m = Parts.store(path, parent, cf, height)
	if m and maxLen then
		local _, size = m:GetBoundingBox()
		local long = math.max(size.X, size.Z)
		if long > maxLen then
			m:ScaleTo(m:GetScale() * maxLen / long)
			local box, s2 = m:GetBoundingBox()
			local base = m:GetPivot():ToObjectSpace(box * CFrame.new(0, -s2.Y / 2, 0))
			m:PivotTo(cf * CFrame.new(-base.Position))
		end
	end
	if m then
		Parts.settle(m) -- (on what's really under it: the ground's never quite at cf)
	end
	return m
end

-- An old car parked along `cf`'s Z axis (down a driveway, along a curb), whichever way the
-- model was saved.
local function oldCar(parent: Instance, cf: CFrame)
	local m = storeProp("OldCar", parent, cf, 5.2, 15)
	if m then
		local _, s = m:GetBoundingBox()
		if s.X > s.Z then
			m:Destroy()
			m = storeProp("OldCar", parent, cf * CFrame.Angles(0, math.pi / 2, 0), 5.2, 15)
		end
	end
	if m then
		CollectionService:AddTag(m, "SteerAround") -- (creatures walk round it: server/Steer)
		CollectionService:AddTag(m, "CareerOldCar") -- (shot up and blown as a car is: Career/Wrecks' old cars)
	end
end

-- Local AABB of frame-local x0..x1 × z0..z1.
local function worldRect(frame: CFrame, x0: number, x1: number, z0: number, z1: number): Rect
	local r: Rect = { x0 = math.huge, x1 = -math.huge, z0 = math.huge, z1 = -math.huge }
	for _, q in { V2(x0, z0), V2(x1, z0), V2(x0, z1), V2(x1, z1) } do
		local p = frame * Vector3.new(q.X, 0, q.Y) - O
		r.x0, r.x1 = math.min(r.x0, p.X), math.max(r.x1, p.X)
		r.z0, r.z1 = math.min(r.z0, p.Z), math.max(r.z1, p.Z)
	end
	return r
end

-- The rich lot's wall, gate and lamps; returns the guard beats (world, on the ground).
local function richYard(
	town: Town,
	yard: Instance,
	lot,
	frame: CFrame,
	size: Vector2,
	lx0: number,
	lx1: number,
	edge: number,
	back: number
): { { Vector3 } }
	local w, d = size.X, size.Y
	local ground = town.G
	local dx = Layout.driveway(lot, size)
	local porchX = Layout.porchX(lot)
	local zf = edge + 3
	-- The front: wall and pickets, with the drive's gate (open: it's on a timer nobody set) and
	-- the walk's gap, each between lamp-capped piers.
	local gaps = { { dx - 6, dx + 6 }, { porchX - 2.2, porchX + 2.2 } }
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local cursor = lx0
	for _, g in gaps do
		brickWall(yard, frame, V2(cursor, zf), V2(g[1] - 1, zf), ground, true)
		cursor = g[2] + 1
	end
	brickWall(yard, frame, V2(cursor, zf), V2(lx1, zf), ground, true)
	local gateLamp: BasePart? = nil
	for _, g in gaps do
		for _, x in { g[1] - 0.5, g[2] + 0.5 } do
			local lamp = pier(yard, frame, x, zf, ground, true)
			gateLamp = gateLamp or lamp
		end
	end
	for _, x in { lx0, lx1 } do
		pier(yard, frame, x, zf, ground, false)
	end
	if gateLamp then
		Parts.pointLight(gateLamp, 24, 1.2, C.Warm, false)
	end
	-- The drive's iron gate, swung open inward.
	for _, s in { -1, 1 } do
		local hinge = (frame * CFrame.new(dx + s * 6, 0, zf)).Position
		local leafCf = CFrame.new(hinge)
			* frame.Rotation
			* CFrame.Angles(0, s * math.rad(70), 0)
			* CFrame.new(-s * 2.9, ground - hinge.Y + 3.2, 0)
		-- (OutLooks' "ironfence": a leaf of bars. Kept old, a smoked slab.)
		if not OutLooks.gate(yard, leafCf, 5.8, 5.6, -s) then
			deco(yard, Vector3.new(5.8, 5.6, 0.2), leafCf, C.Iron, M.Metal, { Name = "Gate", Transparency = 0.35 })
		end
	end
	-- Sides (wall, a hedge inside it) and the back (just the wall: you can get over it there).
	for _, x in { lx0, lx1 } do
		brickWall(yard, frame, V2(x, zf), V2(x, back), ground, false)
		local inset = if x < 0 then 1.6 else -1.6
		local a = (frame * CFrame.new(x + inset, 0, zf + 6)).Position
		local b = (frame * CFrame.new(x + inset, 0, back - 4)).Position
		-- (GreenLooks' "hedge": a clipped hedge's leaves, top and stems. Kept old, a row of blocks.)
		GreenLooks.hedge(
			Parts.beam(
				yard,
				Vector3.new(a.X, ground + 2.8, a.Z),
				Vector3.new(b.X, ground + 2.8, b.Z),
				2.2,
				6,
				C.Hedge,
				M.LeafyGrass,
				{
					Name = "Hedge",
				}
			)
		)
	end
	brickWall(yard, frame, V2(lx0, back), V2(lx1, back), ground, false)
	-- A stone birdbath on the lawn.
	local bb = (frame * CFrame.new(-(w / 4) * (if lot.mirror then -1 else 1), 0, edge + 16)).Position
	Parts.post(yard, Vector3.new(bb.X, ground, bb.Z), 2.6, 0.8, C.Cap, M.Concrete)
	Parts.disc(yard, Vector3.new(bb.X, ground + 2.8, bb.Z), 3.4, 0.5, C.Cap, M.Concrete)
	OutLooks.birdbath(yard, CFrame.new(bb.X, ground, bb.Z)) -- (a foot, a collar, a lip and water)

	-- Guard beats (frame-local, then world): round the house; and the front yard from the gate.
	local function route(points: { Vector2 }): { Vector3 }
		local out = {}
		for _, p in points do
			table.insert(
				out,
				(frame * CFrame.new(p.X, 0, p.Y)).Position * Vector3.new(1, 0, 1) + Vector3.new(0, ground, 0)
			)
		end
		return out
	end
	local mx, mz = w / 2 + 6, d / 2 + 7
	local beats = {
		route({
			V2(-mx, -mz),
			V2(0, -mz - 2),
			V2(mx, -mz),
			V2(mx, 0),
			V2(mx, mz),
			V2(0, mz + 4),
			V2(-mx, mz),
			V2(-mx, 0),
		}),
	}
	if (lot.guards or 1) >= 2 then
		table.insert(
			beats,
			route({
				V2(dx, zf + 5),
				V2(dx, -d / 2 - 6),
				V2(porchX, -d / 2 - 12),
				V2(-dx, -d / 2 - 8),
				V2(-dx, zf + 6),
				V2(porchX, zf + 8),
			})
		)
	end
	return beats
end

-- The run-down lot's junk: tyres, bin bags, a mattress against the wall, a couch on the lawn.
-- (`keep`: what the yard's planting keeps off, as buildLot has it.)
local function hoodJunk(yard: Instance, lot, frame: CFrame, size: Vector2, rng: Random, keep: { Parts.Solid })
	local w, d = size.X, size.Y
	local gy = -FL
	local side = if lot.mirror then 1 else -1 -- (away from the drive)
	local function at(x: number, z: number): CFrame
		return frame * CFrame.new(x, gy, z)
	end
	for i = 0, 1 do
		Parts.disc(
			yard,
			(at(side * (w / 2 + 4), d / 2 + 6) * CFrame.new(0, 0.45 + i * 0.9, 0)).Position,
			2.8,
			0.9,
			C.Black,
			M.Fabric
		)
	end
	-- (OutLooks' "yardjunk": the tyres' shoulders and the top one's well)
	OutLooks.tyres(yard, CFrame.new(at(side * (w / 2 + 4), d / 2 + 6).Position), 2.8, 0.9, 2)
	-- (bin bags along the lawn's front edge, between the drive and the walk)
	local dx = Layout.driveway(lot, size)
	local inward = if dx > 0 then -1 else 1
	local edge = lot.geom.edge
	for i = 1, 3 do
		local p = (at(dx + inward * (9.5 + i * 1.7), edge + 2.2 + rng:NextNumber(-0.4, 0.4))).Position
		local s = rng:NextNumber(1.8, 2.4)
		local black = Color3.fromRGB(26, 26, 28)
		-- (OutLooks' "yardjunk": a tied bag. Kept old, a ball.)
		if not OutLooks.binBag(yard, CFrame.new(p), s, black) then
			part(yard, Vector3.new(s, s * 0.9, s), CFrame.new(p + Vector3.new(0, s * 0.4, 0)), black, M.Plastic, {
				Name = "BinBag",
				Shape = Enum.PartType.Ball,
			})
		end
	end
	local lean = CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-14 * side), 0, 0)
	local ticking = Color3.fromRGB(176, 168, 146)
	local leant = at(side * (w / 2 + 1.6), 2) * CFrame.new(0, 3.4, 0) * lean
	-- (OutLooks' "yardjunk": taped edges, tufts and a stain. Kept old, a slab.)
	if not OutLooks.mattress(yard, leant, 4.6, 7, 0.7, ticking) then
		part(yard, Vector3.new(4.6, 7, 0.7), leant, ticking, M.Fabric, { Name = "Mattress" })
	end
	if rng:NextNumber() < 0.6 then
		Furniture.builders.sofa(
			yard,
			at(side * (w / 4), -d / 2 - 14) * CFrame.Angles(0, math.rad(rng:NextNumber(150, 210)), 0),
			rng,
			{ w = 6 }
		)
	end
	-- (Weeds on the lawn, not up through the porch's boards, the couch or a parked car.)
	for _ = 1, 2 do
		local brush =
			Nature.undergrowth(yard, at(rng:NextNumber(-w / 2, w / 2), -d / 2 - rng:NextNumber(8, 18)).Position, rng)
		Parts.standClear(brush, frame, keep)
	end
end

-- The party's yard: a board fence round the back, a fire pit, guests' cars along the street (the
-- spots Layout kept clear of the lamps, driveways and junctions).
local function partyYard(
	town: Town,
	yard: Instance,
	lot,
	frame: CFrame,
	size: Vector2,
	lx0: number,
	lx1: number,
	back: number,
	rng: Random
)
	local d = size.Y
	local ground = town.G
	local gy = -FL
	privacyFence(yard, frame, V2(lx0, d / 2 - 4), V2(lx0, back), ground)
	privacyFence(yard, frame, V2(lx1, d / 2 - 4), V2(lx1, back), ground)
	privacyFence(yard, frame, V2(lx0, back), V2(-6, back), ground)
	privacyFence(yard, frame, V2(2, back), V2(lx1, back), ground)
	-- The fire pit: a ring of stones round the embers.
	-- (GreenLooks' "firepit": each stone in a Model of its own with the faces that make a boulder
	-- of it, so a blast throws the boulder; the ash, the coals and round logs. Kept old: these.)
	local pit = frame * CFrame.new(-12 * (if lot.mirror then -1 else 1), gy, d / 2 + 26)
	local stones: { BasePart } = {}
	for i = 0, 5 do
		local a = i * math.pi / 3
		local p = (pit * CFrame.new(math.cos(a) * 2.4, 0, math.sin(a) * 2.4)).Position
		table.insert(
			stones,
			part(
				GreenLooks.fireStone(yard) or yard,
				Vector3.new(1.4, 0.9, 1.1),
				CFrame.new(p + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, a, 0),
				Parts.jitter(rng, C.Concrete, 0.2),
				M.Slate,
				{
					Name = "Stone",
				}
			)
		)
	end
	local embers =
		Parts.disc(yard, (pit * CFrame.new(0, 0.15, 0)).Position, 3.4, 0.2, Color3.fromRGB(255, 120, 50), M.Neon, {
			Name = "Embers",
			CanCollide = false,
		})
	local flame = Parts.pointLight(embers, 18, 1.4, Color3.fromRGB(255, 150, 80), false)
	flame:SetAttribute("Base", 1.4) -- (client/Flame flickers it about this)
	CollectionService:AddTag(flame, "FlameLight")
	embers:SetAttribute("Radius", 2)
	CollectionService:AddTag(embers, "GroundFire") -- (creatures keep out of it: server/Steer)
	-- The fire itself (the owner, 2026-12-14: "the party house campfire has no flame"): it was
	-- embers and a light. Three logs leant together over them, and a flame on an upright part of
	-- its own: a `Fire` burns along its part's +Y and the embers are a disc, a cylinder whose +X
	-- is up, so on them it would lie on its side (as the lobby's burn barrel's did).
	local logs: { { cf: CFrame, size: Vector3, color: Color3 } } = {}
	for i = 0, 2 do
		local a = i * math.pi * 2 / 3 + 0.4
		table.insert(logs, {
			cf = pit * CFrame.new(0, 1, 0) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, 0.75) * CFrame.Angles(
				math.rad(-38),
				0,
				0
			),
			size = Vector3.new(0.7, 3.2, 0.7),
			color = Parts.jitter(rng, Color3.fromRGB(58, 40, 30), 0.15),
		})
	end
	if not GreenLooks.firePit(pit, stones, embers, logs) then
		for _, log in logs do
			deco(yard, log.size, log.cf, log.color, M.Wood, { Name = "Log" })
		end
	end
	local fireBase =
		deco(yard, Vector3.new(1.6, 0.2, 1.6), pit * CFrame.new(0, 0.8, 0), Color3.fromRGB(220, 80, 24), M.Neon, {
			Name = "Flame",
			Transparency = 1,
		})
	local fire = Instance.new("Fire")
	fire.Size = 7
	fire.Heat = 10
	fire.Color = Color3.fromRGB(255, 130, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 60, 20)
	fire.Parent = fireBase
	for _, spot in lot.guestSpots or {} do
		local p, t = spot.p, spot.along
		oldCar(yard, CFrame.lookAt(W(p.X, ground, p.Y), W(p.X + t.X, ground, p.Y + t.Y)))
	end
end

-- One house and its yard (plan lot `lot`); its record goes on out.Houses. Returns the lot's
-- local AABB.
local function buildLot(town: Town, parent: Instance, lot, out): Rect
	local frame0, size = lotFrame(lot)
	local w, d = size.X, size.Y
	local G = town.G
	local frame = frame0 + Vector3.new(0, G + FL, 0)
	local rng = Random.new(lot.seed)
	local kind = lot.kind
	local k = Layout.KINDS[kind]
	local rundown = kind == "Hood"
	local house = Houses.build(parent, frame, {
		id = lot.id,
		template = lot.template,
		mirror = lot.mirror,
		siding = SIDINGS[lot.color] or SIDINGS.white,
		sidingMaterial = if lot.color == "brick" then M.Brick elseif rundown then M.Wood else M.WoodPlanks,
		colorName = lot.color,
		paint = Parts.pick(rng, if rundown then DINGY else PAINTS),
		trim = if rundown
			then Color3.fromRGB(150, 146, 136)
			elseif kind == "Rich" then Color3.fromRGB(232, 230, 222)
			else nil,
		roof = if lot.color == "red"
				or lot.color == "cream"
				or lot.color == "rust"
			then C.RoofRed
			elseif rundown then Color3.fromRGB(78, 72, 68)
			else C.Roof,
		door = if kind == "Rich" then Color3.fromRGB(34, 38, 44) else Parts.pick(rng, DOORS),
		curtain = if rundown then Color3.fromRGB(196, 192, 176) else nil,
		garage = lot.garage,
		chimney = lot.chimney,
		frontLocked = lot.frontLocked,
		backLocked = lot.backLocked,
		studyLocked = lot.studyLocked,
		porchLight = lot.porchLight,
		bed2 = lot.bed2,
		lit = lot.lit or (if rundown then 0.6 else nil),
		basement = lot.basement,
		safeIn = lot.safeIn,
		cameras = lot.cameras,
		floods = kind == "Rich",
		rundown = rundown,
		lootCap = if kind == "Rich" then 24 elseif kind == "Party" then 18 elseif rundown then 9 else nil,
		seed = lot.seed + 1,
	})
	local yard = Parts.folder("Yard", house.model)
	local ground = G
	local gy = -FL -- frame-local ground
	local edge = lot.geom.edge
	local dx, driveEnd = Layout.driveway(lot, size)
	-- The lot's sides and back (frame-local).
	local fp = house.footprint
	local lx0, lx1 = fp.x0 - k.side, fp.x1 + k.side
	local back = d / 2 + k.back

	-- The curb: on the road in the house's lane, facing along it (house on the right).
	local f: Vector2 = lot.f
	local ct = lot.court
	local curb2 = if ct then ct.c - f * (ct.r - 10) else lot.rp - f * 5.5
	local t = V2(-f.Y, f.X)
	local cpos = W(curb2.X, ground, curb2.Y)
	house.curb = CFrame.lookAt(cpos, cpos + Vector3.new(t.X, 0, t.Y))

	-- Mailbox by the driveway mouth (leaning at the run-down ones), a trash can on the other side.
	-- (Each one Model: what a car knocks flying, Career/Ram.)
	local mb = frame * CFrame.new(dx + 6 * (if kind == "Rich" then 1.4 else 1), gy, edge + 1.2)
	if rundown then
		mb = mb * CFrame.Angles(0, 0, math.rad(rng:NextNumber(6, 12)))
	end
	local mail = Parts.model("Mailbox", yard)
	Parts.post(mail, mb.Position - Vector3.new(0, 0.3, 0), 4, 0.35, C.Fence, M.Wood)
	part(mail, Vector3.new(1, 1.1, 1.8), mb * CFrame.new(0, 4.2, 0), C.Mailbox, M.Metal, { Name = "Mailbox" })
	deco(mail, Vector3.new(0.1, 0.8, 0.25), mb * CFrame.new(0.55, 4.6, 0.4), Color3.fromRGB(170, 52, 44), M.Metal)
	-- (OutLooks' "mailbox": a rounded top, a door, a plate, a brace: into the same Model)
	OutLooks.mailbox(
		mail,
		mb * CFrame.new(0, 4.2, 0),
		1,
		1.1,
		1.8,
		C.Mailbox,
		mb.Position + Vector3.new(0, 2.7, 0) + mb.LookVector * 0.12
	)
	Parts.breakable(mail, "Mailbox")
	-- (2026-12-18, Career/HomeGuns: some homes have an armed owner, by the night's luck, and
	-- each says so on a small sign staked beside the mailbox, facing the road. Nothing of it
	-- collides. HomeGuns.ON off: no house is armed and no sign is stood.)
	house.armed = HomeGuns.roll(lot.seed, kind)
	if house.armed then
		HomeGuns.sign(yard, frame * CFrame.new(dx + (if kind == "Rich" then 8.4 else 6) + 2.6, gy, edge + 1.6))
	end
	if kind ~= "Rich" then
		Parts.breakable(storeProp("TrashCan", yard, frame * CFrame.new(dx - 6.5, gy, edge + 2), 3.6, 3), "Bin")
	end

	-- What the yard's planting keeps off (frame-local): the house and all that stands on it
	-- (Houses' `solids`), the drive, the front walk and, at a run-down lot, where its couch goes
	-- (hoodJunk). And the ground it stays on: this lot, short of the mailbox and the bins.
	local porchX = Layout.porchX(lot)
	local keep: { Parts.Solid } = table.clone(house.solids)
	table.insert(keep, { x0 = dx - 5, x1 = dx + 5, z0 = edge, z1 = driveEnd, gap = 0 })
	table.insert(keep, { x0 = porchX - 1.6, x1 = porchX + 1.6, z0 = edge, z1 = -d / 2, gap = 0 })
	if rundown then
		local sx = (if lot.mirror then 1 else -1) * w / 4
		table.insert(keep, { x0 = sx - 3.5, x1 = sx + 3.5, z0 = -d / 2 - 17, z1 = -d / 2 - 11 })
	end
	local onLot: Parts.Solid = { x0 = lx0 + 1, x1 = lx1 - 1, z0 = edge + 4, z1 = back }

	-- Bushes along the front (hiding places), clear of the porch: planted by the house's front
	-- corners, then stood clear of all that. (A bush is 8–13 across: planted 3.4 off the wall,
	-- nine in ten had leaves through it and the windows, into the room.)
	for _, x in { -w / 2 + 3.5, w / 2 - 3.5 } do
		if math.abs(x - porchX) > 9 then
			local bush = Nature.bush(yard, (frame * CFrame.new(x, gy, -d / 2 - 3.4)).Position, rng, true)
			Parts.standClear(bush, frame, keep, onLot)
		end
	end

	-- A parked car on the driveway of some. (The spot either way: Career/Parked may put a real one
	-- there, on a driveway nothing's on.)
	-- (A garage home whose garage has no bay for it, the small garage: 3.2 further down the drive,
	-- so the longest car, 13.3 from its middle to its nose, stops short of the garage's doorway
	-- instead of two studs through its head.)
	local driveZ = if lot.garage and not house.garageBay then -d / 2 - 12.2 else -d / 2 - 9
	house.drive = frame * CFrame.new(dx, gy, driveZ)
	house.driveTaken = lot.car == true
	if lot.car then
		local cf = frame * CFrame.new(dx, gy, -d / 2 - 9) * CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), 0)
		oldCar(yard, cf)
	end

	-- The lot's fences, kind by kind.
	local beats: { { Vector3 } } = {}
	if kind == "Rich" then
		beats = richYard(town, yard, lot, frame, size, lx0, lx1, edge, back)
	elseif kind == "Party" then
		partyYard(town, yard, lot, frame, size, lx0, lx1, back, rng)
	elseif rundown then
		chainlink(yard, frame, V2(lx0, -d / 2), V2(lx0, back), ground, rng)
		chainlink(yard, frame, V2(lx1, -d / 2), V2(lx1, back), ground, rng)
		chainlink(yard, frame, V2(lx0, back), V2(lx1, back), ground, rng)
		hoodJunk(yard, lot, frame, size, rng, keep)
	elseif lot.fence then
		fence(yard, frame, V2(lx0, 0), V2(lx0, back), ground)
		fence(yard, frame, V2(lx1, 0), V2(lx1, back), ground)
		local mid = (lx0 + lx1) / 2 + rng:NextNumber(-8, 8)
		fence(yard, frame, V2(lx0, back), V2(mid - 4, back), ground)
		fence(yard, frame, V2(mid + 4, back), V2(lx1, back), ground)
	end
	local tx = if rng:NextNumber() < 0.5 then lx0 + 6 else lx1 - 6
	Nature.forestTree(yard, (frame * CFrame.new(tx, gy, back - 7)).Position, rng, if rundown then "dead" else "mixed")
	if kind == "Rich" then
		Nature.forestTree(
			yard,
			(frame * CFrame.new(if tx < 0 then lx1 - 8 else lx0 + 8, gy, back - 8)).Position,
			rng,
			"mixed"
		)
	end

	-- Rock spots: the front beds and the back yard (Career/Handling puts throwable rocks here).
	for _, p in { V2(porchX - 9, -d / 2 - 3), V2(porchX + 9, -d / 2 - 3), V2(dx - 4, edge + 5), V2(0, d / 2 + 9) } do
		if math.abs(p.X) < math.max(w / 2 - 1, math.abs(dx) + 6) then
			table.insert(town.rocks, CFrame.new((frame * CFrame.new(p.X, gy, p.Y)).Position))
		end
	end

	-- The grounds residents and guards keep to: the house for most, the walled lot at the rich
	-- ones, the house and its back yard at the party.
	local leash
	if kind == "Rich" then
		local c = frame * Vector3.new((lx0 + lx1) / 2, gy, (edge + back) / 2)
		leash = { center = c, radius = math.sqrt(((lx1 - lx0) / 2) ^ 2 + ((back - edge) / 2) ^ 2) }
	elseif kind == "Party" then
		local c = frame * Vector3.new(0, gy, (back - d / 2) / 2)
		leash = { center = c, radius = math.max(w / 2 + 4, (back + d / 2) / 2 + 2) }
	else
		leash = { center = frame * Vector3.new(0, gy, 0), radius = math.max(w, d) / 2 + 5 }
	end

	table.insert(out.Houses, {
		id = house.id,
		name = house.name,
		model = house.model,
		inside = house.inside,
		doors = house.doors,
		windows = house.windows,
		rooms = house.rooms,
		front = house.front,
		curb = house.curb,
		-- (phase 2)
		kind = kind,
		tier = k.tier,
		floors = house.floors,
		basement = house.basement,
		leash = leash,
		-- (The whole lot, its yard and drive: a rectangle about `cf`, `size` across and deep.
		-- Residents' kit.onPlot: whose property a point is on.)
		plot = { cf = frame * CFrame.new((lx0 + lx1) / 2, gy, (edge + back) / 2), size = V2(lx1 - lx0, back - edge) },
		corners = house.corners,
		cameras = house.cameras,
		guardRoutes = beats,
		safes = house.safes,
		speakers = house.speakers,
		partyFloor = house.partyFloor,
		-- (extras)
		doorStates = house.doorStates,
		frame = house.frame,
		porchLight = house.porchLight,
		drive = house.drive, -- (frame-aligned, on the ground, mid-driveway: its Z runs up it)
		driveTaken = house.driveTaken, -- (an old car's parked there already)
		garageBay = house.garageBay, -- (a garage home's: the middle of its garage's bay, on the slab; the same axes)
		armed = house.armed, -- ("Pistol" | "Shotgun": its owner has one, Career/HomeGuns; nil: nobody there is armed)
	})
	house.model:SetAttribute("HouseKind", kind)

	-- Local AABB of the whole lot (woods and groves keep out of it).
	local walled = if kind == "Rich" then 0 else 4
	return worldRect(frame, lx0 - walled, lx1 + walled, edge, back + 6)
end

-- Vacant lots ----------------------------------------------------------------------------------------------
-- Gone to weeds, a sign at the front; now and then the slab of a house that came down.

local function paintVacant(lot)
	local b = lot.geom.box
	paintBox(b.c, b.r, b.f, b.hw - 2, b.hd - 2, function(x, z, cur)
		if PAVED[cur] then
			return nil
		end
		local h = hash(x * 0.9, z * 1.1)
		return if h < 0.25 then M.Ground elseif h < 0.75 then M.LeafyGrass else nil
	end)
end

-- A for-sale board on two posts, `cf` on the ground, its face (-Z) to the road.
local function saleSign(parent: Instance, cf: CFrame, rng: Random)
	local m = Parts.model("ForSale", parent)
	for _, x in { -1.9, 1.9 } do
		Parts.post(m, (cf * CFrame.new(x, -0.4, 0)).Position, 5.2, 0.3, C.White, M.Wood)
	end
	local board = part(
		m,
		Vector3.new(4.6, 2.4, 0.14),
		cf * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-2, 2))),
		Color3.fromRGB(216, 212, 202),
		M.SmoothPlastic,
		{ Name = "SaleSign" }
	)
	signBlades(board, "For Sale", Color3.fromRGB(128, 40, 36))
	Parts.breakable(m, "Sign")
end

local function buildVacant(town: Town, parent: Instance, lot): Rect
	local g = lot.geom
	local frame0 = lotFrame(lot)
	local frame = frame0 + Vector3.new(0, town.G, 0)
	local rng = Random.new(lot.seed)
	local m = Parts.model("Vacant_" .. lot.id, parent)
	m:SetAttribute("Vacant", true)
	local w, d = g.size.X, g.size.Y
	local sx = Layout.porchX(lot) + (if rng:NextNumber() < 0.5 then -6 else 6)
	saleSign(m, frame * CFrame.new(sx, 0, g.edge + 3), rng)
	local slab = rng:NextNumber() < 0.4
	if slab then
		-- (Sunk a little: it's in the ground, not on it.)
		part(m, Vector3.new(w - 4, 0.8, d - 6), frame * CFrame.new(0, 0.15, 0), C.Foundation, M.Concrete, {
			Name = "OldSlab",
		})
		-- No grass blades up through it: bare earth under it and a voxel round it.
		local r2 = V2(frame0.RightVector.X, frame0.RightVector.Z)
		local f2 = V2(-frame0.LookVector.X, -frame0.LookVector.Z)
		paintBox(toLocal2(frame0, 0, 0), r2, f2, (w - 4) / 2 + 3, (d - 6) / 2 + 3, function(_, _, cur)
			return if cur == M.Grass or cur == M.LeafyGrass then M.Ground else nil
		end)
		for _ = 1, 2 do
			local p = frame * CFrame.new(rng:NextNumber(-w / 3, w / 3), 0.5, rng:NextNumber(-d / 3, d / 3))
			Parts.post(m, p.Position, 0.8, 0.35, C.Steel, M.CorrodedMetal)
		end
	end
	for _ = 1, 5 do
		-- (Never up through the slab.)
		local x, z = rng:NextNumber(-w / 2, w / 2), rng:NextNumber(-d / 2, d / 2 + 8)
		if not (slab and math.abs(x) < (w - 4) / 2 + 1 and math.abs(z) < (d - 6) / 2 + 1) then
			Nature.undergrowth(m, (frame * CFrame.new(x, -0.3, z)).Position, rng)
		end
	end
	if rng:NextNumber() < 0.6 then
		Nature.forestTree(m, (frame * CFrame.new(rng:NextNumber(-w / 3, w / 3), 0, g.back - 8)).Position, rng, "mixed")
	end
	if rng:NextNumber() < 0.4 then
		Nature.stump(m, (frame * CFrame.new(rng:NextNumber(-w / 2, w / 2), 0, d / 2 + 4)).Position, rng)
	end
	table.insert(town.rocks, CFrame.new((frame * CFrame.new(-sx, 0, g.edge + 5)).Position))
	return worldRect(frame, g.lx0, g.lx1, g.edge, g.back + 6)
end

-- The park ----------------------------------------------------------------------------------------------
-- No loot, no people, not a house (nothing on out.Houses); creatures may cross it. Everything
-- stands on the ground. The fountain's water is tagged "CareerFountain": client/World loops the
-- splash from it.

local STONE = Color3.fromRGB(168, 162, 150)
local WATER = Color3.fromRGB(58, 86, 96)
local FLOWERS = {
	Color3.fromRGB(150, 58, 62),
	Color3.fromRGB(214, 206, 196),
	Color3.fromRGB(196, 170, 92),
	Color3.fromRGB(112, 84, 138),
}

-- The fountain on `at` (the ground at the park's middle): a stone basin of water, a pedestal and
-- a bowl, a small jet. Returns the part the splash hangs on.
local function fountain(parent: Instance, at: Vector3): BasePart
	local m = Parts.model("Fountain", parent)
	local water: BasePart
	if Parts.fit("Fountain", m, CFrame.new(at), Vector3.new(17, 10, 17)) then
		-- (A stocked model: an unseen part in its basin to hang the splash on.)
		water = part(m, Vector3.new(1, 1, 1), CFrame.new(at + Vector3.new(0, 1.5, 0)), WATER, M.SmoothPlastic, {
			Name = "FountainWater",
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	else
		Parts.disc(m, at + Vector3.new(0, 0.1, 0), 16.4, 0.6, C.Concrete, M.Concrete, { Name = "BasinFloor" })
		for i = 0, 15 do
			local a = i * math.pi / 8
			local p = at + Vector3.new(math.cos(a) * 7.8, 0.9, math.sin(a) * 7.8)
			part(m, Vector3.new(3.4, 1.8, 1.2), CFrame.lookAt(p, at + Vector3.new(0, 0.9, 0)), STONE, M.Concrete, {
				Name = "Rim",
			})
		end
		water = Parts.disc(m, at + Vector3.new(0, 1.15, 0), 14.6, 0.2, WATER, M.Glass, {
			Name = "FountainWater",
			Transparency = 0.25,
			Reflectance = 0.15,
			CanCollide = false,
			CastShadow = false,
		})
		Parts.post(m, at + Vector3.new(0, 0.4, 0), 4, 1.8, STONE, M.Concrete)
		Parts.disc(m, at + Vector3.new(0, 4.75, 0), 6.4, 0.7, STONE, M.Concrete, { Name = "Bowl" })
		Parts.disc(m, at + Vector3.new(0, 5.12, 0), 5.6, 0.1, WATER, M.Glass, {
			Name = "BowlWater",
			Transparency = 0.25,
			CanCollide = false,
			CastShadow = false,
		})
		Parts.post(m, at + Vector3.new(0, 5.1, 0), 1.6, 0.6, STONE, M.Concrete)
		local knob = part(m, Vector3.new(1, 1, 1), CFrame.new(at + Vector3.new(0, 7, 0)), STONE, M.Concrete, {
			Name = "Knob",
			Shape = Enum.PartType.Ball,
		})
		-- (A small jet off the top, falling back into the bowl: quiet, not a show.)
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 0.5, 0)
		att.Parent = knob
		local jet = Instance.new("ParticleEmitter")
		jet.Rate = 30
		jet.Lifetime = NumberRange.new(0.5, 0.8)
		jet.Speed = NumberRange.new(4, 6)
		jet.SpreadAngle = Vector2.new(12, 12)
		jet.Acceleration = Vector3.new(0, -28, 0)
		jet.Size = NumberSequence.new(0.12, 0.05)
		jet.Transparency = NumberSequence.new(0.35, 1)
		jet.Color = ColorSequence.new(Color3.fromRGB(200, 214, 220))
		jet.LightEmission = 0.15
		jet.Parent = att
	end
	-- A soft, cool light in the basin.
	Parts.pointLight(water, 12, 0.5, Color3.fromRGB(196, 214, 222), false)
	CollectionService:AddTag(water, "CareerFountain")
	return water
end

-- A park bench, `cf` on the ground with its front (-Z) the way you'd sit looking.
-- (2026-12-18, Shared.Vehicles' BENCHES_BREAK: a car knocks it down as it does a sign, Career/Ram.)
local function bench(parent: Instance, cf: CFrame, rng: Random)
	local Vehicles = require(game:GetService("ReplicatedStorage").Shared.Vehicles)
	local breaks = Vehicles.Wreck.Knock.Bench ~= nil
	local fitted = Parts.fit("ParkBench", parent, cf, Vector3.new(6, 3.4, 2.6))
	if fitted then
		if breaks then
			Parts.breakable(fitted, "Bench")
		end
		return
	end
	local m = Parts.model("ParkBench", parent)
	local wood = Parts.jitter(rng, C.Wood, 0.15)
	for _, z in { -0.55, 0, 0.55 } do
		part(m, Vector3.new(6, 0.18, 0.46), cf * CFrame.new(0, 1.59, z), wood, M.WoodPlanks, { Name = "Seat" })
	end
	for _, y in { 2.3, 2.85 } do
		part(
			m,
			Vector3.new(6, 0.42, 0.16),
			cf * CFrame.new(0, y, 0.95) * CFrame.Angles(math.rad(-12), 0, 0),
			wood,
			M.WoodPlanks,
			{ Name = "Back" }
		)
	end
	-- (Cast-iron ends: a leg under the seat, an upright behind it.)
	for _, x in { -2.6, 2.6 } do
		part(m, Vector3.new(0.25, 1.5, 2.1), cf * CFrame.new(x, 0.75, 0.1), C.Iron, M.Metal, { Name = "Leg" })
		part(m, Vector3.new(0.25, 1.6, 0.25), cf * CFrame.new(x, 2.25, 0.95), C.Iron, M.Metal, { Name = "Upright" })
	end
	if breaks then
		Parts.breakable(m, "Bench")
	end
end

local function bin(parent: Instance, at: Vector3)
	if Parts.breakable(storeProp("TrashCan", parent, CFrame.new(at), 3.4, 3), "Bin") then
		return
	end
	local green = Color3.fromRGB(46, 58, 48)
	local m = Parts.model("TrashCan", parent)
	Parts.post(m, at - Vector3.new(0, 0.2, 0), 3.2, 1.7, green, M.Metal, { Name = "Bin" })
	Parts.disc(m, at + Vector3.new(0, 3.1, 0), 1.9, 0.2, green, M.Metal, { Name = "Lid" })
	Parts.breakable(m, "Bin")
end

-- A round bed: a low stone curb, the soil (the terrain's), clumps of leaves with flowers on them.
local function flowerBed(parent: Instance, at: Vector3, rng: Random)
	local m = Parts.model("FlowerBed", parent)
	for i = 0, 7 do
		local a = i * math.pi / 4
		local p = at + Vector3.new(math.cos(a) * BED_R, 0.25, math.sin(a) * BED_R)
		part(m, Vector3.new(3.9, 0.7, 0.6), CFrame.lookAt(p, at + Vector3.new(0, 0.25, 0)), STONE, M.Concrete, {
			Name = "Curb",
		})
	end
	-- (What's planted is drawn first, as it always was; GreenLooks' "flowerbed" plants it, a
	-- cushion of leaf with flowers on stalks, or says no and it's the balls it was.)
	local tint = Parts.pick(rng, FLOWERS)
	local plants: { GreenLooks.Plant } = {}
	for _ = 1, 5 do
		local a, r = rng:NextNumber() * math.pi * 2, rng:NextNumber() * (BED_R - 1.8)
		local s = rng:NextNumber(1.4, 2)
		local p = at + Vector3.new(math.cos(a) * r, s * 0.3, math.sin(a) * r)
		local plant: GreenLooks.Plant = { at = p, size = s, leaf = Parts.jitter(rng, C.Hedge, 0.2), flowers = {} }
		for _ = 1, 2 do
			local q = p + Vector3.new(rng:NextNumber(-0.4, 0.4) * s, s * 0.42, rng:NextNumber(-0.4, 0.4) * s)
			table.insert(plant.flowers, {
				at = q,
				color = if rng:NextNumber() < 0.7 then tint else Parts.pick(rng, FLOWERS),
			})
		end
		table.insert(plants, plant)
	end
	if GreenLooks.flowerBed(m, at, BED_R, STONE, plants) then
		return
	end
	for _, plant in plants do
		local s = plant.size
		deco(m, Vector3.new(s, s, s), CFrame.new(plant.at), plant.leaf, M.LeafyGrass, {
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
		})
		for _, flower in plant.flowers do
			deco(m, Vector3.new(0.5, 0.5, 0.5), CFrame.new(flower.at), flower.color, M.SmoothPlastic, {
				Name = "Flower",
				Shape = Enum.PartType.Ball,
			})
		end
	end
end

-- A park lamp: an iron post, a lantern, one gentle warm cone (it counts as a street light: the
-- client's hum and stutter, the creatures' and the cops' "lit").
local function parkLamp(town: Town, parent: Instance, p: Vector2)
	local G = town.G
	local m = Parts.model("ParkLamp", parent)
	local base = W(p.X, G - 0.4, p.Y)
	Parts.post(m, base, 11.4, 0.42, C.Iron, M.Metal)
	Parts.post(m, base, 1.6, 0.9, C.Iron, M.Metal)
	deco(m, Vector3.new(0.95, 1.3, 0.95), CFrame.new(W(p.X, G + 11.65, p.Y)), C.Bulb, M.Neon, { Name = "Lens" })
	local head = part(m, Vector3.new(1.5, 0.35, 1.5), CFrame.new(W(p.X, G + 12.475, p.Y)), C.Iron, M.Metal, {
		Name = "Head",
		CastShadow = false,
	})
	deco(m, Vector3.new(0.4, 0.4, 0.4), CFrame.new(W(p.X, G + 12.8, p.Y)), C.Iron, M.Metal, {
		Name = "Finial",
		Shape = Enum.PartType.Ball,
	})
	CollectionService:AddTag(head, "CareerStreetLight")
	table.insert(town.streetLights, head)
	Parts.spotLight(head, Enum.NormalId.Bottom, PARK_LAMP.range, PARK_LAMP.angle, PARK_LAMP.brightness, C.Bulb, false)
	OutLooks.parkLamp(m, W(p.X, G, p.Y)) -- (its foot, rings, scrolls and lantern bars: OutLooks' "streetlight")
	Parts.breakable(m, "Lamp")
end

local function parkTree(parent: Instance, base: Vector3, rng: Random)
	local cf = CFrame.new(base) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	if Parts.fit("ParkTree", parent, cf, Vector3.new(26, 34, 26)) then
		return
	end
	Nature.pine(parent, base, rng, 0.95, { narrow = rng:NextNumber() < 0.3 })
end

-- An eight-post gazebo on `at`, its open side (and step) toward `face`.
local function gazebo(parent: Instance, at: Vector3, face: Vector3)
	local m = Parts.model("Gazebo", parent)
	local white = Color3.fromRGB(206, 202, 192)
	local cf = CFrame.lookAt(at, at + face)
	Parts.disc(m, at + Vector3.new(0, 0.35, 0), 15, 1, C.Deck, M.WoodPlanks, { Name = "Floor" })
	part(m, Vector3.new(4, 0.45, 1.6), cf * CFrame.new(0, 0.2, -8.1), C.Deck, M.WoodPlanks, { Name = "Step" })
	local look = math.atan2(face.Z, face.X)
	local tops: { Vector3 } = {}
	for k = 0, 7 do
		local a = look + (k + 0.5) * math.pi / 4
		local foot = at + Vector3.new(math.cos(a) * 6.7, 0.85, math.sin(a) * 6.7)
		Parts.post(m, foot, 7, 0.5, white, M.Wood)
		table.insert(tops, foot + Vector3.new(0, 7, 0))
	end
	for k = 1, 8 do
		local a, b = tops[k], tops[k % 8 + 1]
		Parts.beam(m, a - Vector3.new(0, 0.25, 0), b - Vector3.new(0, 0.25, 0), 0.4, 0.5, white, M.Wood, {
			Name = "Beam",
		})
		-- (A rail round every side but the open one, between the last post and the first.)
		if k < 8 then
			Parts.beam(m, a - Vector3.new(0, 4.55, 0), b - Vector3.new(0, 4.55, 0), 0.25, 0.3, white, M.Wood, {
				Name = "Rail",
			})
		end
	end
	Parts.disc(m, at + Vector3.new(0, 8.1, 0), 16.5, 0.5, C.Roof, M.Slate, { Name = "Roof" })
	Parts.disc(m, at + Vector3.new(0, 8.65, 0), 11.5, 0.6, C.Roof, M.Slate, { Name = "Roof" })
	Parts.disc(m, at + Vector3.new(0, 9.25, 0), 6.5, 0.6, C.Roof, M.Slate, { Name = "Roof" })
	Parts.post(m, at + Vector3.new(0, 9.55, 0), 1.1, 0.35, white, M.Wood)
	-- (GreenLooks' "gazebo": an eight-sided roof over the discs, the posts' plinths and
	-- capitals, a frieze, balusters under the rail, the floor's skirt. Kept old: as above.)
	GreenLooks.gazebo(m, at, face)
end

-- A small playground on `at` (bark underfoot: the terrain's): a swing set, a slide, a seesaw,
-- facing `face`.
local function playground(parent: Instance, at: Vector3, face: Vector3, rng: Random)
	local m = Parts.model("Playground", parent)
	local steel = Color3.fromRGB(96, 104, 98) -- (old green-grey paint)
	local seats: { { x: number, y: number } } = {}
	local cf = CFrame.lookAt(at, at + face)
	local function pos(c: CFrame, x: number, y: number, z: number): Vector3
		return (c * CFrame.new(x, y, z)).Position
	end
	-- The swing set: an A-frame each end, the bar across, two swings on chains.
	local sw = cf * CFrame.new(-5, 0, 2)
	local barY = 8.4
	for _, x in { -6, 6 } do
		for _, z in { -2.6, 2.6 } do
			Parts.beam(m, pos(sw, x, -0.3, z), pos(sw, x, barY, 0), 0.35, 0.35, steel, M.Metal, { Name = "Leg" })
		end
	end
	Parts.beam(m, pos(sw, -6.2, barY, 0), pos(sw, 6.2, barY, 0), 0.4, 0.4, steel, M.Metal, { Name = "Bar" })
	for _, x in { -2.8, 2.8 } do
		local seatY = 1.9 + rng:NextNumber(-0.05, 0.05)
		table.insert(seats, { x = x, y = seatY })
		part(m, Vector3.new(1.9, 0.18, 0.8), sw * CFrame.new(x, seatY, 0), C.Black, M.Fabric, { Name = "Swing" })
		for _, dx in { -0.85, 0.85 } do
			Parts.beam(
				m,
				pos(sw, x + dx, barY - 0.2, 0),
				pos(sw, x + dx, seatY + 0.05, 0),
				0.08,
				0.08,
				C.Steel,
				M.Metal,
				{
					Name = "Chain",
					CanCollide = false,
				}
			)
		end
	end
	-- The slide: a deck on four posts (up past it to a hand rail), a ladder up the back, the
	-- chute down the front to the ground.
	local sl = cf * CFrame.new(6, 0, 0)
	local deckY = 5
	for _, x in { -1.7, 1.7 } do
		for _, z in { -1.7, 1.7 } do
			Parts.post(m, pos(sl, x, -0.3, z), deckY + 3.5, 0.35, steel, M.Metal)
		end
	end
	part(m, Vector3.new(3.8, 0.3, 3.8), sl * CFrame.new(0, deckY, 0), C.Deck, M.WoodPlanks, { Name = "Deck" })
	for _, x in { -1.7, 1.7 } do
		Parts.beam(m, pos(sl, x, deckY + 2.8, -1.7), pos(sl, x, deckY + 2.8, 1.7), 0.2, 0.2, steel, M.Metal, {
			Name = "Rail",
		})
	end
	local l0, l1 = sl * CFrame.new(0, 0, 4.1), sl * CFrame.new(0, deckY, 1.9)
	for _, x in { -0.9, 0.9 } do
		Parts.beam(m, pos(l0, x, -0.2, 0), pos(l1, x, 0.3, 0), 0.2, 0.2, steel, M.Metal, { Name = "LadderRail" })
	end
	for i = 1, 4 do
		local p = l0.Position:Lerp(l1.Position, i / 5)
		part(m, Vector3.new(1.8, 0.16, 0.16), CFrame.new(p) * cf.Rotation, steel, M.Metal, { Name = "Rung" })
	end
	local c0, c1 = pos(sl, 0, deckY + 0.05, -1.9), pos(sl, 0, 0.12, -10.5)
	Parts.beam(m, c0, c1, 2, 0.2, Color3.fromRGB(140, 64, 52), M.Metal, { Name = "Chute" })
	local right = cf.RightVector
	for _, x in { -1.05, 1.05 } do
		local up = Vector3.new(0, 0.35, 0)
		Parts.beam(m, c0 + right * x + up, c1 + right * x + up, 0.12, 0.5, steel, M.Metal, { Name = "ChuteSide" })
	end
	-- The seesaw, one end down.
	local ss = cf * CFrame.new(-4, 0, -8)
	part(m, Vector3.new(0.8, 1.2, 0.8), ss * CFrame.new(0, 0.6, 0), steel, M.Metal, { Name = "Pivot" })
	local plank = ss * CFrame.new(0, 1.2, 0) * CFrame.Angles(math.rad(12), 0, 0)
	part(m, Vector3.new(0.9, 0.2, 9), plank, C.Deck, M.WoodPlanks, { Name = "Seesaw" })
	-- (Its fittings: GreenLooks' "playground". Footings, ties, clamps, chain links, the slide's
	-- frame and rails, the seesaw's axle, handles and tyres. Everything above stays as it is.)
	GreenLooks.playground(m, {
		cf = cf,
		steel = steel,
		swing = sw,
		legX = 6,
		legZ = 2.6,
		barY = barY,
		seats = seats,
		chainX = 0.85,
		slide = sl,
		post = 1.7,
		deckY = deckY,
		chute0 = c0,
		chute1 = c1,
		seesaw = ss,
		plank = plank,
		plankLong = 9,
	})
end

-- The park, built from its layout. Returns out.Park.
local function buildPark(town: Town, parent: Instance, pk: ParkPlan, rng: Random): { [string]: any }
	local G = town.G
	local c = pk.c
	local function at(p: Vector2, y: number?): Vector3
		return W(p.X, G + (y or 0), p.Y)
	end
	local water = fountain(parent, at(c))
	for _, b in pk.benches do
		local p = at(b.p)
		bench(parent, CFrame.lookAt(p, p + Vector3.new(b.face.X, 0, b.face.Y)), rng)
	end
	for _, p in pk.bins do
		bin(parent, at(p))
	end
	for _, p in pk.beds do
		flowerBed(parent, at(p), rng)
	end
	for _, p in pk.lamps do
		parkLamp(town, parent, p)
	end
	for _, p in pk.bushes do
		Nature.bush(parent, at(p), rng, true)
	end
	for _, p in pk.trees do
		parkTree(parent, at(p), rng)
	end
	local face = Vector3.new(pk.toMid.X, 0, pk.toMid.Y)
	if pk.feature == "gazebo" then
		gazebo(parent, at(pk.spot), face)
	else
		playground(parent, at(pk.spot), face, rng)
	end
	-- Low hedges round the edge (you can step over them, or hide behind), with gaps where the
	-- path comes in and halfway along each side.
	local hx, hz = pk.hw - 2.5, pk.hd - 2.5
	local gap = PATH_W + 2.5
	local function hedge(a: Vector2, b: Vector2)
		if (b - a).Magnitude >= 3 then
			GreenLooks.hedge(
				Parts.beam(parent, at(c + a, 1.5), at(c + b, 1.5), 2.2, 3.4, C.Hedge, M.LeafyGrass, { Name = "Hedge" })
			)
		end
	end
	for _, z in { -hz, hz } do
		hedge(V2(-hx, z), V2(-gap, z))
		hedge(V2(gap, z), V2(hx, z))
	end
	for _, x in { -hx, hx } do
		hedge(V2(x, -hz + 1.1), V2(x, -gap))
		hedge(V2(x, gap), V2(x, hz - 1.1))
	end
	return {
		center = at(c),
		size = Vector3.new(pk.hw * 2, 0, pk.hd * 2),
		fountain = water,
		feature = pk.feature,
		site = pk.site,
	}
end

-- Woods ------------------------------------------------------------------------------------------------

local function woods(town: Town, parent: Instance, rng: Random): (number, number)
	local plan = town.plan
	local G = town.G
	local trees = Parts.folder("Trees", parent)
	local floor = Parts.folder("Floor", parent)
	local backdrop = Parts.folder("Backdrop", parent)
	local budget = 2700
	local used = 0
	local planted = 0
	local function blocked(x: number, z: number, margin: number): boolean
		if not inRect(PLAY, x, z, -6) then
			return true
		end
		if inRect(BASE, x, z, 40) or inRect(LAYBY, x, z, 10) or inRect(FIELD, x, z, 6) then
			return true
		end
		if Layout.roadDist(plan, x, z) < ROAD_HALF + SHOULDER + margin then
			return true
		end
		if x > RAILS.x0 and x < RAILS.x1 and math.abs(z - RAILS.z) < 6 + margin then
			return true
		end
		for _, r in town.keepOut do
			if inRect(r, x, z, margin) then
				return true
			end
		end
		return false
	end
	local function plant(x: number, z: number, biome: string?): boolean
		if used >= budget then
			return false
		end
		local y = groundAt(town, x, z)
		local m = Nature.forestTree(trees, W(x, y, z), rng, biome)
		if m then
			-- Forest trees needn't keep their Model wrapper: the parts go straight in.
			for _, c in m:GetChildren() do
				c.Parent = trees
				used += #c:GetDescendants() + 1
			end
			m:Destroy()
			planted += 1
		end
		return true
	end
	-- The woods: a jittered grid, thick near the town's edge, with clearings. (Columns are
	-- visited in a shuffled order, so a spent budget thins the woods evenly, not the east side.)
	local cell = 30
	local columns = {}
	local cx = PLAY.x0 + cell / 2
	while cx < PLAY.x1 do
		table.insert(columns, cx)
		cx += cell
	end
	for i = #columns, 2, -1 do
		local j = rng:NextInteger(1, i)
		columns[i], columns[j] = columns[j], columns[i]
	end
	for ci, x in columns do
		local z = PLAY.z0 + cell / 2
		while z < PLAY.z1 do
			local px = x + rng:NextNumber(-cell * 0.45, cell * 0.45)
			local pz = z + rng:NextNumber(-cell * 0.45, cell * 0.45)
			if not inCore(plan, px, pz) and not blocked(px, pz, 6) then
				local dens = 0.62 + 0.3 * math.sin(px / 95 + 1.3) * math.cos(pz / 120 - 0.7)
				if rng:NextNumber() < dens then
					local biome = if math.sin(px / 210) * math.cos(pz / 170) > 0.45 then "spruce" else "mixed"
					if not plant(px, pz, biome) then
						break
					end
				end
				-- Brush, stumps and stones on the floor here and there.
				local r = rng:NextNumber()
				if r < 0.16 then
					Nature.undergrowth(floor, W(px + 5, groundAt(town, px + 5, pz) - 0.5, pz), rng)
				elseif r < 0.2 then
					Nature.stump(floor, W(px - 6, groundAt(town, px - 6, pz + 4), pz + 4), rng)
				elseif r < 0.23 then
					Nature.rock(floor, W(px + 4, groundAt(town, px + 4, pz - 5) - 0.6, pz - 5), rng)
				elseif r < 0.245 then
					Nature.fallenLog(floor, W(px, groundAt(town, px, pz + 8) + 0.2, pz + 8), rng)
				end
			end
			z += cell
		end
		if ci % 6 == 0 then
			task.wait() -- (the build yields as it goes)
		end
	end
	-- Groves in the loop's inner lawns, wherever no lot or the park took the ground (cover
	-- between the back yards).
	for _, g in
		{
			{ c = V2(0, -150), r = 40, n = 14 },
			{ c = V2(0, 110), r = 40, n = 12 },
			{ c = V2(175, 110), r = 34, n = 9 },
			{ c = V2(-190, 105), r = 30, n = 8 },
			{ c = V2(175, -120), r = 30, n = 8 },
			{ c = V2(-190, -120), r = 30, n = 8 },
		}
	do
		for _ = 1, g.n do
			local a = rng:NextNumber() * math.pi * 2
			local d = math.sqrt(rng:NextNumber()) * g.r
			local px, pz = g.c.X + math.cos(a) * d, g.c.Y + math.sin(a) * d
			if not blocked(px, pz, 4) then
				plant(px, pz, "mixed")
			end
		end
		if not blocked(g.c.X + 6, g.c.Y, 4) then
			Nature.bush(floor, W(g.c.X + 6, G, g.c.Y), rng, true)
		end
	end
	-- The tree line beyond the boundary: cheap single-card silhouettes facing the middle.
	local facing = W(0, G, 0)
	local function row(off: number, far: boolean, step: number)
		local function at(px: number, pz: number)
			if inRect(BASE, px, pz, 30) or math.abs(px) > REGION - 4 or math.abs(pz) > REGION - 4 then
				return
			end
			if Layout.roadDist(plan, px, pz) < ROAD_HALF then
				return
			end
			local m = Nature.silhouette(backdrop, W(px, G - 0.5, pz), rng, if off > 30 then 1.4 else 1.1, far, facing)
			for _, c in m:GetChildren() do
				c.Parent = backdrop
			end
			m:Destroy()
		end
		local px = PLAY.x0 - off
		while px <= PLAY.x1 + off do
			at(px + rng:NextNumber(-6, 6), PLAY.z0 - off + rng:NextNumber(-5, 5))
			at(px + rng:NextNumber(-6, 6), PLAY.z1 + off + rng:NextNumber(-5, 5))
			px += step
		end
		local pz = PLAY.z0 - off
		while pz <= PLAY.z1 + off do
			at(PLAY.x0 - off + rng:NextNumber(-5, 5), pz + rng:NextNumber(-6, 6))
			at(PLAY.x1 + off + rng:NextNumber(-5, 5), pz + rng:NextNumber(-6, 6))
			pz += step
		end
	end
	row(22, true, 46)
	row(50, true, 66)
	return planted, used
end

-- Extras: the lay-by's drum, the field, the rail line, the road closed sign, the boundary -------------

-- (Returns the field as a place that holds loot, if it is one: Field.build's record, for out.Field.)
local function extras(town: Town, parent: Instance, rng: Random): { [string]: any }?
	local plan = town.plan
	local fieldLoot: { [string]: any }? = nil
	local G = town.G
	-- (The lay-by's lamp is one of the plan's.)
	-- (Loose, as a bin is: a car bowls it over, and it's walked into. Career/Ram's LOOSE_CLUTTER.)
	Parts.breakable(storeProp("RustyDrum", parent, CFrame.new(W(LAYBY.x1 - 3, G, LAYBY.z0 + 4)), 3.2, 3), "Barrel")
	-- The field: a split-rail fence along the road side (a gap for a farm track), hay bales.
	local f = Parts.folder("Field", parent)
	local z = FIELD.z0 - 2
	local function rail(x0: number, x1: number)
		local n = math.max(1, math.floor((x1 - x0) / 14))
		for i = 0, n do
			local x = x0 + (x1 - x0) * i / n
			local post =
				part(f, Vector3.new(0.6, 4.4, 0.6), CFrame.new(W(x, G + 1.8, z)), C.Fence, M.Wood, { Name = "Post" })
			GreenLooks.fencePost(f, post, Vector3.xAxis) -- (its ridged top, lapped rail ends, long grass: "fieldfence")
		end
		for _, y in { 1.6, 3.2 } do
			part(
				f,
				Vector3.new(x1 - x0, 0.45, 0.3),
				CFrame.new(W((x0 + x1) / 2, G + y, z)),
				C.Fence,
				M.Wood,
				{ Name = "Rail" }
			)
		end
	end
	rail(FIELD.x0, 540)
	rail(552, FIELD.x1)
	for _ = 1, 9 do
		local x = rng:NextNumber(FIELD.x0 + 15, FIELD.x1 - 15)
		local zz = rng:NextNumber(FIELD.z0 + 20, FIELD.z1 - 15)
		if FIELD_FILLED then
			x, zz = Field.baleSpot(x, zz) -- (off the track, out of the yard: the same dice either way)
		end
		local bale = part(
			f,
			Vector3.new(6, 5, 5),
			CFrame.new(W(x, G + 2.3, zz)) * CFrame.Angles(0, rng:NextNumber() * math.pi, 0),
			Parts.jitter(rng, C.Hay, 0.15),
			M.Grass,
			{ Name = "HayBale", Shape = Enum.PartType.Cylinder }
		)
		bale.CastShadow = true
		if BALE_TWINE then
			-- Two bands of twine round it (trim; a cylinder's axis is its X, the bale's length).
			for _, dx in { -1.5, 1.5 } do
				part(
					f,
					Vector3.new(0.14, 5.08, 5.08),
					bale.CFrame * CFrame.new(dx, 0, 0),
					Color3.fromRGB(92, 70, 40),
					M.SmoothPlastic,
					{
						Name = "Twine",
						Shape = Enum.PartType.Cylinder,
						CanCollide = false,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
					}
				)
			end
		end
		GreenLooks.bale(f, bale) -- (its rolled ends, its wrap, the loose hay it lies in: "haybale")
	end
	if FIELD_FILLED then
		-- Where nothing of the field's may stand: off the map's edge, base camp, the lay-by and the
		-- way in and out of it, the roads and their shoulders, the rails, every lot and plot.
		local function blocked(x: number, pz: number, margin: number): boolean
			if not inRect(PLAY, x, pz, -6) or inRect(BASE, x, pz, 40) or inRect(LAYBY, x, pz, 14 + margin) then
				return true
			end
			if Layout.roadDist(plan, x, pz) < ROAD_HALF + SHOULDER + margin then
				return true
			end
			if x > RAILS.x0 and x < RAILS.x1 and math.abs(pz - RAILS.z) < 6 + margin then
				return true
			end
			for _, r in town.keepOut do
				if inRect(r, x, pz, margin) then
					return true
				end
			end
			return false
		end
		local ok, parts, trees, lights, loot = pcall(Field.build, parent, {
			O = O,
			seed = town.seed,
			fence = f,
			twine = BALE_TWINE,
			groundAt = function(x: number, zz: number): number
				return groundAt(town, x, zz)
			end,
			blocked = blocked,
			oldCar = oldCar,
		})
		if ok then
			fieldLoot = loot
			print(string.format("[Career] the field: %d parts, %d trees, %d light", parts, trees, lights))
		else
			warn("[Career] the field failed: " .. tostring(parts))
		end
	end
	-- The old rail line: rusted rails on rotting ties, no trains; cut where a road crosses it
	-- (Rail Street's long run), with a crossing sign each side.
	local rl = Parts.folder("RailLine", parent)
	local rust = Color3.fromRGB(96, 70, 56)
	local cuts: { { number } } = {}
	for _, s in plan.segs do
		if (s.a.Y - RAILS.z) * (s.b.Y - RAILS.z) < 0 then
			local x = s.a.X + (s.b.X - s.a.X) * (RAILS.z - s.a.Y) / (s.b.Y - s.a.Y)
			if x > RAILS.x0 and x < RAILS.x1 then
				table.insert(cuts, { x - ROAD_HALF - 2, x + ROAD_HALF + 2 })
			end
		end
	end
	local function onRoad(x: number): boolean
		for _, cut in cuts do
			if x > cut[1] and x < cut[2] then
				return true
			end
		end
		return false
	end
	local ties: { BasePart }, rails: { BasePart } = {}, {}
	local x = RAILS.x0 + 4
	while x < RAILS.x1 - 4 do
		if not onRoad(x) then
			table.insert(
				ties,
				part(
					rl,
					Vector3.new(1.2, 0.4, 8.6),
					CFrame.new(W(x, G + 0.1, RAILS.z)) * CFrame.Angles(0, rng:NextNumber(-0.06, 0.06), 0),
					Parts.jitter(rng, C.DarkWood, 0.2),
					M.Wood,
					{
						Name = "Tie",
					}
				)
			)
		end
		x += 7
	end
	local runs: { { number } } = { { RAILS.x0, RAILS.x1 } }
	for _, cut in cuts do
		local kept = {}
		for _, run in runs do
			if cut[2] <= run[1] or cut[1] >= run[2] then
				table.insert(kept, run)
			else
				if cut[1] > run[1] then
					table.insert(kept, { run[1], cut[1] })
				end
				if cut[2] < run[2] then
					table.insert(kept, { cut[2], run[2] })
				end
			end
		end
		runs = kept
	end
	for _, side in { -2.4, 2.4 } do
		for _, run in runs do
			local x0 = run[1]
			while x0 < run[2] - 0.5 do
				local x1 = math.min(x0 + 80, run[2])
				table.insert(
					rails,
					part(
						rl,
						Vector3.new(x1 - x0, 0.5, 0.35),
						CFrame.new(W((x0 + x1) / 2, G + 0.55, RAILS.z + side)),
						rust,
						M.CorrodedMetal,
						{
							Name = "Rail",
						}
					)
				)
				x0 = x1
			end
		end
	end
	-- (A rail's foot and head, tie plates, the ties between and the ballast: GreenLooks' "railline".)
	GreenLooks.railLine(rl, ties, rails)
	for _, cut in cuts do
		local cx = (cut[1] + cut[2]) / 2
		for _, s in { -1, 1 } do
			-- (Clear of the street lights there: a little further from the tracks if need be.)
			local spot = V2(cx + s * (ROAD_HALF + 3), RAILS.z + s * 7)
			for _, off in { 7, 10, 13 } do
				spot = V2(cx + s * (ROAD_HALF + 3), RAILS.z + s * off)
				local clear = true
				for _, l in plan.lamps do
					if (l.p - spot).Magnitude < 4 then
						clear = false
					end
				end
				if clear then
					break
				end
			end
			local m = Parts.model("CrossingSign", rl)
			Parts.post(m, W(spot.X, G - 0.4, spot.Y), 9.4, 0.3, C.Steel, M.Metal)
			for i, text in { "Railroad", "Crossing" } do
				local blade = part(
					m,
					Vector3.new(5.4, 0.8, 0.12),
					CFrame.new(W(spot.X, G + 7.8, spot.Y))
						* CFrame.Angles(0, if s < 0 then 0 else math.pi, 0)
						* CFrame.new(0, 0, -0.2 - (i - 1) * 0.14) -- (the second in front of the first)
						* CFrame.Angles(0, 0, if i == 1 then math.rad(40) else math.rad(-40)),
					C.White,
					M.Metal,
					{ Name = "Blade" }
				)
				signBlades(blade, text, C.Black)
			end
			-- (GreenLooks' "crossingsign": a footing, clamps, a cap and a reflecting strip, into the
			-- sign's own Model and off its blades. Kept old: the bare pole.)
			GreenLooks.crossingSign(
				m,
				CFrame.new(W(spot.X, G, spot.Y)) * CFrame.Angles(0, if s < 0 then 0 else math.pi, 0),
				9
			)
			Parts.breakable(m, "Sign")
		end
	end
	-- Road closed, just inside the east boundary (the police come in past it).
	local bx = PLAY.x1 - 6
	local bp = Layout.countyAt(bx)
	for _, off in { -6, 0, 6 } do
		local c = W(bx, G, bp.Y + off)
		-- (GreenLooks' "roadbarrier": the board and its legs go into its Model, with slanted bands,
		-- a steel edge, skids, braces and two unlit lamps. Kept old: three bare boards.)
		local into: Instance = GreenLooks.roadBarrier(parent, c) or parent
		part(
			into,
			Vector3.new(0.4, 3.2, 5),
			CFrame.new(c + Vector3.new(0, 2.6, 0)),
			Color3.fromRGB(214, 140, 40),
			M.Wood,
			{
				Name = "Barrier",
			}
		)
		for _, dz in { -2, 2 } do
			part(into, Vector3.new(1.6, 2.6, 0.25), CFrame.new(c + Vector3.new(0, 1.3, dz)), C.White, M.Wood)
		end
	end
	-- Invisible boundary walls round the playable box.
	local h = 80
	local function wall(c: Vector3, size: Vector3)
		part(parent, size, CFrame.new(c), Color3.new(), M.SmoothPlastic, {
			Name = "Boundary",
			Transparency = 1,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
	local mx, mz = (PLAY.x0 + PLAY.x1) / 2, (PLAY.z0 + PLAY.z1) / 2
	local sx, sz = PLAY.x1 - PLAY.x0, PLAY.z1 - PLAY.z0
	wall(W(mx, h / 2 - 10, PLAY.z0), Vector3.new(sx + 4, h, 2))
	wall(W(mx, h / 2 - 10, PLAY.z1), Vector3.new(sx + 4, h, 2))
	wall(W(PLAY.x0, h / 2 - 10, mz), Vector3.new(2, h, sz + 4))
	wall(W(PLAY.x1, h / 2 - 10, mz), Vector3.new(2, h, sz + 4))
	return fieldLoot
end

-- Road graph -------------------------------------------------------------------------------------------
-- Nodes every ≤ 50 along every road (shared where roads meet), a ring round each turning circle,
-- and the extra stops (the station's lot mouth) joined to the nearest nodes.

local function roadGraph(
	town: Town,
	extraNodes: { { at: Vector2, link: number } }
): { nodes: { Vector3 }, links: { { number } } }
	local plan = town.plan
	local G = town.G
	local nodes: { Vector3 } = {}
	local links: { { number } } = {}
	local index: { [string]: number } = {}
	local adj: { [number]: { [number]: boolean } } = {}
	local function node(p: Vector2): number
		local key = math.round(p.X) .. "," .. math.round(p.Y)
		local i = index[key]
		if i then
			return i
		end
		table.insert(nodes, W(p.X, G, p.Y))
		index[key] = #nodes
		adj[#nodes] = {}
		return #nodes
	end
	local function link(a: number, b: number)
		if a ~= b and not adj[a][b] then
			table.insert(links, { a, b })
			adj[a][b] = true
			adj[b][a] = true
		end
	end
	local function degree(i: number): number
		local n = 0
		for _ in adj[i] do
			n += 1
		end
		return n
	end
	local function nearest(id: number, count: number)
		local near = {}
		for i, n in nodes do
			if i ~= id and not adj[id][i] then
				table.insert(near, { i = i, d = (n - nodes[id]).Magnitude })
			end
		end
		table.sort(near, function(p, q)
			return p.d < q.d
		end)
		for kk = 1, math.min(count, #near) do
			link(id, near[kk].i)
		end
	end
	local function chain(points: { Vector2 })
		local prev: number? = nil
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local n = math.max(1, math.ceil((b - a).Magnitude / 50))
			for k = 0, n - 1 do
				local id = node(a:Lerp(b, k / n))
				if prev then
					link(prev, id)
				end
				prev = id
			end
		end
		local last = node(points[#points])
		if prev then
			link(prev, last)
		end
	end
	for _, r in plan.roads do
		if r.id == "cr9" then
			-- (Ends where the police come in, inside the boundary.)
			local pts = table.clone(r.points)
			pts[#pts] = POLICE_IN
			chain(pts)
		else
			chain(r.points)
		end
	end
	-- Each turning circle: a ring of nodes, joined to its stem at the top.
	for _, r in plan.roads do
		local ct = r.court
		if ct then
			local stem = r.points[#r.points]
			local toStem = (stem - ct.c).Unit
			local a0 = math.atan2(toStem.Y, toStem.X)
			local ring = {}
			for i = 0, 7 do
				local a = a0 + i * math.pi / 4
				table.insert(ring, node(ct.c + V2(math.cos(a), math.sin(a)) * (ct.r * 0.6)))
			end
			for i = 1, #ring do
				link(ring[i], ring[i % #ring + 1])
			end
			link(node(stem), ring[1])
		end
	end
	-- A road that leaves another between its nodes (Quarry Road off the county road): its end
	-- joined to the two nearest.
	for _, j in plan.junctions do
		local id = node(j.p)
		if degree(id) <= 1 then
			nearest(id, 2)
		end
	end
	for _, ex in extraNodes do
		nearest(node(ex.at), ex.link)
	end
	return { nodes = nodes, links = links }
end

-- Landmarks -----------------------------------------------------------------------------------------------

local function nearestOnRoads(plan: Plan, p: Vector2): Vector2
	local best, bestD = p, math.huge
	for _, s in plan.segs do
		local ab = s.b - s.a
		local t = math.clamp((p - s.a):Dot(ab) / ab:Dot(ab), 0, 1)
		local q = s.a + ab * t
		local d = (p - q).Magnitude
		if d < bestD then
			best, bestD = q, d
		end
	end
	return best
end

-- The plots as agent L gets them (docs/CAREER.md "T + L → everyone"; "As built (phase 2, T)"):
-- Mansion, Police, Apartments, Shop (`kind` = `variant` = TechShop | JewelryStore | Boutique),
-- Abandoned, GasStation; and with Layout.ALL_SHOPS / Layout.BANK: Shop2, Shop3 (the other two
-- variants) and Bank.
local function makePlots(town: Town): { [string]: any }
	local G = town.G
	local plots: { [string]: any } = {}
	for name, p in town.plan.plots do
		local b = p.box
		local f: Vector2 = p.f
		local pos = W(b.c.X, G, b.c.Y)
		local cf = CFrame.lookAt(pos, pos + Vector3.new(f.X, 0, f.Y))
		local t = V2(-f.Y, f.X) -- (the plot's right: along the road, its near lane's way)
		local ct = p.court
		local c2 = if ct then ct.c - f * (ct.r * 0.6) else p.rp - f * 5.5
		local cpos = W(c2.X, G, c2.Y)
		local entry: { [string]: any } = {
			cf = cf,
			size = p.size,
			curb = CFrame.lookAt(cpos, cpos + Vector3.new(t.X, 0, t.Y)),
			ground = G,
			kind = p.kind,
			variant = p.variant,
			site = p.site,
		}
		-- `paint(x0, z0, x1, z1, material)`: repaint the terrain's top over plot-local x0..x1 ×
		-- z0..z1 (cf's object space: x across the front, z toward the back, so the front edge is
		-- z = -size.Y / 2).
		entry.paint = function(x0: number, z0: number, x1: number, z1: number, material: Enum.Material)
			local mid = cf * Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2) - O
			paintBox(
				V2(mid.X, mid.Z),
				V2(cf.RightVector.X, cf.RightVector.Z),
				V2(cf.LookVector.X, cf.LookVector.Z),
				math.abs(x1 - x0) / 2,
				math.abs(z1 - z0) / 2,
				function()
					return material
				end
			)
		end
		if p.mouth then
			-- The lot's mouth on the plot's front edge (looking out to the road), and the exit:
			-- the near lane of the road at the mouth, facing along it.
			local mouth = cf * CFrame.new(p.mouth, 0, -p.size.Y / 2)
			entry.mouth = mouth
			local q = nearestOnRoads(town.plan, V2(mouth.Position.X - O.X, mouth.Position.Z - O.Z))
			local lane = q - f * 5.5
			local lp = W(lane.X, G, lane.Y)
			entry.exit = CFrame.lookAt(lp, lp + Vector3.new(t.X, 0, t.Y))
		end
		plots[name] = entry
	end
	return plots
end

-- Agent L's Landmarks.build(root, out, plots), when it's there (it may not be yet).
local function buildLandmarks(root: Instance, out: { [string]: any }, plots: { [string]: any }): boolean
	local mod = script:FindFirstChild("Landmarks")
	if not mod or not mod:IsA("ModuleScript") then
		return false
	end
	local ok, Landmarks = pcall(require, mod)
	if not ok or typeof(Landmarks) ~= "table" or typeof(Landmarks.build) ~= "function" then
		warn("[Career] Landmarks failed to load: " .. tostring(Landmarks))
		return false
	end
	local okB, err = pcall(Landmarks.build, root, out, plots)
	if not okB then
		warn("[Career] Landmarks.build failed: " .. tostring(err))
	end
	return okB
end

local function countIn(inst: Instance): (number, number)
	local parts, lights = 0, 0
	for _, d in inst:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		elseif d:IsA("Light") then
			lights += 1
		end
	end
	return parts, lights
end

-- Build --------------------------------------------------------------------------------------------------

-- The ground the plan already claims (the woods and hills keep off it): every lot, plot and the park.
local function planRects(plan: Plan): { Rect }
	local out = {}
	for _, lot in plan.lots do
		table.insert(out, lot.geom.box.aabb)
	end
	for _, lot in plan.vacants do
		table.insert(out, lot.geom.box.aabb)
	end
	for _, p in plan.plots do
		table.insert(out, grow(p.box.aabb, 4))
	end
	table.insert(out, grow(plan.park.box.aabb, 4))
	return out
end

-- Builds a town into `root` and refills `out` in place (table.clear, then every field: every part
-- of Career holds this table). `opts.seed`: the town (the same seed, the same town); nil, a new
-- one. A town already there is taken down first.
function Neighborhood.build(root: Instance, out: { [string]: any }, opts: { seed: number? }?): { [string]: any }
	local t0 = os.clock()
	local seed = if opts and typeof(opts.seed) == "number"
		then math.floor(opts.seed)
		else Random.new():NextInteger(1, 999999)
	HomeGuns.night() -- (tonight's luck with armed owners: Career/HomeGuns' NIGHT_DICE)
	if root:FindFirstChild("Neighborhood") or root:FindFirstChild("Landmarks") then
		Neighborhood.destroy(root)
	end
	local rng = Random.new(seed)
	local plan = Layout.plan(rng, Houses.TEMPLATE_SIZE, function(template: string): boolean
		return Houses.basementRect(template) ~= nil
	end)
	local town: Town = { plan = plan, G = 2, streetLights = {}, rocks = {}, keepOut = planRects(plan), seed = seed }

	table.clear(out)
	out.Seed = seed
	out.Houses = {}
	out.Rocks = town.rocks
	out.Wilds = {}
	out.StreetLights = town.streetLights
	out.Arrive = {}
	local folder = Parts.folder("Neighborhood", root)
	folder:SetAttribute("Seed", seed)

	-- Terrain first (and the lots' paths and footprints, the basements' pits), then let it settle
	-- so rays meet it.
	local park = parkLayout(plan.park, rng)
	terrain(town, rng, park, root:FindFirstChild("BaseCamp") ~= nil)
	for _, lot in plan.lots do
		paintLot(lot)
		carveBasement(lot)
	end
	for _, lot in plan.vacants do
		paintVacant(lot)
	end
	local tTerrain = os.clock() - t0
	task.wait()
	town.G = groundAt(town, 0, MILL_Z)
	local G = town.G

	-- Roads: lines, signs, street lights.
	local roadsF = Parts.folder("Roads", folder)
	local lightsF = Parts.folder("StreetLights", folder)
	for _, r in plan.roads do
		lines(town, roadsF, r)
	end
	if EDGE_LINES_EVERYWHERE then
		edgeLines(town, roadsF)
	end
	for _, s in plan.signs do
		sign(town, roadsF, s)
	end
	for _, l in plan.lamps do
		streetLight(town, lightsF, l)
	end
	task.wait()

	-- Houses, a frame apart; the vacant lots; the park.
	local housesF = Parts.folder("Houses", folder)
	for _, lot in plan.lots do
		local ok, rect = pcall(buildLot, town, housesF, lot, out)
		if ok then
			table.insert(town.keepOut, rect)
		else
			warn("[Career] house " .. tostring(lot.id) .. " failed: " .. tostring(rect))
		end
		task.wait()
	end
	for _, lot in plan.vacants do
		local ok, rect = pcall(buildVacant, town, housesF, lot)
		if ok then
			table.insert(town.keepOut, rect)
		else
			warn("[Career] vacant lot " .. tostring(lot.id) .. " failed: " .. tostring(rect))
		end
	end
	local tHouses = os.clock() - t0
	local okPark, parkOut = pcall(buildPark, town, Parts.folder("Park", folder), park, rng)
	if not okPark then
		warn("[Career] the park failed: " .. tostring(parkOut))
	end
	task.wait()

	-- (The field as a place that holds loot, Neighborhood/Field's FIELD_LOOT: shaped as a house is
	-- to Career/Loot, and kept apart from out.Houses, which are buildings to everyone else.)
	out.Field = extras(town, Parts.folder("Extras", folder), rng)

	-- The plots for L, then the road graph (every road, the courts' rings, the station's mouth).
	local plots = makePlots(town)
	local extra = {}
	local police = plots.Police
	if police and police.exit then
		local e = police.exit.Position - O
		table.insert(extra, { at = V2(e.X, e.Z), link = 2 })
	end
	out.Road = roadGraph(town, extra)
	-- How far a world point is from the nearest road's centre line (Layout.roadDist: a turning
	-- circle counts whole), and the carriageway's half width. Residents' kit.onRoad: who's on the road.
	out.RoadDist = function(p: Vector3): number
		return Layout.roadDist(plan, p.X - O.X, p.Z - O.Z)
	end
	out.RoadHalf = ROAD_HALF
	local pin = W(POLICE_IN.X, G, POLICE_IN.Y)
	out.PoliceIn = CFrame.lookAt(pin, W(850, G, -40))
	out.Plots = plots
	out.Park = if okPark then parkOut else nil
	local roadNames = {}
	for _, r in plan.roads do
		table.insert(roadNames, r.name)
	end
	out.Town = {
		seed = seed,
		sites = plan.sites,
		shop = plan.shopKind,
		shops = plan.shops, -- ({ plot, kind } each: every shop of this town, the seed's own first)
		roads = roadNames,
		houses = #plan.lots,
		vacant = #plan.vacants,
	}

	-- Agent L's buildings on the plots (they add their own out.Houses and out.PoliceStation).
	local nHomes = #out.Houses
	local tL = os.clock()
	local landmarks = buildLandmarks(root, out, plots)
	tL = os.clock() - tL

	local planted, treeParts = woods(town, Parts.folder("Woods", folder), rng)

	-- Spots ----------------------------------------------------------------------------------------
	-- Rocks along the road shoulders, the field's fence and the rail line too.
	for _ = 1, 22 do
		local sg = plan.segs[rng:NextInteger(1, #plan.segs)]
		local p = sg.a:Lerp(sg.b, rng:NextNumber(0.1, 0.9))
		local dir = (sg.b - sg.a).Unit
		local q = p + V2(-dir.Y, dir.X) * (if rng:NextNumber() < 0.5 then -1 else 1) * (ROAD_HALF + 5)
		local clear = inRect(PLAY, q.X, q.Y, -10)
			and not nearStop(plan, q, 20)
			and Layout.roadDist(plan, q.X, q.Y) > ROAD_HALF + 2
		for _, k in town.keepOut do
			clear = clear and not inRect(k, q.X, q.Y)
		end
		if clear then
			table.insert(town.rocks, CFrame.new(W(q.X, G, q.Y)))
		end
	end
	for i = 1, 4 do
		table.insert(town.rocks, CFrame.new(W(FIELD.x0 + i * 50, G, FIELD.z0 + 4)))
	end
	for i = 1, 4 do
		local rx = RAILS.x0 + 60 + i * 70
		if Layout.roadDist(plan, rx, RAILS.z + 6) > ROAD_HALF + 2 then
			table.insert(town.rocks, CFrame.new(W(rx, G, RAILS.z + 6)))
		end
	end

	-- The truck backs into the lay-by: its front faces north, its back doors the road. (Its cab
	-- reaches 13.5 ahead of this, its ramp 19 behind: Career/Base.)
	local truck = W((LAYBY.x0 + LAYBY.x1) / 2 - 12, G, -54)
	out.TruckSpot = CFrame.lookAt(truck, truck + Vector3.new(0, 0, -1))
	local car = W(LAYBY.x1 - 14, G, -46)
	out.CarSpot = CFrame.lookAt(car, car + Vector3.new(0, 0, 1))
	-- Arrival: just past the foot of the truck's ramp (character height: ground + 3), looking
	-- at the houses.
	for _, x in { -6, -2, 2, 6, 10 } do -- (five: a full crew)
		local p = truck + Vector3.new(x, 3, 23)
		table.insert(out.Arrive, CFrame.lookAt(p, p + Vector3.new(-1, 0, 0.35)))
	end
	for _, wd in plan.wilds do
		table.insert(out.Wilds, { center = W(wd.c.X, G, wd.c.Y), radius = wd.r })
	end
	out.Ground = G
	out.Bounds = { min = W(PLAY.x0, G - 20, PLAY.z0), max = W(PLAY.x1, G + 200, PLAY.z1) }
	-- The plan itself (Layout's, pure data: local coordinates), for the map on screen: its roads,
	-- turning circles and park (Career/TownMap; Config.MiniMap, Config.BigMap).
	out.Plan = plan

	-- For the client (World): the open town (street grade: the lots, plots, park and the lit
	-- roads' corridors), base camp. The seed too.
	local core = {}
	for _, r in plan.street do
		table.insert(core, { O.X + r.x0, O.Z + r.z0, O.X + r.x1, O.Z + r.z1 })
	end
	folder:SetAttribute("Core", HttpService:JSONEncode(core))
	folder:SetAttribute("Base", HttpService:JSONEncode({ O.X + BASE.x0, O.Z + BASE.z0, O.X + BASE.x1, O.Z + BASE.z1 }))
	folder:SetAttribute("Ground", G)

	-- (Budgets, docs/CAREER.md phase 2: the town ≤ ~14k parts and ~300 lights; the map ≤ ~24k
	-- and ~420. "map" is everything under the night's root built so far.)
	local myParts, myLights = countIn(folder)
	local allParts, allLights = countIn(root)
	local sites = {}
	for kind, id in plan.sites do
		table.insert(sites, kind .. " " .. id)
	end
	table.sort(sites)
	local shopNames = {}
	for _, sh in plan.shops or {} do
		table.insert(shopNames, tostring(sh.kind))
	end
	local counts = { Home = 0, Hood = 0, Rich = 0, Party = 0 }
	local basements = 0
	for _, lot in plan.lots do
		counts[lot.kind] = (counts[lot.kind] or 0) + 1
		basements += if lot.basement then 1 else 0
	end
	print(
		string.format(
			"[Career] town seed %d: %s · shop %s · %d houses (%d home, %d hood, %d rich, %d party; %d basements), %d vacant, park %s",
			seed,
			table.concat(sites, ", "),
			if #shopNames > 0 then table.concat(shopNames, " + ") else tostring(plan.shopKind),
			#plan.lots,
			counts.Home,
			counts.Hood,
			counts.Rich,
			counts.Party,
			basements,
			#plan.vacants,
			park.feature
		)
	)
	print(
		string.format(
			"[Career] town: %d houses (+%d landmarks%s), %d street lights, %d trees (~%d parts), terrain %.2fs, houses %.2fs, landmarks %.2fs, all %.2fs · parts: town %d, map %d · lights: town %d, map %d",
			nHomes,
			#out.Houses - nHomes,
			if landmarks then "" else ", no Landmarks module",
			#town.streetLights,
			planted,
			treeParts,
			tTerrain,
			tHouses - tTerrain,
			tL,
			os.clock() - t0,
			myParts,
			allParts,
			myLights,
			allLights
		)
	)
	return out
end

-- Takes the town down: its folder and the landmarks' (L's). Its terrain stays until the next
-- build, which fills the box again before it paints.
function Neighborhood.destroy(root: Instance)
	for _, name in { "Neighborhood", "Landmarks" } do
		local f = root:FindFirstChild(name)
		while f do
			f:Destroy()
			f = root:FindFirstChild(name)
		end
	end
end

-- Every house door shut, and the locked ones locked again (Search group "Career"). Runs at the
-- session's start (Career's `each("reset")`); call it again as each heist starts.
function Neighborhood.resetDoors()
	Search.reset(Houses.GROUP)
end

function Neighborhood.reset(_difficulty)
	Neighborhood.resetDoors()
end

return Neighborhood
