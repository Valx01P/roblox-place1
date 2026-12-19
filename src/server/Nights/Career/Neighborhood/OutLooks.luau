-- ModuleScript → Server.Nights.Career.Neighborhood.OutLooks
-- The new looks of what stands OUTSIDE the town's buildings (2026-12-18): a forecourt's canopy
-- posts, bollards, islands and price sign, the lamp posts, wall lamps and floodlights every
-- landmark has, dumpsters, awnings, and what is fixed to a roof or a wall. The owner: "when i
-- told you to make better assets, for like the stores and whatnot, you missed a lot, like for
-- example outside the gas station, and probably in some other buildings ... just props / decor /
-- furniture outside or inside these buildings, we dont want just simple 3d shapes everywhere of
-- cylinders, spheres or squares".
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS, as Neighborhood/PropLooks', ShopLooks' and
-- LandmarkLooks': with it off nothing here builds anything. Each piece has a kind of its own for
-- Looks.OLD_PROPS (in quotes at each function): listed there, that piece alone is the build it
-- was. A builder calls one where it used to lay its boxes down, and lays them as it always did
-- when the answer is false or nil. The rules are ShopLooks':
--   • what collided still collides, the same size in the same place, and nothing more does:
--     everything added is a detail (Parts.deco: no collisions, no rays, no touches, no shadow).
--     A car, a body and a blast meet what they met;
--   • NO DRAWS from a building's dice; what varies a piece is Parts.own(cf);
--   • one Model a piece (attribute PropLook = "build"), nothing invisible in it and no tag on it.
--     Career/Demolish takes one 18 studs or less across as one rigid piece and a longer one part
--     by part, so what runs the length of a building (a canopy's edge, an awning's ribs) is
--     trim that goes piece by piece, as the boxes it lies on do;
--   • a lamp's lit part stays the part it was (its name, its Light, its place): Career/Brawl's
--     daylight, Career/RoomLights and Career/Ram find it as they did. What's built round it
--     never glows;
--   • a thing a car knocks down (a lamp post: Parts.breakable) keeps its Model: its fittings go
--     into that Model and go down with it;
--   • nothing lettered, no marks, nothing regulated: a price board shows a drop and blank
--     blocks, a pump's number plate is blank.
-- Two shapes of function: one that builds the whole piece, its old body included (true: the
-- builder lays nothing), and one that answers the Model the builder is to lay its old parts
-- into (a holder: the old parts' names, sizes and places are the builder's, untouched).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local C = Parts.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod, ramp = T.solid, T.trim, T.rod, T.ramp
local deco = Parts.deco

local OutLooks = {}

local SMOOTH = M.SmoothPlastic
local STEEL = Color3.fromRGB(150, 152, 154)
local GALV = Color3.fromRGB(168, 172, 176)
local IRON = Color3.fromRGB(52, 54, 58)
local INK = Color3.fromRGB(30, 32, 36)
local WHITE = Color3.fromRGB(236, 236, 232)
local RED = Color3.fromRGB(176, 44, 38)
local AMBER = Color3.fromRGB(226, 160, 44)
local GREEN = Color3.fromRGB(70, 150, 96)
local GLASS = Color3.fromRGB(150, 168, 178)

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- A cylinder from `a` to `b` (world points): a brace, a pipe that leans. A detail.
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
	-- (a Cylinder's axis is its X: lookAt's -Z turned onto it; a run straight up needs another "up")
	local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local c = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), c, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(m: Instance, cf: CFrame, d: number, color: Color3, material: Enum.Material, name: string): Part
	return deco(m, Vector3.new(d, d, d), cf, color, material, { Name = name, Shape = Enum.PartType.Ball })
end

-- A wedge that's a detail, `cf` its centre: its slope rises toward its +Z.
local function wedge(
	m: Instance,
	cf: CFrame,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): WedgePart
	return Parts.wedge(
		m,
		Vector3.new(sx, sy, sz),
		cf,
		color,
		material,
		{ Name = name, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
end

-- Whether a colour is a light one (a band on it is dark, and the other way about).
local function light(c: Color3): boolean
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11 > 0.45
end

-- A holder: the Model `name` a builder lays a piece's old parts into, or nil when `kind` is
-- kept old (the builder then lays them where it always did).
function OutLooks.holder(kind: string, name: string, parent: Instance): Model?
	if not Looks.prop(kind) then
		return nil
	end
	return piece(name, parent)
end

-- What every landmark has (Neighborhood/LandmarkKit) -------------------------------------------------------------

-- "lamppost": a lot's lamp post, round the pole, the arm, the housing and the lens LandmarkKit
-- has just built into `m` (the post's own Model: a car takes it down whole, Career/Ram). `base`
-- is the ground under the pole, `h` its height, `d` the way the arm reaches (world, flat),
-- `arm` how far. A concrete footing, a bolted flange under a wider base section with its
-- handhole cover, a band halfway, a collar and a cap where the arm leaves, a brace under the
-- arm, and the head made a cobra head: a neck, a crowned top, sloped ends, a bezel round the
-- lens and a photocell.
function OutLooks.lampPost(m: Model, base: Vector3, h: number, d: Vector3, arm: number, color: Color3): boolean
	if not Looks.prop("lamppost") then
		return false
	end
	m:SetAttribute("PropLook", "build")
	local f = CFrame.lookAt(base, base + d)
	local deep = dark(color, 0.25)
	rod(m, at(f, 0, 0.2, 0), 1.5, 0.4, "y", C.Concrete, M.Concrete, "Footing")
	rod(m, at(f, 0, 0.46, 0), 1.06, 0.12, "y", deep, M.Metal, "Flange")
	for _, x in { -0.36, 0.36 } do
		for _, z in { -0.36, 0.36 } do
			rod(m, at(f, x, 0.55, z), 0.11, 0.1, "y", GALV, M.Metal, "Bolt")
		end
	end
	rod(m, at(f, 0, 1.27, 0), 0.86, 1.5, "y", color, M.Metal, "BaseSection")
	rod(m, at(f, 0, 2.08, 0), 0.72, 0.12, "y", deep, M.Metal, "Shoulder")
	trim(m, f, 0, 1.3, 0.425, 0.34, 0.62, 0.03, deep, M.Metal, "Handhole")
	rod(m, at(f, 0, 1.5, 0.445), 0.07, 0.03, "z", GALV, M.Metal, "Screw")
	rod(m, at(f, 0, h * 0.5, 0), 0.66, 0.1, "y", deep, M.Metal, "Band")
	rod(m, at(f, 0, h - 0.02, 0), 0.76, 0.4, "y", deep, M.Metal, "Collar")
	rod(m, at(f, 0, h + 0.23, 0), 0.66, 0.1, "y", deep, M.Metal, "Cap")
	ball(m, at(f, 0, h + 0.3, 0), 0.5, color, M.Metal, "Finial")
	pipe(
		m,
		f * Vector3.new(0, h - 1.6, -0.24),
		f * Vector3.new(0, h - 0.14, -arm * 0.62),
		0.14,
		color,
		M.Metal,
		"Brace"
	)
	-- the head (LandmarkKit's housing is 1.8 across, 0.4 high and 0.9 along the arm, 0.3 under it)
	local y = h - 0.3
	trim(m, f, 0, y + 0.08, -(arm - 0.62), 0.42, 0.36, 0.5, C.Lamp, M.Metal, "Neck")
	trim(m, f, 0, y + 0.26, -arm, 1.5, 0.14, 0.76, C.Lamp, M.Metal, "Crown")
	trim(m, f, 0, y + 0.36, -arm, 0.9, 0.08, 0.5, dark(C.Lamp, 0.2), M.Metal, "Crown")
	rod(m, at(f, 0.3, y + 0.46, -arm), 0.2, 0.14, "y", Color3.fromRGB(96, 108, 124), SMOOTH, "Photocell")
	ramp(m, at(f, 1.05, y, -arm), 0.3, 0.4, 0.9, -1, C.Lamp, M.Metal, "HeadEnd")
	ramp(m, at(f, -1.05, y, -arm), 0.3, 0.4, 0.9, 1, C.Lamp, M.Metal, "HeadEnd")
	for _, z in { -0.39, 0.39 } do
		trim(m, f, 0, y - 0.24, -arm + z, 1.56, 0.1, 0.07, deep, M.Metal, "Bezel")
	end
	for _, x in { -0.745, 0.745 } do
		trim(m, f, x, y - 0.24, -arm, 0.07, 0.1, 0.71, deep, M.Metal, "Bezel")
	end
	return true
end

-- "wallpack": the lamp on an outside wall. Answers the Model LandmarkKit lays its box and its
-- lens into (nil: kept old). `cf`: the lamp's middle, -Z out from the wall (the wall's face
-- 0.4 behind it). Round the box: a plate on the wall, a sloped hood, two cheeks, a lip under
-- the lens, a photocell, and its conduit up the wall to an elbow.
function OutLooks.wallPack(parent: Instance, cf: CFrame): Model?
	if not Looks.prop("wallpack") then
		return nil
	end
	local m = piece("WallPack", parent)
	local body = C.Lamp
	local deep = dark(body, 0.3)
	trim(m, cf, 0, 0.05, 0.37, 1.5, 1.3, 0.06, deep, M.Metal, "Plate")
	wedge(m, at(cf, 0, 0.6, 0), 1.34, 0.3, 0.76, body, M.Metal, "Hood")
	for _, x in { -0.63, 0.63 } do
		trim(m, cf, x, 0, 0, 0.06, 0.98, 0.78, deep, M.Metal, "Cheek")
	end
	trim(m, cf, 0, -0.49, -0.12, 1.26, 0.08, 0.56, deep, M.Metal, "Lip")
	rod(m, at(cf, -0.4, 0.71, 0.14), 0.16, 0.12, "y", Color3.fromRGB(96, 108, 124), SMOOTH, "Photocell")
	rod(m, at(cf, 0.36, 1.14, 0.32), 0.12, 0.9, "y", GALV, M.Metal, "Conduit")
	trim(m, cf, 0.36, 1.74, 0.29, 0.42, 0.42, 0.2, GALV, M.Metal, "Box")
	trim(m, cf, 0.36, 1.74, 0.18, 0.34, 0.34, 0.03, dark(GALV, 0.2), M.Metal, "BoxLid")
	trim(m, cf, 0.36, 1.1, 0.34, 0.3, 0.08, 0.12, GALV, M.Metal, "Strap")
	return m
end

-- "floodlight": a lamp head (LandmarkKit's `spot`: the lit block a SpotLight shines from).
-- Answers the Model the head is laid into (nil: kept old). `cf` the head's own (it looks along
-- -Z), `size` its size. A flat one (a canopy's downlight) sits in a can with a bezel round it;
-- a deep one (a flood) wears a housing open at the front, a visor, cooling fins, and hangs in
-- a yoke on a stem.
function OutLooks.lampHead(parent: Instance, cf: CFrame, size: Vector3): Model?
	if not Looks.prop("floodlight") then
		return nil
	end
	local m = piece("LampHead", parent)
	local sx, sy, sz = size.X, size.Y, size.Z
	local body = C.Lamp
	local deep = dark(body, 0.3)
	if sz <= 0.25 then
		trim(m, cf, 0, 0, sz / 2 + 0.07, sx + 0.4, sy + 0.4, 0.14, deep, M.Metal, "Can")
		for _, y in { -(sy / 2 + 0.11), sy / 2 + 0.11 } do
			trim(m, cf, 0, y, 0, sx + 0.44, 0.22, sz + 0.08, GALV, M.Metal, "Bezel")
		end
		for _, x in { -(sx / 2 + 0.11), sx / 2 + 0.11 } do
			trim(m, cf, x, 0, 0, 0.22, sy, sz + 0.08, GALV, M.Metal, "Bezel")
		end
		return m
	end
	for _, y in { -(sy / 2 + 0.03), sy / 2 + 0.03 } do
		trim(m, cf, 0, y, 0.03, sx + 0.12, 0.06, sz + 0.1, body, M.Metal, "Housing")
	end
	for _, x in { -(sx / 2 + 0.03), sx / 2 + 0.03 } do
		trim(m, cf, x, 0, 0.03, 0.06, sy + 0.12, sz + 0.1, body, M.Metal, "Housing")
	end
	trim(m, cf, 0, 0, sz / 2 + 0.05, sx + 0.12, sy + 0.12, 0.1, body, M.Metal, "Housing")
	trim(m, cf, 0, sy / 2 + 0.085, -(sz / 2 + 0.1), sx + 0.2, 0.05, 0.34, deep, M.Metal, "Visor")
	for i = -1, 1 do
		trim(m, cf, i * sx * 0.28, 0, sz / 2 + 0.16, 0.05, sy * 0.8, 0.12, deep, M.Metal, "Fin")
	end
	-- (the yoke hangs plumb whatever way the head is tipped: down to the mast, the base or the
	-- ground it stands on)
	local plumb = CFrame.fromMatrix(cf.Position, cf.RightVector, Vector3.yAxis)
	local reach = math.sqrt((sy / 2) ^ 2 + (sz / 2 + 0.1) ^ 2) + 0.12
	for _, x in { -(sx / 2 + 0.14), sx / 2 + 0.14 } do
		trim(m, plumb, x, -reach / 2, 0, 0.07, reach, 0.22, GALV, M.Metal, "Yoke")
		rod(m, at(plumb, x, 0, 0), 0.26, 0.12, "x", deep, M.Metal, "Knuckle")
	end
	trim(m, plumb, 0, -reach, 0, sx + 0.35, 0.08, 0.26, GALV, M.Metal, "Yoke")
	rod(m, at(plumb, 0, -reach - 0.16, 0), 0.22, 0.3, "y", GALV, M.Metal, "Stem")
	return m
end

-- "lotdumpster": a lidded dumpster on a lot, `w` across by `d` and `h` high; `cf` under its
-- middle, its front -Z (`back`: +Z, one that stands with its back to a wall behind `cf`). The body is the old box (which collides). On it: a band round the rim, two
-- crowned plastic lids with ribs and a grip each on a hinge bar along the back, ribs up the
-- front and the back, guards up the corners, a fork pocket down each side, skids, a drain plug
-- and a blank plate.
function OutLooks.dumpster(
	parent: Instance,
	at0: CFrame,
	w: number,
	d: number,
	h: number,
	color: Color3,
	back: boolean?
): boolean
	if not Looks.prop("lotdumpster") then
		return false
	end
	local m = piece("Dumpster", parent)
	local shade = dark(color, 0.3)
	local lid = Color3.fromRGB(44, 46, 50)
	local hx, hz = w / 2, d / 2
	-- (the body as the old box lay, whichever way the lids open)
	m.PrimaryPart = solid(m, at0, 0, h / 2, 0, w, h, d, color, M.Metal, "Dumpster")
	local cf = if back then at0 * CFrame.Angles(0, math.pi, 0) else at0
	for _, z in { -(hz + 0.04), hz + 0.04 } do
		trim(m, cf, 0, h - 0.14, z, w + 0.16, 0.28, 0.08, shade, M.Metal, "Rim")
		for _, x in { -w / 3, 0, w / 3 } do
			trim(m, cf, x, (h - 0.28) / 2 + 0.1, z, 0.18, h - 0.5, 0.07, shade, M.Metal, "Rib")
		end
	end
	for _, x in { -(hx + 0.04), hx + 0.04 } do
		trim(m, cf, x, h - 0.14, 0, 0.08, 0.28, d, shade, M.Metal, "Rim")
		trim(m, cf, x * 1.035, h * 0.56, 0, 0.36, 0.62, d * 0.86, shade, M.Metal, "ForkPocket")
		for _, z in { -(d * 0.43 + 0.01), d * 0.43 + 0.01 } do
			trim(m, cf, x * 1.035, h * 0.56, z, 0.26, 0.44, 0.03, INK, SMOOTH, "Slot")
		end
		trim(m, cf, x * 1.01, 0.16, 0, 0.14, 0.32, d + 0.1, shade, M.Metal, "Skid")
		for _, z in { -(hz + 0.02), hz + 0.02 } do
			trim(m, cf, x, (h - 0.28) / 2, z, 0.22, h - 0.28, 0.22, shade, M.Metal, "Guard")
		end
	end
	for _, s in { -1, 1 } do
		local lx = s * w / 4
		trim(m, cf, lx, h + 0.05, -0.1, w / 2 - 0.05, 0.1, d + 0.26, lid, M.Plastic, "Lid")
		trim(m, cf, lx, h + 0.11, -0.1, w / 2 - 0.5, 0.06, d - 0.5, dark(lid, 0.15), M.Plastic, "LidCrown")
		for _, x in { -w * 0.13, w * 0.13 } do
			trim(m, cf, lx + x, h + 0.155, -0.1, 0.16, 0.05, d - 0.9, lid, M.Plastic, "LidRib")
		end
		trim(m, cf, lx, h + 0.02, -(hz + 0.26), math.min(1.4, w * 0.22), 0.12, 0.12, IRON, M.Metal, "LidGrip")
		trim(m, cf, lx, h + 0.1, hz + 0.02, 0.5, 0.2, 0.2, IRON, M.Metal, "Hinge")
	end
	rod(m, at(cf, 0, h + 0.1, hz + 0.06), 0.16, w - 0.1, "x", IRON, M.Metal, "HingeBar")
	trim(m, cf, w * 0.2, h * 0.5, -(hz + 0.02), math.min(1.4, w * 0.22), 0.7, 0.05, pale(color, 0.6), SMOOTH, "Plate")
	rod(m, at(cf, -(hx - 0.5), 0.34, -(hz + 0.02)), 0.24, 0.08, "z", IRON, M.Metal, "DrainPlug")
	return true
end

-- "bollard": a steel bollard `h` high and `d` across standing on `cf`. The post is the old
-- cylinder (which collides). On it a domed head, two bands, a collar and a bolted flange.
function OutLooks.bollard(parent: Instance, cf: CFrame, h: number, d: number, color: Color3): boolean
	if not Looks.prop("bollard") then
		return false
	end
	local m = piece("Bollard", parent)
	local base = cf.Position
	local up = CFrame.new(base)
	m.PrimaryPart = Parts.post(m, base, h, d, color, M.Metal)
	local band = if light(color) then INK else Color3.fromRGB(232, 196, 70)
	ball(m, at(up, 0, h, 0), d * 0.99, color, M.Metal, "Dome")
	for _, y in { h - 0.42, h - 0.94 } do
		rod(m, at(up, 0, y, 0), d + 0.03, 0.22, "y", band, SMOOTH, "Band")
	end
	rod(m, at(up, 0, 0.16, 0), d + 0.16, 0.16, "y", dark(color, 0.3), M.Metal, "Collar")
	rod(m, at(up, 0, 0.04, 0), d + 0.56, 0.08, "y", STEEL, M.Metal, "Flange")
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local r = d / 2 + 0.17
		rod(m, at(up, math.cos(a) * r, 0.1, math.sin(a) * r), 0.1, 0.08, "y", GALV, M.Metal, "Bolt")
	end
	return true
end

-- "awning": a flat awning's fittings, round the slab the builder lays: `cf` is the middle
-- of its back edge on the wall, on its underside, its front -Z; `w` across, `d` out, `t` thick.
-- A channel round its three free edges with a line of `accent` on it, ribs across its soffit,
-- tie rods from its front up to plates on the wall (`rise` above it; 0: none. `back`: how far
-- in front of the wall the plates are, on a fascia that deep; `clear`: no rod between these two
-- x, where a sign hangs), and (`drop`: how far down the ground is; nil: none) a downpipe at its
-- right end with its straps and its shoe. A cloth one (`valance`: its colour) has no channel:
-- a valance hangs along its front, scalloped. All of it a detail, piece by piece (an awning
-- runs the width of a building).
function OutLooks.awning(parent: Instance, cf: CFrame, w: number, d: number, t: number, o: { [string]: any }): boolean
	if not Looks.prop("awning") then
		return false
	end
	local m = piece("AwningTrim", parent)
	local color: Color3 = o.color or STEEL
	local edge = dark(color, 0.35)
	if o.valance then
		local cloth: Color3 = o.valance
		trim(m, cf, 0, -0.2, -(d + 0.03), w, 0.5, 0.06, cloth, M.Fabric, "Valance")
		local n = math.max(2, math.floor(w / 2.4 + 0.5))
		for i = 1, n do
			local x = -w / 2 + (i - 0.5) * w / n
			rod(m, at(cf, x, -0.45, -(d + 0.03)), w / n * 0.92, 0.06, "z", cloth, M.Fabric, "Scallop")
		end
		if o.accent then
			trim(m, cf, 0, 0.02, -(d + 0.065), w, 0.07, 0.012, o.accent, M.Metal, "Piping")
		end
		for _, x in { -(w / 2 + 0.03), w / 2 + 0.03 } do
			trim(m, cf, x, -0.2, -d / 2, 0.06, 0.5, d, cloth, M.Fabric, "Valance")
		end
	else
		trim(m, cf, 0, t / 2 - 0.06, -(d + 0.06), w + 0.24, t + 0.3, 0.12, edge, M.Metal, "Channel")
		if o.accent then
			trim(m, cf, 0, t / 2 - 0.06, -(d + 0.125), w + 0.26, 0.12, 0.02, o.accent, SMOOTH, "Line")
		end
		for _, x in { -(w / 2 + 0.06), w / 2 + 0.06 } do
			trim(m, cf, x, t / 2 - 0.06, -d / 2, 0.12, t + 0.3, d, edge, M.Metal, "Channel")
		end
	end
	local ribs = math.max(2, math.floor(w / 3.2 + 0.5))
	for i = 1, ribs - 1 do
		trim(m, cf, -w / 2 + i * w / ribs, -0.05, -d / 2, 0.14, 0.1, d - 0.2, edge, M.Metal, "Rib")
	end
	local rise: number = o.rise or 2.2
	if rise > 0 then
		local back: number = o.back or 0
		local clear: { number }? = o.clear
		local rods = math.max(2, math.floor(w / 7 + 0.5))
		for i = 0, rods - 1 do
			local x = -w / 2 + (i + 0.5) * w / rods
			if clear and x > clear[1] and x < clear[2] then
				continue
			end
			pipe(
				m,
				cf * Vector3.new(x, t, -(d - 0.35)),
				cf * Vector3.new(x, t + rise, -(back + 0.03)),
				0.1,
				GALV,
				M.Metal,
				"TieRod"
			)
			trim(m, cf, x, t + rise, -(back + 0.03), 0.4, 0.4, 0.06, GALV, M.Metal, "WallPlate")
			trim(m, cf, x, t + 0.05, -(d - 0.35), 0.3, 0.1, 0.3, GALV, M.Metal, "Lug")
		end
	end
	local drop: number? = o.drop
	if drop then
		local x = w / 2 - 0.5
		rod(m, at(cf, x, -drop / 2, -0.16), 0.24, drop, "y", GALV, M.Metal, "Downpipe")
		for _, k in { 0.2, 0.6 } do
			trim(m, cf, x, -drop * k, -0.1, 0.36, 0.1, 0.24, edge, M.Metal, "Strap")
		end
		pipe(
			m,
			cf * Vector3.new(x, -drop + 0.2, -0.16),
			cf * Vector3.new(x, -drop + 0.02, -0.56),
			0.24,
			GALV,
			M.Metal,
			"Shoe"
		)
		trim(m, cf, x, -0.1, -0.2, 0.4, 0.2, 0.4, edge, M.Metal, "Hopper")
	end
	return true
end

-- "rooftop": a condenser on a flat roof, `cf` under its middle on the roof, its fan up: two
-- rails, the cabinet with a louvred coil down two sides, a round fan guard over a hub and its
-- blades, a disconnect box with its whip, and two lines run to a boot in the roof. On a roof
-- that was bare, or where a plain box of a unit stood (which didn't collide either): none of
-- it collides.
function OutLooks.condenser(parent: Instance, cf: CFrame, w: number, d: number, h: number): boolean
	if not Looks.prop("rooftop") then
		return false
	end
	local m = piece("Condenser", parent)
	local body = Color3.fromRGB(176, 178, 172)
	local coil = Color3.fromRGB(70, 74, 78)
	for _, x in { -(w / 2 - 0.4), w / 2 - 0.4 } do
		trim(m, cf, x, 0.12, 0, 0.3, 0.24, d + 0.3, IRON, M.Metal, "Rail")
	end
	m.PrimaryPart = trim(m, cf, 0, 0.24 + h / 2, 0, w, h, d, body, M.Metal, "Cabinet")
	for _, z in { -(d / 2 + 0.01), d / 2 + 0.01 } do
		trim(m, cf, 0, 0.24 + h * 0.5, z, w - 0.5, h - 0.5, 0.03, coil, M.Metal, "Coil")
		for i = 1, 5 do
			trim(m, cf, 0, 0.24 + h * i / 6, z * 1.02, w - 0.4, 0.05, 0.04, body, M.Metal, "Louvre")
		end
	end
	local top = 0.24 + h
	local dia = math.min(w, d) - 0.5
	rod(m, at(cf, 0, top + 0.05, 0), dia, 0.1, "y", coil, M.Metal, "FanWell")
	rod(m, at(cf, 0, top + 0.13, 0), 0.5, 0.1, "y", IRON, M.Metal, "Hub")
	for i = 0, 2 do
		local c = at(cf, 0, top + 0.12, 0) * CFrame.Angles(0, math.rad(i * 60), 0)
		trim(m, c, 0, 0, 0, dia - 0.2, 0.03, 0.3, STEEL, M.Metal, "Blade")
	end
	for _, r in { dia, dia * 0.66, dia * 0.33 } do
		for i = 0, 1 do
			local c = at(cf, 0, top + 0.2, 0) * CFrame.Angles(0, math.rad(i * 90), 0)
			trim(m, c, 0, 0, 0, r, 0.03, 0.05, GALV, M.Metal, "Guard")
		end
	end
	trim(m, cf, w / 2 + 0.11, 0.24 + h * 0.62, d * 0.2, 0.22, 0.7, 0.5, STEEL, M.Metal, "Disconnect")
	rod(m, at(cf, w / 2 + 0.11, 0.24 + h * 0.3, d * 0.2), 0.1, h * 0.36, "y", INK, M.Rubber, "Whip")
	for i, z in { -d * 0.25, -d * 0.25 - 0.22 } do
		local dia2 = if i == 1 then 0.2 else 0.1
		rod(
			m,
			at(cf, w / 2 + 0.5, 0.5, z),
			dia2,
			1,
			"x",
			if i == 1 then INK else Color3.fromRGB(170, 110, 70),
			M.Metal,
			"Line"
		)
		rod(
			m,
			at(cf, w / 2 + 1, 0.25, z),
			dia2,
			0.5,
			"y",
			if i == 1 then INK else Color3.fromRGB(170, 110, 70),
			M.Metal,
			"Line"
		)
	end
	trim(m, cf, w / 2 + 1, 0.04, -d * 0.25 - 0.1, 0.7, 0.08, 0.7, IRON, M.Rubber, "Boot")
	return true
end

-- "rooftop" too: a vent through a flat roof, `cf` its foot: a flashing, the stack, a storm
-- collar and a cap on three legs. A new piece: none of it collides.
function OutLooks.roofVent(parent: Instance, cf: CFrame, dia: number, h: number): boolean
	if not Looks.prop("rooftop") then
		return false
	end
	local m = piece("RoofVent", parent)
	trim(m, cf, 0, 0.03, 0, dia + 0.7, 0.06, dia + 0.7, IRON, M.Metal, "Flashing")
	m.PrimaryPart = rod(m, at(cf, 0, h / 2, 0), dia, h, "y", GALV, M.Metal, "Stack")
	rod(m, at(cf, 0, 0.2, 0), dia + 0.22, 0.14, "y", GALV, M.Metal, "Collar")
	for i = 0, 2 do
		local a = math.rad(i * 120)
		rod(m, at(cf, math.cos(a) * dia * 0.4, h + 0.1, math.sin(a) * dia * 0.4), 0.06, 0.22, "y", GALV, M.Metal, "Leg")
	end
	rod(m, at(cf, 0, h + 0.25, 0), dia + 0.36, 0.1, "y", GALV, M.Metal, "Cap")
	rod(m, at(cf, 0, h + 0.33, 0), dia * 0.6, 0.08, "y", GALV, M.Metal, "Cap")
	return true
end

-- "wallmeter": the electric service on an outside wall, `cf` on the wall's face at the meter's
-- middle, -Z out: the meter's socket box with its glass dome and a dial, the service conduit
-- up to a weatherhead (`up` above the meter), a breaker box beside it with a hasp, and the
-- ground rod's lead down to the ground (`down` below). A new piece: none of it collides.
function OutLooks.meter(parent: Instance, cf: CFrame, up: number, down: number): boolean
	if not Looks.prop("wallmeter") then
		return false
	end
	local m = piece("Meter", parent)
	local box = Color3.fromRGB(132, 136, 138)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.14, 0.9, 1.3, 0.28, box, M.Metal, "Socket")
	rod(m, at(cf, 0, 0.14, -0.36), 0.62, 0.18, "z", GLASS, M.Glass, "Dome").Transparency = 0.35
	rod(m, at(cf, 0, 0.14, -0.3), 0.54, 0.04, "z", WHITE, SMOOTH, "Dial")
	trim(m, cf, 0, 0.14, -0.325, 0.36, 0.05, 0.01, INK, SMOOTH, "Counter")
	rod(m, at(cf, 0, 0.14, -0.455), 0.66, 0.03, "z", STEEL, M.Metal, "Ring")
	rod(m, at(cf, 0, 0.65 + up / 2, -0.12), 0.2, up, "y", GALV, M.Metal, "Conduit")
	trim(m, cf, 0, 0.65 + up + 0.12, -0.2, 0.3, 0.26, 0.42, GALV, M.Metal, "Weatherhead")
	for _, k in { 0.3, 0.8 } do
		trim(m, cf, 0, 0.65 + up * k, -0.08, 0.36, 0.08, 0.18, STEEL, M.Metal, "Strap")
	end
	trim(m, cf, 1.05, -0.05, -0.12, 0.8, 1.1, 0.24, box, M.Metal, "Breakers")
	trim(m, cf, 1.05, -0.05, -0.25, 0.68, 0.98, 0.02, dark(box, 0.12), M.Metal, "Door")
	trim(m, cf, 1.36, -0.05, -0.27, 0.06, 0.2, 0.04, STEEL, M.Metal, "Hasp")
	rod(m, at(cf, 0.5, -0.2, -0.1), 0.12, 0.3, "x", GALV, M.Metal, "Nipple")
	rod(m, at(cf, -0.3, -0.65 - down / 2, -0.06), 0.06, down, "y", Color3.fromRGB(150, 104, 66), M.Metal, "Ground")
	return true
end

-- A house's side wall (Neighborhood/Houses) ----------------------------------------------------------------------
-- A house's walls were bare siding between the windows. Two pieces fixed to a side wall, both
-- new (none of either collides) and both off the ground a body walks on: the meter lies inside
-- the 0.9 studs the sills stand out, and the air conditioning's unit hangs over head height.

-- "housemeter": a house's electric service, `cf` on the siding's face at the meter's middle,
-- -Z out and +X along the wall; `down`: how far under that the ground is. The meter's socket
-- with its sealed cover, its glass and its dial; the feed up out of the ground in its conduit
-- (a house's comes underground: no wire hangs off the wall); the main switch beside it, its
-- door on two hinges under a drip cap, and a branch from it up and into the wall; the earth
-- lead down to its rod; the phone line's box, its cable up out of the ground and its lead into
-- the wall. `worn`: a run-down house's, rusted. Kept old: the bare wall.
function OutLooks.houseMeter(parent: Instance, cf: CFrame, down: number, worn: boolean?): boolean
	if not Looks.prop("housemeter") then
		return false
	end
	local m = piece("HouseMeter", parent)
	local box = Color3.fromRGB(132, 136, 138)
	local zinc = GALV
	if worn then
		box = box:Lerp(Color3.fromRGB(116, 78, 56), 0.4)
		zinc = GALV:Lerp(Color3.fromRGB(116, 78, 56), 0.3)
	end
	local lid = dark(box, 0.14)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.21, 0.95, 1.4, 0.42, box, M.Metal, "Socket")
	trim(m, cf, 0, 0.73, -0.23, 1.03, 0.05, 0.5, lid, M.Metal, "DripCap")
	trim(m, cf, 0, -0.4, -0.43, 0.8, 0.5, 0.03, lid, M.Metal, "Cover")
	trim(m, cf, 0.3, -0.4, -0.455, 0.07, 0.14, 0.03, STEEL, M.Metal, "Seal")
	rod(m, at(cf, 0, 0.24, -0.45), 0.72, 0.08, "z", STEEL, M.Metal, "Ring")
	rod(m, at(cf, 0, 0.24, -0.6), 0.62, 0.24, "z", GLASS, M.Glass, "Dome")
	rod(m, at(cf, 0, 0.24, -0.725), 0.5, 0.02, "z", WHITE, SMOOTH, "Dial")
	trim(m, cf, 0, 0.33, -0.74, 0.3, 0.07, 0.01, INK, SMOOTH, "Counter")
	trim(m, cf, 0, 0.14, -0.74, 0.24, 0.03, 0.012, Color3.fromRGB(96, 98, 102), M.Metal, "Wheel")
	-- the feed, up out of the ground
	local feed = down - 0.7
	rod(m, at(cf, 0, -0.7 - feed / 2, -0.3), 0.26, feed, "y", zinc, M.Metal, "Feed")
	rod(m, at(cf, 0, -0.78, -0.3), 0.36, 0.16, "y", box, M.Metal, "Hub")
	rod(m, at(cf, 0, -down + 0.3, -0.3), 0.36, 0.6, "y", Color3.fromRGB(86, 88, 92), M.Plastic, "Sleeve")
	for _, y in { -1.5, -2.7 } do
		trim(m, cf, 0, y, -0.22, 0.56, 0.1, 0.44, STEEL, M.Metal, "Strap")
	end
	-- the main switch, and its branch into the wall
	trim(m, cf, 1.15, -0.1, -0.17, 0.9, 1.5, 0.34, box, M.Metal, "Panel")
	trim(m, cf, 1.15, 0.68, -0.19, 0.98, 0.05, 0.42, lid, M.Metal, "DripCap")
	trim(m, cf, 1.15, -0.12, -0.355, 0.78, 1.34, 0.03, lid, M.Metal, "PanelDoor")
	trim(m, cf, 0.8, -0.12, -0.38, 0.07, 0.24, 0.04, STEEL, M.Metal, "Hasp")
	for _, y in { -0.62, 0.38 } do
		trim(m, cf, 1.57, y, -0.37, 0.07, 0.22, 0.07, STEEL, M.Metal, "Hinge")
	end
	rod(m, at(cf, 0.6, -0.3, -0.2), 0.16, 0.3, "x", zinc, M.Metal, "Nipple")
	-- (not named Branch: Career/Demolish never moves a part of that name, a tree's, and a blast
	-- that took the wall left this one run of conduit standing in the air)
	rod(m, at(cf, 1.3, 1.45, -0.14), 0.16, 1.55, "y", zinc, M.Metal, "Riser")
	trim(m, cf, 1.3, 1.02, -0.1, 0.36, 0.08, 0.2, STEEL, M.Metal, "Strap")
	trim(m, cf, 1.3, 2.32, -0.13, 0.24, 0.36, 0.26, zinc, M.Metal, "Elbow")
	trim(m, cf, 1.3, 2.32, -0.265, 0.18, 0.28, 0.02, dark(zinc, 0.2), M.Metal, "ElbowLid")
	-- the earth lead and its rod
	local copper = Color3.fromRGB(150, 104, 66)
	-- (the thin runs are square bars: a round one is 96 triangles, and at this size none shows)
	trim(m, cf, -0.34, -0.7 - feed / 2, -0.22, 0.05, feed, 0.05, copper, M.Metal, "Ground")
	for _, y in { -1.9, -3.1 } do
		trim(m, cf, -0.34, y, -0.13, 0.14, 0.05, 0.26, STEEL, M.Metal, "Clip")
	end
	rod(m, at(cf, -0.34, -down + 0.22, -0.3), 0.12, 0.44, "y", zinc, M.Metal, "GroundRod")
	trim(m, cf, -0.34, -down + 0.36, -0.27, 0.2, 0.1, 0.22, Color3.fromRGB(170, 140, 84), M.Metal, "Clamp")
	-- the phone line's box
	local shell = Color3.fromRGB(196, 196, 188)
	trim(m, cf, -1.05, -0.5, -0.1, 0.62, 0.8, 0.2, shell, SMOOTH, "PhoneBox")
	trim(m, cf, -1.05, -0.5, -0.21, 0.52, 0.68, 0.02, dark(shell, 0.1), SMOOTH, "PhoneLid")
	trim(m, cf, -0.82, -0.5, -0.225, 0.05, 0.16, 0.03, dark(shell, 0.35), SMOOTH, "Latch")
	local drop = down - 0.9
	trim(m, cf, -1.05, -0.9 - drop / 2, -0.2, 0.07, drop, 0.07, INK, M.Rubber, "Cable")
	trim(m, cf, -1.22, 0.2, -0.06, 0.05, 0.62, 0.05, INK, M.Rubber, "Lead")
	trim(m, cf, -1.22, 0.5, -0.03, 0.13, 0.13, 0.06, dark(shell, 0.3), SMOOTH, "Grommet")
	return true
end

-- "houseac": the outdoor unit of a house's air conditioning, hung on the wall on two brackets:
-- `cf` on the siding's face under the middle of the cabinet's foot, -Z out and +X along the
-- wall. The brackets, each an arm on a wall plate with a brace under it, and the rubber feet on
-- them; the cabinet under its lid, the fan's round well in its face with its blades, its hub
-- and the guard's bars over them, the seam of its service panel and a grip in it, the coil's
-- louvres down one end; at the other the valve cover, the two lines out of it to the wall and
-- up it in their trunking, the switch box over that and its whip down to the unit. Kept old:
-- the bare wall.
function OutLooks.houseAC(parent: Instance, cf: CFrame): boolean
	if not Looks.prop("houseac") then
		return false
	end
	local m = piece("HouseAC", parent)
	local body = Color3.fromRGB(206, 208, 200)
	local coil = Color3.fromRGB(62, 66, 70)
	local w, h, d = 2.9, 1.9, 1.05
	local back = 0.3 -- the cabinet stands this far off the wall
	local zc, zf = -(back + d / 2), -(back + d)
	for _, x in { -1, 1 } do
		trim(m, cf, x, -0.5, -0.04, 0.14, 1.3, 0.08, IRON, M.Metal, "WallPlate")
		trim(m, cf, x, -0.07, -0.82, 0.14, 0.1, 1.56, IRON, M.Metal, "Arm")
		pipe(m, cf * Vector3.new(x, -1.05, -0.08), cf * Vector3.new(x, -0.12, -1.3), 0.09, IRON, M.Metal, "Brace")
		for _, z in { -0.52, -1.14 } do
			trim(m, cf, x, 0.01, z, 0.3, 0.06, 0.24, INK, M.Rubber, "Foot")
		end
	end
	local y0 = 0.04
	local mid = y0 + h / 2
	m.PrimaryPart = trim(m, cf, 0, mid, zc, w, h, d, body, M.Metal, "Cabinet")
	trim(m, cf, 0, y0 + h + 0.03, zc, w + 0.08, 0.06, d + 0.08, pale(body, 0.2), M.Metal, "Lid")
	trim(m, cf, 0, y0 + 0.05, zf - 0.005, w + 0.02, 0.1, 0.03, dark(body, 0.15), M.Metal, "Kick")
	-- the fan, in the face
	local fan = at(cf, -0.42, mid, zf)
	rod(m, at(fan, 0, 0, -0.01), 1.68, 0.04, "z", dark(body, 0.14), M.Metal, "Bezel")
	rod(m, at(fan, 0, 0, -0.03), 1.5, 0.03, "z", coil, M.Metal, "FanWell")
	for i = 0, 2 do
		local c = at(fan, 0, 0, -0.05) * CFrame.Angles(0, 0, math.rad(i * 60 + 15))
		trim(m, c, 0, 0, 0, 1.36, 0.26, 0.02, Color3.fromRGB(104, 108, 112), M.Metal, "Blade")
	end
	rod(m, at(fan, 0, 0, -0.07), 0.42, 0.05, "z", body, M.Metal, "Hub")
	for i = 0, 3 do
		local c = at(fan, 0, 0, -0.09) * CFrame.Angles(0, 0, math.rad(i * 45))
		trim(m, c, 0, 0, 0, 1.5, 0.035, 0.03, GALV, M.Metal, "Guard")
	end
	-- the service panel beside it
	trim(m, cf, 0.62, mid, zf - 0.005, 0.03, h - 0.12, 0.02, dark(body, 0.3), M.Metal, "Seam")
	trim(m, cf, 1.04, mid + 0.5, zf - 0.005, 0.5, 0.12, 0.02, dark(body, 0.35), M.Metal, "Grip")
	trim(m, cf, 1.04, mid - 0.45, zf - 0.005, 0.46, 0.3, 0.015, Color3.fromRGB(172, 176, 178), M.Metal, "Plate")
	-- the coil, down the far end
	trim(m, cf, -(w / 2 + 0.005), mid, zc, 0.03, h - 0.4, d - 0.3, coil, M.Metal, "Coil")
	for i = 1, 6 do
		trim(
			m,
			cf,
			-(w / 2 + 0.02),
			y0 + 0.2 + (h - 0.4) * (i - 0.5) / 6,
			zc,
			0.03,
			0.05,
			d - 0.2,
			body,
			M.Metal,
			"Louvre"
		)
	end
	-- the valves, the lines to the wall and up it, the switch and its whip
	trim(m, cf, w / 2 + 0.06, y0 + 0.5, zc - 0.1, 0.12, 0.7, 0.5, dark(body, 0.1), M.Metal, "ValveCover")
	local wallX = w / 2 + 0.46
	for i, y in { y0 + 0.36, y0 + 0.6 } do
		local dia = if i == 1 then 0.16 else 0.08
		local color = if i == 1 then INK else Color3.fromRGB(170, 110, 70)
		pipe(
			m,
			cf * Vector3.new(w / 2 + 0.1, y, zc - 0.1),
			cf * Vector3.new(wallX, y, zc - 0.1),
			dia,
			color,
			M.Metal,
			"Line"
		)
		pipe(
			m,
			cf * Vector3.new(wallX, y, zc - 0.1 - dia / 2),
			cf * Vector3.new(wallX, y, -0.1),
			dia,
			color,
			M.Metal,
			"Line"
		)
	end
	trim(m, cf, wallX, y0 + 1.3, -0.11, 0.32, 2.2, 0.22, pale(body, 0.2), SMOOTH, "Trunking")
	trim(m, cf, wallX, y0 + 0.17, -0.12, 0.36, 0.1, 0.26, body, SMOOTH, "TrunkingFoot")
	trim(m, cf, wallX, y0 + 2.9, -0.12, 0.56, 0.8, 0.24, Color3.fromRGB(132, 136, 138), M.Metal, "Switch")
	trim(m, cf, wallX, y0 + 2.9, -0.25, 0.46, 0.68, 0.02, Color3.fromRGB(112, 116, 118), M.Metal, "SwitchLid")
	trim(m, cf, wallX + 0.2, y0 + 2.9, -0.27, 0.05, 0.18, 0.03, STEEL, M.Metal, "Hasp")
	local whip = {
		cf * Vector3.new(wallX + 0.2, y0 + 2.5, -0.14),
		cf * Vector3.new(wallX + 0.24, y0 + 1.2, -0.3),
		cf * Vector3.new(wallX + 0.1, y0 + 0.9, zc + 0.1),
		cf * Vector3.new(w / 2 + 0.1, y0 + 0.82, zc),
	}
	for i = 1, #whip - 1 do
		pipe(m, whip[i], whip[i + 1], 0.1, INK, M.Rubber, "Whip")
	end
	return true
end

-- A shop's front (Neighborhood/TechShop, JewelryStore, Boutique) ---------------------------------------------

-- What a shop sells, as a plain shape `k` times life size in one colour, no letters: `c` its
-- middle on the sign's face, the face -Z. Kinds: "phone", "laptop", "screen", "ring", "gem",
-- "hanger", "bag". `ground`: the sign's own colour, for what's cut out of a shape. `lit`: the
-- shape glows (a lit sign's: Neon, and named "LightBox" as the box behind it is, so Career/Brawl's
-- daylight puts it out with the box).
local function glyph(m: Model, c: CFrame, kind: string, k: number, ink: Color3, ground: Color3, lit: boolean?)
	local z, z2 = -0.012, -0.03
	local function look(color: Color3?): (Color3, Enum.Material, string)
		if lit and color == nil then
			return ink, M.Neon, "LightBox"
		end
		return color or ink, SMOOTH, "Sign"
	end
	local function bar(x: number, y: number, sx: number, sy: number, color: Color3?, turn: number?, zz: number?)
		local cf = at(c, x * k, y * k, zz or z)
		if turn then
			cf *= CFrame.Angles(0, 0, math.rad(turn))
		end
		local col, mat, name = look(color)
		deco(m, Vector3.new(sx * k, sy * k, 0.024), cf, col, mat, { Name = name })
	end
	local function disc(x: number, y: number, dia: number, color: Color3?, zz: number?)
		local col, mat, name = look(color)
		rod(m, at(c, x * k, y * k, zz or z), dia * k, 0.024, "z", col, mat, name)
	end
	if kind == "phone" then
		bar(0, 0, 0.5, 0.92)
		bar(0, 0.05, 0.4, 0.66, ground, nil, z2)
		disc(0, -0.37, 0.08, ground, z2)
	elseif kind == "laptop" then
		bar(0, 0.1, 0.96, 0.62)
		bar(0, 0.1, 0.84, 0.5, ground, nil, z2)
		bar(0, -0.28, 1.26, 0.1)
	elseif kind == "screen" then
		bar(0, 0.1, 1.2, 0.7)
		bar(0, 0.1, 1.08, 0.58, ground, nil, z2)
		bar(0, -0.31, 0.12, 0.14)
		bar(0, -0.4, 0.5, 0.06)
	elseif kind == "ring" then
		disc(0, -0.1, 0.7)
		disc(0, -0.1, 0.5, ground, z2)
		bar(0, 0.33, 0.24, 0.24, nil, 45)
	elseif kind == "gem" then
		-- (a cut stone from the side: the table and its crown, a girdle, and the pavilion down
		-- to its point as three bars each side, stepped in)
		bar(0, 0.3, 0.5, 0.1)
		bar(0, 0.2, 0.74, 0.12)
		bar(0, 0.08, 0.96, 0.14)
		for i = 1, 4 do
			bar(0, 0.08 - i * 0.12, 0.96 - i * 0.22, 0.13)
		end
		bar(0, 0.08, 0.6, 0.03, ground, nil, z2)
	elseif kind == "hanger" then
		disc(0, 0.34, 0.2)
		disc(0, 0.34, 0.11, ground, z2)
		bar(0, 0.2, 0.06, 0.14)
		for _, s in { -1, 1 } do
			bar(s * 0.3, 0.02, 0.66, 0.07, nil, -s * 22)
		end
		bar(0, -0.12, 1.2, 0.07)
	else
		disc(0, 0.24, 0.5)
		disc(0, 0.24, 0.36, ground, z2)
		bar(0, -0.1, 0.8, 0.62, nil, nil, z2 - 0.006)
		bar(0, 0.12, 0.16, 0.08, ground, nil, z2 - 0.014)
	end
end

-- "shopsign": the fittings of the sign over a shop's door, round the box or the plate the
-- builder lays (a lit box, or the boutique's brass plate: no lettering on either). `cf` the
-- middle of its face, the face -Z; `w` by `h`, `t` thick. A frame round it, a standoff behind
-- each end (not a thin plate's, which lies on its wall), and along its face what the shop sells as plain shapes (`kinds`, as `glyph`), in
-- `ink` on `ground`. `lit` (a lit box): a dark face of `ground` stands on the box, a lit border
-- of the box left round it, and the shapes glow in `ink` (the box's own colour) on that face:
-- dark shapes on a glowing box were lost in its glare. All of it a detail.
function OutLooks.shopSign(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	t: number,
	kinds: { string },
	ink: Color3,
	ground: Color3,
	frame: Color3,
	lit: boolean?
): boolean
	if not Looks.prop("shopsign") then
		return false
	end
	local m = piece("ShopSign", parent)
	for _, y in { -(h / 2 + 0.05), h / 2 + 0.05 } do
		trim(m, cf, 0, y, t / 2 - 0.04, w + 0.2, 0.1, t + 0.12, frame, M.Metal, "Frame")
	end
	for _, x in { -(w / 2 + 0.05), w / 2 + 0.05 } do
		trim(m, cf, x, 0, t / 2 - 0.04, 0.1, h, t + 0.12, frame, M.Metal, "Frame")
		if t >= 0.2 then
			trim(m, cf, x * 0.9, 0, t + 0.06, 0.3, h * 0.5, 0.2, frame, M.Metal, "Standoff")
		end
	end
	local face = cf
	local k = h * 0.8
	if lit then
		trim(m, cf, 0, 0, -0.03, w - 0.5, h - 0.44, 0.06, ground, SMOOTH, "Face")
		face = at(cf, 0, 0, -0.06)
		k = (h - 0.44) * 0.86
	end
	local n = #kinds
	for i, kind in kinds do
		glyph(m, at(face, -w / 2 + (i - 0.5) * w / n, 0, 0), kind, k, ink, ground, lit)
	end
	return true
end

-- "shopplanter": a planter by a shop's door, `w` square and `h` high on `cf`, a clipped ball
-- `dia` across over it. The box and the ball are the old ones (which collide). On the box a
-- plinth, a moulded rim and a panel in each face, soil in it, and on the ball a second,
-- smaller, over it.
function OutLooks.planter(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	dia: number,
	color: Color3,
	leaf: Color3
): boolean
	if not Looks.prop("shopplanter") then
		return false
	end
	local m = piece("Planter", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, w, color, SMOOTH, "Planter")
	local top = Parts.part(m, Vector3.new(dia, dia, dia), at(cf, 0, h + dia / 2 - 0.1, 0), leaf, M.Grass, {
		Name = "Topiary",
		Shape = Enum.PartType.Ball,
	})
	local trimC = pale(color, 0.12)
	trim(m, cf, 0, 0.06, 0, w + 0.14, 0.12, w + 0.14, trimC, SMOOTH, "Plinth")
	trim(m, cf, 0, h - 0.06, 0, w + 0.18, 0.12, w + 0.18, trimC, SMOOTH, "Rim")
	trim(m, cf, 0, h - 0.16, 0, w + 0.08, 0.08, w + 0.08, trimC, SMOOTH, "Rim")
	for i = 0, 3 do
		local f = cf * CFrame.Angles(0, i * math.rad(90), 0)
		trim(m, f, 0, h / 2, -(w / 2 + 0.01), w - 0.5, h - 0.56, 0.02, trimC, SMOOTH, "Panel")
		trim(m, f, 0, h / 2, -(w / 2 + 0.022), w - 0.7, h - 0.76, 0.012, color, SMOOTH, "Panel")
	end
	trim(m, cf, 0, h + 0.01, 0, w - 0.2, 0.03, w - 0.2, Color3.fromRGB(58, 44, 34), M.Ground, "Soil")
	local crown = dia * 0.56
	ball(m, at(top.CFrame, 0, dia / 2 + crown * 0.3, 0), crown, leaf, M.Grass, "Topiary")
	return true
end

-- The gas station's forecourt (Neighborhood/GasStation) -------------------------------------------------------

-- "canopy": a canopy post, `w` square and `h` high on `cf` (the island's top under it; the
-- lanes are at its ±X, the island runs along its Z). The post is the old one (which collides).
-- Round it: a concrete plinth, a crash sleeve in yellow with two black bands under a cap, a
-- seam up two faces, a band of `accent` and a capital under the canopy, and a blank number
-- plate facing each lane. `o` says what else is on it, each on the side named (1 or -1):
-- box (a fire extinguisher's cabinet, on an X face), wash (a windscreen station: a towel box
-- over a bucket and its squeegee, on an X face), pipe (the canopy's downpipe, on a Z face).
function OutLooks.canopyColumn(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	color: Color3,
	accent: Color3,
	o: { [string]: number }
): boolean
	if not Looks.prop("canopy") then
		return false
	end
	local m = piece("CanopyColumn", parent)
	local hw = w / 2
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, w, color, M.Metal, "CanopyColumn")
	trim(m, cf, 0, 0.18, 0, w + 0.5, 0.36, w + 0.5, C.Concrete, M.Concrete, "Plinth")
	trim(m, cf, 0, 1.46, 0, w + 0.22, 2.2, w + 0.22, C.Yellow, M.Metal, "Sleeve")
	for _, y in { 0.95, 1.95 } do
		trim(m, cf, 0, y, 0, w + 0.25, 0.26, w + 0.25, INK, SMOOTH, "SleeveBand")
	end
	trim(m, cf, 0, 2.6, 0, w + 0.32, 0.08, w + 0.32, IRON, M.Metal, "SleeveCap")
	for _, z in { -(hw + 0.006), hw + 0.006 } do
		trim(m, cf, 0, 2.64 + (h - 4.4) / 2, z, 0.05, h - 4.4, 0.014, dark(color, 0.3), M.Metal, "Seam")
	end
	trim(m, cf, 0, h - 1.5, 0, w + 0.06, 0.5, w + 0.06, accent, SMOOTH, "Band")
	trim(m, cf, 0, h - 0.5, 0, w + 0.5, 0.3, w + 0.5, pale(color, 0.2), M.Metal, "Capital")
	trim(m, cf, 0, h - 0.12, 0, w + 1.0, 0.24, w + 1.0, pale(color, 0.2), M.Metal, "Capital")
	for _, s in { -1, 1 } do
		rod(m, at(cf, s * (hw + 0.012), 8.2, 0), 0.86, 0.024, "x", accent, SMOOTH, "PlateRim")
		rod(m, at(cf, s * (hw + 0.02), 8.2, 0), 0.7, 0.024, "x", WHITE, SMOOTH, "Plate")
	end
	if o.box then
		-- (a turn about Y: the fitting's own front, -Z, out along the face it's on)
		local f = cf * CFrame.Angles(0, -o.box * math.rad(90), 0)
		local z = -(hw + 0.14)
		trim(m, f, 0, 4.3, z, 0.66, 1.2, 0.28, RED, M.Metal, "ExtinguisherBox")
		trim(m, f, 0, 4.36, z - 0.142, 0.44, 0.7, 0.012, GLASS, M.Glass, "ExtinguisherWindow").Transparency = 0.4
		rod(m, at(f, 0, 4.3, z - 0.06), 0.2, 0.5, "y", RED, SMOOTH, "Extinguisher")
		rod(m, at(f, 0, 4.62, z - 0.06), 0.09, 0.14, "y", INK, SMOOTH, "ExtinguisherNeck")
		trim(m, f, 0.24, 3.88, z - 0.15, 0.1, 0.14, 0.03, STEEL, M.Metal, "Latch")
		trim(m, f, 0, 4.93, z, 0.7, 0.06, 0.32, dark(RED, 0.3), M.Metal, "BoxCap")
	end
	if o.wash then
		local f = cf * CFrame.Angles(0, -o.wash * math.rad(90), 0)
		local z = -(hw + 0.16)
		local blue = Color3.fromRGB(44, 62, 96)
		trim(m, f, 0, 5.0, z, 0.72, 0.84, 0.32, STEEL, M.Metal, "TowelBox")
		trim(m, f, 0, 4.55, z - 0.02, 0.34, 0.2, 0.02, WHITE, SMOOTH, "Towel")
		trim(m, f, 0, 5.1, z - 0.165, 0.5, 0.3, 0.012, dark(STEEL, 0.4), SMOOTH, "TowelWindow")
		trim(m, f, 0, 3.3, z - 0.1, 0.62, 0.8, 0.46, blue, M.Plastic, "Bucket")
		trim(m, f, 0, 3.72, z - 0.1, 0.7, 0.07, 0.54, dark(blue, 0.3), M.Plastic, "BucketRim")
		pipe(
			m,
			f * Vector3.new(0.12, 3.4, z - 0.12),
			f * Vector3.new(0.24, 4.5, z - 0.26),
			0.06,
			AMBER,
			M.Plastic,
			"Squeegee"
		)
		trim(
			m,
			at(f, 0.245, 4.54, z - 0.27) * CFrame.Angles(0, 0, math.rad(-6)),
			0,
			0,
			0,
			0.5,
			0.08,
			0.06,
			INK,
			M.Rubber,
			"Blade"
		)
	end
	if o.pipe then
		local z = o.pipe * (hw + 0.13)
		rod(m, at(cf, 0, 2.7 + (h - 3.4) / 2, z), 0.22, h - 3.4, "y", GALV, M.Metal, "Downpipe")
		for _, k in { 0.25, 0.55, 0.85 } do
			trim(m, cf, 0, 2.7 + (h - 3.4) * k, z - o.pipe * 0.04, 0.34, 0.08, 0.2, STEEL, M.Metal, "Strap")
		end
		pipe(m, cf * Vector3.new(0, 2.76, z), cf * Vector3.new(0.3, 2.56, z), 0.22, GALV, M.Metal, "Shoe")
	end
	return true
end

-- "canopy" too: what a flat forecourt canopy is finished with, round the slab and the fascia
-- the builder lays. `cf` the middle of its underside; `w` by `d`; the fascia hangs 0.4 under
-- it and stands `rise` over it, 0.3 thick. Seams across the soffit, a drip edge under the
-- fascia and a coping on it, and a capping up each corner. A detail, piece by piece.
function OutLooks.canopy(parent: Instance, cf: CFrame, w: number, d: number, rise: number, color: Color3): boolean
	if not Looks.prop("canopy") then
		return false
	end
	local m = piece("CanopyTrim", parent)
	local seam = dark(color, 0.22)
	local n = math.max(2, math.floor(w / 4 + 0.5))
	for i = 1, n - 1 do
		trim(m, cf, -w / 2 + i * w / n, -0.012, 0, 0.07, 0.024, d - 0.1, seam, SMOOTH, "Seam")
	end
	for _, z in { -d / 4, d / 4 } do
		trim(m, cf, 0, -0.01, z, w - 0.1, 0.02, 0.07, seam, SMOOTH, "Seam")
	end
	for _, y in { -0.43, rise + 0.03 } do
		local name = if y < 0 then "DripEdge" else "Coping"
		for _, z in { -(d / 2 + 0.15), d / 2 + 0.15 } do
			trim(m, cf, 0, y, z, w + 0.76, 0.06, 0.42, IRON, M.Metal, name)
		end
		for _, x in { -(w / 2 + 0.15), w / 2 + 0.15 } do
			trim(m, cf, x, y, 0, 0.42, 0.06, d - 0.06, IRON, M.Metal, name)
		end
	end
	for _, x in { -(w / 2 + 0.15), w / 2 + 0.15 } do
		for _, z in { -(d / 2 + 0.15), d / 2 + 0.15 } do
			trim(m, cf, x, (rise - 0.4) / 2, z, 0.46, rise + 0.46, 0.46, pale(color, 0.1), M.Metal, "Capping")
		end
	end
	return true
end

-- "pumpisland": a pump island `w` by `len` and `h` high, `cf` under its middle. The kerb is
-- the old block (which collides). On it: a kerb line in yellow round its top with black
-- blocks across each end, a steel angle along each long edge, and a plate under each pump
-- (`pumps`: where each stands along the island, and `pw` by `pl` its foot).
function OutLooks.island(
	parent: Instance,
	cf: CFrame,
	w: number,
	len: number,
	h: number,
	color: Color3,
	pumps: { number },
	pw: number,
	pl: number
): boolean
	if not Looks.prop("pumpisland") then
		return false
	end
	local m = piece("Island", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, len, color, M.Concrete, "Island")
	for _, z in { -(len / 2 + 0.006), len / 2 + 0.006 } do
		trim(m, cf, 0, h - 0.11, z, w + 0.03, 0.22, 0.03, C.Yellow, SMOOTH, "KerbLine")
		for _, x in { -w * 0.3, 0, w * 0.3 } do
			trim(m, cf, x, h - 0.11, z * 1.002, w * 0.13, 0.22, 0.034, INK, SMOOTH, "KerbBlock")
		end
	end
	for _, x in { -(w / 2 + 0.006), w / 2 + 0.006 } do
		trim(m, cf, x, h - 0.11, 0, 0.03, 0.22, len + 0.03, C.Yellow, SMOOTH, "KerbLine")
		trim(m, cf, x * 0.94, h + 0.015, 0, 0.1, 0.03, len - 0.5, STEEL, M.Metal, "Angle")
	end
	for _, z in pumps do
		trim(m, cf, 0, h + 0.025, z, pw + 0.3, 0.05, pl + 0.3, IRON, M.DiamondPlate, "PumpPlate")
	end
	return true
end

-- "tankvents": what says there are tanks under a forecourt. `cf` the ground where the vent
-- rack stands (its pipes in a row along X): three vent pipes up a braced post, each with its
-- cap, and (`lids`: where each lies on the paving) the tanks' fill covers, a ring and
-- a lid in a colour each. New pieces: none of it collides (a body and a car pass the pipes).
function OutLooks.tankVents(parent: Instance, cf: CFrame, h: number, lids: { CFrame })
	if not Looks.prop("tankvents") then
		return
	end
	local m = piece("TankVents", parent)
	trim(m, cf, 0, 0.1, 0, 2.6, 0.2, 1.0, C.Concrete, M.Concrete, "Pad")
	m.PrimaryPart = trim(m, cf, 0, h * 0.34, 0.2, 0.22, h * 0.68, 0.22, IRON, M.Metal, "Post")
	for _, y in { h * 0.3, h * 0.62 } do
		trim(m, cf, 0, y, 0.06, 2.0, 0.12, 0.08, IRON, M.Metal, "Rack")
	end
	for i, x in { -0.7, 0, 0.7 } do
		local top = h - (i - 1) * 0.5
		rod(m, at(cf, x, 0.2 + (top - 0.2) / 2, 0), 0.2, top - 0.2, "y", GALV, M.Metal, "VentPipe")
		rod(m, at(cf, x, top + 0.14, 0), 0.4, 0.28, "y", STEEL, M.Metal, "VentCap")
		rod(m, at(cf, x, top + 0.3, 0), 0.3, 0.06, "y", IRON, M.Metal, "VentCap")
		rod(m, at(cf, x, 0.32, 0), 0.34, 0.24, "y", IRON, M.Metal, "Sleeve")
	end
	local covers = piece("FillCovers", parent)
	for i, c in lids do
		rod(covers, at(c, 0, 0.012, 0), 1.9, 0.024, "y", STEEL, M.DiamondPlate, "CoverRing")
		rod(covers, at(c, 0, 0.022, 0), 1.5, 0.03, "y", ({ RED, AMBER, GREEN })[(i - 1) % 3 + 1], M.Metal, "Cover")
		trim(covers, c, 0, 0.04, 0, 0.5, 0.02, 0.12, IRON, M.Metal, "CoverGrip")
	end
end

-- "wheelstop": a parking bay's wheel stop, `len` long along X on `cf` (the paving): a low
-- concrete block with chamfered long edges, a yellow line along its top and its two pins. A new piece: it
-- doesn't collide (a car's wheels and a body go over it as they went over the paint).
function OutLooks.wheelStop(parent: Instance, cf: CFrame, len: number)
	if not Looks.prop("wheelstop") then
		return
	end
	local m = piece("WheelStop", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.2, 0, len, 0.4, 0.34, pale(C.Concrete, 0.2), M.Concrete, "WheelStop")
	for _, s in { -1, 1 } do
		wedge(
			m,
			at(cf, 0, 0.2, s * 0.29) * CFrame.Angles(0, if s > 0 then math.pi else 0, 0),
			len,
			0.4,
			0.24,
			pale(C.Concrete, 0.2),
			M.Concrete,
			"Chamfer"
		)
		rod(m, at(cf, s * len * 0.34, 0.41, 0), 0.16, 0.03, "y", IRON, M.Metal, "Pin")
	end
	trim(m, cf, 0, 0.406, 0, len * 0.8, 0.012, 0.2, C.Yellow, SMOOTH, "Stripe")
end

-- "pricesign": the fittings of the price sign by the road, in the Model the builder has laid
-- its base, legs, cabinet, light boxes and panels into (OutLooks.holder). `cf` the ground under
-- its middle, its faces -Z and +Z. `o`: baseW, baseD, baseTop (the block), legX (each leg's
-- distance out), legW, y0 and y1 (the cabinet's foot and head), w and t (across, through),
-- rows (each panel's foot), px0 and px1 (the panels' ends across), ph (a panel's height).
-- A plinth course and a cap on the block, a bolted shoe under each leg, struts and braces
-- between them, a frame round the cabinet and round each face, and on each panel a drop in the
-- row's colour and blank blocks where a price would stand. No figure and no letter.
function OutLooks.priceSign(m: Model, cf: CFrame, o: { [string]: any })
	local legX: number, legW: number = o.legX, o.legW
	local y0: number, y1: number = o.y0, o.y1
	local w: number, t: number = o.w, o.t
	local top: number = o.baseTop
	trim(m, cf, 0, 0.32, 0, o.baseW + 0.16, 0.24, o.baseD + 0.16, dark(C.Concrete, 0.2), M.Concrete, "Course")
	trim(m, cf, 0, top + 0.04, 0, o.baseW - 0.1, 0.08, o.baseD - 0.1, pale(C.Concrete, 0.15), M.Concrete, "BaseCap")
	for _, s in { -1, 1 } do
		local x = s * legX
		trim(m, cf, x, top + 0.12, 0, legW + 0.3, 0.08, legW + 0.3, STEEL, M.Metal, "Shoe")
		for _, bx in { -1, 1 } do
			for _, bz in { -1, 1 } do
				rod(
					m,
					at(cf, x + bx * (legW / 2 + 0.09), top + 0.2, bz * (legW / 2 + 0.09)),
					0.08,
					0.1,
					"y",
					GALV,
					M.Metal,
					"Bolt"
				)
			end
		end
	end
	local span = legX * 2 - legW
	local levels = { top + (y0 - top) * 0.28, top + (y0 - top) * 0.62, y0 - 0.5 }
	for _, y in levels do
		trim(m, cf, 0, y, 0, span, 0.18, 0.18, INK, M.Metal, "Strut")
	end
	for i = 1, #levels - 1 do
		local s = if i % 2 == 1 then 1 else -1
		pipe(
			m,
			cf * Vector3.new(-s * span / 2, levels[i] + 0.1, 0),
			cf * Vector3.new(s * span / 2, levels[i + 1] - 0.1, 0),
			0.12,
			INK,
			M.Metal,
			"Brace"
		)
	end
	local mid = (y0 + y1) / 2
	for _, x in { -(w / 2 + 0.05), w / 2 + 0.05 } do
		trim(m, cf, x, mid, 0, 0.1, y1 - y0 + 0.1, t + 0.12, IRON, M.Metal, "Frame")
	end
	trim(m, cf, 0, y0 - 0.05, 0, w + 0.2, 0.1, t + 0.12, IRON, M.Metal, "Frame")
	trim(m, cf, 0, y1 + 0.09, 0, w + 0.3, 0.14, t + 0.22, IRON, M.Metal, "Cap")
	local rows: { number } = o.rows
	local ph: number = o.ph
	local px0: number, px1: number = o.px0, o.px1
	local inks = { GREEN, AMBER, RED }
	for _, s in { -1, 1 } do
		local z = s * (t / 2 + 0.05)
		for _, y in { rows[1] - 0.45, rows[#rows] + ph + 0.15 } do
			trim(m, cf, 0, y, z, w - 0.3, 0.1, 0.05, IRON, M.Metal, "FaceFrame")
		end
		for _, x in { -(w / 2 - 0.2), w / 2 - 0.2 } do
			trim(
				m,
				cf,
				x,
				(rows[1] + rows[#rows] + ph) / 2 - 0.15,
				z,
				0.1,
				rows[#rows] + ph - rows[1] + 0.6,
				0.05,
				IRON,
				M.Metal,
				"FaceFrame"
			)
		end
		local zf = s * (t / 2 + 0.08)
		for i, y in rows do
			local c = y + ph / 2
			local ink = inks[(i - 1) % #inks + 1]
			-- the drop, in the strip the panels leave bare
			local dx = px0 - (px0 + w / 2 - 0.2) / 2 - 0.02
			rod(m, at(cf, dx, c - 0.08, s * (t / 2 + 0.05)), 0.34, 0.03, "z", ink, SMOOTH, "Drop")
			deco(
				m,
				Vector3.new(0.24, 0.24, 0.03),
				at(cf, dx, c + 0.06, s * (t / 2 + 0.05)) * CFrame.Angles(0, 0, math.rad(45)),
				ink,
				SMOOTH,
				{ Name = "Drop" }
			)
			-- blank blocks where the figures would stand, and the point between them
			local run = px1 - px0
			for k, u in { 0.16, 0.45, 0.66, 0.87 } do
				trim(
					m,
					cf,
					px0 + run * u,
					c,
					zf,
					run * 0.15,
					ph * 0.66,
					0.02,
					Color3.fromRGB(150, 206, 160),
					SMOOTH,
					"Blank"
				)
				if k == 1 then
					trim(
						m,
						cf,
						px0 + run * 0.305,
						c - ph * 0.27,
						zf,
						0.1,
						0.1,
						0.02,
						Color3.fromRGB(150, 206, 160),
						SMOOTH,
						"Point"
					)
				end
			end
		end
	end
end

-- The police station's (Neighborhood/PoliceStation), and what else has one ------------------------------------

local BRASS = Color3.fromRGB(190, 160, 92)

-- "flagpole": a flagpole `h` high and `d` across on `cf` (the ground under it), its flag flying
-- to +Z. The pole is the old cylinder (which collides, as thin as it was). Round it: a plate on
-- four bolts, a shoe and a collar at its foot, a truck and a ball at its head, a halyard down
-- to a cleat, and the flag in six lengths that ripple and hang a little, where one flat sheet
-- stood out stiff: `o.field` its colour, `o.stripe` the band across it, `o.w` by `o.h`, `o.y`
-- its middle above the ground. (28 studs of pole: Career/Demolish takes it part by part.)
function OutLooks.flagpole(
	parent: Instance,
	cf: CFrame,
	h: number,
	d: number,
	color: Color3,
	o: { [string]: any }
): boolean
	if not Looks.prop("flagpole") then
		return false
	end
	local m = piece("Flagpole", parent)
	m.PrimaryPart = Parts.post(m, cf.Position, h, d, color, M.Metal, { Name = "Flagpole" })
	local deep = dark(color, 0.3)
	trim(m, cf, 0, 0.04, 0, 1.9, 0.08, 1.9, C.Concrete, M.Concrete, "Pad")
	rod(m, at(cf, 0, 0.12, 0), d + 1.0, 0.1, "y", deep, M.Metal, "Plate")
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		rod(m, at(cf, math.cos(a) * 0.56, 0.2, math.sin(a) * 0.56), 0.12, 0.1, "y", GALV, M.Metal, "Bolt")
	end
	rod(m, at(cf, 0, 0.5, 0), d + 0.5, 0.7, "y", color, M.Metal, "Shoe")
	rod(m, at(cf, 0, 0.9, 0), d + 0.3, 0.12, "y", deep, M.Metal, "Collar")
	rod(m, at(cf, 0, h * 0.5, 0), d + 0.06, 0.1, "y", deep, M.Metal, "Joint")
	rod(m, at(cf, 0, h + 0.06, 0), d + 0.26, 0.14, "y", deep, M.Metal, "Truck")
	ball(m, at(cf, 0, h + 0.44, 0), 0.66, BRASS, M.Metal, "Finial")
	trim(m, cf, 0, h - 0.3, -(d / 2 + 0.1), 0.1, 0.3, 0.24, deep, M.Metal, "Pulley")
	rod(m, at(cf, 0, (h + 4.4) / 2, -(d / 2 + 0.16)), 0.05, h - 4.7, "y", WHITE, M.Fabric, "Halyard")
	trim(m, cf, 0, 4.5, -(d / 2 + 0.14), 0.1, 0.12, 0.2, deep, M.Metal, "Cleat")
	trim(m, cf, 0, 4.5, -(d / 2 + 0.24), 0.08, 0.5, 0.06, deep, M.Metal, "Cleat")
	-- the flag
	local fw: number, fh: number, fy: number = o.w, o.h, o.y
	local field: Color3, stripe: Color3? = o.field, o.stripe
	local hoist = d / 2 + 0.12
	trim(m, cf, 0, fy, hoist, 0.1, fh + 0.1, 0.12, WHITE, M.Fabric, "Hoist")
	for _, y in { fy + fh / 2 - 0.1, fy - fh / 2 + 0.1 } do
		rod(m, at(cf, 0, y, d / 2 + 0.04), 0.08, 0.2, "z", GALV, M.Metal, "Snap")
	end
	local n = 6
	local run = fw / n
	local from = cf * Vector3.new(0, fy, hoist + 0.05)
	for i = 1, n do
		-- (each length swings a little to one side then the other, and the fly end hangs lower)
		local side = if i == n then 0 else (if i % 2 == 1 then 0.22 else -0.2)
		local to = cf * Vector3.new(side, fy - i * 0.07, hoist + 0.05 + i * run * 0.97)
		local c = CFrame.lookAt((from + to) / 2, to, cf.UpVector)
		local len = (to - from).Magnitude + 0.04
		deco(m, Vector3.new(0.07, fh, len), c, field, M.Fabric, { Name = "Flag" })
		if stripe then
			deco(m, Vector3.new(0.09, fh * 0.15, len), c, stripe, M.Fabric, { Name = "Flag" })
		end
		from = to
	end
	return true
end

-- "lantern": the fitting of a globe lamp on a wall (the station's blue lamp), beside the globe
-- its builder lays: `cf` the globe's middle, `dia` across, the wall `wall` behind it (+Z). A cap
-- and a finial over it, a collar and a drop under it, three bands round it, and an arm out
-- from a plate on the wall. Its own Model (the globe stays where it was, lit as it was).
function OutLooks.globe(parent: Instance, cf: CFrame, dia: number, wall: number): boolean
	if not Looks.prop("lantern") then
		return false
	end
	local m = piece("LampFitting", parent)
	local r = dia / 2
	rod(m, at(cf, 0, r + 0.02, 0), dia * 0.6, 0.16, "y", IRON, M.Metal, "Cap")
	rod(m, at(cf, 0, r + 0.14, 0), dia * 0.34, 0.1, "y", IRON, M.Metal, "Cap")
	ball(m, at(cf, 0, r + 0.5, 0), 0.16, IRON, M.Metal, "Finial")
	rod(m, at(cf, 0, -r - 0.02, 0), dia * 0.5, 0.14, "y", IRON, M.Metal, "Collar")
	ball(m, at(cf, 0, -r - 0.14, 0), 0.18, IRON, M.Metal, "Drop")
	for _, axis in { "x", "y", "z" } do
		rod(m, at(cf, 0, 0, 0), dia + 0.07, 0.05, axis, IRON, M.Metal, "Band")
	end
	rod(m, at(cf, 0, r + 0.3, 0), 0.1, 0.3, "y", IRON, M.Metal, "Stem")
	rod(m, at(cf, 0, r + 0.42, wall / 2), 0.1, wall, "z", IRON, M.Metal, "Arm")
	pipe(
		m,
		cf * Vector3.new(0, r - 0.2, wall - 0.02),
		cf * Vector3.new(0, r + 0.38, wall * 0.3),
		0.07,
		IRON,
		M.Metal,
		"Brace"
	)
	trim(m, cf, 0, r + 0.1, wall - 0.03, 0.44, 0.9, 0.06, IRON, M.Metal, "WallPlate")
	return true
end

-- "lantern" too: the seats of the lamps studded round a helipad (`at0`: each one's middle, as
-- its builder laid it, `dia` across): a bolted ring on the deck, a collar and a guard over each.
function OutLooks.padLights(parent: Instance, at0: { CFrame }, dia: number)
	if not Looks.prop("lantern") then
		return
	end
	local m = piece("PadLightSeats", parent)
	for _, cf in at0 do
		rod(m, at(cf, 0, -dia / 2 + 0.13, 0), dia + 0.44, 0.06, "y", IRON, M.Metal, "Seat")
		rod(m, at(cf, 0, -dia / 2 + 0.2, 0), dia + 0.1, 0.12, "y", STEEL, M.Metal, "Collar")
		for i = 0, 2 do
			local a = math.rad(30 + i * 120)
			local x, z = math.cos(a) * (dia / 2 + 0.14), math.sin(a) * (dia / 2 + 0.14)
			rod(m, at(cf, x, -dia / 2 + 0.17, z), 0.07, 0.04, "y", GALV, M.Metal, "Bolt")
		end
		for _, axis in { "x", "z" } do
			rod(m, at(cf, 0, 0, 0), dia + 0.05, 0.04, axis, IRON, M.Metal, "Guard")
		end
	end
end

-- "rooftop" too: the foot of a mast on a flat roof, `cf` the roof under it, `d` the mast's
-- width: a plate (`plate`: none, the builder has laid one 0.2 thick), four bolts and four
-- gussets up the mast. And (`h`) a band and a cap at its head.
function OutLooks.mastFoot(parent: Instance, cf: CFrame, d: number, plate: boolean, h: number?)
	if not Looks.prop("rooftop") then
		return
	end
	local m = piece("MastFoot", parent)
	local top = 0.2
	if plate then
		trim(m, cf, 0, 0.1, 0, 1.0, 0.2, 1.0, IRON, M.Metal, "Plate")
	end
	for _, x in { -0.36, 0.36 } do
		for _, z in { -0.36, 0.36 } do
			rod(m, at(cf, x, top + 0.04, z), 0.1, 0.08, "y", GALV, M.Metal, "Bolt")
		end
	end
	for i = 0, 3 do
		local f = cf * CFrame.Angles(0, i * math.rad(90), 0)
		wedge(m, at(f, 0, top + 0.3, -(d / 2 + 0.16)), 0.06, 0.6, 0.32, IRON, M.Metal, "Gusset")
	end
	rod(m, at(cf, 0, top + 0.7, 0), d + 0.1, 0.1, "y", IRON, M.Metal, "Band")
	if h then
		rod(m, at(cf, 0, h * 0.55, 0), d + 0.08, 0.1, "y", IRON, M.Metal, "Band")
		rod(m, at(cf, 0, h + 0.03, 0), d + 0.12, 0.08, "y", IRON, M.Metal, "Cap")
	end
end

-- "rooftop" too: round a vent stack the builder lays (`dia` across, `h` high on `cf`, its own
-- cap on it): a flashing on the roof, a storm collar, a seam band and three stays under the cap.
function OutLooks.stackTrim(parent: Instance, cf: CFrame, dia: number, h: number)
	if not Looks.prop("rooftop") then
		return
	end
	local m = piece("StackTrim", parent)
	trim(m, cf, 0, 0.03, 0, dia + 0.9, 0.06, dia + 0.9, IRON, M.Metal, "Flashing")
	rod(m, at(cf, 0, 0.16, 0), dia + 0.3, 0.2, "y", GALV, M.Metal, "Collar")
	rod(m, at(cf, 0, h * 0.55, 0), dia + 0.05, 0.08, "y", STEEL, M.Metal, "Seam")
	for i = 0, 2 do
		local a = math.rad(i * 120)
		pipe(
			m,
			cf * Vector3.new(math.cos(a) * dia * 0.5, h - 0.4, math.sin(a) * dia * 0.5),
			cf * Vector3.new(math.cos(a) * (dia * 0.5 + 0.2), h + 0.02, math.sin(a) * (dia * 0.5 + 0.2)),
			0.05,
			GALV,
			M.Metal,
			"Stay"
		)
	end
end

-- A house's lot (Neighborhood/init, Neighborhood/Houses) -----------------------------------------------------

-- A square bar from `a` to `b` (world points), `w` by `h`: a rail, a brace. A detail.
local function bar(
	m: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	return deco(
		m,
		Vector3.new(w, h, (b - a).Magnitude),
		CFrame.lookAt((a + b) / 2, b),
		color,
		material,
		{ Name = name }
	)
end

-- "mailbox": a kerbside mailbox, round the post, the box and the flag its builder has laid into
-- `m` (the Model a car knocks flying, Career/Ram: its fittings go with it). `bx`: the box's
-- middle as the builder has it (leaning, at a run-down lot), the street at its -Z; `w` across,
-- `h` high, `len` long. A rounded top on the box, a door in its street end with a hinge and a
-- latch, a seam round each end, a blank plate on its side, the flag's pivot, a board under it
-- and a brace up from the post at `from`. `o.material`: what the box is made of (Metal; the
-- abandoned house's is rusted through), `o.wood`: the post's colour (a fence's).
function OutLooks.mailbox(
	m: Model,
	bx: CFrame,
	w: number,
	h: number,
	len: number,
	color: Color3,
	from: Vector3,
	o: { material: Enum.Material?, wood: Color3? }?
): boolean
	if not Looks.prop("mailbox") then
		return false
	end
	m:SetAttribute("PropLook", "build")
	local metal = (o and o.material) or M.Metal
	local wood = (o and o.wood) or C.Fence
	local deep = dark(color, 0.3)
	local hh, hl = h / 2, len / 2
	rod(m, at(bx, 0, hh, 0), w, len, "z", color, metal, "Crown")
	trim(m, bx, 0, 0, -(hl + 0.015), w - 0.1, h - 0.1, 0.03, deep, metal, "Door")
	rod(m, at(bx, 0, hh, -(hl + 0.015)), w - 0.1, 0.03, "z", deep, metal, "Door")
	rod(m, at(bx, 0, -hh + 0.03, -(hl + 0.03)), 0.08, w - 0.1, "x", STEEL, M.Metal, "Hinge")
	trim(m, bx, 0, hh + w * 0.29, -(hl + 0.05), 0.1, 0.18, 0.06, STEEL, M.Metal, "Latch")
	trim(m, bx, 0, hh + w / 2 + 0.02, -(hl - 0.08), 0.12, 0.06, 0.2, STEEL, M.Metal, "Catch")
	for _, z in { -(hl - 0.04), hl - 0.04 } do
		trim(m, bx, 0, 0, z, w + 0.04, h + 0.02, 0.05, deep, metal, "Seam")
		rod(m, at(bx, 0, hh, z), w + 0.04, 0.05, "z", deep, metal, "Seam")
	end
	trim(m, bx, -(w / 2 + 0.01), 0.1, 0, 0.02, 0.34, 0.8, WHITE, SMOOTH, "Plate")
	rod(m, at(bx, w / 2 + 0.03, 0.05, 0.4), 0.2, 0.06, "x", STEEL, M.Metal, "FlagPivot")
	trim(m, bx, 0, -(hh + 0.06), 0, w * 0.74, 0.12, len * 0.84, wood, M.Wood, "Board")
	bar(m, from, bx * Vector3.new(0, -(hh + 0.11), -hl * 0.66), 0.2, 0.2, wood, M.Wood, "Brace")
	return true
end

-- "lantern" too: a carriage lantern on a house's wall, beside the lit block its builder lays:
-- `cf` the block's middle, the wall `wall` behind it (+Z); the block `w` across, `h` high, `d`
-- deep. A back plate on the wall, a roof with a finial, a floor with a drop, a bar up each
-- corner and one across the glass (`wall` 0: one that stands on a pier, a foot under it and no
-- plate). `bare` (a run-down house's bulb): a lampholder on a box, and its conduit up the wall.
-- Its own Model (the block stays where it was, lit as it was).
function OutLooks.lantern(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	d: number,
	wall: number,
	bare: boolean?
): boolean
	if not Looks.prop("lantern") then
		return false
	end
	local m = piece("LampFitting", parent)
	if bare then
		rod(m, at(cf, 0, h / 2 + 0.06, 0), w * 0.8, 0.14, "y", WHITE, SMOOTH, "Holder")
		trim(m, cf, 0, h / 2 + 0.2, wall / 2, 0.5, 0.16, wall + 0.5, GALV, M.Metal, "Box")
		rod(m, at(cf, 0.14, h / 2 + 0.9, wall - 0.06), 0.1, 1.3, "y", GALV, M.Metal, "Conduit")
		return true
	end
	if wall > 0 then
		trim(m, cf, 0, 0.04, wall - 0.03, w * 0.8, h + 0.5, 0.06, IRON, M.Metal, "BackPlate")
		trim(m, cf, 0, 0.1, wall / 2 + d / 4, 0.12, 0.12, wall - d / 2 + 0.02, IRON, M.Metal, "Bracket")
	else
		-- (one that stands on a pier: a foot under its floor)
		trim(m, cf, 0, -h / 2 - 0.14, 0, w * 0.6, 0.12, d * 0.6, IRON, M.Metal, "Foot")
	end
	trim(m, cf, 0, h / 2 + 0.04, 0, w + 0.24, 0.08, d + 0.24, IRON, M.Metal, "Roof")
	trim(m, cf, 0, h / 2 + 0.13, 0, w * 0.7, 0.1, d * 0.7, IRON, M.Metal, "Roof")
	ball(m, at(cf, 0, h / 2 + 0.26, 0), 0.16, IRON, M.Metal, "Finial")
	trim(m, cf, 0, -h / 2 - 0.04, 0, w + 0.14, 0.08, d + 0.14, IRON, M.Metal, "Floor")
	if wall > 0 then
		ball(m, at(cf, 0, -h / 2 - 0.14, 0), 0.14, IRON, M.Metal, "Drop")
	end
	for _, x in { -(w / 2 + 0.01), w / 2 + 0.01 } do
		for _, z in { -(d / 2 + 0.01), d / 2 + 0.01 } do
			trim(m, cf, x, 0, z, 0.05, h, 0.05, IRON, M.Metal, "Bar")
		end
	end
	trim(m, cf, 0, h * 0.14, -(d / 2 + 0.01), w, 0.04, 0.03, IRON, M.Metal, "Bar")
	return true
end

-- "gatepier": a brick gate pier's dressing, beside the pier, the cap and (`lamp`) the globe its
-- builder lays: `cf` the ground under it (the pier 1.9 square and 4.7 high, its cap to 5.03, the
-- globe 0.9 across on it). A plinth course, a necking under the cap, and on it a collar, bands
-- and a cap round the globe, or two more steps and a ball where there's none.
function OutLooks.pier(parent: Instance, cf: CFrame, lamp: boolean)
	if not Looks.prop("gatepier") then
		return
	end
	local m = piece("PierTrim", parent)
	trim(m, cf, 0, 0.3, 0, 2.2, 0.6, 2.2, dark(C.BrickWall, 0.18), M.Brick, "Plinth")
	trim(m, cf, 0, 4.58, 0, 2.08, 0.16, 2.08, C.Cap, M.Concrete, "Necking")
	if lamp then
		rod(m, at(cf, 0, 5.11, 0), 0.62, 0.18, "y", IRON, M.Metal, "Collar")
		for _, axis in { "x", "y", "z" } do
			rod(m, at(cf, 0, 5.5, 0), 0.97, 0.05, axis, IRON, M.Metal, "Band")
		end
		rod(m, at(cf, 0, 5.97, 0), 0.4, 0.1, "y", IRON, M.Metal, "Cap")
		ball(m, at(cf, 0, 6.07, 0), 0.16, IRON, M.Metal, "Finial")
	else
		trim(m, cf, 0, 5.1, 0, 1.7, 0.16, 1.7, C.Cap, M.Concrete, "CapStep")
		trim(m, cf, 0, 5.24, 0, 1.1, 0.14, 1.1, C.Cap, M.Concrete, "CapStep")
		ball(m, at(cf, 0, 5.62, 0), 0.7, C.Cap, M.Concrete, "CapBall")
	end
end

-- "ironfence": what finishes the railing on a rich lot's wall, between the pickets and the top
-- rail its builder lays from `a` to `b` (world, the wall's top under them): a ball on each
-- picket (`tops`: each one's head) and a second rail low down. Piece by piece (it runs the
-- length of a lot).
function OutLooks.ironwork(parent: Instance, a: Vector3, b: Vector3, tops: { Vector3 })
	if not Looks.prop("ironfence") then
		return
	end
	local m = piece("Ironwork", parent)
	local up = Vector3.new(0, 0.7, 0)
	bar(m, a + up, b + up, 0.14, 0.14, C.Iron, M.Metal, "LowRail")
	for _, p in tops do
		ball(m, CFrame.new(p + Vector3.new(0, 0.14, 0)), 0.38, C.Iron, M.Metal, "Finial")
	end
end

-- "ironfence" too: a leaf of the drive's iron gate, `w` by `h` on `cf` (its middle), where a
-- smoked slab stood: stiles, three rails, bars that rise to the middle of the pair (`rise`: 1
-- or -1, the side its meeting stile is on) with a ball on each, and a ring between the upper
-- rails. None of it collides (the slab didn't).
function OutLooks.gate(parent: Instance, cf: CFrame, w: number, h: number, rise: number): boolean
	if not Looks.prop("ironfence") then
		return false
	end
	local m = piece("Gate", parent)
	local iron = C.Iron
	for _, x in { -(w / 2 - 0.1), w / 2 - 0.1 } do
		m.PrimaryPart = trim(m, cf, x, 0, 0, 0.2, h, 0.2, iron, M.Metal, "Stile")
	end
	for _, y in { -h / 2 + 0.3, -h / 2 + 1.5, h / 2 - 1.3 } do
		trim(m, cf, 0, y, 0, w - 0.2, 0.16, 0.16, iron, M.Metal, "Rail")
	end
	local n = 8
	for i = 1, n do
		local x = -w / 2 + i * w / (n + 1)
		-- (how far along toward the meeting stile, 0 to 1)
		local k = (x * rise + w / 2) / w
		local top = h / 2 - 0.9 + k * 1.3
		trim(m, cf, x, (top - h / 2 + 0.3) / 2, 0, 0.1, top + h / 2 - 0.3, 0.1, iron, M.Metal, "Bar")
		ball(m, at(cf, x, top + 0.1, 0), 0.26, iron, M.Metal, "Finial")
		if i % 2 == 0 then
			rod(m, at(cf, x - w / (n + 1) / 2, h / 2 - 1.9, 0), 0.5, 0.06, "z", iron, M.Metal, "Ring")
		end
	end
	trim(m, cf, 0, -h / 2 + 0.9, 0, w - 0.4, 1.0, 0.05, dark(iron, 0.1), M.Metal, "KickPlate")
	return true
end

-- "birdbath": the dressing of a lawn's stone birdbath, beside the stem and the bowl its builder
-- lays (`cf` the ground under it; the stem 0.8 across and 2.6 high, the bowl 3.4 across on
-- it): a stepped foot, a ring on the stem, a collar under the bowl, a lip round it and water.
function OutLooks.birdbath(parent: Instance, cf: CFrame)
	if not Looks.prop("birdbath") then
		return
	end
	local m = piece("BirdbathTrim", parent)
	rod(m, at(cf, 0, 0.12, 0), 2.0, 0.24, "y", C.Cap, M.Concrete, "Foot")
	rod(m, at(cf, 0, 0.36, 0), 1.4, 0.24, "y", C.Cap, M.Concrete, "Foot")
	rod(m, at(cf, 0, 1.4, 0), 1.0, 0.14, "y", dark(C.Cap, 0.1), M.Concrete, "Ring")
	rod(m, at(cf, 0, 2.42, 0), 1.5, 0.26, "y", C.Cap, M.Concrete, "Collar")
	rod(m, at(cf, 0, 3.02, 0), 3.62, 0.16, "y", pale(C.Cap, 0.1), M.Concrete, "Lip")
	local water = rod(m, at(cf, 0, 3.09, 0), 3.0, 0.04, "y", Color3.fromRGB(96, 128, 138), M.Glass, "Water")
	water.Reflectance = 0.2
end

-- "fencecaps": a cap on each post of a yard's fence (`tops`: each post's head, as it stands,
-- `w` its width). "wood": a weathering cap and a block on it; "steel" (a chain-link post): a
-- domed cap and a tension band. Piece by piece (a fence runs the length of a lot).
function OutLooks.fenceCaps(parent: Instance, tops: { CFrame }, w: number, style: string, color: Color3)
	if not Looks.prop("fencecaps") then
		return
	end
	local m = piece("FenceCaps", parent)
	for _, cf in tops do
		if style == "steel" then
			ball(m, at(cf, 0, 0.02, 0), w * 1.25, color, M.Metal, "PostCap")
			rod(m, at(cf, 0, -0.5, 0), w * 1.5, 0.12, "y", dark(color, 0.2), M.Metal, "Band")
		else
			trim(m, cf, 0, 0.05, 0, w + 0.24, 0.1, w + 0.24, color, M.Wood, "PostCap")
			trim(m, cf, 0, 0.15, 0, w * 0.6, 0.1, w * 0.6, color, M.Wood, "PostCap")
		end
	end
end

-- "yardjunk": a full bin bag on a run-down lot's lawn, `s` across on `cf` (the ground). The
-- bag is the old ball (which collides). On it: a slumped foot, a gathered neck that leans and
-- the two ears of its knot.
function OutLooks.binBag(parent: Instance, cf: CFrame, s: number, color: Color3): boolean
	if not Looks.prop("yardjunk") then
		return false
	end
	local m = piece("BinBag", parent)
	m.PrimaryPart = Parts.part(m, Vector3.new(s, s * 0.9, s), cf * CFrame.new(0, s * 0.4, 0), color, M.Plastic, {
		Name = "BinBag",
		Shape = Enum.PartType.Ball,
	})
	local own = Parts.own(cf)
	local lean = CFrame.Angles(0, own:NextNumber() * math.pi * 2, 0)
		* CFrame.Angles(math.rad(own:NextNumber(8, 20)), 0, 0)
	rod(m, at(cf, 0, s * 0.13, 0), s * 0.82, s * 0.3, "y", color, M.Plastic, "Slump")
	local neck = at(cf, 0, s * 0.82, 0) * lean
	rod(m, at(neck, 0, s * 0.04, 0), s * 0.2, s * 0.2, "y", dark(color, 0.1), M.Plastic, "Neck")
	for _, a in { -34, 34 } do
		deco(
			m,
			Vector3.new(s * 0.07, s * 0.26, s * 0.14),
			at(neck, 0, s * 0.14, 0) * CFrame.Angles(0, 0, math.rad(a)) * CFrame.new(0, s * 0.1, 0),
			color,
			M.Plastic,
			{ Name = "Knot" }
		)
	end
	return true
end

-- "yardjunk" too: a dumped mattress, `w` by `h` and `t` thick, `cf` its middle as it leans.
-- The slab is the old one (which collides). On it: a taped edge round each face, tufts in
-- rows, and a stain.
function OutLooks.mattress(parent: Instance, cf: CFrame, w: number, h: number, t: number, color: Color3): boolean
	if not Looks.prop("yardjunk") then
		return false
	end
	local m = piece("Mattress", parent)
	m.PrimaryPart = Parts.part(m, Vector3.new(w, h, t), cf, color, M.Fabric, { Name = "Mattress" })
	local tape = dark(color, 0.2)
	for _, z in { -(t / 2 - 0.05), t / 2 - 0.05 } do
		for _, y in { -(h / 2 + 0.01), h / 2 + 0.01 } do
			trim(m, cf, 0, y, z, w + 0.06, 0.06, 0.1, tape, M.Fabric, "Tape")
		end
		for _, x in { -(w / 2 + 0.01), w / 2 + 0.01 } do
			trim(m, cf, x, 0, z, 0.06, h + 0.06, 0.1, tape, M.Fabric, "Tape")
		end
	end
	for _, z in { -(t / 2 + 0.005), t / 2 + 0.005 } do
		for ix = -1, 1 do
			for iy = -1, 1 do
				rod(m, at(cf, ix * w * 0.3, iy * h * 0.3, z), 0.2, 0.03, "z", tape, M.Fabric, "Tuft")
			end
		end
	end
	local own = Parts.own(cf)
	rod(
		m,
		at(cf, own:NextNumber(-0.25, 0.25) * w, own:NextNumber(-0.2, 0.2) * h, t / 2 + 0.008),
		own:NextNumber(1.2, 1.9),
		0.014,
		"z",
		Color3.fromRGB(138, 122, 92),
		M.Fabric,
		"Stain"
	)
	return true
end

-- "yardjunk" too: round a stack of old tyres its builder lays as discs (`cf` the ground under
-- them; `n` of them, each `dia` across and `t` thick): rounded shoulders on each, the well of
-- the top one and its bead.
function OutLooks.tyres(parent: Instance, cf: CFrame, dia: number, t: number, n: number)
	if not Looks.prop("yardjunk") then
		return
	end
	local m = piece("TyreTrim", parent)
	local rubber = Color3.fromRGB(34, 34, 36)
	for i = 0, n - 1 do
		local y = t / 2 + i * t
		rod(m, at(cf, 0, y, 0), dia - 0.34, t + 0.08, "y", rubber, M.Rubber, "Shoulder")
		rod(m, at(cf, 0, y, 0), dia + 0.05, t * 0.5, "y", rubber, M.Rubber, "Tread")
	end
	local top = n * t
	rod(m, at(cf, 0, top + 0.045, 0), dia * 0.56, 0.02, "y", Color3.fromRGB(12, 12, 14), SMOOTH, "Well")
	rod(m, at(cf, 0, top + 0.05, 0), dia * 0.62, 0.012, "y", dark(rubber, 0.3), M.Rubber, "Bead")
end

-- "floodlight" too: what holds a security flood to a house's corner, beside the housing and
-- the lens its builder lays (`cf` the housing's own, it looks along -Z; 1.4 by 0.9 by 0.7):
-- a visor, fins behind it, a knuckle, and an arm back to a box on the corner at `anchor`.
function OutLooks.houseFlood(parent: Instance, cf: CFrame, anchor: Vector3)
	if not Looks.prop("floodlight") then
		return
	end
	local m = piece("FloodFitting", parent)
	trim(m, cf, 0, 0.48, -0.2, 1.5, 0.05, 0.5, IRON, M.Metal, "Visor")
	for i = -2, 2 do
		trim(m, cf, i * 0.26, 0, 0.4, 0.05, 0.7, 0.12, IRON, M.Metal, "Fin")
	end
	rod(m, at(cf, 0, -0.5, 0.1), 0.24, 0.3, "x", GALV, M.Metal, "Knuckle")
	pipe(m, cf * Vector3.new(0, -0.5, 0.1), anchor, 0.1, GALV, M.Metal, "Arm")
	ball(m, CFrame.new(anchor), 0.34, GALV, M.Metal, "Box")
end

-- The estate's grounds, the apartments' and the abandoned house's (Mansion, Apartments, Abandoned) ----------

-- "gatepier" too: the dressing of a pillar of the estate's wall, beside the pillar and the cap
-- its builder lays (`cf` the ground under it; `s` its half width, `h` its height, the cap 0.5
-- on it): a plinth, a necking under the cap, and on the cap two steps and a ball (`lantern`:
-- one step, the gate's lantern stands there).
function OutLooks.pillar(parent: Instance, cf: CFrame, s: number, h: number, color: Color3, lantern: boolean)
	if not Looks.prop("gatepier") then
		return
	end
	local m = piece("PillarTrim", parent)
	local w = s * 2
	trim(m, cf, 0, 0.4, 0, w + 0.4, 0.8, w + 0.4, dark(color, 0.08), M.Concrete, "Plinth")
	trim(m, cf, 0, 0.86, 0, w + 0.2, 0.12, w + 0.2, color, M.Concrete, "Plinth")
	trim(m, cf, 0, h - 0.5, 0, w + 0.14, 0.14, w + 0.14, color, M.Concrete, "Necking")
	trim(m, cf, 0, h * 0.5, 0, w + 0.03, 0.1, w + 0.03, dark(color, 0.1), M.Concrete, "Joint")
	trim(m, cf, 0, h + 0.58, 0, w * 0.72, 0.16, w * 0.72, color, M.Concrete, "CapStep")
	if not lantern then
		trim(m, cf, 0, h + 0.72, 0, w * 0.44, 0.12, w * 0.44, color, M.Concrete, "CapStep")
		ball(m, at(cf, 0, h + 1.2, 0), w * 0.36, color, M.Concrete, "CapBall")
	end
end

-- "fountain": the dressing of the forecourt's fountain, beside the basin, the stem and the bowl
-- its builder lays (`cf` the paving under it; the basin `dia` across and 1.4 high, the stem a
-- stud across to 4.8, the bowl 3 across on it to 5.1): a base course and a lip round the basin,
-- a collar at the stem's foot and under the bowl, a lip on the bowl, and a spout and a ball
-- over it.
function OutLooks.fountain(parent: Instance, cf: CFrame, dia: number, color: Color3)
	if not Looks.prop("fountain") then
		return
	end
	local m = piece("FountainTrim", parent)
	rod(m, at(cf, 0, 0.18, 0), dia + 0.5, 0.36, "y", dark(color, 0.08), M.Concrete, "Course")
	rod(m, at(cf, 0, 1.32, 0), dia + 0.34, 0.2, "y", color, M.Concrete, "Lip")
	rod(m, at(cf, 0, 1.0, 0), dia + 0.12, 0.1, "y", dark(color, 0.1), M.Concrete, "Joint")
	rod(m, at(cf, 0, 1.56, 0), 1.7, 0.3, "y", color, M.Concrete, "Collar")
	rod(m, at(cf, 0, 3.1, 0), 1.2, 0.14, "y", dark(color, 0.1), M.Concrete, "Ring")
	rod(m, at(cf, 0, 4.55, 0), 1.9, 0.36, "y", color, M.Concrete, "Collar")
	rod(m, at(cf, 0, 5.12, 0), 3.24, 0.12, "y", color, M.Concrete, "BowlLip")
	rod(m, at(cf, 0, 5.4, 0), 0.5, 0.6, "y", color, M.Concrete, "Spout")
	ball(m, at(cf, 0, 5.9, 0), 0.7, color, M.Concrete, "SpoutBall")
end

-- "lamppost" too: the fittings of a flood mast its builder lays (`cf` the ground under it, `h`
-- high and `d` across): a footing, a bolted flange, a wider base section, a band halfway and
-- a cap under its lamp.
function OutLooks.mast(parent: Instance, cf: CFrame, h: number, d: number, color: Color3)
	if not Looks.prop("lamppost") then
		return
	end
	local m = piece("MastTrim", parent)
	local deep = dark(color, 0.25)
	rod(m, at(cf, 0, 0.15, 0), d + 1.0, 0.3, "y", C.Concrete, M.Concrete, "Footing")
	rod(m, at(cf, 0, 0.36, 0), d + 0.56, 0.12, "y", deep, M.Metal, "Flange")
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local r = d / 2 + 0.2
		rod(m, at(cf, math.cos(a) * r, 0.46, math.sin(a) * r), 0.1, 0.1, "y", GALV, M.Metal, "Bolt")
	end
	rod(m, at(cf, 0, 1.3, 0), d + 0.3, 1.8, "y", color, M.Metal, "BaseSection")
	rod(m, at(cf, 0, 2.26, 0), d + 0.16, 0.12, "y", deep, M.Metal, "Shoulder")
	rod(m, at(cf, 0, h * 0.5, 0), d + 0.1, 0.1, "y", deep, M.Metal, "Band")
	rod(m, at(cf, 0, h - 0.1, 0), d + 0.16, 0.3, "y", deep, M.Metal, "Cap")
end

-- "floodlight" too: under a ground flood's base block its builder lays (`cf` the ground under
-- it, `w` by `d`): a concrete pad, a bolt at each corner and the conduit's elbow into the ground.
function OutLooks.floodBase(parent: Instance, cf: CFrame, w: number, d: number, top: number)
	if not Looks.prop("floodlight") then
		return
	end
	local m = piece("FloodBaseTrim", parent)
	trim(m, cf, 0, 0.06, 0, w + 0.6, 0.12, d + 0.6, C.Concrete, M.Concrete, "Pad")
	for _, x in { -(w / 2 - 0.16), w / 2 - 0.16 } do
		for _, z in { -(d / 2 - 0.16), d / 2 - 0.16 } do
			rod(m, at(cf, x, top + 0.04, z), 0.12, 0.08, "y", GALV, M.Metal, "Bolt")
		end
	end
	rod(m, at(cf, w / 2 + 0.08, top * 0.45, 0), 0.14, top * 0.9, "y", GALV, M.Metal, "Conduit")
	trim(m, cf, 0, top * 0.5, -(d / 2 + 0.01), w * 0.5, top * 0.5, 0.02, dark(C.Lamp, 0.3), M.Metal, "Hatch")
end

-- "awning" too: the fittings of a post under an awning, round the post its builder lays (`cf`
-- its foot, `h` high, `d` across): a base plate, a collar, and a capital under the slab.
function OutLooks.postTrim(parent: Instance, cf: CFrame, h: number, d: number, color: Color3)
	if not Looks.prop("awning") then
		return
	end
	local m = piece("PostTrim", parent)
	local deep = dark(color, 0.3)
	trim(m, cf, 0, 0.05, 0, d + 0.7, 0.1, d + 0.7, deep, M.Metal, "BasePlate")
	rod(m, at(cf, 0, 0.3, 0), d + 0.22, 0.4, "y", color, M.Metal, "Collar")
	rod(m, at(cf, 0, h * 0.5, 0), d + 0.08, 0.08, "y", deep, M.Metal, "Band")
	rod(m, at(cf, 0, h - 0.2, 0), d + 0.2, 0.4, "y", color, M.Metal, "Capital")
	trim(m, cf, 0, h - 0.04, 0, d + 0.6, 0.08, d + 0.6, deep, M.Metal, "Capital")
end

-- The street's and the park's (Neighborhood/init) ----------------------------------------------------------------

-- "streetlight": a street light, round the pole, the arm, the head and the lens its builder
-- has laid into `m` (the Model a car takes down whole: its fittings go with it). `ground`: the
-- shoulder under the pole; `h` its height; `toRoad` the way its arm reaches (flat), `reach` how
-- far; `head`: the frame its head hangs in (the builder's: the arm's tip, looking along the
-- arm). A footing, a flange, a wider base section with its handhole, a band halfway, a collar
-- and a ball where the arm leaves, a brace under the arm, and on the head a neck, a crown and a
-- bezel down each side of the lens.
function OutLooks.streetLight(
	m: Model,
	ground: Vector3,
	h: number,
	toRoad: Vector3,
	reach: number,
	head: CFrame
): boolean
	if not Looks.prop("streetlight") then
		return false
	end
	m:SetAttribute("PropLook", "build")
	local f = CFrame.lookAt(ground, ground + toRoad)
	local deep = dark(C.Pole, 0.25)
	rod(m, at(f, 0, 0.15, 0), 1.8, 0.3, "y", C.Concrete, M.Concrete, "Footing")
	rod(m, at(f, 0, 0.36, 0), 1.24, 0.12, "y", deep, M.Metal, "Flange")
	rod(m, at(f, 0, 1.27, 0), 1.02, 1.7, "y", C.Pole, M.Metal, "BaseSection")
	rod(m, at(f, 0, 2.18, 0), 0.88, 0.12, "y", deep, M.Metal, "Shoulder")
	trim(m, f, 0, 1.3, 0.505, 0.38, 0.7, 0.03, deep, M.Metal, "Handhole")
	rod(m, at(f, 0, h * 0.5, 0), 0.82, 0.1, "y", deep, M.Metal, "Band")
	rod(m, at(f, 0, h + 0.1, 0), 0.92, 0.5, "y", deep, M.Metal, "Collar")
	ball(m, at(f, 0, h + 0.42, 0), 0.76, C.Pole, M.Metal, "Finial")
	pipe(
		m,
		f * Vector3.new(0, h - 2.2, -0.34),
		f * Vector3.new(0, h + 0.16, -reach * 0.56),
		0.16,
		C.Pole,
		M.Metal,
		"Brace"
	)
	-- the head (1.6 across, 0.6 high and 3 along the arm, 0.8 out past its tip; the lens under it)
	trim(m, head, 0, 0.0, 0.95, 0.5, 0.44, 0.6, C.Lamp, M.Metal, "Neck")
	trim(m, head, 0, 0.27, -0.8, 1.3, 0.14, 2.5, C.Lamp, M.Metal, "Crown")
	rod(m, at(head, 0.3, 0.42, -0.2), 0.2, 0.16, "y", Color3.fromRGB(96, 108, 124), SMOOTH, "Photocell")
	for _, x in { -0.66, 0.66 } do
		trim(m, head, x, -0.44, -0.8, 0.08, 0.12, 2.36, deep, M.Metal, "Bezel")
	end
	return true
end

-- "streetlight" too: a street-name sign's fittings, into its Model (a car knocks it down):
-- `ground` under its post (9.2 above the ground, 0.3 across), `blades`: each blade's own frame.
-- A footing, a cap, and a clamp on the post over and under each blade, gripping its edge (none
-- across its face: the name is read there, and the post already hides a letter's width of it).
function OutLooks.streetSign(m: Model, ground: Vector3, top: number, blades: { CFrame })
	if not Looks.prop("streetlight") then
		return
	end
	m:SetAttribute("PropLook", "build")
	local f = CFrame.new(ground)
	rod(m, at(f, 0, 0.1, 0), 0.9, 0.2, "y", C.Concrete, M.Concrete, "Footing")
	rod(m, at(f, 0, 0.3, 0), 0.5, 0.24, "y", GALV, M.Metal, "Sleeve")
	ball(m, at(f, 0, top + 0.04, 0), 0.4, GALV, M.Metal, "Cap")
	for _, cf in blades do
		for _, y in { -0.5, 0.5 } do
			rod(m, at(cf, 0, y, 0), 0.46, 0.1, "y", GALV, M.Metal, "Clamp")
			trim(m, cf, 0, y * 0.94, 0, 0.7, 0.06, 0.2, GALV, M.Metal, "Saddle")
		end
	end
end

-- "streetlight" too: a park lamp's fittings, into its Model (a car takes it down): `ground`
-- under its post; the post 11 high, the lantern's glass 0.95 square and 1.3 high over it, its
-- roof on that. A flared foot and a ring on the base, a ring up the post, a seat under the
-- glass on four scrolls, a bar up each corner of the glass and a second step on the roof.
function OutLooks.parkLamp(m: Model, ground: Vector3)
	if not Looks.prop("streetlight") then
		return
	end
	m:SetAttribute("PropLook", "build")
	local f = CFrame.new(ground)
	rod(m, at(f, 0, 0.1, 0), 1.5, 0.2, "y", C.Iron, M.Metal, "Foot")
	rod(m, at(f, 0, 0.3, 0), 1.16, 0.2, "y", C.Iron, M.Metal, "Foot")
	rod(m, at(f, 0, 1.24, 0), 1.04, 0.12, "y", C.Iron, M.Metal, "Ring")
	rod(m, at(f, 0, 1.5, 0), 0.6, 0.4, "y", C.Iron, M.Metal, "Taper")
	rod(m, at(f, 0, 6, 0), 0.56, 0.14, "y", C.Iron, M.Metal, "Ring")
	rod(m, at(f, 0, 10.5, 0), 0.6, 0.14, "y", C.Iron, M.Metal, "Ring")
	trim(m, f, 0, 10.95, 0, 1.2, 0.1, 1.2, C.Iron, M.Metal, "Seat")
	for i = 0, 3 do
		local c = f * CFrame.Angles(0, i * math.rad(90), 0)
		pipe(m, c * Vector3.new(0, 10.4, -0.2), c * Vector3.new(0, 10.92, -0.52), 0.07, C.Iron, M.Metal, "Scroll")
		local k = c * CFrame.Angles(0, math.rad(45), 0)
		trim(m, k, 0, 11.65, -0.672, 0.06, 1.3, 0.06, C.Iron, M.Metal, "Bar")
	end
	trim(m, f, 0, 12.72, 0, 1.0, 0.14, 1.0, C.Iron, M.Metal, "RoofStep")
end

-- The party's back deck (Neighborhood/Houses) --------------------------------------------------------------------

-- "partydeck": the deck's carpentry, round the slab and the step its builder lays (they stay:
-- they are what's walked on). `cf`: the middle of its top, +Z away from the house; `w` by `d`
-- and `h` off the ground; the step `sw` wide and `sd` deep at the middle of its far edge, half
-- as high. A fascia board round the three open sides over a skirt of upright boards between
-- posts, each board weathered its own way; a border board round the top; on the step a tread
-- that overhangs a darker riser and two cheeks. No rail: one that didn't stop a body would be a
-- ghost, and nothing new may. Kept old: a bare slab and a box of a step.
-- (The trim runs the deck's length: it's a Model longer than Career/Demolish's rigid piece, so
-- it goes board by board, as the walls it lies along do.)
function OutLooks.deck(parent: Instance, cf: CFrame, w: number, d: number, h: number, sw: number, sd: number): boolean
	if not Looks.prop("partydeck") then
		return false
	end
	local own = Parts.own(cf)
	local m = piece("DeckTrim", parent)
	local wood = C.Deck
	local deep = dark(wood, 0.24)
	local FASCIA = 0.52
	local skirt = h - FASCIA
	-- (each open side: a frame at the middle of its top edge, +Z out of the deck; how long it is)
	local sides = {
		{ cf = at(cf, 0, 0, d / 2), len = w, far = true },
		{ cf = at(cf, -w / 2, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0), len = d, far = false },
		{ cf = at(cf, w / 2, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), len = d, far = false },
	}
	for _, s in sides do
		local len = s.len
		trim(
			m,
			s.cf,
			0,
			-FASCIA / 2,
			0.07,
			len + (if s.far then 0.28 else 0),
			FASCIA,
			0.14,
			deep,
			M.WoodPlanks,
			"Fascia"
		)
		local n = math.floor(len / 1.05)
		local pitch = len / n
		for i = 1, n do
			local x = -len / 2 + (i - 0.5) * pitch
			local shade = own:NextNumber(0.02, 0.2)
			-- (none behind the step: its box stands there)
			if not (s.far and math.abs(x) < sw / 2 + pitch / 2) then
				trim(
					m,
					s.cf,
					x,
					-FASCIA - skirt / 2,
					0.04,
					pitch - 0.14,
					skirt,
					0.08,
					dark(wood, shade),
					M.WoodPlanks,
					"SkirtBoard"
				)
			end
		end
		local posts = math.max(1, math.floor(len / 8.5 + 0.5))
		for i = 0, posts do
			local x = -len / 2 + len * i / posts
			if not (s.far and math.abs(x) < sw / 2) then
				trim(m, s.cf, x, -FASCIA - skirt / 2, 0.11, 0.5, skirt, 0.22, deep, M.Wood, "SkirtPost")
			end
		end
	end
	-- the border board, round the top
	local edge = dark(wood, 0.1)
	trim(m, cf, 0, 0.015, d / 2 - 0.35, w, 0.03, 0.7, edge, M.WoodPlanks, "Border")
	trim(m, cf, 0, 0.015, -d / 2 + 0.35, w, 0.03, 0.7, edge, M.WoodPlanks, "Border")
	for _, x in { -(w / 2 - 0.35), w / 2 - 0.35 } do
		trim(m, cf, x, 0.015, 0, 0.7, 0.03, d - 1.4, edge, M.WoodPlanks, "Border")
	end
	-- the step
	local sy = -h * 0.75
	trim(m, cf, 0, -h / 2 + 0.03, d / 2 + sd / 2 + 0.06, sw + 0.24, 0.06, sd + 0.12, edge, M.WoodPlanks, "Tread")
	trim(m, cf, 0, sy - 0.03, d / 2 + sd + 0.03, sw, h / 2 - 0.06, 0.06, deep, M.WoodPlanks, "Riser")
	for _, x in { -(sw / 2 + 0.03), sw / 2 + 0.03 } do
		trim(m, cf, x, sy - 0.03, d / 2 + sd / 2, 0.06, h / 2 - 0.06, sd, deep, M.WoodPlanks, "Cheek")
	end
	return true
end

-- "stringlights": a string of bulbs from a house's wall (`a`) to a pole's top (`b`; `foot`: the
-- pole's foot, the pole 0.2 taller than `b`). A holder: the Model the builder lays its pole and
-- its five bulbs into, which stay what they were (named Bulb, the middle one lit), or nil when
-- kept old (a pole, one straight wire and the five). In it: the wire in the curve the bulbs
-- hang in (`sag`: how far the builder drops the middle one) and over them, twelve short runs; a
-- socket on every bulb; a bulb more between every two and at each end, as the five are and
-- named Bulb as they are (what dulls the five by day dulls these; none has a Light); an eye at
-- the wall; on the pole a foot plate, a collar, a band, a cap and the hook the wire ends on.
function OutLooks.stringLights(parent: Instance, a: Vector3, b: Vector3, foot: Vector3, sag: number): Model?
	if not Looks.prop("stringlights") then
		return nil
	end
	local m = piece("StringLights", parent)
	local up = Vector3.new(0, 0.4, 0) -- (the wire, over a bulb's middle)
	local function hang(t: number): Vector3
		return a:Lerp(b, t) - Vector3.new(0, sag * math.sin(math.pi * t), 0)
	end
	local last = hang(0) + up
	for i = 1, 12 do
		local p = hang(i / 12) + up
		pipe(m, last, p, 0.07, INK, SMOOTH, "Wire")
		last = p
	end
	local brass = Color3.fromRGB(150, 128, 70)
	for k = 1, 11 do
		local p = hang(k / 12)
		rod(m, CFrame.new(p + Vector3.new(0, 0.27, 0)), 0.2, 0.26, "y", INK, SMOOTH, "Socket")
		rod(m, CFrame.new(p + Vector3.new(0, 0.15, 0)), 0.25, 0.05, "y", brass, M.Metal, "SocketRim")
		if k % 2 == 1 then
			-- (the builder's five hang at the even twelfths)
			ball(m, CFrame.new(p), 0.35, C.Bulb, M.Neon, "Bulb")
		end
	end
	local flat = Vector3.new(a.X - b.X, 0, a.Z - b.Z).Unit
	pipe(m, a + up - flat * 0.04, a + up + flat * 0.3, 0.1, STEEL, M.Metal, "Eye")
	local f = CFrame.new(foot)
	local top = b.Y - foot.Y + 0.2
	rod(m, at(f, 0, 0.04, 0), 0.9, 0.08, "y", IRON, M.Metal, "FootPlate")
	rod(m, at(f, 0, 0.24, 0), 0.56, 0.32, "y", IRON, M.Metal, "Collar")
	rod(m, at(f, 0, top * 0.5, 0), 0.46, 0.08, "y", IRON, M.Metal, "Band")
	rod(m, at(f, 0, top + 0.04, 0), 0.5, 0.1, "y", IRON, M.Metal, "Cap")
	rod(m, at(f, 0, top + 0.15, 0), 0.09, 0.3, "y", STEEL, M.Metal, "Hook")
	return m
end

-- A security camera's bracket (Neighborhood/Houses, LandmarkKit) -------------------------------------------------

-- "camerabracket": what holds a security camera off its wall, from `wall` (on the wall's face,
-- or on a house's corner) out to `head` (inside the camera's body, where the old stick ended).
-- A round arm in the old stick's place, named Bracket as it was and stopping what it stopped (a
-- house's stopped a body and took rays, a landmark's did neither). Where it leaves the wall, a
-- plate with a screw in each corner under a round collar (`corner`: a block set across a
-- house's corner instead, its back in the two walls); a brace up under the arm; a ring where
-- the head turns on it; the camera's lead, slack under the arm and into a gland by the collar.
-- `into`: a point in the camera's own body, for a neck from the arm's end to it on a knuckle (a
-- landmark's stick ended behind the store's camera, which is smaller than the box it turns in,
-- and held nothing).
-- A landmark's pieces lay loose in its folder and get a Model of their own; a house's camera
-- has one, and they go into it (`corner`), so the camera still comes off its wall in one piece.
-- Kept old: a square stick, and on a landmark a square plate.
function OutLooks.cameraArm(
	parent: Instance,
	wall: Vector3,
	head: Vector3,
	color: Color3,
	corner: boolean,
	into: Vector3?
): boolean
	if not Looks.prop("camerabracket") then
		return false
	end
	local m: Instance = if corner then parent else piece("CameraArm", parent)
	local len = (head - wall).Magnitude
	local f = CFrame.lookAt(wall, head) -- (-Z out along the arm, +Y up)
	local shade = dark(color, 0.22)
	local arm = pipe(m, wall, head, 0.18, color, M.Metal, "Bracket")
	arm.CanTouch = true
	if corner then
		arm.CanCollide = true
		arm.CanQuery = true
		arm.CastShadow = true
		trim(m, f, 0, 0, 0.085, 0.5, 0.56, 0.35, shade, M.Metal, "CornerBlock")
	else
		(m :: Model).PrimaryPart = arm
		trim(m, f, 0, 0, -0.035, 0.62, 0.62, 0.07, shade, M.Metal, "WallPlate")
		for _, x in { -0.22, 0.22 } do
			for _, y in { -0.22, 0.22 } do
				trim(m, f, x, y, -0.08, 0.08, 0.08, 0.03, pale(color, 0.3), M.Metal, "Screw")
			end
		end
	end
	rod(m, at(f, 0, 0, -0.15), 0.36, 0.16, "z", color, M.Metal, "Collar")
	pipe(m, f * Vector3.new(0, -0.24, -0.09), f * Vector3.new(0, -0.03, -len * 0.62), 0.09, color, M.Metal, "Brace")
	rod(m, at(f, 0, 0, -(len - 0.28)), 0.28, 0.1, "z", shade, M.Metal, "Ring")
	if into then
		ball(m, CFrame.new(head), 0.26, shade, M.Metal, "Knuckle")
		pipe(m, head, into, 0.14, color, M.Metal, "Neck")
	end
	-- the lead (square, as a thin run is: round it would be 96 triangles a length)
	local run = {
		f * Vector3.new(0.12, -0.05, -(len - 0.2)),
		f * Vector3.new(0.2, -0.24, -len * 0.5),
		f * Vector3.new(0.2, -0.1, -0.12),
	}
	for i = 1, 2 do
		local a, b = run[i], run[i + 1]
		deco(m, Vector3.new(0.05, 0.05, (b - a).Magnitude + 0.03), CFrame.lookAt((a + b) / 2, b), INK, M.Rubber, {
			Name = "Lead",
		})
	end
	trim(m, f, 0.2, -0.1, -0.11, 0.12, 0.12, 0.08, INK, SMOOTH, "Gland")
	return true
end

return OutLooks
