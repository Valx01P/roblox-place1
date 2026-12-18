-- ModuleScript → Server.Nights.Career.Neighborhood.Field
-- The field by the lay-by, filled (2026-12-14, the owner: "another thing, part of the map like
-- next to the truck, there's like a big empty field dude"). Layout's FIELD (x 420..700, z 40..320:
-- 280 × 280 of ploughed rows with nine bales and one fence along the road) and the bare lawn round
-- it (Layout's open ground, x 400..720, z -110..345, where the woods don't plant) read as a bare
-- plane from the truck. Neighborhood's FIELD_FILLED puts this on top of it; false, none of it.
--   • A farm track (painted: Field.ground) in from the road through the fence's gap, past the yard
--     and on across the field to a gap in the far hedge. The yard's ground is trodden bare.
--   • The yard, just inside the fence east of the track: a lean-to (leaning posts, a rusted tin
--     roof with one sheet slipped, board walls with a board gone; a stack of square bales, planks
--     and tyres in it, a ladder against it, a pitchfork left in a bale, a lamp under its eave),
--     sawn logs piled at its end with a chopping block, a hay trailer down on its drawbar with
--     two bales on, a stock tank, an old car (Neighborhood's oldCar: shot up and blown as any),
--     two runs of the field's own rail fence, one with a rail down; the gate hangs open on the
--     gap's post.
--   • Power poles in from the road to the lean-to and on down the track, the wires sagging.
--   • Bales left in two windrows east of the track; a scarecrow; a lone dead tree with the
--     field's stones at its foot; what's left of a fence along the west and south sides.
--   • A hedgerow down the far (south and east) sides: trees, bushes to hide in, brush, with gaps
--     (the track's, and one to walk through). A copse in the north-east corner. Brush, saplings
--     and a few trees along the verge between the road and the fence.
--   • North of the road, east of the lay-by: clumps of trees, brush, a log, rocks, so the woods
--     come down toward the road there too.
-- What it keeps off (ctx.blocked): the road and its shoulders, the lay-by and 14 studs round it
-- (the truck's ramp, the car, the way in and out) and then each thing's own margin, every lot
-- and plot (a shop or the station on the county road), base camp. The rock spots along the fence
-- (out.Rocks, z 44) stay clear, the west third of the field (the creatures' way to the houses)
-- gets nothing solid but the lone tree, and nothing closes the field in: creatures path without
-- jumping (AgentCanJump false). The field's own nine bales are moved off the track and out of
-- the yard (Field.baleSpot: the same draw, moved).
-- To a car (measured 2026-12-14, a sedan sent in at 40 studs/s): the bushes and the brush are
-- nothing (it went through at full hp); the fence runs and the gate go in the town's Field
-- folder as Post / Rail, so they are the field's fence to it (Career/Ram's isFence: a wall, no
-- wear: 100% left, as off the old fence); a bale, a pole, the lean-to, the trailer, the old car
-- and a tree's trunk are walls that cost it (65-76% left, an old bale 71%). The yard's folder is
-- "Farmyard", not "Yard": that name is a building's lot to Ram, whose little things give.
-- Dice: its own, from the town's seed (the same town, the same field); the town's stream isn't
-- drawn from, so everything else stands where it stood (seed 40227: the town's parts are the
-- old count plus the field's, to the part).
-- The ladder (LADDER_CLIMBS below): it stands against the roof's edge and is climbed, by players
-- only. Nothing of it is solid here on the server: its rails and rungs are trim as they always
-- were, and what's climbed is a truss each player's own screen stands in its place (client
-- Career/Ladders, from the part tagged LADDER_TAG). So to a creature, an officer, a resident and
-- a car it is what it was, nothing: no path changes, nobody walks into it, nobody climbs it.
-- The roof it leads to is the four tin sheets, solid as they always were (8 studs over the yard
-- along the back, 11.7 along the front): nothing here can break them (Career/Demolish takes
-- buildings, and the farm isn't one).
-- Loot (FIELD_LOOT below): the field is a place that holds loot, as a house is. Field.build hands
-- back its record (`out.Field`: id "Field", kind "Farm", its rooms "lean-to", "roof", "yard" and
-- "field", each spot marked with what it stands on); Career/Loot fills it after the houses, off
-- the same dice, and Career/LootPlaces' Farm rules say what suits each spot. Where the spots
-- are: fixed places on what's built here (a bale's top, the tyre, the tin, the trailer's deck),
-- and for the three on the ground (by the old car, the scarecrow, the lone tree) the first of a
-- few tries with nothing solid over it, so the same town has the same spots.

local CollectionService = game:GetService("CollectionService")

local GreenLooks = require(script.Parent.GreenLooks)
local Layout = require(script.Parent.Layout)
local Parts = require(script.Parent.Parts)
local Nature = require(script.Parent.Parent.Parent.Parent.Map.Nature)

local Field = {}

-- The lean-to's ladder is a real ladder (2026-12-16, the owner: "also the ladder in the scare crow
-- field has no collision"). true: it leans on the roof's edge instead of the plate under it, its
-- rails stand a little over the edge with no rung between them there, and a player climbs it
-- onto the roof and down again (the header has how, and why nobody else can).
-- false: today's ladder exactly: trim leaning on the front plate, walked through, its top under
-- the tin. (Either way the field's dice fall the same: nothing else in it moves. With it false
-- the roof is out of a plain jump's reach again, so FIELD_LOOT lays nothing up there: the
-- field's other nine spots, about $480.)
local LADDER_CLIMBS = true
local LADDER_TAG = "CareerLadder" -- (client Career/Ladders stands a truss where a part has it)
local LADDER_LEAN = 14 -- degrees off plumb (a ladder's one in four)
local LADDER_OVER = 2.6 -- studs its rails stand over the roof's edge
local LADDER_WIDE = 2 -- studs between its rails (a truss is 2 across)

-- Loot in the field (2026-12-16, the owner: "it'd be nice if there was some loot there as well
-- though", "instead of just an empty field"). true: a job lays a few farm things in the lean-to
-- (on the bales, on the tyre, on its floor), a cash box and maybe a tool up on its roof, and one
-- thing each on the hay trailer, by the old car, at the scarecrow's foot and at the lone tree's:
-- about what an ordinary home holds in all (Career/Loot's TIER.Farm, Career/LootPlaces' Farm
-- rules; `night career loot "audit Field"` counts it).
-- false: no loot in the field, as it was: Field.build hands back no record, and nothing else is
-- laid or counted differently.
local FIELD_LOOT = true

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco
local FIELD = Layout.FIELD
local inRect = Layout.inRect

export type Ctx = {
	O: Vector3, -- the town's origin: world = O + local
	seed: number, -- the town's
	fence: Instance, -- the town's Field folder (the fence runs)
	twine: boolean, -- (Neighborhood's BALE_TWINE)
	groundAt: (x: number, z: number) -> number,
	blocked: (x: number, z: number, margin: number) -> boolean,
	oldCar: (parent: Instance, cf: CFrame) -> (),
}

-- A place a job's loot can lie (FIELD_LOOT): which of the field's rooms it's in, what it stands
-- on (Career/LootPlaces' Farm rules go by both), and where: the thing's base centre, its front
-- -Z. `ground`: it's on the ground there (Field.build sets its height).
type Spot = { room: string, on: string, cf: CFrame, ground: boolean? }

local function V2(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- The track's middle line (local x, z), from the road's shoulder to the gap in the far hedge.
local TRACK = {
	V2(546, -8),
	V2(546, 40),
	V2(549, 74),
	V2(558, 108),
	V2(580, 150),
	V2(600, 210),
	V2(630, 268),
	V2(648, 328),
}
local TRACK_HALF = 4.5
local YARD: Layout.Rect = { x0 = 556, x1 = 622, z0 = 48, z1 = 108 }

local GREY_WOOD = Color3.fromRGB(104, 96, 86) -- boards and posts left out for years
local CREOSOTE = Color3.fromRGB(58, 46, 38)
local TIN = Color3.fromRGB(118, 121, 124)
local RUST = Color3.fromRGB(126, 82, 56)
local IRON = Color3.fromRGB(52, 50, 50)
local RUBBER = Color3.fromRGB(28, 28, 30)
local SACK = Color3.fromRGB(128, 108, 78)
local COAT = Color3.fromRGB(62, 52, 48)
local TWINE = Color3.fromRGB(92, 70, 40)

local function trackDist(x: number, z: number): number
	local d = math.huge
	local p = V2(x, z)
	for i = 1, #TRACK - 1 do
		d = math.min(d, Layout.segDist(p, TRACK[i], TRACK[i + 1]))
	end
	return d
end

-- The ground (before the parts: Neighborhood's terrain, after the field's rows): the track worn
-- to bare earth, the yard's ground trodden. `paint` is Neighborhood's (the top layer of soil,
-- voxel by voxel), `hash` its noise. Never the road or its shoulder (`paved`).
function Field.ground(
	paint: (number, number, number, number, (number, number, Enum.Material) -> Enum.Material?) -> (),
	hash: (number, number) -> number,
	paved: { [Enum.Material]: boolean }
)
	paint(530, -16, 668, 332, function(x, z, cur)
		if paved[cur] then
			return nil
		end
		local d = trackDist(x, z)
		if d <= TRACK_HALF then
			return if hash(x * 0.9, z * 1.1) < 0.86 then M.Ground else M.Mud
		end
		if inRect(YARD, x, z) then
			local h = hash(x * 1.3, z * 0.7)
			return if h < 0.5 then M.Ground elseif h < 0.6 then M.Mud else nil
		end
		-- (Grass left standing down both sides of it: the ploughed rows stop short of the track.)
		if d <= TRACK_HALF + 5 and inRect(FIELD, x, z) then
			return M.LeafyGrass
		end
		return nil
	end)
end

-- What stands out in the field at a fixed spot (local x, z, and how far a bale keeps off it):
-- the power poles, the scarecrow, the lone tree.
local LINE = {
	{ 537, -3, 0 },
	{ 536, 46, 8 },
	{ 566, 50, 62 },
	{ 573, 110, 14 },
	{ 592, 160, 20 },
	{ 611, 216, 22 },
	{ 639, 270, 24 },
}
local SCARECROW = V2(588, 228)
local LONE_TREE = V2(506, 152)

-- Where one of the field's own nine bales goes instead of (x, z), if that's on the track, in
-- the yard or on top of a pole, the scarecrow or the lone tree: the nearest clear spot to the
-- west of it (south of the yard). The town's dice aren't touched: the same draw, moved.
function Field.baleSpot(x: number, z: number): (number, number)
	for _ = 1, 8 do
		local hit = false
		if inRect(YARD, x, z, 8) then
			z, hit = YARD.z1 + 16, true
		end
		if trackDist(x, z) < TRACK_HALF + 7 then
			x, hit = x - 16, true
		end
		for _, p in LINE do
			if (V2(p[1], p[2]) - V2(x, z)).Magnitude < 8 then
				x, hit = x - 12, true
			end
		end
		for _, c in { SCARECROW, LONE_TREE } do
			if (c - V2(x, z)).Magnitude < 12 then
				x, hit = x - 16, true
			end
		end
		if not hit then
			break
		end
	end
	return math.clamp(x, FIELD.x0 + 10, FIELD.x1 - 10), z
end

-- Pieces ----------------------------------------------------------------------------------------------

local function wobble(rng: Random, deg: number): CFrame
	return CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * deg), 0, math.rad((rng:NextNumber() - 0.5) * deg))
end

-- A round bale lying on `at` (the ground), turned `yaw`: the field's own (a cylinder's axis is
-- its X, the bale's length), with its two bands of twine.
local function roundBale(parent: Instance, at: Vector3, yaw: number, rng: Random, twine: boolean, size: Vector3?)
	local s = size or Vector3.new(6, 5, 5)
	local bale = part(
		parent,
		s,
		CFrame.new(at + Vector3.new(0, s.Y / 2 - 0.2, 0)) * CFrame.Angles(0, yaw, 0),
		Parts.jitter(rng, C.Hay, 0.15),
		M.Grass,
		{ Name = "HayBale", Shape = Enum.PartType.Cylinder }
	)
	bale.CastShadow = true
	if twine then
		for _, dx in { -s.X / 4, s.X / 4 } do
			deco(
				parent,
				Vector3.new(0.14, s.Y + 0.08, s.Z + 0.08),
				bale.CFrame * CFrame.new(dx, 0, 0),
				TWINE,
				M.SmoothPlastic,
				{ Name = "Twine", Shape = Enum.PartType.Cylinder }
			)
		end
	end
	GreenLooks.bale(parent, bale) -- (its rolled ends, its wrap, the loose hay it lies in: "haybale")
	return bale
end

-- The lean-to's ladder, climbed (LADDER_CLIMBS): against the roof's edge at `eave` (a point on
-- the edge's top; `out`: level, straight away from the roof), its foot on the ground at height
-- `floor`. Its rails and rungs are trim (`shades`: their colours, the two rails then the rungs),
-- wide enough to step between where the rails stand over the edge. What's climbed is a truss, a
-- part every humanoid climbs by itself, on the keyboard, a gamepad's stick and a touch screen's
-- alike (a ladder of rungs is climbed only if their spacing and depth pass the humanoid's own
-- test, which a leaning ladder of thin rungs doesn't do reliably, and its solid rails would be
-- something for a car and a creature to meet). The truss isn't here: the part tagged LADDER_TAG
-- only says where it goes (its place and size), and client Career/Ladders stands one there on
-- each player's own screen: behind the rungs, its top a short step over the tin so the climb
-- ends on the roof, its foot in the ground. (2 across and an even number of studs long.)
local function ladder(m: Model, eave: Vector3, out: Vector3, floor: number, shades: { Color3 })
	local lean = math.rad(LADDER_LEAN)
	local up = (Vector3.yAxis * math.cos(lean) - out * math.sin(lean)).Unit
	local rest = eave + out * (0.15 / math.cos(lean) + 0.05) -- (the rails' middle line: their backs on the edge)
	local toEdge = (rest.Y - floor) / math.cos(lean) -- (along it, from the foot to the roof's edge)
	local reach = toEdge + LADDER_OVER
	local frame = CFrame.lookAt(rest - up * toEdge, rest) -- (at its foot: -Z up the ladder, +Y out from the roof)
	for i, x in { -LADDER_WIDE / 2, LADDER_WIDE / 2 } do
		deco(
			m,
			Vector3.new(0.22, 0.3, reach),
			frame * CFrame.new(x, 0, -reach / 2),
			shades[i],
			M.Wood,
			{ Name = "Ladder" }
		)
	end
	-- (Rungs up to the roof's edge and none over it: there you step between the rails.)
	for k = 1, math.floor((toEdge - 0.3) / 1.4) do
		deco(
			m,
			Vector3.new(LADDER_WIDE, 0.18, 0.18),
			frame * CFrame.new(0, 0, -k * 1.4),
			shades[3 + (k - 1) % (#shades - 2)],
			M.Wood,
			{ Name = "Rung" }
		)
	end
	local top = toEdge + 0.3
	local long = 2 * math.ceil((top + 0.5) / 2)
	local mark = deco(
		m,
		Vector3.new(2, long, 2),
		frame * CFrame.new(0, -0.95, long / 2 - top) * CFrame.Angles(-math.pi / 2, 0, 0),
		shades[1],
		M.Wood,
		{ Name = "LadderClimb", Transparency = 1 }
	)
	CollectionService:AddTag(mark, LADDER_TAG)
end

-- The lean-to: `frame` on the ground at its middle, its open front toward local +Z. Also where
-- loot can lie in it and on its roof.
local function leanTo(parent: Instance, frame: CFrame, rng: Random): (Model, { Spot })
	local m = Parts.model("LeanTo", parent)
	local spots: { Spot } = {}
	local facing = frame.Rotation * CFrame.Angles(0, math.pi, 0) -- (a thing's front to the open side)
	local L, D = 28, 15 -- long, deep
	local HF, HB = 10.4, 7.4 -- the eave at the open front, and at the back
	local function wood(k: number?): Color3
		return Parts.jitter(rng, GREY_WOOD, k or 0.22)
	end
	-- Five posts along the front and five along the back, none quite plumb.
	for i = 0, 4 do
		local x = -L / 2 + i * L / 4
		part(
			m,
			Vector3.new(0.7, HF + 0.6, 0.7),
			frame * CFrame.new(x, HF / 2 - 0.3, D / 2) * wobble(rng, 3),
			wood(),
			M.Wood,
			{ Name = "ShedPost" }
		)
		part(
			m,
			Vector3.new(0.6, HB + 0.6, 0.6),
			frame * CFrame.new(x, HB / 2 - 0.3, -D / 2) * wobble(rng, 3),
			wood(),
			M.Wood,
			{ Name = "ShedPost" }
		)
	end
	-- The plates along their tops, the rafters across (their ends show past the eave).
	part(m, Vector3.new(L + 1.2, 0.6, 0.5), frame * CFrame.new(0, HF, D / 2), wood(0.1), M.Wood, { Name = "Plate" })
	part(m, Vector3.new(L + 1.2, 0.5, 0.5), frame * CFrame.new(0, HB, -D / 2), wood(0.1), M.Wood, { Name = "Plate" })
	local rise = HF - HB
	local pitch = math.atan2(rise, D)
	local slope = math.sqrt(D * D + rise * rise)
	local mid = (HF + HB) / 2
	for i = 0, 4 do
		deco(
			m,
			Vector3.new(0.35, 0.55, slope + 2.6),
			frame * CFrame.new(-L / 2 + i * L / 4, mid + 0.52, 0) * CFrame.Angles(-pitch, 0, 0),
			wood(),
			M.Wood,
			{ Name = "Rafter" }
		)
	end
	-- The roof: four sheets of tin, each a shade of its own and none lying quite true; the third
	-- has slipped down the slope and sits askew.
	-- (Stood on, 2026-12-16: every sheet is solid and stays so. Each laps the next by 0.6, which
	-- is more than the slipped one's skew opens: measured from above, no crack between two sheets
	-- is a tenth of a stud wide. The notch the slipped sheet leaves is at the front edge, over the
	-- plate: stepping into it is stepping off the roof's edge, in plain sight.)
	local sheets: { Part } = {}
	for i = 0, 3 do
		local slipped = i == 2
		local rusty = i == 1 or slipped
		sheets[i + 1] = part(
			m,
			Vector3.new(L / 4 + 0.6, 0.16, slope + 2.8),
			frame
				* CFrame.new(-L / 2 + (i + 0.5) * L / 4, mid + 0.9 + (i % 2) * 0.08, 0)
				* CFrame.Angles(
					-pitch + math.rad((rng:NextNumber() - 0.5) * 1.6),
					math.rad(if slipped then 4 else (rng:NextNumber() - 0.5) * 1.6),
					0
				)
				* CFrame.new(0, 0, if slipped then -1.7 else 0),
			Parts.jitter(rng, if rusty then TIN:Lerp(RUST, if slipped then 0.8 else 0.45) else TIN, 0.12),
			if rusty then M.CorrodedMetal else M.Metal,
			{ Name = "Roof" }
		)
	end
	-- The back wall: upright boards, three a bay, ragged along the top; one gone, one hanging.
	local w = L / 12
	for i = 0, 3 do
		for j = 0, 2 do
			if not (i == 1 and j == 2) then
				local h = HB - 0.5 - rng:NextNumber() * 0.9
				local askew = if i == 2 and j == 0 then 7 else (rng:NextNumber() - 0.5) * 2
				part(
					m,
					Vector3.new(w - 0.12, h, 0.25),
					frame
						* CFrame.new(-L / 2 + i * L / 4 + (j + 0.5) * w, h / 2 + 0.25, -D / 2 - 0.42)
						* CFrame.Angles(0, 0, math.rad(askew)),
					wood(0.3),
					M.Wood,
					{ Name = "Board" }
				)
			end
		end
	end
	-- The far end boarded up to the roof's slope; the near end only two rails.
	for j = 0, 5 do
		local z = -D / 2 + (j + 0.5) * D / 6
		local h = HB + rise * (z + D / 2) / D - 0.6 - rng:NextNumber() * 0.7
		part(
			m,
			Vector3.new(0.25, h, D / 6 - 0.12),
			frame
				* CFrame.new(L / 2 + 0.42, h / 2 + 0.25, z)
				* CFrame.Angles(math.rad((rng:NextNumber() - 0.5) * 2), 0, 0),
			wood(0.3),
			M.Wood,
			{ Name = "Board" }
		)
	end
	for _, y in { 2.2, 4.6 } do
		part(m, Vector3.new(0.3, 0.5, D), frame * CFrame.new(-L / 2 - 0.4, y, 0), wood(), M.Wood, { Name = "ShedRail" })
	end
	-- In it: square bales stacked against the back wall (three, two, one), one pulled out and
	-- one fallen open on the floor; planks leaning in the far corner; two old tyres.
	-- (GreenLooks' "leanto" dresses the bales, the planks and the tyres once they're all laid:
	-- kept here as they're made, the bale fallen open the last of its list.)
	local bales: { BasePart }, planks: { BasePart }, tyres: { BasePart } = {}, {}, {}
	local function bale(cf: CFrame): Part
		local b = part(
			m,
			Vector3.new(4.4, 2, 2.3),
			cf * CFrame.Angles(0, math.rad((rng:NextNumber() - 0.5) * 8), 0),
			Parts.jitter(rng, C.Hay, 0.18),
			M.Grass,
			{ Name = "HayBale" }
		)
		table.insert(bales, b)
		return b
	end
	-- (Loot: `x` along a bale from its middle, on its top.)
	local function onBale(b: Part, x: number)
		table.insert(
			spots,
			{ room = "lean-to", on = "bale", cf = CFrame.new(b.CFrame * Vector3.new(x, 1, 0)) * facing }
		)
	end
	for row = 0, 2 do
		for k = 0, 2 - row do
			local b = bale(frame * CFrame.new(-11.2 + (k + row * 0.5) * 4.6, 1 + row * 2, -D / 2 + 2.3))
			if row == 0 and k == 2 then
				onBale(b, 1.05) -- (the stack's bottom step: the half of this one the row above leaves bare)
			end
		end
	end
	onBale(bale(frame * CFrame.new(-9.6, 1, -D / 2 + 5.6) * CFrame.Angles(0, 0.5, 0)), 0)
	bale(frame * CFrame.new(-3.8, 1, 0.8) * CFrame.Angles(0, 1.25, 0))
	-- (Loot: on the floor beside the open bale, and at the planks' foot.)
	for _, at in { Vector3.new(-0.3, 0, 1.6), Vector3.new(9.8, 0, -2.9) } do
		table.insert(spots, { room = "lean-to", on = "floor", cf = CFrame.new(frame * at) * facing, ground = true })
	end
	-- (With the roof stood on, LADDER_CLIMBS, they're a stud shorter: at nine studs and more their
	-- tops came up through the tin, which nobody saw from the ground.)
	local plank, plankY = if LADDER_CLIMBS then 8 else 9, if LADDER_CLIMBS then 3.8 else 4.3
	for k = 0, 2 do
		planks[k + 1] = deco(
			m,
			Vector3.new(1, plank + k * 0.4, 0.22),
			frame
				* CFrame.new(8.6 + k * 1.25, plankY, -D / 2 + 1.6)
				* CFrame.Angles(math.rad(-13 - k * 2), 0, math.rad((rng:NextNumber() - 0.5) * 5)),
			wood(0.3),
			M.WoodPlanks,
			{ Name = "Plank" }
		)
	end
	tyres[1] = Parts.disc(
		m,
		(frame * CFrame.new(11.4, 0.45, 3.2)).Position,
		3.1,
		0.9,
		RUBBER,
		M.SmoothPlastic,
		{ Name = "Tyre" }
	)
	table.insert(
		spots,
		{ room = "lean-to", on = "tyre", cf = CFrame.new(frame * Vector3.new(11.4, 0.9, 3.2)) * facing }
	)
	tyres[2] = part(
		m,
		Vector3.new(0.9, 3.1, 3.1),
		frame * CFrame.new(12.6, 1.5, 0.2) * CFrame.Angles(0, math.rad(20), math.rad(14)),
		RUBBER,
		M.SmoothPlastic,
		{ Name = "Tyre", Shape = Enum.PartType.Cylinder }
	)
	-- A ladder; a pitchfork left standing in the open bale.
	if LADDER_CLIMBS then
		-- Against the edge of the roof's last sheet, and climbed. (The nine shades the old ladder
		-- drew, in its order: the field's dice fall as they did.)
		local shades: { Color3 } = {}
		for i = 1, 9 do
			shades[i] = wood(0.2)
		end
		local tin = sheets[4]
		local eave = tin.CFrame * Vector3.new(9.6 - (L / 2 - L / 8), tin.Size.Y / 2, tin.Size.Z / 2)
		ladder(m, eave, frame.ZVector, frame.Position.Y, shades)
	else
		-- Leaning on the front plate, its top under the tin: to look at only.
		local foot, top = frame * CFrame.new(9.6, 0, D / 2 + 3.4), frame * CFrame.new(9.6, HF + 0.5, D / 2 + 0.35)
		local lean = CFrame.lookAt(foot.Position, top.Position)
		local reach = (top.Position - foot.Position).Magnitude
		for _, x in { -0.75, 0.75 } do
			deco(
				m,
				Vector3.new(0.22, 0.3, reach),
				lean * CFrame.new(x, 0, -reach / 2),
				wood(0.2),
				M.Wood,
				{ Name = "Ladder" }
			)
		end
		for k = 1, 7 do
			deco(
				m,
				Vector3.new(1.5, 0.18, 0.18),
				lean * CFrame.new(0, 0, -reach * k / 8),
				wood(0.2),
				M.Wood,
				{ Name = "Rung" }
			)
		end
	end
	-- (Loot on the roof: what's kept up there out of sight, at the far end from the ladder and
	-- down the slope; and what was left by the sheet that slipped. Each lies on its sheet, tilted
	-- as the sheet is. Only with the ladder climbed: without it there's no way up for a plain
	-- jump, and what nobody can reach isn't laid.)
	local function onTin(i: number, x: number, z: number, on: string, yaw: number)
		local tin = sheets[i]
		table.insert(spots, {
			room = "roof",
			on = on,
			cf = tin.CFrame * CFrame.new(x, tin.Size.Y / 2, z) * CFrame.Angles(0, math.rad(yaw), 0),
		})
	end
	if LADDER_CLIMBS then
		onTin(1, -1.2, -4.5, "stash", -90)
		onTin(2, 0.8, 2, "tools", -120)
	end
	local fork = frame * CFrame.new(-3.6, 1.9, 0.9) * CFrame.Angles(math.rad(14), 0, math.rad(-9))
	deco(
		m,
		Vector3.new(4.6, 0.2, 0.2),
		fork * CFrame.new(0, 2.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		C.PaleWood,
		M.Wood,
		{ Name = "Handle", Shape = Enum.PartType.Cylinder }
	)
	deco(m, Vector3.new(0.9, 0.14, 0.14), fork * CFrame.new(0, 0.25, 0), IRON, M.Metal, { Name = "Fork" })
	for _, x in { -0.4, 0, 0.4 } do
		deco(m, Vector3.new(0.1, 1.1, 0.1), fork * CFrame.new(x, -0.3, 0), IRON, M.Metal, { Name = "Tine" })
	end
	-- The yard light: a tin shade and a bare bulb under the front plate.
	local lampAt = frame * CFrame.new(3.5, HF - 0.7, D / 2 - 0.1)
	Parts.disc(m, lampAt.Position, 1.5, 0.22, Color3.fromRGB(64, 66, 62), M.Metal, {
		Name = "LampShade",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	local bulb = deco(
		m,
		Vector3.new(0.5, 0.5, 0.5),
		lampAt * CFrame.new(0, -0.36, 0),
		C.Bulb,
		M.Neon,
		{ Name = "Bulb", Shape = Enum.PartType.Ball }
	)
	Parts.pointLight(bulb, 34, 1.15, C.Warm, false)
	GreenLooks.leanTo(m, frame, bales, planks, tyres)
	return m, spots
end

-- Sawn logs between two stakes: `frame` on the ground at its middle, the logs along local X,
-- the pile running along local Z.
local function woodPile(parent: Instance, frame: CFrame, rng: Random): Model
	local m = Parts.model("WoodPile", parent)
	local n, d = 5, 1.5
	for layer = 0, 2 do
		for k = 0, n - layer - 1 do
			local dia = d * (0.84 + rng:NextNumber() * 0.26)
			part(
				m,
				Vector3.new(3.4 + rng:NextNumber() * 0.9, dia, dia),
				frame
					* CFrame.new(
						(rng:NextNumber() - 0.5) * 0.6,
						d * 0.5 + layer * d * 0.86,
						(k + layer * 0.5 - (n - 1) / 2) * d * 0.98
					)
					* CFrame.Angles(rng:NextNumber() * 6, math.rad((rng:NextNumber() - 0.5) * 7), 0),
				Parts.jitter(rng, if rng:NextNumber() < 0.3 then C.PaleWood else C.DarkWood, 0.25),
				M.Wood,
				{ Name = "Log", Shape = Enum.PartType.Cylinder }
			)
		end
	end
	for _, s in { -1, 1 } do
		part(
			m,
			Vector3.new(0.4, 4.4, 0.4),
			frame * CFrame.new(0, 2, s * (n * d / 2 + 0.25)) * wobble(rng, 5),
			Parts.jitter(rng, GREY_WOOD, 0.2),
			M.Wood,
			{ Name = "Stake" }
		)
	end
	GreenLooks.woodPile(m, frame) -- (the logs' sawn ends, chips, split billets: "woodpile")
	return m
end

-- A flat hay trailer down on its drawbar, two round bales on it: `frame` on the ground under
-- its middle, the drawbar toward local -Z. Also where loot can lie on it: the bare end of its
-- deck, behind the bales.
local function trailer(parent: Instance, frame: CFrame, rng: Random, twine: boolean): (Model, Spot)
	local m = Parts.model("HayTrailer", parent)
	local body = frame * CFrame.new(0, 2.7, 0) * CFrame.Angles(math.rad(-3.5), 0, 0)
	part(m, Vector3.new(6.6, 0.4, 13), body, Parts.jitter(rng, GREY_WOOD, 0.15), M.WoodPlanks, { Name = "Deck" })
	for _, x in { -2.6, 2.6 } do
		part(m, Vector3.new(0.4, 0.6, 13.4), body * CFrame.new(x, -0.5, 0), IRON, M.Metal, { Name = "Frame" })
	end
	part(
		m,
		Vector3.new(7.8, 0.45, 0.45),
		body * CFrame.new(0, -1.3, 1.5),
		IRON,
		M.Metal,
		{ Name = "Axle", Shape = Enum.PartType.Cylinder }
	)
	for _, x in { -3.75, 3.75 } do
		local wheel = part(
			m,
			Vector3.new(0.9, 2.8, 2.8),
			body * CFrame.new(x, -1.3, 1.5),
			RUBBER,
			M.SmoothPlastic,
			{ Name = "Wheel", Shape = Enum.PartType.Cylinder }
		)
		deco(
			m,
			Vector3.new(0.96, 1.3, 1.3),
			wheel.CFrame,
			Parts.jitter(rng, RUST, 0.2),
			M.CorrodedMetal,
			{ Name = "Hub", Shape = Enum.PartType.Cylinder }
		)
	end
	Parts.beam(
		m,
		(body * CFrame.new(0, -0.5, -6.5)).Position,
		(frame * CFrame.new(0, 0.2, -10.6)).Position,
		0.4,
		0.4,
		IRON,
		M.Metal,
		{ Name = "Drawbar" }
	)
	part(
		m,
		Vector3.new(6.6, 2.6, 0.3),
		body * CFrame.new(0, 1.5, -6.35),
		Parts.jitter(rng, GREY_WOOD, 0.2),
		M.WoodPlanks,
		{ Name = "Headboard" }
	)
	for _, x in { -3.1, 3.1 } do
		part(
			m,
			Vector3.new(0.3, 2.6, 0.3),
			body * CFrame.new(x, 1.5, 6.3) * wobble(rng, 6),
			Parts.jitter(rng, GREY_WOOD, 0.2),
			M.Wood,
			{ Name = "Stake" }
		)
	end
	for _, z in { -3.2, 2.5 } do
		roundBale(
			m,
			(body * CFrame.new(0, 0.4, z)).Position,
			select(2, body:ToEulerAnglesYXZ()) + math.rad((rng:NextNumber() - 0.5) * 10),
			rng,
			twine,
			Vector3.new(5.6, 4.6, 4.6)
		)
	end
	-- (its cross members, rims, hitch, headboard frame and ropes: GreenLooks' "haytrailer")
	GreenLooks.trailer(m, body, (frame * CFrame.new(0, 0.2, -10.6)).Position)
	return m,
		{ room = "yard", on = "trailer", cf = body * CFrame.new(0.5, 0.2, 5.6) * CFrame.Angles(0, math.rad(190), 0) }
end

-- A round stock tank standing on `at` (the ground), water in it.
local function trough(parent: Instance, at: Vector3, rng: Random): Model
	local m = Parts.model("StockTank", parent)
	local tank =
		Parts.disc(m, at + Vector3.new(0, 1.05, 0), 6.4, 2.3, Parts.jitter(rng, TIN, 0.1), M.Metal, { Name = "Tank" })
	Parts.disc(
		m,
		at + Vector3.new(0, 2.14, 0),
		6.7,
		0.2,
		Parts.jitter(rng, TIN:Lerp(RUST, 0.35), 0.1),
		M.CorrodedMetal,
		{
			Name = "Rim",
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}
	)
	Parts.disc(m, at + Vector3.new(0, 2.2, 0), 5.9, 0.12, Color3.fromRGB(34, 44, 46), M.Glass, {
		Name = "Water",
		Reflectance = 0.12,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	GreenLooks.stockTank(m, at, tank) -- (its hoops, fill pipe and float, drain plug, duckweed: "stocktank")
	return m
end

-- A scarecrow on `frame` (the ground), facing local -Z: a pole and a crossbar, an old coat with
-- its sleeves hanging, a sack for a head, a hat. Only the pole is solid.
local function scarecrow(parent: Instance, frame: CFrame, rng: Random): Model
	local m = Parts.model("Scarecrow", parent)
	local up = frame * wobble(rng, 7)
	part(
		m,
		Vector3.new(0.45, 9.4, 0.45),
		up * CFrame.new(0, 4.4, 0),
		Parts.jitter(rng, GREY_WOOD, 0.2),
		M.Wood,
		{ Name = "Pole" }
	)
	local bar = up * CFrame.new(0, 6.7, 0) * CFrame.Angles(0, 0, math.rad(5))
	deco(m, Vector3.new(7.4, 0.4, 0.4), bar, Parts.jitter(rng, GREY_WOOD, 0.2), M.Wood, { Name = "Crossbar" })
	deco(m, Vector3.new(2.7, 3.6, 1.2), up * CFrame.new(0, 5.3, 0), COAT, M.Fabric, { Name = "Coat" })
	local sleeves: { CFrame }, hands: { CFrame } = {}, {}
	for _, s in { -1, 1 } do
		local sleeve = bar * CFrame.new(s * 2.5, -0.25, 0) * CFrame.Angles(0, 0, math.rad(s * -12))
		local hand = bar * CFrame.new(s * 3.9, -0.7, 0) * CFrame.Angles(0, 0, math.rad(s * 25))
		table.insert(sleeves, sleeve)
		table.insert(hands, hand)
		deco(m, Vector3.new(2.5, 0.95, 0.95), sleeve, Parts.jitter(rng, COAT, 0.2), M.Fabric, { Name = "Sleeve" })
		deco(m, Vector3.new(0.7, 0.9, 0.5), hand, Parts.jitter(rng, C.Hay, 0.2), M.Grass, { Name = "Straw" })
	end
	local head = up * CFrame.new(0, 8.05, -0.1) * CFrame.Angles(math.rad(12), 0, math.rad(-6))
	deco(m, Vector3.new(1.7, 1.8, 1.7), head, SACK, M.Fabric, { Name = "Head", Shape = Enum.PartType.Ball })
	Parts.disc(m, (head * CFrame.new(0, 0.7, 0)).Position, 2.9, 0.16, Color3.fromRGB(48, 42, 36), M.Fabric, {
		Name = "Brim",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	-- (GreenLooks' "scarecrow": a round crown and a band on its hat, a face, straw at the neck and
	-- cuffs, the coat's collar, buttons and ragged hem, trousers. It says no: the box crown it had.)
	local dressed = GreenLooks.scarecrow(
		m,
		{ up = up, bar = bar, head = head, sleeves = sleeves, hands = hands, coat = COAT, hay = C.Hay }
	)
	if not dressed then
		deco(
			m,
			Vector3.new(1.4, 1, 1.4),
			head * CFrame.new(0, 1.2, 0),
			Color3.fromRGB(48, 42, 36),
			M.Fabric,
			{ Name = "Crown" }
		)
	end
	return m
end

-- A power pole standing on `base`, its crossarm square to `yaw`. Where its two wires hang from.
local function powerPole(parent: Instance, base: Vector3, yaw: number, rng: Random, drop: boolean): (Vector3, Vector3)
	local m = Parts.model("PowerPole", parent)
	local h = 24.5 + rng:NextNumber() * 2.5
	local cf = CFrame.new(base) * CFrame.Angles(0, yaw, 0) * wobble(rng, 3.5)
	part(
		m,
		Vector3.new(h + 2, 0.95, 0.95),
		cf * CFrame.new(0, h / 2 - 1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parts.jitter(rng, CREOSOTE, 0.2),
		M.Wood,
		{ Name = "Pole", Shape = Enum.PartType.Cylinder }
	)
	deco(
		m,
		Vector3.new(7, 0.42, 0.5),
		cf * CFrame.new(0, h - 1.6, 0.6),
		Parts.jitter(rng, CREOSOTE, 0.25),
		M.Wood,
		{ Name = "Crossarm" }
	)
	local a, b = cf * CFrame.new(-3, h - 1.15, 0.6), cf * CFrame.new(3, h - 1.15, 0.6)
	for _, at in { a, b } do
		deco(
			m,
			Vector3.new(0.5, 0.4, 0.4),
			at * CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
			C.Porcelain,
			M.SmoothPlastic,
			{ Name = "Insulator", Shape = Enum.PartType.Cylinder }
		)
	end
	-- (its braces, insulator skirts, steps, earth wire and, where the farm's drop leaves, the
	-- transformer: GreenLooks' "powerline")
	GreenLooks.powerPole(m, cf, h, drop)
	return a.Position, b.Position
end

-- A wire from a to b hanging `sag` low in the middle: three straight runs.
local function wire(parent: Instance, a: Vector3, b: Vector3, sag: number)
	if GreenLooks.wire(parent, a, b, sag) then
		return -- (hung in eight runs along its curve: "powerline")
	end
	local drop = Vector3.new(0, sag * 0.89, 0)
	local p1, p2 = a:Lerp(b, 1 / 3) - drop, a:Lerp(b, 2 / 3) - drop
	for _, run in { { a, p1 }, { p1, p2 }, { p2, b } } do
		Parts.beam(parent, run[1], run[2], 0.13, 0.13, C.Black, M.SmoothPlastic, {
			Name = "Wire",
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		})
	end
end

-- The fill ---------------------------------------------------------------------------------------------

-- (What's solid, for a loot spot on the ground: parts that collide, and the ground itself.)
local clearCast = RaycastParams.new()
clearCast.FilterType = Enum.RaycastFilterType.Exclude
clearCast.RespectCanCollide = true
clearCast.IgnoreWater = true

-- Builds it under `parent` (the town's Extras). Returns how many parts, trees and lights it made,
-- and the field as a place that holds loot (FIELD_LOOT; nil with it off): a record shaped as a
-- house's is to Career/Loot ({ id, kind, rooms = { { name, floor, loot, marks } } }).
function Field.build(parent: Instance, ctx: Ctx): (number, number, number, { [string]: any }?)
	local rng = Random.new(ctx.seed * 7 + 1931)
	local had = 0 -- (the fence folder's own parts: the fence along the road, the nine bales)
	for _, d in ctx.fence:GetDescendants() do
		had += if d:IsA("BasePart") then 1 else 0
	end
	local farm = Parts.folder("Farm", parent)
	local trees = Parts.folder("Trees", farm)
	local floor = Parts.folder("Floor", farm)
	local planted = 0
	local function at(x: number, z: number, y: number?): Vector3
		return ctx.O + Vector3.new(x, ctx.groundAt(x, z) + (y or 0), z)
	end
	local function frame(x: number, z: number, yawDeg: number): CFrame
		return CFrame.new(at(x, z)) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	-- (A tree's a Model of three parts: the woods' own, kept whole here so the count's easy.)
	local function tree(x: number, z: number, kind: string?): boolean
		if ctx.blocked(x, z, 9) or trackDist(x, z) < TRACK_HALF + 5 then
			return false
		end
		local base = at(x, z)
		if kind == "dead" then
			Nature.gnarled(trees, base, rng, 1.15 + rng:NextNumber() * 0.3)
		elseif kind == "pine" then
			Nature.pine(trees, base, rng, 1.05 + rng:NextNumber() * 0.3)
		elseif kind == "sapling" then
			Nature.sapling(trees, base, rng)
		else
			Nature.forestTree(trees, base, rng, "mixed")
		end
		planted += 1
		return true
	end
	local function brush(x: number, z: number)
		if not ctx.blocked(x, z, 4) then
			Nature.undergrowth(floor, at(x, z, -0.4), rng)
		end
	end
	local function bush(x: number, z: number)
		if not ctx.blocked(x, z, 7) and trackDist(x, z) > TRACK_HALF + 5 then
			Nature.bush(floor, at(x, z), rng, true)
		end
	end
	-- A fence run in the field's own style (posts 14 apart, two rails), a to b; `down`: its top
	-- rail has come off one post and lies with that end in the grass (to look at only: nothing
	-- meets it; the lower rail and the posts are the fence still).
	local function fenceRun(a: Vector2, b: Vector2, down: boolean?)
		local len = (b - a).Magnitude
		local n = math.max(1, math.floor(len / 14 + 0.5))
		local run = Vector3.new(b.X - a.X, 0, b.Y - a.Y).Unit
		for i = 0, n do
			local p = a:Lerp(b, i / n)
			local post = part(
				ctx.fence,
				Vector3.new(0.6, 4.4, 0.6),
				CFrame.new(at(p.X, p.Y, 1.8)) * wobble(rng, 4),
				C.Fence,
				M.Wood,
				{ Name = "Post" }
			)
			GreenLooks.fencePost(ctx.fence, post, run) -- (its ridged top, lapped rail ends, long grass: "fieldfence")
		end
		Parts.beam(ctx.fence, at(a.X, a.Y, 1.6), at(b.X, b.Y, 1.6), 0.3, 0.45, C.Fence, M.Wood, { Name = "Rail" })
		Parts.beam(
			ctx.fence,
			at(a.X, a.Y, 3.2),
			at(b.X, b.Y, if down then 0.25 else 3.2),
			0.3,
			0.45,
			C.Fence,
			M.Wood,
			if down
				then { Name = "Rail", CanCollide = false, CanQuery = false, CanTouch = false }
				else { Name = "Rail" }
		)
	end

	-- The yard ------------------------------------------------------------------------------------
	-- (Not "Yard": that's a building's lot to Career/Ram, whose little things a car drives through.)
	local yard = Parts.folder("Farmyard", farm)
	local shed = frame(591, 63, -7)
	local _, spots = leanTo(yard, shed, rng)
	woodPile(yard, shed * CFrame.new(-18.4, 0, -1.5), rng)
	Nature.stump(yard, (shed * CFrame.new(-19, 0, 8)).Position, rng)
	local _, onDeck = trailer(yard, frame(572, 93, 28), rng, ctx.twine)
	table.insert(spots, onDeck)
	local car = frame(608, 88, -64)
	ctx.oldCar(yard, car)
	fenceRun(V2(623, 38), V2(623, 94))
	fenceRun(V2(621, 108), V2(588, 108), true)
	trough(yard, at(618, 76), rng)
	-- The gate, left open: hung on the gap's east post, swung in along the track and sagging on
	-- its hinges (the field fence's own parts: a car meets it as it meets the fence).
	do
		local hinge = at(552.5, 38.6)
		local swing = CFrame.new(hinge) * CFrame.Angles(0, math.rad(11), 0) * CFrame.Angles(math.rad(2.5), 0, 0)
		local long = 10.6
		for _, d in { 0.2, long } do
			part(
				ctx.fence,
				Vector3.new(0.34, 3.3, 0.34),
				swing * CFrame.new(0, 2.5, d),
				C.Fence,
				M.Wood,
				{ Name = "Post" }
			)
		end
		for _, y in { 1.3, 2.1, 2.9, 3.7 } do
			part(
				ctx.fence,
				Vector3.new(0.22, 0.34, long),
				swing * CFrame.new(0, y, long / 2 + 0.1),
				Parts.jitter(rng, C.Fence, 0.12),
				M.Wood,
				{ Name = "Rail" }
			)
		end
		Parts.beam(
			ctx.fence,
			(swing * CFrame.new(0.12, 1.3, 0.3)).Position,
			(swing * CFrame.new(0.12, 3.7, long - 0.2)).Position,
			0.2,
			0.3,
			C.Fence,
			M.Wood,
			{ Name = "Rail" }
		)
		-- (GreenLooks' "fieldgate": an upright, hinges, bolts, a latch and its chain, the grass
		-- grown up through it. Kept old: the posts, the rails and the brace above.)
		GreenLooks.fieldGate(ctx.fence, swing, long)
	end

	-- The power line: in from the road, a drop to the lean-to, then on down the track ---------------
	local poles = Parts.folder("PowerLine", farm)
	local lastA: Vector3?, lastB: Vector3? = nil, nil
	for i, p in LINE do
		if not ctx.blocked(p[1], p[2], 2.5) then
			local a, b = powerPole(poles, at(p[1], p[2], -1), math.rad(p[3]), rng, i == 3)
			if lastA and lastB then
				wire(poles, lastA, a, 2.4 + rng:NextNumber())
				if i <= 3 then
					wire(poles, lastB, b, 2.6 + rng:NextNumber())
				end
			end
			if i == 3 then
				wire(poles, b, (shed * CFrame.new(-14, 10.6, 7.5)).Position, 1.2)
			end
			lastA, lastB = a, b
		end
	end

	-- Out in the field ------------------------------------------------------------------------------
	-- Two windrows of bales east of the track, as the baler left them.
	-- (Not on top of one of the field's own nine: one that would be goes a bale's length on.)
	local bales = Parts.folder("Bales", farm)
	local own: { Vector3 } = {}
	for _, b in ctx.fence:GetChildren() do
		if b.Name == "HayBale" and b:IsA("BasePart") then
			table.insert(own, b.Position)
		end
	end
	local function taken(p: Vector3): boolean
		for _, q in own do
			if (Vector3.new(q.X, p.Y, q.Z) - p).Magnitude < 11 then
				return true
			end
		end
		return false
	end
	for r, x in { 652, 681 } do
		for k = 0, 4 do
			local bx = x + rng:NextNumber(-3, 3)
			local bz = 118 + r * 9 + k * 38 + rng:NextNumber(-5, 5)
			if taken(at(bx, bz)) then
				bz += 14
			end
			if inRect(FIELD, bx, bz, -6) and trackDist(bx, bz) > TRACK_HALF + 6 and not taken(at(bx, bz)) then
				roundBale(bales, at(bx, bz), math.rad(rng:NextNumber(-12, 12)), rng, ctx.twine)
			end
		end
	end
	scarecrow(farm, frame(SCARECROW.X, SCARECROW.Y, 200), rng)
	-- The lone tree, the stones the plough turned up heaped at its foot.
	local loneTree = tree(LONE_TREE.X, LONE_TREE.Y, "dead")
	if loneTree then
		for _, o in { { 6, 3 }, { -5, 5 } } do
			Nature.rock(floor, at(LONE_TREE.X + o[1], LONE_TREE.Y + o[2], -0.5), rng)
		end
		brush(LONE_TREE.X + 2, LONE_TREE.Y - 5)
	end
	-- What's left of the fence down the west side and along the south.
	fenceRun(V2(418, 62), V2(418, 104), true)
	fenceRun(V2(470, 322), V2(526, 322))

	-- The hedgerow down the far sides: trees with bushes and brush between, a gap for the track
	-- (south) and one to walk through (east).
	local function hedgerow(a: Vector2, b: Vector2, gap0: number, gap1: number)
		local len = (b - a).Magnitude
		local dir = (b - a).Unit
		local out = V2(-dir.Y, dir.X)
		local s = 6
		while s < len - 4 do
			if s < gap0 or s > gap1 then
				local p = a + dir * s + out * rng:NextNumber(-4, 5)
				local r = rng:NextNumber()
				tree(
					p.X,
					p.Y,
					if r < 0.2 then "pine" elseif r < 0.34 then "dead" elseif r < 0.44 then "sapling" else nil
				)
				local q = a + dir * (s + rng:NextNumber(5, 9)) + out * rng:NextNumber(-3, 3)
				local r2 = rng:NextNumber()
				if r2 < 0.36 then
					bush(q.X, q.Y)
				elseif r2 < 0.8 then
					brush(q.X, q.Y)
				end
			end
			s += rng:NextNumber(13, 21)
		end
	end
	hedgerow(V2(428, 329), V2(702, 329), 205, 236)
	hedgerow(V2(708, 322), V2(708, 46), 122, 152)
	-- A copse in the north-east corner.
	for _ = 1, 6 do
		local a, d = rng:NextNumber() * math.pi * 2, math.sqrt(rng:NextNumber()) * 17
		tree(680 + math.cos(a) * d, 68 + math.sin(a) * d)
	end
	bush(668, 78)
	bush(690, 56)
	if not ctx.blocked(672, 60, 8) then
		Nature.fallenLog(floor, at(672, 60, 0.2), rng)
	end
	-- The verge between the road and the fence, and the lawn's edge down the west side.
	for _, p in { { 438, 30 }, { 476, 31 }, { 508, 29 }, { 584, 30 }, { 612, 31 }, { 662, 30 }, { 694, 29 } } do
		brush(p[1] + rng:NextNumber(-3, 3), p[2] + rng:NextNumber(-2, 2))
	end
	tree(462, 26, "sapling")
	tree(640, 27, "sapling")
	bush(598, 28)
	-- (The verge widens to the east, where the road swings north: a few trees stand on it there.)
	for _, c in { { 606, 6, 2 }, { 654, -2, 3 }, { 692, -6, 2 } } do
		for _ = 1, c[3] do
			local a, d = rng:NextNumber() * math.pi * 2, math.sqrt(rng:NextNumber()) * 9
			tree(c[1] + math.cos(a) * d, c[2] + math.sin(a) * d)
		end
		brush(c[1] + rng:NextNumber(-8, 8), c[2] + rng:NextNumber(4, 10))
	end
	for _, z in { 76, 128, 176, 232, 286 } do
		brush(413 + rng:NextNumber(-3, 3), z + rng:NextNumber(-6, 6))
	end
	tree(411, 148, "sapling")
	tree(409, 262)

	-- North of the road, east of the lay-by: the woods come down toward it in clumps -----------------
	for _, c in
		{
			{ 430, -90, 3, 13 },
			{ 454, -62, 2, 8 },
			{ 480, -96, 4, 15 },
			{ 508, -72, 2, 9 },
			{ 540, -94, 3, 13 },
			{ 568, -70, 2, 8 },
			{ 600, -98, 4, 15 },
			{ 630, -78, 2, 9 },
			{ 662, -100, 3, 13 },
			{ 694, -82, 2, 9 },
		}
	do
		for _ = 1, c[3] do
			local a, d = rng:NextNumber() * math.pi * 2, math.sqrt(rng:NextNumber()) * c[4]
			tree(c[1] + math.cos(a) * d, c[2] + math.sin(a) * d)
		end
		local r = rng:NextNumber()
		if r < 0.5 then
			bush(c[1] + rng:NextNumber(-8, 8), c[2] + rng:NextNumber(6, 12))
		end
		brush(c[1] + rng:NextNumber(-10, 10), c[2] + rng:NextNumber(-8, 12))
	end
	for _, p in { { 466, -82 }, { 618, -92 } } do
		if not ctx.blocked(p[1], p[2], 10) then
			Nature.fallenLog(floor, at(p[1], p[2], 0.2), rng)
		end
	end
	for _, p in { { 522, -86 }, { 648, -70 } } do
		if not ctx.blocked(p[1], p[2], 8) then
			Nature.rockCluster(floor, at(p[1], p[2], -0.4), rng)
		end
	end

	-- Loot --------------------------------------------------------------------------------------------
	-- The field as a place that holds loot (FIELD_LOOT): the spots on what's built, and three on
	-- the ground. Nothing here draws dice.
	local loot: { [string]: any }? = nil
	if FIELD_LOOT then
		-- A spot on the ground: the first of `tries` (x, z off `from`) with nothing solid over it
		-- (a box as wide as a cooler, let down from 7 studs up, meets nothing before the ground).
		local function onGround(room: string, on: string, from: CFrame, tries: { { number } })
			for _, o in tries do
				local p = from * Vector3.new(o[1], 0, o[2])
				local x, z = p.X - ctx.O.X, p.Z - ctx.O.Z
				local hit = workspace:Blockcast(
					CFrame.new(at(x, z, 7)),
					Vector3.new(2.6, 0.2, 2.6),
					Vector3.new(0, -6.6, 0),
					clearCast
				)
				if (not hit or hit.Instance == workspace.Terrain) and not ctx.blocked(x, z, 0) then
					table.insert(spots, {
						room = room,
						on = on,
						cf = CFrame.new(p) * from.Rotation * CFrame.Angles(0, math.rad(o[3] or 0), 0),
						ground = true,
					})
					return
				end
			end
		end
		-- (By the old car's door, on the yard's side of it or the other; before the scarecrow; at
		-- the lone tree's foot, between its stones.)
		onGround("yard", "car", car, { { -4.8, 0.6, 90 }, { -4.8, -2.6, 90 }, { 4.8, 0.6, -90 }, { 4.8, -2.6, -90 } })
		onGround(
			"field",
			"scarecrow",
			frame(SCARECROW.X, SCARECROW.Y, 200),
			{ { 0.8, -1.9 }, { -1, -1.9 }, { 1.9, -0.4 }, { -1.9, -0.4 } }
		)
		if loneTree then
			onGround("field", "tree", frame(LONE_TREE.X, LONE_TREE.Y, 0), {
				{ 2.4, 2.8, 140 },
				{ -2.6, 2.6, 220 },
				{ 3.4, -1, 80 },
				{ -3.4, -0.6, 280 },
				{ 0.4, 4, 180 },
				{ 0.2, -4, 0 },
				{ 4.6, 3.4, 130 },
				{ -4.4, 3.6, 230 },
			})
		end
		local rooms = {}
		for i, name in { "lean-to", "roof", "yard", "field" } do
			local room = { name = name, floor = if i == 2 then 2 else 1, loot = {}, marks = {} }
			for _, s in spots do
				if s.room == name then
					local cf = s.cf
					if s.ground then
						local l = cf.Position - ctx.O
						cf = cf.Rotation + at(l.X, l.Z)
					end
					table.insert(room.loot, cf)
					table.insert(room.marks, s.on)
				end
			end
			if #room.loot > 0 then
				table.insert(rooms, room)
			end
		end
		loot = { id = "Field", kind = "Farm", rooms = rooms }
	end

	local parts, lights = -had, 0
	for _, holder in { farm, ctx.fence } do
		for _, d in holder:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			elseif d:IsA("Light") then
				lights += 1
			end
		end
	end
	return parts, planted, lights, loot
end

return Field
