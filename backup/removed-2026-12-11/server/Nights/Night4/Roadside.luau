-- ModuleScript → Server.Nights.Night4.Roadside
-- Part 1 of Camp Sundown: everything along the lake road between Dad's wagon and the camp's
-- back gate. Builds into `out` (the OUT CONTRACT in Kit.luau); Objectives does the logic.
--
--   gas station    burnt "Pine Hollow Gas & Bait": collapsed canopy, two pumps, the shop
--                  (counter, shelves, cooler, restroom, storeroom, back office), dead GAS sign,
--                  a phone booth, a wreck, the dog run the guard dogs got loose from
--   motel + diner  the Starlite Motel (office + 6 rooms) and the Lakeview Diner, a scummy pool,
--                  the dead neon sign, the missing counselors' car still in the lot
--   fire tower     a ~64-stud timber lookout, switchback stairs, the glass cab with the map table
--   RV campground  Mirror Lake's north shore: four motorhomes, picnic tables, fire rings, the
--                  host booth, a tent, an outhouse, the boat ramp into the lake; a lit lantern
--   bridges        the washed-out Route 9 bridge (and the camp's old welcome arch beyond it), the
--                  driveable one-lane timber trestle on the logging road
--   gates          the chained staff gate in the West ridge gap, the county road gate
--   road blocks    a fallen pine on the tower road, a rockslide on the cutoff (Objectives keeps one)
--   dressing       abandoned cars, mileposts, signs, guardrails, a hunter's blind, a notice board
--
-- Never writes terrain: everything is seated on it with Kit.ground (World built it first).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Kit = require(script.Parent.Kit)
local MapHides = require(script.Parent.Parent.Parent.Map.Hides)
local LooseProps = require(script.Parent.Parent.Parent.Map.Props)

local Roadside = {}

local L = Kit.L
local S = L.Stops
local ROADS = L.Roads
local C = Kit.C
local M = Kit.M
local O = Kit.O

local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local RAD = math.rad
local CYL = Enum.PartType.Cylinder

local RC = {
	Burnt = Color3.fromRGB(46, 42, 40),
	Ash = Color3.fromRGB(92, 88, 84),
	Cream = Color3.fromRGB(196, 184, 156),
	Teal = Color3.fromRGB(70, 110, 106),
	Brown = Color3.fromRGB(120, 86, 56),
	Orange = Color3.fromRGB(188, 110, 54),
	PumpRed = Color3.fromRGB(128, 52, 44),
	Mesh = Color3.fromRGB(120, 124, 124),
	Rock = Color3.fromRGB(98, 94, 88),
	RockDark = Color3.fromRGB(76, 74, 70),
	Root = Color3.fromRGB(74, 60, 44),
	Needles = Color3.fromRGB(44, 60, 42),
	Algae = Color3.fromRGB(62, 80, 46),
	Neon = Color3.fromRGB(112, 72, 82),
	Tube = Color3.fromRGB(214, 226, 230),
	Door = Color3.fromRGB(120, 62, 50),
	SunFaded = Color3.fromRGB(190, 150, 72),
	RayFaded = Color3.fromRGB(176, 112, 54),
}

-- Lore -----------------------------------------------------------------------------------------

local RECEIPT = table.concat({
	"PINE HOLLOW GAS & BAIT",
	"June 20 · Pump 2",
	"6.4 gal REGULAR",
	"ROPE, 50 FT",
	"BOLT CUTTERS, 24 IN",
	"LANTERN MANTLES x4",
	"PAID CASH",
	"",
	"Customer: W.P. ('Camp account. Same as every summer.')",
}, "\n")

local GUESTBOOK = table.concat({
	"STARLITE MOTEL · GUEST REGISTER",
	"Jun 19 '79 · W. Pruitt · Rm 6 · 1 night",
	"Jun 18 '80 · W. Pruitt · Rm 6",
	"Jun 21 '81 · W. Pruitt · Rm 6 · 'for the anniversary'",
	"(every June after that, the same hand, the same room)",
	"Jun 20 last year · W. Pruitt · Rm 6",
	"Jun 20 last year · D. Whitcomb + 2 · Rm 2 · 'counselors, Camp Sundown!'",
	"",
	"Rm 2 never checked out. Their car's still in the lot.",
}, "\n")

local ORDERPAD = table.concat({
	"LAKEVIEW DINER · ORDER PAD",
	"Table 4 · Mr. Pruitt (again)",
	"2 coffees. Grilled cheese, cut in triangles, 'for the boy'.",
	"There's never a boy. He talks to the empty seat.",
	"Leaves a dollar under the saucer. Asks if any counselors came through.",
	"Told him the camp's been shut since '68. He said 'Not this summer.'",
	"· Dot",
}, "\n")

local MISSING = table.concat({
	"MISSING · HAVE YOU SEEN THEM?",
	"Dana Whitcomb (19) · Marcus Bell (20) · Priya Anand (19)",
	"Summer counselors, last seen June 20 last year on the Lake Road,",
	"on their way to a job at Camp Sundown.",
	"Their car was found at the Starlite Motel.",
	"Camp Sundown has been closed since 1968.",
	"Any information: County Sheriff's Office.",
}, "\n")

local TOWERLOG = table.concat({
	"LOOKOUT LOG · MIRROR LAKE TOWER",
	"Jun 12 · Smoke from the old camp's chimney again. It's been shut since '68.",
	"Reported it. Nobody came.",
	"Jun 15 · A whistle out on Lake Sundown after dark. Three short blasts.",
	"That's the lifeguard's signal: everybody out of the water.",
	"Jun 17 · Someone replaced the chain on the county gate. Not our padlock.",
	"Jun 19 · Camp lights out at nine sharp, every night. There's no power out there.",
	"Jun 20 · Somebody on the tower stairs last night. Didn't come up.",
	"Going down to check the back roads. Marked the map where the trees are down.",
}, "\n")

local RVNOTE = table.concat({
	"Third night at Mirror Lake.",
	"Every night around eleven somebody blows a whistle out over the water,",
	"three short ones, like a lifeguard calling the swimmers in.",
	"Earl says it's kids from the old camp. It's been shut since before Earl was born.",
	"Tonight it was closer, from the trees behind the trailers.",
	"I put the lantern out and it stopped. Earl went to look.",
	"Earl isn't back yet. · June",
}, "\n")

local NOTICE = table.concat({
	"COUNTY ROAD DEPT · NOTICE",
	"Route 9 bridge over Sundown Creek CLOSED (flood damage).",
	"DETOUR: the logging road at Junction A (back up the Lake Road), west over the timber",
	"bridge, then the tower road or the old cutoff to the camp road and County Rd 12.",
	"Camp Sundown is reached by its staff road only (gated).",
}, "\n")

-- Ground and directions --------------------------------------------------------------------------

-- Ground height (world y) at night-local x, z.
local function gy(x: number, z: number): number
	return Kit.ground(x, z).Y
end

-- Ground height under a world point.
local function gw(p: Vector3): number
	return Kit.ground(p.X - O.X, p.Z - O.Z).Y
end

-- The world point on the ground at night-local (x, z), lifted.
local function at(x: number, z: number, lift: number?): Vector3
	return Kit.W(x, gy(x, z) + (lift or 0), z)
end

local function flat3(d: Vector2): Vector3
	return V3(d.X, 0, d.Y)
end

-- Right of travel for a local direction (x, z) with y up.
local function rightOf(d: Vector2): Vector2
	return Vector2.new(-d.Y, d.X)
end

-- Facing local direction d at world point p (y up).
local function heading(p: Vector3, d: Vector2): CFrame
	return CFrame.lookAt(p, p + flat3(d))
end

-- Rotation only, looking along d.
local function facing(d: Vector2): CFrame
	return CFrame.lookAt(Vector3.zero, flat3(d))
end

local function rotOf(cf: CFrame): CFrame
	return CF(cf.Position):Inverse() * cf
end

-- An upright cylinder (posts, pipes) from world point `base` up `h` studs. (Kit.rod looks along
-- its axis with CFrame.lookAt, which has no answer for straight up.)
local function upright(
	parent: Instance,
	base: Vector3,
	h: number,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): BasePart
	local p = Kit.part(parent, V3(h, d, d), CF(base + V3(0, h / 2, 0)) * ANG(0, 0, RAD(90)), color, material, props)
	p.Shape = CYL
	return p
end

-- Polylines --------------------------------------------------------------------------------------

local function polyLength(points: { Vector2 }): number
	local n = 0
	for i = 1, #points - 1 do
		n += (points[i + 1] - points[i]).Magnitude
	end
	return n
end

-- The point `s` studs along a polyline and the direction of travel there.
local function along(points: { Vector2 }, s: number): (Vector2, Vector2)
	local acc = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local len = (b - a).Magnitude
		if s <= acc + len or i == #points - 1 then
			local t = math.clamp((s - acc) / len, 0, 1)
			return a + (b - a) * t, (b - a).Unit
		end
		acc += len
	end
	return points[#points], (points[#points] - points[#points - 1]).Unit
end

-- The closest point on a polyline to p: the point, the direction of travel, how far along.
local function nearest(points: { Vector2 }, p: Vector2): (Vector2, Vector2, number)
	local best, bestDir, bestS, bestD = points[1], (points[2] - points[1]).Unit, 0, math.huge
	local acc = 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local ab = b - a
		local len = ab.Magnitude
		local t = math.clamp((p - a):Dot(ab) / (len * len), 0, 1)
		local q = a + ab * t
		local dist = (p - q).Magnitude
		if dist < bestD then
			best, bestDir, bestS, bestD = q, ab.Unit, acc + len * t, dist
		end
		acc += len
	end
	return best, bestDir, bestS
end

-- Beside a road: `s` studs along it, `side` (+1 right of travel, -1 left) `off` studs from the
-- centre line. The world point on the ground, the travel direction and the local point.
local function beside(road, s: number, side: number, off: number): (Vector3, Vector2, Vector2)
	local p, d = along(road.points, s)
	local q = p + rightOf(d) * (side * off)
	return at(q.X, q.Y), d, q
end

-- A respawn point on a road's shoulder nearest `pos`, `off` studs toward it, 3 up.
local function checkpoint(road, pos: Vector2, off: number): CFrame
	local p, d = nearest(road.points, pos)
	local toward = pos - p
	local q = if toward.Magnitude > 1 then p + toward.Unit * off else p
	return heading(at(q.X, q.Y, 3), d)
end

-- Sites -----------------------------------------------------------------------------------------

-- A building frame at night-local (x, z) facing `face`, its floor `lift` above the highest
-- ground under its w × d footprint; also the lowest ground there (for the foundation).
local function site(x: number, z: number, face: Vector2?, w: number, d: number, lift: number?): (CFrame, number)
	local f0 = Kit.frame(x, 0, z, face)
	local hi, lo = -math.huge, math.huge
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, 0 } } do
		local g = gw(f0 * V3(c[1] * w / 2, 0, c[2] * d / 2))
		hi = math.max(hi, g)
		lo = math.min(lo, g)
	end
	return Kit.frame(x, hi + (lift or 0.6), z, face), lo
end

-- A solid foundation under a frame's floor (top flush with it), down into the ground.
local function foundation(
	parent: Instance,
	frame: CFrame,
	w: number,
	d: number,
	lo: number,
	color: Color3?,
	material: Enum.Material?
): BasePart
	local top = frame.Position.Y
	local h = top - (lo - 1.2)
	return Kit.part(parent, V3(w, h, d), frame * CF(0, -h / 2, 0), color or C.Concrete, material or M.Concrete, {
		Name = "Foundation",
	})
end

-- A lot: a frame on the ground plane and helpers in its axes (local lx, lz).
local function lot(f0: CFrame)
	local rot = rotOf(f0)
	local h = {}
	h.rot = rot
	function h.q(lx: number, lz: number): Vector2
		return Kit.local2(f0 * V3(lx, 0, lz))
	end
	function h.g(lx: number, lz: number, lift: number?): Vector3
		local q = h.q(lx, lz)
		return at(q.X, q.Y, lift)
	end
	function h.cf(lx: number, lz: number, lift: number?, yaw: number?): CFrame
		return CF(h.g(lx, lz, lift)) * rot * ANG(0, RAD(yaw or 0), 0)
	end
	return h
end

-- Small builders -------------------------------------------------------------------------------

-- An old sedan (when the Creator Store car is missing). `cf` on the ground.
local function fallbackCar(parent: Instance, cf: CFrame, color: Color3): BasePart
	local m = Kit.model("OldCar", parent)
	local body = Kit.part(m, V3(6, 2.4, 14), cf * CF(0, 1.9, 0), color, M.Metal, { Name = "Body" })
	Kit.part(m, V3(5.4, 2, 7), cf * CF(0, 4.1, 1), color:Lerp(Color3.new(), 0.3), M.Metal, { Name = "Cabin" })
	for _, w in { { -3, -4.5 }, { 3, -4.5 }, { -3, 4.5 }, { 3, 4.5 } } do
		Kit.part(m, V3(0.9, 2.3, 2.3), cf * CF(w[1], 1.1, w[2]), RC.Burnt, M.Fabric, { Shape = CYL })
	end
	return body
end

-- A car on the ground at `cf` (OldCar / WreckedCar from the Creator Store, part-built if not).
local function car(parent: Instance, kind: string, cf: CFrame, color: Color3): BasePart
	local place = if kind == "WreckedCar" then cf * ANG(0, RAD(90), 0) else cf
	local _, main = Kit.store(kind, parent, place)
	return main or fallbackCar(parent, cf, color)
end

-- A part-built picnic table on the ground at `cf`; returns its top.
local function picnic(parent: Instance, cf: CFrame): BasePart
	local top = Kit.part(parent, V3(6, 0.3, 3), cf * CF(0, 2.6, 0), C.Plank, M.WoodPlanks, { Name = "PicnicTable" })
	for _, z in { -2.2, 2.2 } do
		Kit.part(parent, V3(6, 0.25, 1), cf * CF(0, 1.5, z), C.Plank, M.WoodPlanks)
	end
	for _, x in { -2.4, 2.4 } do
		Kit.part(parent, V3(0.3, 3.2, 5.4), cf * CF(x, 1.1, 0), C.PlankDark, M.Wood)
	end
	return top
end

-- A sign on posts on the ground at night-local q, its face toward local direction `toward`.
local function signAt(
	parent: Instance,
	q: Vector2,
	toward: Vector2,
	text: string,
	w: number,
	h: number,
	color: Color3?,
	textColor: Color3?,
	postH: number?
): BasePart
	return Kit.sign(parent, heading(at(q.X, q.Y), toward), text, w, h, color, textColor, postH)
end

-- A fingerpost at night-local q: boards pointing down each road, lettered both sides.
local function fingerpost(parent: Instance, q: Vector2, boards: { { text: string, dir: Vector2 } })
	local base = at(q.X, q.Y)
	Kit.part(parent, V3(0.7, 11, 0.7), CF(base + V3(0, 4.5, 0)), C.LogDark, M.Wood, { Name = "Fingerpost" })
	for i, b in boards do
		local y = 8.7 - (i - 1) * 1.9
		local len = 9
		local c = base + V3(0, y, 0) + flat3(b.dir) * (len / 2 + 0.1)
		local cf = CFrame.lookAt(c, c + V3(b.dir.Y, 0, -b.dir.X)) -- the board's X along the road
		local board = Kit.part(parent, V3(len, 1.5, 0.25), cf, C.SignBrown, M.Wood, { Name = "Finger" })
		Kit.label(board, b.text, { TextColor3 = C.SignWhite })
		Kit.label(board, b.text, { Face = Enum.NormalId.Back, TextColor3 = C.SignWhite })
	end
end

-- A timber-post guard rail beside a road from s0 to s1 (`side` +1 right of travel, -1 left),
-- broken where `skip` ranges say (a boat ramp...).
local function guardrail(parent: Instance, road, s0: number, s1: number, side: number, skip: { { number } }?)
	local runs: { { Vector3 } } = { {} }
	local s = s0
	while s <= s1 do
		local blocked = false
		for _, k in skip or {} do
			if s > k[1] and s < k[2] then
				blocked = true
			end
		end
		if blocked then
			if #runs[#runs] > 0 then
				table.insert(runs, {})
			end
		else
			local p = beside(road, s, side, road.half + 3)
			table.insert(runs[#runs], p)
		end
		s += 10
	end
	for _, run in runs do
		for _, p in run do
			Kit.part(parent, V3(0.6, 3.4, 0.6), CF(p + V3(0, 0.9, 0)), C.PlankDark, M.Wood, { Name = "RailPost" })
		end
		local i = 1
		while i < #run do
			local j = math.min(i + 3, #run)
			Kit.beam(parent, run[i] + V3(0, 2.1, 0), run[j] + V3(0, 2.1, 0), 0.3, 1, C.Steel, M.Metal, {
				Name = "GuardRail",
			})
			i = j
		end
	end
end

-- A swinging gate leaf: a frame of steel pipe from its hinge (`hinge`: on the ground at the
-- hinge post, looking along the road) out `len` studs to the side `sgn` (+1 = hinge's +X).
-- The leaf's WorldPivot is the hinge, so a leaf swings with leaf:PivotTo(hinge * ANG(0, a, 0)).
local function pipeLeaf(
	parent: Instance,
	name: string,
	hinge: CFrame,
	sgn: number,
	len: number,
	height: number,
	rails: { number },
	mesh: boolean,
	color: Color3
): Model
	local leaf = Kit.model(name, parent)
	local function P(px: number, py: number): Vector3
		return (hinge * CF(sgn * px, py, 0)).Position
	end
	upright(leaf, P(0.6, 0.5), height - 0.5, 0.35, color, M.Metal, { Name = "Stile" })
	upright(leaf, P(len, 0.5), height - 0.5, 0.35, color, M.Metal, { Name = "Stile" })
	for _, y in rails do
		Kit.rod(leaf, P(0.6, y), P(len, y), 0.3, color, M.Metal, { Name = "Rail" })
	end
	Kit.rod(leaf, P(0.7, rails[1]), P(len - 0.1, rails[#rails]), 0.25, color, M.Metal, { Name = "Brace" })
	if mesh then
		Kit.part(
			leaf,
			V3(len - 0.8, height - 0.9, 0.1),
			hinge * CF(sgn * (len + 0.6) / 2, (height + 0.5) / 2, 0),
			RC.Mesh,
			M.Metal,
			{ Transparency = 0.6, CastShadow = false, Name = "Mesh" }
		)
	end
	leaf.WorldPivot = hinge
	return leaf
end

-- The chain + padlock where two leaves meet (destroying the chain takes the padlock with it).
local function gateChain(parent: Instance, centre: Vector3, d: Vector2, name: string): BasePart
	local chain = Kit.part(parent, V3(0.9, 1.4, 0.5), heading(centre, d), C.Iron, M.Metal, {
		Name = name,
		CanCollide = false,
	})
	Kit.part(chain, V3(0.55, 0.7, 0.35), chain.CFrame * CF(0, -0.85, -0.3), C.Chrome, M.Metal, {
		Name = "Padlock",
		CanCollide = false,
	})
	return chain
end

-- Chain-link fence from a hinge post at `from` (world, on the ground) toward night-local `to`,
-- a post every ~8 studs; it stops where the ground climbs into rock (the rock carries on).
local function chainFence(parent: Instance, from: Vector3, to: Vector2, out)
	local start = Kit.local2(from)
	local span = to - start
	local n = math.max(1, math.ceil(span.Magnitude / 8))
	local prev = from
	for i = 1, n do
		local q = start + span * (i / n)
		local g = gy(q.X, q.Y)
		if g > from.Y + 5 then
			break
		end
		local base = Kit.W(q.X, g, q.Y)
		upright(parent, base - V3(0, 1, 0), 10.4, 0.4, RC.Mesh, M.Metal, { Name = "FencePost" })
		Kit.beam(parent, prev + V3(0, 4.75, 0), base + V3(0, 4.75, 0), 0.12, 8.9, RC.Mesh, M.Metal, {
			Transparency = 0.6,
			CastShadow = false,
			Name = "Mesh",
		})
		Kit.beam(parent, prev + V3(0, 9.3, 0), base + V3(0, 9.3, 0), 0.12, 0.12, C.Iron, M.Metal, {
			CanCollide = false,
			Name = "Wire",
		})
		Kit.footprint(out, q, 4)
		prev = base
	end
end

-- Lights ----------------------------------------------------------------------------------------

-- A failing fluorescent tube under a ceiling: steady, then a stutter (the client's "BuzzLight").
local function buzzingTube(parent: Instance, cf: CFrame): BasePart
	local tube = Kit.part(parent, V3(4, 0.25, 0.6), cf, RC.Tube, M.Neon, {
		Name = "BuzzingTube",
		CanCollide = false,
		CastShadow = false,
	})
	tube:SetAttribute("Buzz", true)
	local surface = Instance.new("SurfaceLight")
	surface.Face = Enum.NormalId.Bottom
	surface.Range = 12
	surface.Brightness = 0.6
	surface.Angle = 120
	surface.Color = Color3.fromRGB(200, 226, 230)
	surface.Shadows = false
	surface.Parent = tube
	local fill = Instance.new("PointLight")
	fill.Name = "Fill"
	fill.Range = 13
	fill.Brightness = 0.25
	fill.Color = Color3.fromRGB(200, 226, 230)
	fill.Shadows = false
	fill.Parent = tube
	CollectionService:AddTag(tube, "BuzzLight")
	CollectionService:AddTag(tube, Config.Tags.FlickerLight)
	return tube
end

-- 1. Gas station ------------------------------------------------------------------------------

local function gas(root: Instance, out)
	local st = S.Gas
	local m = Kit.model("GasStation", root)
	local face = st.face
	local f0 = Kit.frame(st.pos.X, 0, st.pos.Y, face)
	local P = lot(f0)

	-- The shop at the back of the lot (shop-local x -15..15, z -10..10; front toward the road).
	local sq = P.q(0, 14)
	local shop, lo = site(sq.X, sq.Y, face, 30, 20, 0.5)
	foundation(m, shop, 31, 21, lo, RC.Ash, M.Concrete)
	local function wall(a: Vector2, b: Vector2, openings, color: Color3?)
		Kit.wall(m, shop, a, b, {
			h = 10,
			t = 0.8,
			color = color or RC.Burnt,
			material = M.Concrete,
			openings = openings,
		})
	end
	local v2 = Vector2.new
	wall(v2(-15, -10), v2(15, -10), {
		{ at = 6, width = 8, bottom = 3, top = 7.5, glass = true, broken = true },
		{ at = 15, width = 5.5, bottom = 0, top = 9.2 },
		{ at = 24, width = 8, bottom = 3, top = 7.5, glass = true, broken = true },
	})
	wall(v2(-15, 10), v2(15, 10), { { at = 25, width = 3, bottom = 5, top = 7.5, boarded = true } })
	wall(v2(-15, -10), v2(-15, 10))
	wall(v2(15, -10), v2(15, 10))
	wall(v2(-15, 2), v2(15, 2), {
		{ at = 5, width = 5.5, bottom = 0, top = 9.2 },
		{ at = 15, width = 5.5, bottom = 0, top = 9.2 },
		{ at = 25, width = 5.5, bottom = 0, top = 9.2 },
	}, C.Soot)
	wall(v2(-5, 2), v2(-5, 10), nil, C.Soot)
	wall(v2(5, 2), v2(5, 10), nil, C.Soot)
	Kit.door(m, out, shop * CF(0, 0, -10), 5.5, 9.2, "Shop door", "Gas", { window = true, color = RC.Burnt })
	Kit.door(m, out, shop * CF(-10, 0, 2) * ANG(0, math.pi, 0), 5.5, 9.2, "Restroom", "Gas", { color = C.PlankDark })
	Kit.door(m, out, shop * CF(10, 0, 2), 5.5, 9.2, "Office", "Gas", { color = C.PlankDark })
	-- The roof burnt through over the front: charred rafters, one sheet down inside.
	Kit.slab(m, shop, -15.4, -2, 15.4, 10.4, 10.6, 0.6, RC.Burnt, M.Concrete)
	for _, rz in { -8.4, -5.4 } do
		Kit.part(m, V3(30.8, 0.7, 0.6), shop * CF(0, 10.25, rz), RC.Burnt, M.Wood, { Name = "Rafter" })
	end
	Kit.beam(
		m,
		shop * V3(-11, 9.5, -9.65),
		shop * V3(-11, 0.25, -3.4),
		7.5,
		0.4,
		RC.Burnt,
		M.CorrodedMetal,
		{ Name = "FallenRoof" }
	)
	-- Front room: the counter and register, shelves, the drinks cooler.
	Kit.part(m, V3(8, 3.4, 2.4), shop * CF(9, 1.7, -4.5), C.PlankDark, M.Wood, { Name = "Counter" })
	Kit.part(m, V3(8.4, 0.2, 2.8), shop * CF(9, 3.5, -4.5), C.LogDark, M.Wood)
	local register = Kit.part(m, V3(1.5, 1, 1.3), shop * CF(10.8, 4.1, -4.5), RC.Ash, M.Metal, { Name = "Register" })
	Kit.searchable(out, register, "Register", "Gas", { time = 1.6, noise = 10 })
	local receipt = Kit.paper(m, shop * CF(7, 3.6, -4.4) * ANG(0, RAD(12), 0), 0.9, 1.5)
	Kit.note(out, receipt, "A receipt", RECEIPT, "Gas")
	for _, sx in { -5, 5 } do
		local shelf = Kit.shelves(m, shop * CF(sx, 0, 0.9), 4.4, 6, 4, RC.Ash)
		Kit.searchable(out, shelf, "Shelf", "Gas")
	end
	local cooler = Kit.part(m, V3(1.8, 7, 4.5), shop * CF(-13.7, 3.5, -0.4), RC.Ash, M.Metal, { Name = "DrinksCooler" })
	Kit.deco(m, V3(0.1, 6, 4), shop * CF(-12.75, 3.6, -0.4), C.Glass, M.Glass, { Transparency = 0.5 })
	Kit.searchable(out, cooler, "Drinks cooler", "Gas", { sound = "DoorCreak" })
	-- Restroom.
	Kit.part(m, V3(1.4, 1.4, 2), shop * CF(-13.4, 0.7, 8.6), C.Trim, M.SmoothPlastic, { Name = "Toilet" })
	Kit.part(m, V3(1.6, 1.6, 0.7), shop * CF(-13.4, 2.2, 9.3), C.Trim, M.SmoothPlastic)
	Kit.part(m, V3(0.4, 2.8, 0.4), shop * CF(-14, 1.4, 4.5), C.Trim, M.SmoothPlastic)
	Kit.part(m, V3(1.6, 0.5, 1.2), shop * CF(-13.9, 3, 4.5), C.Trim, M.SmoothPlastic, { Name = "Sink" })
	Kit.deco(m, V3(0.1, 2, 1.6), shop * CF(-14.55, 5.2, 4.5), C.Glass, M.Glass, { Transparency = 0.3 })
	Kit.hideWardrobe(m, shop * CF(-7.4, 0, 8.5), out, "Mop closet", RC.Ash)
	-- Storeroom.
	local back = Kit.shelves(m, shop * CF(0, 0, 8.9), 8, 7, 4, C.PlankDark)
	Kit.searchable(out, back, "Storeroom shelf", "Gas")
	local toolbox = Kit.part(m, V3(2, 1, 1), shop * CF(2.5, 0.5, 4.6), Color3.fromRGB(140, 40, 34), M.Metal, {
		Name = "Toolbox",
	})
	Kit.searchable(out, toolbox, "Toolbox", "Gas", { noise = 8 })
	local _, carton = Kit.store("CardboardBox", m, shop * CF(-2.6, 0, 5) * ANG(0, RAD(20), 0))
	if not carton then
		carton = Kit.part(m, V3(2, 1.6, 2.4), shop * CF(-2.6, 0.8, 5), C.Canvas, M.Fabric, { Name = "CardboardBox" })
	end
	Kit.searchable(out, carton :: BasePart, "Cardboard box", "Gas", { noise = 5, time = 1.2 })
	-- Back office.
	local _, drawers = Kit.desk(m, shop * CF(11, 0, 7.2) * ANG(0, math.pi, 0), C.PlankDark)
	Kit.searchable(out, drawers, "Desk drawer", "Gas")
	local _, filing = Kit.store("FilingCabinet", m, shop * CF(13.4, 0, 3.6) * ANG(0, RAD(-90), 0))
	if not filing then
		filing = Kit.part(m, V3(2, 4.4, 2), shop * CF(13.4, 2.2, 3.6), C.Steel, M.Metal, { Name = "FilingCabinet" })
	end
	Kit.searchable(out, filing :: BasePart, "Filing cabinet", "Gas")
	table.insert(out.Hides, MapHides.cabinet(m, shop * CF(6.6, 0, 8.6)))
	Kit.indoors(out, "Gas", shop, -15, 0, -10, 15, 10, 10)
	table.insert(out.Glass, { cf = shop * CF(-9, 0.05, -8.4), size = Vector2.new(6, 2) })
	table.insert(out.Glass, { cf = shop * CF(9, 0.05, -8.4), size = Vector2.new(5, 2) })
	table.insert(out.Coins, shop * V3(8, 3.65, -4.6))
	table.insert(out.Coins, shop * V3(8, 0.1, 4.5))
	table.insert(out.Coins, shop * V3(-1, 0.1, 7))
	for _, p in { V3(0, 0, -6), V3(0, 0, 6), V3(8, 0, 4.5) } do
		Kit.node(out, "Gas", shop * p)
	end

	-- The canopy over the pump island, its right half come down.
	local icf = P.cf(0, -14, 0)
	Kit.part(m, V3(20, 1.4, 4), icf * CF(0, -0.1, 0), RC.Ash, M.Concrete, { Name = "PumpIsland" })
	for _, px in { -6, 5 } do
		local base = icf * CF(px, 0.6, 0)
		Kit.part(m, V3(2.4, 0.4, 1.8), base * CF(0, 0.2, 0), RC.Burnt, M.Metal)
		Kit.part(m, V3(2.2, 5.2, 1.5), base * CF(0, 3, 0), RC.Cream, M.Metal, { Name = "Pump" })
		Kit.part(m, V3(2.4, 0.8, 1.7), base * CF(0, 6, 0), RC.PumpRed, M.Metal)
		Kit.deco(m, V3(1.6, 1.4, 0.05), base * CF(0, 4.3, -0.78), RC.Burnt, M.SmoothPlastic)
		Kit.rod(m, (base * CF(0.9, 3.2, -0.6)).Position, (base * CF(1.3, 1.2, -1.1)).Position, 0.2, C.Iron, M.Fabric, {
			CanCollide = false,
		})
	end
	local roofY = icf.Position.Y + 14
	for _, c in { { -12, -20 }, { -12, -8 } } do
		local pg = P.g(c[1], c[2])
		local h = roofY - (pg.Y - 0.5)
		Kit.part(m, V3(1.2, h, 1.2), CF(pg.X, (roofY + pg.Y - 0.5) / 2, pg.Z) * P.rot, RC.Burnt, M.Metal, {
			Name = "CanopyPost",
		})
	end
	Kit.part(m, V3(15, 1.2, 18), icf * CF(-7.5, 14.6, 0), RC.Burnt, M.CorrodedMetal, { Name = "Canopy" })
	Kit.deco(m, V3(15, 1.8, 0.2), icf * CF(-7.5, 14.6, -9.1), RC.PumpRed, M.SmoothPlastic)
	local hingeA = (icf * CF(0, 14.6, 0)).Position
	local tipB = P.g(15.5, -14, 0.45)
	Kit.beam(m, hingeA, tipB, 18, 1.2, RC.Burnt, M.CorrodedMetal, { Name = "CanopyFallen" })
	local function slabAt(lx: number, lz: number): Vector3
		return hingeA:Lerp(tipB, lx / 15.5) + P.rot * V3(0, 0, lz + 14)
	end
	Kit.beam(m, P.g(13.5, -20.5, -0.4), slabAt(11, -20) - V3(0, 0.5, 0), 1.1, 1.1, RC.Burnt, M.Metal, {
		Name = "CanopyPost",
	})
	Kit.beam(m, P.g(12, -8, 0.45), P.g(24, -6, 0.45), 1.1, 1.1, RC.Burnt, M.Metal, { Name = "CanopyPost" })

	-- The tall GAS sign, dead.
	local pole = P.g(-32, -28)
	Kit.part(m, V3(1.4, 27, 1.4), CF(pole + V3(0, 12.5, 0)) * P.rot, RC.Burnt, M.Metal, { Name = "SignPole" })
	local box = Kit.part(m, V3(10, 6, 1.6), CF(pole + V3(0, 23, 0)) * P.rot * ANG(0, RAD(90), 0), RC.Burnt, M.Metal, {
		Name = "GasSign",
	})
	local dim = { TextColor3 = Color3.fromRGB(110, 52, 42), Font = Enum.Font.SourceSansBold }
	Kit.label(box, "GAS", dim)
	Kit.label(box, "GAS", { TextColor3 = dim.TextColor3, Font = dim.Font, Face = Enum.NormalId.Back })

	-- The phone booth by the road (the receiver's off the hook).
	local bcf = P.cf(30, -24, 0)
	Kit.part(m, V3(3.8, 0.5, 3.8), bcf * CF(0, 0, 0), RC.Ash, M.Concrete)
	Kit.part(m, V3(3.8, 8, 0.25), bcf * CF(0, 4.2, 1.8), RC.Burnt, M.Metal)
	for _, s in { -1, 1 } do
		Kit.part(m, V3(0.25, 8, 3.8), bcf * CF(s * 1.8, 4.2, 0), C.Glass, M.Glass, { Transparency = 0.55 })
	end
	Kit.part(m, V3(4, 0.4, 4), bcf * CF(0, 8.4, 0), RC.Burnt, M.Metal)
	local phone = Kit.part(m, V3(1, 1.6, 0.6), bcf * CF(0, 4.6, 1.4), C.Iron, M.Metal, { Name = "Phone" })
	Kit.deco(m, V3(0.3, 1.1, 0.3), bcf * CF(0.6, 2.4, 1.2) * ANG(RAD(20), 0, RAD(10)), C.Iron, M.SmoothPlastic)
	Kit.searchable(out, phone, "Coin return", "Gas", { time = 0.8 })
	out.Parts.GasPhone = phone

	-- A burnt-out wreck, a few drums and tyres.
	local wreck = car(m, "WreckedCar", P.cf(22, -2, 0, 25), RC.Burnt)
	Kit.searchable(out, wreck, "Glovebox", "Gas")
	for _, d in { { -24, 20 }, { -26.6, 22 }, { -23, 23.4 } } do
		if not Kit.store("RustyDrum", m, P.cf(d[1], d[2], 0)) then
			Kit.part(m, V3(2.9, 2, 2), P.cf(d[1], d[2], 1.45) * ANG(0, 0, RAD(90)), C.Rust, M.CorrodedMetal, {
				Shape = CYL,
			})
		end
	end
	for i = 0, 2 do
		Kit.disc(m, P.g(-28, 12, 0.4 + i * 0.9), 2.6, 0.9, RC.Burnt, M.Fabric, { Name = "Tyre" })
	end

	-- The dog run, gate hanging open; the chain on its post goes nowhere.
	local function pen(lx: number, lz: number): Vector3
		return P.g(28 + lx, 18 + lz)
	end
	local corners = { { -6, -6 }, { 0, -6 }, { 6, -6 }, { 6, 0 }, { 6, 6 }, { 0, 6 }, { -6, 6 }, { -6, 0 }, { -1, -6 } }
	for _, c in corners do
		local base = pen(c[1], c[2])
		Kit.part(m, V3(0.35, 7, 0.35), CF(base + V3(0, 2.9, 0)), RC.Mesh, M.Metal, { Name = "PenPost" })
	end
	local function panel(a: { number }, b: { number })
		Kit.beam(m, pen(a[1], a[2]) + V3(0, 3.2, 0), pen(b[1], b[2]) + V3(0, 3.2, 0), 0.15, 6, RC.Mesh, M.Metal, {
			Transparency = 0.6,
			CastShadow = false,
			Name = "Mesh",
		})
	end
	panel({ -6, 6 }, { 6, 6 })
	panel({ -6, -6 }, { -6, 6 })
	panel({ 6, -6 }, { 6, 6 })
	panel({ -6, -6 }, { -1, -6 })
	panel({ 6, -6 }, { 6, -11 }) -- the gate, swung wide
	local kennel = CF(pen(2, 3)) * P.rot
	Kit.part(m, V3(4, 3.2, 5), kennel * CF(0, 1.5, 0), C.Red, M.WoodPlanks, { Name = "Kennel" })
	Kit.deco(m, V3(1.8, 2, 0.05), kennel * CF(0, 1.1, -2.52), Color3.fromRGB(10, 9, 8), M.SmoothPlastic)
	Kit.part(m, V3(4.6, 0.3, 5.6), kennel * CF(0, 3.25, 0) * ANG(RAD(8), 0, 0), C.Shingle, M.Slate)
	local chainPost = pen(-1, -1)
	Kit.part(m, V3(0.4, 3.6, 0.4), CF(chainPost + V3(0, 1.2, 0)), C.Iron, M.Metal, { Name = "ChainPost" })
	Kit.rod(m, chainPost + V3(0, 2.4, 0), pen(-3.5, 1.5) + V3(0, 0.1, 0), 0.15, C.Iron, M.Metal, { CanCollide = false })
	for _, c in { { -3, -3 }, { -2, -4 } } do
		Kit.disc(m, pen(c[1], c[2]) + V3(0, 0.15, 0), 1.2, 0.4, C.Steel, M.Metal, { CanCollide = false })
	end
	out.Spots.GasDogs = CF(pen(0, 0)) * P.rot

	for _, n in { { 0, -28 }, { -20, -14 }, { 16, -18 }, { -28, 6 }, { 0, 30 }, { 28, 4 } } do
		Kit.node(out, "Gas", P.g(n[1], n[2]))
	end
	out.Spots.Check_Gas = checkpoint(ROADS.Route9, st.pos, 16)
	Kit.footprint(out, st.pos, 50)
end

-- 2. The Starlite Motel and the Lakeview Diner ----------------------------------------------------

local function motel(root: Instance, out)
	local st = S.Motel
	local m = Kit.model("Motel", root)
	local face = st.face
	local f0 = Kit.frame(st.pos.X, 0, st.pos.Y, face)
	local P = lot(f0)
	local v2 = Vector2.new

	-- The row: office + six rooms (row-local x -42..42; walkway z -11..-5, rooms z -5..11).
	local rq = P.q(6, 17)
	local row, rlo = site(rq.X, rq.Y, face, 84, 22, 0.6)
	foundation(m, row, 85, 23, rlo, RC.Ash, M.Concrete)
	local FZ, BZ, H = -5, 11, 10.5
	local openings = {}
	for i = 0, 6 do
		local xa = -42 + 12 * i
		table.insert(openings, { at = xa + 3.5 + 42, width = 5.5, bottom = 0, top = 9.2 })
		table.insert(openings, {
			at = xa + 8.75 + 42,
			width = 4,
			bottom = 3.2,
			top = 7,
			glass = true,
			broken = i == 3 or i == 5,
		})
	end
	local function rwall(a: Vector2, b: Vector2, ops, t: number?, color: Color3?)
		Kit.wall(m, row, a, b, {
			h = H,
			t = t or 0.8,
			color = color or RC.Cream,
			material = if t then M.SmoothPlastic else M.Brick,
			openings = ops,
		})
	end
	rwall(v2(-42, FZ), v2(42, FZ), openings)
	rwall(v2(-42, BZ), v2(42, BZ))
	rwall(v2(-42, FZ), v2(-42, BZ))
	rwall(v2(42, FZ), v2(42, BZ))
	for i = 1, 6 do
		rwall(v2(-42 + 12 * i, FZ), v2(-42 + 12 * i, BZ), nil, 0.6, C.Wallpaper)
	end
	Kit.slab(m, row, -42.6, FZ - 0.6, 42.6, BZ + 0.6, H + 0.6, 0.6, C.Shingle, M.Slate)
	Kit.slab(m, row, -42.6, -11.2, 42.6, FZ - 0.4, H + 0.5, 0.4, C.Tin, M.CorrodedMetal)
	for i = 0, 7 do
		Kit.part(m, V3(0.6, H + 0.1, 0.6), row * CF(-42 + 12 * i, (H + 0.1) / 2, -10.7), C.Trim, M.Wood, {
			Name = "PorchPost",
		})
	end

	for i = 0, 6 do
		local xa = -42 + 12 * i
		local xb = xa + 12
		local label = if i == 0 then "Office" else "Room " .. i
		Kit.door(m, out, row * CF(xa + 3.5, 0, FZ), 5.5, 9.2, label, "Motel", {
			color = if i == 0 then C.Green else RC.Door,
			window = i == 0,
		})
		if i > 0 then
			local plate = Kit.deco(m, V3(1.2, 0.8, 0.1), row * CF(xa + 6.85, 7.6, FZ - 0.45), C.Chrome, M.Metal)
			Kit.label(plate, tostring(i), { TextColor3 = C.Iron })
			-- The bed (hide under it), a dresser, a wardrobe (some you can climb into).
			local bed = row * CF(xa + 4.45, 0, 7.9)
			for _, c in { { -3.5, -2.3 }, { 3.5, -2.3 }, { -3.5, 2.3 }, { 3.5, 2.3 } } do
				Kit.part(m, V3(0.4, 1.4, 0.4), bed * CF(c[1], 0.7, c[2]), C.PlankDark, M.Wood)
			end
			Kit.part(m, V3(7.4, 0.5, 5), bed * CF(0, 1.65, 0), C.PlankDark, M.Wood, { Name = "BedFrame" })
			Kit.part(m, V3(7.2, 0.8, 4.8), bed * CF(0, 2.3, 0), C.Mattress, M.Fabric, { Name = "Mattress" })
			Kit.part(m, V3(0.4, 4.2, 5), bed * CF(-3.9, 2.1, 0), C.PlankDark, M.Wood, { Name = "Headboard" })
			Kit.deco(m, V3(4.6, 0.2, 4.9), bed * CF(1.2, 2.8, 0), C.Blanket:Lerp(RC.Teal, (i % 3) / 3), M.Fabric)
			Kit.deco(m, V3(1.3, 0.4, 3.6), bed * CF(-2.9, 2.9, 0), C.Paper, M.Fabric)
			Kit.hideUnder(m, bed, out, "Under the motel bed")
			local dresser = Kit.part(m, V3(2, 3.2, 4.5), row * CF(xb - 1.3, 1.6, -1), C.PlankDark, M.Wood, {
				Name = "Dresser",
			})
			Kit.part(m, V3(1.6, 1.4, 1.6), row * CF(xb - 1.4, 3.9, -1.2), RC.Burnt, M.SmoothPlastic, { Name = "TV" })
			Kit.searchable(out, dresser, "Dresser", "Motel")
			if i % 2 == 0 then
				Kit.hideWardrobe(m, row * CF(xb - 2, 0, 9.4), out, "Wardrobe", C.PlankDark)
			else
				local wardrobe = Kit.wardrobe(m, row * CF(xb - 2, 0, 9.5), C.PlankDark)
				Kit.searchable(out, wardrobe, "Wardrobe", "Motel", { sound = "DoorCreak" })
			end
			if i == 2 or i == 5 then
				table.insert(out.Coins, row * V3(xa + 9, 0.1, 2))
			end
			if i == 6 then
				-- Room 6, every June: a faded yellow windbreaker left on the hook.
				Kit.part(m, V3(0.3, 2.6, 1.6), row * CF(xa + 0.55, 5.4, -2.6), Color3.fromRGB(206, 174, 86), M.Fabric, {
					Name = "Windbreaker",
					CanCollide = false,
				})
			end
			if i % 2 == 0 then
				Kit.node(out, "Motel", row * V3(xa + 6, 0, 2.5))
			end
		end
	end

	-- The office: the front desk with the guest register, the key board, the buzzing tube.
	local desk = Kit.part(m, V3(7, 3.4, 2), row * CF(-38.4, 1.7, 1.2), C.PlankDark, M.Wood, { Name = "FrontDesk" })
	Kit.searchable(out, desk, "Front desk", "Motel")
	local register = Kit.paper(m, row * CF(-39.5, 3.4, 1) * ANG(0, RAD(-8), 0), 1.6, 1.2)
	Kit.note(out, register, "Guest register", GUESTBOOK, "Motel")
	local keys = Kit.part(m, V3(4, 3, 0.3), row * CF(-34.5, 5.6, BZ - 0.55), C.PlankDark, M.Wood, { Name = "KeyBoard" })
	for k = 0, 5 do
		Kit.deco(m, V3(0.15, 0.5, 0.15), row * CF(-36 + k * 0.6, 6 - (k % 2) * 0.9, BZ - 0.75), C.Chrome, M.Metal)
	end
	Kit.searchable(out, keys, "Key board", "Motel", { time = 1.2 })
	Kit.hideWardrobe(m, row * CF(-40, 0, 9.4), out, "Linen closet", C.Trim)
	out.Parts.MotelTube = buzzingTube(m, row * CF(-36, H - 0.15, 3))
	-- Ice machine and a vending machine out on the walkway.
	local ice = Kit.part(m, V3(2.6, 5, 2.4), row * CF(-31.5, 2.5, -7.6), C.Trim, M.Metal, { Name = "IceMachine" })
	Kit.searchable(out, ice, "Ice machine", "Motel")
	local vend = Kit.part(m, V3(3, 6.5, 2.6), row * CF(-27, 3.25, -7.5), RC.PumpRed, M.Metal, { Name = "Vending" })
	Kit.deco(m, V3(2, 4.6, 0.05), row * CF(-27.3, 3.8, -8.83), C.Glass, M.Glass, { Transparency = 0.4 })
	Kit.searchable(out, vend, "Vending machine", "Motel", { noise = 12 })
	Kit.indoors(out, "Motel", row, -42, 0, FZ, 42, H, BZ)
	Kit.node(out, "Motel", row * V3(-36, 0, 4.5))
	for _, x in { -30, 30 } do
		Kit.node(out, "Motel", row * V3(x, 0, -8))
	end

	-- The diner at the front of the lot (diner-local x -11..11, z -14..14).
	local dq = P.q(-37, -12)
	local diner, dlo = site(dq.X, dq.Y, face, 22, 28, 0.6)
	foundation(m, diner, 23, 29, dlo, RC.Ash, M.Concrete)
	local function dwall(a: Vector2, b: Vector2, ops, color: Color3?)
		Kit.wall(m, diner, a, b, { h = H, t = 0.8, color = color or RC.Cream, material = M.Concrete, openings = ops })
	end
	dwall(v2(-11, -14), v2(11, -14), {
		{ at = 4, width = 6, bottom = 3, top = 7.5, glass = true },
		{ at = 11, width = 5.5, bottom = 0, top = 9.2 },
		{ at = 18, width = 6, bottom = 3, top = 7.5, glass = true, broken = true },
	})
	dwall(v2(-11, 14), v2(11, 14))
	dwall(v2(-11, -14), v2(-11, 14), { { at = 6, width = 5, bottom = 3, top = 7.5, glass = true } })
	dwall(v2(11, -14), v2(11, 14), { { at = 6, width = 5, bottom = 3, top = 7.5, glass = true, broken = true } })
	dwall(v2(-11, 6), v2(11, 6), {
		{ at = 8, width = 6, bottom = 3.6, top = 6.5 },
		{ at = 17, width = 5.5, bottom = 0, top = 9.2 },
	}, C.Wallpaper)
	Kit.door(m, out, diner * CF(0, 0, -14), 5.5, 9.2, "Diner door", "Motel", { window = true, color = RC.Teal })
	Kit.slab(m, diner, -11.6, -14.6, 11.6, 14.6, H + 0.6, 0.6, C.Tin, M.CorrodedMetal)
	for _, s in { -1, 1 } do
		Kit.part(m, V3(0.4, 3, 0.4), diner * CF(s * 6, H + 2.1, -12.5), C.Iron, M.Metal)
	end
	local sign = Kit.part(m, V3(16, 3.4, 0.4), diner * CF(0, H + 4.9, -12.5), C.Trim, M.Metal, { Name = "DinerSign" })
	Kit.label(sign, "LAKEVIEW DINER", { TextColor3 = RC.Neon, Font = Enum.Font.SourceSansBold })
	-- Counter and stools, the register; booths along the front.
	Kit.part(m, V3(12.6, 3.4, 2.4), diner * CF(-4.3, 1.7, 1.5), C.Trim, M.Wood, { Name = "Counter" })
	Kit.part(m, V3(13, 0.25, 2.8), diner * CF(-4.3, 3.52, 1.5), RC.Teal, M.SmoothPlastic)
	for k = 0, 4 do
		local sx = -9 + k * 2.5
		Kit.part(m, V3(0.4, 2.4, 0.4), diner * CF(sx, 1.2, -1.3), C.Chrome, M.Metal)
		Kit.part(m, V3(0.3, 1.4, 1.4), diner * CF(sx, 2.5, -1.3) * ANG(0, 0, RAD(90)), RC.PumpRed, M.Fabric, {
			Shape = CYL,
		})
	end
	local till = Kit.part(m, V3(1.5, 1, 1.3), diner * CF(0.6, 4.15, 1.5), RC.Ash, M.Metal, { Name = "Register" })
	Kit.searchable(out, till, "Register", "Motel", { time = 1.6, noise = 10 })
	local pad = Kit.paper(m, diner * CF(-3, 3.65, 1.3) * ANG(0, RAD(-14), 0), 0.9, 1.3)
	Kit.note(out, pad, "Order pad", ORDERPAD, "Motel")
	for _, bx in { -7, 7 } do
		Kit.part(m, V3(5, 0.3, 3), diner * CF(bx, 2.9, -10.5), C.Trim, M.SmoothPlastic, { Name = "BoothTable" })
		Kit.part(m, V3(0.5, 2.75, 0.5), diner * CF(bx, 1.37, -10.5), C.Chrome, M.Metal)
		for _, bz in { -12.8, -8.2 } do
			Kit.part(m, V3(5, 1.8, 1.6), diner * CF(bx, 0.9, bz), RC.PumpRed, M.Fabric, { Name = "BoothSeat" })
			Kit.part(
				m,
				V3(5, 2.6, 0.5),
				diner * CF(bx, 3.1, bz + (if bz < -10 then -0.55 else 0.55)),
				RC.PumpRed,
				M.Fabric
			)
		end
	end
	table.insert(out.Coins, diner * V3(7, 3.1, -10.2))
	-- Kitchen.
	Kit.part(m, V3(4, 3, 2.4), diner * CF(-8, 1.5, 12.4), C.Steel, M.Metal, { Name = "Stove" })
	local fridge = Kit.part(m, V3(3, 7, 2.6), diner * CF(8, 3.5, 12.3), C.Trim, M.Metal, { Name = "Fridge" })
	Kit.searchable(out, fridge, "Fridge", "Motel", { sound = "DoorCreak" })
	local pantry = Kit.shelves(m, diner * CF(0, 0, 12.9), 4, 7, 4, C.PlankDark)
	Kit.searchable(out, pantry, "Pantry shelf", "Motel")
	Kit.table(m, diner * CF(-3, 0, 9), 5, 2.5, 3, C.Steel)
	Kit.hideWardrobe(m, diner * CF(4.2, 0, 12.4), out, "Pantry cupboard", C.Trim)
	Kit.indoors(out, "Diner", diner, -11, 0, -14, 11, H, 14)
	table.insert(out.Glass, { cf = diner * CF(7, 0.05, -12.6), size = Vector2.new(5, 2) })
	table.insert(out.Glass, { cf = diner * CF(9.4, 0.05, -8), size = Vector2.new(2, 4) })
	for _, p in { V3(0, 0, -5), V3(0, 0, 9.5) } do
		Kit.node(out, "Motel", diner * p)
	end

	-- The pool: never drained, gone to green scum. A diving board, a ladder, two loungers.
	local pcf = P.cf(16, -14, 0)
	for _, r in { { 0, -9, 25.2, 1.2 }, { 0, 9, 25.2, 1.2 }, { -12, 0, 1.2, 18 }, { 12, 0, 1.2, 18 } } do
		local c = pcf * CF(r[1], 0, r[2])
		local g = gw(c.Position)
		Kit.part(m, V3(r[3], 1.2, r[4]), CF(c.Position.X, g + 0.1, c.Position.Z) * P.rot, RC.Ash, M.Concrete, {
			Name = "PoolCoping",
		})
	end
	Kit.part(m, V3(22.8, 0.4, 16.8), pcf * CF(0, 0.2, 0), RC.Algae, M.SmoothPlastic, {
		Name = "PoolScum",
		Transparency = 0.1,
		Reflectance = 0.05,
		CanCollide = false,
	})
	for _, s in { -1, 1 } do
		Kit.rod(
			m,
			(pcf * CF(9 + s * 0.9, 0.5, -8.6)).Position,
			(pcf * CF(9 + s * 0.9, 3.4, -9.4)).Position,
			0.2,
			C.Chrome,
			M.Metal,
			{
				CanCollide = false,
			}
		)
	end
	Kit.part(m, V3(1.8, 1.4, 2), pcf * CF(-6, 0.7, 10.2), RC.Ash, M.Concrete)
	Kit.part(m, V3(1.6, 0.3, 7), pcf * CF(-6, 1.55, 7.6), C.Trim, M.SmoothPlastic, { Name = "DivingBoard" })
	for _, lx in { 2, 8 } do
		Kit.part(m, V3(2.2, 0.5, 6), P.cf(16 + lx, -26, 0.2), C.Trim, M.Fabric, { Name = "Lounger" })
	end

	-- The dead neon sign by the road.
	local s1, s2 = P.g(42, -34), P.g(42, -24)
	local top = math.max(s1.Y, s2.Y) + 20
	for _, sp in { s1, s2 } do
		local h = top - (sp.Y - 1)
		Kit.part(
			m,
			V3(0.9, h, 0.9),
			CF(sp.X, (top + sp.Y - 1) / 2, sp.Z) * P.rot,
			C.Steel,
			M.Metal,
			{ Name = "SignPole" }
		)
	end
	local mid = (s1 + s2) / 2
	local signRot = P.rot * ANG(0, RAD(90), 0)
	local neon =
		Kit.part(m, V3(12, 5, 1.2), CF(mid.X, top - 3.5, mid.Z) * signRot, RC.Cream, M.Metal, { Name = "NeonSign" })
	local font = { TextColor3 = RC.Neon, Font = Enum.Font.SourceSansBold }
	Kit.label(neon, "STARLITE MOTEL", font)
	Kit.label(neon, "STARLITE MOTEL", { TextColor3 = font.TextColor3, Font = font.Font, Face = Enum.NormalId.Back })
	local vacancy =
		Kit.part(m, V3(1, 1.6, 10), CF(mid.X, top - 7.4, mid.Z) * P.rot, RC.Burnt, M.Metal, { Name = "Vacancy" })
	Kit.label(vacancy, "VACANCY", { TextColor3 = RC.Neon, Face = Enum.NormalId.Left })
	Kit.label(vacancy, "VACANCY", { TextColor3 = RC.Neon, Face = Enum.NormalId.Right })
	Kit.ball(m, V3(mid.X, top - 0.2, mid.Z), 2.4, Color3.fromRGB(150, 140, 96), M.Glass, { CanCollide = false })

	-- The missing counselors' car, still parked outside room 2.
	local counselors = car(m, "OldCar", P.cf(-14, -24, 0, 8), RC.Teal)
	Kit.searchable(out, counselors, "Glovebox", "Motel")

	for _, n in { { 0, -28 }, { 16, -27 } } do
		Kit.node(out, "Motel", P.g(n[1], n[2]))
	end
	out.Spots.Check_Motel = checkpoint(ROADS.Route9, st.pos, 16)
	Kit.footprint(out, st.pos, 56)
end

-- 3. The fire tower --------------------------------------------------------------------------------

local function tower(root: Instance, out)
	local st = S.Tower
	local m = Kit.model("FireTower", root)
	local spurEnd = ROADS.TowerSpur.points[#ROADS.TowerSpur.points]
	local face = (spurEnd - st.pos).Unit
	local tf, lo = site(st.pos.X, st.pos.Y, face, 20, 20, 0.3)
	foundation(m, tf, 20, 20, lo, C.Concrete, M.Concrete)
	local R = 52 / 6 -- each switchback flight climbs this far
	local CAB = 52

	-- Legs, braces.
	for _, c in { { -8.6, -8.6 }, { 8.6, -8.6 }, { -8.6, 8.6 }, { 8.6, 8.6 } } do
		Kit.part(m, V3(1.2, 60.5, 1.2), tf * CF(c[1], 29.75, c[2]), C.LogDark, M.Wood, { Name = "Leg" })
	end
	local levels = { 0, 13, 26, 39, CAB }
	local faces = {
		{ V3(-8.6, 0, -8.6), V3(8.6, 0, -8.6), true },
		{ V3(-8.6, 0, 8.6), V3(8.6, 0, 8.6), false },
		{ V3(-8.6, 0, -8.6), V3(-8.6, 0, 8.6), false },
		{ V3(8.6, 0, -8.6), V3(8.6, 0, 8.6), false },
	}
	for _, f in faces do
		for b = 1, #levels - 1 do
			if not (f[3] and b == 1) then -- the way in, under the first flight
				local y0, y1 = levels[b], levels[b + 1]
				Kit.beam(m, tf * (f[1] + V3(0, y0, 0)), tf * (f[2] + V3(0, y1, 0)), 0.4, 0.4, C.LogDark, M.Wood)
				Kit.beam(m, tf * (f[2] + V3(0, y0, 0)), tf * (f[1] + V3(0, y1, 0)), 0.4, 0.4, C.LogDark, M.Wood)
			end
		end
	end

	-- Six flights, alternating lanes, with landings at the ends.
	for k = 0, 5 do
		local even = k % 2 == 0
		local x = if even then -4.5 else 4.5
		local z0, z1 = if even then -5 else 5, if even then 5 else -5
		Kit.stairs(m, tf, V3(x, k * R, z0), V3(x, (k + 1) * R, z1), 5, C.Plank, M.WoodPlanks)
		Kit.rod(
			m,
			tf * V3(x + (if even then -2.6 else 2.6), k * R + 3.4, z0),
			tf * V3(x + (if even then -2.6 else 2.6), (k + 1) * R + 3.4, z1),
			0.2,
			C.Log,
			M.Wood,
			{ CanCollide = false, Name = "Handrail" }
		)
		local railX = x + (if even then -2.6 else 2.6)
		for _, e in { { k * R, z0 }, { (k + 1) * R, z1 } } do
			Kit.part(m, V3(0.3, 3.4, 0.3), tf * CF(railX, e[1] + 1.7, e[2]), C.Log, M.Wood, {
				CanCollide = false,
				Name = "Baluster",
			})
		end
		if k < 5 then
			if even then
				Kit.slab(m, tf, -8, 5, 8, 8.6, (k + 1) * R, 0.6, C.PlankDark, M.WoodPlanks)
			else
				Kit.slab(m, tf, -8, -8.6, 8, -5, (k + 1) * R, 0.6, C.PlankDark, M.WoodPlanks)
			end
		end
	end

	-- The cab: floor (open over the last flight), glass all round, a hipped tin roof.
	Kit.slab(m, tf, -9.2, -9.2, 2, 9.2, CAB, 0.6, C.PlankDark, M.WoodPlanks)
	Kit.slab(m, tf, 7, -9.2, 9.2, 9.2, CAB, 0.6, C.PlankDark, M.WoodPlanks)
	Kit.slab(m, tf, 2, 5, 7, 9.2, CAB, 0.6, C.PlankDark, M.WoodPlanks)
	Kit.slab(m, tf, 2, -9.2, 7, -5, CAB, 0.6, C.PlankDark, M.WoodPlanks)
	local cab = tf * CF(0, CAB, 0)
	Kit.part(m, V3(0.3, 0.3, 10), cab * CF(2, 3.4, 0), C.Log, M.Wood, { Name = "HatchRail" })
	Kit.part(m, V3(5, 0.3, 0.3), cab * CF(4.5, 3.4, 5), C.Log, M.Wood, { Name = "HatchRail" })
	for _, p in { V3(2, 1.7, -4.9), V3(2, 1.7, 4.9), V3(7, 1.7, 5) } do
		Kit.part(m, V3(0.3, 3.4, 0.3), cab * CF(p), C.Log, M.Wood)
	end
	local v2 = Vector2.new
	for _, w in
		{
			{ v2(-9.2, -9.2), v2(9.2, -9.2) },
			{ v2(-9.2, 9.2), v2(9.2, 9.2) },
			{ v2(-9.2, -9.2), v2(-9.2, 9.2) },
			{ v2(9.2, -9.2), v2(9.2, 9.2) },
		}
	do
		Kit.wall(m, cab, w[1], w[2], {
			h = 8,
			t = 0.6,
			color = C.Siding,
			material = M.WoodPlanks,
			openings = { { at = 9.2, width = 14, bottom = 3.2, top = 7.2, glass = true } },
		})
	end
	Kit.gable(m, cab, 18.4, 18.4, 8, 3.5, 1.2, C.Tin, M.CorrodedMetal, C.Siding)

	-- The map table, the log, binoculars on the sill, a dead radio on the cupboard.
	local mapTable = Kit.table(m, cab * CF(-4.5, 0, 0), 6, 4.5, 3, C.Plank)
	Kit.searchable(out, mapTable, "Map table drawer", "Tower")
	local mapAt = (cab * CF(-4, 3.03, 0)).Position
	out.Parts.TowerMap = Kit.part(m, V3(4.4, 0.06, 3.4), CF(mapAt), C.Paper, M.SmoothPlastic, {
		Name = "TowerMap",
		CanCollide = false,
		CastShadow = false,
	})
	local log = Kit.paper(m, cab * CF(-6.8, 3.0, 1.3) * ANG(0, RAD(20), 0), 0.9, 1.1)
	Kit.note(out, log, "Lookout log", TOWERLOG, "Tower")
	local bino = Kit.part(m, V3(0.6, 0.45, 1), cab * CF(-8.6, 3.43, -3), RC.Burnt, M.Metal, {
		Name = "Binoculars",
		CanCollide = false,
	})
	for _, s in { -0.25, 0.25 } do
		Kit.deco(m, V3(0.3, 0.3, 0.5), cab * CF(-8.35, 3.45, -3 + s) * ANG(0, 0, RAD(90)), RC.Burnt, M.Metal, {
			Shape = CYL,
		})
	end
	out.Parts.Binoculars = bino
	local cupboard = Kit.part(m, V3(4, 3.2, 1.4), cab * CF(4.5, 1.6, 8.3), C.PlankDark, M.Wood, { Name = "Cupboard" })
	Kit.searchable(out, cupboard, "Cupboard", "Tower")
	Kit.part(m, V3(1.8, 1.1, 0.9), cab * CF(4.5, 3.75, 8.3), RC.Burnt, M.Metal, { Name = "Radio" })
	Kit.rod(m, cab * V3(5.2, 4.3, 8.3), cab * V3(5.6, 6.6, 8.3), 0.08, C.Chrome, M.Metal, { CanCollide = false })
	table.insert(out.Coins, cab * V3(-2, 0.1, 6))

	-- At the foot: the ranger's lockbox, the sign.
	local lockbox = Kit.part(m, V3(2.4, 1.6, 1.6), tf * CF(0, 0.8, -9), C.Steel, M.DiamondPlate, { Name = "Lockbox" })
	Kit.searchable(out, lockbox, "Ranger's lockbox", "Tower", { noise = 8 })
	local T = lot(tf)
	Kit.sign(m, T.cf(7, -15, 0), "LOOKOUT TOWER · NO ACCESS AFTER DARK", 8, 2.6, C.SignBrown, C.SignWhite, 3)

	out.Spots.TowerView = CFrame.lookAt((cab * CF(-6, 5.2, -4)).Position, Kit.W(-500, 15, 1140))
	Kit.indoors(out, "Tower", cab, -9.2, 0, -9.2, 9.2, 8, 9.2)
	for _, n in { { 0, -14 }, { 14, 0 }, { -14, 0 }, { 0, 14 } } do
		Kit.node(out, "Tower", T.g(n[1], n[2]))
	end
	Kit.node(out, "Tower", tf * V3(0, 2 * R, -6.8))
	Kit.node(out, "Tower", tf * V3(0, 4 * R, -6.8))
	Kit.node(out, "Tower", cab * V3(-4.5, 0, -6))
	Kit.node(out, "Tower", cab * V3(-6, 0, 6))
	local toward = (st.pos - spurEnd).Unit
	out.Spots.Check_Tower = heading(at(spurEnd.X, spurEnd.Y, 3), toward)
	Kit.footprint(out, st.pos, 22)
	Kit.footprint(out, spurEnd, 10)
end

-- 4. Mirror Lake RV campground -----------------------------------------------------------------------

local RV_STRIPES = { RC.Brown, RC.Teal, RC.Orange, C.Green }

local function motorhome(m: Instance, out, x: number, z: number, index: number): CFrame
	local v2 = Vector2.new
	local rv = site(x, z, Vector2.new(0, -1), 10, 24, 1.4)
	local stripe = RV_STRIPES[index]
	Kit.slab(m, rv, -5, -12, 5, 12, 0, 0.6, C.PlankDark, M.WoodPlanks)
	for _, c in { { -4, -10 }, { 4, -10 }, { -4, 10 }, { 4, 10 } } do
		local p = rv * V3(c[1], -0.6, c[2])
		local g = gw(p)
		Kit.part(m, V3(0.6, p.Y - g + 0.5, 0.6), CF(p.X, (p.Y + g - 0.5) / 2, p.Z), C.Iron, M.Metal, { Name = "Jack" })
	end
	for _, s in { -1, 1 } do
		local p = rv * V3(s * 4.7, 0, 1.5)
		local g = gw(p)
		Kit.part(m, V3(0.9, 2.6, 2.6), CF(p.X, g + 1.3, p.Z), RC.Burnt, M.Fabric, { Shape = CYL, Name = "Wheel" })
	end
	local function side(a: Vector2, b: Vector2, ops)
		Kit.wall(m, rv, a, b, { h = 9.8, t = 0.5, color = RC.Cream, material = M.Metal, openings = ops })
	end
	side(v2(-5, -12), v2(-5, 12), { { at = 6, width = 5, bottom = 3.5, top = 6.5, glass = true } })
	side(v2(5, -12), v2(5, 12), {
		{ at = 6, width = 5, bottom = 3.5, top = 6.5, glass = true },
		{ at = 17, width = 5.2, bottom = 0, top = 9.2 },
	})
	side(v2(-5, -12), v2(5, -12), { { at = 5, width = 7, bottom = 4, top = 7.6, glass = true } })
	side(v2(-5, 12), v2(5, 12), { { at = 5, width = 3, bottom = 4.5, top = 7, glass = true } })
	Kit.slab(m, rv, -5.3, -12.3, 5.3, 12.3, 10.3, 0.5, RC.Cream, M.Metal)
	for _, s in { -1, 1 } do
		Kit.deco(m, V3(0.1, 0.8, 23), rv * CF(s * 5.3, 4.6, 0), stripe, M.SmoothPlastic)
	end
	Kit.deco(m, V3(10.4, 0.8, 0.6), rv * CF(0, 0.2, -12.35), C.Chrome, M.Metal)
	local stepTop = rv.Position.Y - 0.8
	local doorG = gw(rv * V3(6.4, 0, 5))
	if stepTop > doorG + 0.3 then
		local h = stepTop - (doorG - 0.5)
		Kit.part(m, V3(2.2, h, 3.6), rv * CF(6.4, -0.8 - h / 2, 5), C.Iron, M.DiamondPlate, { Name = "Step" })
	end
	Kit.door(
		m,
		out,
		rv * CF(5, 0, 5) * ANG(0, RAD(-90), 0),
		5.2,
		9.2,
		"RV door",
		"RV",
		{ color = stripe, window = true }
	)
	-- The bunk at the back (hide under it).
	local bed = rv * CF(-0.6, 0, 9)
	for _, c in { { -3.5, -2.2 }, { 3.5, -2.2 }, { -3.5, 2.2 }, { 3.5, 2.2 } } do
		Kit.part(m, V3(0.4, 1.4, 0.4), bed * CF(c[1], 0.7, c[2]), C.PlankDark, M.Wood)
	end
	Kit.part(m, V3(7.6, 0.5, 5), bed * CF(0, 1.65, 0), C.PlankDark, M.Wood, { Name = "BedFrame" })
	Kit.part(m, V3(7.4, 0.8, 4.8), bed * CF(0, 2.3, 0), C.Mattress, M.Fabric, { Name = "Mattress" })
	Kit.deco(m, V3(1.3, 0.4, 3.6), bed * CF(-3, 2.9, 0), C.Paper, M.Fabric)
	Kit.hideUnder(m, bed, out, "Under the RV bunk")
	-- Dinette, kitchenette, an overhead cabinet.
	Kit.table(m, rv * CF(-2.2, 0, -6), 3.6, 3, 2.8, C.Plank)
	for _, bz in { -8.6, -3.4 } do
		Kit.part(m, V3(4, 1.7, 1.6), rv * CF(-2.2, 0.85, bz), stripe, M.Fabric, { Name = "Bench" })
	end
	local counter = Kit.part(m, V3(2, 3.2, 6), rv * CF(3.75, 1.6, -5.5), C.Plank, M.Wood, { Name = "Kitchenette" })
	Kit.searchable(out, counter, "Cupboard", "RV")
	local cabinet = Kit.part(m, V3(1.3, 2, 6), rv * CF(-4.1, 7.6, 1), C.Plank, M.Wood, { Name = "Cabinet" })
	Kit.searchable(out, cabinet, "Cabinet", "RV", { sound = "DoorCreak" })
	Kit.indoors(out, "RV", rv, -5, 0, -12, 5, 9.8, 12)
	return rv
end

local function rvPark(root: Instance, out)
	local st = S.RV
	local m = Kit.model("RVCampground", root)
	local f0 = Kit.frame(st.pos.X, 0, st.pos.Y, st.face)
	local P = lot(f0)
	local sites = { -60, -25, 15, 50 }
	local rvs = {}
	for i, sx in sites do
		local q = P.q(sx, 12)
		rvs[i] = motorhome(m, out, q.X, q.Y, i)
		local top = picnic(m, P.cf(sx + 12, -6, 0))
		if i == 2 then
			-- Somebody lit the lantern again. The radio's still tuned to nothing.
			local lcf = CF(top.Position + V3(1.4, 0.5, 0))
			local light = Kit.lamp(m, lcf, C.Flame, 18, 1.1, {
				flicker = 0.25,
				size = V3(0.5, 0.7, 0.5),
				round = false,
				name = "Lantern",
			})
			Kit.deco(m, V3(0.7, 0.15, 0.7), lcf * CF(0, -0.42, 0), C.Iron, M.Metal)
			Kit.deco(m, V3(0.6, 0.15, 0.6), lcf * CF(0, 0.42, 0), C.Iron, M.Metal)
			out.Parts.Lantern = light.Parent
			out.Spots.RVLantern = lcf
			local radio = Kit.part(
				m,
				V3(1.8, 1, 0.6),
				CF(top.Position + V3(-1.5, 0.65, 0.3)) * P.rot,
				RC.Burnt,
				M.SmoothPlastic,
				{
					Name = "Radio",
				}
			)
			out.Parts.RVRadio = radio
			local chair = Kit.store("CampChair", m, P.cf(sx + 7, -10, 0.05, 160))
			if chair then
				LooseProps.loosen(chair) -- (out of the dark, you kick it over)
			else
				Kit.part(m, V3(2.4, 2.6, 2.2), P.cf(sx + 7, -10, 1.3), RC.Teal, M.Fabric)
			end
			local _, cool = Kit.store("Cooler", m, P.cf(sx + 16, -10.5, 0, 10))
			if not cool then
				cool = Kit.part(
					m,
					V3(3, 1.3, 1.5),
					P.cf(sx + 16, -10.5, 0.65),
					C.Trim,
					M.SmoothPlastic,
					{ Name = "Cooler" }
				)
			end
			Kit.searchable(out, cool :: BasePart, "Cooler", "RV")
			local note = Kit.paper(m, rvs[i] * CF(-2.6, 2.8, -6.2) * ANG(0, RAD(15), 0), 0.9, 1.2)
			Kit.note(out, note, "Dinette note", RVNOTE, "RV")
			Kit.node(out, "RV", rvs[i] * V3(0, 0, -1))
		end
		Kit.node(out, "RV", P.g(sx, -10))
	end
	-- Fire rings.
	for _, fx in { -42, -5, 32 } do
		local c = P.g(fx, -22)
		for k = 0, 5 do
			local a = k / 6 * math.pi * 2
			Kit.ball(
				m,
				c + V3(math.cos(a) * 1.8, 0.3, math.sin(a) * 1.8),
				1.3,
				RC.Rock,
				M.Slate,
				{ Name = "RingStone" }
			)
		end
		Kit.disc(m, c + V3(0, 0.05, 0), 3, 0.2, RC.Burnt, M.Sand, { CanCollide = false })
	end
	-- The camp host's booth by the entrance.
	local bq = P.q(74, -28)
	local booth, blo = site(bq.X, bq.Y, st.face, 8, 8, 0.4)
	foundation(m, booth, 8.6, 8.6, blo, C.Concrete, M.Concrete)
	local v2 = Vector2.new
	local function bwall(a: Vector2, b: Vector2, ops)
		Kit.wall(m, booth, a, b, { h = 10, t = 0.5, color = C.Siding, material = M.WoodPlanks, openings = ops })
	end
	bwall(v2(-4, -4), v2(4, -4), { { at = 4, width = 5, bottom = 0, top = 9.2 } })
	bwall(v2(-4, -4), v2(-4, 4), { { at = 4, width = 3, bottom = 3.5, top = 6.5, glass = true } })
	bwall(v2(4, -4), v2(4, 4))
	bwall(v2(-4, 4), v2(4, 4))
	Kit.slab(m, booth, -4.6, -4.6, 4.6, 4.6, 10.4, 0.4, C.Tin, M.CorrodedMetal)
	Kit.door(m, out, booth * CF(0, 0, -4), 5, 9.2, "Host booth", "RV", { color = C.Green })
	local hostDesk = Kit.part(m, V3(6, 3.2, 1.6), booth * CF(0, 1.6, 2.7), C.PlankDark, M.Wood, { Name = "HostDesk" })
	Kit.searchable(out, hostDesk, "Host booth drawer", "RV")
	Kit.indoors(out, "RV", booth, -4, 0, -4, 4, 10, 4)
	Kit.node(out, "RV", P.g(74, -16))
	-- A tent nobody came back to, another flattened.
	local _, tent = Kit.store("Tent", m, P.cf(-78, -20, 0, 15))
	if not tent then
		local tcf = P.cf(-78, -20, 0, 15)
		for _, s in { -1, 1 } do
			Kit.part(m, V3(0.2, 6, 9), tcf * CF(s * 1.9, 2.3, 0) * ANG(0, 0, RAD(s * -28)), C.Canvas, M.Fabric)
		end
		tent = Kit.part(m, V3(4, 0.2, 9), tcf * CF(0, 0.1, 0), C.Canvas, M.Fabric, { Name = "TentFloor" })
	end
	Kit.searchable(out, tent :: BasePart, "Tent", "RV", { time = 1.6 })
	local _, flat = Kit.store("CollapsedTent", m, P.cf(62, 26, 0, -30))
	if flat then
		Kit.searchable(out, flat, "Collapsed tent", "RV", { time = 1.6 })
	end
	-- The outhouse.
	table.insert(out.Hides, MapHides.outhouse(m, P.cf(-80, 30, 0)))
	Kit.node(out, "RV", P.g(-80, 18))
	Kit.node(out, "RV", P.g(0, 30))

	-- The boat ramp: concrete laid down the shore and on into Mirror Lake (drive in!).
	local ramp = S.BoatRamp
	local x = ramp.a.X
	local zTop = ramp.a.Y - 5
	local steps = 11
	local prev: Vector3? = nil
	for k = 0, steps do
		local z = zTop + (ramp.b.Y - zTop) * k / steps
		local g = gy(x, z)
		if g < -5 then
			break
		end
		local p = Kit.W(x, g - 0.25, z)
		if prev then
			Kit.beam(m, prev, p, 12, 1, C.Concrete, M.Concrete, { Name = "BoatRamp" })
		end
		prev = p
	end
	signAt(
		m,
		Vector2.new(x - 12, zTop - 1),
		Vector2.new(0, 1),
		"BOAT LAUNCH · NO LIFEGUARD ON DUTY",
		8,
		2.4,
		C.SignBrown,
		C.SignWhite,
		2.6
	)
	Kit.node(out, "RV", at(x, zTop))

	out.Spots.Check_RV = checkpoint(ROADS.TowerRoad, st.pos, 12)
	for _, fx in { -60, -15, 30, 70 } do
		Kit.footprint(out, P.q(fx, 0), 42)
	end
	Kit.footprint(out, Vector2.new(x, (zTop + ramp.b.Y) / 2), 12)
end

-- 5. The washed-out Route 9 bridge, and the camp's old arch across the creek -------------------------

local function washedBridge(root: Instance, out)
	local st = S.WashedBridge
	local m = Kit.model("WashedOutBridge", root)
	local a, b = st.a, st.b
	local dir = (b - a).Unit
	local len = (b - a).Magnitude
	local rt = rightOf(dir)
	local rot = facing(dir)
	local function pt(t: number, off: number?): Vector2
		return a + dir * t + rt * (off or 0)
	end
	local function ground(t: number, off: number?): number
		local q = pt(t, off)
		return gy(q.X, q.Y)
	end
	local function W(t: number, y: number, off: number?): Vector3
		local q = pt(t, off)
		return Kit.W(q.X, y, q.Y)
	end
	local function cfAt(t: number, y: number, off: number?): CFrame
		return CF(W(t, y, off)) * rot
	end
	local yd = math.max(gy(a.X, a.Y), gy(b.X, b.Y)) + 0.6

	-- Abutments in the banks.
	for _, span in { { -3, 9 }, { len - 9, len + 3 } } do
		local bottom = math.min(ground(span[1] + 2), ground((span[1] + span[2]) / 2), ground(span[2] - 1)) - 2.5
		local top = yd - 1.4
		Kit.part(
			m,
			V3(24, top - bottom, span[2] - span[1]),
			cfAt((span[1] + span[2]) / 2, (top + bottom) / 2),
			C.Concrete,
			M.Concrete,
			{
				Name = "Abutment",
			}
		)
	end
	-- Two piers in the water, the spans either side, the middle one gone.
	for _, t in { 24, 47 } do
		local bed = ground(t)
		local top = yd - 1.9
		Kit.part(m, V3(18, top - (bed - 1), 3), cfAt(t, (top + bed - 1) / 2), C.Concrete, M.Concrete, { Name = "Pier" })
		Kit.part(m, V3(22, 1, 4), cfAt(t, yd - 1.9), C.Concrete, M.Concrete, { Name = "PierCap" })
	end
	for _, span in { { -0.5, 24.5 }, { 46.5, len + 0.5 } } do
		local tc, sl = (span[1] + span[2]) / 2, span[2] - span[1]
		Kit.part(m, V3(22, 1.4, sl), cfAt(tc, yd - 0.7), C.Concrete, M.Concrete, { Name = "Deck" })
		for _, s in { -1, 1 } do
			Kit.part(m, V3(0.8, 2.8, sl), cfAt(tc, yd + 1.4, s * 10.6), C.Concrete, M.Concrete, { Name = "Parapet" })
		end
	end
	local bed45 = ground(45.5, -1.5)
	Kit.beam(m, W(25.2, yd - 4.5), W(45.5, bed45 + 0.5, -1.5), 21, 1.4, C.Concrete, M.Concrete, { Name = "FallenSpan" })
	local rng = Random.new(944)
	for k = -3, 3, 2 do
		Kit.rod(
			m,
			W(24.4, yd - 0.7, k * 2.6),
			W(26.4, yd - 0.7 + rng:NextNumber(-1.2, 0.8), k * 2.6 + rng:NextNumber(-0.5, 0.5)),
			0.15,
			C.Rust,
			M.Metal,
			{
				CanCollide = false,
				Name = "Rebar",
			}
		)
	end
	Kit.beam(m, W(31, ground(31, 9) + 0.6, 9), W(40, ground(40, 11) + 1, 11), 0.8, 2.8, C.Concrete, M.Concrete, {
		Name = "ParapetChunk",
	})
	local bend = W(29, yd - 2.5, 12.2)
	Kit.beam(m, W(24.5, yd + 2.2, 10.9), bend, 0.3, 1, C.Steel, M.Metal, { Name = "TwistedRail" })
	Kit.beam(m, bend, W(31.5, ground(31.5, 11.5) + 0.3, 11.5), 0.3, 1, C.Steel, M.Metal, { Name = "TwistedRail" })

	-- Barricades across the east approach, the BRIDGE OUT sign and the county's notice.
	for _, off in { -8.4, -2.8, 2.8, 8.4 } do
		local g = ground(-16, off)
		local board =
			Kit.part(m, V3(6.6, 1, 0.3), cfAt(-16, g + 2.6, off) * ANG(0, math.pi, 0), C.SunOrange, M.SmoothPlastic, {
				Name = "Barricade",
			})
		Kit.label(board, "ROAD CLOSED", { TextColor3 = C.Iron, Font = Enum.Font.SourceSansBold })
		Kit.label(
			board,
			"ROAD CLOSED",
			{ TextColor3 = C.Iron, Font = Enum.Font.SourceSansBold, Face = Enum.NormalId.Back }
		)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				Kit.part(
					m,
					V3(0.3, 3, 0.3),
					cfAt(-16 + sz * 0.45, g + 1.25, off + sx * 2.8) * ANG(sz * RAD(12), 0, 0),
					C.Trim,
					M.Wood
				)
			end
		end
	end
	local signCf = CF(W(-21, ground(-21))) * facing(-dir)
	local board = Kit.sign(m, signCf, "BRIDGE OUT", 10, 3, C.SunOrange, C.Iron, 3)
	local notice = Kit.part(m, V3(1.1, 1.4, 0.05), board.CFrame * CF(3.7, -0.3, -0.18), C.Paper, M.SmoothPlastic, {
		Name = "Note",
		CanCollide = false,
		CastShadow = false,
	})
	Kit.note(out, notice, "County notice", NOTICE, "Road")

	-- On the far bank, over the camp's old front road: the welcome arch.
	local front = ROADS.FrontRoad.points
	local fd = (front[2] - front[1]).Unit
	local c = front[1] + fd * 36
	local pr = rightOf(fd)
	local postA, postB = c + pr * 12.5, c - pr * 12.5
	local ga, gb = gy(postA.X, postA.Y), gy(postB.X, postB.Y)
	local beamY = math.max(ga, gb) + 16.5
	for _, pp in { { postA, ga }, { postB, gb } } do
		upright(m, Kit.W(pp[1].X, pp[2] - 1, pp[1].Y), beamY + 2 - pp[2], 2, C.Log, M.Wood, { Name = "ArchPost" })
	end
	Kit.rod(
		m,
		Kit.W(postA.X, beamY, postA.Y),
		Kit.W(postB.X, beamY, postB.Y),
		1.8,
		C.Log,
		M.Wood,
		{ Name = "ArchBeam" }
	)
	local faceRot = facing(-fd)
	local mid = Kit.W(c.X, beamY - 3.4, c.Y)
	local arch = Kit.part(m, V3(16, 3.6, 0.5), CF(mid) * faceRot, C.SignBrown, M.Wood, { Name = "ArchSign" })
	Kit.label(arch, "CAMP SUNDOWN", { TextColor3 = RC.SunFaded })
	Kit.label(arch, "COME BACK SOON, CAMPERS!", { TextColor3 = RC.SunFaded, Face = Enum.NormalId.Back })
	local xAxis = (CF(mid) * faceRot).RightVector
	for _, s in { -6, 6 } do
		upright(m, mid + xAxis * s + V3(0, 1.7, 0), beamY - mid.Y - 1.7, 0.2, C.Iron, M.Metal, {
			CanCollide = false,
			Name = "Chain",
		})
	end
	local sunAt = Kit.W(c.X, beamY + 3.2, c.Y)
	Kit.part(m, V3(0.5, 6, 6), CF(sunAt) * faceRot * ANG(0, RAD(90), 0), RC.SunFaded, M.Wood, {
		Shape = CYL,
		Name = "ArchSun",
	})
	for k = 0, 6 do
		local ang = RAD(k * 30)
		local p = sunAt + xAxis * math.cos(ang) * 3.85 + Vector3.yAxis * math.sin(ang) * 3.85
		Kit.deco(m, V3(0.6, 1.8, 0.4), CF(p) * faceRot * ANG(0, 0, ang - math.pi / 2), RC.RayFaded, M.Wood)
	end
	local view = W(-12, ground(-12) + 5.5)
	out.Spots.BridgeView = CFrame.lookAt(view, mid)
	Kit.footprint(out, c, 14)
	Kit.footprint(out, a, 12)
	Kit.footprint(out, b, 12)
end

-- 6. The timber trestle on the logging road (driveable) --------------------------------------------

local function timberBridge(root: Instance, out)
	local st = S.TimberBridge
	local m = Kit.model("TimberBridge", root)
	local a, b = st.a, st.b
	local dir = (b - a).Unit
	local len = (b - a).Magnitude
	local rt = rightOf(dir)
	local rot = facing(dir)
	local function pt(t: number, off: number?): Vector2
		return a + dir * t + rt * (off or 0)
	end
	local function ground(t: number, off: number?): number
		local q = pt(t, off)
		return gy(q.X, q.Y)
	end
	local function W(t: number, y: number, off: number?): Vector3
		local q = pt(t, off)
		return Kit.W(q.X, y, q.Y)
	end
	local function cfAt(t: number, y: number, off: number?): CFrame
		return CF(W(t, y, off)) * rot
	end
	local yd = math.max(ground(-5), ground(len + 5)) + 0.8

	Kit.part(m, V3(16, 1.2, len + 4), cfAt(len / 2, yd - 0.6), C.Plank, M.WoodPlanks, { Name = "Deck" })
	-- Approach ramps: the high edge against the deck end, the low edge buried in the road.
	for _, r in { { -10, -2, -1 }, { len + 2, len + 10, 1 } } do
		local yb = math.min(ground(r[1]), ground(r[2])) - 0.5
		local h = yd - yb
		local look = if r[3] < 0 then facing(-dir) else facing(dir)
		Kit.wedge(
			m,
			V3(16, h, 8),
			CF(W((r[1] + r[2]) / 2, yb + h / 2)) * look,
			C.Plank,
			M.WoodPlanks,
			{ Name = "Ramp" }
		)
	end
	-- Cribbing under each end.
	for _, span in { { -2, 10 }, { len - 10, len + 2 } } do
		local bottom = math.min(ground(span[1]), ground((span[1] + span[2]) / 2), ground(span[2])) - 2
		local top = yd - 1.2
		if top > bottom then
			Kit.part(
				m,
				V3(16.5, top - bottom, span[2] - span[1]),
				cfAt((span[1] + span[2]) / 2, (top + bottom) / 2),
				C.LogDark,
				M.Wood,
				{
					Name = "Crib",
				}
			)
		end
	end
	-- Curbs, rail posts and top rails.
	for _, s in { -1, 1 } do
		Kit.part(m, V3(0.9, 0.8, len + 4), cfAt(len / 2, yd + 0.4, s * 7.55), C.LogDark, M.Wood, { Name = "Curb" })
		Kit.part(m, V3(0.5, 0.6, len + 4), cfAt(len / 2, yd + 2.9, s * 8.3), C.Log, M.Wood, { Name = "TopRail" })
		for k = 0, 8 do
			local t = -2 + (len + 4) * k / 8
			Kit.part(m, V3(0.6, 4.4, 0.6), cfAt(t, yd + 1, s * 8.3), C.LogDark, M.Wood, { Name = "RailPost" })
		end
	end
	-- Trestle bents down to the creek bed.
	for t = 14, len - 6, 14 do
		local top = yd - 2.2
		local beds = {}
		for i, off in { -6, 6 } do
			local bed = ground(t, off)
			beds[i] = bed
			if top > bed then
				Kit.part(m, V3(1.2, top - (bed - 1), 1.2), cfAt(t, (top + bed - 1) / 2, off), C.LogDark, M.Wood, {
					Name = "Bent",
				})
			end
		end
		Kit.part(m, V3(16, 1, 1.4), cfAt(t, yd - 1.7), C.LogDark, M.Wood, { Name = "Cap" })
		if top - beds[1] > 4 then
			Kit.beam(m, W(t, beds[1] + 2, -6), W(t, top - 1, 6), 0.6, 0.6, C.LogDark, M.Wood, { Name = "Brace" })
		end
	end
	local q = pt(-18, 14.5)
	signAt(m, q, -dir, "ONE LANE BRIDGE · 5 TON LIMIT", 9, 2.6, C.SignWhite, C.Iron, 3)
	Kit.footprint(out, a, 14)
	Kit.footprint(out, b, 14)
	Kit.footprint(out, q, 4)
end

-- 7. The staff gate in the West ridge gap --------------------------------------------------------

local function backGate(root: Instance, out)
	local g0 = S.BackGate.pos
	local _, d = nearest(ROADS.CampRoad.points, g0) -- heading into the camp
	local r = rightOf(d)
	local m = Kit.model("BackGateSite", root)
	local gate = Kit.model("BackGate", m)
	local y0 = gy(g0.X, g0.Y)
	local postL2, postR2 = g0 - r * 10.6, g0 + r * 10.6
	local postL = Kit.W(postL2.X, gy(postL2.X, postL2.Y), postL2.Y)
	local postR = Kit.W(postR2.X, gy(postR2.X, postR2.Y), postR2.Y)
	for _, p in { postL, postR } do
		upright(m, p - V3(0, 1.5, 0), 11.3, 1, C.Steel, M.Metal, { Name = "GatePost" })
		Kit.part(m, V3(2, 0.6, 2), CF(p + V3(0, 0.1, 0)), C.Concrete, M.Concrete)
	end
	local hingeL = heading(Kit.W(postL2.X, y0, postL2.Y), d)
	local hingeR = heading(Kit.W(postR2.X, y0, postR2.Y), d)
	local rails = { 0.8, 4.6, 8.4 }
	pipeLeaf(gate, "LeafL", hingeL, 1, 10.3, 8.6, rails, true, C.Steel)
	local leafR = pipeLeaf(gate, "LeafR", hingeR, -1, 10.3, 8.6, rails, true, C.Steel)
	-- The warning plate rides on the right leaf, facing whoever drives up the staff road.
	local plate =
		Kit.part(leafR, V3(7, 2.4, 0.2), hingeR * CF(-5.3, 5.6, 0.3) * ANG(0, math.pi, 0), C.SignWhite, M.Metal, {
			Name = "Plate",
		})
	Kit.label(
		plate,
		"CAMP SUNDOWN · STAFF ENTRANCE · KEEP OUT",
		{ TextColor3 = C.Red, Font = Enum.Font.SourceSansBold }
	)
	out.Parts.BackGate = gate
	out.Parts.BackGateChain = gateChain(gate, Kit.W(g0.X, y0 + 4.6, g0.Y), d, "BackGateChain")
	out.Spots.BackGateHingeL = hingeL
	out.Spots.BackGateHingeR = hingeR
	-- Fence from each post back to the rock either side of the gap.
	local ridge = L.Ridges.West
	local rx = ridge.a.X
	local north, south = math.max(ridge.gap[1], ridge.gap[2]), math.min(ridge.gap[1], ridge.gap[2])
	local nearN = if postR2.Y > postL2.Y then postR else postL
	local nearS = if nearN == postR then postL else postR
	chainFence(m, nearN, Vector2.new(rx - 10, north + 8), out)
	chainFence(m, nearS, Vector2.new(rx - 10, south - 8), out)
	Kit.footprint(out, g0, 14)
end

-- 8. The county road gate -----------------------------------------------------------------------

local function countyGate(root: Instance, out)
	local c0 = S.CountyGate.pos
	local _, d = nearest(ROADS.County.points, c0) -- heading out of the map
	local r = rightOf(d)
	local m = Kit.model("CountyGateSite", root)
	local gate = Kit.model("CountyGate", m)
	local y0 = gy(c0.X, c0.Y)
	local pL2, pR2 = c0 - r * 11.6, c0 + r * 11.6
	for _, p2 in { pL2, pR2 } do
		local p = Kit.W(p2.X, gy(p2.X, p2.Y), p2.Y)
		upright(m, p - V3(0, 1.5, 0), 7.7, 0.9, C.Rust, M.CorrodedMetal, { Name = "GatePost" })
	end
	local hingeL = heading(Kit.W(pL2.X, y0, pL2.Y), d)
	local hingeR = heading(Kit.W(pR2.X, y0, pR2.Y), d)
	local rails = { 0.9, 1.9, 2.9, 3.9, 4.9 }
	pipeLeaf(gate, "LeafL", hingeL, 1, 11.3, 5.2, rails, false, C.Rust)
	local leafR = pipeLeaf(gate, "LeafR", hingeR, -1, 11.3, 5.2, rails, false, C.Rust)
	local plate =
		Kit.part(leafR, V3(7.5, 1.8, 0.15), hingeR * CF(-5.8, 3.4, 0.3) * ANG(0, math.pi, 0), C.SignWhite, M.Metal, {
			Name = "Plate",
		})
	Kit.label(plate, "ROAD CLOSED · COUNTY RD 12", { TextColor3 = C.Red, Font = Enum.Font.SourceSansBold })
	out.Parts.CountyGate = gate
	out.Parts.CountyGateChain = gateChain(gate, Kit.W(c0.X, y0 + 2.9, c0.Y), d, "CountyGateChain")
	out.Spots.CountyGateHingeL = hingeL
	out.Spots.CountyGateHingeR = hingeR
	-- Guard rail out to each side, then a line of boulders into the trees.
	local rng = Random.new(1212)
	for _, s in { -1, 1 } do
		local posts = {}
		for k = 0, 3 do
			local q = c0 + r * s * (13 + k * 6)
			local p = Kit.W(q.X, gy(q.X, q.Y), q.Y)
			Kit.part(m, V3(0.6, 3.4, 0.6), CF(p + V3(0, 0.9, 0)), C.PlankDark, M.Wood, { Name = "RailPost" })
			table.insert(posts, p)
		end
		Kit.beam(
			m,
			posts[1] + V3(0, 2.1, 0),
			posts[#posts] + V3(0, 2.1, 0),
			0.3,
			1,
			C.Steel,
			M.Metal,
			{ Name = "GuardRail" }
		)
		for k = 0, 4 do
			local dia = rng:NextNumber(5.5, 8)
			local q = c0 + r * s * (33 + k * 5) + d * rng:NextNumber(-1.5, 1.5)
			Kit.ball(
				m,
				at(q.X, q.Y, dia * 0.3),
				dia,
				if k % 2 == 0 then RC.Rock else RC.RockDark,
				M.Slate,
				{ Name = "Boulder" }
			)
		end
	end
	local sq = c0 - d * 30 + r * 15
	signAt(m, sq, -d, "COUNTY RD 12 · SPRUCE FALLS 14", 8, 2.4, C.SignGreen, C.SignWhite, 3)
	Kit.footprint(out, c0, 16)
	Kit.footprint(out, sq, 4)
end

-- 9. Road blocks (Objectives keeps one, removes the other) -----------------------------------------

local function towerBlock(root: Instance, out)
	local pos = S.TowerBlock.pos
	local _, d = nearest(ROADS.TowerRoad.points, pos)
	local r = rightOf(d)
	local d3, r3 = flat3(d), flat3(r)
	local m = Kit.model("TowerBlock", root)
	local function gp(s: number, off: number, lift: number): Vector3
		local q = pos + r * s + d * off
		return at(q.X, q.Y, lift)
	end
	for _, sg in { { -40, -22, 5.6 }, { -22, -2, 5.2 }, { -2, 18, 4.6 }, { 18, 40, 3.2 } } do
		local dia = sg[3]
		Kit.rod(m, gp(sg[1], 0, dia / 2 - 0.6), gp(sg[2], 0, dia / 2 - 0.6), dia, C.LogDark, M.Wood, { Name = "Trunk" })
	end
	-- Torn out by the roots: the root plate stands up off the ground.
	local rb = gp(-44, 0, 4.4)
	Kit.ball(m, rb, 12, RC.Root, M.Ground, { Name = "RootBall" })
	for k = 1, 6 do
		local ang = k / 6 * math.pi * 2
		local v = (-r3 * 0.4 + d3 * math.cos(ang) + Vector3.yAxis * math.sin(ang)).Unit
		Kit.rod(m, rb + v * 4, rb + v * 8.5, 0.7, RC.Root, M.Wood, { CanCollide = false, Name = "Root" })
	end
	-- Branches, still green, along the crown end.
	for k = 1, 6 do
		local s = 8 + k * 5
		local sgn = if k % 2 == 0 then 1 else -1
		local base = gp(s, 0, if s < 18 then 1.7 else 1.0) -- on the trunk's axis
		local tip = base + d3 * sgn * 6 + V3(0, 3 + k % 3, 0) + r3 * 2
		Kit.rod(m, base, tip, 0.8, C.LogDark, M.Wood, { CanCollide = false, Name = "Branch" })
		Kit.ball(m, tip, 6.5, RC.Needles, M.Grass, { CanCollide = false, Name = "Needles" })
	end
	-- A snapped limb leaning on the trunk where the road is (no car climbs that).
	Kit.rod(m, gp(-3, 6, 0.8), gp(0, 0.8, 5), 1.8, C.LogDark, M.Wood, { Name = "Limb" })
	for s = -44, 40, 14 do
		Kit.footprint(out, pos + r * s, 7)
	end
	return m
end

local function cutoffBlock(root: Instance, out)
	local pos = S.CutoffBlock.pos
	local _, d = nearest(ROADS.Cutoff.points, pos)
	local r = rightOf(d)
	local m = Kit.model("CutoffBlock", root)
	local rng = Random.new(820)
	local function gp(s: number, off: number, lift: number): Vector3
		local q = pos + r * s + d * off
		return at(q.X, q.Y, lift)
	end
	-- Boulders strewn across the road and well into the trees both sides, big ones mid-road.
	local tops = {}
	for s = -40, 40, 6.5 do
		local dia = if math.abs(s) < 12 then rng:NextNumber(10, 13) else rng:NextNumber(6, 10)
		local off = rng:NextNumber(-3, 3)
		local p = gp(s, off, dia * 0.3)
		Kit.ball(m, p, dia, if rng:NextNumber() < 0.5 then RC.Rock else RC.RockDark, M.Slate, { Name = "Boulder" })
		if math.abs(s) < 14 then
			table.insert(tops, p + V3(0, dia * 0.42, 0))
		end
	end
	for _, p in tops do
		Kit.ball(m, p, rng:NextNumber(3.5, 5), RC.RockDark, M.Slate, { Name = "Boulder" })
	end
	-- The pine that came down with them.
	Kit.rod(m, gp(-38, 6, 1.6), gp(36, -4, 1.6), 4, C.LogDark, M.Wood, { Name = "Trunk" })
	for k = 1, 4 do
		local tip = gp(20 + k * 4, -4 + k % 2 * 4, 4 + k % 2)
		Kit.ball(m, tip, 6, RC.Needles, M.Grass, { CanCollide = false, Name = "Needles" })
	end
	-- Scree.
	for _ = 1, 10 do
		local s = rng:NextNumber(-30, 30)
		local dia = rng:NextNumber(1.2, 2.4)
		Kit.ball(
			m,
			gp(s, rng:NextNumber(-9, 9), dia * 0.25),
			dia,
			RC.Rock,
			M.Slate,
			{ CanCollide = false, Name = "Scree" }
		)
	end
	for s = -40, 40, 14 do
		Kit.footprint(out, pos + r * s, 8)
	end
	return m
end

-- 10. Dressing: abandoned cars, mileposts, signs, rails, the hunter's blind ----------------------------

local function hunterBlind(root: Instance, out)
	local road = ROADS.Logging
	local _, d, q = beside(road, 150, 1, 28)
	local toRoad = -rightOf(d)
	local m = Kit.model("HuntersBlind", root)
	local base = heading(at(q.X, q.Y), toRoad)
	local v2 = Vector2.new
	for _, c in { { -2.6, -2.6 }, { 2.6, -2.6 }, { -2.6, 2.6 }, { 2.6, 2.6 } } do
		local p = (base * CF(c[1], 0, c[2])).Position
		local g = gw(p)
		local h = base.Position.Y + 10 - (g - 0.5)
		Kit.part(
			m,
			V3(0.6, h, 0.6),
			CF(p.X, (base.Position.Y + 10 + g - 0.5) / 2, p.Z) * rotOf(base),
			C.LogDark,
			M.Wood
		)
	end
	local floor = base * CF(0, 10.25, 0)
	Kit.part(m, V3(6, 0.5, 6), floor, C.PlankDark, M.WoodPlanks, { Name = "BlindFloor" })
	local fl = floor * CF(0, 0.25, 0)
	local function bw(a: Vector2, b: Vector2, ops)
		Kit.wall(
			m,
			fl,
			a,
			b,
			{ h = 4.5, t = 0.4, color = RC.Needles:Lerp(C.LogDark, 0.4), material = M.WoodPlanks, openings = ops }
		)
	end
	bw(v2(-3, -3), v2(3, -3), { { at = 3, width = 5, bottom = 2.4, top = 3.6 } })
	bw(v2(-3, 3), v2(3, 3), { { at = 3, width = 2.4, bottom = 0, top = 4 } })
	bw(v2(-3, -3), v2(-3, 3))
	bw(v2(3, -3), v2(3, 3))
	Kit.slab(m, fl, -3.4, -3.4, 3.4, 3.4, 4.9, 0.4, C.Tin, M.CorrodedMetal)
	Kit.ladder(m, base * CF(0, 0, 4), 10.5)
	local body, lid, open = Kit.footlocker(m, fl * CF(-1, 0, -1.2), RC.Needles)
	Kit.searchable(out, body, "Hunter's footlocker", "Road", { lid = lid, lidOpen = open })
	-- Up in the blind is a hiding place: you crouch behind the front wall and watch the road
	-- through the slit.
	local hatch = Kit.part(m, V3(0.6, 0.6, 0.6), fl * CF(0, 1.5, 1.6), C.LogDark, M.SmoothPlastic, {
		Name = "HidePrompt",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	Kit.finishHide(
		m,
		hatch,
		"Hunter's blind",
		fl * CF(0, 3, 0.2),
		fl * CF(0, 3, 1.6),
		fl * CF(0.4, 3, -2.45),
		"DoorCreak",
		out
	)
	Kit.footprint(out, q, 8)
end

-- One hiding place out of doors at each stop you get out at (Map/Hides): round the back of the
-- buildings, on bare ground, off the roads. A stop with no room for one is skipped (reported).
local STOP_HIDES = {
	{ stop = "Gas", kinds = { "dumpster", "thicket" } },
	{ stop = "Motel", kinds = { "dumpster", "thicket" } },
	{ stop = "Tower", kinds = { "thicket", "hollowLog", "leanTo" } },
	{ stop = "RV", kinds = { "leanTo", "thicket", "hollowLog" } },
}

local function stopHides(root: Instance, out)
	local folder = Kit.folder("StopHides", root)
	local World = require(script.Parent.World)
	local placer = MapHides.placer({
		parent = folder,
		ground = function(x: number, z: number): number?
			return Kit.ground(x - O.X, z - O.Z).Y
		end,
		allowed = function(p: Vector3, r: number): boolean
			local lx, lz = p.X - O.X, p.Z - O.Z
			if math.abs(lx) > L.Half - 30 or math.abs(lz) > L.Half - 30 then
				return false
			end
			local kind, h = World.waterAt(lx, lz)
			if kind or h < L.Ground - 0.6 then
				return false
			end
			return World.roadNearest(lx, lz) > 5 + r
		end,
		scan = { root },
		gap = 16,
		onPlaced = function(_spot, floor: CFrame, kind: string)
			local f = MapHides.FOOT[kind]
			Kit.footprint(out, Kit.local2(floor.Position), math.max(f.w, f.d) / 2 + 3)
		end,
	})
	local made, missed = 0, {}
	for _, want in STOP_HIDES do
		local st = S[want.stop]
		if st and st.pos then
			local span = if st.size then math.max(st.size.X, st.size.Y) else 40
			local spot, why = placer.near(want.kinds, Kit.W(st.pos.X, 0, st.pos.Y), span * 0.35, span * 0.6 + 12)
			if spot then
				made += 1
				table.insert(out.Hides, spot)
			else
				table.insert(missed, want.stop .. ": " .. why)
			end
		end
	end
	print(
		string.format(
			"[Night4] %d outdoor hiding places at the stops%s",
			made,
			if #missed > 0 then " (no room at " .. table.concat(missed, ", ") .. ")" else ""
		)
	)
end

local function dressing(root: Instance, out)
	local m = Kit.model("RoadDressing", root)
	local R9 = ROADS.Route9

	-- Abandoned cars on the shoulders: everyone who came up this road and stopped.
	local cars = {
		{ ROADS.Route9, 520, 1, "OldCar", 14, RC.Brown },
		{ ROADS.Route9, 1650, -1, "WreckedCar", -8, RC.Burnt },
		{ ROADS.Route9, 2850, 1, "OldCar", 20, C.Green },
		{ ROADS.Logging, 220, 1, "OldCar", -16, RC.Cream },
		{ ROADS.TowerRoad, 520, -1, "WreckedCar", 6, RC.Burnt },
		{ ROADS.Cutoff, 700, 1, "WreckedCar", -12, RC.Rust },
		{ ROADS.CampRoad, 450, -1, "OldCar", 10, RC.Teal },
		{ ROADS.County, 180, 1, "WreckedCar", 18, RC.Burnt },
	}
	for _, spec in cars do
		local road = spec[1]
		local p, d, q = beside(road, spec[2], spec[3], road.half + 5)
		local cf = heading(p, d) * ANG(0, RAD(spec[5]), 0)
		local main = car(m, spec[4], cf, spec[6])
		Kit.searchable(out, main, "Glovebox", "Road")
		Kit.footprint(out, q, 9)
	end

	-- Mileposts down Route 9, counting down to the camp.
	local total = polyLength(R9.points)
	local n = 8
	local s = 300
	while s < total - 160 and n > 0 do
		local p, d, q = beside(R9, s, 1, R9.half + 3.5)
		local rot = facing(-d)
		Kit.part(m, V3(0.3, 4.2, 0.3), CF(p + V3(0, 1.5, 0)) * rot, C.Iron, M.Metal, { Name = "Milepost" })
		local plate = Kit.part(m, V3(1, 1.5, 0.12), CF(p + V3(0, 3.4, 0)) * rot * CF(0, 0, -0.2), C.SignGreen, M.Metal)
		Kit.label(plate, "MILE\n" .. n, { TextColor3 = C.SignWhite, Font = Enum.Font.SourceSansBold })
		Kit.footprint(out, q, 3)
		n -= 1
		s += 400
	end

	-- Signs.
	local function roadSign(
		road,
		at_: number,
		side: number,
		text: string,
		w: number,
		h: number,
		color: Color3?,
		ink: Color3?
	)
		-- It faces the traffic, so its width runs across: keep all of it off the road.
		local _, d, q = beside(road, at_, side, road.half + 2 + w / 2)
		Kit.footprint(out, q, 5)
		return signAt(m, q, -d, text, w, h, color, ink, 3)
	end
	local _, _, sStart = nearest(R9.points, S.Start.pos)
	roadSign(R9, sStart + 45, 1, "LAKE ROAD · CAMP SUNDOWN 9 MI", 11, 3, C.SignGreen, C.SignWhite)
	local _, _, sJunction = nearest(R9.points, S.JunctionA.pos)
	roadSign(R9, sJunction - 22, -1, "LOGGING RD · NO THRU TRAFFIC", 10, 3, C.SignBrown, C.SignWhite)
	local _, _, sMotel = nearest(R9.points, S.Motel.pos)
	roadSign(R9, sMotel + 110, 1, "BRIDGE OUT AHEAD · DETOUR: LOGGING RD AT JUNCTION A", 12, 3.6, C.SunOrange, C.Iron)
	roadSign(ROADS.CampRoad, 70, 1, "CAMP SUNDOWN · PRIVATE ROAD", 9, 2.6, C.SignBrown, RC.SunFaded)
	-- The notice board at Junction A, with the missing poster.
	local board = roadSign(R9, sJunction - 40, 1, "NOTICES", 6, 4, C.SignBrown, C.Paper)
	local papers = { { -1.6, 0.4, 0 }, { 0.1, -0.5, 8 }, { 1.7, 0.6, -6 } }
	for i, pp in papers do
		local paper = Kit.part(
			m,
			V3(1.2, 1.5, 0.05),
			board.CFrame * CF(pp[1], pp[2], -0.18) * ANG(0, 0, RAD(pp[3])),
			C.Paper,
			M.SmoothPlastic,
			{
				Name = "Note",
				CanCollide = false,
				CastShadow = false,
			}
		)
		if i == 2 then
			Kit.note(out, paper, "MISSING", MISSING, "Road")
		end
	end

	-- Fingerposts at the forks.
	local fb = S.ForkB.pos
	local t1 = (ROADS.TowerRoad.points[2] - ROADS.TowerRoad.points[1]).Unit
	local t2 = (ROADS.Cutoff.points[2] - ROADS.Cutoff.points[1]).Unit
	fingerpost(m, fb + (t1 + t2).Unit * 26, {
		{ text = "FIRE TOWER · MIRROR LAKE", dir = t1 },
		{ text = "OLD CUTOFF RD", dir = t2 },
	})
	local fc = S.ForkC.pos
	local tc = (ROADS.CampRoad.points[2] - ROADS.CampRoad.points[1]).Unit
	local tk = (ROADS.County.points[2] - ROADS.County.points[1]).Unit
	fingerpost(m, fc + (tc + tk).Unit * 30, {
		{ text = "CAMP SUNDOWN", dir = tc },
		{ text = "COUNTY RD 12", dir = tk },
	})
	Kit.footprint(out, fb + (t1 + t2).Unit * 26, 5)
	Kit.footprint(out, fc + (tc + tk).Unit * 30, 5)

	-- Guard rails: along Mirror Lake (a gap at the boat ramp), the creek before the dead bridge,
	-- both approaches to the timber bridge.
	local TR = ROADS.TowerRoad
	local _, _, sLakeA = nearest(TR.points, Vector2.new(-830, 1450))
	local _, _, sLakeB = nearest(TR.points, Vector2.new(-1180, 1440))
	local _, _, sRamp = nearest(TR.points, S.BoatRamp.a)
	guardrail(m, TR, math.min(sLakeA, sLakeB), math.max(sLakeA, sLakeB), 1, { { sRamp - 14, sRamp + 14 } })
	guardrail(m, R9, total - 130, total - 26, -1)
	local LW = ROADS.LoggingWest
	guardrail(m, LW, 8, 56, 1)
	guardrail(m, LW, 8, 56, -1)
	local LG = ROADS.Logging
	local lgLen = polyLength(LG.points)
	guardrail(m, LG, lgLen - 56, lgLen - 8, 1)
	guardrail(m, LG, lgLen - 56, lgLen - 8, -1)

	hunterBlind(m, out)
end

-- Public ---------------------------------------------------------------------------------------------

local STEPS: { { any } } = {
	{ "gas station", gas },
	{ "motel", motel },
	{ "fire tower", tower },
	{ "RV campground", rvPark },
	{ "washed-out bridge", washedBridge },
	{ "timber bridge", timberBridge },
	{ "back gate", backGate },
	{ "county gate", countyGate },
	{ "dressing", dressing },
}

function Roadside.build(root: Instance, out)
	local folder = Kit.folder("Roadside", root)
	for _, step in STEPS do
		local ok, err = pcall(step[2], folder, out)
		if not ok then
			warn("[Night4] roadside " .. step[1] .. " failed: " .. tostring(err))
		end
	end
	local ok1, block1 = pcall(towerBlock, folder, out)
	if ok1 then
		out.Parts.TowerBlock = block1
	else
		warn("[Night4] roadside tower block failed: " .. tostring(block1))
	end
	local ok2, block2 = pcall(cutoffBlock, folder, out)
	if ok2 then
		out.Parts.CutoffBlock = block2
	else
		warn("[Night4] roadside cutoff block failed: " .. tostring(block2))
	end
	-- (Last: round the back of everything the stops have built.)
	local ok3, err3 = pcall(stopHides, folder, out)
	if not ok3 then
		warn("[Night4] roadside stop hides failed: " .. tostring(err3))
	end
end

return Roadside
