-- ModuleScript → Server.Nights.Career.Neighborhood.BankLooks
-- What the bank's compound is fitted with (Neighborhood/BankCompound, 2026-12-18; the owner:
-- "the bank should have some kind of wall perimater around it, like a larger land it's covering
-- with the concrete floor and then wall surrounding or something cool", and of the new
-- buildings "some nice assets for them that aren't just simple shapes"): the perimeter wall
-- panel by panel, its piers, the sliding gate's leaves and the barrier, the yard's drains and
-- paint, the floodlights, and indoors the security room's screens, lockers and key cabinet and
-- the hall's cash machines. Each a fine build from parts, as Neighborhood/OutLooks': one Model
-- a piece (attr PropLook = "build", nothing invisible in it, no tag), `cf` where it stands, its
-- front -Z. The wall itself is plain blocks no thicker than 1.6, a panel at a time: a blast
-- takes a panel to pieces and a car cuts its own gap out of one (Career/Demolish).
-- Nothing here is lettered, and no part is named for a plant Demolish skips.

local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local BankLooks = {}

local M = Parts.M
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod = T.solid, T.trim, T.rod
local deco = Parts.deco

local SMOOTH = M.SmoothPlastic
BankLooks.STONE = Color3.fromRGB(176, 172, 162) -- the wall's concrete
BankLooks.PALE = Color3.fromRGB(206, 200, 186) -- its piers and coping
BankLooks.BASE = Color3.fromRGB(128, 126, 120) -- its base course
local STONE, PALE, BASE = BankLooks.STONE, BankLooks.PALE, BankLooks.BASE
local IRON = Color3.fromRGB(44, 46, 50)
local STEEL = Color3.fromRGB(150, 154, 158)
local GALV = Color3.fromRGB(168, 172, 176)
local DARK_STEEL = Color3.fromRGB(72, 76, 82)
local INK = Color3.fromRGB(30, 32, 36)
local YELLOW = Color3.fromRGB(226, 186, 52)
local RED = Color3.fromRGB(176, 44, 38)
local WHITE = Color3.fromRGB(236, 236, 232)
local AMBER = Color3.fromRGB(255, 178, 60)
local GLOW = Color3.fromRGB(255, 240, 214)
local SCREEN = Color3.fromRGB(70, 96, 120)

local function piece(name: string, parent: Instance): Model
	local m = Parts.model(name, parent)
	m:SetAttribute("PropLook", "build")
	return m
end

-- A round bar from `a` to `b` (world points): a detail.
local function link(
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
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), cf, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end
BankLooks.link = link

-- A spear point on a picket: a small block stood on its corner. `cf` its middle.
local function spike(m: Instance, cf: CFrame, s: number, color: Color3)
	deco(m, Vector3.new(s, s, s * 0.6), cf * CFrame.Angles(0, 0, math.rad(45)), color, M.Metal, { Name = "Spike" })
end

-- The perimeter wall ------------------------------------------------------------------------------------

BankLooks.WALL_H = 8.5 -- the coping's top

-- One panel of the wall, `len` long, between two piers: `cf` the ground under its middle, X
-- along it, -Z the street's side. A base course, the panel with a sunk field on each face, a
-- string course and the coping (three plain blocks one on another, each thin enough for
-- Career/Demolish to shatter or a car to cut), and on the coping a steel railing of spear-headed
-- pickets between two rails, its own Model.
function BankLooks.wallPanel(parent: Instance, cf: CFrame, len: number)
	solid(parent, cf, 0, 0.3, 0, len, 1.8, 1.6, BASE, M.Concrete, "WallBase")
	solid(parent, cf, 0, 4.6, 0, len, 6.8, 1.2, STONE, M.Concrete, "WallPanel")
	solid(parent, cf, 0, 8.25, 0, len, 0.5, 1.6, PALE, M.Concrete, "WallCoping")
	for _, s in { -1, 1 } do
		trim(parent, cf, 0, 4.5, s * 0.61, len - 2.4, 4.8, 0.06, dark(STONE, 0.08), M.Concrete, "WallField")
		trim(parent, cf, 0, 1.32, s * 0.72, len, 0.24, 0.2, dark(BASE, 0.12), M.Concrete, "BaseWeathering")
		trim(parent, cf, 0, 7.72, s * 0.66, len, 0.26, 0.12, PALE, M.Concrete, "StringCourse")
	end
	local m = piece("WallRailing", parent)
	local half = len / 2 - 0.2
	m.PrimaryPart = solid(m, cf, 0, 10.2, 0, half * 2, 0.16, 0.16, IRON, M.Metal, "TopRail")
	solid(m, cf, 0, 8.86, 0, half * 2, 0.14, 0.14, IRON, M.Metal, "LowRail")
	for _, s in { -1, 1 } do
		trim(m, cf, s * half, 9.7, 0, 0.26, 2.4, 0.26, IRON, M.Metal, "RailPost")
		trim(m, cf, s * half, 10.96, 0, 0.36, 0.12, 0.36, IRON, M.Metal, "RailPostCap")
	end
	local n = math.max(2, math.floor((half * 2 - 0.6) / 1.45))
	for i = 1, n do
		local x = -half + i * (half * 2) / (n + 1)
		local top = if i % 2 == 0 then 10.9 else 10.6
		trim(m, cf, x, (8.5 + top) / 2, 0, 0.12, top - 8.5, 0.12, IRON, M.Metal, "Picket")
		spike(m, at(cf, x, top + 0.06, 0), 0.24, IRON)
	end
end

-- A pier of the wall, `s` square and `h` high: `cf` the ground under it. A plinth and its
-- weathering, three joints up the shaft, a necking, a cap that oversails and two steps on it;
-- `top`: "ball" a stone ball over them, "lamp" nothing more (a lantern stands there). One Model:
-- the shaft is what collides.
function BankLooks.pier(parent: Instance, cf: CFrame, s: number, h: number, top: string?)
	local m = piece("WallPier", parent)
	m.PrimaryPart = solid(m, cf, 0, (h - 0.6) / 2, 0, s, h + 0.6, s, PALE, M.Concrete, "Pier")
	trim(m, cf, 0, 0.65, 0, s + 0.5, 1.3, s + 0.5, BASE, M.Concrete, "Plinth")
	trim(m, cf, 0, 1.38, 0, s + 0.26, 0.16, s + 0.26, dark(BASE, 0.1), M.Concrete, "PlinthWeathering")
	local joints = math.max(2, math.floor((h - 3) / 2.2))
	for i = 1, joints do
		local y = 1.5 + i * (h - 2.4) / (joints + 1)
		trim(m, cf, 0, y, 0, s + 0.04, 0.08, s + 0.04, dark(PALE, 0.16), M.Concrete, "Joint")
	end
	trim(m, cf, 0, h - 0.5, 0, s + 0.22, 0.2, s + 0.22, PALE, M.Concrete, "Necking")
	solid(m, cf, 0, h + 0.25, 0, s + 0.7, 0.5, s + 0.7, pale(PALE, 0.1), M.Concrete, "PierCap")
	trim(m, cf, 0, h + 0.62, 0, s + 0.1, 0.24, s + 0.1, PALE, M.Concrete, "CapStep")
	trim(m, cf, 0, h + 0.84, 0, s * 0.62, 0.2, s * 0.62, PALE, M.Concrete, "CapStep")
	if top == "ball" then
		rod(m, at(cf, 0, h + 1.0, 0), s * 0.34, 0.12, "y", PALE, M.Concrete, "BallFoot")
		deco(m, Vector3.new(s * 0.5, s * 0.5, s * 0.5), at(cf, 0, h + 1.02 + s * 0.25, 0), PALE, M.Concrete, {
			Name = "CapBall",
			Shape = Enum.PartType.Ball,
		})
	end
end

-- A leaf of the sliding gate, `len` long and `h` high, standing run back on its track: `cf` the
-- ground under its middle, X along it, -Z the wall behind it. A frame of two stiles and three
-- rails, sheet steel below the middle rail and spear-headed pickets above it, a diagonal brace
-- on the sheet, two wheels in their forks, a lock box at its leading end (`lead`: 1 or -1) and
-- a blank striped plate. The frame collides.
function BankLooks.gateLeaf(parent: Instance, cf: CFrame, len: number, h: number, lead: number)
	local m = piece("GateLeaf", parent)
	local mid = h * 0.5
	m.PrimaryPart = solid(m, cf, 0, 0.85, 0, len, 0.5, 0.34, DARK_STEEL, M.Metal, "GateRail")
	solid(m, cf, 0, h - 0.2, 0, len, 0.4, 0.34, DARK_STEEL, M.Metal, "GateRail")
	trim(m, cf, 0, mid, 0, len - 0.6, 0.3, 0.3, DARK_STEEL, M.Metal, "GateRail")
	for _, s in { -1, 1 } do
		solid(m, cf, s * (len / 2 - 0.2), h / 2 + 0.3, 0, 0.4, h - 0.6, 0.4, DARK_STEEL, M.Metal, "GateStile")
		trim(m, cf, s * (len / 2 - 0.2), h + 0.06, 0, 0.5, 0.12, 0.5, IRON, M.Metal, "StileCap")
	end
	trim(m, cf, 0, (1.1 + mid) / 2, 0, len - 0.8, mid - 1.1, 0.08, dark(STEEL, 0.25), M.Metal, "GateSheet")
	for _, sz in { -1, 1 } do
		for i = 1, 3 do
			local x = -len / 2 + i * len / 4
			trim(m, cf, x, (1.1 + mid) / 2, sz * 0.06, 0.1, mid - 1.2, 0.04, DARK_STEEL, M.Metal, "SheetRib")
		end
	end
	local n = math.max(3, math.floor((len - 1) / 0.95))
	for i = 1, n do
		local x = -len / 2 + 0.4 + i * (len - 0.8) / (n + 1)
		trim(m, cf, x, (mid + h + 0.5) / 2, 0, 0.14, h + 0.5 - mid, 0.14, IRON, M.Metal, "GatePicket")
		spike(m, at(cf, x, h + 0.56, 0), 0.26, IRON)
	end
	for _, s in { -1, 1 } do
		local x = s * (len / 2 - 1.6)
		rod(m, at(cf, x, 0.42, 0), 0.7, 0.26, "z", INK, M.Metal, "GateWheel")
		rod(m, at(cf, x, 0.42, 0), 0.2, 0.44, "z", GALV, M.Metal, "Axle")
		for _, sz in { -1, 1 } do
			trim(m, cf, x, 0.56, sz * 0.2, 0.3, 0.5, 0.06, DARK_STEEL, M.Metal, "Fork")
		end
	end
	local lx = lead * (len / 2 - 0.9)
	trim(m, cf, lx, mid + 0.1, 0.24, 0.9, 1.2, 0.3, IRON, M.Metal, "LockBox")
	rod(m, at(cf, lx, mid + 0.3, 0.42), 0.22, 0.06, "z", GALV, M.Metal, "LockCylinder")
	trim(m, cf, lx - lead * 0.1, mid - 0.2, 0.42, 0.12, 0.5, 0.08, GALV, M.Metal, "Pull")
	trim(m, cf, -lead * len * 0.18, mid - 1.3, 0.06, 2.2, 1.1, 0.04, YELLOW, SMOOTH, "Plate")
	for i = -1, 1 do
		trim(
			m,
			cf * CFrame.new(-lead * len * 0.18 + i * 0.7, mid - 1.3, 0.085) * CFrame.Angles(0, 0, math.rad(35)),
			0,
			0,
			0,
			0.22,
			1.2,
			0.012,
			INK,
			SMOOTH,
			"PlateBand"
		)
	end
end

-- The post a leaf runs through beside its pier: `cf` the ground under it, `h` high. A channel
-- post on a bolted plate with two pairs of guide rollers at its head and a stop block.
function BankLooks.gateGuide(parent: Instance, cf: CFrame, h: number)
	local m = piece("GateGuide", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0.55, 0.36, h, 0.36, DARK_STEEL, M.Metal, "GuidePost")
	trim(m, cf, 0, 0.05, 0.55, 0.9, 0.1, 0.9, GALV, M.Metal, "GuidePlate")
	trim(m, cf, 0, h - 0.3, 0.1, 0.3, 0.2, 1.2, DARK_STEEL, M.Metal, "GuideArm")
	for _, z in { -0.26, 0.26 } do
		rod(m, at(cf, 0, h - 0.62, z), 0.3, 0.46, "y", INK, SMOOTH, "GuideRoller")
	end
	trim(m, cf, 0, 0.8, 0.26, 0.4, 0.5, 0.3, INK, SMOOTH, "StopBlock")
end

-- The barrier inside the gate: `cf` the ground under its cabinet, the arm reaching `len` along
-- +X when it's down, here raised `deg` degrees. The cabinet on a plinth with its door, vents and
-- lock, a hub, the arm in red and white with a rubber tip, its counterweight, a rest post where
-- the arm's end comes down, and an amber lamp on the cabinet (unlit). The cabinet collides.
function BankLooks.boom(parent: Instance, cf: CFrame, len: number, deg: number)
	local m = piece("Barrier", parent)
	trim(m, cf, 0, 0.1, 0, 1.9, 0.2, 1.9, Color3.fromRGB(160, 160, 156), M.Concrete, "BarrierPlinth")
	m.PrimaryPart = solid(m, cf, 0, 1.95, 0, 1.4, 3.5, 1.4, YELLOW, M.Metal, "BarrierCabinet")
	trim(m, cf, 0, 3.76, 0, 1.56, 0.12, 1.56, dark(YELLOW, 0.3), M.Metal, "CabinetTop")
	trim(m, cf, 0, 1.9, -0.71, 1.1, 2.9, 0.04, dark(YELLOW, 0.1), M.Metal, "CabinetDoor")
	rod(m, at(cf, 0.36, 2.0, -0.74), 0.16, 0.05, "z", GALV, M.Metal, "CabinetLock")
	for i = 0, 3 do
		trim(m, cf, -0.1, 0.8 + i * 0.16, -0.74, 0.7, 0.05, 0.03, INK, M.Metal, "Vent")
	end
	rod(m, at(cf, 0, 3.0, 0.78), 0.7, 0.2, "z", DARK_STEEL, M.Metal, "Hub")
	rod(m, at(cf, 0, 4.0, 0), 0.34, 0.36, "y", AMBER, SMOOTH, "BarrierLamp")
	rod(m, at(cf, 0, 3.86, 0), 0.42, 0.08, "y", INK, SMOOTH, "LampFoot")
	local arm = cf * CFrame.new(0, 3.0, 0.95) * CFrame.Angles(0, 0, math.rad(deg))
	trim(m, arm, len / 2 - 0.4, 0, 0, len + 0.8, 0.3, 0.16, WHITE, M.Metal, "Arm")
	local bands = math.max(3, math.floor(len / 2.2))
	for i = 1, bands do
		trim(m, arm, i * len / (bands + 0.5), 0, 0, 0.9, 0.31, 0.17, RED, SMOOTH, "ArmBand")
	end
	trim(m, arm, len + 0.06, 0, 0, 0.12, 0.36, 0.2, INK, SMOOTH, "ArmTip")
	trim(m, arm, -0.9, 0, 0, 0.7, 0.6, 0.3, DARK_STEEL, M.Metal, "Counterweight")
	-- (the rest post across the drive)
	local rest = at(cf, len, 0, 0.95)
	solid(m, rest, 0, 1.35, 0, 0.3, 2.7, 0.3, YELLOW, M.Metal, "RestPost")
	trim(m, rest, 0, 2.8, 0, 0.5, 0.3, 0.44, INK, SMOOTH, "RestCradle")
	trim(m, rest, 0, 0.05, 0, 0.8, 0.1, 0.8, GALV, M.Metal, "RestPlate")
end

-- An entry panel on a pier's face: `cf` its middle on the face, -Z out. A hooded steel box, a
-- speaker grille, a call button, a keypad of blank keys and a lens.
function BankLooks.intercom(parent: Instance, cf: CFrame)
	local m = piece("EntryPanel", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.1, 1.0, 1.6, 0.2, STEEL, M.Metal, "PanelBox")
	trim(m, cf * CFrame.Angles(math.rad(-20), 0, 0), 0, 0.95, -0.12, 1.2, 0.08, 0.5, DARK_STEEL, M.Metal, "PanelHood")
	for i = 0, 3 do
		trim(m, cf, 0, 0.56 - i * 0.1, -0.21, 0.6, 0.04, 0.02, INK, SMOOTH, "Grille")
	end
	rod(m, at(cf, 0.28, -0.02, -0.22), 0.2, 0.05, "z", Color3.fromRGB(190, 60, 50), SMOOTH, "CallButton")
	rod(m, at(cf, -0.26, 0.02, -0.21), 0.16, 0.04, "z", INK, M.Glass, "Lens")
	for r = 0, 2 do
		for c = 0, 2 do
			trim(m, cf, -0.2 + c * 0.2, -0.3 - r * 0.16, -0.21, 0.14, 0.1, 0.03, INK, SMOOTH, "Key")
		end
	end
end

-- The yard ---------------------------------------------------------------------------------------------

-- A gully grate in the paving, `w` square: `cf` the paving under its middle. A cast frame, a
-- dark sump under bars.
function BankLooks.drain(parent: Instance, cf: CFrame, w: number)
	local m = piece("Drain", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.012, 0, w - 0.3, 0.02, w - 0.3, Color3.fromRGB(18, 18, 20), SMOOTH, "Sump")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 - 0.1), 0.025, 0, 0.2, 0.05, w, IRON, M.Metal, "DrainFrame")
		trim(m, cf, 0, 0.025, s * (w / 2 - 0.1), w - 0.4, 0.05, 0.2, IRON, M.Metal, "DrainFrame")
	end
	local n = math.max(3, math.floor((w - 0.4) / 0.42))
	for i = 1, n do
		trim(
			m,
			cf,
			-w / 2 + 0.2 + i * (w - 0.4) / (n + 1),
			0.03,
			0,
			0.14,
			0.04,
			w - 0.4,
			DARK_STEEL,
			M.Metal,
			"DrainBar"
		)
	end
end

-- A channel drain across a drive, `len` long along X (18 at the most): `cf` the paving under
-- its middle. Two edge rails, a dark slot, a bar a stud.
function BankLooks.channel(parent: Instance, cf: CFrame, len: number)
	local m = piece("ChannelDrain", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.012, 0, len, 0.02, 0.7, Color3.fromRGB(18, 18, 20), SMOOTH, "Sump")
	for _, s in { -1, 1 } do
		trim(m, cf, 0, 0.025, s * 0.42, len, 0.05, 0.14, IRON, M.Metal, "DrainFrame")
	end
	local n = math.floor(len / 0.9)
	for i = 1, n do
		trim(m, cf, -len / 2 + (i - 0.5) * len / n, 0.03, 0, 0.22, 0.04, 0.72, DARK_STEEL, M.Metal, "DrainBar")
	end
end

-- A bay painted on the paving for a van, `w` across (X) by `d` (Z): `cf` the paving under its
-- middle. A yellow border and hatching across it. Paint: thin, and nothing to a wheel.
function BankLooks.hatchBay(parent: Instance, cf: CFrame, w: number, d: number)
	local m = piece("VanBay", parent)
	local y = 0.02
	for _, s in { -1, 1 } do
		local border = trim(m, cf, s * (w / 2 - 0.2), y, 0, 0.4, 0.03, d, YELLOW, SMOOTH, "BayLine")
		m.PrimaryPart = m.PrimaryPart or border
		trim(m, cf, 0, y, s * (d / 2 - 0.2), w - 0.8, 0.03, 0.4, YELLOW, SMOOTH, "BayLine")
	end
	-- (hatching: lines at 45 degrees, each cut to the bay)
	local step = 3.2
	local c = -d + step
	while c < w - 0.5 do
		local x0, x1 = math.max(0.5, c + 0.5), math.min(w - 0.5, c + d - 0.5)
		if x1 - x0 > 0.8 then
			local a = cf * Vector3.new(x0 - w / 2, y, x0 - c - d / 2)
			local bb = cf * Vector3.new(x1 - w / 2, y, x1 - c - d / 2)
			deco(m, Vector3.new(0.3, 0.03, (bb - a).Magnitude), CFrame.lookAt((a + bb) / 2, bb), YELLOW, SMOOTH, {
				Name = "BayHatch",
			})
		end
		c += step
	end
end

-- A rubber dock bumper on a dock's face: `cf` its middle on the face, -Z out.
function BankLooks.bumper(parent: Instance, cf: CFrame)
	local m = piece("DockBumper", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.16, 1.5, 0.7, 0.32, INK, SMOOTH, "Bumper")
	for _, x in { -0.5, 0, 0.5 } do
		trim(m, cf, x, 0, -0.34, 0.3, 0.6, 0.06, Color3.fromRGB(44, 46, 50), SMOOTH, "BumperRib")
	end
	for _, x in { -0.25, 0.25 } do
		rod(m, at(cf, x, 0, -0.33), 0.12, 0.05, "z", GALV, M.Metal, "BumperBolt")
	end
end

-- A tube rail from `a` to `b` (world points on the floor it guards), 3.4 high: a post every 3.2
-- studs or less on a flange, a top rail (which collides) and a middle one, in safety yellow.
function BankLooks.tubeRail(parent: Instance, a: Vector3, b: Vector3)
	local m = piece("SafetyRail", parent)
	local up = Vector3.new(0, 1, 0)
	m.PrimaryPart = Parts.beam(m, a + up * 3.3, b + up * 3.3, 0.2, 0.2, YELLOW, M.Metal, { Name = "TopRail" })
	link(m, a + up * 1.8, b + up * 1.8, 0.14, YELLOW, M.Metal, "MidRail")
	local n = math.max(1, math.ceil((b - a).Magnitude / 3.2))
	for i = 0, n do
		local p = a:Lerp(b, i / n)
		link(m, p, p + up * 3.3, 0.2, YELLOW, M.Metal, "RailPost")
		rod(m, CFrame.new(p + up * 0.04), 0.5, 0.08, "y", GALV, M.Metal, "Flange")
	end
end

-- A raised bed's kerb, `w` by `d` and `h` high: `cf` the paving under its middle. Four dressed
-- kerb stones with a chamfer line, and the soil. (What grows in it is the builder's.)
function BankLooks.bed(parent: Instance, cf: CFrame, w: number, d: number, h: number)
	local m = piece("PlantingBed", parent)
	for _, s in { -1, 1 } do
		local k = solid(m, cf, 0, h / 2, s * (d / 2 - 0.25), w, h, 0.5, PALE, M.Concrete, "Kerb")
		m.PrimaryPart = m.PrimaryPart or k
		solid(m, cf, s * (w / 2 - 0.25), h / 2, 0, 0.5, h, d - 1.0, PALE, M.Concrete, "Kerb")
		trim(m, cf, 0, h - 0.12, s * (d / 2 + 0.01), w, 0.06, 0.02, dark(PALE, 0.2), M.Concrete, "KerbLine")
	end
	trim(m, cf, 0, h - 0.14, 0, w - 1.0, 0.06, d - 1.0, Color3.fromRGB(58, 44, 34), M.Ground, "Soil")
end

-- A floodlight on a wall: `cf` where its bracket meets the wall, -Z out. A plate, an arm, a
-- yoke, the housing tipped down with its visor and cooling fins, and its lens. The lens is lit
-- (named LightBox: a day brawl dulls it) and carries no Light: the yard's real lamps are few.
function BankLooks.flood(parent: Instance, cf: CFrame)
	local m = piece("Floodlight", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.04, 0.9, 0.9, 0.08, DARK_STEEL, M.Metal, "FloodPlate")
	link(m, at(cf, 0, 0, -0.06).Position, at(cf, 0, 0.2, -1.3).Position, 0.18, DARK_STEEL, M.Metal, "FloodArm")
	local head = cf * CFrame.new(0, 0.1, -1.6) * CFrame.Angles(math.rad(-38), 0, 0)
	for _, s in { -1, 1 } do
		trim(m, head, s * 0.92, 0, 0.1, 0.08, 0.7, 0.5, DARK_STEEL, M.Metal, "Yoke")
	end
	trim(m, head, 0, 0.42, 0.25, 1.9, 0.08, 0.3, DARK_STEEL, M.Metal, "Yoke")
	trim(m, head, 0, 0, 0, 1.7, 1.2, 0.6, IRON, M.Metal, "FloodHousing")
	trim(m, head, 0, 0, -0.31, 1.5, 1.0, 0.04, GLOW, M.Neon, "LightBox")
	trim(m, head * CFrame.Angles(math.rad(14), 0, 0), 0, 0.66, -0.5, 1.8, 0.06, 0.6, IRON, M.Metal, "Visor")
	for i = -2, 2 do
		trim(m, head, i * 0.34, 0, 0.36, 0.08, 1.0, 0.14, DARK_STEEL, M.Metal, "Fin")
	end
	rod(m, at(cf, 0.3, -0.5, -0.08), 0.1, 1.0, "y", GALV, M.Metal, "Conduit")
end

-- Indoors -----------------------------------------------------------------------------------------------

-- A bank of screens on a wall, `cols` by `rows`: `cf` its middle on the wall's face, -Z out. A
-- backboard in a frame, each screen in its bezel with a lamp under it, and a cable tray below.
function BankLooks.monitorWall(parent: Instance, cf: CFrame, cols: number, rows: number)
	local m = piece("MonitorWall", parent)
	local sw, sh = 2.3, 1.5
	local w, h = cols * sw + 0.6, rows * sh + 0.6
	m.PrimaryPart = trim(m, cf, 0, 0, -0.06, w, h, 0.12, INK, SMOOTH, "Backboard")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2), 0, -0.1, 0.14, h + 0.14, 0.2, DARK_STEEL, M.Metal, "Frame")
		trim(m, cf, 0, s * (h / 2), -0.1, w, 0.14, 0.2, DARK_STEEL, M.Metal, "Frame")
	end
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local x = -w / 2 + 0.3 + (c + 0.5) * sw
			local y = -h / 2 + 0.3 + (r + 0.5) * sh
			trim(m, cf, x, y, -0.16, sw - 0.2, sh - 0.2, 0.1, Color3.fromRGB(22, 24, 28), SMOOTH, "Bezel")
			trim(m, cf, x, y + 0.04, -0.22, sw - 0.44, sh - 0.48, 0.02, SCREEN, M.Neon, "Screen")
			trim(
				m,
				cf,
				x + sw / 2 - 0.3,
				y - sh / 2 + 0.2,
				-0.22,
				0.06,
				0.06,
				0.02,
				Color3.fromRGB(90, 220, 120),
				M.Neon,
				"Led"
			)
		end
	end
	trim(m, cf, 0, -h / 2 - 0.3, -0.14, w - 0.4, 0.16, 0.28, DARK_STEEL, M.Metal, "CableTray")
end

-- A row of `n` steel lockers against a wall at +Z, each `w` wide, 6.6 high and 1.6 deep: `cf`
-- its base's middle, its doors -Z. A plinth, the carcass (it collides), a sloped top, and on
-- each door a seam, louvres, a recessed pull, a lock and a blank card holder.
function BankLooks.lockers(parent: Instance, cf: CFrame, n: number, w: number, color: Color3)
	local m = piece("Lockers", parent)
	local len = n * w
	trim(m, cf, 0, 0.2, 0.05, len - 0.1, 0.4, 1.4, INK, M.Metal, "LockerPlinth")
	m.PrimaryPart = solid(m, cf, 0, 3.5, 0, len, 6.2, 1.6, color, M.Metal, "Lockers")
	trim(
		m,
		cf * CFrame.Angles(math.rad(-16), 0, 0),
		0,
		6.9,
		-0.16,
		len,
		0.08,
		1.7,
		dark(color, 0.15),
		M.Metal,
		"LockerTop"
	)
	for i = 0, n - 1 do
		local x = -len / 2 + (i + 0.5) * w
		trim(m, cf, x, 3.5, -0.81, w - 0.12, 6.0, 0.04, pale(color, 0.08), M.Metal, "LockerDoor")
		for k = 0, 3 do
			trim(m, cf, x, 5.7 - k * 0.14, -0.84, w - 0.7, 0.05, 0.03, dark(color, 0.45), M.Metal, "Louvre")
			trim(m, cf, x, 1.5 - k * 0.14, -0.84, w - 0.7, 0.05, 0.03, dark(color, 0.45), M.Metal, "Louvre")
		end
		trim(m, cf, x + w / 2 - 0.34, 3.5, -0.84, 0.16, 0.6, 0.04, INK, M.Metal, "LockerPull")
		rod(m, at(cf, x + w / 2 - 0.34, 3.0, -0.84), 0.12, 0.05, "z", GALV, M.Metal, "LockerLock")
		trim(m, cf, x - 0.1, 4.7, -0.84, 0.6, 0.3, 0.02, WHITE, SMOOTH, "CardHolder")
	end
end

-- A key cabinet on a wall, its door stood open: `cf` its middle on the wall's face, -Z out. A
-- steel box, two rows of hooks with blank tags on some, the door on its hinges and its lock.
function BankLooks.keyCabinet(parent: Instance, cf: CFrame)
	local m = piece("KeyCabinet", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.2, 2.2, 2.6, 0.4, STEEL, M.Metal, "CabinetBox")
	trim(m, cf, 0, 0, -0.38, 2.0, 2.4, 0.03, Color3.fromRGB(60, 64, 70), SMOOTH, "CabinetBack")
	local tags = { YELLOW, RED, WHITE, Color3.fromRGB(70, 150, 96), Color3.fromRGB(60, 100, 170) }
	for r = 0, 2 do
		trim(m, cf, 0, 0.8 - r * 0.8, -0.41, 1.8, 0.05, 0.05, DARK_STEEL, M.Metal, "HookRail")
		for c = 0, 5 do
			local x = -0.75 + c * 0.3
			trim(m, cf, x, 0.72 - r * 0.8, -0.44, 0.04, 0.14, 0.04, GALV, M.Metal, "Hook")
			if (r + c) % 3 ~= 0 then
				trim(m, cf, x, 0.52 - r * 0.8, -0.45, 0.14, 0.26, 0.02, tags[(r * 2 + c) % #tags + 1], SMOOTH, "KeyTag")
			end
		end
	end
	local door = cf * CFrame.new(-1.1, 0, -0.4) * CFrame.Angles(0, math.rad(-105), 0)
	trim(m, door, 1.1, 0, 0, 2.2, 2.6, 0.06, pale(STEEL, 0.1), M.Metal, "CabinetDoor")
	rod(m, at(door, 1.9, 0, -0.06), 0.16, 0.06, "z", GALV, M.Metal, "CabinetLock")
	for _, y in { -0.9, 0.9 } do
		rod(m, at(cf, -1.1, y, -0.4), 0.1, 0.4, "y", GALV, M.Metal, "Hinge")
	end
end

-- A cash machine let into a wall: `cf` the floor under its middle at the wall's face, -Z out,
-- 3.4 wide and 7 high. A steel surround, the fascia with its screen in a hood, the key pad on
-- its shelf, a card slot with its lit bezel, the cash shutter and a receipt slot, and a lamp
-- strip in the head. No word and no mark.
function BankLooks.cashMachine(parent: Instance, cf: CFrame)
	local m = piece("CashMachine", parent)
	m.PrimaryPart = solid(m, cf, 0, 3.5, -0.3, 3.4, 7.0, 0.6, DARK_STEEL, M.Metal, "MachineSurround")
	trim(m, cf, 0, 3.6, -0.62, 2.8, 5.6, 0.06, Color3.fromRGB(196, 198, 196), M.Metal, "Fascia")
	trim(m, cf, 0, 6.66, -0.66, 3.0, 0.4, 0.1, GLOW, M.Neon, "LightBox")
	local scr = cf * CFrame.new(0, 4.9, -0.72) * CFrame.Angles(math.rad(-12), 0, 0)
	trim(m, scr, 0, 0, 0, 1.9, 1.5, 0.12, INK, SMOOTH, "ScreenBezel")
	trim(m, scr, 0, 0, -0.07, 1.6, 1.2, 0.02, SCREEN, M.Neon, "Screen")
	for _, s in { -1, 1 } do
		trim(m, scr, s * 1.08, 0, -0.12, 0.08, 1.6, 0.4, DARK_STEEL, M.Metal, "ScreenCheek")
		for k = 0, 3 do
			trim(m, scr, s * 0.9, 0.42 - k * 0.28, -0.07, 0.14, 0.12, 0.03, GALV, M.Metal, "SoftKey")
		end
	end
	trim(m, scr, 0, 0.82, -0.14, 2.2, 0.06, 0.44, DARK_STEEL, M.Metal, "ScreenHood")
	local pad = cf * CFrame.new(-0.3, 3.5, -0.9) * CFrame.Angles(math.rad(-60), 0, 0)
	trim(m, cf, 0, 3.36, -0.86, 2.8, 0.12, 0.6, DARK_STEEL, M.Metal, "Shelf")
	trim(m, pad, 0, 0, 0, 1.0, 1.0, 0.08, INK, SMOOTH, "KeyPad")
	for r = 0, 3 do
		for c = 0, 2 do
			trim(m, pad, -0.28 + c * 0.28, 0.33 - r * 0.22, -0.05, 0.2, 0.15, 0.03, GALV, M.Metal, "Key")
		end
	end
	trim(m, cf, 0.9, 3.9, -0.66, 0.8, 0.3, 0.06, INK, SMOOTH, "CardSlot")
	trim(m, cf, 0.9, 3.9, -0.7, 0.6, 0.06, 0.02, Color3.fromRGB(90, 220, 120), M.Neon, "Led")
	trim(m, cf, 0, 2.5, -0.66, 2.0, 0.44, 0.06, INK, SMOOTH, "CashShutter")
	trim(m, cf, 0, 2.5, -0.7, 1.8, 0.1, 0.02, GALV, M.Metal, "ShutterLip")
	trim(m, cf, -0.9, 3.9, -0.66, 0.6, 0.14, 0.05, INK, SMOOTH, "ReceiptSlot")
	trim(m, cf, 0, 0.5, -0.64, 2.8, 1.0, 0.04, dark(STEEL, 0.3), M.Metal, "KickPlate")
end

-- A round stool: a padded seat (it collides) on a column, a foot ring and a five-star foot.
function BankLooks.stool(parent: Instance, cf: CFrame)
	local s = piece("Stool", parent)
	s.PrimaryPart = Parts.post(s, at(cf, 0, 2.1, 0).Position, 0.3, 1.5, Color3.fromRGB(44, 46, 52), M.Fabric, {
		Name = "Seat",
	})
	rod(s, at(cf, 0, 1.2, 0), 0.22, 1.9, "y", STEEL, M.Metal, "StoolColumn")
	rod(s, at(cf, 0, 0.9, 0), 1.3, 0.08, "y", STEEL, M.Metal, "FootRing")
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local tip = at(cf, math.cos(a) * 0.9, 0.12, math.sin(a) * 0.9).Position
		link(s, at(cf, 0, 0.3, 0).Position, tip, 0.16, STEEL, M.Metal, "StoolFoot")
	end
end

-- A sign-in lectern for the strongroom's lobby: a steel pedestal with a sloped top, a ledger
-- (blank) and a pen on a chain. `cf` its base, the reader on its -Z side. It collides.
function BankLooks.lectern(parent: Instance, cf: CFrame)
	local m = piece("Lectern", parent)
	trim(m, cf, 0, 0.08, 0, 1.8, 0.16, 1.5, INK, M.Metal, "LecternFoot")
	m.PrimaryPart = solid(m, cf, 0, 1.9, 0.1, 1.0, 3.5, 0.8, DARK_STEEL, M.Metal, "LecternPost")
	local top = cf * CFrame.new(0, 3.8, -0.05) * CFrame.Angles(math.rad(-20), 0, 0)
	trim(m, top, 0, 0, 0, 2.4, 0.12, 1.6, STEEL, M.Metal, "LecternTop")
	trim(m, top, 0, -0.02, -0.82, 2.4, 0.2, 0.06, DARK_STEEL, M.Metal, "LecternLip")
	trim(m, top, -0.1, 0.09, -0.05, 1.7, 0.06, 1.2, Color3.fromRGB(60, 40, 34), SMOOTH, "Ledger")
	trim(m, top, -0.1, 0.13, -0.05, 1.6, 0.03, 1.1, Color3.fromRGB(236, 232, 220), SMOOTH, "LedgerPage")
	trim(m, top, -0.1, 0.15, -0.05, 0.03, 0.02, 1.1, Color3.fromRGB(150, 146, 136), SMOOTH, "LedgerGutter")
	link(
		m,
		(top * CFrame.new(1.0, 0.1, 0.5)).Position,
		(top * CFrame.new(0.6, 0.16, -0.2)).Position,
		0.05,
		INK,
		SMOOTH,
		"Pen"
	)
	rod(m, at(top, 1.0, 0.12, 0.5), 0.14, 0.12, "y", GALV, M.Metal, "PenCup")
end

-- A ceiling beam's dressing in the banking hall: a moulded soffit under a beam `len` long along
-- X. `cf` the middle of the beam's underside.
function BankLooks.beamTrim(parent: Instance, cf: CFrame, len: number, w: number, color: Color3)
	trim(parent, cf, 0, -0.06, 0, len, 0.12, w + 0.3, color, SMOOTH, "BeamSoffit")
	for _, s in { -1, 1 } do
		trim(parent, cf, 0, 0.16, s * (w / 2 + 0.08), len, 0.2, 0.1, dark(color, 0.06), SMOOTH, "BeamBead")
	end
end

return BankLooks
