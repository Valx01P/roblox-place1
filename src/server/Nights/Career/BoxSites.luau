-- ModuleScript → Server.Nights.Career.BoxSites
-- Where a town's drop boxes go (2026-12-16; Shared.CareerHaul's DROP_BOXES, where the owner's
-- words and the numbers are; server Career/DropBoxes builds them). Pure data, as
-- Neighborhood/Layout is: the plan's local XZ as Vector2, no instances and no requires (Layout
-- and the numbers are handed in), so the same code runs offline over as many seeds as are wanted.
--
--   • `spots`: every place a box could stand by the plan. Each road is walked, both sides, a
--     spot every B.Step studs, the box's middle B.Out from the centre line (on the shoulder: the
--     carriageway ends at 11, a lot comes no nearer than 13.4) and its mouth to the road. A spot
--     is dropped when it's within B.Corner of a junction or a road's end, in or by a turning
--     circle, outside the town's play area, in or by the lay-by, nearer another stretch of road
--     than its own (the inside of a bend, a second road), inside a lot, a plot or the park,
--     within B.Mouth of a driveway's or a front walk's mouth, along a storefront or the gas
--     station's forecourt, by a landmark's gate or lot mouth, on a guest's parked car, or on a
--     street sign or a lamp post.
--   • `choose`: which of them get a box. The buildings are what the boxes are for, and the
--     truck serves the ones near it. Over and over: the building furthest from any box or the
--     truck (and further than B.Near) is found, and a box goes on the spot within B.Near of it
--     that brings the most such buildings within B.Near (of those, the one nearest the middle of
--     them); with no spot that near, on the nearest that brings it nearer at all. A spot must be
--     B.FromTruck from the truck and B.Apart from every box already chosen. `ok`, when given,
--     has the last word on a spot (DropBoxes' look at the ground itself: flat, nothing standing
--     there): refused, the next best is tried. It stops at B.Count boxes, or when no building is
--     further than B.Near from one, or when nothing more can be done for those that are.
--   • `measure`: what a choice comes to, for the Studio command and an offline run.

local BoxSites = {}

export type Site = {
	p: Vector2, -- the box's middle
	at: Vector2, -- the point on the road's centre line it stands by
	toRoad: Vector2, -- unit, from the box to the road
	road: string, -- that road's name
	bad: string?, -- what `ok` found wrong with it (a spot that's been refused isn't tried again)
}

-- Every spot a box could stand on, by the plan alone.
function BoxSites.spots(Layout: any, plan: any, B: any): { Site }
	local list: { Site } = {}
	local half = Layout.ROAD_HALF
	local rects = {}
	for _, lot in plan.lots do
		table.insert(rects, lot.geom.box.aabb)
	end
	for _, lot in plan.vacants do
		table.insert(rects, lot.geom.box.aabb)
	end
	for _, p in plan.plots do
		table.insert(rects, p.box.aabb)
	end
	if plan.park then
		table.insert(rects, plan.park.box.aabb)
	end
	-- (a junction, and where a road starts or ends: cars turn there, or it's the edge of the map)
	local corners: { Vector2 } = {}
	for _, j in plan.stops do
		table.insert(corners, j)
	end
	for _, r in plan.roads do
		table.insert(corners, r.points[1])
		table.insert(corners, r.points[#r.points])
	end
	local function blocked(p: Vector2, at: Vector2, along: Vector2, toRoad: Vector2): boolean
		if not Layout.inRect(Layout.PLAY, p.X, p.Y, -12) or Layout.inRect(Layout.LAYBY, p.X, p.Y, 12) then
			return true
		end
		for _, c in corners do
			if (at - c).Magnitude < B.Corner then
				return true
			end
		end
		for _, ct in plan.courts do
			if (p - ct.c).Magnitude < ct.r + 6 then
				return true
			end
		end
		-- (its own road is B.Out away. Anything nearer is another stretch of road; and its two
		-- front corners are off every carriageway)
		if Layout.roadDist(plan, p.X, p.Y) < B.Out - 0.25 then
			return true
		end
		for _, side in { -1, 1 } do
			local c = p + along * (side * B.Wide / 2) + toRoad * (B.Deep / 2)
			if Layout.roadDist(plan, c.X, c.Y) < half + 0.4 then
				return true
			end
		end
		for _, r in rects do
			if Layout.inRect(r, p.X, p.Y, -1) then
				return true
			end
		end
		for _, m in plan.mouths do
			if (p - m).Magnitude < B.Mouth then
				return true
			end
		end
		for _, fr in plan.fronts do
			if Layout.segDist(p, fr.a, fr.b) < 8 then
				if fr.all then
					return true
				end
				for _, g in fr.gates do
					if (p - g).Magnitude < 18 then
						return true
					end
				end
			end
		end
		for _, car in plan.parked do
			if (p - car).Magnitude < 12 then
				return true
			end
		end
		for _, s in plan.signs do
			if (p - s.p).Magnitude < 6 then
				return true
			end
		end
		for _, l in plan.lamps do
			if (p - l.p).Magnitude < 5 then
				return true
			end
		end
		return false
	end
	for _, r in plan.roads do
		local pts = r.points
		local s = B.Step / 2
		local acc = 0
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			if len < 1e-3 then
				continue
			end
			local dir = (b - a) / len
			local n = Vector2.new(-dir.Y, dir.X)
			while s <= acc + len do
				local at = a + dir * (s - acc)
				for _, side in { 1, -1 } do
					local p = at + n * (side * B.Out)
					local toRoad = n * -side
					if not blocked(p, at, dir, toRoad) then
						table.insert(list, { p = p, at = at, toRoad = toRoad, road = r.name })
					end
				end
				s += B.Step
			end
			acc += len
		end
	end
	return list
end

-- Which spots get a box: see the header. `demand`: the buildings; `truck`: where it stands.
function BoxSites.choose(
	spots: { Site },
	demand: { Vector2 },
	truck: Vector2,
	B: any,
	ok: ((Site) -> boolean)?
): { Site }
	local picked: { Site } = {}
	local served: { number } = table.create(#demand)
	for i, d in demand do
		served[i] = (d - truck).Magnitude
	end
	local dead: { [number]: boolean } = {}
	local tries = 0
	while #picked < B.Count and tries < 400 do
		tries += 1
		local wi, wd = nil, B.Near
		for i in demand do
			if not dead[i] and served[i] > wd then
				wi, wd = i, served[i]
			end
		end
		if not wi then
			break
		end
		local target = demand[wi]
		local best: Site? = nil
		local bestScore = -math.huge
		for _, c in spots do
			if c.bad then
				continue
			end
			local dist = (c.p - target).Magnitude
			if dist > wd - 10 or (c.p - truck).Magnitude < B.FromTruck then
				continue -- (no nearer than what it has; or too near the truck)
			end
			local clear = true
			for _, q in picked do
				if (q.p - c.p).Magnitude < B.Apart then
					clear = false
					break
				end
			end
			if not clear then
				continue
			end
			local score = -dist
			if dist <= B.Near then
				local n, sum = 0, 0
				for i, d in demand do
					local to = (d - c.p).Magnitude
					if served[i] > B.Near and to <= B.Near then
						n += 1
						sum += to
					end
				end
				score = 1000 * n - sum / math.max(n, 1)
			else
				score -= 1e6 -- (after every spot that's within B.Near of it)
			end
			if score > bestScore then
				best, bestScore = c, score
			end
		end
		if not best then
			dead[wi] = true -- (nothing can be done for it)
			continue
		end
		if ok and not ok(best) then
			best.bad = best.bad or "refused"
			continue
		end
		table.insert(picked, best)
		for i, d in demand do
			served[i] = math.min(served[i], (d - best.p).Magnitude)
		end
	end
	return picked
end

-- What a choice comes to: the nearest two boxes, the nearest to the truck, the furthest a building
-- is from a box or the truck, how many buildings are further than B.Near from one, and the mean.
function BoxSites.measure(picked: { Site }, demand: { Vector2 }, truck: Vector2, B: any): { [string]: number }
	local pair, near = math.huge, math.huge
	for i, a in picked do
		near = math.min(near, (a.p - truck).Magnitude)
		for j = i + 1, #picked do
			pair = math.min(pair, (a.p - picked[j].p).Magnitude)
		end
	end
	local worst, far, sum = 0, 0, 0
	local before, farBefore = 0, 0
	for _, d in demand do
		local was = (d - truck).Magnitude
		local best = was
		for _, a in picked do
			best = math.min(best, (a.p - d).Magnitude)
		end
		worst = math.max(worst, best)
		before = math.max(before, was)
		sum += best
		if best > B.Near then
			far += 1
		end
		if was > B.Near then
			farBefore += 1
		end
	end
	return {
		boxes = #picked,
		pair = pair,
		truck = near,
		worst = worst,
		far = far,
		mean = if #demand > 0 then sum / #demand else 0,
		worstBefore = before,
		farBefore = farBefore,
		buildings = #demand,
	}
end

return BoxSites
