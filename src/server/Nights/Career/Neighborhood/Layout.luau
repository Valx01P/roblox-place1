-- ModuleScript → Server.Nights.Career.Neighborhood.Layout
-- The town's plan for one seed (docs/CAREER.md phase 2d, "T: a seeded town"). Pure data: local
-- XZ coordinates as Vector2 (world = (4000, 0, 0) + (x, y, z)), no instances and no requires, so
-- the same code runs offline to check thousands of seeds. Neighborhood/init builds the plan.
--   • Always: Maple Loop, Mill Road and County Road 9 (the road in), the lay-by, the field.
--   • Landmarks: the Mansion, the Police station, the Apartments, the shop (TechShop,
--     JewelryStore or Boutique, a third each), the gas station and the Abandoned house each take
--     one of their 2–3 sites (SITES), and so does the park (built by Neighborhood/init, not L).
--     The roads a site needs come with it.
--   • Every shop, and the bank (2026-12-18, Layout.ALL_SHOPS and Layout.BANK): the two shops the
--     seed did not pick and the bank each take one of EXTRA_SITES, after the roads are settled
--     and before the lots, on dice of their own, apart from each other (EXTRAS, below: where one
--     more roadside building goes).
--   • Optional roads (Main Street, Pine Court, Elm Court, Rail Street) are added at random when
--     they're clear of the plots. The dead-end lanes (Hollow Lane, Quarry Road, Rail Street's
--     long run past the tracks) only come with the abandoned house: lit until their last stretch,
--     then one unsteady lamp.
--   • Lots (SLOTS, on the roads that exist): a Party house in about 80% of towns, 1–3 Rich, 2–5
--     Hood, 1–2 vacant, Homes up to 16–20 houses in all, 3–6 basements. Every lot must fit: clear
--     of the roads, the plots, the lay-by, the field, the rails and every other lot.
--   • Street lights (`plan.lamps`): every LIGHT_GAP along each road, alternating sides, two at
--     every junction, two on most turning circles, a lamp at each landmark frontage's corners.
-- `rng` is a Random (or anything with NextNumber / NextInteger).

local Layout = {}

export type Rect = { x0: number, x1: number, z0: number, z1: number }
export type Court = { c: Vector2, r: number, gravel: boolean?, lamps: number? }
export type Road = {
	id: string,
	name: string,
	short: string, -- (the street sign's text)
	points: { Vector2 },
	lights: boolean,
	lines: boolean,
	edges: boolean?,
	gap: number?,
	start: number?, -- the first lamp's distance along it (default gap / 2)
	sidewalks: boolean?,
	darkAfter: number?, -- no regular lamps past this far along it
	worn: boolean?, -- cracked, patched asphalt
	court: Court?, -- the turning circle at its end
	deadEnd: boolean?, -- the abandoned house's lane
}
export type Seg = { a: Vector2, b: Vector2, road: Road }
-- A rectangle: centre, its two axes (unit, at right angles), half sizes, and its AABB.
export type Box = { c: Vector2, r: Vector2, f: Vector2, hw: number, hd: number, aabb: Rect }
export type Lamp = { p: Vector2, toRoad: Vector2, corner: boolean?, mood: string? }
export type Plan = { [string]: any }

local function V2(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- Constants ------------------------------------------------------------------------------------------

local REGION = 1000 -- the Career box's half size
local ROAD_HALF = 11 -- two 11-stud lanes
local SHOULDER = 3
local CLEAR = ROAD_HALF + SHOULDER -- road centre → the nearest a lot or plot may come
local SETBACK = 38 -- road centre → a house's front wall
local YARD = SETBACK - CLEAR -- front lawn depth (24)
local PLOT_GAP = 16 -- road centre → a landmark plot's front edge (the shoulder, then a strip)
local LIGHT_GAP = 48
local POLE_OUT = ROAD_HALF + 2.5 -- road centre → a lamp post

local PLAY: Rect = { x0 = -720, x1 = 940, z0 = -720, z1 = 540 }
local BASE: Rect = { x0 = 600, x1 = 950, z0 = 600, z1 = 950 }
local FIELD: Rect = { x0 = 420, x1 = 700, z0 = 40, z1 = 320 }
local LAYBY: Rect = { x0 = 322, x1 = 402, z0 = -72, z1 = -22 }
local RAILS = { x0 = -720, x1 = -340, z = 304 } -- the old rail line (no trains)
local RAILS_RECT: Rect = { x0 = RAILS.x0, x1 = RAILS.x1, z0 = RAILS.z - 6, z1 = RAILS.z + 6 }

local LX0, LX1, LZ0, LZ1, LR = -280, 280, -220, 200, 40 -- Maple Loop
local MILL_Z = -10
local WEST_X = -520 -- Main Street's west end
local POLICE_IN = V2(925, -35) -- where the police come in (inside the east boundary)
local CR9 = { V2(LX1, MILL_Z), V2(420, -10), V2(560, -26), V2(700, -44), V2(850, -40), V2(REGION, -30) }

Layout.REGION = REGION
Layout.ROAD_HALF = ROAD_HALF
Layout.SHOULDER = SHOULDER
Layout.SETBACK = SETBACK
Layout.YARD = YARD
Layout.PLOT_GAP = PLOT_GAP
Layout.PLAY = PLAY
Layout.BASE = BASE
Layout.FIELD = FIELD
Layout.LAYBY = LAYBY
Layout.RAILS = RAILS
Layout.MILL_Z = MILL_Z
Layout.POLICE_IN = POLICE_IN

-- Geometry -------------------------------------------------------------------------------------------

local function segDist(p: Vector2, a: Vector2, b: Vector2): number
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
	return (p - (a + ab * t)).Magnitude
end
Layout.segDist = segDist

local function inRect(r: Rect, x: number, z: number, m: number?): boolean
	local k = m or 0
	return x > r.x0 - k and x < r.x1 + k and z > r.z0 - k and z < r.z1 + k
end
Layout.inRect = inRect

local function overlap(a: Rect, b: Rect, m: number): boolean
	return a.x0 - m < b.x1 and b.x0 - m < a.x1 and a.z0 - m < b.z1 and b.z0 - m < a.z1
end
Layout.overlap = overlap

local function pointRect(p: Vector2, r: Rect): number
	local dx = math.max(r.x0 - p.X, 0, p.X - r.x1)
	local dz = math.max(r.z0 - p.Y, 0, p.Y - r.z1)
	return math.sqrt(dx * dx + dz * dz)
end

local function cross(o: Vector2, a: Vector2, b: Vector2): number
	return (a.X - o.X) * (b.Y - o.Y) - (a.Y - o.Y) * (b.X - o.X)
end

local function segsCross(a: Vector2, b: Vector2, c: Vector2, d: Vector2): boolean
	local d1, d2 = cross(c, d, a), cross(c, d, b)
	local d3, d4 = cross(a, b, c), cross(a, b, d)
	return ((d1 > 0) ~= (d2 > 0)) and ((d3 > 0) ~= (d4 > 0))
end

-- Distance from the segment a–b to the rectangle r (0 if they touch).
local function segRect(a: Vector2, b: Vector2, r: Rect): number
	if inRect(r, a.X, a.Y) or inRect(r, b.X, b.Y) then
		return 0
	end
	local c = { V2(r.x0, r.z0), V2(r.x1, r.z0), V2(r.x1, r.z1), V2(r.x0, r.z1) }
	for i = 1, 4 do
		if segsCross(a, b, c[i], c[i % 4 + 1]) then
			return 0
		end
	end
	local d = math.min(pointRect(a, r), pointRect(b, r))
	for i = 1, 4 do
		d = math.min(d, segDist(c[i], a, b))
	end
	return d
end

local function makeBox(c: Vector2, r: Vector2, f: Vector2, hw: number, hd: number): Box
	local ex = math.abs(r.X) * hw + math.abs(f.X) * hd
	local ez = math.abs(r.Y) * hw + math.abs(f.Y) * hd
	return {
		c = c,
		r = r,
		f = f,
		hw = hw,
		hd = hd,
		aabb = { x0 = c.X - ex, x1 = c.X + ex, z0 = c.Y - ez, z1 = c.Y + ez },
	}
end
Layout.makeBox = makeBox

local function toBox(b: Box, p: Vector2): Vector2
	local d = p - b.c
	return V2(d:Dot(b.r), d:Dot(b.f))
end

-- Is the box clear of every road (CLEAR from a centre line; a court's circle is solid)?
local function boxClear(b: Box, segs: { Seg }, courts: { Court }): boolean
	local lr: Rect = { x0 = -b.hw, x1 = b.hw, z0 = -b.hd, z1 = b.hd }
	for _, s in segs do
		if segRect(toBox(b, s.a), toBox(b, s.b), lr) < CLEAR - 0.6 then
			return false
		end
	end
	for _, ct in courts do
		if pointRect(toBox(b, ct.c), lr) < ct.r + SHOULDER - 0.6 then
			return false
		end
	end
	return true
end

-- Distance from (x, z) to the nearest road centre line (the courts' circles count as solid).
function Layout.roadDist(plan: Plan, x: number, z: number): number
	local p = V2(x, z)
	local best = math.huge
	for _, ct in plan.courts do
		best = math.min(best, math.max(0, (p - ct.c).Magnitude - ct.r + ROAD_HALF))
	end
	for _, s in plan.segs do
		local d = segDist(p, s.a, s.b)
		if d < best then
			best = d
		end
	end
	return best
end

local function shuffle<T>(rng: any, list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function chance(rng: any, p: number): boolean
	return rng:NextNumber() < p
end

-- Roads ------------------------------------------------------------------------------------------------

local COURTS: { [string]: Court } = {
	pine = { c = V2(0, -410), r = 30, lamps = 2 },
	elm = { c = V2(150, 290), r = 30, lamps = 2 },
	turn = { c = V2(WEST_X, 262), r = 22, lamps = 1 },
	hollow = { c = V2(WEST_X, -250), r = 18, gravel = true },
	railEnd = { c = V2(WEST_X, 428), r = 18, gravel = true },
	quarry = { c = V2(780, -318), r = 18, gravel = true },
}

-- County Road 9 at x: the point on it and its direction (west → east).
local function countyAt(x: number): (Vector2, Vector2)
	for i = 1, #CR9 - 1 do
		local a, b = CR9[i], CR9[i + 1]
		if x >= a.X and x <= b.X then
			return a:Lerp(b, (x - a.X) / (b.X - a.X)), (b - a).Unit
		end
	end
	return CR9[#CR9], V2(1, 0)
end
Layout.countyAt = countyAt

-- A rounded corner about `c` (three points between the straights).
local function arc(list: { Vector2 }, c: Vector2, r: number, from: number, to: number)
	for i = 1, 3 do
		local t = from + (to - from) * i / 4
		table.insert(list, c + V2(math.cos(t), math.sin(t)) * r)
	end
end

local function loopPoints(): { Vector2 }
	local p = {}
	local h = math.pi / 2
	table.insert(p, V2(LX0 + LR, LZ0))
	table.insert(p, V2(0, LZ0)) -- (Pine Court)
	table.insert(p, V2(LX1 - LR, LZ0))
	arc(p, V2(LX1 - LR, LZ0 + LR), LR, -h, 0)
	table.insert(p, V2(LX1, LZ0 + LR))
	table.insert(p, V2(LX1, MILL_Z)) -- (Mill Road / County Road 9)
	table.insert(p, V2(LX1, LZ1 - LR))
	arc(p, V2(LX1 - LR, LZ1 - LR), LR, 0, h)
	table.insert(p, V2(LX1 - LR, LZ1))
	table.insert(p, V2(150, LZ1)) -- (Elm Court)
	table.insert(p, V2(LX0 + LR, LZ1))
	arc(p, V2(LX0 + LR, LZ1 - LR), LR, h, 2 * h)
	table.insert(p, V2(LX0, LZ1 - LR))
	table.insert(p, V2(LX0, MILL_Z)) -- (Mill Road / Main Street)
	table.insert(p, V2(LX0, LZ0 + LR))
	arc(p, V2(LX0 + LR, LZ0 + LR), LR, 2 * h, 3 * h)
	table.insert(p, V2(LX0 + LR, LZ0))
	return p
end

-- A fresh road record (`variant` "long": Rail Street's dead-end run past the tracks).
local function makeRoad(id: string, variant: string?): Road
	if id == "loop" then
		return { id = id, name = "Maple Loop", short = "Maple Loop", points = loopPoints(), lights = true, lines = true }
	elseif id == "mill" then
		return {
			id = id,
			name = "Mill Road",
			short = "Mill Rd",
			points = { V2(LX0, MILL_Z), V2(LX1, MILL_Z) },
			lights = true,
			lines = true,
		}
	elseif id == "cr9" then
		return {
			id = id,
			name = "County Road 9",
			short = "County Rd 9",
			points = table.clone(CR9),
			lights = true,
			lines = true,
			edges = true,
			gap = 56,
		}
	elseif id == "pine" then
		return {
			id = id,
			name = "Pine Court",
			short = "Pine Ct",
			points = { V2(0, LZ0), V2(0, COURTS.pine.c.Y + COURTS.pine.r) },
			lights = true,
			lines = false,
			gap = 44, -- (spaced to miss the stem lots' gates and walks)
			start = 30,
			court = COURTS.pine,
		}
	elseif id == "elm" then
		return {
			id = id,
			name = "Elm Court",
			short = "Elm Ct",
			points = { V2(150, LZ1), V2(150, COURTS.elm.c.Y - COURTS.elm.r) },
			lights = true,
			lines = false,
			start = 30,
			court = COURTS.elm,
		}
	elseif id == "main" then
		return {
			id = id,
			name = "Main Street",
			short = "Main St",
			points = { V2(LX0, MILL_Z), V2(WEST_X, MILL_Z) },
			lights = true,
			lines = true,
			sidewalks = true,
		}
	elseif id == "rail" and variant == "long" then
		return {
			id = id,
			name = "Rail Street",
			short = "Rail St",
			points = { V2(WEST_X, MILL_Z), V2(WEST_X, COURTS.railEnd.c.Y - COURTS.railEnd.r) },
			lights = true,
			lines = false,
			worn = true,
			darkAfter = 300, -- (lit past the last houses to the tracks; dark beyond)
			court = COURTS.railEnd,
			deadEnd = true,
		}
	elseif id == "rail" then
		return {
			id = id,
			name = "Rail Street",
			short = "Rail St",
			points = { V2(WEST_X, MILL_Z), V2(WEST_X, COURTS.turn.c.Y - COURTS.turn.r) },
			lights = true,
			lines = false,
			worn = true,
			court = COURTS.turn,
		}
	elseif id == "hollow" then
		return {
			id = id,
			name = "Hollow Lane",
			short = "Hollow Ln",
			points = { V2(WEST_X, MILL_Z), V2(WEST_X, COURTS.hollow.c.Y + COURTS.hollow.r) },
			lights = true,
			lines = false,
			worn = true,
			darkAfter = 150,
			court = COURTS.hollow,
			deadEnd = true,
		}
	else -- "quarry"
		local start = countyAt(780)
		return {
			id = "quarry",
			name = "Quarry Road",
			short = "Quarry Rd",
			points = { start, V2(780, COURTS.quarry.c.Y + COURTS.quarry.r) },
			lights = true,
			lines = false,
			worn = true,
			darkAfter = 170,
			court = COURTS.quarry,
			deadEnd = true,
		}
	end
end

-- Landmark sites ------------------------------------------------------------------------------------
-- `needs`: road id → "any" (or "long": Rail Street's dead-end run). A site faces its road at `rp`
-- (or on County Road 9 at x = `county`: its north side, or `south`), or sits beyond a turning
-- circle's far rim (`court` + `side`, the way out from the circle's centre), or (the park) fills
-- a block, `rect`. `mouth`: the police lot's mouth, plot-local x (the middle of PoliceStation's
-- lot, x 8..58).

type Site = {
	id: string,
	needs: { [string]: string }?,
	rp: Vector2?,
	f: Vector2?,
	county: number?,
	south: boolean?,
	court: string?,
	side: Vector2?,
	mouth: number?,
	rect: Rect?,
	gap: number?, -- (a county-road site's own distance back from the road, in place of PLOT_GAP)
}

local SIZES = {
	Mansion = V2(180, 160),
	Police = V2(120, 90),
	Apartments = V2(70, 50),
	Shop = V2(80, 60),
	Bank = V2(132, 112), -- (Neighborhood/BankCompound: a 68 x 52 building in a walled yard; BANK_COMPOUND)
	BankOld = V2(84, 66), -- (Neighborhood/Bank: a 52 x 36 building behind its lot)
	Lab = V2(120, 100), -- (Neighborhood/Lab's SIZE: a 64 x 44 building in a fenced plot)
	Burger = V2(80, 60), -- (Neighborhood/BurgerPlace's SIZE: the lot and the drive-thru lane)
	Casino = V2(220, 200), -- (Neighborhood/Casino's SIZE: a 140 x 100 building behind its forecourt)
	Dealership = V2(150, 104), -- (Neighborhood/Dealership's SIZE: the showroom behind two rows of cars)
	Prison = V2(200, 176), -- (Neighborhood/Prison's SIZE: the cell block inside its double fence)
	Abandoned = V2(90, 70),
	GasStation = V2(76, 54), -- (was 70 × 50: the shop grew from 30 × 18 to 36 × 22, Neighborhood/GasStation)
	Hotel = V2(88, 66), -- (Neighborhood/Hotel's SIZE: a 64 x 34 building behind its forecourt)
	Motel = V2(94, 64), -- (Neighborhood/Motel's SIZE: the row of rooms, the office, the lot and the pool)
	TruckStop = V2(94, 72), -- (Neighborhood/TruckStop's SIZE: the canopy, the shop and the car wash bay)
}

local SITES: { [string]: { Site } } = {
	Mansion = {
		{ id = "M1", needs = { pine = "any" }, court = "pine", side = V2(0, -1) }, -- north, closing Pine Court
		{ id = "M2", needs = { elm = "any" }, court = "elm", side = V2(0, 1) }, -- south, closing Elm Court
		{ id = "M3", county = 810 }, -- east, on the county road
	},
	Police = {
		{ id = "P1", county = 630, mouth = 33 }, -- on the county road, by the way in
		{ id = "P2", rp = V2(LX1, 110), f = V2(-1, 0), mouth = 33 }, -- the loop's east side
		{ id = "P3", needs = { main = "any" }, rp = V2(-440, MILL_Z), f = V2(0, -1), mouth = 33 }, -- Main Street
	},
	Apartments = {
		{ id = "W1", needs = { main = "any" }, rp = V2(-410, MILL_Z), f = V2(0, -1) },
		{ id = "W2", rp = V2(-20, MILL_Z), f = V2(0, -1) }, -- Mill Road, the middle of town
		{ id = "W3", needs = { main = "any", rail = "any" }, rp = V2(WEST_X, 160), f = V2(-1, 0) },
	},
	Shop = {
		{ id = "S1", needs = { main = "any" }, rp = V2(-430, MILL_Z), f = V2(0, 1) },
		{ id = "S2", county = 480 }, -- on the county road, past the lay-by
		{ id = "S3", rp = V2(140, MILL_Z), f = V2(0, 1) }, -- Mill Road
	},
	Abandoned = {
		{ id = "A1", needs = { main = "any", hollow = "any" }, court = "hollow", side = V2(0, -1) },
		{ id = "A2", needs = { quarry = "any" }, court = "quarry", side = V2(0, -1) },
		{ id = "A3", needs = { main = "any", rail = "long" }, court = "railEnd", side = V2(0, 1) },
	},
	GasStation = { -- (on a through road)
		{ id = "G1", county = 340, south = true }, -- the county road, at the edge of town
		{ id = "G2", needs = { main = "any" }, rp = V2(-340, MILL_Z), f = V2(0, 1) },
		{ id = "G3", rp = V2(-20, MILL_Z), f = V2(0, 1) }, -- Mill Road
	},
	Park = { -- (a whole block inside the loop: its north half or its south half)
		{ id = "K1", rect = { x0 = -95, x1 = 95, z0 = LZ0 + 16, z1 = MILL_Z - 16 } },
		{ id = "K2", rect = { x0 = -95, x1 = 95, z0 = MILL_Z + 16, z1 = LZ1 - 14 } },
	},
}
-- Every shop in every town, and the bank (2026-12-18, the owner: "you can add the clothing, tech,
-- and jewelery store all in town at the same time instead of them spawning in only one of them,
-- so all at once over town" and "there should be like some bank in town that you can break
-- into"). The seed's own shop stays on its plot, "Shop", exactly as it was; the other two take
-- the plots "Shop2" and "Shop3", and the bank "Bank", each on one of EXTRA_SITES.
--   Layout.ALL_SHOPS = false: one shop a town, as before (no Shop2 / Shop3).
--   Layout.BANK = false: no bank.
-- With both off the plan is the old one to the last lot. On, the roads, the old landmarks and
-- the park are still where the seed put them (the extra plots are picked after them, on a copy
-- of the dice); the lots are dealt again round the new plots, so a seed's houses differ.
Layout.ALL_SHOPS = true
Layout.BANK = true
-- The bank in a walled compound (2026-12-18, the owner: "the bank should have some kind of wall
-- perimater around it, like a larger land it's covering with the concrete floor and then wall
-- surrounding or something cool ... the bank should also be a bit bigger since there will be
-- guards inside"): its plot is SIZES.Bank, 132 x 112, and Neighborhood/Bank builds
-- Neighborhood/BankCompound on it. A town where no site takes that plot gets the old one
-- (SIZES.BankOld) and the old bank on it. false: the old plot and the old bank in every town,
-- to the stud as they were (the lots are dealt round the plots, so this moves a seed's houses).
Layout.BANK_COMPOUND = true
-- Two more roadside buildings (2026-12-18): the research lab (Neighborhood/Lab, the town's
-- hardest job) and the burger place (Neighborhood/BurgerPlace, open all night). false: no plot
-- for it, and the town as it was without it.
Layout.LAB = true
Layout.BURGER = true
-- The car dealership (2026-12-18, Neighborhood/Dealership: a showroom and lots full of cars).
-- false: no plot for it, and the town as it was without it.
Layout.DEALERSHIP = true
-- The prison (2026-12-18, the owner: "another cool place to add might be a prison";
-- Neighborhood/Prison, where an arrest ends up: Career/Jail). Far too big for any of EXTRA_SITES,
-- so it has one site of its own (PRISON_SITES: the county road's south side past the field, out
-- of town) and takes it before the others pick, with no dice drawn: every other plot is where
-- its seed put it, but that none takes X14 (the same stretch of road). false: no plot for it, the
-- town as it was without it, and an arrest is the arrest it was.
Layout.PRISON = true
-- The truck stop (2026-12-18: Neighborhood/TruckStop, the big gas station with its shop, open
-- all night; the small station stays where it was). false: no plot for it.
Layout.TRUCKSTOP = true
-- The motel (2026-12-18: Neighborhood/Motel, two storeys of rooms off a balcony). false: no
-- plot for it.
Layout.MOTEL = true
-- The hotel (2026-12-18: Neighborhood/Hotel, three storeys, the lobby open at night). false:
-- no plot for it.
Layout.HOTEL = true

-- Where an extra plot may go: mostly the loop's inside east and west sides, which no house slot
-- uses, then Mill Road and the loop's north and south sides inside, County Road 9 and Main
-- Street (only when the town has it). A plot takes the first, in shuffled order, that is clear of
-- the roads, the fixed ground and every other plot, and that lies EXTRA_APART from the other
-- shops and the bank (then nearer, when nothing so far apart is free).
local EXTRA_SITES: { Site } = {
	{ id = "X1", rp = V2(LX1, 100), f = V2(1, 0) }, -- the loop's east side, inside
	{ id = "X2", rp = V2(LX1, -110), f = V2(1, 0) },
	{ id = "X3", rp = V2(LX0, 100), f = V2(-1, 0) }, -- its west side, inside
	{ id = "X4", rp = V2(LX0, -110), f = V2(-1, 0) },
	{ id = "X5", rp = V2(150, MILL_Z), f = V2(0, 1) }, -- Mill Road, north side
	{ id = "X6", rp = V2(-150, MILL_Z), f = V2(0, 1) },
	{ id = "X7", rp = V2(150, MILL_Z), f = V2(0, -1) }, -- Mill Road, south side
	{ id = "X8", rp = V2(-150, MILL_Z), f = V2(0, -1) },
	{ id = "X9", rp = V2(170, LZ0), f = V2(0, -1) }, -- the loop's north side, inside
	{ id = "X10", rp = V2(-170, LZ0), f = V2(0, -1) },
	{ id = "X11", rp = V2(170, LZ1), f = V2(0, 1) }, -- its south side, inside
	{ id = "X12", rp = V2(-170, LZ1), f = V2(0, 1) },
	{ id = "X13", county = 480 }, -- County Road 9, north side
	{ id = "X14", county = 750, south = true }, -- County Road 9, south side, past the field
	{ id = "X15", needs = { main = "any" }, rp = V2(-430, MILL_Z), f = V2(0, 1) }, -- Main Street
	{ id = "X16", needs = { main = "any" }, rp = V2(-380, MILL_Z), f = V2(0, -1) },
}
-- The casino (2026-12-18; Neighborhood/Casino): a plot far bigger than any other, so it has sites
-- of its own, out where there is room: on County Road 9, and outside the loop's north and south
-- sides. It picks first, on dice of its own (nothing else's draw moves), and where none of its
-- sites is clear the town has no casino.
--   Layout.CASINO = false: no casino plot, and the town as it was without it.
Layout.CASINO = true
local CASINO_SITES: { Site } = {
	{ id = "C1", county = 590 }, -- County Road 9, north side
	{ id = "C2", county = 820, south = true }, -- its south side, past the field
	{ id = "C3", rp = V2(210, LZ0), f = V2(0, 1) }, -- outside the loop's north side
	{ id = "C4", rp = V2(-210, LZ0), f = V2(0, 1) },
	{ id = "C5", rp = V2(210, LZ1), f = V2(0, -1) }, -- outside its south side
	{ id = "C6", rp = V2(-210, LZ1), f = V2(0, -1) },
}
local PRISON_SITES: { Site } = {
	-- County Road 9, south side, between the field and the town's edge (200 wide: set back a
	-- little further, the road bends toward it past x = 850)
	{ id = "XP", county = 818, south = true, gap = 24 },
}
-- More room (2026-12-19: a prison, a casino, a dealership, a truck stop, a motel and a hotel
-- joined the extras, and EXTRA_SITES ran out in a town in four). These are tried after
-- EXTRA_SITES, in this order with no dice drawn, so a plot that found a site before is where it
-- was: outside the loop's north and south sides (where the casino's sites are; it takes one)
-- and further along County Road 9.
local MORE_SITES: { Site } = {
	{ id = "Y1", rp = V2(210, LZ0), f = V2(0, 1) }, -- outside the loop's north side
	{ id = "Y2", rp = V2(-210, LZ0), f = V2(0, 1) },
	{ id = "Y3", rp = V2(210, LZ1), f = V2(0, -1) }, -- outside its south side
	{ id = "Y4", rp = V2(-210, LZ1), f = V2(0, -1) },
	{ id = "Y5", rp = V2(70, LZ0), f = V2(0, 1) },
	{ id = "Y6", rp = V2(-70, LZ0), f = V2(0, 1) },
	{ id = "Y7", rp = V2(70, LZ1), f = V2(0, -1) },
	{ id = "Y8", rp = V2(-70, LZ1), f = V2(0, -1) },
	{ id = "Y9", county = 590 }, -- County Road 9, north side
	{ id = "Y10", county = 700 },
	{ id = "Y11", county = 600, south = true }, -- its south side
}
local EXTRA_APART = { 230, 170, 110, 0 } -- studs between two of the shops' and the bank's middles

-- The extra plots, in the order they pick their sites. `size`: a key of SIZES; `shop`: takes one
-- of the shop variants the seed did not pick; `on`: its switch.
--   ONE MORE ROADSIDE BUILDING (a fast food place, about the gas station's 76 x 54) goes here as
--   one row, e.g. { name = "Burger", size = "GasStation", on = function() return true end }:
--   it gets `plan.plots.Burger` (kind "Burger", `storefront` so no lamp post stands on its
--   frontage, `site` X1..X16), Neighborhood/init's makePlots hands it to the builders as
--   `plots.Burger` like any other, and Landmarks' ORDER needs the matching row
--   { plot = "Burger", module = "BurgerPlace" }. `apart = false` lets it stand near the shops.
--   `sites`: its own sites (the casino's, shuffled on dice of its own; the prison's one).
local EXTRAS: {
	{
		name: string,
		size: string,
		small: string?,
		shop: boolean?,
		apart: boolean?,
		far: string?,
		sites: { Site }?,
		on: () -> boolean,
	}
} =
	{
		{
			name = "Prison",
			size = "Prison",
			apart = false,
			sites = PRISON_SITES,
			on = function()
				return Layout.PRISON
			end,
		},
		{
			name = "Casino",
			size = "Casino",
			apart = false,
			sites = CASINO_SITES, -- (its own, on its own dice: see CASINO_SITES)
			on = function()
				return Layout.CASINO
			end,
		},
		{
			name = "Bank",
			size = "Bank",
			small = "BankOld", -- (BANK_COMPOUND: the plot it falls back to, or has with the switch off)
			on = function()
				return Layout.BANK
			end,
		},
		{
			name = "Lab",
			size = "Lab",
			on = function()
				return Layout.LAB
			end,
		},
		{
			name = "Shop2",
			size = "Shop",
			shop = true,
			on = function()
				return Layout.ALL_SHOPS
			end,
		},
		{
			name = "Shop3",
			size = "Shop",
			shop = true,
			on = function()
				return Layout.ALL_SHOPS
			end,
		},
		{
			name = "Burger",
			size = "Burger",
			apart = false,
			on = function()
				return Layout.BURGER
			end,
		},
		{
			name = "Dealership",
			size = "Dealership",
			apart = false,
			on = function()
				return Layout.DEALERSHIP
			end,
		},
		{
			name = "TruckStop",
			size = "TruckStop",
			far = "GasStation", -- (and apart from the small station as from the shops)
			on = function()
				return Layout.TRUCKSTOP
			end,
		},
		{
			name = "Motel",
			size = "Motel",
			apart = false,
			on = function()
				return Layout.MOTEL
			end,
		},
		{
			name = "Hotel",
			size = "Hotel",
			apart = false,
			on = function()
				return Layout.HOTEL
			end,
		},
	}

local LANDMARKS = { "Abandoned", "Mansion", "Police", "Shop", "Apartments", "GasStation", "Park" }
local DEFAULT_SITES =
	{ Mansion = "M1", Police = "P1", Apartments = "W1", Shop = "S1", Abandoned = "A1", GasStation = "G1", Park = "K2" }
local SHOPS = { "TechShop", "JewelryStore", "Boutique" }

-- A site's plot: road point, facing, size, gap, court.
local function sitePlot(kind: string, s: Site): { [string]: any }
	local size = SIZES[kind]
	local rect = s.rect
	if rect then
		local c = V2((rect.x0 + rect.x1) / 2, (rect.z0 + rect.z1) / 2)
		return { rect = rect, c = c, size = V2(rect.x1 - rect.x0, rect.z1 - rect.z0), park = true }
	end
	if s.court then
		local ct = COURTS[s.court]
		local side = s.side :: Vector2
		return { rp = ct.c + side * ct.r, f = -side, size = size, gap = 6, court = ct }
	elseif s.county then
		local rp, dir = countyAt(s.county)
		local f = if s.south then V2(dir.Y, -dir.X) else V2(-dir.Y, dir.X)
		return { rp = rp, f = f, size = size, gap = s.gap or PLOT_GAP }
	end
	return { rp = s.rp, f = s.f, size = size, gap = PLOT_GAP }
end

local function plotBox(p: { [string]: any }): Box
	if p.park then
		return makeBox(p.c, V2(1, 0), V2(0, 1), p.size.X / 2, p.size.Y / 2)
	end
	local f: Vector2 = p.f
	local c = p.rp - f * (p.gap + p.size.Y / 2)
	return makeBox(c, V2(-f.Y, f.X), f, p.size.X / 2, p.size.Y / 2)
end
Layout.plotBox = plotBox

-- Clear of the fixed ground (the play box's edge, the lay-by, the field, base camp, the rails)?
local function fixedClear(a: Rect, m: number): boolean
	if a.x0 < PLAY.x0 + 10 or a.x1 > PLAY.x1 - 10 or a.z0 < PLAY.z0 + 10 or a.z1 > PLAY.z1 - 10 then
		return false
	end
	return not (overlap(a, LAYBY, m) or overlap(a, FIELD, m) or overlap(a, BASE, 30) or overlap(a, RAILS_RECT, m))
end

local function segsOf(roads: { Road }): { Seg }
	local segs = {}
	for _, r in roads do
		for i = 1, #r.points - 1 do
			table.insert(segs, { a = r.points[i], b = r.points[i + 1], road = r })
		end
	end
	return segs
end

local function courtsOf(roads: { Road }): { Court }
	local out = {}
	for _, r in roads do
		if r.court then
			table.insert(out, r.court)
		end
	end
	return out
end

-- The roads a set of sites needs, on top of the three that are always there.
local function roadsFor(chosen: { [string]: Site }): { Road }
	local need: { [string]: string } = {}
	for _, s in chosen do
		for id, v in s.needs or {} do
			if v == "long" or need[id] == nil then
				need[id] = v
			end
		end
	end
	local roads = { makeRoad("loop"), makeRoad("mill"), makeRoad("cr9") }
	for _, id in { "main", "pine", "elm", "rail", "hollow", "quarry" } do
		if need[id] then
			table.insert(roads, makeRoad(id, need[id]))
		end
	end
	return roads
end

local function sitesFit(chosen: { [string]: Site }): boolean
	local roads = roadsFor(chosen)
	local segs, courts = segsOf(roads), courtsOf(roads)
	local boxes = {}
	for kind, s in chosen do
		local b = plotBox(sitePlot(kind, s))
		if not fixedClear(b.aabb, 8) or not boxClear(b, segs, courts) then
			return false
		end
		for _, o in boxes do
			if overlap(b.aabb, o.aabb, 8) then
				return false
			end
		end
		table.insert(boxes, b)
	end
	return true
end

local function siteById(kind: string, id: string): Site
	for _, s in SITES[kind] do
		if s.id == id then
			return s
		end
	end
	return SITES[kind][1]
end

-- Each landmark takes one of its sites (in a random order of landmarks), so that all of them
-- fit together; a few tries, then the default town.
local function chooseSites(rng: any): { [string]: Site }
	for _ = 1, 40 do
		local chosen: { [string]: Site } = {}
		local ok = true
		for _, kind in shuffle(rng, LANDMARKS) do
			local picked = false
			for _, s in shuffle(rng, SITES[kind]) do
				chosen[kind] = s
				if sitesFit(chosen) then
					picked = true
					break
				end
				chosen[kind] = nil
			end
			if not picked then
				ok = false
				break
			end
		end
		if ok then
			return chosen
		end
	end
	local chosen = {}
	for kind, id in DEFAULT_SITES do
		chosen[kind] = siteById(kind, id)
	end
	return chosen
end

-- Lots ----------------------------------------------------------------------------------------------------
-- A slot faces its road at `rp` (or sits on a turning circle's rim: `court` + `side`). Tags say
-- what it's big enough for in the usual town (the fit test decides every time).

type Slot = {
	id: string,
	road: string,
	rp: Vector2?,
	f: Vector2?,
	court: string?,
	side: Vector2?,
	party: boolean?,
	rich: boolean?,
	hood: boolean?,
}

local SLOTS: { Slot } = {
	-- Maple Loop, outside
	{ id = "LN1", road = "loop", rp = V2(-170, LZ0), f = V2(0, 1), party = true, rich = true },
	{ id = "LN2", road = "loop", rp = V2(150, LZ0), f = V2(0, 1), rich = true },
	{ id = "LN3", road = "loop", rp = V2(-75, LZ0), f = V2(0, 1) },
	{ id = "LS1", road = "loop", rp = V2(-170, LZ1), f = V2(0, -1) },
	{ id = "LS2", road = "loop", rp = V2(150, LZ1), f = V2(0, -1) },
	{ id = "LS3", road = "loop", rp = V2(-25, LZ1), f = V2(0, -1), party = true },
	{ id = "LW1", road = "loop", rp = V2(LX0, -110), f = V2(1, 0), rich = true },
	{ id = "LW2", road = "loop", rp = V2(LX0, 100), f = V2(1, 0), party = true, rich = true },
	{ id = "LE1", road = "loop", rp = V2(LX1, -120), f = V2(-1, 0), rich = true },
	{ id = "LE2", road = "loop", rp = V2(LX1, 100), f = V2(-1, 0) },
	-- Maple Loop, inside
	{ id = "IN1", road = "loop", rp = V2(-150, LZ0), f = V2(0, -1) },
	{ id = "IN2", road = "loop", rp = V2(150, LZ0), f = V2(0, -1) },
	{ id = "IS1", road = "loop", rp = V2(-150, LZ1), f = V2(0, 1) },
	{ id = "IS2", road = "loop", rp = V2(150, LZ1), f = V2(0, 1) },
	-- Mill Road
	{ id = "MN1", road = "mill", rp = V2(-140, MILL_Z), f = V2(0, 1) },
	{ id = "MN2", road = "mill", rp = V2(140, MILL_Z), f = V2(0, 1) },
	{ id = "MS1", road = "mill", rp = V2(-20, MILL_Z), f = V2(0, -1) },
	{ id = "MS2", road = "mill", rp = V2(150, MILL_Z), f = V2(0, -1) },
	{ id = "MS3", road = "mill", rp = V2(-170, MILL_Z), f = V2(0, -1) },
	-- Pine Court: the stem, then the circle
	{ id = "PW", road = "pine", rp = V2(0, -300), f = V2(1, 0), rich = true },
	{ id = "PE", road = "pine", rp = V2(0, -312), f = V2(-1, 0), rich = true },
	{ id = "PCW", road = "pine", court = "pine", side = V2(-1, 0) },
	{ id = "PCE", road = "pine", court = "pine", side = V2(1, 0) },
	{ id = "PCN", road = "pine", court = "pine", side = V2(0, -1) },
	-- Elm Court
	{ id = "ECW", road = "elm", court = "elm", side = V2(-1, 0) },
	{ id = "ECE", road = "elm", court = "elm", side = V2(1, 0) },
	{ id = "ECS", road = "elm", court = "elm", side = V2(0, 1) },
	-- Main Street
	{ id = "SN1", road = "main", rp = V2(-355, MILL_Z), f = V2(0, 1) },
	{ id = "SN2", road = "main", rp = V2(-460, MILL_Z), f = V2(0, 1) },
	{ id = "SS1", road = "main", rp = V2(-355, MILL_Z), f = V2(0, -1) },
	{ id = "SS2", road = "main", rp = V2(-460, MILL_Z), f = V2(0, -1) },
	-- Rail Street: the poor end of town
	{ id = "RW1", road = "rail", rp = V2(WEST_X, 60), f = V2(1, 0), hood = true },
	{ id = "RE1", road = "rail", rp = V2(WEST_X, 110), f = V2(-1, 0), hood = true },
	{ id = "RW2", road = "rail", rp = V2(WEST_X, 160), f = V2(1, 0), hood = true },
	{ id = "RE2", road = "rail", rp = V2(WEST_X, 210), f = V2(-1, 0), hood = true },
}

-- Per kind: loot tier (docs/CAREER.md), side margin and back-yard depth of the lot (frame-local),
-- the setback (road centre → front wall).
local KINDS = {
	Home = { tier = 1, side = 8, back = 22, setback = SETBACK },
	Hood = { tier = 0.5, side = 10, back = 18, setback = SETBACK },
	Rich = { tier = 2, side = 16, back = 26, setback = 46 },
	Party = { tier = 1.2, side = 10, back = 44, setback = 40 },
}
Layout.KINDS = KINDS

local PORCH = { ranch = -1, cottage = -2, farmhouse = -1, colonial = 0, party = -6, bungalow = 1 }

-- The driveway's centre line x (frame-local) and how far up the lot it runs (z).
function Layout.driveway(lot: { [string]: any }, size: Vector2): (number, number)
	local side = if lot.mirror then -1 else 1
	if lot.garage then
		return side * (size.X / 2 + 17), -size.Y / 2 + 2
	end
	if lot.kind == "Hood" then
		return side * (size.X / 2 + 5.5), -size.Y / 2 + 4
	end
	return side * (size.X / 2 + 7), -size.Y / 2 + 4
end

-- The front walk's x (frame-local): the porch step's middle.
function Layout.porchX(lot: { [string]: any }): number
	return (if lot.mirror then -1 else 1) * (PORCH[lot.template] or -1)
end

-- A lot's frame and layout numbers. Frame-local: x along R (the house's right), z toward the
-- back (local +Z = away from the road); world = c + R * x - f * z.
function Layout.lotGeom(lot: { [string]: any }, sizes: { [string]: Vector2 }): { [string]: any }
	local size = sizes[lot.template]
	local k = KINDS[lot.kind] or KINDS.Home
	local f: Vector2 = lot.f
	local r = V2(-f.Y, f.X)
	local w, d = size.X, size.Y
	local setback = if lot.court then YARD + SHOULDER else k.setback
	local c = lot.rp - f * (setback + d / 2)
	local yard = if lot.court then YARD else k.setback - CLEAR
	local fx0, fx1 = -w / 2 - 1, w / 2 + 1
	if lot.garage then
		if lot.mirror then
			fx0 = -w / 2 - 29
		else
			fx1 = w / 2 + 29
		end
	end
	local lx0, lx1 = fx0 - k.side, fx1 + k.side
	local edge = -(d / 2 + yard)
	local back = d / 2 + k.back
	local m = if lot.kind == "Rich" then 0 else 4
	local cx, cz = (lx0 + lx1) / 2, (edge + back + 6) / 2
	local g = {
		c = c,
		r = r,
		f = f,
		w = w,
		d = d,
		size = size,
		lx0 = lx0,
		lx1 = lx1,
		edge = edge,
		back = back,
		yard = yard,
		setback = setback,
		box = makeBox(c + r * cx - f * cz, r, -f, (lx1 - lx0) / 2 + m, (back + 6 - edge) / 2),
	}
	return g
end

local function toWorld2(g: { [string]: any }, x: number, z: number): Vector2
	return g.c + g.r * x - g.f * z
end
Layout.toWorld2 = toWorld2

-- Plan -------------------------------------------------------------------------------------------------

local HOME_COLORS = {
	"white",
	"blue",
	"yellow",
	"green",
	"red",
	"grey",
	"tan",
	"brick",
	"cream",
	"dark blue",
	"pale green",
	"brown",
	"sage",
}
local HOOD_COLORS = { "faded blue", "faded green", "dirty white", "rust", "peeling grey", "stained yellow" }
local RICH_COLORS = { "white", "brick", "cream", "grey", "dark blue" }
local TYPE_OF = {
	ranch = "ranch",
	party = "ranch",
	cottage = "cottage",
	farmhouse = "farmhouse",
	colonial = "colonial",
	bungalow = "bungalow",
}

local function slotLot(s: Slot): { [string]: any }
	if s.court then
		local ct = COURTS[s.court]
		local side = s.side :: Vector2
		return { slot = s.id, rp = ct.c + side * ct.r, f = -side, court = ct }
	end
	return { slot = s.id, rp = s.rp, f = s.f }
end

-- The town for one seed. `sizes`: Houses.TEMPLATE_SIZE; `canBasement(template)`: whether that
-- template has a basement to build.
function Layout.plan(rng: any, sizes: { [string]: Vector2 }, canBasement: (string) -> boolean): Plan
	local plan: Plan = {}

	-- Landmarks and the roads they need, then the optional roads that fit round them.
	local chosen = chooseSites(rng)
	local roads = roadsFor(chosen)
	local present: { [string]: Road } = {}
	for _, r in roads do
		present[r.id] = r
	end
	local plotDefs: { [string]: { [string]: any } } = {}
	local plotBoxes: { Box } = {}
	for kind, s in chosen do
		local p = sitePlot(kind, s)
		p.site = s.id
		p.mouth = s.mouth
		plotDefs[kind] = p
		p.box = plotBox(p)
		table.insert(plotBoxes, p.box)
	end
	local odds = { main = 0.7, pine = 0.6, elm = 0.35, rail = 0.65 }
	for _, id in { "main", "pine", "elm", "rail" } do
		if not present[id] and (id ~= "rail" or present.main) and chance(rng, odds[id]) then
			local r = makeRoad(id)
			local segs, courts = segsOf({ r }), courtsOf({ r })
			local clear = true
			for _, b in plotBoxes do
				if not boxClear(b, segs, courts) then
					clear = false
					break
				end
			end
			if clear then
				table.insert(roads, r)
				present[id] = r
			end
		end
	end
	plan.roads = roads
	plan.present = present
	plan.segs = segsOf(roads)
	plan.courts = courtsOf(roads)

	-- The shop: the tech shop, the jewelry store or the boutique, on the same plot (L reads
	-- `plots.Shop.kind`). The park is ours: not a plot for L.
	local shopKind = SHOPS[rng:NextInteger(1, #SHOPS)]
	plan.shopKind = shopKind
	local plots: { [string]: { [string]: any } } = {}
	for kind, p in plotDefs do
		p.name = kind
		p.kind = if kind == "Shop" then shopKind else kind
		p.variant = if kind == "Shop" then shopKind else nil
		if kind == "Park" then
			plan.park = p
		else
			plots[kind] = p
		end
	end
	plan.plots = plots
	plan.sites = {}
	for kind, s in chosen do
		plan.sites[kind] = s.id
	end
	plan.shops = { { plot = "Shop", kind = shopKind } }

	-- The other two shops and the bank (ALL_SHOPS, BANK; EXTRAS): each on one of EXTRA_SITES, on
	-- a copy of the dice so that nothing drawn here moves what is drawn after it.
	local dice = rng
	if typeof(rng) == "Random" then
		dice = rng:Clone()
	end
	local trade: { Vector2 } = { plotDefs.Shop.box.c } -- (the shops' and the bank's middles)
	local others: { string } = {}
	for _, v in shuffle(dice, SHOPS) do
		if v ~= shopKind then
			table.insert(others, v)
		end
	end
	plan.extras = {}
	for _, e in EXTRAS do
		if not e.on() then
			continue
		end
		local picked: { [string]: any }? = nil
		local order = if e.sites
			then shuffle(if typeof(rng) == "Random" then rng:Clone() else dice, e.sites)
			else shuffle(dice, EXTRA_SITES)
		-- (A plot with a smaller one to fall back to, the bank's: the big one at every distance
		-- first, then the small one. One size otherwise.)
		if not e.sites then
			order = table.clone(order)
			table.move(MORE_SITES, 1, #MORE_SITES, #order + 1, order) -- (after EXTRA_SITES: see MORE_SITES)
		end
		local tries = { e.size }
		if e.small then
			tries = if Layout.BANK_COMPOUND then { e.size, e.small } else { e.small }
		end
		for _, size in tries do
			if picked then
				break
			end
			for _, apart in (if e.apart == false then { 0 } else EXTRA_APART) do
				for _, s in order do
					local ok = true
					for id in s.needs or {} do
						ok = ok and present[id] ~= nil
					end
					if not ok then
						continue
					end
					local p = sitePlot(size, s)
					local b = plotBox(p)
					ok = fixedClear(b.aabb, 8) and boxClear(b, plan.segs, plan.courts)
					for _, o in plotBoxes do
						ok = ok and not overlap(b.aabb, o.aabb, 8)
					end
					for _, c in trade do
						ok = ok and (c - b.c).Magnitude >= apart
					end
					local farOf = e.far and plotDefs[e.far] -- (EXTRAS' `far`: a plot to keep as far from)
					if farOf and farOf.box then
						ok = ok and (farOf.box.c - b.c).Magnitude >= apart
					end
					if ok then
						p.site = s.id
						p.box = b
						picked = p
						break
					end
				end
				if picked then
					break
				end
			end
		end
		if picked then
			local kind = if e.shop then table.remove(others, 1) else e.name
			picked.name = e.name
			picked.kind = kind
			picked.variant = if e.shop then kind else nil
			picked.storefront = true -- (cars drive onto its lot: no lamp post on its frontage)
			plots[e.name] = picked
			table.insert(plotBoxes, picked.box)
			plan.sites[e.name] = picked.site
			table.insert(plan.extras, e.name)
			if e.apart ~= false then
				table.insert(trade, picked.box.c)
			end
			if e.shop then
				table.insert(plan.shops, { plot = e.name, kind = kind })
			end
		end
	end

	-- Lots: the big kinds first, each on a random slot it fits.
	local placed: { { [string]: any } } = {}
	local function fits(lot: { [string]: any }, g: { [string]: any }): boolean
		local a = g.box.aabb
		if not fixedClear(a, 6) then
			return false
		end
		for _, b in plotBoxes do
			if overlap(a, b.aabb, 6) then
				return false
			end
		end
		for _, o in placed do
			if o ~= lot and overlap(a, o.geom.box.aabb, 2) then
				return false
			end
		end
		return boxClear(g.box, plan.segs, plan.courts)
	end
	local free: { Slot } = {}
	for _, s in SLOTS do
		if present[s.road] then
			table.insert(free, s)
		end
	end
	local function take(s: Slot)
		local i = table.find(free, s)
		if i then
			table.remove(free, i)
		end
	end
	-- One slot, one kind: the given templates in order (and both garage sides), first fit wins.
	local function try(s: Slot, kind: string, templates: { string }, garage: boolean?): { [string]: any }?
		local mirror = chance(rng, 0.5)
		for _, template in templates do
			for _, m in { mirror, not mirror } do
				local lot = slotLot(s)
				lot.kind, lot.template, lot.mirror = kind, template, m
				lot.garage = garage == true and template == "ranch"
				local g = Layout.lotGeom(lot, sizes)
				if fits(lot, g) then
					lot.geom = g
					table.insert(placed, lot)
					take(s)
					return lot
				end
			end
		end
		return nil
	end
	local function tagged(tag: string): { Slot }
		local out = {}
		for _, s in free do
			if (s :: any)[tag] then
				table.insert(out, s)
			end
		end
		return shuffle(rng, out)
	end

	if chance(rng, 0.8) then
		for _, s in tagged("party") do
			if try(s, "Party", { "party" }) then
				break
			end
		end
	end
	-- (Rich on the slots big enough for a walled colonial; at least one anywhere it fits.)
	local nRich = rng:NextInteger(1, 3)
	local rich = 0
	for _, s in tagged("rich") do
		if rich >= nRich then
			break
		end
		if try(s, "Rich", { "colonial" }) then
			rich += 1
		end
	end
	if rich == 0 then
		for _, s in shuffle(rng, free) do
			if try(s, "Rich", { "colonial" }) then
				break
			end
		end
	end
	local nHood = rng:NextInteger(2, 5)
	local hood = 0
	for _, pass in { tagged("hood"), shuffle(rng, free) } do
		for _, s in pass do
			if hood >= nHood then
				break
			end
			if table.find(free, s) and try(s, "Hood", { "bungalow" }) then
				hood += 1
			end
		end
	end
	local nVacant = rng:NextInteger(1, 2)
	local vacant = 0
	local homesFrom = shuffle(rng, free)
	for _, s in homesFrom do
		if vacant >= nVacant then
			break
		end
		local lot = try(s, "Home", { "cottage" })
		if lot then
			lot.vacant = true
			vacant += 1
		end
	end
	local nHouses = rng:NextInteger(16, 20)
	local houses = #placed - vacant
	for _, s in shuffle(rng, free) do
		if houses >= nHouses then
			break
		end
		local roll = rng:NextNumber()
		local order = if roll < 0.4
			then { "farmhouse", "ranch", "cottage" }
			elseif roll < 0.75 then { "ranch", "farmhouse", "cottage" }
			else { "cottage", "ranch", "farmhouse" }
		if try(s, "Home", order, chance(rng, 0.45)) then
			houses += 1
		end
	end

	-- Basements (3–6), in the houses whose template has one; plain homes rebuilt as farmhouses
	-- when there aren't enough.
	local nBase = rng:NextInteger(3, 6)
	local cands = {}
	for _, lot in placed do
		if not lot.vacant and canBasement(lot.template) then
			table.insert(cands, lot)
		end
	end
	if #cands < nBase then
		for _, lot in shuffle(rng, placed) do
			if #cands >= nBase then
				break
			end
			if lot.kind == "Home" and not lot.vacant and not canBasement(lot.template) and canBasement("farmhouse") then
				local was, wasGarage, wasGeom = lot.template, lot.garage, lot.geom
				lot.template, lot.garage = "farmhouse", false
				local g = Layout.lotGeom(lot, sizes)
				if fits(lot, g) then
					lot.geom = g
					table.insert(cands, lot)
				else
					lot.template, lot.garage, lot.geom = was, wasGarage, wasGeom
				end
			end
		end
	end
	for i, lot in shuffle(rng, cands) do
		if i > nBase then
			break
		end
		lot.basement = true
	end

	-- Ids in slot order (stable for a seed), then each house's looks and locks.
	local order: { [string]: number } = {}
	for i, s in SLOTS do
		order[s.id] = i
	end
	table.sort(placed, function(a, b)
		return order[a.slot] < order[b.slot]
	end)
	local used: { [string]: boolean } = {}
	local function color(pool: { string }, template: string): string
		for _, c in shuffle(rng, pool) do
			local key = c .. "/" .. TYPE_OF[template]
			if not used[key] then
				used[key] = true
				return c
			end
		end
		return pool[rng:NextInteger(1, #pool)]
	end
	local lots, vacants = {}, {}
	for _, lot in placed do
		lot.seed = rng:NextInteger(1, 1000000)
		if lot.vacant then
			lot.id = "V" .. (#vacants + 1)
			table.insert(vacants, lot)
			continue
		end
		lot.id = "H" .. (#lots + 1)
		local kind = lot.kind
		local t = lot.template
		lot.color = color(if kind == "Hood" then HOOD_COLORS elseif kind == "Rich" then RICH_COLORS else HOME_COLORS, t)
		lot.chimney = (t == "farmhouse" or t == "colonial") and chance(rng, 0.7) or (t == "ranch" and chance(rng, 0.25))
		lot.porchLight = true
		if kind == "Rich" then
			lot.frontLocked = true
			lot.backLocked = chance(rng, 0.5)
			lot.studyLocked = chance(rng, 0.7)
			lot.safeIn = if lot.basement and chance(rng, 0.5) then "basement" else "study"
			lot.cameras = rng:NextInteger(1, 2)
			lot.guards = rng:NextInteger(1, 2)
			lot.lit = 0.85
		elseif kind == "Party" then
			lot.lit = 1
			lot.guestCars = true
			lot.backLocked = false
		elseif kind == "Hood" then
			lot.frontLocked = chance(rng, 0.35)
			lot.backLocked = chance(rng, 0.35)
			lot.car = chance(rng, 0.5)
			lot.lit = rng:NextNumber(0.5, 0.7)
		else
			lot.frontLocked = chance(rng, 0.45)
			lot.backLocked = chance(rng, 0.35)
			lot.car = not lot.garage and chance(rng, 0.4)
			lot.fence = chance(rng, 0.7)
			lot.lit = rng:NextNumber(0.75, 0.95)
			if t == "ranch" and chance(rng, 0.3) then
				lot.bed2 = "office"
			end
		end
		table.insert(lots, lot)
	end
	plan.lots = lots
	plan.vacants = vacants

	-- Junctions: where a road starts or ends on another; and where a road meets its circle.
	local junctions: { { p: Vector2, through: Road?, side: { Road } } } = {}
	local joins: { Vector2 } = {}
	for _, r in roads do
		for _, e in { r.points[1], r.points[#r.points] } do
			for _, o in roads do
				if o ~= r then
					local near = false
					for i = 1, #o.points - 1 do
						if segDist(e, o.points[i], o.points[i + 1]) < 1 then
							near = true
							break
						end
					end
					if near then
						local j = nil
						for _, jj in junctions do
							if (jj.p - e).Magnitude < 1 then
								j = jj
								break
							end
						end
						if not j then
							j = { p = e, side = {} }
							table.insert(junctions, j)
						end
						local isEnd = (o.points[1] - e).Magnitude < 1 or (o.points[#o.points] - e).Magnitude < 1
						if not isEnd or o.id == "loop" then
							j.through = o
						end
						if not table.find(j.side, r) then
							table.insert(j.side, r)
						end
					end
				end
			end
		end
		if r.court then
			table.insert(joins, r.points[#r.points])
		end
	end
	plan.junctions = junctions
	local stops = {}
	for _, j in junctions do
		table.insert(stops, j.p)
	end
	for _, p in joins do
		table.insert(stops, p)
	end
	plan.stops = stops -- (no road lamps within ROAD_HALF + 14 of these)

	Layout.lights(plan)

	-- Open ground (no woods): the loop, the field side, every lot and plot but the abandoned
	-- house's, the courts. The client's street grade: that and each lit road's corridor.
	local core: { Rect } = {
		{ x0 = LX0 - 24, x1 = LX1 + 24, z0 = LZ0 - 24, z1 = LZ1 + 24 },
		{ x0 = 400, x1 = 720, z0 = -110, z1 = 345 },
	}
	local function grow(a: Rect, m: number): Rect
		return { x0 = a.x0 - m, x1 = a.x1 + m, z0 = a.z0 - m, z1 = a.z1 + m }
	end
	for _, lot in placed do
		table.insert(core, grow(lot.geom.box.aabb, 6))
	end
	for name, p in plots do
		if name ~= "Abandoned" then
			table.insert(core, grow(p.box.aabb, 12))
		end
	end
	table.insert(core, grow(plan.park.box.aabb, 12))
	for _, ct in plan.courts do
		if not ct.gravel then
			table.insert(
				core,
				{ x0 = ct.c.X - ct.r - 14, x1 = ct.c.X + ct.r + 14, z0 = ct.c.Y - ct.r - 14, z1 = ct.c.Y + ct.r + 14 }
			)
		end
	end
	plan.core = core
	local street = table.clone(core)
	for _, r in roads do
		local acc = 0
		for i = 1, #r.points - 1 do
			local a, b = r.points[i], r.points[i + 1]
			local len = (b - a).Magnitude
			local lit = if r.darkAfter then math.clamp((r.darkAfter + 30 - acc) / len, 0, 1) else 1
			if lit > 0 then
				local e = a:Lerp(b, lit)
				table.insert(street, {
					x0 = math.min(a.X, e.X) - 30,
					x1 = math.max(a.X, e.X) + 30,
					z0 = math.min(a.Y, e.Y) - 30,
					z1 = math.max(a.Y, e.Y) + 30,
				})
			end
			acc += len
		end
	end
	plan.street = street

	-- Wild ground for the creatures: each candidate shrunk to keep off the lots and the plots
	-- (the abandoned house's woods excepted), dropped when little is left.
	local wilds = {}
	for _, wd in
		{
			{ V2(-600, -420), 130 },
			{ V2(-660, 420), 110 },
			{ V2(-650, 150), 90 },
			{ V2(-260, -580), 170 },
			{ V2(300, -580), 170 },
			{ V2(800, -320), 170 },
			{ V2(820, 300), 140 },
			{ V2(560, 190), 130 }, -- (the field)
			{ V2(-260, 430), 160 },
			{ V2(220, 440), 150 },
			{ V2(0, -150), 50 }, -- (the grove inside the loop)
		}
	do
		local c, r = wd[1], wd[2]
		for _, lot in placed do
			r = math.min(r, pointRect(c, lot.geom.box.aabb) - 8)
		end
		for name, p in plots do
			if name ~= "Abandoned" then
				r = math.min(r, pointRect(c, p.box.aabb) - 8)
			end
		end
		r = math.min(r, pointRect(c, plan.park.box.aabb) - 8)
		if r >= math.min(50, wd[2]) * 0.6 then
			table.insert(wilds, { c = c, r = r })
		end
	end
	plan.wilds = wilds
	return plan
end

-- Street lights -------------------------------------------------------------------------------------
-- Fills plan.lamps, plan.signs, plan.parked and each lot's `mouths`. Lamps every LIGHT_GAP (a
-- road's `gap`), alternating sides (or the other side when one's blocked); none in junctions,
-- driveways, the lay-by, a parked car or in front of a landmark's frontage (a storefront you can
-- drive into, a lot mouth): those get a lamp just past each front corner. Then two corners of
-- every junction, the turning circles, and the dead-end lane's one unsteady lamp.

function Layout.lights(plan: Plan)
	local lamps: { Lamp } = {}
	local poles: { Vector2 } = {}
	local mouths: { Vector2 } = {}
	local parked: { Vector2 } = {}
	local signs = {}
	local function nearStop(p: Vector2, d: number): boolean
		for _, j in plan.stops do
			if (p - j).Magnitude < d then
				return true
			end
		end
		return false
	end
	local function inCourt(p: Vector2, pad: number): boolean
		for _, ct in plan.courts do
			if (p - ct.c).Magnitude < ct.r + pad then
				return true
			end
		end
		return false
	end
	local function poleNear(p: Vector2, d: number): boolean
		for _, q in poles do
			if (p - q).Magnitude < d then
				return true
			end
		end
		return false
	end
	local function add(p: Vector2, toRoad: Vector2, corner: boolean?, mood: string?)
		table.insert(lamps, { p = p, toRoad = toRoad, corner = corner, mood = mood })
		table.insert(poles, p)
	end
	local rects: { Rect } = {}
	for _, lot in plan.lots do
		table.insert(rects, lot.geom.box.aabb)
	end
	for _, lot in plan.vacants do
		table.insert(rects, lot.geom.box.aabb)
	end
	for _, p in plan.plots do
		table.insert(rects, p.box.aabb)
	end
	table.insert(rects, plan.park.box.aabb)
	local function inLot(p: Vector2, m: number): boolean
		for _, r in rects do
			if inRect(r, p.X, p.Y, m) then
				return true
			end
		end
		return false
	end

	-- Each house's driveway and walk mouths; the party's guests' cars along the street.
	for _, lot in plan.lots do
		local g = lot.geom
		local dx = Layout.driveway(lot, g.size)
		lot.mouths = { toWorld2(g, dx, g.edge), toWorld2(g, Layout.porchX(lot), g.edge) }
		for _, m in lot.mouths do
			table.insert(mouths, m)
		end
	end
	-- Landmark frontages. No post goes up where a car drives onto the plot: anywhere along a
	-- storefront or the gas station's forecourt, the police lot's mouth, the estate's gate.
	local fronts: { { a: Vector2, b: Vector2, toRoad: Vector2, all: boolean, gates: { Vector2 } } } = {}
	for name, p in plan.plots do
		if not p.court then
			local b: Box = p.box
			local mid = b.c + p.f * b.hd
			local gates = {}
			if p.mouth then
				table.insert(gates, mid + b.r * p.mouth)
			end
			if name == "Mansion" then
				table.insert(gates, mid)
			end
			table.insert(fronts, {
				a = mid - b.r * b.hw,
				b = mid + b.r * b.hw,
				toRoad = p.f,
				all = name == "Shop" or name == "GasStation" or p.storefront == true,
				gates = gates,
			})
		end
	end
	plan.fronts = fronts
	for _, lot in plan.lots do
		lot.guestSpots = {}
		if lot.guestCars then
			local f: Vector2 = lot.f
			local t = V2(-f.Y, f.X)
			for _, off in { -44, 56 } do
				local p = lot.rp + t * off - f * (ROAD_HALF + 2.5)
				local ok = not nearStop(p, 30) and not inCourt(p, 4) and Layout.roadDist(plan, p.X, p.Y) > ROAD_HALF
				for _, m in mouths do
					if (p - m).Magnitude < 10 then
						ok = false
					end
				end
				for _, fr in fronts do
					if segDist(p, fr.a, fr.b) < 12 then
						ok = false
					end
				end
				if ok then
					table.insert(lot.guestSpots, { p = p, along = t })
					table.insert(parked, p)
				end
			end
		end
	end

	-- Street signs first (the corner lamps take the corners they leave): one per side road at
	-- each junction, on a free corner on its side.
	for _, j in plan.junctions do
		-- (Where every road ends, the first of them is the one you came in on.)
		local through = j.through or j.side[1]
		for _, r in j.side do
			if r ~= through and through then
				local away = if (r.points[1] - j.p).Magnitude < 1
					then r.points[2] - j.p
					else r.points[#r.points - 1] - j.p
				away = away.Unit
				local placedSign = false
				for _, q in { V2(1, 1), V2(-1, 1), V2(1, -1), V2(-1, -1) } do
					local p = j.p + q * (ROAD_HALF + 4)
					local clear = q:Dot(away) > 0
						and Layout.roadDist(plan, p.X, p.Y) > ROAD_HALF + 1
						and not inLot(p, 1)
					for _, s in signs do
						if (s.p - p).Magnitude < 6 then
							clear = false
						end
					end
					if clear and not placedSign then
						local face = if math.abs(away.X) > math.abs(away.Y) then math.pi / 2 else 0
						table.insert(signs, { p = p, names = { r.short, through.short }, yaw = face })
						placedSign = true
					end
				end
			end
		end
	end
	plan.signs = signs

	local function blocked(pole: Vector2, road: Vector2): boolean
		if nearStop(road, ROAD_HALF + 14) or not inRect(PLAY, pole.X, pole.Y, -8) then
			return true
		end
		if inRect(LAYBY, pole.X, pole.Y, 6) or inCourt(pole, 2) or inLot(pole, -0.5) then
			return true
		end
		for _, m in mouths do
			if (pole - m).Magnitude < 8 then
				return true
			end
		end
		for _, fr in fronts do
			if segDist(pole, fr.a, fr.b) < 7 then
				if fr.all then
					return true
				end
				for _, g in fr.gates do
					if (pole - g).Magnitude < 14 then
						return true
					end
				end
			end
		end
		for _, car in parked do
			if (pole - car).Magnitude < 11 then
				return true
			end
		end
		for _, s in signs do
			if (pole - s.p).Magnitude < 5 then
				return true
			end
		end
		return poleNear(pole, 18)
	end
	for _, r in plan.roads do
		local gap = r.gap or LIGHT_GAP
		local pts = r.points
		local s = r.start or gap / 2
		local side = 1
		local acc = 0
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local len = (b - a).Magnitude
			local dir = (b - a) / len
			local n = V2(-dir.Y, dir.X)
			while s <= acc + len do
				if r.darkAfter and s > r.darkAfter then
					break
				end
				-- (This side, else the other, else a little up or down the road: driveways
				-- needn't leave a hole in the row.)
				local placed = false
				for _, off in { 0, 6, -6, 12, -12 } do
					local along = math.clamp(s - acc + off, 0, len)
					local p = a + dir * along
					for _, sd in { side, -side } do
						local pole = p + n * sd * POLE_OUT
						if not placed and not blocked(pole, p) then
							add(pole, -n * sd)
							side = -sd
							placed = true
						end
					end
					if placed then
						break
					end
				end
				if not placed then
					side = -side
				end
				s += gap
			end
			acc += len
		end
	end
	-- Each landmark frontage: a lamp just past each front corner, on the plot's side of the road.
	for _, fr in fronts do
		for _, e in { { fr.a, fr.a - fr.b }, { fr.b, fr.b - fr.a } } do
			local p = e[1] + e[2].Unit * 5 + fr.toRoad * (PLOT_GAP - POLE_OUT)
			if not inCourt(p, 2) and not poleNear(p, 14) and Layout.roadDist(plan, p.X, p.Y) > ROAD_HALF + 1 then
				add(p, fr.toRoad)
			end
		end
	end
	-- Two corners of every junction, wider lamps: opposite corners when a pair is free (they
	-- light every arm), else whichever are.
	local function cornerClear(p: Vector2): boolean
		if Layout.roadDist(plan, p.X, p.Y) <= ROAD_HALF + 1 or poleNear(p, 14) or inLot(p, 1) then
			return false
		end
		for _, m in mouths do
			if (p - m).Magnitude < 8 then
				return false
			end
		end
		for _, s in signs do
			if (p - s.p).Magnitude < 6 then
				return false
			end
		end
		return true
	end
	for _, j in plan.junctions do
		local d = ROAD_HALF + 3.5
		local done = false
		for _, pair in { { V2(1, 1), V2(-1, -1) }, { V2(1, -1), V2(-1, 1) } } do
			local p1, p2 = j.p + pair[1] * d, j.p + pair[2] * d
			if not done and cornerClear(p1) and cornerClear(p2) then
				add(p1, -pair[1].Unit, true)
				add(p2, -pair[2].Unit, true)
				done = true
			end
		end
		if not done then
			local n = 0
			for _, q in { V2(1, 1), V2(-1, -1), V2(1, -1), V2(-1, 1) } do
				local p = j.p + q * d
				if n < 2 and cornerClear(p) then
					add(p, -q.Unit, true)
					n += 1
				end
			end
		end
	end
	-- The turning circles: lamps round the far rim (flanking whatever stands beyond it), none at
	-- the gravel ones; and the dead-end lane's last lamp, which is wrong.
	for _, r in plan.roads do
		local ct = r.court
		if ct and (ct.lamps or 0) > 0 then
			local far = (ct.c - r.points[#r.points]).Unit
			local base = math.atan2(far.Y, far.X)
			local want = ct.lamps :: number
			local offsets = if want >= 2 then { 0.25, -0.25, 0.4, -0.4, 0.1, -0.1 } else { 0.33, -0.33, 0.5, -0.5 }
			local n = 0
			for _, o in offsets do
				if n >= want then
					break
				end
				local a = base + o * math.pi
				local dir = V2(math.cos(a), math.sin(a))
				local p = ct.c + dir * (ct.r + 2.5)
				local clear = not poleNear(p, 14)
				for _, m in mouths do
					if (p - m).Magnitude < 8 then
						clear = false
					end
				end
				if clear then
					add(p, -dir)
					n += 1
				end
			end
		end
		if r.deadEnd then
			local e, prev = r.points[#r.points], r.points[#r.points - 1]
			local dir = (e - prev).Unit
			local n = V2(-dir.Y, dir.X)
			add(e - dir * 14 - n * POLE_OUT, n, false, "unsteady")
			plan.deadEnd = r
		end
	end
	-- The lay-by: one on its west edge.
	add(V2(LAYBY.x0 + 2, (LAYBY.z0 + LAYBY.z1) / 2), V2(1, 0))
	plan.lamps = lamps
	plan.mouths = mouths
	plan.parked = parked
end

-- Edge lines ------------------------------------------------------------------------------------------
-- The white line along both edges of every carriageway, as straight strips (Neighborhood/init
-- lays them when its EDGE_LINES_EVERYWHERE is on): the outline of all the roads taken together,
-- EDGE_IN inside the asphalt's edge (where County Road 9's lines always ran).
--   • Where roads meet, each line stops at the corner and the next one turns it: none crosses a
--     mouth, and the far side of a T runs straight on.
--   • A bend: the two strips meet at the mitre. A corner too sharp for one (past MITRE_MAX: Main
--     Street into Rail Street or Hollow Lane) is rounded like its asphalt, in short chords, and
--     so is the end of a road that just stops (Main Street's, when neither leaves it).
--   • A turning circle: a ring round an asphalt one, open where its stem comes in, and the
--     stem's lines turn into it; at a gravel one they stop at its rim. County Road 9's run on
--     out of the box.
--   • Driveways, the landmarks' aprons and the lay-by lie off the carriageway: the line runs
--     past them unbroken.
-- A strip runs on through every node its line crosses straight (a long strip, not many short).

export type EdgeStrip = { a: Vector2, b: Vector2 }
-- A road leaving a node along `d`. `gap[1]`: the angle round to the next arm on its (-d.Y, d.X)
-- side (`next`); `gap[-1]`: to the one on its other side. A full turn: there is no other arm.
type EdgeArm = { d: Vector2, ang: number, gap: { [number]: number }, next: EdgeArm? }
type EdgeNode = { p: Vector2, arms: { EdgeArm }, court: Court?, reach: { [number]: number }? }
type EdgeSeg = { a: EdgeNode, b: EdgeNode, d: Vector2, out: EdgeArm, back: EdgeArm }

local EDGE_IN = 0.8 -- the asphalt's edge → the line's middle
local EDGE_W = 0.4
local MITRE_MAX = math.rad(30) -- (an outside mitre this sharp still lies on the asphalt)
local ARC_SAG = 0.5 -- the furthest a chord lies inside its curve
Layout.EDGE_W = EDGE_W

function Layout.edgeLines(plan: Plan): { EdgeStrip }
	local out: { EdgeStrip } = {}
	local off, half = ROAD_HALF - EDGE_IN, EDGE_W / 2
	local turn = 2 * math.pi
	local function perp(d: Vector2): Vector2
		return V2(-d.Y, d.X)
	end
	local function outside(p: Vector2): boolean
		return math.max(math.abs(p.X), math.abs(p.Y)) > REGION - 1
	end
	-- How far past a corner each of its two strips runs, so that they close up on the outside
	-- (they turn by the angle between `u` and `v`: a right angle at most).
	local function lap(u: Vector2, v: Vector2): number
		local c = math.clamp(u:Dot(v), 0, 1)
		return half * math.sqrt((1 - c) / (1 + c))
	end
	-- A curve about `c` as chords, from the strip that arrives along `before` round to the one
	-- that leaves along `after`. Returns its first and last chords' directions.
	local function curve(
		c: Vector2,
		r: number,
		from: number,
		sweep: number,
		before: Vector2,
		after: Vector2
	): (Vector2, Vector2)
		local n = math.max(1, math.ceil(math.abs(sweep) / (2 * math.acos(1 - ARC_SAG / r))))
		local pts: { Vector2 } = {}
		for k = 0, n do
			local t = from + sweep * k / n
			pts[k + 1] = c + V2(math.cos(t), math.sin(t)) * r
		end
		local dirs: { Vector2 } = {}
		for k = 1, n do
			dirs[k] = (pts[k + 1] - pts[k]).Unit
		end
		for k = 1, n do
			local d = dirs[k]
			table.insert(out, {
				a = pts[k] - d * lap(dirs[k - 1] or before, d),
				b = pts[k + 1] + d * lap(d, dirs[k + 1] or after),
			})
		end
		return dirs[1], dirs[n]
	end

	-- Every road as a chain of nodes: its own points, and wherever another road ends along it
	-- (Quarry Road, on the county road). Roads that share a point share its node.
	local nodes: { EdgeNode } = {}
	local function nodeAt(p: Vector2): EdgeNode
		for _, n in nodes do
			if (n.p - p).Magnitude < 1 then
				return n
			end
		end
		local n: EdgeNode = { p = p, arms = {} }
		table.insert(nodes, n)
		return n
	end
	local function armOf(n: EdgeNode, d: Vector2): EdgeArm
		local arm: EdgeArm = { d = d, ang = math.atan2(d.Y, d.X), gap = { [1] = turn, [-1] = turn } }
		table.insert(n.arms, arm)
		return arm
	end
	local roads: { { EdgeSeg } } = {}
	for _, r: Road in plan.roads do
		local pts = table.clone(r.points)
		for _, o: Road in plan.roads do
			for _, e in { o.points[1], o.points[#o.points] } do
				for i = 1, #pts - 1 do
					local a, b = pts[i], pts[i + 1]
					if o ~= r and segDist(e, a, b) < 1 and (e - a).Magnitude >= 1 and (e - b).Magnitude >= 1 then
						local ab = b - a
						table.insert(pts, i + 1, a + ab * ((e - a):Dot(ab) / ab:Dot(ab)))
						break
					end
				end
			end
		end
		local chain: { EdgeNode } = {}
		for i, p in pts do
			chain[i] = nodeAt(p)
		end
		if r.court then
			chain[#chain].court = r.court
		end
		local segs: { EdgeSeg } = {}
		for i = 1, #chain - 1 do
			local a, b = chain[i], chain[i + 1]
			if a ~= b then
				local d = (b.p - a.p).Unit
				table.insert(segs, { a = a, b = b, d = d, out = armOf(a, d), back = armOf(b, -d) })
			end
		end
		table.insert(roads, segs)
	end
	for _, n in nodes do
		table.sort(n.arms, function(x: EdgeArm, y: EdgeArm): boolean
			return x.ang < y.ang
		end)
		for i, arm in n.arms do
			local nxt = n.arms[i % #n.arms + 1]
			local gap = (nxt.ang - arm.ang) % turn
			if gap < 1e-6 then
				gap = turn -- (its only arm: a road's end)
			end
			arm.gap[1], nxt.gap[-1], arm.next = gap, gap, nxt
		end
	end

	-- The turning circles: the stem's two lines run on to meet the circle (an asphalt one's
	-- ring, EDGE_IN inside its rim; a gravel one's rim, where the paint stops).
	for _, n in nodes do
		local ct = n.court
		if ct and #n.arms == 1 then
			local into = -n.arms[1].d
			local r = if ct.gravel then ct.r else ct.r - EDGE_IN
			local reach: { [number]: number } = {}
			local hit: { [number]: Vector2 } = {}
			local met = true
			for _, side in { 1, -1 } do
				local o = n.p + perp(into) * (side * off)
				local v = o - ct.c
				local b = v:Dot(into)
				local disc = b * b - v:Dot(v) + r * r
				met = met and disc > 0
				reach[side] = if disc > 0 then math.max(0, -b - math.sqrt(disc)) else 0
				hit[side] = o + into * reach[side]
			end
			n.reach = reach
			if met and not ct.gravel then
				-- (Round the far side, from the stem's one line to its other.)
				local a1, a2 = hit[1] - ct.c, hit[-1] - ct.c
				local from = math.atan2(a1.Y, a1.X)
				local mouth = (math.atan2(a2.Y, a2.X) - from) % turn
				local first, last = curve(ct.c, r, from, mouth - turn, into, -into)
				reach[1] += lap(into, first)
				reach[-1] += lap(into, -last)
			end
		end
	end

	-- How far short of its node a strip stops (below 0: how far past it), on the `side` of
	-- `arm` given (as `gap`'s).
	local function cut(n: EdgeNode, arm: EdgeArm, side: number): number
		local reach = n.reach
		if reach then
			return -reach[-side]
		end
		local gap = arm.gap[side]
		if gap - math.pi > MITRE_MAX or outside(n.p) then
			return 0 -- (a round corner, below; or the road runs on out of the box)
		end
		return (off - (if gap < math.pi then half else -half)) / math.tan(gap / 2)
	end
	for _, segs in roads do
		for _, side in { 1, -1 } do
			local from: Vector2? = nil
			for i, s in segs do
				local n = perp(s.d) * (side * off)
				local start = from or s.a.p + n + s.d * cut(s.a, s.out, side)
				local nxt = segs[i + 1]
				local straight = math.abs(s.back.gap[-side] - math.pi) < 1e-4
				if nxt and nxt.a == s.b and straight and nxt.d:Dot(s.d) > 1 - 1e-6 then
					from = start -- (straight on: the same strip)
				else
					local stop = s.b.p + n - s.d * cut(s.b, s.back, -side)
					if (stop - start):Dot(s.d) > 0.05 then
						table.insert(out, { a = start, b = stop })
					end
					from = nil
				end
			end
		end
	end

	-- The round corners: a bend too sharp to mitre, and the end of a road that just stops.
	for _, n in nodes do
		if not n.reach and not outside(n.p) then
			for _, arm in n.arms do
				local sweep = arm.gap[1] - math.pi
				if sweep > MITRE_MAX then
					curve(n.p, off, arm.ang + math.pi / 2, sweep, -arm.d, (arm.next :: EdgeArm).d)
				end
			end
		end
	end
	return out
end

return Layout
