-- ModuleScript → Server.Nights.Night4.Camp
-- Camp Sundown itself: the lodge (two floors and the boiler-room basement), Walt Pruitt's house
-- (office upstairs, his workshop under it, the dog run out back), the mess hall, the maintenance
-- garage, the boathouse on its piles, four team cabins, two counselors' cabins, the infirmary,
-- the arts & crafts barn with the old parade float, the archery range, Vespers Point, the swim
-- beach with the counselor's lifeguard chair, the docks and the raft, latrines, the island memorial, the
-- PA horns on their poles, and the ranger station across the lake.
--
-- Camp.build(root, out) fills the OUT CONTRACT (Kit.luau header) plus out.Paths. It runs once at
-- boot after World has written the terrain (Kit.ground raycasts work), and never yields.
-- Every building is laid out in its own frame (Kit.frame at its floor top, front toward -Z).

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Kit)
local MapHides = require(script.Parent.Parent.Parent.Map.Hides)
local LooseProps = require(script.Parent.Parent.Parent.Map.Props)

local Camp = {}

local L = Kit.L
local CL = L.Camp
local C = Kit.C
local M = Kit.M
local O = Kit.O
local V2 = Vector2.new
local V3 = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local RAD = math.rad

local part = Kit.part
local deco = Kit.deco

local root: Instance = nil :: any
local out: any = nil
local rng = Random.new(1968)

local DOOR_W = 5.5
local DOOR_H = 9.4

-- Team colours (Layout.Camp.Cabins carry Color3s too; these are the fallbacks).
local TEAM_COLORS = {
	Red = Color3.fromRGB(150, 44, 38),
	Blue = Color3.fromRGB(46, 76, 140),
	Green = Color3.fromRGB(52, 110, 60),
	Gold = Color3.fromRGB(196, 150, 40),
}

-- Ground ------------------------------------------------------------------------------------------------

local function gy(x: number, z: number): number
	return Kit.ground(x, z).Y - O.Y
end

-- Lowest and highest ground under a w × d footprint (frame f0 at y = 0).
local function site(f0: CFrame, w: number, d: number): (number, number)
	local lo, hi = math.huge, -math.huge
	for _, o in { V3(0, 0, 0), V3(-w / 2, 0, -d / 2), V3(w / 2, 0, -d / 2), V3(-w / 2, 0, d / 2), V3(w / 2, 0, d / 2) } do
		local p = f0 * o
		local y = gy(p.X - O.X, p.Z - O.Z)
		lo = math.min(lo, y)
		hi = math.max(hi, y)
	end
	return lo, hi
end

-- Buildings ---------------------------------------------------------------------------------------------

type B = {
	m: Model,
	f: CFrame,
	w: number,
	d: number,
	fy: number,
	lo: number,
	hi: number,
	area: string,
}

local function newB(
	name: string,
	x: number,
	z: number,
	face: Vector2?,
	w: number,
	d: number,
	raise: number,
	area: string,
	fixedY: number?
): B
	local f0 = Kit.frame(x, 0, z, face)
	local lo, hi = site(f0, w, d)
	local fy = fixedY or (hi + raise)
	if fixedY then
		lo = math.min(lo, fixedY - 1)
	end
	local b = {
		m = Kit.model(name, root),
		f = Kit.frame(x, fy, z, face),
		w = w,
		d = d,
		fy = fy,
		lo = lo,
		hi = hi,
		area = area,
	}
	Kit.footprint(out, V2(x, z), math.sqrt(w * w + d * d) / 2 + 5)
	return b
end

-- Frame-local y of the ground under frame-local (x, z).
local function groundRel(b: B, x: number, z: number): number
	local p = b.f * V3(x, 0, z)
	return gy(p.X - O.X, p.Z - O.Z) - b.fy
end

-- Floor slab (top at y) and a stone foundation down into the ground under it.
local function floor(
	b: B,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y: number?,
	color: Color3?,
	material: Enum.Material?
)
	return Kit.slab(b.m, b.f, x0, z0, x1, z1, y or 0, 0.4, color or C.Floor, material or M.WoodPlanks)
end

local function foundation(
	b: B,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	color: Color3?,
	material: Enum.Material?
)
	local bottom = b.lo - b.fy - 1.5
	local top = -0.4
	if top - bottom < 0.2 then
		return
	end
	Kit.slab(
		b.m,
		b.f,
		x0 + 0.15,
		z0 + 0.15,
		x1 - 0.15,
		z1 - 0.15,
		top,
		top - bottom,
		color or C.Stone,
		material or M.Cobblestone
	)
end

-- Openings: `c` is the frame coordinate along the wall (x on front/back walls, z on side walls).
local function D(c: number, label: string?, o: { [string]: any }?)
	return { c = c, w = (o and o.width) or DOOR_W, b = 0, t = DOOR_H, kind = "door", label = label or "Door", o = o }
end
local function A(c: number, w: number?, t: number?)
	return { c = c, w = w or 6, b = 0, t = t or 9.6, kind = "arch" }
end
local function Wn(c: number, w: number?, broken: boolean?)
	return { c = c, w = w or 4, b = 3.2, t = 7.4, kind = "win", broken = broken }
end
local function Bd(c: number, w: number?)
	return { c = c, w = w or 4, b = 3.2, t = 7.4, kind = "win", boarded = true }
end

-- Wall ends for each side, wound so the wall's local -Z faces OUT of the building.
local function ends(w: number, d: number, side: string): (Vector2, Vector2)
	if side == "front" then
		return V2(-w / 2, -d / 2), V2(w / 2, -d / 2)
	elseif side == "right" then
		return V2(w / 2, -d / 2), V2(w / 2, d / 2)
	elseif side == "back" then
		return V2(w / 2, d / 2), V2(-w / 2, d / 2)
	end
	return V2(-w / 2, d / 2), V2(-w / 2, -d / 2)
end

-- A CFrame on the wall a→e, `s` studs from a, at frame height y (X along the wall, -Z outward).
local function wallCF(frame: CFrame, a: Vector2, e: Vector2, s: number, y: number): CFrame
	local dir = (e - a).Unit
	local p = a + dir * s
	return frame * CF(p.X, y, p.Y) * ANG(0, -math.atan2(dir.Y, dir.X), 0)
end

local function cutWall(b: B, a: Vector2, e: Vector2, y0: number, h: number, ops, toS: (number) -> number, o)
	local list = {}
	for _, op in ops or {} do
		local s = toS(op.c)
		table.insert(list, {
			at = s,
			width = op.w,
			bottom = op.b,
			top = op.t,
			glass = op.kind == "win",
			broken = op.broken,
			boarded = op.boarded,
		})
		if op.kind == "door" then
			Kit.door(b.m, out, wallCF(b.f, a, e, s, y0), op.w, op.t, op.label, b.area, op.o)
		end
		if op.broken then
			table.insert(out.Glass, { cf = wallCF(b.f, a, e, s, y0) * CF(0, 0.05, 1.8), size = V2(op.w, 2.4) })
		end
	end
	return Kit.wall(b.m, b.f, a, e, {
		y0 = y0,
		h = h,
		t = o and o.t,
		color = o and o.color,
		material = o and o.material,
		openings = list,
	})
end

-- The four outer walls (spec = { front = {ops}, right = ..., back = ..., left = ... }).
local function walls(b: B, y0: number, h: number, spec, o: { [string]: any }?)
	for _, side in { "front", "right", "back", "left" } do
		local a, e = ends(b.w, b.d, side)
		cutWall(b, a, e, y0, h, spec[side], function(c: number): number
			if side == "front" then
				return c + b.w / 2
			elseif side == "right" then
				return c + b.d / 2
			elseif side == "back" then
				return b.w / 2 - c
			end
			return b.d / 2 - c
		end, o)
	end
end

-- An interior wall along an axis between frame points; ops' `c` is the coordinate along it.
local function iwall(
	b: B,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	y0: number,
	h: number,
	ops,
	o: { [string]: any }?
)
	local alongZ = ax == bx
	local o2 = o or {}
	return cutWall(b, V2(ax, az), V2(bx, bz), y0, h, ops, function(c: number): number
		return if alongZ then math.abs(c - az) else math.abs(c - ax)
	end, { t = o2.t or 0.5, color = o2.color or C.Plaster, material = o2.material or M.WoodPlanks })
end

local function roof(b: B, y: number, rise: number, over: number, color: Color3, alongZ: boolean?, endColor: Color3?)
	if alongZ then
		return Kit.gable(b.m, b.f * ANG(0, RAD(90), 0), b.d, b.w, y, rise, over, color, M.Slate, endColor)
	end
	return Kit.gable(b.m, b.f, b.w, b.d, y, rise, over, color, M.Slate, endColor)
end

-- Steps from the ground up to a frame-local point `top` (the top step's back edge), climbing
-- along `dir` (frame-local Vector3, horizontal).
local function steps(b: B, top: Vector3, dir: Vector3, width: number, color: Color3?)
	local g = groundRel(b, top.X - dir.X * 2, top.Z - dir.Z * 2)
	local rise = top.Y - g
	if rise < 0.35 then
		return
	end
	local n = math.max(2, math.floor(rise / 0.9 + 0.5))
	local from = top - dir * (n * 1.15)
	Kit.stairs(b.m, b.f, V3(from.X, g - 0.15, from.Z), top, width, color or C.PlankDark)
end

-- A front porch: deck x0..x1 out to `dp` from the front wall, posts, a lean-to roof whose wall
-- edge is at rh, and steps at stepX.
local function porch(b: B, x0: number, x1: number, dp: number, rh: number, stepX: number, stepW: number?)
	local z1 = -b.d / 2
	local z0 = z1 - dp
	Kit.slab(b.m, b.f, x0, z0, x1, z1, 0, 0.4, C.Plank, M.WoodPlanks)
	local bottom = math.min(groundRel(b, (x0 + x1) / 2, z0), b.lo - b.fy) - 1.2
	if -0.4 - bottom > 0.2 then
		Kit.slab(b.m, b.f, x0 + 0.3, z0 + 0.3, x1 - 0.3, z1, -0.4, -0.4 - bottom, C.PlankDark, M.WoodPlanks)
	end
	local sw = stepW or 6
	local xs = { x0 + 0.4, x1 - 0.4, stepX - sw / 2 - 0.5, stepX + sw / 2 + 0.5 }
	local n = math.floor((x1 - x0) / 13)
	for i = 1, n - 1 do
		table.insert(xs, x0 + (x1 - x0) * i / n)
	end
	local placed = {}
	for _, x in xs do
		local clear = x >= x0 + 0.3 and x <= x1 - 0.3 and math.abs(x - stepX) > sw / 2 + 0.3
		for _, q in placed do
			if math.abs(q - x) < 3 then
				clear = false
			end
		end
		if clear then
			table.insert(placed, x)
			part(b.m, V3(0.6, rh + 0.4, 0.6), b.f * CF(x, rh / 2, z0 + 0.4), C.Log, M.Wood)
		end
	end
	local tilt = math.atan2(0.9, dp)
	part(
		b.m,
		V3(x1 - x0 + 1, 0.35, dp + 1.2),
		b.f * CF((x0 + x1) / 2, rh + 0.75, (z0 + z1) / 2 - 0.1) * ANG(-tilt, 0, 0),
		C.Shingle,
		M.Slate,
		{ Name = "PorchRoof" }
	)
	steps(b, V3(stepX, 0, z0), V3(0, 0, 1), stepW or 6)
end

-- Little things ------------------------------------------------------------------------------------------

local function node(zone: string, b: B, x: number, y: number, z: number)
	Kit.node(out, zone, b.f * V3(x, y, z))
end

local function respawn(b: B, x: number, y: number, z: number, yawDeg: number?)
	table.insert(out.Respawns, b.f * CF(x, y + 3, z) * ANG(0, RAD(yawDeg or 180), 0))
end

local function coin(b: B, x: number, y: number, z: number)
	table.insert(out.Coins, b.f * V3(x, y + 0.2, z))
end

local function floorStrip(b: B, x0: number, z0: number, x1: number, z1: number, y: number)
	local a = b.f * V3(x0, y, z0)
	local c = b.f * V3(x1, y, z1)
	table.insert(out.Floors, { a = a:Min(c), b = a:Max(c), y = a.Y, area = b.area })
end

-- Terrain out of a frame-local box (basements); frames here are axis-aligned.
local function carveB(b: B, x0: number, y0: number, z0: number, x1: number, y1: number, z1: number)
	local p0 = b.f * V3(x0, y0, z0) - O
	local p1 = b.f * V3(x1, y1, z1) - O
	Kit.carve(p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z)
end

local function search(p: BasePart, label: string, area: string, extra: { [string]: any }?)
	return Kit.searchable(out, p, label, area, extra)
end

-- Something you can walk into in the dark and send clattering (a Map/Props LOOSE kind: a
-- folding camp chair, a waste basket): frame-local (x, y, z) on a floor, turned `yaw` degrees.
-- Kicked, it's heard (server/Main "Kick" → Noise); every round puts it back.
local function knockable(b: B, name: string, x: number, y: number, z: number, yaw: number?)
	local yawR = RAD(yaw or rng:NextNumber(0, 360))
	local m = Kit.store(name, b.m, b.f * CF(x, y + 0.05, z) * ANG(0, yawR, 0))
	if m then
		LooseProps.loosen(m)
	end
	return m
end

-- A sheet lying on a surface at frame (x, y, z) that reads as `title`.
local function note(b: B, x: number, y: number, z: number, title: string, text: string, area: string?)
	local p = Kit.paper(b.m, b.f * CF(x, y, z) * ANG(0, RAD(rng:NextNumber(-25, 25)), 0))
	Kit.note(out, p, title, text, area or b.area)
	return p
end

-- A poster pinned flat to a wall: cf is on the wall surface, front (-Z) facing into the room.
local function poster(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	title: string,
	text: string,
	area: string,
	color: Color3?
)
	local p = part(parent, V3(w, h, 0.06), cf * CF(0, 0, -0.03), color or C.Paper, M.SmoothPlastic, {
		CanCollide = false,
		CastShadow = false,
		Name = "Poster",
	})
	Kit.note(out, p, title, text, area)
	return p
end

-- A plain iron cot / bed at floor cf, long along X, head at -X. Returns the mattress.
local function bed(parent: Instance, cf: CFrame, blanket: Color3?): BasePart
	local m = Kit.model("Bed", parent)
	for _, x in { -3.1, 3.1 } do
		for _, z in { -1.25, 1.25 } do
			part(m, V3(0.25, 1.5, 0.25), cf * CF(x, 0.75, z), C.Iron, M.Metal)
		end
	end
	local mat = part(m, V3(6.6, 0.6, 2.8), cf * CF(0, 1.8, 0), C.Mattress, M.Fabric, { Name = "Mattress" })
	deco(m, V3(4.3, 0.16, 2.86), cf * CF(0.95, 2.15, 0), blanket or C.Blanket, M.Fabric)
	deco(m, V3(1.2, 0.35, 2.0), cf * CF(-2.5, 2.25, 0), C.Paper, M.Fabric)
	part(m, V3(0.25, 3.4, 2.8), cf * CF(-3.3, 1.7, 0), C.Iron, M.Metal)
	return mat
end

-- A box of drawers / dresser at floor cf (front -Z).
local function dresser(parent: Instance, cf: CFrame, w: number?, h: number?, color: Color3?): BasePart
	local ww, hh = w or 3.4, h or 3.6
	local body =
		part(parent, V3(ww, hh, 1.7), cf * CF(0, hh / 2, 0), color or C.PlankDark, M.Wood, { Name = "Dresser" })
	for i = 1, 3 do
		deco(parent, V3(ww - 0.4, 0.08, 0.06), cf * CF(0, hh * i / 4, -0.86), C.LogDark, M.Wood)
	end
	return body
end

-- A crate (store prop or a plank box) at floor cf. Returns its main part.
local function crate(parent: Instance, cf: CFrame, s: number?): BasePart
	local _, main = Kit.store("Crate", parent, cf, s and s / 3)
	if main then
		return main
	end
	local size = s or 3
	return part(parent, V3(size, size, size), cf * CF(0, size / 2, 0), C.Plank, M.WoodPlanks, { Name = "Crate" })
end

-- A tie beam across a room at height y (frame-local), from x0 to x1 at z.
local function beamX(b: B, x0: number, x1: number, y: number, z: number): BasePart
	return part(b.m, V3(x1 - x0, 0.7, 0.7), b.f * CF((x0 + x1) / 2, y, z), C.LogDark, M.Wood, { Name = "Beam" })
end

-- A powered bulb hanging under something whose underside is at frame height y.
local function hangLamp(b: B, x: number, y: number, z: number, range: number?, bright: number?, shadows: boolean?)
	deco(b.m, V3(0.08, 1.2, 0.08), b.f * CF(x, y - 0.6, z), C.Iron, M.Metal)
	local shade = deco(b.m, V3(0.5, 1.4, 1.4), b.f * CF(x, y - 1.25, z) * ANG(0, 0, RAD(90)), C.Steel, M.Metal)
	shade.Shape = Enum.PartType.Cylinder
	Kit.lamp(
		b.m,
		b.f * CF(x, y - 1.55, z),
		C.Bulb,
		range or 22,
		bright or 1.1,
		{ powered = true, shadows = shadows },
		out
	)
end

-- A powered porch light on a wall: wallFront = frame CFrame on the wall's outer surface, -Z out.
local function wallLamp(parent: Instance, wallFront: CFrame, range: number?)
	deco(parent, V3(0.5, 0.7, 0.5), wallFront * CF(0, 0, -0.25), C.Iron, M.Metal)
	Kit.lamp(parent, wallFront * CF(0, -0.45, -0.55), C.Bulb, range or 18, 0.9, { powered = true }, out)
end

-- Text painted on a part's front face (cheap: one SurfaceGui).
local function paint(p: BasePart, text: string, color: Color3?, font: Enum.Font?, face: Enum.NormalId?)
	return Kit.label(p, text, {
		TextColor3 = color or C.SignWhite,
		Font = font or Enum.Font.Fondamento,
		Face = face or Enum.NormalId.Front,
	})
end

-- A sun-head mascot (papier-mâché ball with rays) at world cf, diameter s. Decoration only.
local function sunHead(parent: Instance, cf: CFrame, s: number, rays: number?)
	local head = part(parent, V3(s, s, s * 0.92), cf, C.SunYellow, M.Sand, { Name = "SunHead" })
	head.Shape = Enum.PartType.Ball
	local n = rays or 10
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local len = s * (if i % 3 == 1 then 0.2 else 0.36)
		local r = s / 2 + len / 2 - 0.1
		deco(
			parent,
			V3(s * 0.16, len, s * 0.1),
			cf * CF(math.cos(a) * r, math.sin(a) * r, 0) * ANG(0, 0, a - math.pi / 2),
			C.SunOrange,
			M.Sand
		)
	end
	-- The painted grin.
	deco(parent, V3(s * 0.5, s * 0.06, 0.05), cf * CF(0, -s * 0.18, -s * 0.46), C.Char, M.SmoothPlastic)
	for _, x in { -1, 1 } do
		deco(parent, V3(s * 0.12, s * 0.05, 0.05), cf * CF(x * s * 0.18, s * 0.12, -s * 0.45), C.Char, M.SmoothPlastic)
	end
	return head
end

-- Lore ---------------------------------------------------------------------------------------------------

local TEXT = {
	Rules = "CAMP SUNDOWN RULES\n\n1. Lights out at nine.\n2. No swimming after dark.\n3. No running in the lodge.\n4. Buddy system at all times.\n\nYour counselor is always watching!\n— W. Pruitt, Head Lifeguard",
	Clipping = "LAKE COUNTY LEDGER — August 9, 1968\n\nBOY, 11, DROWNS AT SUMMER CAMP\n\nEli Hartley, 11, drowned in Lake Sundown late Thursday after slipping out of his cabin past lights out. He'd talked all week of swimming to the island off the swim beach.\n\nLifeguard Walter Pruitt, 19, heard splashing, blew his whistle three times, then went in after him. The body was recovered Friday.\n\nCamp Sundown will close for the season.",
	Logbook = "STAFF LOG — W.P.\n\nJune '69. Camp stays closed. The board says the lake is \"a liability.\" I said I'd look after it.\nJuly '74. Bought the land at auction. Nobody else bid.\nAug '81. Painted the sun again. Kept the grin.\nAug '90. Lights on the island. I blew three times. Nobody came in.\nJune '03. They'll come back if I write. Counselors always came back.\n\nEvery night: lights out at nine. No swimming. No running. Buddies.\nI keep the rules. I always kept the rules.",
	Letter = "DRAFT\n\nDear Counselor,\nCamp Sundown is REOPENING this summer! Room and board provided.\nReport by sundown. The lake road bridge is out: take the logging road and come in the back way.\nOur new counselor can't wait to meet you.\nLights out at nine!\n— W. Pruitt, Director\n\n(three lines below, scratched out so hard the pen tore the paper)",
	DiaryA = "Counselor's diary — Aug 6 '68\n\nEli Hartley (Gold Suns) asked AGAIN how far the island is. A hundred yards and a hundred rules, I said. If Gold wins colour war, he's swimming out to plant the flag.\nWalt laughed and blew his whistle at him. Walt takes that whistle everywhere.",
	DiaryB = "Counselor's diary — Aug 8 '68, very late\n\nCouldn't sleep. Walt was down on the beach, still in the parade sun head he'd worn all day.\nJust standing at the water.\nThen three whistles. Then he went in, head and all.\nI should have gone down. I should have gone down.",
	Eli = "Dear Mom,\nGold Suns are WINNING colour war!! Walt is our lifeguard and he is the funnest. He wears the big sun head and does the voice.\nIf we win I am swimming to the island to put our flag on it. Dont worry I am a good swimmer.\nLove, Eli\nP.S. Lights out is SO early.",
	Nurse = "INFIRMARY LOG — August '68\n\n8/8 11:50 pm. W. Pruitt carried in, hypothermic. Wouldn't let go of the costume head. Kept asking if the Hartley boy was back in his bunk.\n8/9 Search called off at first light.\n8/9 Mr. Pruitt discharged himself. Took the whistle.",
	SignOut = "BOAT SIGN-OUT\n\n8/8 Canoe 2 — Red Hawks — out 2:15 / in 3:10\n8/8 Canoe 4 — Gold Suns — out 3:30 / in 4:00\n8/8 Rowboat — W.P. — out 11:20 pm — (no return time)\n\n6/14 (no year) Motorboat — W.P. — fuel LOW. Gas can is in the cage.",
	Program = 'IN LOVING MEMORY\nELI HARTLEY\n1957 – 1968\n"Always a Sundown camper."\n\nVespers Point · Hymn 214\nPlease, no swimming today.',
	Menu = "MESS HALL\n\nTODAY: Sloppy joes.\nTOMORROW: Sloppy joes.\n\nColour war standings are posted in the LODGE.\nKitchen closes 8:30. Lights out at nine!",
	Ranger = "RANGER STATION 7 — LOG\n\nSep 12. Lights on the island again. That camp's been shut for years.\nSep 19. Whistle over the water at 3 am. Three blasts. Then splashing.\nOct 2. Somebody's fixing up the old camp. Big fella, yellow jacket. Wouldn't wave back.\nOct 3. Radio still raises the county on channel 9. I'm not going over there.",
	Kennel = "DOGS\n\nFeed twice a day. Do NOT let them off the chain after lights out.\nThey bark, he comes. That's the deal.",
}

-- The lodge ---------------------------------------------------------------------------------------------
-- Ground floor: the great hall (fireplace, piano, long tables, the colour-war standings) and the
-- canteen, a stair hall up and down. Upstairs: the staff dorm, the records room, a storeroom.
-- Below the east wing: the boiler room with the old generator and the fuse box.

local function lodge()
	local s = CL.Lodge
	local b = newB("Lodge", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 1.5, "Lodge")
	local hw, hd = b.w / 2, b.d / 2
	local H1, F2, H2, BF = 12, 12.6, 10.4, -11
	local m = b.m

	-- Basement hole and shell (under the east wing, x 8..hw).
	carveB(b, 8, BF - 1.5, -hd - 0.4, hw + 0.4, 0, hd + 0.4)
	Kit.slab(m, b.f, 8, -hd, hw, hd, BF, 1, C.Concrete, M.Concrete)
	local stone = { t = 0.8, color = C.StoneDark, material = M.Cobblestone }
	iwall(b, 8, -hd, hw, -hd, BF, 10.6, {}, stone)
	iwall(b, hw, -hd, hw, hd, BF, 10.6, {}, stone)
	iwall(b, hw, hd, 8, hd, BF, 10.6, {}, stone)
	iwall(b, 8, hd, 8, -hd, BF, 10.6, {}, stone)
	iwall(b, 8, 0, hw, 0, BF, 10.6, { A(30, 5, 9.4) }, { color = C.Concrete, material = M.Concrete })

	-- Ground floor (hole over the cellar stairs at x 12..28, z 2..7).
	foundation(b, -hw, -hd, 8, hd)
	floor(b, -hw, -hd, 12, hd)
	floor(b, 12, -hd, 28, 2)
	floor(b, 12, 7, 28, hd)
	floor(b, 28, -hd, hw, hd)
	walls(b, 0, H1, {
		front = {
			Wn(-26),
			D(-12, "Lodge doors", { width = 7, window = true }),
			Wn(-2, 4, true),
			D(18, "Canteen door"),
			Wn(30),
		},
		right = { Wn(-12), Wn(10) },
		back = { Wn(-30), D(-17, "Back door"), Wn(2) },
		left = { Wn(-14), Wn(14) },
	}, { color = C.Log, material = M.Wood })
	iwall(b, 8, -hd, 8, hd, 0, H1, { A(-10, 6), A(10, 6) }, { color = C.Log, material = M.Wood })
	iwall(b, 8, 0, hw, 0, 0, H1, {}, { color = C.Log, material = M.Wood })
	porch(b, -27, 27, 6, 11, -12, 8)

	-- Stairs: up to the first floor along the north side, down to the cellar beside them.
	Kit.stairs(m, b.f, V3(12, 0, 17), V3(28.5, F2, 17), 5, C.PlankDark)
	Kit.stairs(m, b.f, V3(28, BF, 4.5), V3(12, 0, 4.5), 5, C.PlankDark)
	part(m, V3(15, 3, 0.3), b.f * CF(20.5, 1.5, 2), C.LogDark, M.Wood, { Name = "Rail" })
	part(m, V3(15, 3, 0.3), b.f * CF(20.5, 1.5, 7), C.LogDark, M.Wood, { Name = "Rail" })
	part(m, V3(0.3, 3, 5), b.f * CF(28, 1.5, 4.5), C.LogDark, M.Wood, { Name = "Rail" })

	-- First floor (hole over the stairs at x 12..30, z 14.5..19.5).
	Kit.slab(m, b.f, -hw, -hd, 12, hd, F2, 0.6, C.Floor, M.WoodPlanks)
	Kit.slab(m, b.f, 12, -hd, 28.5, 14.5, F2, 0.6, C.Floor, M.WoodPlanks)
	Kit.slab(m, b.f, 12, 19.5, 28.5, hd, F2, 0.6, C.Floor, M.WoodPlanks)
	Kit.slab(m, b.f, 28.5, -hd, hw, hd, F2, 0.6, C.Floor, M.WoodPlanks)
	part(m, V3(15.5, 3, 0.3), b.f * CF(20.75, F2 + 1.5, 14.5), C.LogDark, M.Wood, { Name = "Rail" })
	part(m, V3(0.3, 3, 5), b.f * CF(12, F2 + 1.5, 17), C.LogDark, M.Wood, { Name = "Rail" })
	walls(b, F2, H2, {
		front = { Wn(-26), Wn(-16, 4, true), Wn(-2), Wn(14), Wn(26) },
		right = { Wn(-10) },
		back = { Wn(-24), Bd(-2), Wn(20) },
		left = { Wn(-12) },
	}, { color = C.Siding })
	iwall(b, -11, -hd, -11, hd, F2, H2, { D(10, "Dorm door") })
	iwall(b, 8, -hd, 8, hd, F2, H2, { D(10, "Records room door") })
	iwall(b, 8, 0, hw, 0, F2, H2, { D(20, "Storeroom door") })
	roof(b, F2 + H2 - 0.2, 10, 1.5, C.ShingleGreen)
	-- Fieldstone chimney on the west end.
	part(m, V3(2.6, H1, 9), b.f * CF(-31.4, H1 / 2, 0), C.Stone, M.Cobblestone, { Name = "Hearth" })
	deco(m, V3(0.1, 3.2, 4.4), b.f * CF(-30.05, 1.9, 0), C.Char, M.SmoothPlastic)
	part(m, V3(2, 0.3, 7), b.f * CF(-29.2, 0.15, 0), C.StoneDark, M.Slate)
	part(m, V3(1, 0.4, 9.6), b.f * CF(-29.7, 4.6, 0), C.LogDark, M.Wood, { Name = "Mantel" })
	local cb = b.lo - b.fy - 1
	part(m, V3(4, 35 - cb, 6), b.f * CF(-35.4, (35 + cb) / 2, 0), C.Stone, M.Cobblestone, { Name = "Chimney" })
	local est = part(m, V3(8, 1.6, 0.2), b.f * CF(-30, 7.4, 0) * ANG(0, RAD(-90), 0), C.SignBrown, M.Wood)
	paint(est, "CAMP SUNDOWN · EST. 1949", C.SunYellow)

	-- The great hall.
	for i, z in { -12, -2, 8 } do
		Kit.table(m, b.f * CF(-6, 0, z), 11, 3.4, 2.8, C.Plank)
		Kit.bench(m, b.f * CF(-6, 0, z - 2.6), 10, C.PlankDark)
		Kit.bench(m, b.f * CF(-6, 0, z + 2.6), 10, C.PlankDark)
		if i == 2 then
			note(
				b,
				-4,
				2.8,
				z,
				"Colour war tally",
				"Pencilled tallies on a napkin: RED, BLUE, GREEN, GOLD, rubbed out and redone. The real standings are on the board by the piano."
			)
		end
	end
	local couch = Color3.fromRGB(112, 54, 44)
	part(m, V3(3, 1.6, 8), b.f * CF(-24.5, 0.8, 0), couch, M.Fabric, { Name = "Couch" })
	part(m, V3(1, 3.4, 8), b.f * CF(-23, 1.7, 0), couch, M.Fabric)
	for _, z in { -4.4, 4.4 } do
		part(m, V3(3.6, 2.4, 0.9), b.f * CF(-24.3, 1.2, z), couch:Lerp(C.LogDark, 0.3), M.Fabric)
	end
	deco(m, V3(8, 0.06, 11), b.f * CF(-26.5, 0.03, 0), C.Blanket, M.Fabric)
	-- Folding chairs pulled up to the hearth (in the dark, you walk into them).
	knockable(b, "CampChair", -18, 0, -7, 80)
	knockable(b, "CampChair", -18.5, 0, 6, 105)
	local woodbox = part(m, V3(3, 2, 2), b.f * CF(-30.5, 1, 8), C.LogDark, M.Wood, { Name = "Woodbox" })
	search(woodbox, "Woodbox", "Lodge", { noise = 6 })
	-- Piano against the back wall.
	part(m, V3(6, 4.4, 2.2), b.f * CF(-25, 2.2, 19.3), C.LogDark, M.Wood, { Name = "Piano" })
	deco(m, V3(5.4, 0.2, 0.9), b.f * CF(-25, 2.9, 17.9), C.Trim, M.SmoothPlastic)
	local pbench = part(m, V3(3.4, 1.8, 1.2), b.f * CF(-25, 0.9, 16.2), C.LogDark, M.Wood, { Name = "PianoBench" })
	search(pbench, "Piano bench", "Lodge")
	-- The colour-war board.
	local board =
		part(m, V3(6, 4, 0.2), b.f * CF(-9, 6.5, hd - 0.5), Color3.fromRGB(44, 52, 46), M.Slate, { Name = "Standings" })
	out.Parts.Standings = board
	local head = part(m, V3(6.4, 0.9, 0.2), b.f * CF(-9, 9, hd - 0.5), C.SignBrown, M.Wood)
	paint(head, "COLOUR WAR '68", C.SunYellow)
	local trophies = Kit.shelves(m, b.f * CF(-3, 0, hd - 1.1), 5, 6.5, 3, C.PlankDark)
	search(trophies, "Trophy case", "Lodge")
	for i = 0, 2 do
		local t = deco(m, V3(0.6, 1.2, 0.6), b.f * CF(-4.5 + i * 1.5, 2.7, hd - 1.3), C.SunYellow, M.Metal)
		t.Shape = Enum.PartType.Cylinder
		t.CFrame = b.f * CF(-4.5 + i * 1.5, 2.65, hd - 1.3) * ANG(0, 0, RAD(90))
	end
	local lost = crate(m, b.f * CF(6, 0, 17.5), 2.6)
	search(lost, "Lost & found", "Lodge")
	poster(m, b.f * CF(-20, 6.5, -hd + 0.4) * ANG(0, math.pi, 0), 3, 4, "Camp rules", TEXT.Rules, "Lodge")
	for _, x in { -21, 6.8 } do
		deco(m, V3(0.5, 6, 0.2), b.f * CF(x, 6, hd - 0.5) * ANG(0, 0, RAD(12)), C.Plank, M.Wood, { Name = "Paddle" })
	end
	hangLamp(b, -16, H1, 0, 30, 1.2, true)
	hangLamp(b, -2, H1, 2, 24, 0.9)
	coin(b, -16, 0, 12)

	-- The canteen.
	part(m, V3(12, 3.2, 2), b.f * CF(20, 1.6, -8), C.PlankDark, M.Wood, { Name = "Counter" })
	local register = part(m, V3(1.6, 1, 1.2), b.f * CF(16, 3.7, -8), C.Steel, M.Metal, { Name = "Register" })
	search(register, "Cash register", "Lodge", { noise = 9, sound = "Drawer" })
	local cshelf = Kit.shelves(m, b.f * CF(24, 0, -hd + 1.1) * ANG(0, math.pi, 0), 6, 6, 3, C.PlankDark)
	search(cshelf, "Canteen shelves", "Lodge")
	knockable(b, "WasteBasket", 11.5, 0, -18.5)
	local _, cooler = Kit.store("Cooler", m, b.f * CF(30, 0, -3))
	search(
		cooler or part(m, V3(3, 1.4, 1.6), b.f * CF(30, 0.7, -3), C.SignGreen, M.SmoothPlastic),
		"Canteen cooler",
		"Lodge"
	)
	for i = 0, 1 do
		local jar = deco(m, V3(0.8, 1, 0.8), b.f * CF(22 + i * 1.4, 3.7, -8), C.Glass, M.Glass, { Transparency = 0.4 })
		jar.Shape = Enum.PartType.Cylinder
		jar.CFrame = b.f * CF(22 + i * 1.4, 3.7, -8) * ANG(0, 0, RAD(90))
	end
	hangLamp(b, 20, H1, -12, 20, 0.9)

	-- First floor: staff dorm (west), records room (middle), storeroom (east, south of the hall).
	for i, x in { -29, -22, -15 } do
		local cf = b.f * CF(x, F2, 17) * ANG(0, RAD(90), 0)
		bed(m, cf, if i == 2 then C.Blanket else Color3.fromRGB(70, 74, 92))
		if i ~= 2 then
			Kit.hideUnder(m, cf, out, "Under the bed")
		end
	end
	Kit.hideWardrobe(m, b.f * CF(-31.45, F2, -12) * ANG(0, RAD(-90), 0), out, "Wardrobe")
	search(dresser(m, b.f * CF(-20, F2, -hd + 1.3) * ANG(0, math.pi, 0)), "Dresser", "Lodge")
	local fl, lid, lidOpen = Kit.footlocker(m, b.f * CF(-22, F2, 11.6))
	search(fl, "Staff footlocker", "Lodge", { lid = lid, lidOpen = lidOpen })
	for i, x in { -8, -5 } do
		local _, fc = Kit.store("FilingCabinet", m, b.f * CF(x, F2, hd - 1.4))
		fc = fc
			or part(m, V3(2.4, 4.4, 2), b.f * CF(x, F2 + 2.2, hd - 1.4), C.Steel, M.Metal, { Name = "FilingCabinet" })
		search(
			fc,
			"Filing cabinet",
			"Lodge",
			{ label = if i == 1 then "Filing cabinet (1950s)" else "Filing cabinet (1960s)" }
		)
	end
	local _, drawers = Kit.desk(m, b.f * CF(-1, F2, -6))
	search(drawers, "Records desk", "Lodge")
	note(
		b,
		-2,
		F2 + 3.05,
		-6,
		"Enrolment card",
		"CAMP SUNDOWN — SESSION II, 1968\nHARTLEY, Eli. Age 11. Cabin: GOLD SUNS.\nSwimming: ADVANCED (signed W.P.)\nEmergency contact: Mrs. R. Hartley, Millbrook."
	)
	beamX(b, 8.4, hw - 0.4, F2 + H2 - 0.4, 8)
	hangLamp(b, 20, F2 + H2 - 0.75, 8, 22, 0.8)
	for i, x in { 14, 19, 27 } do
		local c = crate(m, b.f * CF(x, F2, -16 + (i % 2) * 3), 3)
		if i ~= 2 then
			search(c, "Storage crate", "Lodge")
		else
			-- An old parade sun head on a crate, watching the door. (The crate's searchable too:
			-- nothing here looks like a box you can open and isn't.)
			search(c, "Crate under the sun head", "Lodge")
			sunHead(m, b.f * CF(x, F2 + 4.1, -16) * ANG(0, math.pi + RAD(20), 0), 2.2, 8)
		end
	end
	floorStrip(b, -30, -16, -14, -4, F2)
	floorStrip(b, -8, -18, 5, -10, F2)
	floorStrip(b, 12, -18, 30, -6, F2)
	coin(b, -25, F2, -5)

	-- The boiler room.
	local gm = Kit.model("Generator", m)
	part(gm, V3(6.4, 0.5, 4), b.f * CF(20, BF + 0.25, -12), C.Plank, M.WoodPlanks, { Name = "Pallet" })
	part(gm, V3(4.6, 2.4, 2.6), b.f * CF(20, BF + 1.7, -12), Color3.fromRGB(70, 96, 70), M.Metal, { Name = "Body" })
	part(gm, V3(2.2, 1.6, 2.2), b.f * CF(18.8, BF + 3.7, -12), C.Iron, M.Metal, { Name = "Engine" })
	local tank = part(gm, V3(2.6, 1.4, 1.4), b.f * CF(21.2, BF + 3.6, -12), C.Rust, M.CorrodedMetal, { Name = "Tank" })
	tank.Shape = Enum.PartType.Cylinder
	for _, z in { -13.2, -10.8 } do
		part(gm, V3(4.8, 0.2, 0.2), b.f * CF(20, BF + 3, z), C.Iron, M.Metal)
	end
	part(gm, V3(0.4, 0.5, 0.4), b.f * CF(19, BF + 3.1, -13.4), C.Iron, M.Metal)
	local choke = part(
		gm,
		V3(0.25, 1.2, 0.25),
		b.f * CF(19, BF + 3.9, -13.4) * ANG(RAD(-15), 0, 0),
		Color3.fromRGB(170, 40, 30),
		M.SmoothPlastic,
		{ Name = "Choke" }
	)
	local housing = part(gm, V3(0.5, 1.4, 1.4), b.f * CF(22.55, BF + 2.2, -12), C.Iron, M.Metal)
	housing.Shape = Enum.PartType.Cylinder
	local cord =
		part(gm, V3(0.9, 0.3, 0.3), b.f * CF(23.1, BF + 2.2, -12.3), C.Char, M.SmoothPlastic, { Name = "Cord" })
	local exhaust =
		part(gm, V3(0.5, 2.4, 0.5), b.f * CF(19.4, BF + 5.6, -11.4), C.Rust, M.CorrodedMetal, { Name = "Exhaust" })
	gm.PrimaryPart = gm:FindFirstChild("Body") :: BasePart
	out.Parts.Generator = gm
	out.Parts.GenChoke = choke
	out.Parts.GenCord = cord
	out.Parts.GenExhaust = exhaust
	local chokeTag = part(
		m,
		V3(1.2, 0.5, 0.06),
		b.f * CF(20, BF + 2.2, -13.33),
		C.SignWhite,
		M.SmoothPlastic,
		{ CanCollide = false }
	)
	paint(chokeTag, "CHOKE · PULL", C.Char, Enum.Font.SourceSansBold)
	-- The fuse box on the east wall.
	local fb = part(
		m,
		V3(2.4, 3, 0.3),
		b.f * CF(32.45, BF + 5, -8) * ANG(0, RAD(90), 0),
		C.Steel,
		M.Metal,
		{ Name = "FuseBox" }
	)
	out.Parts.FuseBox = fb
	for i = 1, 3 do
		local slot = part(m, V3(0.5, 0.8, 0.12), fb.CFrame * CF((i - 2) * 0.7, -0.2, -0.2), C.Char, M.SmoothPlastic, {
			Name = "FuseSlot" .. i,
			CanCollide = false,
		})
		out.Parts["FuseSlot" .. i] = slot
	end
	local stencil =
		part(m, V3(2.2, 0.5, 0.06), fb.CFrame * CF(0, 1.15, -0.18), C.Steel, M.Metal, { CanCollide = false })
	paint(stencil, "MAIN FUSES · 3", C.SunYellow, Enum.Font.SourceSansBold)
	deco(m, V3(0.25, 4.3, 0.25), b.f * CF(32.4, BF + 8.65, -8), C.Iron, M.Metal, { Name = "Conduit" })
	local boiler = part(
		m,
		V3(7, 5, 5),
		b.f * CF(28, BF + 3.5, -16.5) * ANG(0, 0, RAD(90)),
		C.Rust,
		M.CorrodedMetal,
		{ Name = "Boiler" }
	)
	boiler.Shape = Enum.PartType.Cylinder
	part(m, V3(0.8, 3.6, 0.8), b.f * CF(28, BF + 8.8, -16.5), C.Iron, M.Metal, { Name = "Flue" })
	local _, wb = Kit.desk(m, b.f * CF(12.5, BF, -16) * ANG(0, RAD(-90), 0), C.PlankDark)
	search(wb, "Workbench", "Lodge", { noise = 8, sound = "Drawer" })
	local pshelf = Kit.shelves(m, b.f * CF(14, BF, -1.05), 5, 6, 3, C.PlankDark)
	search(pshelf, "Parts shelf", "Lodge")
	hangLamp(b, 20, -0.4, -6, 26, 1.0, true)
	-- Storage, north of the boiler room.
	local sc = crate(m, b.f * CF(20, BF, 14), 3)
	search(sc, "Storage crate", "Lodge")
	search(crate(m, b.f * CF(23.4, BF, 15), 2.4), "Small crate", "Lodge")
	Kit.store("RustyDrum", m, b.f * CF(30, BF, 18))
	hangLamp(b, 18, -0.4, 13, 18, 0.7)

	Kit.indoors(out, "Lodge", b.f, -hw, -0.5, -hd, hw, H1, hd)
	Kit.indoors(out, "LodgeUp", b.f, -hw, F2 - 0.3, -hd, hw, F2 + H2 + 10, hd)
	Kit.indoors(out, "LodgeBasement", b.f, 8, BF - 0.5, -hd, hw, -0.4, hd)
	for _, p in
		{
			V3(-20, 0, -10),
			V3(-6, 0, 6),
			V3(20, 0, -14),
			V3(10, 0, 10),
			V3(20, F2, 8),
			V3(-22, F2, 0),
			V3(-1, F2, -12),
			V3(24, F2, -10),
			V3(26, BF, -6),
			V3(18, BF, 12),
		}
	do
		node("Lodge", b, p.X, p.Y, p.Z)
	end
	respawn(b, -12, 0, -24)
	return b
end

-- The director's house -----------------------------------------------------------------------------------
-- Walt Pruitt's. Ground floor: living room, kitchen, the stair hall. Upstairs: his office (PA
-- rack, the safe, the desk mic) behind a locked door, his bedroom. Down the kitchen stairs: the
-- workshop where he makes the sun heads, and the shrine. A dog run out back.

local function director()
	local s = CL.Director
	local b = newB("Director", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 1.5, "Director")
	local hw, hd = b.w / 2, b.d / 2
	local H1, F2, H2, BF = 11, 11.6, 10, -11
	local m = b.m
	local white = Color3.fromRGB(176, 170, 152)

	-- Basement under the middle (x -6..12).
	carveB(b, -6.4, BF - 1.5, -hd - 0.4, 12.4, 0, hd + 0.4)
	Kit.slab(m, b.f, -6, -hd, 12, hd, BF, 1, C.Concrete, M.Concrete)
	local stone = { t = 0.8, color = C.StoneDark, material = M.Cobblestone }
	iwall(b, -6, -hd, 12, -hd, BF, 10.6, {}, stone)
	iwall(b, 12, -hd, 12, hd, BF, 10.6, {}, stone)
	iwall(b, 12, hd, -6, hd, BF, 10.6, {}, stone)
	iwall(b, -6, hd, -6, -hd, BF, 10.6, {}, stone)

	-- Ground floor (hole over the cellar stairs at x 6.7..11.7, z -1..11).
	foundation(b, -hw, -hd, -6, hd)
	foundation(b, 12, -hd, hw, hd)
	floor(b, -hw, -hd, 6.7, hd)
	floor(b, 6.7, -hd, 11.7, -1)
	floor(b, 6.7, 11, 11.7, hd)
	floor(b, 11.7, -hd, hw, hd)
	walls(b, 0, H1, {
		front = { Wn(-14), D(-4, "Front door", { window = true }), Wn(6), Wn(15) },
		right = { Wn(-4), Wn(10) },
		back = { Wn(15), Wn(2), D(-12, "Back door") },
		left = { Wn(-6), Wn(6) },
	}, { color = white })
	iwall(b, 12, -hd, 12, hd, 0, H1, { A(-12, 5, 9.4) }, { color = C.Wallpaper })
	porch(b, -10, 2, 5, 10, -4, 6)
	wallLamp(m, b.f * CF(0.4, 8.4, -hd - 0.4))
	Kit.stairs(m, b.f, V3(15.9, 0, -9), V3(15.9, F2, 7), 5, C.PlankDark)
	Kit.stairs(m, b.f, V3(9.2, BF, 11), V3(9.2, 0, -1), 5, C.PlankDark)
	part(m, V3(0.3, 3, 11), b.f * CF(6.7, 1.5, 5.5), C.LogDark, M.Wood, { Name = "Rail" })
	part(m, V3(5, 3, 0.3), b.f * CF(9.2, 1.5, 11), C.LogDark, M.Wood, { Name = "Rail" })

	-- First floor (hole over the stairs at x 13.4..hw, z -9..7).
	Kit.slab(m, b.f, -hw, -hd, 13.4, hd, F2, 0.6, C.Floor, M.WoodPlanks)
	Kit.slab(m, b.f, 13.4, -hd, hw, -9, F2, 0.6, C.Floor, M.WoodPlanks)
	Kit.slab(m, b.f, 13.4, 7, hw, hd, F2, 0.6, C.Floor, M.WoodPlanks)
	walls(b, F2, H2, {
		front = { Wn(-12), Wn(-4), Wn(6, 4, true) },
		right = { Wn(10) },
		back = { Wn(-10), Wn(8) },
		left = { Wn(-4) },
	}, { color = white })
	iwall(b, -hw, 8, 12, 8, F2, H2, {
		D(-6, "Office door", { key = "OfficeKey", tag = "OfficeDoor", color = C.LogDark }),
		D(6, "Bedroom door"),
	}, { color = C.Wallpaper })
	iwall(b, 0, -hd, 0, 8, F2, H2, {}, { color = C.Wallpaper })
	iwall(b, 12, -hd, 12, 8, F2, H2, {}, { color = C.Wallpaper })
	roof(b, F2 + H2 - 0.2, 8, 1.4, C.Shingle)

	-- Living room and kitchen.
	local couch = Color3.fromRGB(70, 82, 70)
	part(m, V3(8, 1.6, 3), b.f * CF(-11, 0.8, -4), couch, M.Fabric, { Name = "Couch" })
	part(m, V3(8, 3.2, 1), b.f * CF(-11, 1.6, -2.6), couch, M.Fabric)
	part(m, V3(3, 2.2, 3), b.f * CF(-4.5, 1.1, -9), couch:Lerp(C.LogDark, 0.4), M.Fabric, { Name = "Armchair" })
	deco(m, V3(10, 0.06, 7), b.f * CF(-10, 0.03, -8), Color3.fromRGB(110, 70, 50), M.Fabric)
	local radio = part(
		m,
		V3(3.2, 3.4, 1.6),
		b.f * CF(-17.8, 1.7, 2) * ANG(0, RAD(-90), 0),
		C.LogDark,
		M.Wood,
		{ Name = "RadioCabinet" }
	)
	deco(m, V3(2, 1.2, 0.08), radio.CFrame * CF(0, 0.6, -0.82), Color3.fromRGB(150, 130, 90), M.Fabric)
	search(radio, "Radio cabinet", "Director")
	search(dresser(m, b.f * CF(-9, 0, -hd + 1.3) * ANG(0, math.pi, 0), 3.4, 3.4), "Bureau", "Director")
	local chest, clid, copen = Kit.footlocker(m, b.f * CF(2.5, 0, -13.6) * ANG(0, math.pi, 0), C.LogDark)
	search(chest, "Hall chest", "Director", { lid = clid, lidOpen = copen })
	local cupboard = part(m, V3(10, 3, 2), b.f * CF(-3, 1.5, 13.6), C.Trim, M.Wood, { Name = "Cupboard" })
	search(cupboard, "Kitchen cupboard", "Director", { noise = 7 })
	part(m, V3(3, 3, 2.2), b.f * CF(-10, 1.5, 13.5), C.Iron, M.Metal, { Name = "Stove" })
	local icebox = part(m, V3(2.6, 5.5, 2.4), b.f * CF(4, 2.75, 13.4), C.Trim, M.SmoothPlastic, { Name = "Icebox" })
	search(icebox, "Icebox", "Director")
	Kit.table(m, b.f * CF(-2, 0, 4), 4, 3, 2.8, C.Plank)
	for _, x in { -4.2, 0.2 } do
		part(m, V3(1.4, 1.6, 1.4), b.f * CF(x, 0.8, 4), C.PlankDark, M.Wood, { Name = "Chair" })
	end
	note(
		b,
		-1.5,
		2.8,
		4.3,
		"Grocery list",
		"Bread. Coffee. Dog food (2). Glue. Newspaper — lots. Yellow paint. Whistle cord."
	)
	hangLamp(b, -8, H1, -2, 24, 0.9)
	hangLamp(b, 0, H1, 10, 18, 0.8)
	coin(b, -14, 0, -10)

	-- The office.
	local _, desk = Kit.desk(m, b.f * CF(-10, F2, -4))
	search(desk, "Desk drawers", "Office", { sound = "Drawer" })
	local mic = part(m, V3(0.3, 0.9, 0.3), b.f * CF(-11.2, F2 + 3.45, -4.4), C.Chrome, M.Metal, { Name = "Mic" })
	deco(m, V3(0.8, 0.12, 0.8), b.f * CF(-11.2, F2 + 3.06, -4.4), C.Iron, M.Metal)
	out.Parts.Mic = mic
	deco(m, V3(0.5, 0.9, 0.5), b.f * CF(-8, F2 + 3.45, -4.8), C.Iron, M.Metal)
	Kit.lamp(m, b.f * CF(-8, F2 + 4.05, -4.8), C.Lamp, 16, 0.9, { powered = true, shadows = true }, out)
	note(b, -9.4, F2 + 3.02, -3.8, "Staff log", TEXT.Logbook, "Office")
	note(b, -12.6, F2 + 3.02, -3.6, "Letter draft", TEXT.Letter, "Office")
	knockable(b, "WasteBasket", -7.2, F2, -1)
	local _, chair = Kit.store("OfficeChair", m, b.f * CF(-10, F2, -1.8))
	if not chair then
		part(m, V3(1.8, 2, 1.8), b.f * CF(-10, F2 + 1, -1.8), C.LogDark, M.Wood, { Name = "Chair" })
	end
	-- The PA rack and its plug.
	local rack = part(
		m,
		V3(2.5, 6, 2),
		b.f * CF(-17.6, F2 + 3, 2) * ANG(0, RAD(-90), 0),
		Color3.fromRGB(54, 54, 50),
		M.Metal,
		{ Name = "PAPanel" }
	)
	out.Parts.PAPanel = rack
	for i = 0, 2 do
		deco(m, V3(0.3, 0.3, 0.12), rack.CFrame * CF(-0.7 + i * 0.7, 1.4, -1.04), C.Chrome, M.Metal)
	end
	local meter =
		part(m, V3(1.8, 0.7, 0.06), rack.CFrame * CF(0, 2.3, -1.02), C.Paper, M.SmoothPlastic, { CanCollide = false })
	paint(meter, "PUBLIC ADDRESS", C.Char, Enum.Font.SourceSansBold)
	local plug =
		part(m, V3(0.4, 0.5, 0.5), b.f * CF(-18.35, F2 + 1.1, 5.4), C.Char, M.SmoothPlastic, { Name = "PAPlug" })
	out.Parts.PAPlug = plug
	Kit.rod(
		m,
		b.f * V3(-18.3, F2 + 1.1, 5.2),
		b.f * V3(-17.9, F2 + 0.3, 3.1),
		0.15,
		C.Char,
		M.SmoothPlastic,
		{ CanCollide = false, CanQuery = false }
	)
	-- The safe (hollow; its door hangs from the left edge).
	local safeCF = b.f * CF(-17.4, F2, -8) * ANG(0, RAD(-90), 0)
	local steel = Color3.fromRGB(62, 66, 64)
	part(m, V3(2.6, 0.35, 2.4), safeCF * CF(0, 0.175, 0), steel, M.Metal)
	local safe = part(m, V3(2.6, 0.35, 2.4), safeCF * CF(0, 2.825, 0), steel, M.Metal, { Name = "Safe" })
	part(m, V3(2.6, 2.3, 0.35), safeCF * CF(0, 1.5, 1.025), steel, M.Metal)
	for _, x in { -1.125, 1.125 } do
		part(m, V3(0.35, 2.3, 2.4), safeCF * CF(x, 1.5, 0), steel, M.Metal)
	end
	local sdoor = part(
		m,
		V3(1.9, 2.3, 0.25),
		safeCF * CF(0, 1.5, -1.075),
		steel:Lerp(C.Iron, 0.3),
		M.Metal,
		{ Name = "SafeDoor" }
	)
	local dial = deco(m, V3(0.12, 0.6, 0.6), safeCF * CF(0.2, 1.75, -1.25) * ANG(0, RAD(90), 0), C.Chrome, M.Metal)
	dial.Shape = Enum.PartType.Cylinder
	out.Parts.Safe = safe
	out.Parts.SafeDoor = sdoor
	out.Spots.SafeHinge = safeCF * CF(-0.95, 1.5, -1.075)
	out.Spots.SafeInside = safeCF * CF(0, 0.6, 0)
	local books = Kit.shelves(m, b.f * CF(-14, F2, 7.1), 5, 7, 4, C.PlankDark)
	search(books, "Bookcase", "Office")
	for i = 0, 2 do
		deco(
			m,
			V3(3.8, 1.1, 0.9),
			b.f * CF(-14, F2 + 0.75 + i * 1.7, 7.2),
			Color3.fromRGB(90 + i * 20, 60, 44),
			M.Fabric
		)
	end
	local fc = part(m, V3(2.4, 4.4, 2), b.f * CF(-2, F2 + 2.2, -13.6), C.Steel, M.Metal, { Name = "FilingCabinet" })
	search(fc, "Filing cabinet", "Office", { sound = "Drawer" })
	out.Spots.OfficeHunt = b.f * CF(-9, F2, 1)
	coin(b, -6, F2, -10)

	-- The bedroom.
	local bcf = b.f * CF(9.8, F2, -4) * ANG(0, RAD(90), 0)
	bed(m, bcf, Color3.fromRGB(120, 96, 50))
	Kit.hideUnder(m, bcf, out, "Under the bed")
	Kit.hideWardrobe(m, b.f * CF(1.4, F2, -11) * ANG(0, RAD(-90), 0), out, "Wardrobe")
	search(dresser(m, b.f * CF(10, F2, -hd + 1.3) * ANG(0, math.pi, 0), 3, 3.4), "Dresser", "Director")
	search(dresser(m, b.f * CF(10, F2, 1.8) * ANG(0, RAD(90), 0), 1.8, 2.4), "Nightstand", "Director")
	local photo = part(m, V3(1.4, 1.8, 0.1), b.f * CF(6, F2 + 6, 7.7), C.LogDark, M.Wood, { CanCollide = false })
	paint(photo, "STAFF '68\nW.P. — HEAD LIFEGUARD", C.Paper, Enum.Font.SourceSans)
	floorStrip(b, 2, -13, 8, 5, F2)
	floorStrip(b, -14, 9, 10, 14, F2)

	-- The workshop and the shrine.
	local _, wb = Kit.desk(m, b.f * CF(-4.3, BF, -6) * ANG(0, RAD(-90), 0), C.PlankDark)
	search(wb, "Workbench", "Director", { sound = "Drawer" })
	for i, p in { V3(0, 0, -10), V3(3.2, 0, -11), V3(-2.4, 0, -12.6) } do
		part(m, V3(1.6, 0.3, 1.6), b.f * CF(p.X, BF + 0.15, p.Z), C.PlankDark, M.Wood)
		part(m, V3(0.3, 4.4, 0.3), b.f * CF(p.X, BF + 2.5, p.Z), C.Iron, M.Metal, { Name = "WireForm" })
		if i < 3 then
			sunHead(m, b.f * CF(p.X, BF + 5.7, p.Z) * ANG(0, RAD(170 + i * 20), 0), 2.2, 8)
		else
			-- Still drying: bare papier-mâché, no paint, no rays yet.
			local raw = part(m, V3(2.2, 2.2, 2), b.f * CF(p.X, BF + 5.7, p.Z), C.Paper, M.Sand, { Name = "RawHead" })
			raw.Shape = Enum.PartType.Ball
		end
	end
	Kit.table(m, b.f * CF(0, BF, 13.2), 5, 2.4, 2.8, C.LogDark)
	local _, bear = Kit.store("TeddyBear", m, b.f * CF(-1.5, BF + 2.8, 13.3) * ANG(0, math.pi, 0))
	if not bear then
		part(
			m,
			V3(0.9, 1.2, 0.7),
			b.f * CF(-1.5, BF + 3.4, 13.3),
			Color3.fromRGB(130, 96, 60),
			M.Fabric,
			{ CanCollide = false }
		)
	end
	deco(m, V3(1, 1.3, 0.1), b.f * CF(0.5, BF + 3.5, 14.0) * ANG(RAD(-12), 0, 0), C.LogDark, M.Wood, { Name = "Photo" })
	deco(
		m,
		V3(1.4, 0.3, 1),
		b.f * CF(1.6, BF + 2.95, 12.8),
		Color3.fromRGB(196, 150, 40),
		M.Fabric,
		{ Name = "SwimTrunks" }
	)
	local paddle = part(
		m,
		V3(0.5, 5, 0.2),
		b.f * CF(2.3, BF + 2.5, 14.35) * ANG(0, 0, RAD(-8)),
		C.Plank,
		M.Wood,
		{ Name = "Paddle", CanCollide = false }
	)
	paint(paddle, "ELI", C.Char, Enum.Font.SourceSansBold)
	for _, x in { -2.2, 2.2 } do
		deco(m, V3(0.25, 0.6, 0.25), b.f * CF(x, BF + 3.1, 12.6), C.Paper, M.SmoothPlastic)
	end
	note(b, 0.6, BF + 2.82, 12.6, "Letter home", TEXT.Eli, "Director")
	poster(m, b.f * CF(-2.6, BF + 6, hd - 0.4), 2.2, 3, "Newspaper clipping", TEXT.Clipping, "Director")
	for i = 0, 3 do
		deco(
			m,
			V3(1.4 + (i % 2) * 0.6, 1.8, 0.05),
			b.f * CF(-5 + i * 1.6 + (i % 2) * 0.3, BF + 3.6 + (i % 3) * 1.6, hd - 0.43),
			C.Paper:Lerp(C.Soot, 0.15 * i),
			M.SmoothPlastic
		)
	end
	local box = crate(m, b.f * CF(4.4, BF, 13), 2)
	search(box, "Box of clippings", "Director", { noise = 4 })
	table.insert(out.Hides, MapHides.cabinet(m, b.f * CF(-4.6, BF, 8) * ANG(0, RAD(-90), 0)))
	out.Spots.Shrine = b.f * CF(0, BF, 10.6)
	hangLamp(b, 0, -0.4, -4, 20, 0.8)
	coin(b, 2, BF, -2)

	-- The dog run out back.
	local kz0, kz1, kx = 20, 34, 10
	local function post(x: number, z: number)
		local g = groundRel(b, x, z)
		part(m, V3(0.4, 6.8, 0.4), b.f * CF(x, g + 2.9, z), C.Iron, M.Metal, { Name = "Post" })
		return g
	end
	local wire = { Transparency = 0.55, CastShadow = false, Name = "Wire" }
	local function panel(x0: number, z0: number, x1: number, z1: number)
		local g = math.min(groundRel(b, x0, z0), groundRel(b, x1, z1))
		local len = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
		local size = if x0 == x1 then V3(0.1, 6, len) else V3(len, 6, 0.1)
		part(m, size, b.f * CF((x0 + x1) / 2, g + 3.2, (z0 + z1) / 2), C.Steel, M.Metal, wire)
	end
	for _, p in
		{ V2(-kx, kz0), V2(-2, kz0), V2(2, kz0), V2(kx, kz0), V2(kx, kz1), V2(-kx, kz1), V2(-kx, 27), V2(kx, 27) }
	do
		post(p.X, p.Y)
	end
	panel(-kx, kz0, -2, kz0)
	panel(2, kz0, kx, kz0)
	panel(kx, kz0, kx, kz1)
	panel(-kx, kz1, kx, kz1)
	panel(-kx, kz0, -kx, kz1)
	local dg = groundRel(b, 6, 30)
	part(m, V3(4, 3, 4), b.f * CF(6, dg + 1.4, 30), C.Red, M.WoodPlanks, { Name = "Doghouse" })
	deco(m, V3(1.6, 2, 0.1), b.f * CF(6, dg + 1.1, 27.97), C.Char, M.SmoothPlastic)
	for _, sx in { -1, 1 } do
		part(
			m,
			V3(4.6, 0.3, 2.8),
			b.f * CF(6 + sx * 1.1, dg + 3.4, 30) * ANG(0, 0, RAD(-sx * 35)) * CF(0, 0, 0),
			C.Shingle,
			M.Slate
		)
	end
	for _, x in { -3, -1.6 } do
		local bowl = deco(m, V3(0.4, 1.1, 1.1), b.f * CF(x, dg + 0.2, 31) * ANG(0, 0, RAD(90)), C.Steel, M.Metal)
		bowl.Shape = Enum.PartType.Cylinder
	end
	poster(m, b.f * CF(-7.5, 5.5, hd + 0.4) * ANG(0, math.pi, 0), 1.6, 2, "Kennel note", TEXT.Kennel, "Director")
	out.Spots.Kennel = b.f * CF(0, groundRel(b, 0, 27), 27)
	Kit.footprint(out, Kit.local2(b.f * V3(0, 0, 27)), 13)

	Kit.indoors(out, "Director", b.f, -hw, -0.5, -hd, hw, H1, hd)
	Kit.indoors(out, "DirectorUp", b.f, -hw, F2 - 0.3, -hd, hw, F2 + H2 + 8, hd)
	Kit.indoors(out, "Office", b.f, -hw, F2 - 0.3, -hd, 0, F2 + H2 + 8, 8)
	Kit.indoors(out, "DirectorBasement", b.f, -6, BF - 0.5, -hd, 12, -0.4, hd)
	for _, p in
		{
			V3(-8, 0, -6),
			V3(0, 0, 8),
			V3(15, 0, -12),
			V3(-9, F2, 0),
			V3(6, F2, -6),
			V3(0, F2, 11.5),
			V3(0, BF, 0),
			V3(-1, BF, -8),
		}
	do
		node("Director", b, p.X, p.Y, p.Z)
	end
	respawn(b, -4, 0, -18)
	return b
end

-- A timber pile from `bottom` up to under a deck at frame height `top` (frame-local).
local function pile(b: B, x: number, z: number, bottom: number, top: number?)
	local t = top or -0.5
	local p = part(
		b.m,
		V3(t - bottom, 1, 1),
		b.f * CF(x, (t + bottom) / 2, z) * ANG(0, 0, RAD(90)),
		C.LogDark,
		M.Wood,
		{ Name = "Pile" }
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The mess hall -------------------------------------------------------------------------------------------

local function mess()
	local s = CL.Mess
	local b = newB("Mess", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 1.5, "Mess")
	local hw, hd = b.w / 2, b.d / 2
	local H = 12
	local m = b.m
	foundation(b, -hw, -hd, hw, hd)
	floor(b, -hw, -hd, hw, hd)
	walls(b, 0, H, {
		front = { Wn(-22), D(-9, "Mess hall doors", { width = 7, window = true }), Wn(2), Bd(18) },
		right = { D(-10, "Kitchen door"), Wn(10) },
		back = { Wn(20), Wn(-2, 4, true), Wn(-20) },
		left = { Wn(-8), Wn(8) },
	}, { color = C.Log, material = M.Wood })
	iwall(b, 10, -hd, 10, hd, 0, H, { A(-6, 6) }, { color = C.Log, material = M.Wood })
	iwall(b, 10, 4, hw, 4, 0, H, { D(19, "Pantry door") })
	roof(b, H - 0.2, 8, 1.4, C.ShingleGreen)
	porch(b, -16, -2, 5, 10.5, -9, 8)
	beamX(b, -hw + 0.4, 9.75, H - 0.6, -2)
	hangLamp(b, -18, H - 0.95, -2, 28, 1.1, true)
	hangLamp(b, -2, H - 0.95, -2, 26, 0.9)
	beamX(b, 10.25, hw - 0.4, H - 0.6, -6)
	hangLamp(b, 19, H - 0.95, -6, 20, 0.9)

	-- Dining hall.
	for _, x in { -17, -2 } do
		for _, z in { -8, 6 } do
			Kit.table(m, b.f * CF(x, 0, z), 12, 3.4, 2.8, C.Plank)
			Kit.bench(m, b.f * CF(x, 0, z - 2.6), 11, C.PlankDark)
			Kit.bench(m, b.f * CF(x, 0, z + 2.6), 11, C.PlankDark)
		end
	end
	local serve = part(m, V3(2, 3.4, 10), b.f * CF(8.6, 1.7, 5), C.PlankDark, M.Wood, { Name = "ServingCounter" })
	search(serve, "Serving counter", "Mess")
	poster(
		m,
		b.f * CF(9.75, 6.5, 12) * ANG(0, RAD(90), 0),
		3,
		2.6,
		"Mess hall board",
		TEXT.Menu,
		"Mess",
		Color3.fromRGB(40, 48, 42)
	)
	knockable(b, "WasteBasket", 6.5, 0, 12.5)
	local _, trash = Kit.store("TrashCan", m, b.f * CF(-26, 0, 14))
	if trash then
		search(trash, "Trash can", "Mess", { noise = 8, time = 1.2 })
	end
	coin(b, -9, 0, 1)

	-- Kitchen.
	part(m, V3(3, 3, 2.4), b.f * CF(14, 1.5, -14.6), C.Iron, M.Metal, { Name = "Stove" })
	deco(m, V3(3.4, 1.4, 2), b.f * CF(14, 8.4, -14.8), C.Steel, M.Metal, { Name = "Hood", CastShadow = true })
	part(m, V3(0.8, 6, 0.8), b.f * CF(14, 5.2, -15.2), C.Steel, M.Metal, { Name = "Flue" })
	local counter = part(m, V3(8, 3.2, 2), b.f * CF(21, 1.6, -14.6), C.Trim, M.Wood, { Name = "Counter" })
	search(counter, "Kitchen drawers", "Mess", { sound = "Drawer" })
	knockable(b, "WasteBasket", 17.2, 0, -12)
	part(m, V3(2, 3.2, 3), b.f * CF(26.6, 1.6, -2), C.Steel, M.Metal, { Name = "Sink" })
	local ice = part(m, V3(2.6, 5.5, 2.4), b.f * CF(12, 2.75, 2.4), C.Trim, M.SmoothPlastic, { Name = "Icebox" })
	search(ice, "Icebox", "Mess")
	local pots = Kit.shelves(m, b.f * CF(25, 0, 3.0), 5, 6, 3, C.PlankDark)
	search(pots, "Pot shelf", "Mess", { noise = 10 })

	-- Pantry.
	for i, x in { 14, 20, 26 } do
		local sh = Kit.shelves(m, b.f * CF(x, 0, hd - 1.0), 5, 7, 4, C.PlankDark)
		search(sh, "Pantry shelf", "Mess", { label = if i == 2 then "Pantry shelf (cans)" else "Pantry shelf" })
	end
	for i = 0, 2 do
		local sack = deco(m, V3(1.8, 2, 1.6), b.f * CF(15 + i * 2.2, 1, 9), C.Canvas, M.Fabric, { Name = "Sack" })
		sack.Shape = Enum.PartType.Ball
	end
	table.insert(out.Hides, MapHides.cabinet(m, b.f * CF(11.4, 0, 10) * ANG(0, RAD(-90), 0)))

	-- The dinner bell (loud: Objectives makes it ringable).
	local g = groundRel(b, -24, -hd - 5)
	part(m, V3(0.5, 9, 0.5), b.f * CF(-24, g + 4.3, -hd - 5), C.LogDark, M.Wood, { Name = "BellPost" })
	part(m, V3(2.6, 0.35, 0.35), b.f * CF(-23.1, g + 8.6, -hd - 5), C.LogDark, M.Wood)
	local bell = part(
		m,
		V3(1.4, 1.4, 1.4),
		b.f * CF(-22.2, g + 7.7, -hd - 5) * ANG(0, 0, RAD(90)),
		Color3.fromRGB(150, 120, 60),
		M.Metal,
		{ Name = "DinnerBell" }
	)
	bell.Shape = Enum.PartType.Cylinder
	out.Parts.DinnerBell = bell

	Kit.indoors(out, "Mess", b.f, -hw, -0.5, -hd, hw, H, hd)
	for _, p in { V3(-17, 0, -1), V3(-2, 0, -12), V3(-24, 0, 12), V3(19, 0, -6), V3(19, 0, 10) } do
		node("Mess", b, p.X, p.Y, p.Z)
	end
	respawn(b, -9, 0, -19)
	return b
end

-- The maintenance garage ------------------------------------------------------------------------------
-- Where the camp truck waits behind a tilt-up door (power opens it; two people can heave it; one
-- person can jack it), a fuel pump out front, the yard with the junk and a chained dog.

local function garage()
	local s = CL.Garage
	local b = newB("Garage", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 0.3, "Garage")
	local hw, hd = b.w / 2, b.d / 2
	local H = 14
	local m = b.m
	foundation(b, -hw, -hd - 10, hw, hd, C.Concrete, M.Concrete)
	Kit.slab(m, b.f, -hw, -hd, hw, hd, 0, 0.4, C.Concrete, M.Concrete)
	Kit.slab(m, b.f, -hw, -hd - 10, hw, -hd, 0, 0.4, C.Concrete, M.Concrete)
	walls(b, 0, H, {
		front = { Wn(-15), { c = 0, w = 16, b = 0, t = 10, kind = "arch" }, D(14, "Shop door"), Wn(19) },
		right = { Wn(0) },
		back = { Wn(-10), Wn(10) },
		left = { Wn(0, 4, true) },
	}, { color = C.Tin, material = M.CorrodedMetal })
	Kit.gable(m, b.f, b.w, b.d, H - 0.2, 4, 1.2, C.Rust, M.CorrodedMetal, C.Tin)
	local sign = part(m, V3(12, 1.6, 0.2), b.f * CF(0, 11.6, -hd - 0.5), C.SignGreen, M.Wood)
	paint(sign, "MAINTENANCE", C.SignWhite, Enum.Font.SourceSansBold)

	-- The door, its tracks, the opener button.
	local door = part(
		m,
		V3(16, 10, 0.4),
		b.f * CF(0, 5, -hd),
		Color3.fromRGB(96, 98, 90),
		M.CorrodedMetal,
		{ Name = "GarageDoor" }
	)
	out.Parts.GarageDoor = door
	out.Spots.GarageDoorOpen = b.f * CF(0, 10.4, -hd + 5.4) * ANG(RAD(90), 0, 0)
	for _, x in { -8.3, 8.3 } do
		deco(m, V3(0.3, 0.3, 10.6), b.f * CF(x, 10.6, -hd + 5.3), C.Iron, M.Metal, { Name = "Track" })
	end
	local button = part(
		m,
		V3(0.8, 1.2, 0.4),
		b.f * CF(9.6, 4.5, -hd + 0.6) * ANG(0, math.pi, 0),
		Color3.fromRGB(150, 140, 60),
		M.Metal,
		{ Name = "GarageButton" }
	)
	out.Parts.GarageButton = button
	deco(m, V3(0.2, 8.4, 0.2), b.f * CF(9.6, 9.3, -hd + 0.55), C.Iron, M.Metal, { Name = "Conduit" })
	-- The trolley jack, outside beside the door.
	local jack = part(
		m,
		V3(1.2, 0.7, 2.6),
		b.f * CF(-11, 0.35, -hd - 2.6),
		Color3.fromRGB(150, 40, 34),
		M.Metal,
		{ Name = "Jack" }
	)
	out.Parts.Jack = jack
	Kit.rod(
		m,
		b.f * V3(-11, 0.6, -hd - 3.8),
		b.f * V3(-11, 3.2, -hd - 6.2),
		0.15,
		C.Iron,
		M.Metal,
		{ CanCollide = false, CanQuery = false }
	)
	-- The pump on its island.
	local pg = groundRel(b, 14, -hd - 16)
	part(m, V3(3, 0.6, 7), b.f * CF(14, pg + 0.2, -hd - 16), C.Concrete, M.Concrete, { Name = "Island" })
	local pump = part(
		m,
		V3(1.6, 5, 1.2),
		b.f * CF(14, pg + 3, -hd - 16),
		Color3.fromRGB(150, 60, 44),
		M.Metal,
		{ Name = "Pump" }
	)
	out.Parts.Pump = pump
	local globe = deco(m, V3(1.2, 1.2, 0.6), b.f * CF(14, pg + 6, -hd - 16), C.Paper, M.Glass)
	globe.Shape = Enum.PartType.Ball
	paint(
		part(m, V3(1.2, 0.8, 0.06), pump.CFrame * CF(0, 1, -0.63), C.Paper, M.SmoothPlastic, { CanCollide = false }),
		"GAS",
		C.Red,
		Enum.Font.SourceSansBold
	)
	Kit.rod(
		m,
		pump.CFrame * V3(0.6, 0.5, -0.5),
		b.f * V3(15.2, pg + 0.8, -hd - 18.4),
		0.2,
		C.Char,
		M.SmoothPlastic,
		{ CanCollide = false, CanQuery = false }
	)

	-- The shop.
	Kit.table(m, b.f * CF(14, 0, hd - 2), 10, 3, 3, C.PlankDark)
	local drawers = part(
		m,
		V3(3, 2.4, 2.6),
		b.f * CF(17, 1.2, hd - 2),
		C.PlankDark:Lerp(C.LogDark, 0.3),
		M.Wood,
		{ Name = "Drawers" }
	)
	search(drawers, "Workbench drawers", "Garage", { sound = "Drawer" })
	local tools = part(
		m,
		V3(3, 3.4, 1.8),
		b.f * CF(20.6, 1.7, 4) * ANG(0, RAD(90), 0),
		Color3.fromRGB(140, 36, 30),
		M.Metal,
		{ Name = "Toolbox" }
	)
	search(tools, "Toolbox", "Garage", { noise = 9 })
	local shelf = Kit.shelves(m, b.f * CF(21, 0, -6) * ANG(0, RAD(90), 0), 6, 7, 4, C.PlankDark)
	search(shelf, "Parts shelf", "Garage")
	local locker = part(m, V3(2.4, 6.5, 2), b.f * CF(8, 3.25, hd - 1.4), C.SignGreen, M.Metal, { Name = "Locker" })
	search(locker, "Staff locker", "Garage", { sound = "Locker" })
	table.insert(out.Hides, MapHides.cabinet(m, b.f * CF(-9, 0, hd - 1.3)))
	for _, z in { 11, 8.4 } do
		Kit.store("RustyDrum", m, b.f * CF(-19.5, 0, z))
	end
	for i = 0, 2 do
		local tire = deco(
			m,
			V3(1.1, 3, 3),
			b.f * CF(-19, 0.55 + i * 1.1, -10) * ANG(0, 0, RAD(90)),
			C.Char,
			M.SmoothPlastic,
			{ CastShadow = true }
		)
		tire.Shape = Enum.PartType.Cylinder
	end
	deco(m, V3(5, 0.05, 7), b.f * CF(0, 0.03, 1), C.Char, M.SmoothPlastic, { Transparency = 0.4, Name = "OilStain" })
	beamX(b, -hw + 0.4, hw - 0.4, H - 0.6, 0)
	hangLamp(b, 0, H - 0.95, 0, 28, 1.0, true)
	hangLamp(b, 12, H - 0.95, 0, 22, 0.9)
	out.Spots.TruckSpot = b.f * CF(0, 0, 1)
	coin(b, 15, 0, 9)

	-- The yard (west): junk, a log pile, the dog's stake.
	local yx, yz = -32, 8
	local yg = groundRel(b, yx, yz)
	for i = 0, 2 do
		local log = part(
			m,
			V3(12, 1.6, 1.6),
			b.f
				* CF(
					yx + 2,
					yg + 0.8 + (if i == 2 then 1.3 else 0),
					yz + 6 + (i % 2) * 1.6 - (if i == 2 then 0.8 else 0)
				),
			C.Log,
			M.Wood,
			{ Name = "Log" }
		)
		log.Shape = Enum.PartType.Cylinder
	end
	part(m, V3(6, 2.2, 10), b.f * CF(yx - 4, yg + 2.1, yz - 6), C.Rust, M.CorrodedMetal, { Name = "Trailer" })
	for _, z in { -9, -3 } do
		local wheel = part(m, V3(0.8, 2.2, 2.2), b.f * CF(yx - 7.2, yg + 1.1, yz + z), C.Char, M.SmoothPlastic)
		wheel.Shape = Enum.PartType.Cylinder
	end
	part(m, V3(0.4, 1.2, 0.4), b.f * CF(yx, yg + 0.3, yz), C.Iron, M.Metal, { Name = "Stake" })
	out.Spots.YardDog = b.f * CF(yx, yg, yz)
	Kit.footprint(out, Kit.local2(b.f * V3(yx, 0, yz)), 13)

	Kit.indoors(out, "Garage", b.f, -hw, -0.5, -hd, hw, H, hd)
	for _, p in { V3(-12, 0, -6), V3(12, 0, 4), V3(0, 0, -20), V3(yx + 4, yg, yz - 2) } do
		node("Garage", b, p.X, p.Y, p.Z)
	end
	respawn(b, 8, 0, -19)
	return b
end

-- The boathouse -------------------------------------------------------------------------------------------
-- On piles over the shallows: decks either side of a boat slip, a storage cage at the back, a bay
-- door on the lake side raised by the hand winch out on the apron, and a padlocked land door.

local function boathouse()
	local s = CL.Boathouse
	local b = newB("Boathouse", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 0, "Boathouse", 2.5)
	local hw, hd = b.w / 2, b.d / 2
	local H = 12
	local m = b.m
	local plank = C.Plank:Lerp(C.Soot, 0.2)
	local decks = {
		Kit.slab(m, b.f, -hw, -hd, -6, hd, 0, 0.5, plank, M.WoodPlanks),
		Kit.slab(m, b.f, 6, -hd, hw, hd, 0, 0.5, plank, M.WoodPlanks),
		Kit.slab(m, b.f, -6, 14, 6, hd, 0, 0.5, plank, M.WoodPlanks),
	}
	local outside = {
		Kit.slab(m, b.f, 6, -hd - 6, hw + 4, -hd, 0, 0.5, plank, M.WoodPlanks),
		Kit.slab(m, b.f, hw, -hd - 6, hw + 4, hd + 6, 0, 0.5, plank, M.WoodPlanks),
		Kit.slab(m, b.f, -3, hd, hw + 4, hd + 6, 0, 0.5, plank, M.WoodPlanks),
		Kit.slab(m, b.f, -3, hd + 6, 3, hd + 16, 0, 0.5, plank, M.WoodPlanks),
	}
	for _, d in decks do
		d.Name = "Deck"
	end
	for _, d in outside do
		d.Name = "Dock"
		table.insert(out.Docks, { cf = d.CFrame, size = d.Size })
	end
	for _, x in { -13.5, -6.5, 6.5, 13.5 } do
		for _, z in { -19.5, -6, 7, 19.5 } do
			pile(b, x, z, -22)
		end
	end
	for _, z in { -25.5, -8, 10, 25.5 } do
		pile(b, hw + 3.5, z, -22)
	end
	pile(b, 6.5, -25.5, -22)
	for _, z in { 30, 35.5 } do
		pile(b, -2.5, z, -16)
		pile(b, 2.5, z, -16)
	end
	walls(b, 0, H, {
		front = { { c = 0, w = 12.4, b = 0, t = 9.4, kind = "arch" } },
		right = { Wn(-8), Wn(8) },
		back = { D(0, "Boathouse door", { key = "BoathouseKey", tag = "BoathouseDoor", color = C.Red }), Wn(-10) },
		left = { Wn(-8, 4, true), Wn(8) },
	}, { color = C.Siding })
	roof(b, H - 0.2, 7, 1.2, C.Shingle, true)
	local sign = part(m, V3(10, 1.6, 0.2), b.f * CF(0, 10.7, hd + 0.5) * ANG(0, math.pi, 0), C.SignBrown, M.Wood)
	paint(sign, "BOATHOUSE · STAFF ONLY", C.SignWhite)

	-- The bay door and the winch.
	local bay =
		part(m, V3(12.6, 12.3, 0.4), b.f * CF(0, 3.25, -hd - 0.6), C.PlankDark, M.WoodPlanks, { Name = "BayDoor" })
	out.Parts.BayDoor = bay
	out.Spots.BayDoorOpen = bay.CFrame * CF(0, 9.5, 0)
	part(m, V3(1.6, 1.2, 1.2), b.f * CF(9.5, 0.6, -hd - 3.5), C.Iron, M.Metal, { Name = "WinchBase" })
	local drum = part(
		m,
		V3(1.4, 1, 1),
		b.f * CF(9.5, 1.65, -hd - 3.5) * ANG(0, 0, 0),
		C.Rust,
		M.CorrodedMetal,
		{ Name = "Winch" }
	)
	drum.Shape = Enum.PartType.Cylinder
	out.Parts.Winch = drum
	deco(m, V3(0.2, 0.2, 1.2), b.f * CF(10.3, 1.65, -hd - 4.0), C.Iron, M.Metal, { Name = "Crank" })
	local pulley = deco(m, V3(0.7, 0.7, 0.7), b.f * CF(6.8, 11, -hd - 0.6), C.Iron, M.Metal, { Name = "Pulley" })
	pulley.Shape = Enum.PartType.Ball
	Kit.rod(
		m,
		drum.Position,
		pulley.Position,
		0.1,
		C.Canvas,
		M.Fabric,
		{ CanCollide = false, CanQuery = false, Name = "Rope" }
	)
	wallLamp(m, b.f * CF(-8, 10, -hd - 0.4))

	-- Inside.
	Kit.ladder(m, b.f * CF(-5, -3.4, 2) * ANG(0, RAD(90), 0), 4)
	Kit.ladder(m, b.f * CF(0, -3.4, 13), 4)
	part(
		m,
		V3(5, 7, 0.1),
		b.f * CF(-11.5, 3.5, 10),
		C.Steel,
		M.Metal,
		{ Transparency = 0.5, CastShadow = false, Name = "Cage" }
	)
	part(m, V3(0.3, 7, 0.3), b.f * CF(-9, 3.5, 10), C.Iron, M.Metal)
	Kit.shelves(m, b.f * CF(-10.5, 0, hd - 1.0), 5, 6, 3, C.PlankDark)
	out.Spots.JerryCan = b.f * CF(-10.5, 2.1, hd - 1.1)
	for i = 0, 2 do
		deco(
			m,
			V3(0.4, 1.8, 1.4),
			b.f * CF(-13.4, 6, -2 + i * 2.4),
			Color3.fromRGB(196, 96, 40),
			M.Fabric,
			{ Name = "LifeJacket" }
		)
	end
	deco(
		m,
		V3(12, 1.2, 2),
		b.f * CF(12.55, 7, 0),
		Color3.fromRGB(150, 60, 40),
		M.Wood,
		{ Name = "Canoe", CastShadow = true }
	)
	local tackle = part(m, V3(2, 1, 1.2), b.f * CF(11, 0.5, 12), C.SignGreen, M.Metal, { Name = "TackleBox" })
	search(tackle, "Tackle box", "Boathouse", { noise = 6 })
	local bin = part(m, V3(3, 2.4, 2), b.f * CF(-12, 1.2, -14), C.PlankDark, M.Wood, { Name = "Bin" })
	search(bin, "Life-jacket bin", "Boathouse")
	local shelf = Kit.shelves(m, b.f * CF(10.5, 0, -hd + 1.0) * ANG(0, math.pi, 0), 5, 6, 3, C.PlankDark)
	search(shelf, "Bait shelf", "Boathouse")
	for i = 0, 2 do
		deco(
			m,
			V3(0.3, 7, 0.6),
			b.f * CF(13.3, 3.4, -15 + i * 0.9) * ANG(0, 0, RAD(-6)),
			C.Plank,
			M.Wood,
			{ Name = "Oar" }
		)
	end
	poster(m, b.f * CF(13.6, 5.5, -10) * ANG(0, RAD(90), 0), 1.8, 2.4, "Boat sign-out", TEXT.SignOut, "Boathouse")
	for i = 0, 2 do
		deco(
			m,
			V3(1 + i * 0.3, 0.3, 0.8),
			b.f * CF(10.5 + i * 0.6, 0.15, 16.6 + i * 0.4) * ANG(0, RAD(i * 40), 0),
			C.Paper:Lerp(C.Soot, 0.4),
			M.Fabric,
			{ Name = "Nest" }
		)
	end
	out.Spots.RatNest = b.f * CF(11, 0, 16.5)
	beamX(b, -hw + 0.4, hw - 0.4, H - 0.6, 0)
	hangLamp(b, 0, H - 0.95, 0, 26, 1.0, true)
	out.Spots.BoatSpot = b.f * CF(0, -2.5, -2)

	Kit.indoors(out, "Boathouse", b.f, -hw, -3, -hd, hw, H, hd)
	for _, p in { V3(-10, 0, -10), V3(10, 0, 0), V3(0, 0, 17), V3(16, 0, -10), V3(0, 0, 30) } do
		node("Boathouse", b, p.X, p.Y, p.Z)
	end
	respawn(b, 0, 0, 32, 0)
	coin(b, -12, 0, 4)
	return b
end

-- A sign board hanging under a porch roof's front edge (paint faces out, -Z).
local function porchSign(b: B, text: string, color: Color3, dp: number, y: number, w: number?)
	local p = part(b.m, V3(w or 6, 1.2, 0.2), b.f * CF(0, y, -b.d / 2 - dp + 0.6), color, M.Wood, { Name = "Sign" })
	paint(p, text, C.SignWhite, Enum.Font.Fondamento)
	return p
end

-- A SurfaceGui text band across part of a face.
local function band(p: BasePart, text: string, y0: number, h: number, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 30
	gui.LightInfluence = 1
	gui.MaxDistance = 120
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(0.9, h)
	t.Position = UDim2.fromScale(0.05, y0)
	t.BackgroundTransparency = 1
	t.Text = text
	t.TextScaled = true
	t.Font = Enum.Font.SourceSansBold
	t.TextColor3 = color
	t.Parent = gui
	gui.Parent = p
end

-- The team cabins ---------------------------------------------------------------------------------------

local CHEERS = {
	Red = "RED HAWKS CHEER\nTalons out, heads up high,\nRed Hawks never say goodbye!\n(Kevin owes me a candy bar.)",
	Blue = "BLUE OTTERS CHEER\nSplish splash, make a dash,\nBlue Otters win it in a flash!\n(somebody added: NOT AFTER DARK)",
	Green = "GREEN PINES CHEER\nRoots go deep and needles sharp,\nGreen Pines glowing in the dark!",
	Gold = "GOLD SUNS CHEER\nRise and shine, the day is ours,\nGold Suns burn like a hundred stars!\n\nEli, if you swim out there I'm telling Walt. — T.",
}

local function cabin(def, i: number)
	local team = def.team
	local col: Color3 = if typeof(def.color) == "Color3" then def.color else TEAM_COLORS[team] or C.Green
	local b = newB("Cabin_" .. team, def.pos.X, def.pos.Y, CL.CabinFace, CL.CabinSize.X, CL.CabinSize.Y, 2, "Cabin")
	local hw, hd = b.w / 2, b.d / 2
	local H = 10.5
	local m = b.m
	foundation(b, -hw, -hd, hw, hd, C.PlankDark, M.WoodPlanks)
	floor(b, -hw, -hd, hw, hd)
	walls(b, 0, H, {
		front = { Wn(-7), D(0, (def.name or team) .. " cabin door", { color = col:Lerp(C.LogDark, 0.35) }), Wn(7) },
		right = { Wn(0) },
		back = { Wn(-7), Wn(7) },
		left = { Wn(0, 4, i == 3) },
	}, { color = C.Log, material = M.Wood })
	roof(b, H - 0.2, 5, 1.0, C.ShingleGreen)
	porch(b, -hw, hw, 5, 9.5, 0, 5)
	porchSign(b, def.name or team, col:Lerp(C.LogDark, 0.25), 5, 8.95)
	wallLamp(m, b.f * CF(3.6, 8.2, -hd - 0.4))
	local blanket = col:Lerp(C.Blanket, 0.45)
	local k = 0
	for _, sx in { -1, 1 } do
		for _, z in { -3.6, 3.6 } do
			k += 1
			local cf = b.f * CF(sx * 9, 0, z) * ANG(0, RAD(if sx < 0 then -90 else 90), 0)
			Kit.bunk(m, cf, blanket)
			if k == 1 or k == 4 then
				Kit.hideUnder(m, cf, out, "Under the bunk")
			end
			local fl, lid, open = Kit.footlocker(
				m,
				b.f * CF(sx * 6.4, 0, z) * ANG(0, RAD(if sx < 0 then -90 else 90), 0),
				col:Lerp(C.LogDark, 0.5)
			)
			search(fl, "Footlocker", "Cabin", { lid = lid, lidOpen = open })
		end
	end
	local banner = part(m, V3(3.2, 4.4, 0.12), b.f * CF(0, 5.6, hd - 0.46), col, M.Fabric, {
		Name = "Banner_" .. team,
		CanCollide = false,
	})
	band(banner, def.name or team, 0.04, 0.22, C.SignWhite)
	out.Parts["Banner_" .. team] = banner
	deco(m, V3(3.6, 0.25, 0.25), b.f * CF(0, 7.9, hd - 0.52), C.LogDark, M.Wood, { Name = "BannerRod" })
	note(b, -6.4, 1.75, -3.6, (def.name or team) .. " cheer", CHEERS[team] or "Go team!", "Cabin")
	coin(b, 0, 0, 2)
	Kit.indoors(out, "Cabin_" .. team, b.f, -hw, -0.5, -hd, hw, H + 4, hd)
	node("Cabins", b, 0, 0, 0)
	node("Cabins", b, 0, 0, -hd - 3)
	if i % 2 == 0 then
		respawn(b, 0, 0, -hd - 3)
	end
	return b
end

-- The counselors' cabins ---------------------------------------------------------------------------------

local function counselors(def, i: number)
	local b = newB("Counselors_" .. i, def.pos.X, def.pos.Y, CL.CabinFace, CL.CabinSize.X, CL.CabinSize.Y, 2, "Cabin")
	local hw, hd = b.w / 2, b.d / 2
	local H = 10.5
	local m = b.m
	foundation(b, -hw, -hd, hw, hd, C.PlankDark, M.WoodPlanks)
	floor(b, -hw, -hd, hw, hd)
	walls(b, 0, H, {
		front = { Wn(-7), D(0, "Counselors' cabin door"), Wn(7) },
		right = { Wn(-3) },
		back = { Wn(5) },
		left = { Wn(3, 4, i == 2) },
	}, { color = C.Siding })
	roof(b, H - 0.2, 5, 1.0, C.Shingle)
	porch(b, -6, 6, 4, 9.5, 0, 5)
	porchSign(b, def.name or "COUNSELORS", C.SignBrown, 4, 8.95, 7)
	wallLamp(m, b.f * CF(3.4, 8.2, -hd - 0.4))
	local c1 = b.f * CF(-6.5, 0, 5.8)
	bed(m, c1, Color3.fromRGB(70, 80, 100))
	Kit.hideUnder(m, c1, out, "Under the bed")
	bed(m, b.f * CF(6.5, 0, 5.8) * ANG(0, math.pi, 0), Color3.fromRGB(100, 70, 60))
	local _, drawers = Kit.desk(m, b.f * CF(-8.9, 0, -4.5) * ANG(0, RAD(-90), 0))
	search(drawers, "Counselor's desk", "Cabin", { sound = "Drawer" })
	knockable(b, "WasteBasket", -8.7, 0, -1.4)
	note(
		b,
		-9.2,
		3.02,
		-4,
		if i == 1 then "Diary" else "Diary (water-stained)",
		if i == 1 then TEXT.DiaryA else TEXT.DiaryB,
		"Cabin"
	)
	Kit.hideWardrobe(m, b.f * CF(9.45, 0, -3) * ANG(0, RAD(90), 0), out, "Wardrobe")
	search(dresser(m, b.f * CF(0, 0, hd - 1.3)), "Dresser", "Cabin")
	local _, pack = Kit.store(if i == 1 then "Backpack" else "BackpackB", m, b.f * CF(3, 0, -5))
	if pack then
		search(pack, "Backpack", "Cabin", { noise = 4 })
	end
	Kit.indoors(out, "Counselors_" .. i, b.f, -hw, -0.5, -hd, hw, H + 4, hd)
	node("Cabins", b, 0, 0, 0)
	coin(b, -3, 0, -2)
	return b
end

-- The infirmary -------------------------------------------------------------------------------------------

local function infirmary()
	local s = CL.Infirmary
	local b = newB("Infirmary", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 1.5, "Infirmary")
	local hw, hd = b.w / 2, b.d / 2
	local H = 10.5
	local m = b.m
	foundation(b, -hw, -hd, hw, hd)
	floor(b, -hw, -hd, hw, hd, 0, Color3.fromRGB(150, 146, 132), M.SmoothPlastic)
	walls(b, 0, H, {
		front = { Wn(-11), D(-5, "Infirmary door", { window = true, color = C.Trim }), Wn(10) },
		right = { Wn(0) },
		back = { Wn(-10), Wn(-2), Wn(10, 4, true) },
		left = { Wn(0) },
	}, { color = C.Trim })
	iwall(b, 5, -hd, 5, hd, 0, H, { D(-5, "Nurse's office", { color = C.Trim }) })
	roof(b, H - 0.2, 5, 1.0, C.Shingle)
	porch(b, -10, 0, 4, 9.5, -5, 5)
	porchSign(b, "INFIRMARY", Color3.fromRGB(60, 96, 70), 4, 8.95, 7)
	wallLamp(m, b.f * CF(-1.6, 8.2, -hd - 0.4))
	-- The ward.
	for k, x in { -12.5, -6, 0.5 } do
		local cf = b.f * CF(x, 0, 6.2) * ANG(0, RAD(90), 0)
		bed(m, cf, Color3.fromRGB(170, 168, 160))
		if k ~= 2 then
			Kit.hideUnder(m, cf, out, "Under the cot")
		end
	end
	local aid = part(
		m,
		V3(0.5, 1.2, 1.6),
		b.f * CF(-14.35, 5, -4),
		Color3.fromRGB(196, 190, 176),
		M.Metal,
		{ Name = "FirstAid" }
	)
	search(aid, "First-aid kit", "Infirmary")
	knockable(b, "WasteBasket", -9.2, 0, 2)
	beamX(b, -hw + 0.4, 4.75, H - 0.6, 0)
	hangLamp(b, -5, H - 0.95, 0, 22, 0.9)
	-- The nurse's office.
	local _, drawers = Kit.desk(m, b.f * CF(10, 0, -6))
	search(drawers, "Nurse's desk", "Infirmary", { sound = "Drawer" })
	knockable(b, "WasteBasket", 7.5, 0, -1)
	note(b, 9.4, 3.02, -5.8, "Infirmary log", TEXT.Nurse, "Infirmary")
	local cab = part(m, V3(3.4, 6, 1.4), b.f * CF(10, 3, hd - 1.1), C.Trim, M.Wood, { Name = "MedCabinet" })
	deco(m, V3(3, 5.2, 0.06), b.f * CF(10, 3.1, hd - 1.83), C.Glass, M.Glass, { Transparency = 0.45 })
	band(cab, "MEDICINE · KEEP LOCKED", 0.02, 0.08, C.Red)
	search(cab, "Medicine cabinet", "Infirmary", { tag = "MedCabinet" })
	local sup = Kit.shelves(m, b.f * CF(14, 0, 2) * ANG(0, RAD(90), 0), 4, 6, 3, C.Trim)
	search(sup, "Supply shelf", "Infirmary")
	Kit.indoors(out, "Infirmary", b.f, -hw, -0.5, -hd, hw, H + 4, hd)
	node("Infirmary", b, -6, 0, 0)
	node("Infirmary", b, 10, 0, 2)
	respawn(b, -5, 0, -hd - 2)
	coin(b, -9, 0, 1)
	return b
end

-- The arts & crafts barn ---------------------------------------------------------------------------------

local function barn()
	local s = CL.Barn
	local b = newB("Barn", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 0.4, "Barn")
	local hw, hd = b.w / 2, b.d / 2
	local H, LOFT = 14, 11
	local m = b.m
	foundation(b, -hw, -hd, hw, hd)
	floor(b, -hw, -hd, hw, hd, 0, C.FloorDark)
	walls(b, 0, H, {
		front = { { c = 0, w = 10, b = 0, t = 11, kind = "arch" }, Wn(-12) },
		right = { Wn(-6) },
		back = { Wn(-10), Wn(10) },
		left = { Wn(-6, 4, true) },
	}, { color = C.Red, material = M.WoodPlanks })
	roof(b, H - 0.2, 10, 1.4, C.Shingle, true, C.Red)
	-- The big door, slid open on its track.
	part(
		m,
		V3(10.4, 11, 0.4),
		b.f * CF(10.6, 5.5, -hd - 0.6),
		C.Red:Lerp(C.LogDark, 0.2),
		M.WoodPlanks,
		{ Name = "BarnDoor" }
	)
	deco(m, V3(22, 0.3, 0.3), b.f * CF(5, 11.3, -hd - 0.7), C.Iron, M.Metal, { Name = "Track" })
	local sign = part(m, V3(10, 1.8, 0.2), b.f * CF(0, 12.4, -hd - 0.5), C.SignBrown, M.Wood)
	paint(sign, "ARTS & CRAFTS", C.SunYellow)
	-- The hayloft over the back half.
	Kit.slab(m, b.f, -hw, 2, hw, hd, LOFT, 0.6, C.Floor, M.WoodPlanks)
	for _, x in { -12, 0, 12 } do
		part(m, V3(0.8, LOFT - 0.6, 0.8), b.f * CF(x, (LOFT - 0.6) / 2, 2.4), C.LogDark, M.Wood, { Name = "Post" })
	end
	part(m, V3(30.4, 3, 0.3), b.f * CF(2.8, LOFT + 1.5, 2), C.LogDark, M.Wood, { Name = "Rail" })
	Kit.stairs(m, b.f, V3(-14.9, 0, -12), V3(-14.9, LOFT, 2), 5, C.PlankDark)
	-- The colour-war parade float, its giant sun.
	part(m, V3(7, 0.6, 14), b.f * CF(4, 1.9, -5), C.Plank, M.WoodPlanks, { Name = "Float" })
	for _, x in { 0.4, 7.6 } do
		for _, z in { -10, 0 } do
			local wheel = part(m, V3(0.5, 2, 2), b.f * CF(x, 1, z), C.LogDark, M.Wood, { Name = "Wheel" })
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	sunHead(m, b.f * CF(4, 6, -5), 8, 12)
	for _, x in { 1, 7 } do
		deco(m, V3(0.15, 3, 0.6), b.f * CF(x, 3.7, -11.8), C.SunOrange, M.Fabric, { Name = "Streamer" })
	end
	-- Craft stuff.
	for _, z in { -8, -1 } do
		Kit.table(m, b.f * CF(-6, 0, z), 6, 3, 2.8, C.Plank)
		for j = 0, 2 do
			local jar = deco(
				m,
				V3(0.6, 0.7, 0.7),
				b.f * CF(-7.5 + j * 1.4, 3.15, z) * ANG(0, 0, RAD(90)),
				Color3.fromHSV(j * 0.3, 0.6, 0.7),
				M.SmoothPlastic
			)
			jar.Shape = Enum.PartType.Cylinder
		end
	end
	local cup = Kit.wardrobe(m, b.f * CF(16.7, 0, -8) * ANG(0, RAD(90), 0), C.Green)
	search(cup, "Craft cupboard", "Barn")
	local paints = Kit.shelves(m, b.f * CF(10, 0, hd - 1.0), 5, 6, 3, C.PlankDark)
	search(paints, "Paint shelf", "Barn")
	local bin = part(m, V3(2.4, 1.6, 1.6), b.f * CF(0, 0.8, 10), C.Canvas, M.Fabric, { Name = "LanyardBin" })
	search(bin, "Lanyard bin", "Barn", { noise = 3 })
	local kiln =
		part(m, V3(3, 3, 3), b.f * CF(-6, 1.5, 10) * ANG(0, 0, RAD(90)), C.Concrete, M.Concrete, { Name = "Kiln" })
	kiln.Shape = Enum.PartType.Cylinder
	-- The loft.
	for _, p in { V3(-8, 0, 9), V3(-12, 0, 11.5) } do
		search(crate(m, b.f * CF(p.X, LOFT, p.Z), 3), "Loft crate", "Barn")
	end
	for _, p in { V3(0, 0, 11), V3(3, 0, 12.4), V3(1, 2, 11.6) } do
		part(
			m,
			V3(4, 2, 2.2),
			b.f * CF(p.X, LOFT + 1 + p.Y, p.Z),
			Color3.fromRGB(176, 150, 92),
			M.Grass,
			{ Name = "Hay" }
		)
	end
	Kit.hideWardrobe(m, b.f * CF(7, LOFT, hd - 1.5), out, "Costume closet", C.PlankDark)
	hangLamp(b, 0, LOFT - 0.6, 8, 24, 0.9)
	beamX(b, -hw + 0.4, hw - 0.4, H - 0.6, -6)
	hangLamp(b, 8, H - 0.95, -6, 24, 0.9)
	floorStrip(b, -8, 4, 2, 12, LOFT)
	Kit.indoors(out, "Barn", b.f, -hw, -0.5, -hd, hw, 24, hd)
	for _, p in { V3(0, 0, -8), V3(8, 0, 8), V3(-6, LOFT, 6), V3(10, LOFT, 6) } do
		node("Barn", b, p.X, p.Y, p.Z)
	end
	coin(b, -3, LOFT, 6)
	return b
end

-- Outdoors ----------------------------------------------------------------------------------------------

-- A world CFrame on the ground at local (x, z), front (-Z) toward local (tx, tz).
local function faceCF(x: number, z: number, tx: number, tz: number, lift: number?): CFrame
	local at = Kit.W(x, gy(x, z) + (lift or 0), z)
	local dir = V3(tx - x, 0, tz - z)
	if dir.Magnitude < 0.1 then
		dir = V3(0, 0, -1)
	end
	return CFrame.lookAt(at, at + dir.Unit)
end

local function logBench(parent: Instance, cf: CFrame, len: number)
	local log = part(parent, V3(len, 1.4, 1.4), cf * CF(0, 1.5, 0), C.Log, M.Wood, { Name = "LogBench" })
	log.Shape = Enum.PartType.Cylinder
	for _, x in { -len / 2 + 1, len / 2 - 1 } do
		part(parent, V3(1.1, 1.2, 1.1), cf * CF(x, 0.5, 0), C.LogDark, M.Wood, { Name = "Stump" })
	end
end

local function archery()
	local s = CL.Archery
	local b = newB("Archery", s.pos.X, s.pos.Y, V2(0, -1), s.size.X, s.size.Y, 0, "Camp")
	local m = b.m
	for i = -2, 2 do
		local x = i * 10
		local g = groundRel(b, x, -25)
		for _, sx in { -1, 1 } do
			part(m, V3(0.4, 5.6, 0.4), b.f * CF(x + sx * 1.6, g + 2.5, -24.6), C.LogDark, M.Wood)
		end
		local boss = part(
			m,
			V3(1.2, 4.4, 4.4),
			b.f * CF(x, g + 3.6, -25) * ANG(0, RAD(90), 0),
			Color3.fromRGB(176, 150, 92),
			M.Grass,
			{ Name = "Target" }
		)
		boss.Shape = Enum.PartType.Cylinder
		for k, d in { 3.2, 1.4 } do
			local ring = deco(
				m,
				V3(0.1, d, d),
				b.f * CF(x, g + 3.6, -25.65) * ANG(0, RAD(90), 0),
				if k == 1 then C.Red else C.SunYellow,
				M.SmoothPlastic
			)
			ring.Shape = Enum.PartType.Cylinder
		end
	end
	Kit.bench(m, b.f * CF(0, groundRel(b, 0, 20), 20), 10, C.PlankDark)
	for _, x in { -25, 25 } do
		part(m, V3(0.3, 3, 0.3), b.f * CF(x, groundRel(b, x, 15) + 1.2, 15), C.LogDark, M.Wood, { Name = "Stake" })
	end
	Kit.rod(
		m,
		b.f * V3(-25, groundRel(b, -25, 15) + 2.5, 15),
		b.f * V3(25, groundRel(b, 25, 15) + 2.5, 15),
		0.1,
		C.Canvas,
		M.Fabric,
		{ CanCollide = false, CanQuery = false, Name = "Rope" }
	)
	Kit.sign(m, b.f * CF(18, groundRel(b, 18, 24), 24) * ANG(0, math.pi, 0), "ARCHERY RANGE\nWALK, DON'T RUN", 6, 2.6)
	-- The equipment shed.
	local sb = newB("ArcheryShed", s.pos.X - 30, s.pos.Y + 18, V2(0, -1), 8, 6, 0.4, "Camp")
	foundation(sb, -4, -3, 4, 3)
	floor(sb, -4, -3, 4, 3)
	walls(sb, 0, 8.5, { front = { A(0, 4, 8) }, right = {}, back = {}, left = {} }, { color = C.Siding })
	Kit.slab(sb.m, sb.f, -4.6, -3.6, 4.6, 3.6, 8.85, 0.35, C.Shingle, M.Slate)
	local sh = Kit.shelves(sb.m, sb.f * CF(0, 0, 1.8), 6, 5, 3, C.PlankDark)
	search(sh, "Archery locker", "Camp")
	for _, x in { -2.6, 2.6 } do
		deco(sb.m, V3(0.2, 5, 0.5), sb.f * CF(x, 2.8, 2.4) * ANG(0, 0, RAD(8)), C.Plank, M.Wood, { Name = "Bow" })
	end
	node("Camp", b, 0, groundRel(b, 0, 5), 5)
end

local function chapel()
	local s = CL.Chapel
	local b = newB("Chapel", s.pos.X, s.pos.Y, s.face, s.size.X, s.size.Y, 0, "Chapel")
	local m = b.m
	local SY = 2.5
	local sbottom = b.lo - b.fy - 1.5
	Kit.slab(m, b.f, -10, -23, 10, -13, SY, SY - sbottom, C.PlankDark, M.WoodPlanks)
	steps(b, V3(0, SY, -13), V3(0, 0, -1), 6)
	for _, x in { -9.5, 9.5 } do
		for _, z in { -22.5, -13.5 } do
			part(m, V3(0.8, 10, 0.8), b.f * CF(x, SY + 5, z), C.Log, M.Wood, { Name = "Post" })
		end
	end
	Kit.gable(m, b.f * CF(0, 0, -18), 22, 12, SY + 8.6, 4, 0.8, C.Shingle, M.Slate, C.LogDark)
	part(m, V3(1.2, 12, 1.2), b.f * CF(0, SY + 6, -22.2), C.Log, M.Wood, { Name = "Cross" })
	part(m, V3(7, 1, 1), b.f * CF(0, SY + 9, -22.2), C.Log, M.Wood, { Name = "Cross" })
	local lectern = part(m, V3(2, 3.6, 1.6), b.f * CF(0, SY + 1.8, -16), C.LogDark, M.Wood, { Name = "Lectern" })
	search(lectern, "Lectern", "Chapel")
	note(b, 0.2, SY + 3.62, -16, "Memorial program", TEXT.Program, "Chapel")
	local hymn = part(m, V3(2, 1.4, 1.4), b.f * CF(-7, SY + 0.7, -15), C.PlankDark, M.Wood, { Name = "HymnalBox" })
	search(hymn, "Hymnal box", "Chapel")
	for _, z in { -1, 7, 15 } do
		for _, x in { -14, 0, 14 } do
			logBench(m, b.f * CF(x, groundRel(b, x, z), z), 10)
		end
	end
	-- The fire ring (two folding chairs left out by it).
	local fg = groundRel(b, 0, -8)
	knockable(b, "CampChair", -5.6, groundRel(b, -5.6, -11.6), -11.6, 215)
	knockable(b, "CampChair", 5.8, groundRel(b, 5.8, -4.6), -4.6, 30)
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local st =
			deco(m, V3(1.1, 0.8, 1.1), b.f * CF(math.cos(a) * 2.6, fg + 0.2, -8 + math.sin(a) * 2.6), C.Stone, M.Slate)
		st.Shape = Enum.PartType.Ball
	end
	deco(m, V3(0.1, 4, 4), b.f * CF(0, fg + 0.05, -8) * ANG(0, 0, RAD(90)), C.Char, M.Slate).Shape =
		Enum.PartType.Cylinder
	for k = 0, 1 do
		deco(
			m,
			V3(3, 0.6, 0.6),
			b.f * CF(0, fg + 0.3, -8) * ANG(0, RAD(40 + k * 80), 0),
			C.Char,
			M.Wood,
			{ Name = "Charred" }
		)
	end
	Kit.sign(m, b.f * CF(-24, groundRel(b, -24, 18), 18) * ANG(0, math.pi, 0), "VESPERS POINT", 6, 1.8)
	for _, p in { V3(0, SY, -17), V3(-14, 0, 6), V3(14, 0, 6) } do
		node("Chapel", b, p.X, if p.Y > 0 then p.Y else groundRel(b, p.X, p.Z), p.Z)
	end
end

-- A dock deck segment (world centre, size) with piles under its corners.
local function dockRun(parent: Instance, x: number, z0: number, z1: number, w: number, top: number, seg: number)
	local n = math.max(1, math.floor(math.abs(z1 - z0) / seg + 0.5))
	local len = (z1 - z0) / n
	for i = 0, n - 1 do
		local za = z0 + len * i
		local zb = za + len
		local d = part(
			parent,
			V3(w, 0.5, math.abs(len)),
			CF(Kit.W(x, top - 0.25, (za + zb) / 2)),
			C.Plank:Lerp(C.Soot, 0.15),
			M.WoodPlanks,
			{ Name = "Dock" }
		)
		table.insert(out.Docks, { cf = d.CFrame, size = d.Size })
	end
	for i = 0, n do
		local z = z0 + len * i - math.sign(len) * (if i == n then 0.5 elseif i == 0 then -0.5 else 0)
		for _, sx in { -1, 1 } do
			local p = part(
				parent,
				V3(top - 0.5 + 22, 1, 1),
				CF(Kit.W(x + sx * (w / 2 - 0.4), (top - 0.5 - 22) / 2, z)) * ANG(0, 0, RAD(90)),
				C.LogDark,
				M.Wood,
				{ Name = "Pile" }
			)
			p.Shape = Enum.PartType.Cylinder
		end
	end
	Kit.footprint(out, V2(x, (z0 + z1) / 2), math.abs(z1 - z0) / 2 + 4)
end

local function beach()
	local m = Kit.model("Beach", root)
	-- The counselor's lifeguard chair.
	local f = faceCF(-180, -951, -180, -1000)
	for _, x in { -1.6, 1.6 } do
		for _, z in { -1.4, 1.4 } do
			part(m, V3(0.5, 9.2, 0.5), f * CF(x, 4.4, z), C.Trim, M.Wood)
		end
	end
	part(m, V3(4, 0.4, 3.4), f * CF(0, 9, 0), C.Trim, M.Wood, { Name = "Seat" })
	part(m, V3(4, 3, 0.3), f * CF(0, 10.7, 1.6), C.Trim, M.Wood)
	part(m, V3(4, 0.3, 1), f * CF(0, 6, -1.8), C.Trim, M.Wood)
	for _, y in { 2, 4, 6.5 } do
		part(m, V3(3.2, 0.25, 0.25), f * CF(0, y, 1.4), C.Trim, M.Wood, { Name = "Rung" })
	end
	local plate = part(m, V3(3.6, 1, 0.2), f * CF(0, 8.3, -1.8), C.Red, M.Wood)
	paint(plate, "LIFEGUARD", C.SignWhite, Enum.Font.SourceSansBold)
	deco(m, V3(0.06, 1.4, 0.06), f * CF(1.2, 8.1, -1.7), C.Red, M.Fabric, { Name = "Lanyard" })
	local box =
		part(m, V3(2.4, 1.4, 1.6), f * CF(3.2, 0.5, 0), C.Red:Lerp(C.LogDark, 0.4), M.Wood, { Name = "LifeguardBox" })
	search(box, "Lifeguard box", "Camp")
	Kit.sign(m, f * CF(-5.5, -0.2, -0.5), "SWIM AREA\n3 WHISTLES: EVERYONE OUT", 5.4, 2.6, C.SignWhite, C.Red)
	Kit.footprint(out, V2(-180, -951), 8)
	-- The canoe rack.
	local rf = faceCF(-292, -952, -292, -1000)
	for _, x in { -4.5, 4.5 } do
		for _, z in { -1.4, 1.4 } do
			part(m, V3(0.4, 5.4, 0.4), rf * CF(x, 2.5, z), C.LogDark, M.Wood)
		end
		for _, y in { 2.2, 4.4 } do
			part(m, V3(0.3, 0.3, 3.2), rf * CF(x, y, 0), C.LogDark, M.Wood)
		end
	end
	for k, y in { 2.85, 5.05 } do
		deco(
			m,
			V3(13, 1, 2),
			rf * CF(0, y, 0),
			if k == 1 then Color3.fromRGB(46, 76, 120) else Color3.fromRGB(150, 60, 40),
			M.Wood,
			{ Name = "Canoe", CastShadow = true }
		)
	end
	Kit.footprint(out, V2(-292, -952), 9)
	for i, p in { V3(-272, -949, 10), V3(-255, -946, -8), V3(-30, -949, 5) } do
		local cf = Kit.CF(p.X, gy(p.X, p.Y), p.Y, p.Z)
		Kit.hideCanoe(m, cf, out, if i == 2 then Color3.fromRGB(46, 76, 120) else nil)
		Kit.footprint(out, V2(p.X, p.Y), 8)
	end
	-- The swim dock, the raft and the buoy lines.
	local sd = CL.SwimDock
	dockRun(m, sd.a.X, sd.a.Y + 5, sd.b.Y, 6, 2.5, 11)
	local raft = Kit.model("Raft", m)
	local rx, rz = sd.raft.X, sd.raft.Y
	local deck = part(raft, V3(10, 0.5, 10), CF(Kit.W(rx, 1.4, rz)), C.Plank, M.WoodPlanks, { Name = "Dock" })
	table.insert(out.Docks, { cf = deck.CFrame, size = deck.Size })
	for _, dx in { -2.5, 2.5 } do
		for _, dz in { -3.4, 3.4 } do
			local barrel = part(
				raft,
				V3(4.4, 2.4, 2.4),
				CF(Kit.W(rx + dx, 0.0, rz + dz)),
				C.Rust,
				M.CorrodedMetal,
				{ Name = "Float" }
			)
			barrel.Shape = Enum.PartType.Cylinder
		end
	end
	Kit.ladder(raft, CF(Kit.W(rx, -2.4, rz + 5.6)), 4)
	for _, x in { -246, -194 } do
		for i = 0, 3 do
			local buoy = deco(
				m,
				V3(1.2, 1.2, 1.2),
				CF(Kit.W(x, 0.25, -968 - i * 20)),
				if i % 2 == 0 then C.Red else C.SignWhite,
				M.SmoothPlastic,
				{ Name = "Buoy" }
			)
			buoy.Shape = Enum.PartType.Ball
		end
	end
	-- The main dock.
	local md = CL.MainDock
	dockRun(m, md.a.X, md.a.Y, md.b.Y, 8, 2.5, 10)
	for _, dz in { 2, 6 } do
		for _, sx in { -1, 1 } do
			local bol = part(
				m,
				V3(1.2, 0.8, 0.8),
				CF(Kit.W(md.b.X + sx * 3.4, 2.5 + 0.6, md.b.Y + dz)) * ANG(0, 0, RAD(90)),
				C.Iron,
				M.Metal,
				{ Name = "Bollard" }
			)
			bol.Shape = Enum.PartType.Cylinder
		end
	end
	Kit.ladder(m, CF(Kit.W(md.b.X + 2, -2.4, md.b.Y - 1.1)), 4)
	part(m, V3(0.4, 8, 0.4), CF(Kit.W(md.b.X - 3.4, 6.5, md.b.Y + 1)), C.LogDark, M.Wood, { Name = "LampPost" })
	part(m, V3(0.25, 0.25, 1.6), CF(Kit.W(md.b.X - 3.4, 10.3, md.b.Y + 1.7)), C.Iron, M.Metal)
	Kit.lamp(m, CF(Kit.W(md.b.X - 3.4, 9.9, md.b.Y + 2.3)), C.Bulb, 20, 0.9, { powered = true }, out)
	Kit.sign(m, faceCF(md.a.X + 6, md.a.Y + 2, md.a.X + 6, md.a.Y + 40), "NO DIVING · NO SWIMMING AFTER DARK", 6, 1.8)
end

local function latrines()
	for _, p in CL.Latrines do
		local base = faceCF(p.X, p.Y, -150, -620)
		local right = base.RightVector
		for _, s in { -1, 1 } do
			local at = base.Position + right * s * 2.8
			local g = gy(at.X - O.X, at.Z - O.Z)
			local floorCF = CFrame.lookAt(V3(at.X, O.Y + g, at.Z), V3(at.X, O.Y + g, at.Z) + base.LookVector)
			table.insert(out.Hides, MapHides.outhouse(root, floorCF))
		end
		Kit.footprint(out, p, 8)
	end
end

local function memorial()
	local c = L.Island.c
	local at = Kit.W(c.X, gy(c.X, c.Y), c.Y)
	local f = CFrame.lookAt(at, at + V3(0, 0, 1))
	local m = Kit.model("Memorial", root)
	part(m, V3(4, 0.8, 2.4), f * CF(0, 0.1, 0), C.StoneDark, M.Slate, { Name = "Base" })
	part(m, V3(3, 4.2, 1.2), f * CF(0, 2.5, 0.3), C.Stone, M.Granite, { Name = "Stone" })
	local plaque =
		part(m, V3(2.4, 1.6, 0.1), f * CF(0, 2.8, -0.35), Color3.fromRGB(120, 100, 60), M.Metal, { CanCollide = false })
	paint(plaque, "ELI HARTLEY\n1957 – 1968\nALWAYS A SUNDOWN CAMPER", C.Paper, Enum.Font.Fondamento)
	for i = -1, 1 do
		local fl = deco(
			m,
			V3(0.5, 0.5, 0.5),
			f * CF(i * 0.6, 0.65, -0.9),
			Color3.fromHSV(0.08 + i * 0.05, 0.6, 0.85),
			M.Fabric,
			{ Name = "Flower" }
		)
		fl.Shape = Enum.PartType.Ball
	end
	deco(m, V3(0.6, 1, 0.6), f * CF(1.6, 1, -0.6), C.Iron, M.Metal, { Name = "Lantern" })
	local box = part(m, V3(1.6, 1, 1.2), f * CF(-2.6, 0.4, -0.4), C.PlankDark, M.Wood, { Name = "MemorialBox" })
	search(box, "Memorial box", "Island", { tag = "Memorial" })
	Kit.footprint(out, c, 8)
end

local function horns()
	for _, p in CL.PA do
		local g = gy(p.X, p.Y)
		local m = Kit.model("PAHorn", root)
		part(m, V3(0.6, 18, 0.6), CF(Kit.W(p.X, g + 8, p.Y)), C.LogDark, M.Wood, { Name = "Pole" })
		local dir = V3(-150 - p.X, 0, -620 - p.Y)
		dir = if dir.Magnitude > 1 then dir.Unit else V3(0, 0, -1)
		local at = Kit.W(p.X, g + 15.6, p.Y) + dir * 1.2
		local horn = part(m, V3(1.2, 1.2, 2), CFrame.lookAt(at, at + dir), C.Steel, M.Metal, { Name = "Horn" })
		local flare = deco(
			m,
			V3(0.3, 2.2, 2.2),
			horn.CFrame * CF(0, 0, -1.1) * ANG(0, RAD(90), 0),
			C.Steel,
			M.Metal,
			{ Name = "Flare" }
		)
		flare.Shape = Enum.PartType.Cylinder
		deco(
			m,
			V3(0.9, 1.2, 0.5),
			CF(Kit.W(p.X, g + 5, p.Y)) * CF(0, 0, -0.5),
			C.Iron,
			M.Metal,
			{ Name = "JunctionBox" }
		)
		CollectionService:AddTag(horn, "N4Horn")
		table.insert(out.Horns, horn)
		Kit.footprint(out, p, 3)
	end
end

local LAMP_POSTS = { V2(-250, -620), V2(-60, -560), V2(40, -460), V2(190, -404), V2(-190, -860), V2(-450, -470) }

local function lamps()
	for _, p in LAMP_POSTS do
		local g = gy(p.X, p.Y)
		local m = Kit.model("LampPost", root)
		part(m, V3(0.45, 9.6, 0.45), CF(Kit.W(p.X, g + 4.3, p.Y)), C.Iron, M.Metal, { Name = "Post" })
		part(m, V3(1.8, 0.25, 0.25), CF(Kit.W(p.X + 0.8, g + 9, p.Y)), C.Iron, M.Metal)
		deco(m, V3(0.08, 0.6, 0.08), CF(Kit.W(p.X + 1.5, g + 8.6, p.Y)), C.Iron, M.Metal)
		Kit.lamp(m, CF(Kit.W(p.X + 1.5, g + 8.1, p.Y)), C.Bulb, 26, 1.0, { powered = true }, out)
		Kit.footprint(out, p, 3)
	end
end

local function lots()
	-- The parade ground: a flagpole, a frayed flag, two benches.
	local pc = CL.Parade.pos
	local m = Kit.model("Parade", root)
	local g = gy(pc.X, pc.Y)
	local pole = part(
		m,
		V3(30, 0.6, 0.6),
		CF(Kit.W(pc.X, g + 14.5, pc.Y)) * ANG(0, 0, RAD(90)),
		C.Chrome,
		M.Metal,
		{ Name = "Flagpole" }
	)
	pole.Shape = Enum.PartType.Cylinder
	part(m, V3(2.4, 0.6, 2.4), CF(Kit.W(pc.X, g + 0.1, pc.Y)), C.Concrete, M.Concrete)
	deco(
		m,
		V3(5, 3, 0.08),
		CF(Kit.W(pc.X + 2.8, g + 27, pc.Y)) * ANG(0, 0, RAD(-6)),
		C.SunYellow:Lerp(C.Soot, 0.4),
		M.Fabric,
		{ Name = "Flag" }
	)
	for _, dx in { -22, 22 } do
		Kit.bench(m, faceCF(pc.X + dx, pc.Y + 18, pc.X + dx, pc.Y), 8, C.PlankDark)
	end
	Kit.footprint(out, pc, 32)
	-- The back lot: an old staff car, a sign.
	local bl = CL.BackLot.pos
	local lm = Kit.model("BackLot", root)
	local carCF = faceCF(bl.X - 18, bl.Y - 12, bl.X - 18, bl.Y - 40)
	local _, carMain = Kit.store("OldCar", lm, carCF)
	carMain = carMain or part(lm, V3(5.4, 4, 14), carCF * CF(0, 2, 0), C.Rust, M.CorrodedMetal, { Name = "OldCar" })
	search(carMain, "Glovebox", "Camp", { noise = 6 })
	Kit.sign(lm, faceCF(bl.X + 26, bl.Y + 18, bl.X + 26, bl.Y - 10), "STAFF PARKING", 5, 1.6, C.SignGreen)
	Kit.footprint(out, bl, 38)
	-- The east lot: the old camp bus, tyres flat.
	local el = CL.EastLot.pos
	local bm = Kit.model("CampBus", root)
	local bf = faceCF(el.X, el.Y, el.X + 40, el.Y)
	local yellow = C.SunYellow:Lerp(C.Rust, 0.35)
	local bus = part(bm, V3(8, 6.6, 28), bf * CF(0, 4.6, 0), yellow, M.Metal, { Name = "Bus" })
	deco(bm, V3(8.08, 2, 22), bf * CF(0, 5.8, 2), C.Glass, M.Glass, { Name = "Windows" })
	part(bm, V3(7.2, 3, 4), bf * CF(0, 2.8, -15.8), yellow, M.Metal, { Name = "Hood" })
	for _, sx in { -1, 1 } do
		for _, z in { -10, 9 } do
			local wheel =
				part(bm, V3(1, 3.2, 3.2), bf * CF(sx * 3.7, 1.4, z), C.Char, M.SmoothPlastic, { Name = "Wheel" })
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	local plate = part(bm, V3(0.1, 1.2, 14), bf * CF(4.05, 3.6, 2), yellow, M.Metal, { CanCollide = false })
	paint(plate, "CAMP SUNDOWN", C.Char, Enum.Font.SourceSansBold, Enum.NormalId.Right)
	search(bus, "Bus seats", "Camp", { label = "Bus seats" })
	Kit.footprint(out, el, 26)
end

-- The ranger station across the lake: where the boat comes in.
local function ranger()
	local s = CL.RangerStation
	local b = newB("Ranger", s.pos.X, s.pos.Y, s.face, 20, 16, 1.5, "Ranger")
	local hw, hd = b.w / 2, b.d / 2
	local H = 10
	local m = b.m
	foundation(b, -hw, -hd, hw, hd)
	floor(b, -hw, -hd, hw, hd)
	walls(b, 0, H, {
		front = { Wn(-6), D(0, "Ranger station door", { window = true, color = C.SignGreen }), Wn(6) },
		right = { Wn(0) },
		back = { Wn(0) },
		left = { Wn(0) },
	}, { color = C.Log, material = M.Wood })
	roof(b, H - 0.2, 5, 1.0, C.ShingleGreen)
	porch(b, -hw, hw, 5, 9, 0, 6)
	porchSign(b, "RANGER STATION 7", C.SignGreen, 5, 8.45, 7)
	deco(m, V3(0.5, 0.7, 0.5), b.f * CF(-3.6, 7.6, -hd - 0.65), C.Iron, M.Metal)
	Kit.lamp(m, b.f * CF(-3.6, 7.15, -hd - 0.95), C.Flame, 26, 1.2, { flicker = 0.25 })
	Kit.table(m, b.f * CF(-6, 0, 6.2), 6, 2.4, 2.8, C.PlankDark)
	local radio = part(
		m,
		V3(2.4, 1.6, 1.4),
		b.f * CF(-6.5, 3.6, 6.4),
		Color3.fromRGB(56, 70, 56),
		M.Metal,
		{ Name = "RangerRadio" }
	)
	out.Parts.RangerRadio = radio
	deco(m, V3(0.5, 0.5, 0.1), radio.CFrame * CF(0.5, 0.2, -0.72), C.Chrome, M.Metal)
	Kit.lamp(m, b.f * CF(-4, 3.2, 6.4), C.Flame, 16, 0.8, { flicker = 0.2 })
	note(b, -4.6, 2.82, 5.8, "Ranger's log", TEXT.Ranger, "Ranger")
	local cf = b.f * CF(6.4, 0, 5.8) * ANG(0, math.pi, 0)
	bed(m, cf, C.SignGreen)
	Kit.hideUnder(m, cf, out, "Under the bunk")
	local stove = part(m, V3(3, 2, 2), b.f * CF(7, 1.5, -5) * ANG(0, 0, RAD(90)), C.Iron, M.Metal, { Name = "Stove" })
	stove.Shape = Enum.PartType.Cylinder
	part(m, V3(0.6, 9, 0.6), b.f * CF(7, 7.5, -5), C.Iron, M.Metal, { Name = "Flue" })
	local locker = part(
		m,
		V3(2.4, 6.5, 2),
		b.f * CF(-8.4, 3.25, -5) * ANG(0, RAD(-90), 0),
		C.SignGreen,
		M.Metal,
		{ Name = "Locker" }
	)
	search(locker, "Ranger locker", "Ranger", { sound = "Locker" })
	local _, drawers = Kit.desk(m, b.f * CF(1.5, 0, -6) * ANG(0, math.pi, 0))
	search(drawers, "Ranger desk", "Ranger", { sound = "Drawer" })
	search(crate(m, b.f * CF(-1.5, 0, 6.2), 2.6), "Supply crate", "Ranger")
	local map = part(m, V3(4, 3, 0.06), b.f * CF(2, 6, hd - 0.43), C.Paper, M.SmoothPlastic, { CanCollide = false })
	paint(map, "LAKE SUNDOWN\n(camp marked: CLOSED)", C.SignGreen, Enum.Font.SourceSans)
	-- The dock.
	local rd = CL.RangerDock
	dockRun(m, rd.a.X, rd.a.Y, rd.b.Y, 6, 2.5, 10.5)
	out.Spots.RangerDock = Kit.CF(rd.b.X, 2.5, rd.b.Y + (if rd.b.Y > rd.a.Y then -2 else 2))
	out.Spots.RangerEscape = b.f * CF(0, 0, -hd - 2.5)
	-- (Across the lake, outside the camp's hiding places: the station's own door is the cover.)
	table.insert(
		out.Paths,
		{ points = { V2(rd.a.X, rd.a.Y - 1), V2(s.pos.X, s.pos.Y + hd + 6) }, half = 3, cover = false }
	)
	Kit.indoors(out, "Ranger", b.f, -hw, -0.5, -hd, hw, H + 4, hd)
	node("Ranger", b, 0, 0, 0)
	node("Ranger", b, 0, 0, -hd - 3)
end

-- Footpaths, and the monster's outdoor patrol points along them.
local PATHS = {
	{ V2(-755, -585), V2(-690, -540), V2(-600, -470), V2(-520, -425), V2(-504, -414) },
	{ V2(-504, -414), V2(-440, -470), V2(-360, -540), V2(-290, -576), V2(-262, -576) },
	{ V2(-262, -576), V2(-255, -610), V2(-250, -640) },
	{ V2(-225, -650), V2(-140, -610), V2(-60, -560), V2(-29, -542) },
	{ V2(-29, -542), V2(10, -500), V2(60, -420), V2(80, -404), V2(290, -404) },
	{ V2(110, -404), V2(110, -477) },
	{ V2(260, -404), V2(260, -477) },
	{ V2(-10, -545), V2(80, -600), V2(175, -666) },
	{ V2(195, -655), V2(260, -630), V2(310, -615) },
	{ V2(175, -666), V2(220, -760), V2(270, -860), V2(280, -878) },
	{ V2(-250, -685), V2(-200, -800), V2(-160, -900), V2(-150, -945) },
	{ V2(-150, -945), V2(-125, -946), V2(-110, -948) },
	{ V2(-150, -945), V2(-80, -950), V2(-40, -955) },
	{ V2(-275, -670), V2(-400, -700), V2(-500, -725), V2(-540, -730) },
	{ V2(-540, -752), V2(-600, -760), V2(-700, -768), V2(-860, -772) },
	{ V2(290, -404), V2(355, -440) },
	{ V2(-200, -948), V2(-220, -956) },
}

local function paths()
	for _, pts in PATHS do
		table.insert(out.Paths, { points = pts, half = 3 })
		local carry = 0
		for i = 1, #pts - 1 do
			local a, e = pts[i], pts[i + 1]
			local len = (e - a).Magnitude
			local t = carry
			while t < len do
				local p = a + (e - a).Unit * t
				Kit.node(out, "Camp", Kit.ground(p.X, p.Y))
				t += 150
			end
			carry = t - len
		end
		local last = pts[#pts]
		Kit.node(out, "Camp", Kit.ground(last.X, last.Y))
	end
	for _, p in { CL.Parade.pos, CL.BackLot.pos, CL.EastLot.pos, V2(-180, -960), V2(-40, -1045), V2(280, -900) } do
		Kit.node(out, "Camp", Kit.ground(p.X, p.Y) + (if p.Y < -1040 then V3(0, 0.5, 0) else Vector3.zero))
	end
end

-- Hiding places out of doors ------------------------------------------------------------------------------
-- (Map/Hides) Thickets, hollow logs, lean-tos and hollow trees beside the footpaths, so that wherever you
-- are on one there's somewhere to get into within about HIDE_REACH studs; dumpsters round the back of the
-- mess hall, the lodge and the garage. They keep off the paths, the buildings' plots, the doors, the roads
-- and the water, and each registers a footprint so World plants no tree on it. Runs after paths().

local HIDE_REACH = 48
local CAMP_KINDS = { "thicket", "leanTo", "hollowLog", "thicket", "treeHollow", "leanTo", "hollowLog", "thicket" }

-- Behind these (local back-wall z: centre z + depth / 2, fronts face -Z), facing away from the wall.
local DUMPSTERS = {
	{ at = CL.Mess, xs = { -14, 12, -2, 20, -22 } },
	{ at = CL.Lodge, xs = { 18, -18, 4, 26, -28 } },
	{ at = CL.Garage, xs = { -10, 10, 0, 16 } },
}

local function isIndoors(p: Vector3): boolean
	for _, box in out.Indoors or {} do
		local mn, mx = box.min, box.max
		if p.X >= mn.X and p.X <= mx.X and p.Z >= mn.Z and p.Z <= mx.Z and p.Y >= mn.Y - 2 and p.Y <= mx.Y then
			return true
		end
	end
	return false
end

local function outdoorHides()
	local World = require(script.Parent.World)
	local folder = Kit.folder("OutdoorHides", root)
	local area = L.CampArea
	local loose = false -- (the dumpsters stand inside their building's plot)

	local have: { Vector3 } = {}
	local before = 0
	for _, h in out.Hides do
		if not isIndoors(h.Inside.Position) then
			table.insert(have, h.Inside.Position)
			before += 1
		end
	end
	local keep = {}
	local function keepAt(p: any, r: number)
		if typeof(p) == "CFrame" or (typeof(p) == "Instance" and p:IsA("BasePart")) then
			p = p.Position
		end
		if typeof(p) == "Vector3" then
			table.insert(keep, { p = p, r = r })
		end
	end
	for _, cf in out.Respawns or {} do
		keepAt(cf, 6)
	end
	for _, cf in out.Spots or {} do
		keepAt(cf, 5)
	end
	for _, p in out.Coins or {} do
		keepAt(p, 2)
	end
	for _, c in out.Containers or {} do
		keepAt(c.part, 3)
	end
	for _, n in out.Notes or {} do
		keepAt(n.part, 3)
	end
	for _, d in out.Doors or {} do
		keepAt(d.hinge, 7)
	end
	local lines = {}
	for _, path in out.Paths do
		if path.cover == false then
			continue
		end
		local pts = {}
		for _, q in path.points do
			table.insert(pts, Kit.W(q.X, 0, q.Y))
		end
		table.insert(lines, { points = pts, half = path.half or 3, tag = "camp path" })
	end

	local placer = MapHides.placer({
		parent = folder,
		ground = function(x: number, z: number): number?
			return Kit.ground(x - O.X, z - O.Z).Y
		end,
		allowed = function(p: Vector3, r: number): boolean
			local lx, lz = p.X - O.X, p.Z - O.Z
			if lx < area[1] + 6 + r or lx > area[3] - 6 - r or lz < area[2] + 6 + r or lz > area[4] - 6 - r then
				return false
			end
			local kind, h = World.waterAt(lx, lz)
			if kind or h < L.Ground - 0.6 or Kit.ground(lx, lz, true).Y > Kit.ground(lx, lz).Y + 0.3 then
				return false
			end
			if World.roadNearest(lx, lz) < 6 + r then
				return false
			end
			if not loose then
				local q = V2(lx, lz)
				for _, f in out.Footprints do
					if (f.c - q).Magnitude < f.r + r * 0.5 then
						return false
					end
				end
			end
			return true
		end,
		paths = lines,
		scan = { root },
		keep = keep,
		have = have,
		gap = 24,
		onPlaced = function(spot, floorCF: CFrame, kind: string)
			local f = MapHides.FOOT[kind]
			table.insert(out.Hides, spot)
			Kit.footprint(out, Kit.local2(floorCF.Position), math.max(f.w, f.d) / 2 + 3)
		end,
	})

	-- The dumpsters first (they count toward the paths' cover).
	local missed = {}
	loose = true
	for _, dd in DUMPSTERS do
		local s = dd.at
		local back = s.pos.Y + s.size.Y / 2
		local done = false
		for _, dz in { 4.6, 6, 8 } do
			for _, x in dd.xs do
				if placer.try("dumpster", Kit.W(s.pos.X + x, 0, back + dz), V3(0, 0, 1)) then
					done = true
					break
				end
			end
			if done then
				break
			end
		end
		if not done then
			table.insert(missed, string.format("dumpster behind (%d, %d)", s.pos.X, s.pos.Y))
		end
	end
	loose = false

	-- Somewhere to lock yourself in (Map/Hides lockables: a creature that saw you go in tries the
	-- door for a while, then gives up; the teacher drags you out of one he watched you enter).
	-- Porta-potties at the lots, the parade ground, the range and the beach; tool sheds by the
	-- garage, the barn and the range.
	local LOCKABLE = {
		{ kind = "portaPotty", at = CL.EastLot },
		{ kind = "portaPotty", at = CL.EastLot },
		{ kind = "portaPotty", at = CL.BackLot },
		{ kind = "portaPotty", at = CL.Parade },
		{ kind = "portaPotty", at = CL.Archery },
		{ kind = "portaPotty", at = { pos = V2(-200, -925), size = V2(30, 20) } }, -- the beach, by the swim dock
		{ kind = "shed", at = CL.Garage },
		{ kind = "shed", at = CL.Barn },
		{ kind = "shed", at = CL.Archery },
	}
	local lockables = { portaPotty = 0, shed = 0 }
	for _, want in LOCKABLE do
		local s = want.at
		if s and s.pos then
			local half = if s.size then math.max(s.size.X, s.size.Y) / 2 else 10
			local centre = Kit.W(s.pos.X, 0, s.pos.Y)
			local spot, why = placer.near({ want.kind }, centre, half + 4, half + 24, centre)
			if spot then
				lockables[want.kind] += 1
			else
				table.insert(missed, string.format("%s by (%d, %d): %s", want.kind, s.pos.X, s.pos.Y, tostring(why)))
			end
		end
	end
	print(
		string.format("[Night4] camp lockable hides: %d porta-potties, %d sheds", lockables.portaPotty, lockables.shed)
	)

	local range = CL.Archery and CL.Archery.pos
	placer.cover(lines, HIDE_REACH, function(n: number, at: Vector3): { string }
		if range and (Kit.local2(at) - range).Magnitude < 110 then
			return { "deerBlind", "thicket", "hollowLog" }
		end
		local k = #CAMP_KINDS
		return { CAMP_KINDS[(n - 1) % k + 1], CAMP_KINDS[n % k + 1], "thicket" }
	end)
	local worst, at, over, samples = placer.worst(lines, HIDE_REACH)
	for _, why in placer.skipped do
		table.insert(missed, why)
	end
	print(
		string.format(
			"[Night4] camp: %d hiding places out of doors (%d new); farthest a footpath gets from one: %.0f studs%s (%d of %d points past %d)",
			before + #placer.spots,
			#placer.spots,
			worst,
			if at then string.format(" at (%d, %d)", at.X - O.X, at.Z - O.Z) else "",
			over,
			samples,
			HIDE_REACH
		)
	)
	if #missed > 0 then
		print("[Night4] camp hides skipped: " .. table.concat(missed, "; "))
	end
end

-- Public ------------------------------------------------------------------------------------------------

function Camp.build(r: Instance, o)
	root = Kit.folder("Camp", r)
	out = o
	out.Paths = out.Paths or {}
	out.Rooms = out.Rooms or {}
	out.Respawns = out.Respawns or {}
	out.Horns = out.Horns or {}
	rng = Random.new(1968)
	lodge()
	director()
	mess()
	garage()
	boathouse()
	for i, def in CL.Cabins do
		cabin(def, i)
	end
	for i, def in CL.Counselors do
		counselors(def, i)
	end
	infirmary()
	barn()
	archery()
	chapel()
	beach()
	latrines()
	memorial()
	horns()
	lamps()
	lots()
	ranger()
	paths()
	local ok, err = pcall(outdoorHides)
	if not ok then
		warn("[Night4] camp outdoor hides failed: " .. tostring(err))
	end
end

return Camp
