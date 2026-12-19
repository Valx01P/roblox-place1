-- ModuleScript → Server.Nights.Career.Neighborhood.LabLooks
-- What stands in and round the research lab (Neighborhood/Lab, 2026-12-18; the owner: "build
-- those new buildings, some nice assets for them that aren't just simple shapes"): its benches
-- and what's on them (a microscope, glassware, a centrifuge, an analyser), the fume cupboards,
-- the specimen fridges, the containment chamber, the test rig, the server racks, the badge gate,
-- the lift's doors, and out of doors the boom barrier, the cryogenic tank, the roof's dish and
-- the emblem on the front. All of it parts put together here, the way Neighborhood/ShopLooks'
-- and LandmarkLooks' pieces are, and by the same rules:
--   • `cf` is a piece's base centre on the floor, its front -Z, unless it says;
--   • one Model a piece, its PrimaryPart its body, nothing invisible in it and no tag on it:
--     Career/Demolish takes one 18 studs or less across as one rigid piece;
--   • what collides is the body a hand would meet (a cabinet, a top, a rack's frame); the rest
--     is detail (Parts.deco);
--   • a lit detail is a Neon part named "Screen", "Led" or "Glow": Career/RoomLights leaves
--     those lit in a dark room, and they carry no Light;
--   • nothing lettered and no maker's mark; the glassware holds plain coloured water.
-- These are new pieces (there was no lab before), so none has an old build to go back to: the
-- building's own switch (Lab.ON) is what takes them away.

local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, post = T.solid, T.trim, T.rod, T.post
local deco = Parts.deco

local LabLooks = {}

local SMOOTH = M.SmoothPlastic
local WHITE = Color3.fromRGB(226, 229, 232)
local PANEL = Color3.fromRGB(204, 208, 212)
local EPOXY = Color3.fromRGB(38, 40, 44)
local STEEL = Color3.fromRGB(156, 160, 164)
local DARK = Color3.fromRGB(44, 46, 50)
local INK = Color3.fromRGB(26, 28, 32)
local TEAL = Color3.fromRGB(44, 150, 160)
local CYAN = Color3.fromRGB(96, 226, 255)
local GREEN = Color3.fromRGB(90, 230, 130)
local AMBER = Color3.fromRGB(255, 178, 60)
local RED = Color3.fromRGB(236, 66, 54)
local SCREEN = Color3.fromRGB(70, 120, 150)
local GLASS = Color3.fromRGB(176, 204, 214)
local COPPER = Color3.fromRGB(176, 112, 70)
local YELLOW = Color3.fromRGB(226, 186, 52)
local LIQUIDS = {
	Color3.fromRGB(70, 150, 220),
	Color3.fromRGB(90, 200, 130),
	Color3.fromRGB(226, 170, 60),
	Color3.fromRGB(190, 96, 200),
}

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

local function ball(m: Instance, cf: CFrame, d: number, color: Color3, material: Enum.Material, name: string): Part
	return deco(m, Vector3.new(d, d, d), cf, color, material, { Name = name, Shape = Enum.PartType.Ball })
end

-- A round or oval body: a box of that size wearing a sphere mesh. A detail.
local function egg(
	m: Instance,
	cf: CFrame,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local p = deco(m, Vector3.new(sx, sy, sz), cf, color, material, { Name = name })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- A cylinder from `a` to `b` (world points): a pipe that leans, a strut. A detail.
local function pipe(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local c = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), c, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A pane of glass: a detail a look and a hand go through (the loot behind one can be taken).
local function pane(m: Instance, cf: CFrame, sx: number, sy: number, sz: number, name: string): Part
	local p = deco(m, Vector3.new(sx, sy, sz), cf, GLASS, M.Glass, { Name = name })
	p.Transparency = 0.7
	p.Reflectance = 0.08
	return p
end

-- A small lit thing (the header: it stays lit in a dark room).
local function lit(m: Instance, cf: CFrame, sx: number, sy: number, sz: number, color: Color3, name: string): Part
	return deco(m, Vector3.new(sx, sy, sz), cf, color, M.Neon, { Name = name })
end

-- The benches ---------------------------------------------------------------------------------------------

LabLooks.BENCH_TOP = 3.3 -- a bench's worktop, over the floor
LabLooks.BENCH_DEEP = 2.6

-- A laboratory bench `w` long (along x) and 2.6 deep, its top 3.3 up: a recessed kick, the
-- cabinet in white with a door a bay (a pull on each, a drawer over every second one), and a
-- dark resin top with a rolled front edge and a low upstand at the back. `o.shelf`: a reagent
-- shelf on two uprights over its back edge, with a lit strip under it and a row of bottles on
-- it. `o.sink` (x along it): a steel basin let into the top there, a swan-neck tap over it.
-- `o.island`: finished on both long sides (doors both ways, no upstand).
function LabLooks.bench(parent: Instance, cf: CFrame, w: number, o: { [string]: any }): Model
	local m = piece("LabBench", parent)
	local top = LabLooks.BENCH_TOP
	local d = LabLooks.BENCH_DEEP
	solid(m, cf, 0, 0.2, 0, w - 0.2, 0.4, d - 0.5, DARK, SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.75, 0, w, 2.7, d - 0.2, WHITE, SMOOTH, "LabBench")
	solid(m, cf, 0, top - 0.1, 0, w + 0.1, 0.2, d, EPOXY, SMOOTH, "BenchTop")
	rod(m, at(cf, 0, top - 0.1, -d / 2), 0.2, w + 0.1, "x", EPOXY, SMOOTH, "Nose")
	if o.island then
		rod(m, at(cf, 0, top - 0.1, d / 2), 0.2, w + 0.1, "x", EPOXY, SMOOTH, "Nose")
	else
		trim(m, cf, 0, top + 0.15, d / 2 - 0.06, w + 0.1, 0.3, 0.12, EPOXY, SMOOTH, "Upstand")
	end
	local nb = math.max(1, math.floor(w / 2 + 0.5))
	local bw = w / nb
	for _, side in if o.island then { -1, 1 } else { -1 } do
		local z = side * (d / 2 - 0.09)
		for i = 1, nb do
			local x = -w / 2 + (i - 0.5) * bw
			if i % 2 == 0 then
				trim(m, cf, x, 2.75, z, bw - 0.14, 0.56, 0.03, PANEL, SMOOTH, "Drawer")
				rod(m, at(cf, x, 2.75, z + side * 0.05), 0.07, bw * 0.5, "x", STEEL, M.Metal, "Pull")
				trim(m, cf, x, 1.42, z, bw - 0.14, 1.9, 0.03, PANEL, SMOOTH, "Door")
			else
				trim(m, cf, x, 1.72, z, bw - 0.14, 2.5, 0.03, PANEL, SMOOTH, "Door")
			end
			rod(m, at(cf, x + bw / 2 - 0.26, 2.0, z + side * 0.05), 0.07, 0.5, "y", STEEL, M.Metal, "Pull")
		end
	end
	if o.shelf then
		for _, s in { -1, 1 } do
			trim(m, cf, s * (w / 2 - 0.2), top + 0.9, d / 2 - 0.3, 0.14, 1.8, 0.14, STEEL, M.Metal, "Upright")
		end
		trim(m, cf, 0, top + 1.8, d / 2 - 0.45, w - 0.2, 0.1, 0.9, WHITE, SMOOTH, "ReagentShelf")
		trim(m, cf, 0, top + 1.88, d / 2 - 0.86, w - 0.2, 0.14, 0.05, STEEL, M.Metal, "ShelfLip")
		lit(m, at(cf, 0, top + 1.72, d / 2 - 0.5), w - 1, 0.05, 0.16, Color3.fromRGB(214, 236, 255), "Led")
		local dice = Parts.own(cf)
		local n = math.max(2, math.floor(w / 1.3))
		for i = 1, n do
			local x = -w / 2 + 0.7 + (w - 1.4) * (i - 0.5) / n + dice:NextNumber(-0.12, 0.12)
			local tall = dice:NextNumber(0.5, 0.85)
			local c = at(cf, x, top + 1.85 + tall / 2, d / 2 - 0.45)
			if dice:NextNumber() < 0.5 then
				local glass = rod(m, c, 0.36, tall, "y", Color3.fromRGB(150, 110, 60), M.Glass, "Bottle")
				glass.Transparency = 0.25
			else
				rod(m, c, 0.34, tall, "y", pale(PANEL, 0.3), SMOOTH, "Bottle")
			end
			rod(m, at(c, 0, tall / 2 + 0.06, 0), 0.2, 0.12, "y", INK, SMOOTH, "Cap")
			trim(m, c, 0, -0.04, -0.18, 0.22, tall * 0.4, 0.02, WHITE, SMOOTH, "Label")
		end
	end
	if o.sink then
		local x: number = o.sink
		trim(m, cf, x, top + 0.006, -0.1, 1.5, 0.012, 1.3, STEEL, M.Metal, "SinkRim")
		trim(m, cf, x, top + 0.012, -0.1, 1.24, 0.014, 1.04, dark(STEEL, 0.55), M.Metal, "Basin")
		rod(m, at(cf, x, top + 0.02, -0.1), 0.16, 0.02, "y", INK, M.Metal, "Drain")
		rod(m, at(cf, x, top + 0.5, 0.75), 0.12, 1.0, "y", STEEL, M.Metal, "Tap")
		pipe(
			m,
			at(cf, x, top + 1.0, 0.75).Position,
			at(cf, x, top + 1.1, 0.2).Position,
			0.11,
			STEEL,
			M.Metal,
			"TapNeck"
		)
		pipe(m, at(cf, x, top + 1.1, 0.2).Position, at(cf, x, top + 0.86, 0.06).Position, 0.1, STEEL, M.Metal, "Spout")
		for _, s in { -1, 1 } do
			rod(
				m,
				at(cf, x + s * 0.34, top + 0.12, 0.75),
				0.16,
				0.24,
				"y",
				if s < 0 then TEAL else RED,
				SMOOTH,
				"TapHead"
			)
		end
	end
	return m
end

-- A stool at a bench: a round seat on a column over a five-star foot with a foot ring. The seat
-- and the column collide.
function LabLooks.stool(parent: Instance, cf: CFrame): Model
	local m = piece("LabStool", parent)
	m.PrimaryPart = post(m, at(cf, 0, 2.3, 0), 1.3, 0.24, DARK, SMOOTH, "Seat")
	rod(m, at(cf, 0, 2.16, 0), 1.1, 0.08, "y", STEEL, M.Metal, "SeatPan")
	post(m, at(cf, 0, 1.15, 0), 0.22, 1.9, STEEL, M.Metal, "Column")
	rod(m, at(cf, 0, 0.9, 0), 1.2, 0.06, "y", STEEL, M.Metal, "FootRing")
	for i = 0, 4 do
		local c = at(cf, 0, 0.16, 0) * CFrame.Angles(0, math.rad(i * 72), 0)
		trim(m, c, 0.45, 0, 0, 0.9, 0.12, 0.16, DARK, SMOOTH, "Foot")
		ball(m, at(c, 0.86, -0.07, 0), 0.18, INK, SMOOTH, "Castor")
	end
	return m
end

-- A compound microscope on a top at `cf` (under its foot), its eyepieces toward -Z: a horseshoe
-- foot, the pillar and its arm, a stage with two clips over a lit condenser, the turret with
-- three objectives, the body tube leaning back to a pair of eyepieces, and the two focus knobs.
function LabLooks.microscope(parent: Instance, cf: CFrame): Model
	local m = piece("Microscope", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.07, 0.1, 0.8, 0.14, 1.1, DARK, SMOOTH, "Foot")
	trim(m, cf, 0, 0.6, 0.5, 0.3, 0.95, 0.3, WHITE, SMOOTH, "Pillar")
	local arm = at(cf, 0, 1.2, 0.36) * CFrame.Angles(math.rad(-24), 0, 0)
	trim(m, arm, 0, 0.1, 0, 0.26, 0.9, 0.3, WHITE, SMOOTH, "Arm")
	trim(m, cf, 0, 0.72, -0.05, 0.74, 0.07, 0.7, INK, SMOOTH, "Stage")
	for _, s in { -1, 1 } do
		trim(m, cf, s * 0.2, 0.77, -0.05, 0.05, 0.02, 0.4, STEEL, M.Metal, "Clip")
		rod(m, at(cf, s * 0.3, 0.66, 0.5), 0.26, 0.1, "x", INK, SMOOTH, "Focus")
	end
	rod(m, at(cf, 0, 0.5, -0.05), 0.3, 0.36, "y", DARK, M.Metal, "Condenser")
	lit(m, at(cf, 0, 0.19, -0.05), 0.24, 0.06, 0.24, Color3.fromRGB(255, 244, 214), "Led")
	rod(m, at(cf, 0, 1.3, -0.05), 0.46, 0.14, "y", STEEL, M.Metal, "Turret")
	for i = 0, 2 do
		local c = at(cf, 0, 1.2, -0.05) * CFrame.Angles(0, math.rad(i * 120 + 30), 0)
		rod(m, at(c, 0.13, -0.16 - i * 0.03, 0), 0.12, 0.3 + i * 0.06, "y", STEEL, M.Metal, "Objective")
	end
	local tube = at(cf, 0, 1.7, -0.02) * CFrame.Angles(math.rad(32), 0, 0)
	rod(m, at(tube, 0, 0.1, 0), 0.34, 0.7, "y", WHITE, SMOOTH, "Tube")
	trim(m, tube, 0, 0.5, 0, 0.56, 0.2, 0.34, WHITE, SMOOTH, "Head")
	for _, s in { -1, 1 } do
		rod(m, at(tube, s * 0.15, 0.78, 0), 0.14, 0.4, "y", INK, SMOOTH, "Eyepiece")
	end
	return m
end

-- Glassware on a top at `cf`, across some 2.4 studs of it: a rack of test tubes, a conical
-- flask, a beaker, a round flask in a cork ring and a measuring cylinder, each part full of
-- plain coloured water. Which colours, and which piece stands where, are its own dice.
function LabLooks.glassware(parent: Instance, cf: CFrame): Model
	local m = piece("Glassware", parent)
	local dice = Parts.own(cf)
	local function water(): Color3
		return LIQUIDS[dice:NextInteger(1, #LIQUIDS)]
	end
	local function glass(c: CFrame, d: number, h: number, name: string): Part
		local g = rod(m, c, d, h, "y", GLASS, M.Glass, name)
		g.Transparency = 0.6
		return g
	end
	-- (the rack: two plates on end posts, six tubes through them)
	local rack = at(cf, -0.75, 0, 0.1)
	m.PrimaryPart = trim(m, rack, 0, 0.04, 0, 1.2, 0.08, 0.4, pale(STEEL, 0.3), SMOOTH, "RackFoot")
	trim(m, rack, 0, 0.56, 0, 1.2, 0.05, 0.4, pale(STEEL, 0.3), SMOOTH, "RackTop")
	for _, s in { -1, 1 } do
		trim(m, rack, s * 0.56, 0.3, 0, 0.06, 0.5, 0.36, pale(STEEL, 0.3), SMOOTH, "RackEnd")
	end
	for i = 0, 5 do
		local x = -0.44 + i * 0.176
		glass(at(rack, x, 0.5, 0), 0.13, 0.8, "TestTube")
		local fill = dice:NextNumber(0.2, 0.55)
		rod(m, at(rack, x, 0.12 + fill / 2, 0), 0.09, fill, "y", water(), SMOOTH, "Sample")
	end
	-- (the conical flask: three steps in to a neck)
	local flask = at(cf, 0.15, 0, -0.2)
	local fc = water()
	for i, s in { { 0.7, 0.2 }, { 0.54, 0.2 }, { 0.36, 0.2 } } do
		glass(at(flask, 0, 0.1 + (i - 1) * 0.2, 0), s[1], s[2], "Flask")
		if i < 3 then
			rod(m, at(flask, 0, 0.1 + (i - 1) * 0.2, 0), s[1] - 0.08, s[2], "y", fc, SMOOTH, "Sample")
		end
	end
	glass(at(flask, 0, 0.78, 0), 0.2, 0.36, "FlaskNeck")
	rod(m, at(flask, 0, 0.97, 0), 0.26, 0.04, "y", GLASS, M.Glass, "FlaskLip").Transparency = 0.5
	-- (the beaker, half full, a stirring rod leaning in it)
	local beaker = at(cf, 0.85, 0, 0.25)
	glass(at(beaker, 0, 0.3, 0), 0.56, 0.6, "Beaker")
	rod(m, at(beaker, 0, 0.17, 0), 0.48, 0.3, "y", water(), SMOOTH, "Sample")
	pipe(m, at(beaker, -0.1, 0.05, 0).Position, at(beaker, 0.24, 0.86, 0.05).Position, 0.04, GLASS, M.Glass, "StirRod")
	-- (the round flask on its cork ring)
	local round = at(cf, 0.3, 0, 0.55)
	rod(m, at(round, 0, 0.05, 0), 0.5, 0.1, "y", Color3.fromRGB(176, 142, 100), M.Wood, "CorkRing")
	local belly = ball(m, at(round, 0, 0.38, 0), 0.62, GLASS, M.Glass, "RoundFlask")
	belly.Transparency = 0.6
	ball(m, at(round, 0, 0.32, 0), 0.46, water(), SMOOTH, "Sample")
	glass(at(round, 0, 0.8, 0), 0.18, 0.4, "FlaskNeck")
	-- (the measuring cylinder on its foot)
	local cyl = at(cf, 1.1, 0, -0.4)
	rod(m, at(cyl, 0, 0.03, 0), 0.4, 0.06, "y", GLASS, M.Glass, "CylinderFoot").Transparency = 0.5
	glass(at(cyl, 0, 0.56, 0), 0.2, 1.0, "Cylinder")
	rod(m, at(cyl, 0, 0.36, 0), 0.14, 0.6, "y", water(), SMOOTH, "Sample")
	return m
end

-- A bench centrifuge on a top at `cf`: a low rounded body, a domed lid with a window, a hinge
-- bar, and across its sloped front a readout, a dial and two keys.
function LabLooks.centrifuge(parent: Instance, cf: CFrame): Model
	local m = piece("Centrifuge", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.4, 0, 1.6, 0.8, 1.7, WHITE, SMOOTH, "Centrifuge")
	rod(m, at(cf, 0, 0.86, 0.1), 1.44, 0.14, "y", PANEL, SMOOTH, "LidRing")
	egg(m, at(cf, 0, 0.9, 0.1), 1.3, 0.5, 1.3, DARK, SMOOTH, "Lid")
	egg(m, at(cf, 0, 0.98, 0.1), 0.6, 0.4, 0.6, GLASS, M.Glass, "Window").Transparency = 0.4
	rod(m, at(cf, 0, 0.84, 0.82), 0.12, 1.0, "x", STEEL, M.Metal, "Hinge")
	local face = at(cf, 0, 0.42, -0.86) * CFrame.Angles(math.rad(-14), 0, 0)
	trim(m, face, 0, 0, 0, 1.4, 0.6, 0.04, DARK, SMOOTH, "Fascia")
	lit(m, at(face, -0.36, 0.08, -0.025), 0.5, 0.22, 0.02, CYAN, "Screen")
	rod(m, at(face, 0.2, 0.06, -0.05), 0.24, 0.08, "z", STEEL, M.Metal, "Dial")
	lit(m, at(face, 0.5, 0.12, -0.03), 0.12, 0.08, 0.02, GREEN, "Led")
	trim(m, face, 0.5, -0.06, -0.03, 0.12, 0.08, 0.02, RED, SMOOTH, "Key")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * 0.6, 0.03, 0.6), 0.2, 0.06, "y", INK, SMOOTH, "Foot")
		rod(m, at(cf, s * 0.6, 0.03, -0.6), 0.2, 0.06, "y", INK, SMOOTH, "Foot")
	end
	return m
end

-- A bench analyser on a top at `cf`: a cabinet with a sample door, a lit screen on a sloped
-- panel with its keys, a carousel of vials under a hood beside it, vents down one side.
function LabLooks.analyser(parent: Instance, cf: CFrame): Model
	local m = piece("Analyser", parent)
	m.PrimaryPart = trim(m, cf, -0.3, 0.75, 0.1, 1.8, 1.5, 1.6, WHITE, SMOOTH, "Analyser")
	trim(m, cf, -0.3, 0.06, 0.1, 1.86, 0.12, 1.66, DARK, SMOOTH, "Plinth")
	trim(m, cf, -0.3, 1.53, 0.1, 1.84, 0.06, 1.64, TEAL, SMOOTH, "Band")
	local face = at(cf, -0.55, 1.05, -0.72) * CFrame.Angles(math.rad(-18), 0, 0)
	trim(m, face, 0, 0, 0, 1.1, 0.7, 0.05, DARK, SMOOTH, "Fascia")
	lit(m, at(face, 0, 0.06, -0.03), 0.9, 0.46, 0.02, SCREEN, "Screen")
	for i = 0, 3 do
		trim(m, face, -0.36 + i * 0.24, -0.27, -0.03, 0.16, 0.07, 0.02, PANEL, SMOOTH, "Key")
	end
	trim(m, cf, -0.3, 0.42, -0.71, 1.3, 0.5, 0.03, PANEL, SMOOTH, "SampleDoor")
	rod(m, at(cf, -0.3, 0.62, -0.75), 0.06, 0.8, "x", STEEL, M.Metal, "Pull")
	for i = 0, 4 do
		trim(m, cf, -1.21, 0.5 + i * 0.2, 0.1, 0.02, 0.07, 1.2, DARK, SMOOTH, "Vent")
	end
	lit(m, at(cf, 0.48, 1.3, -0.71), 0.08, 0.08, 0.02, GREEN, "Led")
	-- (the carousel)
	local car = at(cf, 1.05, 0, -0.1)
	rod(m, at(car, 0, 0.14, 0), 0.9, 0.28, "y", PANEL, SMOOTH, "CarouselBase")
	rod(m, at(car, 0, 0.32, 0), 0.8, 0.08, "y", DARK, SMOOTH, "Carousel")
	local dice = Parts.own(cf)
	for i = 0, 7 do
		local c = at(car, 0, 0.5, 0) * CFrame.Angles(0, math.rad(i * 45), 0)
		rod(m, at(c, 0.28, 0, 0), 0.12, 0.34, "y", LIQUIDS[dice:NextInteger(1, #LIQUIDS)], SMOOTH, "Vial")
	end
	local hood = egg(m, at(car, 0, 0.56, 0), 0.96, 0.8, 0.96, GLASS, M.Glass, "Hood")
	hood.Transparency = 0.7
	return m
end

-- A fume cupboard `w` wide, 2.9 deep and 8.6 high: a base cabinet with two doors, a worktop
-- inside (its top 3.3 up, where the loot goes), panelled sides and back, the plenum over it, a
-- glass sash half raised in its tracks, a lit strip inside, a row of service taps and an
-- airflow monitor on the front, and its duct on up to the ceiling (`o.duct` more studs).
function LabLooks.fumeCupboard(parent: Instance, cf: CFrame, w: number, o: { [string]: any }): Model
	local m = piece("FumeCupboard", parent)
	local d = 2.9
	solid(m, cf, 0, 0.2, 0, w - 0.2, 0.4, d - 0.4, DARK, SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.75, 0, w, 2.7, d, WHITE, SMOOTH, "FumeCupboard")
	solid(m, cf, 0, 3.2, 0, w, 0.2, d, EPOXY, SMOOTH, "Worktop")
	for _, s in { -1, 1 } do
		solid(m, cf, s * (w / 2 - 0.15), 5.2, 0, 0.3, 3.8, d, WHITE, SMOOTH, "Side")
		trim(m, cf, s * (w / 2 - 0.5), 5.2, -d / 2 + 0.12, 0.1, 3.8, 0.12, STEEL, M.Metal, "SashTrack")
		trim(m, cf, s * (w / 4), 1.72, -d / 2 - 0.012, w / 2 - 0.16, 2.5, 0.03, PANEL, SMOOTH, "Door")
		rod(m, at(cf, s * 0.22, 2.1, -d / 2 - 0.06), 0.07, 0.5, "y", STEEL, M.Metal, "Pull")
	end
	solid(m, cf, 0, 5.2, d / 2 - 0.1, w - 0.6, 3.8, 0.2, PANEL, SMOOTH, "Back")
	trim(m, cf, 0, 4.3, d / 2 - 0.4, w - 1.2, 1.8, 0.06, pale(PANEL, 0.3), SMOOTH, "Baffle")
	solid(m, cf, 0, 7.85, 0, w, 1.5, d, WHITE, SMOOTH, "Plenum")
	trim(m, cf, 0, 7.4, -d / 2 - 0.012, w - 0.4, 0.4, 0.03, TEAL, SMOOTH, "Band")
	lit(m, at(cf, 0, 7.06, -0.2), w - 1.4, 0.06, 0.5, Color3.fromRGB(226, 240, 255), "Led")
	-- (the sash: its top half behind the plenum's lip, the opening under it)
	pane(m, at(cf, 0, 6.0, -d / 2 + 0.12), w - 0.9, 2.2, 0.06, "Sash")
	trim(m, cf, 0, 4.86, -d / 2 + 0.1, w - 0.8, 0.14, 0.14, STEEL, M.Metal, "SashRail")
	rod(m, at(cf, 0, 4.86, -d / 2 + 0.0), 0.08, w * 0.4, "x", DARK, SMOOTH, "SashGrip")
	-- (the services: three taps on the right upright, the monitor on the left)
	for i, c in { TEAL, YELLOW, RED } do
		rod(m, at(cf, w / 2 - 0.15, 3.9 + i * 0.36, -d / 2 - 0.06), 0.2, 0.12, "z", c, SMOOTH, "ServiceTap")
	end
	trim(m, cf, -w / 2 + 0.15, 5.4, -d / 2 - 0.03, 0.24, 0.5, 0.06, DARK, SMOOTH, "Monitor")
	lit(m, at(cf, -w / 2 + 0.15, 5.5, -d / 2 - 0.065), 0.16, 0.14, 0.02, GREEN, "Led")
	-- (the duct)
	local rise: number = o.duct or 2
	rod(m, at(cf, 0, 8.6 + rise / 2, 0.3), 1.3, rise, "y", STEEL, M.Metal, "Duct")
	rod(m, at(cf, 0, 8.66, 0.3), 1.5, 0.12, "y", STEEL, M.Metal, "DuctCollar")
	return m
end

-- A specimen fridge 3.4 wide, 2.6 deep and 7.2 high, its glass door on the front: the cabinet,
-- a grille and a readout over the door, four wire shelves of boxed samples and vial racks
-- behind the glass, a lit strip down the inside, a long pull and a kick grille. `o.shelf`: the
-- shelf (2 or 3) left clear in front for the loot; the door is a detail, so a hand goes in.
function LabLooks.fridge(parent: Instance, cf: CFrame, o: { [string]: any }): Model
	local m = piece("SpecimenFridge", parent)
	local w, d, h = 3.4, 2.6, 7.2
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0.25, w, h, d - 0.5, WHITE, SMOOTH, "SpecimenFridge")
	for _, s in { -1, 1 } do
		solid(m, cf, s * (w / 2 - 0.1), 3.4, -d / 2 + 0.3, 0.2, 5.6, 0.6, WHITE, SMOOTH, "Cheek")
	end
	trim(m, cf, 0, 0.3, -d / 2 + 0.3, w, 0.6, 0.6, DARK, SMOOTH, "KickGrille")
	trim(m, cf, 0, 6.7, -d / 2 + 0.3, w, 1.0, 0.6, WHITE, SMOOTH, "Header")
	for i = 0, 4 do
		trim(m, cf, -0.5, 6.4 + i * 0.14, -d / 2 - 0.012, 1.8, 0.05, 0.03, DARK, SMOOTH, "Louvre")
	end
	trim(m, cf, 1.05, 6.7, -d / 2 - 0.012, 0.8, 0.4, 0.03, INK, SMOOTH, "ReadoutPlate")
	lit(m, at(cf, 1.05, 6.7, -d / 2 - 0.03), 0.56, 0.2, 0.02, CYAN, "Led")
	trim(m, cf, 0, 3.4, 0.0, w - 0.4, 5.6, 0.04, pale(PANEL, 0.4), SMOOTH, "Liner")
	lit(m, at(cf, -w / 2 + 0.28, 3.4, -d / 2 + 0.66), 0.06, 5.2, 0.06, Color3.fromRGB(214, 240, 255), "Led")
	local dice = Parts.own(cf)
	local clear: number = o.shelf or 2
	for k = 1, 4 do
		local y = 0.7 + (k - 1) * 1.35
		trim(m, cf, 0, y, -d / 2 + 0.72, w - 0.44, 0.05, 1.3, STEEL, M.Metal, "WireShelf")
		if k ~= clear then
			local x = -w / 2 + 0.5
			while x < w / 2 - 0.6 do
				local bw = dice:NextNumber(0.4, 0.75)
				local bh = dice:NextNumber(0.35, 0.8)
				local c = at(cf, x + bw / 2, y + 0.03 + bh / 2, -d / 2 + 0.75)
				if dice:NextNumber() < 0.4 then
					trim(m, c, 0, 0, 0, bw, bh, 0.8, pale(TEAL, dice:NextNumber(0.2, 0.7)), SMOOTH, "SampleBox")
					trim(m, c, 0, 0, -0.41, bw * 0.6, bh * 0.3, 0.02, WHITE, SMOOTH, "Label")
				else
					trim(m, c, 0, -bh / 2 + 0.1, 0, bw, 0.2, 0.8, pale(STEEL, 0.4), SMOOTH, "VialRack")
					for j = 0, 2 do
						rod(
							m,
							at(c, 0, 0.06, -0.26 + j * 0.26),
							math.min(bw * 0.5, 0.2),
							bh - 0.12,
							"y",
							LIQUIDS[dice:NextInteger(1, #LIQUIDS)],
							SMOOTH,
							"Vial"
						)
					end
				end
				x += bw + 0.14
			end
		end
	end
	pane(m, at(cf, 0, 3.4, -d / 2 + 0.06), w - 0.5, 5.5, 0.08, "DoorGlass")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 - 0.3), 3.4, -d / 2 + 0.04, 0.16, 5.6, 0.12, STEEL, M.Metal, "DoorStile")
	end
	trim(m, cf, 0, 6.14, -d / 2 + 0.04, w - 0.44, 0.14, 0.12, STEEL, M.Metal, "DoorRail")
	trim(m, cf, 0, 0.66, -d / 2 + 0.04, w - 0.44, 0.14, 0.12, STEEL, M.Metal, "DoorRail")
	rod(m, at(cf, w / 2 - 0.5, 3.6, -d / 2 - 0.08), 0.1, 2.2, "y", DARK, SMOOTH, "Pull")
	return m
end

-- The centrepiece ---------------------------------------------------------------------------------------

-- The containment chamber, some 8 studs across and 9.4 high: a stepped plinth with a hazard
-- band and bolts, a glass vessel in a cage of four columns, round it three copper field coils,
-- in it a glowing core hung between two electrodes with a slow ring either side of it, a
-- crown over the vessel with a pressure dome, and two coolant lines off the crown and on up
-- (`o.rise` more studs, to the ceiling). The plinth, the columns, the vessel and the crown
-- collide. The core is Neon and named "Glow" (it stays lit in a dark room), and it carries the
-- lab's one loose light: a faint one on an Attachment, which no room's switch puts out.
function LabLooks.reactor(parent: Instance, cf: CFrame, o: { [string]: any }): Model
	local m = piece("ContainmentChamber", parent)
	local glow: Color3 = o.glow or CYAN
	m.PrimaryPart = post(m, at(cf, 0, 0.3, 0), 8, 0.6, DARK, M.Metal, "Plinth")
	post(m, at(cf, 0, 0.9, 0), 6.6, 0.6, STEEL, M.Metal, "PlinthStep")
	rod(m, at(cf, 0, 0.62, 0), 8.04, 0.1, "y", YELLOW, SMOOTH, "HazardBand")
	rod(m, at(cf, 0, 1.3, 0), 5.9, 0.24, "y", DARK, M.Metal, "Seat")
	for i = 0, 11 do
		local c = at(cf, 0, 0.64, 0) * CFrame.Angles(0, math.rad(i * 30 + 15), 0)
		rod(m, at(c, 3.6, 0, 0), 0.22, 0.14, "y", STEEL, M.Metal, "Bolt")
	end
	-- (the vessel)
	local vessel = post(m, at(cf, 0, 4.3, 0), 5.2, 5.8, GLASS, M.Glass, "Vessel")
	vessel.Transparency = 0.72
	vessel.Reflectance = 0.1
	vessel.CastShadow = false
	for _, y in { 2.6, 4.3, 6.0 } do
		rod(m, at(cf, 0, y, 0), 5.6, 0.3, "y", COPPER, M.Metal, "FieldCoil")
		rod(m, at(cf, 0, y, 0), 5.7, 0.1, "y", dark(COPPER, 0.4), M.Metal, "CoilBand")
	end
	-- (the core and what holds it)
	lit(m, at(cf, 0, 4.3, 0), 1.9, 1.9, 1.9, glow, "Glow").Shape = Enum.PartType.Ball
	local halo = ball(m, at(cf, 0, 4.3, 0), 2.7, glow, M.ForceField, "Halo")
	halo.Transparency = 0.5
	for _, s in { -1, 1 } do
		rod(m, at(cf, 0, 4.3 + s * 2.05, 0), 0.5, 1.7, "y", STEEL, M.Metal, "Electrode")
		rod(m, at(cf, 0, 4.3 + s * 1.15, 0), 0.9, 0.2, "y", DARK, M.Metal, "ElectrodeTip")
	end
	for i, tilt in { 28, -34 } do
		local c = at(cf, 0, 4.3, 0) * CFrame.Angles(math.rad(tilt), math.rad(i * 70), 0)
		local ring = rod(m, c, 3.6, 0.07, "y", glow, M.Neon, "Glow")
		ring.Transparency = 0.55
	end
	-- (the cage and the crown)
	for i = 0, 3 do
		local c = at(cf, 0, 0, 0) * CFrame.Angles(0, math.rad(i * 90 + 45), 0)
		post(m, at(c, 3.0, 4.3, 0), 0.44, 6.2, STEEL, M.Metal, "Column")
		rod(m, at(c, 3.0, 1.34, 0), 0.7, 0.2, "y", DARK, M.Metal, "ColumnFoot")
		rod(m, at(c, 3.0, 7.26, 0), 0.7, 0.2, "y", DARK, M.Metal, "ColumnHead")
		trim(m, c, 3.02, 4.3, 0, 0.1, 0.9, 0.5, DARK, SMOOTH, "SensorBox")
		lit(m, at(c, 3.09, 4.5, 0), 0.03, 0.12, 0.12, if i % 2 == 0 then GREEN else AMBER, "Led")
	end
	post(m, at(cf, 0, 7.7, 0), 6.6, 0.9, DARK, M.Metal, "Crown")
	rod(m, at(cf, 0, 7.3, 0), 6.7, 0.12, "y", YELLOW, SMOOTH, "HazardBand")
	rod(m, at(cf, 0, 8.3, 0), 4.2, 0.4, "y", STEEL, M.Metal, "CrownStep")
	egg(m, at(cf, 0, 8.5, 0), 3.0, 1.6, 3.0, STEEL, M.Metal, "PressureDome")
	rod(m, at(cf, 0, 9.3, 0), 0.5, 0.3, "y", DARK, M.Metal, "ReliefValve")
	local rise: number = o.rise or 2
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * 1.7, 8.5 + rise / 2, 0.9), 0.5, rise + 0.8, "y", pale(STEEL, 0.2), M.Metal, "CoolantLine")
		rod(m, at(cf, s * 1.7, 8.36, 0.9), 0.74, 0.16, "y", DARK, M.Metal, "Flange")
		rod(m, at(cf, s * 1.7, 9.5, 0.9), 0.66, 0.3, "y", if s < 0 then TEAL else RED, SMOOTH, "LineBand")
	end
	-- (the loose light: the header)
	local hold = Instance.new("Attachment")
	hold.Name = "CoreGlow"
	hold.CFrame = CFrame.new(0, 4.0, 0)
	hold.Parent = m.PrimaryPart
	local light = Parts.pointLight(hold, o.range or 18, o.brightness or 0.9, glow, true)
	light.Name = "CoreLight"
	return m
end

-- The chamber's console, 3.4 wide: a pedestal with a sloped desk of two lit screens, a row of
-- keys, a covered red switch and a key lock; a hand rail along its front. The pedestal collides.
function LabLooks.console(parent: Instance, cf: CFrame): Model
	local m = piece("ChamberConsole", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.5, 0.2, 3.4, 3.0, 1.2, PANEL, SMOOTH, "ChamberConsole")
	trim(m, cf, 0, 0.2, 0.2, 3.44, 0.4, 1.24, DARK, SMOOTH, "Kick")
	local desk = at(cf, 0, 3.25, -0.2) * CFrame.Angles(math.rad(-28), 0, 0)
	solid(m, desk, 0, 0, 0, 3.4, 0.3, 1.9, DARK, SMOOTH, "Desk")
	for _, s in { -1, 1 } do
		trim(m, desk, s * 0.85, 0.17, 0.3, 1.4, 0.03, 0.9, INK, SMOOTH, "Bezel")
		lit(m, at(desk, s * 0.85, 0.19, 0.3), 1.24, 0.02, 0.74, if s < 0 then SCREEN else CYAN, "Screen")
	end
	for i = 0, 7 do
		local c = if i == 2 then GREEN elseif i == 5 then AMBER else PANEL
		trim(m, desk, -1.26 + i * 0.36, 0.18, -0.5, 0.24, 0.06, 0.24, c, SMOOTH, "Key")
	end
	rod(m, at(desk, 1.4, 0.22, -0.52), 0.3, 0.14, "y", RED, SMOOTH, "Stop")
	rod(m, at(desk, -1.5, 0.2, -0.82), 0.16, 0.08, "y", STEEL, M.Metal, "KeyLock")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * 1.5, 2.9, -1.2), 0.1, 0.5, "z", STEEL, M.Metal, "RailArm")
	end
	rod(m, at(cf, 0, 2.9, -1.45), 0.12, 3.2, "x", STEEL, M.Metal, "HandRail")
	return m
end

-- The test bay ----------------------------------------------------------------------------------------------

LabLooks.RIG_TOP = 3.2 -- the optical table's top, over the floor

-- The test rig, 9 wide and 4.4 deep: an optical table (a thick top with a grid of holes drawn
-- on it, on four stout legs with levelling feet and a stretcher), over it a gantry of two
-- uprights and a beam with a carriage and its emitter, the beam from it down to a target on a
-- mount, a jointed arm at the table's other end with its gripper open, a row of small optics
-- on posts between them, and the cables in a tray along the beam. The table and the gantry
-- collide. The clear ends of the top are where the loot goes.
function LabLooks.testRig(parent: Instance, cf: CFrame, o: { [string]: any }): Model
	local m = piece("TestRig", parent)
	local top = LabLooks.RIG_TOP
	local w, d = 9, 4.4
	local glow: Color3 = o.glow or RED
	m.PrimaryPart = solid(m, cf, 0, top - 0.25, 0, w, 0.5, d, DARK, M.Metal, "OpticalTable")
	trim(m, cf, 0, top + 0.006, 0, w - 0.3, 0.012, d - 0.3, Color3.fromRGB(70, 74, 80), M.DiamondPlate, "HoleGrid")
	trim(m, cf, 0, top - 0.52, 0, w - 0.6, 0.06, d - 0.6, STEEL, M.Metal, "Skirt")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (w / 2 - 0.6), sz * (d / 2 - 0.6)
			solid(m, cf, x, (top - 0.5) / 2 + 0.1, z, 0.6, top - 0.7, 0.6, STEEL, M.Metal, "Leg")
			rod(m, at(cf, x, 0.1, z), 0.9, 0.2, "y", INK, SMOOTH, "LevelFoot")
		end
		trim(m, cf, sx * (w / 2 - 0.6), 0.9, 0, 0.3, 0.3, d - 1.6, STEEL, M.Metal, "Stretcher")
	end
	trim(m, cf, 0, 0.9, 0, w - 1.6, 0.3, 0.3, STEEL, M.Metal, "Stretcher")
	-- (the gantry over the table's back half)
	local gz = 0.9
	for _, s in { -1, 1 } do
		solid(m, cf, s * 2.6, top + 2.1, gz, 0.4, 4.2, 0.4, PANEL, M.Metal, "GantryPost")
		trim(m, cf, s * 2.6, top + 0.08, gz, 0.9, 0.16, 0.9, DARK, M.Metal, "PostFoot")
	end
	solid(m, cf, 0, top + 4.2, gz, 5.8, 0.5, 0.5, PANEL, M.Metal, "GantryBeam")
	trim(m, cf, 0, top + 4.55, gz + 0.1, 5.6, 0.14, 0.5, DARK, SMOOTH, "CableTray")
	trim(m, cf, 0.6, top + 3.9, gz, 1.0, 0.7, 0.8, DARK, M.Metal, "Carriage")
	rod(m, at(cf, 0.6, top + 3.2, gz), 0.6, 0.9, "y", STEEL, M.Metal, "Emitter")
	rod(m, at(cf, 0.6, top + 2.7, gz), 0.36, 0.2, "y", INK, M.Metal, "Lens")
	lit(m, at(cf, 0.6, top + 1.75, gz), 0.06, 1.8, 0.06, glow, "Glow")
	lit(m, at(cf, 1.0, top + 4.0, gz - 0.41), 0.1, 0.1, 0.02, GREEN, "Led")
	-- (the target on its mount)
	trim(m, cf, 0.6, top + 0.1, gz, 1.3, 0.2, 1.3, STEEL, M.Metal, "TargetMount")
	rod(m, at(cf, 0.6, top + 0.5, gz), 0.3, 0.6, "y", STEEL, M.Metal, "TargetPost")
	trim(m, cf, 0.6, top + 0.84, gz, 1.0, 0.08, 1.0, Color3.fromRGB(64, 66, 72), M.Metal, "Target")
	lit(m, at(cf, 0.6, top + 0.885, gz), 0.2, 0.01, 0.2, glow, "Glow")
	-- (the arm: a turret, an upper arm, a forearm, a wrist and two fingers)
	local base = at(cf, -1.7, top, -0.6)
	rod(m, at(base, 0, 0.2, 0), 1.0, 0.4, "y", DARK, M.Metal, "ArmBase")
	rod(m, at(base, 0, 0.6, 0), 0.7, 0.4, "y", Color3.fromRGB(226, 130, 44), SMOOTH, "Turret")
	local sh = base.Position + Vector3.new(0, 0.8, 0)
	local el = (base * CFrame.new(0.5, 2.2, 0.3)).Position
	local wr = (base * CFrame.new(1.7, 1.7, 0.9)).Position
	pipe(m, sh, el, 0.36, Color3.fromRGB(226, 130, 44), SMOOTH, "UpperArm")
	ball(m, CFrame.new(el), 0.5, DARK, M.Metal, "Elbow")
	pipe(m, el, wr, 0.28, Color3.fromRGB(226, 130, 44), SMOOTH, "Forearm")
	ball(m, CFrame.new(wr), 0.36, DARK, M.Metal, "Wrist")
	for _, s in { -1, 1 } do
		pipe(m, wr, wr + Vector3.new(0.1, -0.5, s * 0.16), 0.08, STEEL, M.Metal, "Finger")
	end
	-- (optics on posts along the front)
	for i = 0, 3 do
		local c = at(cf, -3.2 + i * 1.1, top, -1.5)
		rod(m, at(c, 0, 0.03, 0), 0.4, 0.06, "y", INK, M.Metal, "OpticFoot")
		rod(m, at(c, 0, 0.36, 0), 0.1, 0.6, "y", STEEL, M.Metal, "OpticPost")
		if i % 2 == 0 then
			rod(m, at(c, 0, 0.8, 0), 0.5, 0.1, "x", INK, M.Metal, "LensRing")
			rod(m, at(c, 0, 0.8, 0), 0.38, 0.12, "x", GLASS, M.Glass, "Lens").Transparency = 0.5
		else
			local mirror =
				trim(m, c * CFrame.Angles(0, math.rad(45), 0), 0, 0.8, 0, 0.5, 0.5, 0.06, STEEL, M.Metal, "Mirror")
			mirror.Reflectance = 0.5
		end
	end
	return m
end

-- An equipment trolley, 3 by 2 and 3 high: two trays on four tubes, a push bar, four castors;
-- on its lower tray a boxed instrument and a coil of lead. The trays collide.
function LabLooks.trolley(parent: Instance, cf: CFrame): Model
	local m = piece("Trolley", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.9, 0, 3, 0.14, 2, STEEL, M.Metal, "Trolley")
	solid(m, cf, 0, 0.9, 0, 3, 0.14, 2, STEEL, M.Metal, "Tray")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			rod(m, at(cf, sx * 1.4, 1.6, sz * 0.9), 0.14, 2.8, "y", STEEL, M.Metal, "Tube")
			ball(m, at(cf, sx * 1.4, 0.16, sz * 0.9), 0.32, INK, SMOOTH, "Castor")
		end
		trim(m, cf, 0, 3.0, sx * 0.96, 3, 0.1, 0.06, STEEL, M.Metal, "TrayLip")
		trim(m, cf, 0, 1.0, sx * 0.96, 3, 0.1, 0.06, STEEL, M.Metal, "TrayLip")
	end
	rod(m, at(cf, 1.62, 3.3, 0), 0.12, 2.0, "z", DARK, SMOOTH, "PushBar")
	for _, s in { -1, 1 } do
		rod(m, at(cf, 1.52, 3.12, s * 0.9), 0.1, 0.44, "y", STEEL, M.Metal, "BarPost")
	end
	trim(m, cf, -0.5, 1.4, 0, 1.4, 0.86, 1.2, PANEL, SMOOTH, "Instrument")
	lit(m, at(cf, -0.5, 1.5, -0.61), 0.7, 0.3, 0.02, SCREEN, "Screen")
	rod(m, at(cf, 0.8, 1.06, 0.2), 0.8, 0.16, "y", INK, SMOOTH, "LeadCoil")
	return m
end

-- A steel storage rack `w` wide (along x), 2 deep and 7 high, its back (a mesh panel) at +z:
-- four square posts on levelling feet, a lipped steel shelf at 0.4, 2.7 and 5.0 and one across
-- the top, a label rail on the front of each. Nothing kept on it: what's on it is the loot.
-- The shelves and the posts collide. LabLooks.RACK: the three shelves' tops.
LabLooks.RACK = { 0.4, 2.7, 5.0 }
function LabLooks.rack(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("LabRack", parent)
	for i, y in { 0.4, 2.7, 5.0, 6.95 } do
		local deck = solid(m, cf, 0, y - 0.06, 0, w - 0.24, 0.12, 1.9, STEEL, M.Metal, "Shelf")
		if i == 2 then
			m.PrimaryPart = deck
		end
		if i < 4 then
			trim(m, cf, 0, y + 0.07, 0.93, w - 0.3, 0.14, 0.04, STEEL, M.Metal, "ShelfLip")
			trim(m, cf, 0, y - 0.07, -0.96, w - 0.3, 0.14, 0.03, TEAL, SMOOTH, "LabelRail")
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(m, cf, sx * (w / 2 - 0.1), 3.5, sz * 0.9, 0.2, 7, 0.2, DARK, M.Metal, "Post")
			trim(m, cf, sx * (w / 2 - 0.1), 0.04, sz * 0.9, 0.3, 0.08, 0.3, INK, SMOOTH, "Foot")
		end
	end
	local back = trim(m, cf, 0, 3.7, 0.98, w - 0.4, 6.4, 0.04, DARK, M.DiamondPlate, "BackMesh")
	back.Transparency = 0.35
	return m
end

-- The server room -------------------------------------------------------------------------------------------

-- A server rack 2.6 wide, 3.6 deep and 7.8 high, its door on the front: a black frame on a
-- plinth, nine units in it (each a face with a pull, a vent and its lamps), a blanking plate, a
-- patch field with its leads, a smoked door ajar on two hinges, a top fan tray. The frame
-- collides.
function LabLooks.serverRack(parent: Instance, cf: CFrame): Model
	local m = piece("ServerRack", parent)
	local w, d, h = 2.6, 3.6, 7.8
	local dice = Parts.own(cf)
	m.PrimaryPart = solid(m, cf, 0, h / 2 + 0.1, 0.15, w, h - 0.2, d - 0.3, INK, M.Metal, "ServerRack")
	trim(m, cf, 0, 0.1, 0.15, w + 0.06, 0.2, d - 0.24, DARK, M.Metal, "Plinth")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 - 0.1), h / 2 + 0.1, -d / 2 + 0.12, 0.2, h - 0.2, 0.1, DARK, M.Metal, "Rail")
	end
	local y = 0.7
	for k = 1, 8 do
		local uh = if k == 4 then 0.3 else 0.82
		local c = at(cf, 0, y + uh / 2, -d / 2 + 0.14)
		if k == 4 then
			trim(m, c, 0, 0, 0, w - 0.44, uh - 0.04, 0.04, DARK, M.Metal, "Blank")
		elseif k == 7 then
			trim(m, c, 0, 0, 0, w - 0.44, uh - 0.04, 0.04, Color3.fromRGB(60, 62, 68), M.Metal, "PatchField")
			for i = 0, 5 do
				local x = -0.9 + i * 0.36
				lit(m, at(c, x, 0.12, -0.03), 0.08, 0.06, 0.02, if dice:NextNumber() < 0.7 then GREEN else AMBER, "Led")
				if i % 3 == 0 then
					pipe(
						m,
						(c * CFrame.new(x, -0.05, -0.03)).Position,
						(c * CFrame.new(x + 0.3, -0.7, -0.08)).Position,
						0.05,
						if i % 2 == 0 then TEAL else YELLOW,
						SMOOTH,
						"PatchLead"
					)
				end
			end
		else
			trim(m, c, 0, 0, 0, w - 0.44, uh - 0.06, 0.04, Color3.fromRGB(58, 60, 66), M.Metal, "Unit")
			trim(m, c, -0.35, 0, -0.025, 1.1, uh - 0.24, 0.02, INK, M.DiamondPlate, "UnitVent")
			lit(m, at(c, 0.5, 0.08, -0.025), 0.1, 0.06, 0.02, if dice:NextNumber() < 0.8 then GREEN else AMBER, "Led")
			lit(m, at(c, 0.68, 0.08, -0.025), 0.1, 0.06, 0.02, CYAN, "Led")
		end
		y += uh + 0.06
	end
	-- (the door: smoked, ajar on its hinges at -x)
	local hinge = at(cf, -w / 2 + 0.05, h / 2 + 0.1, -d / 2) * CFrame.Angles(0, math.rad(-22), 0)
	local door = pane(m, at(hinge, w / 2 - 0.05, 0, -0.04), w - 0.2, h - 0.6, 0.06, "RackDoor")
	door.Color = Color3.fromRGB(60, 70, 78)
	door.Transparency = 0.55
	trim(m, hinge, w - 0.2, 0, -0.04, 0.12, h - 0.5, 0.1, DARK, M.Metal, "DoorStile")
	trim(m, hinge, w - 0.24, 0, -0.12, 0.06, 0.6, 0.08, STEEL, M.Metal, "DoorLatch")
	for _, yy in { -2.6, 2.6 } do
		rod(m, at(hinge, 0, yy, 0), 0.12, 0.4, "y", STEEL, M.Metal, "Hinge")
	end
	-- (the fan tray on top)
	trim(m, cf, 0, h + 0.06, 0.15, w - 0.2, 0.12, d - 0.6, DARK, M.Metal, "FanTray")
	for _, z in { -0.7, 1.0 } do
		rod(m, at(cf, 0, h + 0.14, z), 1.5, 0.05, "y", INK, M.Metal, "Fan")
		rod(m, at(cf, 0, h + 0.17, z), 0.3, 0.05, "y", STEEL, M.Metal, "FanHub")
	end
	return m
end

-- The lobby and the halls -----------------------------------------------------------------------------------

-- A badge gate's pedestal, 0.9 wide and 4.4 long (along z, the way through), 3.4 high: a steel
-- cabinet with a rounded top, a dark reader plate with its lit ring at the near end (-z), and a
-- glass wing swung open along its `side` (+1: toward +x; 0: none, an end pedestal's blind
-- side). The cabinet collides; the wing doesn't, so the lane stays clear.
function LabLooks.badgeGate(parent: Instance, cf: CFrame, side: number): Model
	local m = piece("BadgeGate", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.6, 0, 0.9, 3.2, 4.4, STEEL, M.Metal, "BadgeGate")
	rod(m, at(cf, 0, 3.2, 0), 0.9, 4.4, "z", STEEL, M.Metal, "Top")
	trim(m, cf, 0, 0.14, 0, 0.94, 0.28, 4.44, DARK, M.Metal, "Kick")
	trim(m, cf, 0, 3.4, -1.5, 0.6, 0.5, 0.9, INK, SMOOTH, "Reader")
	lit(m, at(cf, 0, 3.66, -1.5), 0.36, 0.02, 0.36, GREEN, "Led")
	trim(m, cf, 0, 2.2, -2.215, 0.5, 1.2, 0.03, DARK, SMOOTH, "EndPlate")
	lit(m, at(cf, 0, 2.5, -2.235), 0.2, 0.3, 0.02, GREEN, "Led")
	if side ~= 0 then
		local hinge = at(cf, side * 0.45, 2.0, 0.3) * CFrame.Angles(0, math.rad(-side * 78), 0)
		pane(m, at(hinge, side * 0.75, 0, 0), 1.4, 1.9, 0.08, "Wing")
		rod(m, at(hinge, 0, 0, 0), 0.14, 2.1, "y", DARK, M.Metal, "WingPost")
	end
	return m
end

-- A lift's landing doors on a wall: `cf` is the middle of the opening's foot on the wall's
-- face, the wall at +Z; `w` wide and `h` high. A steel architrave, two brushed leaves shut
-- with a dark line between them, a sill plate, the call panel beside it (two keys, one lit)
-- and over the doors a dark indicator with a lit arrow. A look-alike: none of it collides
-- (the wall behind it does), and it has no prompt.
function LabLooks.liftDoors(parent: Instance, cf: CFrame, w: number, h: number): Model
	local m = piece("LiftDoors", parent)
	local brushed = Color3.fromRGB(176, 180, 184)
	m.PrimaryPart = trim(m, cf, -w / 4, h / 2, -0.05, w / 2 - 0.03, h, 0.08, brushed, M.Metal, "LiftLeaf")
	trim(m, cf, w / 4, h / 2, -0.05, w / 2 - 0.03, h, 0.08, brushed, M.Metal, "LiftLeaf")
	trim(m, cf, 0, h / 2, -0.02, 0.06, h, 0.04, INK, SMOOTH, "Gap")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 + 0.2), h / 2 + 0.1, -0.1, 0.4, h + 0.2, 0.2, STEEL, M.Metal, "Architrave")
		trim(
			m,
			cf,
			s * (w / 4),
			h * 0.5,
			-0.095,
			w / 2 - 0.5,
			h - 1.0,
			0.012,
			pale(brushed, 0.12),
			M.Metal,
			"LeafField"
		)
	end
	trim(m, cf, 0, h + 0.2, -0.1, w + 0.8, 0.4, 0.2, STEEL, M.Metal, "Architrave")
	trim(m, cf, 0, 0.03, -0.2, w, 0.06, 0.4, DARK, M.DiamondPlate, "Sill")
	trim(m, cf, 0, h + 0.9, -0.06, 1.8, 0.6, 0.1, INK, SMOOTH, "Indicator")
	lit(m, at(cf, -0.4, h + 0.9, -0.12), 0.2, 0.3, 0.02, AMBER, "Led")
	lit(m, at(cf, 0.3, h + 0.9, -0.12), 0.5, 0.3, 0.02, Color3.fromRGB(255, 120, 60), "Led")
	local px = w / 2 + 1.0
	trim(m, cf, px, 3.8, -0.04, 0.5, 1.0, 0.08, STEEL, M.Metal, "CallPanel")
	rod(m, at(cf, px, 4.05, -0.09), 0.22, 0.04, "z", PANEL, SMOOTH, "CallKey")
	lit(m, at(cf, px, 3.6, -0.09), 0.2, 0.2, 0.03, AMBER, "Led")
	return m
end

-- A key pad beside a secure door: `cf` its middle on the wall's face, the wall at +Z. A steel
-- plate, twelve keys, a dark window and a lamp (`color`).
function LabLooks.keypad(parent: Instance, cf: CFrame, color: Color3?): Model
	local m = piece("Keypad", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.04, 0.7, 1.1, 0.08, STEEL, M.Metal, "Keypad")
	trim(m, cf, 0, 0.36, -0.085, 0.5, 0.2, 0.02, INK, SMOOTH, "Window")
	lit(m, at(cf, 0.22, 0.36, -0.1), 0.06, 0.06, 0.02, color or RED, "Led")
	for r = 0, 3 do
		for c = 0, 2 do
			trim(m, cf, -0.17 + c * 0.17, 0.12 - r * 0.16, -0.09, 0.12, 0.11, 0.03, DARK, SMOOTH, "Key")
		end
	end
	return m
end

-- Out of doors ----------------------------------------------------------------------------------------------

-- The gate's boom barrier: `cf` under its cabinet, the lane toward +x. A cabinet on a plinth
-- with a service door, a hub, a counterweight, a lamp on top, and the boom, `len` long in red
-- and white lengths with a tip, stood up at `up` degrees (80: raised). The cabinet collides.
function LabLooks.barrier(parent: Instance, cf: CFrame, len: number, up: number): Model
	local m = piece("BoomBarrier", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.9, 0, 1.3, 3.4, 1.3, YELLOW, M.Metal, "BoomBarrier")
	trim(m, cf, 0, 0.1, 0, 1.6, 0.2, 1.6, Color3.fromRGB(128, 126, 120), M.Concrete, "Plinth")
	trim(m, cf, 0, 1.7, -0.66, 0.9, 2.2, 0.03, dark(YELLOW, 0.12), M.Metal, "ServiceDoor")
	rod(m, at(cf, 0.3, 1.9, -0.69), 0.1, 0.04, "z", INK, M.Metal, "Lock")
	trim(m, cf, 0, 3.66, 0, 1.4, 0.12, 1.4, DARK, M.Metal, "Cap")
	rod(m, at(cf, 0, 3.9, 0), 0.4, 0.36, "y", AMBER, M.Neon, "Led")
	rod(m, at(cf, 0, 2.9, -0.72), 0.7, 0.16, "z", DARK, M.Metal, "Hub")
	local arm = at(cf, 0, 2.9, -0.86) * CFrame.Angles(0, 0, math.rad(up))
	trim(m, arm, -0.7, 0, 0, 1.0, 0.5, 0.2, DARK, M.Metal, "Counterweight")
	local n = math.max(2, math.floor(len / 1.6))
	local seg = len / n
	for i = 1, n do
		trim(
			m,
			arm,
			(i - 0.5) * seg,
			0,
			0,
			seg,
			0.3,
			0.14,
			if i % 2 == 1 then Color3.fromRGB(236, 236, 232) else Color3.fromRGB(196, 50, 44),
			SMOOTH,
			"Boom"
		)
	end
	rod(m, at(arm, len, 0, 0), 0.36, 0.16, "z", Color3.fromRGB(196, 50, 44), SMOOTH, "BoomTip")
	return m
end

-- A cryogenic tank standing on a pad: `cf` the ground under it, `dia` across and `h` high with
-- its legs. A concrete pad, three legs on feet, the shell with a dome at each end, two bands, a
-- blank plate, a ladder up one side, and on the front its plumbing: a riser, a vaporiser's
-- fins, two hand wheels and a gauge. The shell and the pad collide.
function LabLooks.tank(parent: Instance, cf: CFrame, dia: number, h: number): Model
	local m = piece("CryoTank", parent)
	local shell = Color3.fromRGB(232, 234, 236)
	local body = h - 1.6 - dia * 0.5
	solid(m, cf, 0, 0.15, 0, dia + 2.4, 0.3, dia + 2.4, Color3.fromRGB(128, 126, 120), M.Concrete, "Pad")
	m.PrimaryPart = post(m, at(cf, 0, 1.6 + dia * 0.25 + body / 2, 0), dia, body, shell, M.Metal, "CryoTank")
	egg(m, at(cf, 0, 1.6 + dia * 0.25, 0), dia, dia * 0.5, dia, shell, M.Metal, "Dome")
	egg(m, at(cf, 0, 1.6 + dia * 0.25 + body, 0), dia, dia * 0.5, dia, shell, M.Metal, "Dome")
	for i = 0, 2 do
		local c = at(cf, 0, 0, 0) * CFrame.Angles(0, math.rad(i * 120 + 30), 0)
		rod(m, at(c, dia * 0.36, 1.05, 0), 0.4, 1.6, "y", STEEL, M.Metal, "Leg")
		trim(m, c, dia * 0.36, 0.34, 0, 0.9, 0.08, 0.9, STEEL, M.Metal, "LegFoot")
	end
	for _, f in { 0.2, 0.8 } do
		rod(m, at(cf, 0, 1.6 + dia * 0.25 + body * f, 0), dia + 0.08, 0.2, "y", STEEL, M.Metal, "Band")
	end
	trim(m, cf, 0, 1.6 + dia * 0.25 + body * 0.55, -dia / 2 - 0.01, dia * 0.4, dia * 0.3, 0.04, TEAL, SMOOTH, "Plate")
	-- (the ladder at +x)
	local lx = dia / 2 + 0.3
	for _, s in { -1, 1 } do
		rod(m, at(cf, lx, 1.0 + (h - 2) / 2, s * 0.45), 0.1, h - 2, "y", STEEL, M.Metal, "LadderRail")
	end
	local rungs = math.floor((h - 2.4) / 0.9)
	for i = 0, rungs do
		rod(m, at(cf, lx, 1.3 + i * 0.9, 0), 0.08, 0.9, "z", STEEL, M.Metal, "Rung")
	end
	-- (the plumbing, on the front)
	local fz = -dia / 2 - 0.5
	rod(m, at(cf, -0.9, 2.4, fz), 0.24, 3.2, "y", COPPER, M.Metal, "Riser")
	rod(m, at(cf, -0.9, 3.9, fz + 0.25), 0.24, 0.5, "z", COPPER, M.Metal, "RiserElbow")
	for i = 0, 5 do
		trim(m, cf, 0.6, 1.0 + i * 0.36, fz, 1.5, 0.05, 0.9, pale(STEEL, 0.3), M.Metal, "Fin")
	end
	rod(m, at(cf, 0.6, 1.9, fz), 0.2, 2.2, "y", STEEL, M.Metal, "FinCore")
	for i, x in { -0.9, 0.6 } do
		rod(m, at(cf, x, 3.3, fz - 0.24), 0.5, 0.06, "z", if i == 1 then RED else TEAL, M.Metal, "HandWheel")
		rod(m, at(cf, x, 3.3, fz - 0.12), 0.1, 0.24, "z", STEEL, M.Metal, "Stem")
	end
	rod(m, at(cf, -0.1, 4.0, fz + 0.2), 0.5, 0.1, "z", Color3.fromRGB(236, 236, 230), SMOOTH, "Gauge")
	rod(m, at(cf, -0.1, 4.0, fz + 0.14), 0.56, 0.04, "z", STEEL, M.Metal, "GaugeRim")
	return m
end

-- A dish aerial on a flat roof: `cf` the roof under it, the dish `dia` across looking up and
-- to -Z. A ballast frame of two rails under four blocks, a mast with a brace, the yoke, the
-- dish with its rim, three struts to the feed, and a lead down the mast. None of it collides.
function LabLooks.dish(parent: Instance, cf: CFrame, dia: number): Model
	local m = piece("RoofDish", parent)
	for _, s in { -1, 1 } do
		trim(m, cf, s * 1.2, 0.1, 0, 0.3, 0.2, 3.4, DARK, M.Metal, "BallastRail")
		for _, z in { -1.2, 1.2 } do
			trim(m, cf, s * 1.2, 0.36, z, 1.0, 0.32, 0.8, Color3.fromRGB(128, 126, 120), M.Concrete, "Ballast")
		end
	end
	trim(m, cf, 0, 0.26, 0, 2.7, 0.14, 0.3, DARK, M.Metal, "CrossRail")
	m.PrimaryPart = rod(m, at(cf, 0, 1.7, 0), 0.34, 3.0, "y", STEEL, M.Metal, "Mast")
	pipe(m, at(cf, 0, 0.3, 1.4).Position, at(cf, 0, 2.2, 0.1).Position, 0.14, STEEL, M.Metal, "Brace")
	local head = at(cf, 0, 3.3, 0) * CFrame.Angles(math.rad(38), 0, 0)
	trim(m, head, 0, 0, 0.3, 0.7, 0.7, 0.6, DARK, M.Metal, "Yoke")
	local bowl = egg(m, at(head, 0, 0, -0.1), dia, dia, dia * 0.24, Color3.fromRGB(226, 228, 230), SMOOTH, "Dish")
	bowl.Reflectance = 0.05
	local rim = rod(m, at(head, 0, 0, -0.14), dia + 0.06, 0.08, "z", STEEL, M.Metal, "DishRim")
	rim.Transparency = 0.35
	local feed = (head * CFrame.new(0, 0, -dia * 0.46)).Position
	for i = 0, 2 do
		local a = math.rad(i * 120 + 90)
		local from = (head * CFrame.new(math.cos(a) * dia * 0.44, math.sin(a) * dia * 0.44, -0.2)).Position
		pipe(m, from, feed, 0.07, STEEL, M.Metal, "FeedStrut")
	end
	rod(m, CFrame.new(feed) * (head - head.Position), 0.4, 0.5, "z", DARK, M.Metal, "FeedHorn")
	pipe(m, at(cf, 0.2, 3.0, 0.2).Position, at(cf, 0.2, 0.3, 0.2).Position, 0.06, INK, M.Rubber, "Lead")
	return m
end

-- The emblem on the front: `cf` the middle of its face, the face -Z, `s` across. A dark round
-- plate in a steel ring, and on it a ring of six lit balls joined by rods round a larger one:
-- a plain figure, no letter or mark. The lit parts are named "LightBox" (a day brawl dulls them).
function LabLooks.emblem(parent: Instance, cf: CFrame, s: number, color: Color3): Model
	local m = piece("Emblem", parent)
	m.PrimaryPart = rod(m, at(cf, 0, 0, 0.1), s, 0.2, "z", INK, M.Metal, "EmblemPlate")
	rod(m, at(cf, 0, 0, 0.12), s + 0.3, 0.16, "z", STEEL, M.Metal, "EmblemRing")
	local r = s * 0.3
	local pts: { Vector3 } = {}
	for i = 0, 5 do
		local a = math.rad(i * 60 + 30)
		pts[i + 1] = (cf * CFrame.new(math.cos(a) * r, math.sin(a) * r, -0.06)).Position
	end
	for i = 1, 6 do
		ball(m, CFrame.new(pts[i]), s * 0.11, color, M.Neon, "LightBox")
		local bond = pipe(m, pts[i], pts[i % 6 + 1], s * 0.035, color, M.Neon, "LightBox")
		bond.Transparency = 0.25
	end
	ball(m, at(cf, 0, 0, -0.08), s * 0.2, color, M.Neon, "LightBox")
	return m
end

-- The tall lab's pieces (Lab.TALL, 2026-12-18; the owner: "make the lab building 3 stories
-- actually, and with a basement too", "a way to get in via the roof", and before it "ensure the
-- assets are quality though"). The same rules as everything above.

-- The basement's plant ------------------------------------------------------------------------------------

-- A turbine generator set, 8 long (along x), 3.4 deep and some 5.8 high: a steel skid, the
-- generator (a finned barrel between two end bells, its terminal box on the front), a guarded
-- coupling, the turbine's housing under a hood with its inlet rising off it, a gauge and a
-- stop key. The skid, the barrel and the housing collide.
function LabLooks.generator(parent: Instance, cf: CFrame): Model
	local m = piece("Generator", parent)
	m.PrimaryPart = solid(m, cf, 0, 0.3, 0, 8, 0.6, 3.4, DARK, M.Metal, "Skid")
	trim(m, cf, 0, 0.62, 0, 8.04, 0.06, 3.44, YELLOW, SMOOTH, "SkidEdge")
	for _, x in { -2.6, 0.0 } do
		solid(m, cf, x, 0.95, 0, 0.8, 0.7, 2.6, DARK, M.Metal, "Pedestal")
	end
	local barrel = rod(m, at(cf, -1.3, 2.5, 0), 2.6, 3.6, "x", pale(TEAL, 0.15), SMOOTH, "Barrel")
	barrel.CanCollide = true
	barrel.CanQuery = true
	for i = 0, 6 do
		rod(m, at(cf, -2.7 + i * 0.47, 2.5, 0), 2.86, 0.1, "x", dark(TEAL, 0.35), M.Metal, "Fin")
	end
	for _, s in { -1, 1 } do
		rod(m, at(cf, -1.3 + s * 1.95, 2.5, 0), 2.2, 0.4, "x", STEEL, M.Metal, "EndBell")
	end
	egg(m, at(cf, -3.55, 2.5, 0), 0.9, 1.5, 1.5, STEEL, M.Metal, "BearingCap")
	rod(m, at(cf, -1.3, 3.9, 0), 0.3, 0.3, "y", STEEL, M.Metal, "LiftEye")
	trim(m, cf, -1.3, 2.7, -1.45, 1.5, 1.1, 0.4, PANEL, SMOOTH, "TerminalBox")
	trim(m, cf, -1.3, 2.7, -1.66, 1.3, 0.9, 0.03, pale(PANEL, 0.2), SMOOTH, "TerminalLid")
	lit(m, at(cf, -1.7, 3.0, -1.69), 0.12, 0.12, 0.02, GREEN, "Led")
	lit(m, at(cf, -1.45, 3.0, -1.69), 0.12, 0.12, 0.02, AMBER, "Led")
	for i = 0, 2 do
		pipe(
			m,
			at(cf, -1.7 + i * 0.4, 2.15, -1.5).Position,
			at(cf, -1.7 + i * 0.4, 0.6, -1.5).Position,
			0.14,
			INK,
			M.Rubber,
			"Cable"
		)
	end
	rod(m, at(cf, 1.05, 2.5, 0), 0.5, 1.1, "x", STEEL, M.Metal, "Shaft")
	rod(m, at(cf, 1.05, 2.5, 0), 1.5, 0.8, "x", YELLOW, SMOOTH, "CouplingGuard")
	solid(m, cf, 2.8, 2.0, 0, 2.6, 2.8, 2.8, STEEL, M.Metal, "TurbineHousing")
	rod(m, at(cf, 2.8, 3.4, 0), 2.8, 2.6, "x", pale(STEEL, 0.15), M.Metal, "TurbineHood")
	for _, s in { -1, 1 } do
		rod(m, at(cf, 2.8 + s * 1.34, 3.4, 0), 3.0, 0.1, "x", DARK, M.Metal, "HoodFlange")
	end
	rod(m, at(cf, 2.8, 5.3, 0.5), 0.9, 1.2, "y", pale(STEEL, 0.2), M.Metal, "Inlet")
	rod(m, at(cf, 2.8, 4.86, 0.5), 1.2, 0.14, "y", DARK, M.Metal, "Flange")
	rod(m, at(cf, 2.8, 5.84, 0.5), 1.2, 0.14, "y", DARK, M.Metal, "Flange")
	rod(m, at(cf, 4.1, 2.0, 0), 1.4, 0.3, "x", DARK, M.Metal, "Exhaust")
	rod(m, at(cf, 2.3, 2.9, -1.43), 0.6, 0.08, "z", WHITE, SMOOTH, "Gauge")
	rod(m, at(cf, 2.3, 2.9, -1.42), 0.68, 0.05, "z", INK, M.Metal, "GaugeRim")
	trim(
		m,
		at(cf, 2.3, 2.9, -1.48) * CFrame.Angles(0, 0, math.rad(40)),
		0,
		0.1,
		0,
		0.03,
		0.24,
		0.02,
		RED,
		SMOOTH,
		"Needle"
	)
	rod(m, at(cf, 3.3, 2.9, -1.46), 0.34, 0.14, "z", RED, SMOOTH, "Stop")
	trim(m, cf, 2.8, 1.5, -1.42, 1.8, 0.5, 0.03, DARK, SMOOTH, "Louvre")
	for _, sx in { -3.7, 3.7 } do
		for _, sz in { -1.4, 1.4 } do
			rod(m, at(cf, sx, 0.64, sz), 0.24, 0.1, "y", STEEL, M.Metal, "Bolt")
		end
	end
	return m
end

-- A row of switchgear, `bays` cabinets of 2.4 across, 1.8 deep and 7.4 high, backs at +z: a
-- plinth, on each door a meter, a breaker handle, two lamps and a vent, a cable trunk across
-- the top. The cabinets collide (one body a bay; keep a row to seven bays or fewer).
function LabLooks.switchgear(parent: Instance, cf: CFrame, bays: number): Model
	local m = piece("Switchgear", parent)
	local w = bays * 2.4
	trim(m, cf, 0, 0.15, 0, w + 0.06, 0.3, 1.86, DARK, M.Metal, "Plinth")
	trim(m, cf, 0, 7.55, 0.2, w, 0.3, 1.0, DARK, M.Metal, "CableTrunk")
	for i = 1, bays do
		local x = -w / 2 + (i - 0.5) * 2.4
		local body = solid(m, cf, x, 3.85, 0, 2.36, 7.1, 1.8, PANEL, SMOOTH, "Cabinet")
		if i == 1 then
			m.PrimaryPart = body
		end
		trim(m, cf, x, 3.85, -0.91, 2.16, 6.7, 0.03, pale(PANEL, 0.25), SMOOTH, "Door")
		-- (a dark dial in a steel rim, its needle lit: a white face is lost on the pale door)
		rod(m, at(cf, x - 0.5, 5.9, -0.94), 0.66, 0.05, "z", INK, SMOOTH, "Meter")
		rod(m, at(cf, x - 0.5, 5.9, -0.93), 0.84, 0.04, "z", STEEL, M.Metal, "MeterRim")
		lit(
			m,
			at(cf, x - 0.5, 5.98, -0.97) * CFrame.Angles(0, 0, math.rad(i * 37 % 80 - 40)),
			0.04,
			0.3,
			0.02,
			AMBER,
			"Needle"
		)
		lit(m, at(cf, x + 0.35, 6.1, -0.94), 0.14, 0.14, 0.02, if i % 3 == 0 then AMBER else GREEN, "Led")
		lit(m, at(cf, x + 0.7, 6.1, -0.94), 0.14, 0.14, 0.02, if i % 4 == 0 then RED else GREEN, "Led")
		trim(m, cf, x + 0.5, 5.6, -0.94, 0.7, 0.3, 0.03, INK, SMOOTH, "Tag")
		trim(m, cf, x, 4.2, -0.95, 0.5, 1.0, 0.06, DARK, SMOOTH, "BreakerPlate")
		trim(
			m,
			at(cf, x, 4.2, -1.02) * CFrame.Angles(math.rad(-30), 0, 0),
			0,
			0.2,
			0,
			0.16,
			0.6,
			0.1,
			RED,
			SMOOTH,
			"Breaker"
		)
		for k = 0, 4 do
			trim(m, cf, x, 1.2 + k * 0.22, -0.94, 1.6, 0.08, 0.03, DARK, SMOOTH, "Vent")
		end
		rod(m, at(cf, x + 0.95, 3.4, -0.95), 0.08, 0.7, "y", STEEL, M.Metal, "Pull")
	end
	return m
end

-- A run of three service pipes hung under a ceiling from world point `a` to `b` (level; keep a
-- run to 16 studs): a red, a steel and a teal line with a flange each, on trapeze hangers whose
-- rods go `drop` up to the ceiling. All of it detail.
function LabLooks.pipeRun(parent: Instance, a: Vector3, b: Vector3, drop: number): Model
	local m = piece("PipeRun", parent)
	local len = (b - a).Magnitude
	local f = CFrame.lookAt(a, b) -- (-Z along the run)
	local shades = { RED, pale(STEEL, 0.2), TEAL }
	for i, c in shades do
		local x = (i - 2) * 0.7
		local p = pipe(m, at(f, x, 0, 0).Position, at(f, x, 0, -len).Position, 0.44, c, M.Metal, "Pipe")
		if i == 2 then
			m.PrimaryPart = p
		end
		rod(m, at(f, x, 0, -len * (0.3 + i * 0.12)), 0.64, 0.14, "z", DARK, M.Metal, "Flange")
	end
	local n = math.max(2, math.floor(len / 5) + 1)
	for k = 0, n - 1 do
		local z = -0.6 - (len - 1.2) * k / (n - 1)
		trim(m, f, 0, -0.3, z, 2.4, 0.1, 0.16, DARK, M.Metal, "Trapeze")
		for _, s in { -1, 1 } do
			rod(m, at(f, s * 1.12, drop / 2 - 0.3, z), 0.07, drop, "y", STEEL, M.Metal, "HangerRod")
		end
	end
	return m
end

-- A cryogenic dewar, 2.4 across and 5.4 high: a wheeled ring base, the vacuum flask (a steel
-- barrel with a domed shoulder), a neck with its plug, a frosted band, a gauge and a relief
-- valve on the shoulder, a hose looped down one side, a handle hoop. The barrel collides.
function LabLooks.dewar(parent: Instance, cf: CFrame): Model
	local m = piece("Dewar", parent)
	m.PrimaryPart = post(m, at(cf, 0, 2.45, 0), 2.2, 3.6, pale(STEEL, 0.25), M.Metal, "Dewar")
	rod(m, at(cf, 0, 0.5, 0), 2.5, 0.16, "y", DARK, M.Metal, "BaseRing")
	for i = 0, 4 do
		local c = at(cf, 0, 0, 0) * CFrame.Angles(0, math.rad(i * 72), 0)
		rod(m, at(c, 1.1, 0.34, 0), 0.1, 0.3, "y", STEEL, M.Metal, "CastorStem")
		ball(m, at(c, 1.1, 0.16, 0), 0.32, INK, SMOOTH, "Castor")
	end
	egg(m, at(cf, 0, 4.25, 0), 2.2, 1.3, 2.2, pale(STEEL, 0.25), M.Metal, "Shoulder")
	rod(m, at(cf, 0, 3.0, 0), 2.24, 0.5, "y", pale(CYAN, 0.75), SMOOTH, "FrostBand")
	rod(m, at(cf, 0, 1.2, 0), 2.24, 0.12, "y", TEAL, SMOOTH, "Band")
	rod(m, at(cf, 0, 5.0, 0), 0.8, 0.6, "y", STEEL, M.Metal, "Neck")
	rod(m, at(cf, 0, 5.36, 0), 1.0, 0.14, "y", INK, SMOOTH, "Plug")
	rod(m, at(cf, 0.7, 4.7, 0), 0.4, 0.06, "x", WHITE, SMOOTH, "Gauge")
	rod(m, at(cf, 0.68, 4.7, 0), 0.46, 0.04, "x", INK, M.Metal, "GaugeRim")
	rod(m, at(cf, -0.6, 4.9, 0.3), 0.16, 0.5, "y", COPPER, M.Metal, "ReliefValve")
	pipe(m, at(cf, 0.3, 4.9, -0.5).Position, at(cf, 0.9, 4.3, -1.0).Position, 0.12, INK, M.Rubber, "Hose")
	pipe(m, at(cf, 0.9, 4.3, -1.0).Position, at(cf, 0.8, 1.6, -1.16).Position, 0.12, INK, M.Rubber, "Hose")
	for _, s in { -1, 1 } do
		pipe(m, at(cf, s * 1.0, 4.0, 0).Position, at(cf, s * 0.9, 5.2, 0.9).Position, 0.1, STEEL, M.Metal, "Handle")
	end
	pipe(m, at(cf, -0.9, 5.2, 0.9).Position, at(cf, 0.9, 5.2, 0.9).Position, 0.1, STEEL, M.Metal, "Handle")
	return m
end

-- The quarantine bay ----------------------------------------------------------------------------------------

LabLooks.CELL_PLINTH = 3.0 -- the plinth's top in an isolation cell, over the floor

-- An isolation cell, `w` across (x), `d` deep and 8.6 high, its glass front at -z and its back
-- to a wall: steel corner posts on a kerb, a glazed front with a sliding door stood half open
-- (the gap is the way in: 3 wide), glazed sides, a solid back panel with a filter unit and its
-- lamps, a roof plenum with a lit strip, and inside a steel plinth with a specimen cradle
-- (LabLooks.CELL_PLINTH: where the loot goes). The posts, the kerb's sides, the back, the
-- plenum and the plinth collide; the glass is a detail (a hand and a look go through it).
function LabLooks.isolationCell(parent: Instance, cf: CFrame, w: number, d: number): Model
	local m = piece("IsolationCell", parent)
	local h = 8.6
	m.PrimaryPart = solid(m, cf, 0, h - 0.4, 0, w, 0.8, d, WHITE, SMOOTH, "Plenum")
	solid(m, cf, 0, 4.0, d / 2 - 0.1, w, 7.6, 0.2, PANEL, SMOOTH, "Back")
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			solid(m, cf, sx * (w / 2 - 0.15), 4.0, sz * (d / 2 - 0.15), 0.3, 7.6, 0.3, STEEL, M.Metal, "Post")
		end
		solid(m, cf, sx * (w / 2 - 0.15), 0.1, 0, 0.3, 0.2, d - 0.6, DARK, M.Metal, "Kerb")
		pane(m, at(cf, sx * (w / 2 - 0.15), 4.2, 0), 0.08, 7.6, d - 0.6, "SideGlass")
		trim(m, cf, sx * (w / 2 - 0.15), 4.2, 0, 0.12, 0.14, d - 0.6, STEEL, M.Metal, "Transom")
	end
	-- (the front: a fixed light, the door slid across it, a head track, a hazard band)
	local open = 3
	local fixed = w - 0.6 - open
	pane(m, at(cf, -w / 2 + 0.3 + fixed / 2, 4.2, -d / 2 + 0.15), fixed, 7.6, 0.08, "FrontGlass")
	pane(m, at(cf, -w / 2 + 0.3 + fixed - 1.2, 4.1, -d / 2 + 0.02), open, 7.4, 0.08, "DoorGlass")
	trim(m, cf, -w / 2 + 0.3 + fixed + 0.25, 4.1, -d / 2 + 0.02, 0.14, 7.4, 0.12, STEEL, M.Metal, "DoorStile")
	rod(m, at(cf, -w / 2 + 0.3 + fixed + 0.1, 3.8, -d / 2 - 0.1), 0.1, 1.4, "y", DARK, SMOOTH, "Pull")
	trim(m, cf, 0, 8.0, -d / 2 + 0.06, w - 0.6, 0.2, 0.24, STEEL, M.Metal, "HeadTrack")
	trim(m, cf, -w / 2 + 0.3 + fixed / 2, 0.06, -d / 2 + 0.15, fixed, 0.12, 0.2, DARK, M.Metal, "Sill")
	trim(m, cf, 0, 7.84, -d / 2 - 0.012, w, 0.3, 0.03, YELLOW, SMOOTH, "HazardBand")
	lit(m, at(cf, 0, 8.16, -0.4), w - 1.6, 0.06, 0.4, Color3.fromRGB(214, 240, 255), "Led")
	-- (the filter unit on the back, inside)
	trim(m, cf, w / 2 - 1.5, 6.4, d / 2 - 0.4, 2.0, 1.4, 0.5, DARK, M.Metal, "FilterUnit")
	for k = 0, 4 do
		trim(m, cf, w / 2 - 1.5, 5.95 + k * 0.22, d / 2 - 0.66, 1.7, 0.08, 0.03, STEEL, M.Metal, "Louvre")
	end
	lit(m, at(cf, w / 2 - 0.7, 7.3, d / 2 - 0.22), 0.14, 0.14, 0.03, GREEN, "Led")
	lit(m, at(cf, w / 2 - 1.0, 7.3, d / 2 - 0.22), 0.14, 0.14, 0.03, AMBER, "Led")
	-- (the plinth and its cradle)
	local top = LabLooks.CELL_PLINTH
	local px, pz = w / 2 - 2.2, 0.4
	solid(m, cf, px, top / 2 - 0.1, pz, 2.0, top - 0.2, 1.6, STEEL, M.Metal, "Plinth")
	solid(m, cf, px, top - 0.1, pz, 2.4, 0.2, 2.0, DARK, M.Metal, "PlinthTop")
	for _, s in { -1, 1 } do
		trim(m, cf, px + s * 0.9, top + 0.2, pz, 0.12, 0.4, 1.2, STEEL, M.Metal, "Cradle")
	end
	lit(m, at(cf, px, top - 0.3, pz - 0.81), 1.4, 0.08, 0.02, CYAN, "Led")
	return m
end

-- A decontamination shower, 3.4 across and 8.4 high, its back to a wall at +z: a yellow tube
-- frame over a drain tray, a wide shower head on its arm, the pull handle on a rod, an eye-wash
-- bowl with its two jets and paddle on one upright, and a supply pipe up the back with a valve.
-- The tray collides; the rest is detail.
function LabLooks.deconShower(parent: Instance, cf: CFrame): Model
	local m = piece("DeconShower", parent)
	m.PrimaryPart = solid(m, cf, 0, 0.1, -0.4, 3.4, 0.2, 3.0, STEEL, M.DiamondPlate, "Tray")
	rod(m, at(cf, 0, 0.21, -0.4), 0.5, 0.02, "y", INK, M.Metal, "Drain")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * 1.5, 4.0, 0.9), 0.2, 8.0, "y", YELLOW, SMOOTH, "Upright")
		rod(m, at(cf, s * 1.5, 0.26, 0.9), 0.5, 0.12, "y", DARK, M.Metal, "FootPlate")
	end
	rod(m, at(cf, 0, 8.0, 0.9), 0.2, 3.2, "x", YELLOW, SMOOTH, "TopBar")
	rod(m, at(cf, 0, 4.2, 1.1), 0.24, 8.0, "y", pale(STEEL, 0.2), M.Metal, "Supply")
	rod(m, at(cf, 0, 3.4, 1.1), 0.44, 0.3, "y", RED, SMOOTH, "Valve")
	pipe(m, at(cf, 0, 8.0, 1.1).Position, at(cf, 0, 8.0, -0.4).Position, 0.2, pale(STEEL, 0.2), M.Metal, "Arm")
	rod(m, at(cf, 0, 7.75, -0.4), 0.3, 0.5, "y", STEEL, M.Metal, "HeadStem")
	rod(m, at(cf, 0, 7.45, -0.4), 1.5, 0.16, "y", YELLOW, SMOOTH, "ShowerHead")
	rod(m, at(cf, 0, 7.36, -0.4), 1.3, 0.04, "y", STEEL, M.Metal, "Rose")
	pipe(m, at(cf, 0.9, 7.9, 0.2).Position, at(cf, 0.9, 5.6, 0.2).Position, 0.06, STEEL, M.Metal, "PullRod")
	pipe(m, at(cf, 0.6, 5.5, 0.2).Position, at(cf, 1.2, 5.5, 0.2).Position, 0.1, YELLOW, SMOOTH, "PullHandle")
	pipe(m, at(cf, 0.6, 5.5, 0.2).Position, at(cf, 0.9, 5.9, 0.2).Position, 0.08, YELLOW, SMOOTH, "PullHandle")
	pipe(m, at(cf, 1.2, 5.5, 0.2).Position, at(cf, 0.9, 5.9, 0.2).Position, 0.08, YELLOW, SMOOTH, "PullHandle")
	-- (the eye-wash on the left upright)
	pipe(m, at(cf, -1.5, 3.3, 0.9).Position, at(cf, -1.5, 3.3, 0.1).Position, 0.14, STEEL, M.Metal, "EyeArm")
	egg(m, at(cf, -1.5, 3.3, -0.2), 1.1, 0.5, 1.1, STEEL, M.Metal, "EyeBowl")
	for _, s in { -1, 1 } do
		rod(m, at(cf, -1.5 + s * 0.22, 3.55, -0.2), 0.16, 0.2, "y", pale(TEAL, 0.3), SMOOTH, "EyeJet")
	end
	trim(m, cf, -1.5, 3.4, -0.84, 0.7, 0.4, 0.05, YELLOW, SMOOTH, "Paddle")
	trim(m, cf, 1.5, 6.4, 0.78, 0.5, 0.5, 0.03, GREEN, SMOOTH, "SignPlate")
	return m
end

-- The top floor ---------------------------------------------------------------------------------------------

LabLooks.GLOVEBOX_TOP = 3.3 -- the deck of a glove box's pass-through, over the floor

-- A glove box, 6 across, 2.8 deep and 7.2 high, its front -z: a steel stand with a kick, the
-- sealed cabinet with a sloped glass front, two glove ports in it (a ring each, the glove
-- hanging in), a lit strip inside over a few jars, a pass-through chamber on its right end
-- with a round door (its deck, LabLooks.GLOVEBOX_TOP, is where the loot goes), a gauge and a
-- lamp over that and a filter can on top. The stand, the cabinet and the chamber collide.
function LabLooks.gloveBox(parent: Instance, cf: CFrame): Model
	local m = piece("GloveBox", parent)
	local top = LabLooks.GLOVEBOX_TOP
	solid(m, cf, 0, 0.2, 0.1, 5.8, 0.4, 2.2, DARK, SMOOTH, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.75, 0, 6, 2.7, 2.8, WHITE, SMOOTH, "GloveBox")
	solid(m, cf, 0, top - 0.1, 0, 6.1, 0.2, 2.9, STEEL, M.Metal, "Deck")
	for i = 0, 2 do
		trim(m, cf, -2 + i * 2, 1.72, -1.412, 1.86, 2.5, 0.03, PANEL, SMOOTH, "Door")
		rod(m, at(cf, -1.3 + i * 2, 2.0, -1.46), 0.07, 0.5, "y", STEEL, M.Metal, "Pull")
	end
	-- (the cabinet over the left four studs)
	local cx = -1.0
	solid(m, cf, cx, 5.2, 0.7, 4.0, 3.8, 1.4, WHITE, SMOOTH, "Cabinet")
	solid(m, cf, cx, 6.9, 0, 4.0, 0.4, 2.8, WHITE, SMOOTH, "CabinetTop")
	for _, s in { -1, 1 } do
		solid(m, cf, cx + s * 1.9, 5.0, -0.7, 0.2, 3.4, 1.4, WHITE, SMOOTH, "Cheek")
	end
	local front = at(cf, cx, 5.0, -1.0) * CFrame.Angles(math.rad(-14), 0, 0)
	pane(m, front, 3.6, 3.4, 0.08, "Glass")
	for _, s in { -1, 1 } do
		trim(m, front, s * 1.8, 0, 0, 0.14, 3.4, 0.14, STEEL, M.Metal, "GlassStile")
		rod(m, at(front, s * 0.9, -0.7, -0.05), 1.0, 0.14, "z", INK, SMOOTH, "PortRing")
		rod(m, at(front, s * 0.9, -0.7, -0.03), 0.8, 0.1, "z", Color3.fromRGB(226, 220, 190), M.Rubber, "Cuff")
		pipe(
			m,
			at(front, s * 0.9, -0.7, 0.05).Position,
			at(cf, cx + s * 0.6, top + 0.5, 0.3).Position,
			0.5,
			Color3.fromRGB(226, 220, 190),
			M.Rubber,
			"Glove"
		)
	end
	trim(m, front, 0, 1.7, 0, 3.74, 0.14, 0.14, STEEL, M.Metal, "GlassRail")
	trim(m, front, 0, -1.7, 0, 3.74, 0.14, 0.14, STEEL, M.Metal, "GlassRail")
	lit(m, at(cf, cx, 6.64, 0.2), 3.2, 0.06, 0.4, Color3.fromRGB(226, 240, 255), "Led")
	local dice = Parts.own(cf)
	for i = 0, 3 do
		local jar = at(cf, cx - 1.3 + i * 0.86, top + 0.36, 0.8)
		rod(m, jar, 0.4, 0.7, "y", GLASS, M.Glass, "Jar").Transparency = 0.5
		rod(m, at(jar, 0, -0.12, 0), 0.32, 0.4, "y", LIQUIDS[dice:NextInteger(1, #LIQUIDS)], SMOOTH, "Sample")
		rod(m, at(jar, 0, 0.4, 0), 0.44, 0.1, "y", INK, SMOOTH, "Lid")
	end
	-- (the pass-through on the right: a drum on its side, its door ajar)
	local ax = 2.1
	local drum = rod(m, at(cf, ax, top + 1.1, 0.3), 2.0, 1.7, "x", STEEL, M.Metal, "PassThrough")
	drum.CanCollide = true
	drum.CanQuery = true
	rod(m, at(cf, ax - 0.9, top + 1.1, 0.3), 2.2, 0.14, "x", DARK, M.Metal, "DrumFlange")
	local door = at(cf, ax + 0.95, top + 1.1, 0.3) * CFrame.Angles(0, math.rad(-24), 0)
	rod(m, at(door, 0.1, 0, -0.4), 2.1, 0.16, "x", pale(STEEL, 0.2), M.Metal, "DrumDoor")
	rod(m, at(door, 0.22, 0, -0.4), 0.9, 0.08, "x", GLASS, M.Glass, "DoorPort").Transparency = 0.4
	rod(m, at(door, 0.3, 0, -1.2), 0.12, 0.5, "y", DARK, SMOOTH, "DoorGrip")
	rod(m, at(cf, ax, top + 2.4, 0.3), 0.5, 0.06, "y", WHITE, SMOOTH, "Gauge")
	rod(m, at(cf, ax, top + 2.3, 0.3), 0.1, 0.3, "y", STEEL, M.Metal, "GaugeStem")
	lit(m, at(cf, ax - 0.5, top + 2.2, -0.4), 0.14, 0.14, 0.14, GREEN, "Led")
	rod(m, at(cf, cx - 1.0, 7.5, 0.5), 1.1, 0.8, "y", STEEL, M.Metal, "FilterCan")
	rod(m, at(cf, cx - 1.0, 7.94, 0.5), 1.2, 0.1, "y", DARK, M.Metal, "FilterBand")
	return m
end

-- A bay of archive shelving, `w` across, 2.4 deep and 7.6 high, its open face -z: a carriage on
-- a floor rail with a three-spoked hand wheel on its end, steel ends, five shelves of boxed
-- files and binders (their backs in a few plain colours, no lettering), a label holder a
-- shelf. The carriage, the ends and the top collide.
function LabLooks.archive(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("ArchiveBay", parent)
	local dice = Parts.own(cf)
	m.PrimaryPart = solid(m, cf, 0, 0.3, 0, w, 0.6, 2.4, DARK, M.Metal, "Carriage")
	trim(m, cf, 0, 0.03, 1.0, w + 1.2, 0.06, 0.2, STEEL, M.Metal, "FloorRail")
	trim(m, cf, 0, 0.03, -1.0, w + 1.2, 0.06, 0.2, STEEL, M.Metal, "FloorRail")
	for _, s in { -1, 1 } do
		solid(m, cf, s * (w / 2 - 0.1), 4.1, 0, 0.2, 7.0, 2.4, PANEL, SMOOTH, "End")
	end
	solid(m, cf, 0, 7.5, 0, w, 0.2, 2.4, PANEL, SMOOTH, "Top")
	solid(m, cf, 0, 4.1, 1.1, w - 0.4, 6.8, 0.2, pale(PANEL, 0.2), SMOOTH, "Back")
	-- (the hand wheel on the right end)
	local hub = at(cf, w / 2 + 0.12, 3.6, -0.3)
	rod(m, hub, 0.5, 0.2, "x", STEEL, M.Metal, "WheelHub")
	for i = 0, 2 do
		local spoke = hub * CFrame.Angles(math.rad(i * 120 + 20), 0, 0)
		rod(m, at(spoke, 0.06, 0.55, 0), 0.1, 1.1, "y", STEEL, M.Metal, "Spoke")
		ball(m, at(spoke, 0.06, 1.1, 0), 0.26, INK, SMOOTH, "Knob")
	end
	trim(m, cf, w / 2 + 0.03, 5.6, 0, 0.03, 0.5, 0.9, WHITE, SMOOTH, "IndexCard")
	local backs = {
		Color3.fromRGB(70, 96, 130),
		Color3.fromRGB(150, 60, 56),
		Color3.fromRGB(196, 190, 170),
		Color3.fromRGB(60, 110, 96),
		Color3.fromRGB(60, 62, 68),
	}
	for k = 0, 4 do
		local y = 0.7 + k * 1.36
		trim(m, cf, 0, y, -0.1, w - 0.44, 0.08, 2.1, STEEL, M.Metal, "Shelf")
		trim(m, cf, 0, y - 0.02, -1.17, w - 0.44, 0.16, 0.03, WHITE, SMOOTH, "LabelStrip")
		local x = -w / 2 + 0.34
		while x < w / 2 - 0.7 do
			local bw = if dice:NextNumber() < 0.3 then dice:NextNumber(0.7, 1.0) else dice:NextNumber(0.2, 0.34)
			local bh = dice:NextNumber(0.95, 1.2)
			if dice:NextNumber() < 0.9 then
				local c = backs[dice:NextInteger(1, #backs)]
				trim(m, cf, x + bw / 2, y + 0.04 + bh / 2, -0.25, bw, bh, 1.5, c, SMOOTH, "File")
				trim(m, cf, x + bw / 2, y + 0.04 + bh * 0.62, -1.01, bw * 0.6, bh * 0.2, 0.02, WHITE, SMOOTH, "Label")
			end
			x += bw + 0.04
		end
	end
	return m
end

-- A wall of deposit lockers for the vault, `w` across, 1.2 deep and 8 high, its back at +z:
-- a steel carcass, rows of small doors (each a plate with a lock barrel and a pull), a few of
-- them larger at the foot, a number strip left blank, a kick. The carcass collides.
function LabLooks.depositWall(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("DepositLockers", parent)
	m.PrimaryPart = solid(m, cf, 0, 4.1, 0, w, 7.8, 1.2, Color3.fromRGB(96, 100, 106), M.Metal, "DepositLockers")
	trim(m, cf, 0, 0.1, 0, w + 0.04, 0.2, 1.24, DARK, M.Metal, "Kick")
	trim(m, cf, 0, 8.06, 0, w + 0.1, 0.12, 1.3, STEEL, M.Metal, "Cornice")
	local cols = math.max(2, math.floor(w / 1.3))
	local cw = (w - 0.3) / cols
	for c = 1, cols do
		local x = -w / 2 + 0.15 + (c - 0.5) * cw
		local y = 0.4
		for r = 1, 7 do
			local rh = if r <= 2 then 1.6 else 0.86
			local face = at(cf, x, y + rh / 2, -0.61)
			trim(m, face, 0, 0, 0, cw - 0.1, rh - 0.1, 0.04, STEEL, M.Metal, "LockerDoor")
			rod(m, at(face, cw * 0.26, 0, -0.04), 0.16, 0.06, "z", Color3.fromRGB(196, 170, 96), M.Metal, "Lock")
			trim(m, face, -cw * 0.2, 0, -0.04, 0.3, 0.07, 0.05, DARK, M.Metal, "Pull")
			y += rh
		end
	end
	return m
end

-- The roof ----------------------------------------------------------------------------------------------------

-- The skylight's frame over a hole `w` by `d` in the roof, `cf` the hole's middle on the roof's
-- top: an upstand `kerb` high round it (it collides: you step over it), capped in steel, and
-- the glazing bars that divide it in nx by nz lights (detail: nothing to stand on but the
-- glass, which is the building's own panes). `kerb + 0.02` is where a pane's underside goes.
function LabLooks.skylight(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	nx: number,
	nz: number,
	kerb: number
): Model
	local m = piece("Skylight", parent)
	local t = 0.4
	for _, s in { -1, 1 } do
		local long = solid(m, cf, 0, kerb / 2, s * (d / 2 + t / 2), w + t * 2, kerb, t, PANEL, M.Metal, "Kerb")
		if s < 0 then
			m.PrimaryPart = long
		end
		solid(m, cf, s * (w / 2 + t / 2), kerb / 2, 0, t, kerb, d, PANEL, M.Metal, "Kerb")
		trim(m, cf, 0, kerb + 0.14, s * (d / 2 + 0.12), w + 0.5, 0.28, 0.3, DARK, M.Metal, "Cap")
		trim(m, cf, s * (w / 2 + 0.12), kerb + 0.14, 0, 0.3, 0.28, d + 0.5, DARK, M.Metal, "Cap")
		trim(m, cf, 0, 0.06, s * (d / 2 + t + 0.15), w + t * 2 + 0.6, 0.12, 0.3, STEEL, M.Metal, "Flashing")
		trim(m, cf, s * (w / 2 + t + 0.15), 0.06, 0, 0.3, 0.12, d + t * 2, STEEL, M.Metal, "Flashing")
	end
	for i = 1, nx - 1 do
		local x = -w / 2 + w * i / nx
		trim(m, cf, x, kerb + 0.16, 0, 0.26, 0.36, d, DARK, M.Metal, "GlazingBar")
		trim(m, cf, x, kerb - 0.2, 0, 0.14, 0.4, d, STEEL, M.Metal, "Rafter")
	end
	for j = 1, nz - 1 do
		local z = -d / 2 + d * j / nz
		trim(m, cf, 0, kerb + 0.16, z, w, 0.36, 0.26, DARK, M.Metal, "GlazingBar")
		trim(m, cf, 0, kerb - 0.2, z, w, 0.4, 0.14, STEEL, M.Metal, "Rafter")
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			rod(m, at(cf, sx * (w / 2 + 0.12), kerb + 0.3, sz * (d / 2 + 0.12)), 0.2, 0.08, "y", STEEL, M.Metal, "Bolt")
		end
	end
	return m
end

-- The landing pad painted on the roof, `r` its ring's radius, `cf` its middle on the roof's
-- top: a dark apron, a yellow ring, a plain cross in the middle (no letter), four chevrons
-- pointing in, and a low amber lamp at each corner of the apron. Nothing here collides or
-- stands more than a hand high: a helicopter's skids set down on the roof itself.
function LabLooks.helipad(parent: Instance, cf: CFrame, r: number): Model
	local m = piece("LandingPad", parent)
	local apron = Color3.fromRGB(70, 74, 78)
	m.PrimaryPart = trim(m, cf, 0, 0.02, 0, r * 2 + 2, 0.04, r * 2 + 2, apron, M.Concrete, "PadApron")
	rod(m, at(cf, 0, 0.035, 0), r * 2, 0.05, "y", YELLOW, SMOOTH, "PadRing")
	rod(m, at(cf, 0, 0.045, 0), r * 2 - 1.4, 0.05, "y", apron, M.Concrete, "PadField")
	trim(m, cf, 0, 0.08, 0, r * 0.9, 0.02, 1.0, WHITE, SMOOTH, "PadCross")
	trim(m, cf, 0, 0.08, 0, 1.0, 0.02, r * 0.9, WHITE, SMOOTH, "PadCross")
	for i = 0, 3 do
		local c = at(cf, 0, 0.08, 0) * CFrame.Angles(0, math.rad(i * 90 + 45), 0)
		for _, s in { -1, 1 } do
			trim(
				m,
				at(c, r * 0.62, 0, 0) * CFrame.Angles(0, math.rad(s * 40), 0),
				0,
				0,
				s * 0.6,
				0.4,
				0.02,
				1.6,
				YELLOW,
				SMOOTH,
				"Chevron"
			)
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local p = at(cf, sx * r, 0, sz * r)
			rod(m, at(p, 0, 0.12, 0), 0.6, 0.16, "y", DARK, M.Metal, "LampBase")
			lit(m, at(p, 0, 0.26, 0), 0.34, 0.14, 0.34, AMBER, "Led")
		end
	end
	return m
end

-- A fixed service ladder up a wall, from `cf` (its foot on the ground, the wall's face at local
-- z = 0 and the ladder out at +z) `h` high: two flat rails 1.7 apart and `off` out from the wall,
-- a rung every 1.2, a stand-off bracket to the wall every 5 or so, and from `cage` up a safety
-- cage of hoops and five straps. In sections of 12 studs, a Model each (a blast takes a section).
-- All of it detail: what's climbed is the building's own mark (client Career/Ladders).
function LabLooks.ladder(parent: Instance, cf: CFrame, h: number, off: number, cage: number)
	local y = 0
	while y < h - 0.01 do
		local len = math.min(12, h - y)
		local m = piece("ServiceLadder", parent)
		for i, s in { -1, 1 } do
			local rail = trim(m, cf, s * 0.85, y + len / 2, off, 0.14, len, 0.4, STEEL, M.Metal, "LadderRail")
			if i == 1 then
				m.PrimaryPart = rail
			end
		end
		local ry = math.ceil((y + 0.01) / 1.2) * 1.2
		while ry < y + len do
			if ry > 0.5 then
				rod(m, at(cf, 0, ry, off), 0.14, 1.7, "x", pale(STEEL, 0.2), M.Metal, "Rung")
			end
			ry += 1.2
		end
		for _, by in { y + 1.2, y + len / 2, y + len - 1.2 } do
			for _, s in { -1, 1 } do
				trim(m, cf, s * 0.85, by, off / 2, 0.12, 0.3, off, DARK, M.Metal, "StandOff")
				trim(m, cf, s * 0.85, by, 0.03, 0.4, 0.6, 0.06, DARK, M.Metal, "WallPlate")
			end
		end
		-- (the cage: a hoop every 3 studs, bowed out from the rails, and its straps)
		local from = math.max(y, cage)
		if from < y + len then
			local function arc(a: number, hy: number): Vector3
				return at(cf, math.sin(a) * 1.2, hy, off + math.cos(a) * 2.5).Position
			end
			local hy = math.ceil(from / 3) * 3
			while hy <= y + len do
				for k = 0, 5 do
					local a0, a1 = math.rad(-90 + k * 30), math.rad(-90 + (k + 1) * 30)
					local seg = pipe(m, arc(a0, hy), arc(a1, hy), 0.12, YELLOW, SMOOTH, "CageHoop")
					seg.Shape = Enum.PartType.Block
				end
				hy += 3
			end
			for k = 1, 5 do
				local a = math.rad(-90 + k * 30)
				local lo, hi = arc(a, from), arc(a, y + len)
				local strap = pipe(m, lo, hi, 0.1, YELLOW, SMOOTH, "CageStrap")
				strap.Shape = Enum.PartType.Block
			end
		end
		y += len
	end
end

return LabLooks
