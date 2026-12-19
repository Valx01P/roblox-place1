-- ModuleScript → Server.Nights.Career.Neighborhood.Bank
-- The bank (kind "Bank", tier 4; 2026-12-18, the owner: "there should be like some bank in town
-- that you can break into, but doing so instantly triggers alarms and so you have to be quick,
-- since police will come" ... "the bank should also have guys with aks, obviously these shouldn't
-- be easy marks" ... "ensure that the bank is destroyable like other buildings"). On the plot
-- "Bank" (Layout.BANK; false: no bank in the town). A pale stone hall, 52 × 36, at the back of
-- its plot behind a small lot, shut for the night.
--   • The front: a portico of four columns on a stoop under an entablature and a pediment, the
--     sign on its frieze (the plain word, no name and no mark), pilasters between tall windows,
--     a glass door (locked), a night-deposit hatch.
--   • The banking hall: a marble floor, the queue's posts and ropes, a writing desk, waiting
--     seats, the managers' two desks behind a balustrade. Across it the teller line: a counter
--     under a glass screen (it doesn't break; the way round is the staff gate, or a hole), four
--     wickets, a cash drawer under each (the tellers' money: Career/LootPlaces' "teller").
--   • Behind the tellers: the manager's office (desk, CCTV, a CareerSafe), the vault and the
--     counting room (the back door).
--   • The vault: thick walls, a heavy round-faced steel door (Kind "Vault", Key_CareerVault:
--     nothing gives the key out, so it's Career/Tools' blowtorch, 15 s and loud, or a hole blown
--     in a wall); inside, safe-deposit boxes down both sides, a steel table, a cash cart, a rack
--     and two CareerSafes. Far more than the drawers hold.
--   • Its alarm is Career/ShopAlarm's, with no entry delay and no way to cut it (its KINDS).
--     Its guards are Career/Guards' (kind "Bank"): three patrols, the hall, the managers' side
--     and round the building.
-- Plot frame (LandmarkKit): local -Z faces the street. The building keeps 6 studs behind it; a
-- deeper plot just gets a longer lot. Layout is for the minimum plot, 84 × 66.
-- Every fitting is its own Model (attr PropLook = "build": Career/Demolish takes one as a rigid
-- piece), nothing is lettered but the sign, and no part is named for a plant Demolish skips.
-- On the big plot (Layout.BANK_COMPOUND, 2026-12-18: "the bank should have some kind of wall
-- perimater around it ... the bank should also be a bit bigger") the bank is Neighborhood/
-- BankCompound's instead: a walled yard and a bigger building, fitted with the pieces below
-- (Bank.fittings). On this file's plot, or with that switch off, it's this one, as it was.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local PropLooks = require(script.Parent.PropLooks)
local ShopLooks = require(script.Parent.ShopLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local BankCompound = require(script.Parent.BankCompound)

local Bank = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, trim, rod = T.solid, T.trim, T.rod

local FLOOR = 1.0 -- the hall's floor above the ground
local H = 14 -- storey height (floor to ceiling)
local BX0, BX1, BZ0, BZ1 = -26, 26, -6, 30 -- outside walls' centre lines
local PART_Z = 14 -- the hall in front of this wall; the office, the vault and the counting room behind
local OFFICE_X = -8 -- the office west of this wall, the vault east of it
local VAULT_X = 10 -- the vault west of this wall, the counting room east
local TELLER_Z = 6 -- the teller counter's middle line
local GATE_X = 7 -- the teller line ends at this wall (the staff gate's)
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local VW = 0.7 -- half a vault wall
local WICKETS = { -22.5, -16.5, -10.5, -4.5 } -- the tellers' places, along the counter
local VAULT_DOOR = 3 -- the vault door's middle, along its wall

local STONE = Color3.fromRGB(204, 198, 184)
local BASE = Color3.fromRGB(150, 146, 138)
local PLASTER = Color3.fromRGB(232, 226, 212)
local MARBLE = Color3.fromRGB(226, 222, 214)
local INLAY = Color3.fromRGB(46, 72, 62)
local WOOD = Color3.fromRGB(86, 52, 38)
local BRASS = Color3.fromRGB(186, 156, 92)
local STEEL = Color3.fromRGB(150, 154, 158)
local DARK_STEEL = Color3.fromRGB(72, 76, 82)
local ROPE = Color3.fromRGB(110, 26, 34)
local GLOW = Color3.fromRGB(255, 238, 212)
local INK = Color3.fromRGB(30, 32, 36)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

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
)
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local cf = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = Parts.deco(m, Vector3.new((b - a).Magnitude, d, d), cf, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The fittings ------------------------------------------------------------------------------------------

-- A stone column `h` high on `cf` (the stoop under it): a square plinth, a base of two rolls, the
-- shaft (it collides) with a band at its neck, a rolled capital and a square cap.
local function column(parent: Instance, cf: CFrame, h: number, d: number)
	local m = piece("Column", parent)
	solid(m, cf, 0, 0.3, 0, d + 1.0, 0.6, d + 1.0, STONE, M.Limestone, "Plinth")
	rod(m, at(cf, 0, 0.78, 0), d + 0.7, 0.36, "y", STONE, M.Limestone, "BaseRoll")
	rod(m, at(cf, 0, 1.08, 0), d + 0.36, 0.26, "y", STONE, M.Limestone, "BaseRoll")
	local shaft = Parts.post(m, at(cf, 0, 1.2, 0).Position, h - 2.4, d, STONE, M.Limestone, { Name = "Shaft" })
	m.PrimaryPart = shaft
	for i = 0, 7 do -- (the flutes: eight shallow shadows down the shaft)
		local a = math.rad(i * 45 + 22.5)
		local r = d / 2 - 0.02
		trim(
			m,
			cf * CFrame.new(math.cos(a) * r, 1.2 + (h - 2.4) / 2, math.sin(a) * r) * CFrame.Angles(0, -a, 0),
			0,
			0,
			0,
			0.06,
			h - 3.2,
			d * 0.22,
			dark(STONE, 0.14),
			M.Limestone,
			"Flute"
		)
	end
	rod(m, at(cf, 0, h - 1.36, 0), d + 0.16, 0.2, "y", STONE, M.Limestone, "Necking")
	rod(m, at(cf, 0, h - 0.98, 0), d + 0.6, 0.44, "y", STONE, M.Limestone, "Capital")
	solid(m, cf, 0, h - 0.38, 0, d + 1.1, 0.76, d + 1.1, STONE, M.Limestone, "Cap")
end

-- A pilaster on a wall's face: `cf` its foot on the wall, -Z out of it; a base, a shaft with a
-- sunk panel, a moulded cap. A detail.
local function pilaster(parent: Instance, cf: CFrame, w: number, h: number)
	local m = piece("Pilaster", parent)
	m.PrimaryPart = trim(m, cf, 0, h / 2, -0.17, w, h, 0.34, STONE, M.Limestone, "Shaft")
	trim(m, cf, 0, 0.45, -0.24, w + 0.5, 0.9, 0.48, BASE, M.Limestone, "Base")
	trim(m, cf, 0, h / 2 + 0.2, -0.35, w - 0.7, h - 3.4, 0.04, dark(STONE, 0.08), M.Limestone, "Panel")
	trim(m, cf, 0, h - 0.75, -0.24, w + 0.3, 0.3, 0.48, STONE, M.Limestone, "Astragal")
	trim(m, cf, 0, h - 0.3, -0.28, w + 0.6, 0.6, 0.56, STONE, M.Limestone, "Cap")
end

-- The night-deposit hatch on the front wall: `cf` its middle on the wall, -Z out. A steel
-- surround, the hatch with its pull, a key cylinder, a small hood over it.
local function nightDeposit(parent: Instance, cf: CFrame)
	local m = piece("NightDeposit", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.08, 2.4, 2.0, 0.16, DARK_STEEL, M.Metal, "Surround")
	trim(m, cf, 0, -0.1, -0.18, 1.8, 1.0, 0.08, STEEL, M.Metal, "Hatch")
	rod(m, at(cf, 0, -0.42, -0.26), 0.12, 1.2, "x", BRASS, M.Metal, "Pull")
	rod(m, at(cf, 0.8, 0.66, -0.18), 0.22, 0.1, "z", BRASS, M.Metal, "KeyCylinder")
	trim(m, cf * CFrame.Angles(math.rad(-18), 0, 0), 0, 1.16, -0.1, 2.6, 0.1, 0.9, DARK_STEEL, M.Metal, "Hood")
	trim(m, cf, 0, 0.62, -0.17, 1.2, 0.26, 0.04, pale(STEEL, 0.4), M.SmoothPlastic, "Plate")
end

-- A queue post: a weighted foot, a brass pole, a collar and a ball. Its top, for the rope.
local function stanchion(m: Model, cf: CFrame): Vector3
	rod(m, at(cf, 0, 0.07, 0), 1.2, 0.14, "y", BRASS, M.Metal, "Foot")
	rod(m, at(cf, 0, 0.2, 0), 0.7, 0.14, "y", dark(BRASS, 0.2), M.Metal, "FootCap")
	rod(m, at(cf, 0, 1.7, 0), 0.2, 3.0, "y", BRASS, M.Metal, "Pole")
	rod(m, at(cf, 0, 3.1, 0), 0.34, 0.16, "y", dark(BRASS, 0.2), M.Metal, "Collar")
	Parts.deco(m, Vector3.new(0.42, 0.42, 0.42), at(cf, 0, 3.36, 0), BRASS, M.Metal, {
		Name = "Finial",
		Shape = Enum.PartType.Ball,
	})
	return at(cf, 0, 3.0, 0).Position
end

-- A run of queue posts from `a` to `b` (building-local x, z) with a velvet rope hung between
-- each two. Nothing of it collides: a guard, an officer and a car all go through it.
local function queueRail(b: Kit.B, parent: Instance, a: Vector2, c: Vector2, posts: number)
	local m = piece("QueueRail", parent)
	local last: Vector3? = nil
	for i = 0, posts - 1 do
		local p = a:Lerp(c, i / (posts - 1))
		local top = stanchion(m, Kit.cf(b, p.X, FLOOR, p.Y))
		if last then
			local mid = (last + top) / 2 - Vector3.new(0, 0.55, 0)
			local q1, q2 = last:Lerp(mid, 0.5) - Vector3.new(0, 0.12, 0), mid:Lerp(top, 0.5) - Vector3.new(0, 0.12, 0)
			link(m, last, q1, 0.16, ROPE, M.Fabric, "Rope")
			link(m, q1, mid, 0.16, ROPE, M.Fabric, "Rope")
			link(m, mid, q2, 0.16, ROPE, M.Fabric, "Rope")
			link(m, q2, top, 0.16, ROPE, M.Fabric, "Rope")
		end
		last = top
	end
	m.PrimaryPart = m:FindFirstChild("Pole") :: BasePart
end

-- The public's writing desk: a panelled pedestal, a marble top with a raised divider down its
-- middle, a pen on a chain and a tray of slips each side. `cf` its base, 5 × 2.2, 3.5 high.
local function writingDesk(parent: Instance, cf: CFrame)
	local m = piece("WritingDesk", parent)
	trim(m, cf, 0, 0.16, 0, 4.4, 0.32, 1.7, dark(WOOD, 0.4), M.Wood, "Kick")
	m.PrimaryPart = solid(m, cf, 0, 1.76, 0, 4.7, 2.88, 1.9, WOOD, M.Wood, "Body")
	for _, sz in { -1, 1 } do
		for _, x in { -1.2, 1.2 } do
			trim(m, cf, x, 1.76, sz * 0.96, 1.9, 2.2, 0.05, dark(WOOD, 0.16), M.Wood, "Panel")
		end
		trim(m, cf, 0, 3.52, sz * 0.62, 4.0, 0.03, 0.8, INLAY, M.Marble, "Blotter")
		rod(m, at(cf, -1.8, 3.6, sz * 0.5), 0.16, 0.2, "y", BRASS, M.Metal, "PenCup")
		link(
			m,
			at(cf, -1.8, 3.72, sz * 0.5).Position,
			at(cf, -1.2, 3.56, sz * 0.72).Position,
			0.05,
			INK,
			M.SmoothPlastic,
			"Pen"
		)
		trim(m, cf, 1.5, 3.56, sz * 0.6, 1.0, 0.1, 0.7, DARK_STEEL, M.Metal, "SlipTray")
		trim(m, cf, 1.5, 3.62, sz * 0.6, 0.86, 0.04, 0.56, Color3.fromRGB(236, 232, 220), M.SmoothPlastic, "Slips")
	end
	solid(m, cf, 0, 3.35, 0, 5.0, 0.3, 2.2, MARBLE, M.Marble, "Top")
	trim(m, cf, 0, 3.86, 0, 4.6, 0.72, 0.12, WOOD, M.Wood, "Divider")
	trim(m, cf, 0, 4.25, 0, 4.7, 0.08, 0.2, BRASS, M.Metal, "DividerCap")
end

-- A balustrade from `a` to `c` (building-local x, z), 3 high: turned posts, a rail on them, a
-- low rail, and slim balusters between. The rails and the posts collide.
local function balustrade(b: Kit.B, parent: Instance, a: Vector2, c: Vector2)
	local m = piece("Balustrade", parent)
	local len = (c - a).Magnitude
	local n = math.max(2, math.floor(len / 2.4 + 0.5) + 1)
	local pa, pc = Kit.pos(b, a.X, FLOOR, a.Y), Kit.pos(b, c.X, FLOOR, c.Y)
	local up = Vector3.new(0, 1, 0)
	m.PrimaryPart = Parts.beam(m, pa + up * 2.9, pc + up * 2.9, 0.5, 0.3, WOOD, M.Wood, { Name = "Rail" })
	Parts.beam(m, pa + up * 0.5, pc + up * 0.5, 0.3, 0.24, WOOD, M.Wood, { Name = "LowRail" })
	for i = 0, n - 1 do
		local p = pa:Lerp(pc, i / (n - 1))
		Parts.post(m, p, 3.0, 0.44, WOOD, M.Wood, { Name = "Post" })
		Parts.deco(m, Vector3.new(0.6, 0.6, 0.6), CFrame.new(p + up * 3.2), BRASS, M.Metal, {
			Name = "PostBall",
			Shape = Enum.PartType.Ball,
		})
		if i < n - 1 then
			local q = pa:Lerp(pc, (i + 1) / (n - 1))
			for k = 1, 3 do
				local s = p:Lerp(q, k / 4)
				link(m, s + up * 0.6, s + up * 2.76, 0.16, dark(WOOD, 0.1), M.Wood, "Baluster")
			end
		end
	end
end

-- A wall clock: `cf` its middle on the wall, -Z out. A brass rim, a pale face, twelve marks and
-- two hands (ten past ten).
local function wallClock(parent: Instance, cf: CFrame, dia: number)
	local m = piece("WallClock", parent)
	m.PrimaryPart = rod(m, at(cf, 0, 0, -0.1), dia, 0.2, "z", BRASS, M.Metal, "Rim")
	rod(m, at(cf, 0, 0, -0.2), dia - 0.3, 0.06, "z", Color3.fromRGB(240, 236, 224), M.SmoothPlastic, "Face")
	for i = 0, 11 do
		local a = math.rad(i * 30)
		local r = dia / 2 - 0.36
		trim(
			m,
			cf * CFrame.new(math.sin(a) * r, math.cos(a) * r, -0.24) * CFrame.Angles(0, 0, -a),
			0,
			0,
			0,
			0.06,
			if i % 3 == 0 then 0.3 else 0.16,
			0.02,
			INK,
			M.SmoothPlastic,
			"Mark"
		)
	end
	local function hand(deg: number, len: number, w: number)
		local a = math.rad(deg)
		trim(
			m,
			cf * CFrame.new(math.sin(a) * len / 2, math.cos(a) * len / 2, -0.26) * CFrame.Angles(0, 0, -a),
			0,
			0,
			0,
			w,
			len,
			0.02,
			INK,
			M.SmoothPlastic,
			"Hand"
		)
	end
	hand(-58, dia * 0.26, 0.09)
	hand(62, dia * 0.38, 0.06)
	rod(m, at(cf, 0, 0, -0.28), 0.14, 0.04, "z", BRASS, M.Metal, "Pin")
end

-- A teller's place behind the counter: a steel pedestal of three drawers, the top one open a
-- hand's width, a note tray on it with its dividers, and a stool. `cf` the pedestal's base, its
-- front (the teller's side) +Z. The loot spots are on the tray.
local function tellerPlace(parent: Instance, cf: CFrame, into: { CFrame })
	local m = piece("TellerDrawers", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.3, 0, 2.6, 2.6, 1.5, DARK_STEEL, M.Metal, "Pedestal")
	for i = 0, 2 do
		local y = 0.5 + i * 0.82
		local out = if i == 2 then 0.34 else 0
		trim(m, cf, 0, y, 0.77 + out / 2, 2.4, 0.7, 0.06 + out, STEEL, M.Metal, "DrawerFront")
		rod(m, at(cf, 0, y + 0.1, 0.86 + out), 0.1, 1.2, "x", pale(STEEL, 0.4), M.Metal, "DrawerPull")
		rod(m, at(cf, 0.95, y + 0.18, 0.82 + out), 0.14, 0.05, "z", BRASS, M.Metal, "DrawerLock")
	end
	trim(m, cf, 0, 2.66, 0, 2.5, 0.12, 1.4, INK, M.SmoothPlastic, "TrayFloor")
	for _, x in { -1.25, -0.62, 0, 0.62, 1.25 } do
		trim(m, cf, x, 2.8, 0, 0.05, 0.22, 1.4, DARK_STEEL, M.Metal, "TrayDivider")
	end
	for _, z in { -0.7, 0.7 } do
		trim(m, cf, 0, 2.8, z, 2.5, 0.22, 0.05, DARK_STEEL, M.Metal, "TrayRim")
	end
	for _, x in { -0.62, 0.62 } do
		table.insert(into, at(cf, x, 2.74, 0))
	end
	Kit.mark(into, "drawer", 2)
	-- (the stool: a round seat on a column and a five-star foot)
	local s = piece("TellerStool", parent)
	local sc = at(cf, 0.3, 0, 2.3)
	s.PrimaryPart = Parts.post(s, at(sc, 0, 2.1, 0).Position, 0.3, 1.5, Color3.fromRGB(44, 46, 52), M.Fabric, {
		Name = "Seat",
	})
	rod(s, at(sc, 0, 1.2, 0), 0.22, 1.9, "y", STEEL, M.Metal, "StoolColumn")
	rod(s, at(sc, 0, 0.9, 0), 1.3, 0.08, "y", STEEL, M.Metal, "FootRing")
	for i = 0, 4 do
		local a = math.rad(i * 72)
		local tip = at(sc, math.cos(a) * 0.9, 0.12, math.sin(a) * 0.9).Position
		link(s, at(sc, 0, 0.3, 0).Position, tip, 0.16, STEEL, M.Metal, "StoolFoot")
	end
end

-- A bank of safe-deposit boxes against a wall at +Z, `w` wide and `h` high, 1.4 deep: a steel
-- carcass, its face cut into `cols` × `rows` little doors by seams, a lock on each; and a pull-out ledge at the waist where a box is set down (the loot
-- spots, marked "boxes"). `cf` its base, its front -Z.
local function depositBoxes(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	cols: number,
	rows: number,
	into: { CFrame }
)
	local m = piece("DepositBoxes", parent)
	local ledgeY = 3.0
	m.PrimaryPart = solid(m, cf, 0, h / 2, 0, w, h, 1.4, DARK_STEEL, M.Metal, "Carcass")
	trim(m, cf, 0, h / 2, -0.72, w - 0.2, h - 0.2, 0.05, STEEL, M.Metal, "Face")
	local cw = (w - 0.3) / cols
	local y0, y1 = 0.4, h - 0.3
	local rh = (y1 - y0) / rows
	for c = 1, cols - 1 do
		trim(m, cf, -w / 2 + 0.15 + c * cw, (y0 + y1) / 2, -0.75, 0.05, y1 - y0, 0.02, INK, M.Metal, "Seam")
	end
	for r = 0, rows do
		trim(m, cf, 0, y0 + r * rh, -0.75, w - 0.3, 0.05, 0.02, INK, M.Metal, "Seam")
	end
	for r = 0, rows - 1 do
		local y = y0 + (r + 0.5) * rh
		if math.abs(y - ledgeY) > 0.5 then
			for c = 0, cols - 1 do
				local x = -w / 2 + 0.15 + (c + 0.5) * cw
				rod(m, at(cf, x + cw * 0.24, y, -0.76), 0.16, 0.05, "z", BRASS, M.Metal, "BoxLock")
			end
		end
	end
	solid(m, cf, 0, ledgeY, -1.12, w - 0.3, 0.12, 0.84, STEEL, M.Metal, "Ledge")
	trim(m, cf, 0, ledgeY - 0.1, -1.5, w - 0.3, 0.1, 0.06, DARK_STEEL, M.Metal, "LedgeLip")
	-- (two boxes drawn and left on the ledge, lids up: tin trays)
	for _, x in { -w * 0.3, w * 0.22 } do
		trim(m, cf, x, ledgeY + 0.16, -1.1, 1.3, 0.2, 0.6, Color3.fromRGB(96, 100, 106), M.Metal, "DrawnBox")
		trim(
			m,
			cf * CFrame.new(x, ledgeY + 0.5, -0.82) * CFrame.Angles(math.rad(-70), 0, 0),
			0,
			0,
			0,
			1.3,
			0.04,
			0.6,
			Color3.fromRGB(96, 100, 106),
			M.Metal,
			"DrawnLid"
		)
	end
	-- (one thing in each drawn box, one set down on the ledge between them)
	table.insert(into, at(cf, -w * 0.3, ledgeY + 0.28, -1.1))
	table.insert(into, at(cf, w * 0.22, ledgeY + 0.28, -1.1))
	table.insert(into, at(cf, -w * 0.04, ledgeY + 0.08, -1.14))
	Kit.mark(into, "boxes", 3)
end

-- Strongroom shelving against a wall at +Z, `w` wide, 8 high and 1.8 deep: four steel posts,
-- a deck near the floor and two above it, cross braces at the back. The loot spots: `low` on
-- the bottom deck (a duffel's place, marked "duffel" when `mark`), the rest on the two above.
-- `cf` its base, its front -Z.
local function strongShelves(parent: Instance, cf: CFrame, w: number, into: { CFrame }, mark: boolean)
	local m = piece("StrongShelves", parent)
	local d = 1.8
	m.PrimaryPart = solid(m, cf, 0, 0.9, 0, w, 0.14, d, STEEL, M.Metal, "Deck")
	for _, y in { 3.6, 6.2 } do
		solid(m, cf, 0, y, 0, w, 0.12, d, STEEL, M.Metal, "Deck")
		trim(m, cf, 0, y + 0.12, -d / 2 + 0.03, w, 0.14, 0.06, DARK_STEEL, M.Metal, "DeckLip")
	end
	for _, x in { -w / 2 + 0.1, w / 2 - 0.1 } do
		for _, z in { -d / 2 + 0.1, d / 2 - 0.1 } do
			trim(m, cf, x, 4, z, 0.2, 8, 0.2, DARK_STEEL, M.Metal, "Post")
			trim(m, cf, x, 0.06, z, 0.4, 0.12, 0.4, INK, M.Metal, "Foot")
		end
	end
	trim(m, cf, 0, 7.94, 0, w, 0.12, d, DARK_STEEL, M.Metal, "TopRail")
	local z = d / 2 - 0.06
	link(
		m,
		at(cf, -w / 2 + 0.2, 1.0, z).Position,
		at(cf, w / 2 - 0.2, 6.2, z).Position,
		0.1,
		DARK_STEEL,
		M.Metal,
		"Brace"
	)
	link(
		m,
		at(cf, w / 2 - 0.2, 1.0, z).Position,
		at(cf, -w / 2 + 0.2, 6.2, z).Position,
		0.1,
		DARK_STEEL,
		M.Metal,
		"Brace"
	)
	for _, y in { 3.68, 6.28 } do
		for i = 1, 3 do
			table.insert(into, at(cf, -w / 2 + w * (i - 0.5) / 3, y, -0.1))
		end
	end
	for _, x in { -w * 0.24, w * 0.24 } do
		table.insert(into, at(cf, x, 0.98, -0.05))
	end
	if mark then
		Kit.mark(into, "duffel", 2)
	end
end

-- A cash cart: a steel trolley, two decks in a tube frame, a push bar and four casters. The
-- loot spots are on its top deck (marked "cart"). `cf` its base, 4.2 × 2.4.
local function cashCart(parent: Instance, cf: CFrame, into: { CFrame })
	local m = piece("CashCart", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.5, 0, 4.2, 0.14, 2.4, STEEL, M.DiamondPlate, "TopDeck")
	solid(m, cf, 0, 0.7, 0, 4.2, 0.12, 2.4, STEEL, M.Metal, "LowDeck")
	for _, x in { -2.0, 2.0 } do
		for _, z in { -1.1, 1.1 } do
			rod(m, at(cf, x, 1.56, z), 0.16, 2.6, "y", DARK_STEEL, M.Metal, "Upright")
			Parts.deco(m, Vector3.new(0.5, 0.5, 0.5), at(cf, x, 0.27, z), INK, M.SmoothPlastic, {
				Name = "Caster",
				Shape = Enum.PartType.Ball,
			})
			rod(m, at(cf, x, 0.56, z), 0.2, 0.16, "y", DARK_STEEL, M.Metal, "CasterStem")
		end
	end
	for _, z in { -1.16, 1.16 } do
		trim(m, cf, 0, 2.66, z, 4.2, 0.18, 0.06, DARK_STEEL, M.Metal, "DeckLip")
	end
	rod(m, at(cf, 2.3, 3.3, 0), 0.16, 2.2, "z", DARK_STEEL, M.Metal, "PushBar")
	for _, z in { -1.1, 1.1 } do
		link(m, at(cf, 2.0, 2.6, z).Position, at(cf, 2.3, 3.3, z).Position, 0.14, DARK_STEEL, M.Metal, "PushArm")
	end
	-- (empty canvas sacks folded on the low deck)
	trim(m, cf, -0.9, 0.86, 0, 1.6, 0.2, 1.5, Color3.fromRGB(150, 140, 116), M.Fabric, "FoldedSacks")
	trim(m, cf, -0.9, 1.02, 0.1, 1.5, 0.14, 1.4, Color3.fromRGB(162, 152, 126), M.Fabric, "FoldedSacks")
	for _, x in { -1.0, 1.0 } do
		table.insert(into, at(cf, x, 2.58, 0))
	end
	Kit.mark(into, "cart", 2)
end

-- A note counter on a table top: a body with a hopper, a small display and a stacker.
local function noteCounter(parent: Instance, cf: CFrame)
	local m = piece("NoteCounter", parent)
	m.PrimaryPart = trim(m, cf, 0, 0.35, 0, 1.3, 0.7, 1.1, Color3.fromRGB(206, 208, 204), M.SmoothPlastic, "Body")
	trim(m, cf * CFrame.Angles(math.rad(24), 0, 0), 0, 0.86, 0.26, 1.0, 0.06, 0.7, INK, M.SmoothPlastic, "Hopper")
	trim(m, cf, 0, 0.5, -0.56, 0.7, 0.24, 0.02, Color3.fromRGB(26, 40, 34), M.SmoothPlastic, "Display")
	trim(m, cf, 0, 0.1, -0.7, 1.0, 0.06, 0.4, INK, M.SmoothPlastic, "Stacker")
	for _, x in { -0.4, 0, 0.4 } do
		rod(m, at(cf, x, 0.26, -0.56), 0.1, 0.03, "z", DARK_STEEL, M.SmoothPlastic, "Key")
	end
end

-- The vault door's face (the leaf is LandmarkKit's steel slab, Kind "Vault"): a round boss as
-- wide as the slab with a stepped rim, a ring of bolt heads, a hub, a five-spoke hand wheel, a
-- combination dial, and two bars across the slab. All of it rides on the leaf (the door's own
-- Model: it swings with it).
local function vaultFace(door: Model)
	local leaf = door.PrimaryPart
	if not leaf then
		return
	end
	for _, c in door:GetChildren() do -- (the slab's own small wheel and strips: the boss stands where they were)
		if c:IsA("BasePart") and c ~= leaf and c.Name == "Part" then
			c:Destroy()
		end
	end
	local w, h, t = leaf.Size.X, leaf.Size.Y, leaf.Size.Z
	local f = leaf.CFrame * CFrame.new(0, 0, -t / 2) -- (the slab's face on the hall's side, -Z out)
	local dia = math.min(w - 0.1, h - 1.4)
	local function d(size: Vector3, cf: CFrame, color: Color3, name: string, shape: Enum.PartType?): Part
		local p = Parts.deco(door, size, cf, color, M.Metal, { Name = name })
		if shape then
			p.Shape = shape
		end
		return p
	end
	local function disc(z: number, dd: number, len: number, color: Color3, name: string, x: number?, y: number?): Part
		return d(
			Vector3.new(len, dd, dd),
			f * CFrame.new(x or 0, y or 0, z) * CFrame.Angles(0, math.rad(90), 0),
			color,
			name,
			Enum.PartType.Cylinder
		)
	end
	for _, y in { h / 2 - 0.4, -h / 2 + 0.4 } do
		d(Vector3.new(w - 0.3, 0.36, 0.12), f * CFrame.new(0, y, -0.06), DARK_STEEL, "CrossBar")
	end
	disc(-0.12, dia, 0.24, DARK_STEEL, "BossRim")
	disc(-0.3, dia - 0.5, 0.36, STEEL, "Boss")
	disc(-0.5, dia - 2.0, 0.2, pale(STEEL, 0.25), "BossPlate")
	disc(-0.62, dia - 2.4, 0.08, BRASS, "BossRing")
	disc(-0.66, dia - 2.7, 0.08, pale(STEEL, 0.25), "BossField")
	for i = 0, 11 do -- (the bolt heads round the rim)
		local a = math.rad(i * 30 + 15)
		local r = dia / 2 - 0.62
		disc(-0.52, 0.4, 0.14, DARK_STEEL, "BoltHead", math.cos(a) * r, math.sin(a) * r)
	end
	disc(-0.84, 1.3, 0.5, DARK_STEEL, "Hub")
	disc(-1.14, 0.5, 0.14, BRASS, "HubCap")
	local wr = (dia - 3.2) / 2 -- (the hand wheel's radius)
	for i = 0, 4 do
		local a = math.rad(i * 72 + 90)
		local tip = (f * CFrame.new(math.cos(a) * wr, math.sin(a) * wr, -1.0)).Position
		link(door, (f * CFrame.new(0, 0, -1.0)).Position, tip, 0.2, STEEL, M.Metal, "Spoke")
		Parts.deco(door, Vector3.new(0.44, 0.44, 0.44), CFrame.new(tip), BRASS, M.Metal, {
			Name = "SpokeGrip",
			Shape = Enum.PartType.Ball,
		})
	end
	for i = 0, 9 do -- (the wheel's rim, ten straight lengths)
		local a0, a1 = math.rad(i * 36), math.rad((i + 1) * 36)
		link(
			door,
			(f * CFrame.new(math.cos(a0) * wr, math.sin(a0) * wr, -1.0)).Position,
			(f * CFrame.new(math.cos(a1) * wr, math.sin(a1) * wr, -1.0)).Position,
			0.2,
			STEEL,
			M.Metal,
			"WheelRim"
		)
	end
	-- (the combination dial, off to one side, with its index mark)
	local dx, dy = dia / 2 - 1.5, 0
	disc(-0.72, 0.9, 0.2, INK, "Dial", dx, dy)
	disc(-0.84, 0.5, 0.1, pale(STEEL, 0.5), "DialKnob", dx, dy)
	d(Vector3.new(0.08, 0.2, 0.04), f * CFrame.new(dx, dy + 0.58, -0.7), BRASS, "DialIndex")
end

-- The vault door's frame on the hall's face of its wall: jambs, a head and a sill plate, and
-- the two hinge blocks. `cf` the opening's foot in the wall's face, -Z out of it.
local function vaultFrame(parent: Instance, cf: CFrame, w: number, h: number)
	local m = piece("VaultFrame", parent)
	m.PrimaryPart = trim(m, cf, 0, h + 0.35, -0.08, w + 1.6, 0.7, 0.16, DARK_STEEL, M.Metal, "Head")
	for _, sx in { -1, 1 } do
		trim(m, cf, sx * (w / 2 + 0.45), h / 2, -0.08, 0.7, h, 0.16, DARK_STEEL, M.Metal, "Jamb")
		for _, y in { 1.8, h - 1.8 } do
			rod(m, at(cf, sx * (w / 2 + 0.45), y, -0.2), 0.34, 0.12, "z", STEEL, M.Metal, "FrameBolt")
		end
	end
	trim(m, cf, 0, 0.03, -0.4, w + 1.6, 0.06, 0.9, STEEL, M.DiamondPlate, "Sill")
	trim(m, cf, 0, h + 0.86, -0.1, 2.2, 0.26, 0.06, BRASS, M.Metal, "Plate")
end

-- The building --------------------------------------------------------------------------------------------

-- The ground: the lot, the walks, the stoop.
local function grounds(b: Kit.B, W: number, FE: number, BE: number, roadEdge: number)
	local g = b.grounds
	local SW = math.min(W / 2, BX1 + 8)
	Kit.paint(b, -W / 2 + 1, FE + 1, W / 2 - 1, BZ0 - 1, M.Concrete)
	Kit.paint(b, -SW, BZ0 - 1, SW, BE - 1, M.Concrete)
	Kit.slab(b, g, -W / 2, W / 2, FE, BZ0 - 9, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, g, -14, 14, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	Kit.slab(b, g, BX0 - 4, BX1 + 4, BZ0 - 9, BZ0 - IN, 0.5, 1.5, K.Paving, M.Concrete, nil, { Name = "Sidewalk" })
	Kit.slab(b, g, -SW, BX0 - IN, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, g, BX1 + IN, SW, BZ0 - IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, g, BX0 - IN, BX1 + IN, BZ1 + IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	-- (the stoop: one broad step up to the floor, under the portico)
	Kit.slab(b, g, -15, 15, BZ0 - 6.6, BZ0 - IN, FLOOR, 2.0, STONE, M.Limestone, nil, { Name = "Stoop" })
	Kit.dbox(
		b,
		g,
		-15.1,
		15.1,
		FLOOR - 0.16,
		FLOOR + 0.02,
		BZ0 - 6.7,
		BZ0 - 6.5,
		BASE,
		M.Limestone,
		{ Name = "StoopNose" }
	)
	-- (parking either side of the way up to the door)
	local z0, z1 = FE + 1.5, math.min(FE + 11.5, BZ0 - 10)
	for _, sx in { -1, 1 } do
		for i = 0, 4 do
			local x = sx * (12 + i * 6)
			if math.abs(x) < W / 2 - 1 then
				Kit.stripe(b, g, x - 0.15, x + 0.15, z0, z1, 0.2)
			end
		end
	end
	for _, sx in { -1, 1 } do
		Kit.hedge(b, g, sx * 16.5, sx * (BX1 + 3.4), BZ0 - 3.4, BZ0 - 1.6, 2.2)
		if not OutLooks.planter(g, Kit.cf(b, sx * 16.6, 0.5, BZ0 - 7.4), 2.2, 1.8, 2.4, BASE, K.Hedge) then
			Kit.box(b, g, sx * 16.6 - 1.1, sx * 16.6 + 1.1, 0.5, 2.3, BZ0 - 8.5, BZ0 - 6.3, BASE, M.Concrete, {
				Name = "PlanterBox",
			})
		end
	end
end

-- The floors, the outside walls, the roof and the front.
local function shell(b: Kit.B)
	local sh = b.shell
	Kit.box(b, sh, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	Kit.box(b, sh, BX0 - IN, BX1 + IN, FLOOR - 0.2, FLOOR, BZ0 - IN, PART_Z, MARBLE, M.Marble, { Name = "Floor" })
	Kit.box(
		b,
		sh,
		BX0 - IN,
		BX1 + IN,
		FLOOR - 0.2,
		FLOOR,
		PART_Z,
		BZ1 + IN,
		Color3.fromRGB(150, 148, 144),
		M.Concrete,
		{
			Name = "Floor",
		}
	)
	b.model.PrimaryPart = sh:FindFirstChild("Foundation") :: BasePart
	local function tall(c: number): Kit.Op
		return { c = c, w = 5, kind = "window", bottom = 1.8, top = 10.6 }
	end
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, STONE, M.Limestone, PLASTER, {
		front = {
			tall(-18),
			tall(-9),
			{
				c = 0,
				w = 5,
				kind = "door",
				style = "glass",
				doorKind = "Front",
				key = Kit.KEY,
				label = "Front door",
				top = 8.4,
			},
			tall(9),
			tall(18),
		},
		back = {
			{
				c = 21,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = Color3.fromRGB(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
		left = {
			{ c = 4, w = 5, kind = "window", bottom = 1.8, top = 10.6 },
		},
		right = {
			{ c = 4, w = 5, kind = "window", bottom = 1.8, top = 10.6 },
		},
	})
	-- The roof, its parapet, a cornice round it and a dark plinth round the foot of the walls.
	local roofY = FLOOR + H + 0.8
	Kit.box(
		b,
		sh,
		BX0 - IN,
		BX1 + IN,
		FLOOR + H,
		roofY,
		BZ0 - IN,
		BZ1 + IN,
		Color3.fromRGB(236, 234, 230),
		M.SmoothPlastic,
		{
			Name = "Roof",
		}
	)
	for _, r in
		{
			{ BX0 - IN, BX1 + IN, BZ0 - IN, BZ0 },
			{ BX0 - IN, BX1 + IN, BZ1, BZ1 + IN },
			{ BX0 - IN, BX0, BZ0, BZ1 },
			{ BX1, BX1 + IN, BZ0, BZ1 },
		}
	do
		Kit.dbox(b, sh, r[1], r[2], roofY, roofY + 2.4, r[3], r[4], STONE, M.Limestone, { Name = "Parapet" })
	end
	for _, r in
		{
			{ BX0 - IN - 0.5, BX1 + IN + 0.5, BZ0 - IN - 0.5, BZ0 - IN },
			{ BX0 - IN - 0.5, BX1 + IN + 0.5, BZ1 + IN, BZ1 + IN + 0.5 },
			{ BX0 - IN - 0.5, BX0 - IN, BZ0 - IN, BZ1 + IN },
			{ BX1 + IN, BX1 + IN + 0.5, BZ0 - IN, BZ1 + IN },
		}
	do
		Kit.dbox(b, sh, r[1], r[2], roofY - 0.5, roofY + 0.3, r[3], r[4], STONE, M.Limestone, { Name = "Cornice" })
		Kit.dbox(b, sh, r[1] + 0.2, r[2] - 0.2, roofY - 0.9, roofY - 0.5, r[3] + 0.2, r[4] - 0.2, STONE, M.Limestone, {
			Name = "CorniceBed",
		})
		Kit.dbox(b, sh, r[1] + 0.3, r[2] - 0.3, 0.2, FLOOR + 1.0, r[3] + 0.3, r[4] - 0.3, BASE, M.Limestone, {
			Name = "Plinth",
		})
	end
	if not OutLooks.condenser(sh, Kit.cf(b, -12, roofY, 22), 6, 5, 2.76) then
		Kit.dbox(b, sh, -15, -9, roofY, roofY + 3, 19.5, 24.5, Color3.fromRGB(150, 152, 150), M.Metal)
	end
	OutLooks.roofVent(sh, Kit.cf(b, 16, roofY, 22), 1.4, 1.6)
	-- Pilasters on the front between the windows and at its ends, and on the corners of the sides.
	for _, x in { -24.6, -13.5, 13.5, 24.6 } do
		pilaster(sh, Kit.cf(b, x, FLOOR, BZ0 - IN), 2.0, H - 0.2)
	end
	for _, sx in { -1, 1 } do
		for _, z in { BZ0 + 1.4, BZ1 - 1.4 } do
			pilaster(sh, Kit.cf(b, sx * (BX1 + IN), FLOOR, z, -sx * math.pi / 2), 2.0, H - 0.2)
		end
	end
	nightDeposit(sh, Kit.cf(b, -4.6, FLOOR + 4.2, BZ0 - IN))

	-- The portico: four columns on the stoop, the entablature they carry, the pediment over it.
	local colH = 12.4
	for _, x in { -12, -4.4, 4.4, 12 } do
		column(sh, Kit.cf(b, x, FLOOR, BZ0 - 5.2), colH, 1.9)
	end
	local e0 = FLOOR + colH -- (the entablature's foot)
	Kit.box(b, sh, -14, 14, e0, e0 + 0.9, BZ0 - 6.4, BZ0 - IN, STONE, M.Limestone, { Name = "Architrave" })
	Kit.box(b, sh, -13.8, 13.8, e0 + 0.9, e0 + 2.7, BZ0 - 6.2, BZ0 - IN, STONE, M.Limestone, { Name = "Frieze" })
	Kit.dbox(b, sh, -14.3, 14.3, e0 + 0.8, e0 + 1.0, BZ0 - 6.6, BZ0 - 6.2, STONE, M.Limestone, { Name = "Fillet" })
	Kit.box(
		b,
		sh,
		-14.8,
		14.8,
		e0 + 2.7,
		e0 + 3.3,
		BZ0 - 7.0,
		BZ0 - IN,
		STONE,
		M.Limestone,
		{ Name = "PorticoCornice" }
	)
	for i = 0, 13 do -- (the dentils under the cornice)
		local x = -13 + i * 2
		Kit.dbox(
			b,
			sh,
			x - 0.3,
			x + 0.3,
			e0 + 2.3,
			e0 + 2.7,
			BZ0 - 6.5,
			BZ0 - 6.2,
			STONE,
			M.Limestone,
			{ Name = "Dentil" }
		)
	end
	-- (the pediment: two wedges rising to the middle, a sunk field on its face, a cap on the peak)
	local pedH, pedD = 4.2, 6.6
	for _, sx in { -1, 1 } do
		Parts.wedge(
			sh,
			Vector3.new(pedD, pedH, 14.8),
			Kit.cf(b, sx * 7.4, e0 + 3.3 + pedH / 2, BZ0 - IN - pedD / 2, -sx * math.pi / 2),
			STONE,
			M.Limestone,
			{ Name = "Pediment" }
		)
		Parts.wedge(
			sh,
			Vector3.new(0.1, pedH - 1.3, 10.2),
			Kit.cf(b, sx * 5.1, e0 + 3.7 + (pedH - 1.3) / 2, BZ0 - IN - pedD - 0.03, -sx * math.pi / 2),
			dark(STONE, 0.1),
			M.Limestone,
			{ Name = "PedimentField", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
	Kit.dbox(
		b,
		sh,
		-0.7,
		0.7,
		e0 + 3.3 + pedH - 0.5,
		e0 + 3.3 + pedH + 0.5,
		BZ0 - IN - pedD - 0.1,
		BZ0 - IN,
		STONE,
		M.Limestone,
		{
			Name = "PedimentCap",
		}
	)
	-- (the sign on the frieze: the plain word, gilt on a dark panel, lit; a brass frame round it)
	local sign = Kit.dbox(
		b,
		sh,
		-6,
		6,
		e0 + 1.05,
		e0 + 2.55,
		BZ0 - 6.34,
		BZ0 - 6.2,
		Color3.fromRGB(34, 44, 40),
		M.SmoothPlastic,
		{
			Name = "BankSign",
		}
	)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = sign
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = "B A N K"
	label.TextScaled = true
	label.Font = Enum.Font.Bodoni
	label.TextColor3 = Color3.fromRGB(226, 196, 120)
	label.Parent = gui
	for _, r in
		{ { -6.1, 6.1, 2.55, 2.65 }, { -6.1, 6.1, 0.95, 1.05 }, { -6.1, -6, 1.05, 2.55 }, { 6, 6.1, 1.05, 2.55 } }
	do
		Kit.dbox(b, sh, r[1], r[2], e0 + r[3], e0 + r[4], BZ0 - 6.38, BZ0 - 6.2, BRASS, M.Metal, { Name = "SignFrame" })
	end
	-- (two lamps under the portico, either side of the door)
	for _, x in { -8, 8 } do
		Kit.spot(b, sh, Vector3.new(x, e0 - 0.1, BZ0 - 3), Vector3.new(x, 0, BZ0 - 4.4), 24, 120, 1.2, {
			head = Vector3.new(1.0, 1.0, 0.2),
			color = Color3.fromRGB(255, 232, 204),
			headColor = GLOW,
		})
	end
end

-- The inside walls and the vault door. Returns nothing: the doors are the house's.
local function walls(b: Kit.B)
	Kit.wall(b, {
		a = V(BX0 + IN, PART_Z),
		b = V(OFFICE_X - VW, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = PLASTER,
		ops = {
			{
				c = -17,
				w = 4.2,
				kind = "door",
				label = "Manager's office",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = WOOD,
			},
		},
	})
	local vault = Kit.wall(b, {
		a = V(OFFICE_X - VW, PART_Z),
		b = V(VAULT_X + VW, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		t = VW * 2,
		color = Color3.fromRGB(176, 172, 164),
		mat = M.Concrete,
		ops = {
			{
				c = VAULT_DOOR,
				w = 6,
				kind = "door",
				style = "steel",
				doorKind = "Vault",
				key = Kit.KEY_VAULT,
				label = "Vault door",
				swing = -1,
				inside = 1, -- (the vault, behind the wall)
				top = 8.6,
				thick = 0.9,
			},
		},
	})
	for _, door in vault do
		vaultFace(door)
	end
	vaultFrame(b.shell, Kit.cf(b, VAULT_DOOR, FLOOR, PART_Z - VW), 6, 8.6)
	Kit.wall(b, {
		a = V(VAULT_X + VW, PART_Z),
		b = V(BX1 - IN, PART_Z),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = PLASTER,
		ops = {
			{ c = 18, w = 4.2, kind = "door", label = "Staff only", key = Kit.KEY, swing = 1, inside = 1, leaf = WOOD },
		},
	})
	for _, x in { OFFICE_X, VAULT_X } do
		Kit.wall(b, {
			a = V(x, PART_Z + VW),
			b = V(x, BZ1 - IN),
			y0 = FLOOR,
			h = H,
			floor = 0,
			t = VW * 2,
			color = Color3.fromRGB(176, 172, 164),
			mat = M.Concrete,
		})
	end
	-- The teller line's end wall and the staff gate in it (the tellers' side is west of it).
	Kit.wall(b, {
		a = V(GATE_X, TELLER_Z - 0.9),
		b = V(GATE_X, PART_Z - IW),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = PLASTER,
		ops = {
			{
				c = 10.4,
				w = 4,
				kind = "door",
				label = "Staff gate",
				key = Kit.KEY,
				swing = 1,
				inside = -1,
				leaf = WOOD,
			},
		},
	})
end

-- The teller line: the counter, the glass over it, the wickets, the tellers' places.
local function tellers(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local x0, x1 = BX0 + IN, GATE_X - IW
	local n = 3
	local len = (x1 - x0) / n
	local look = { color = WOOD, material = M.Wood, top = MARBLE, topMaterial = M.Marble, inlay = BRASS }
	for i = 0, n - 1 do
		local cx = x0 + (i + 0.5) * len
		if not ShopLooks.counter(inner, Kit.cf(b, cx, FLOOR, TELLER_Z), len, 1.8, 3.6, look) then
			Kit.box(
				b,
				inner,
				cx - len / 2,
				cx + len / 2,
				FLOOR,
				FLOOR + 3.4,
				TELLER_Z - 0.9,
				TELLER_Z + 0.9,
				WOOD,
				M.Wood,
				{
					Name = "Counter",
				}
			)
			Kit.box(
				b,
				inner,
				cx - len / 2,
				cx + len / 2,
				FLOOR + 3.4,
				FLOOR + 3.6,
				TELLER_Z - 0.95,
				TELLER_Z + 0.95,
				MARBLE,
				M.Marble,
				{
					Name = "CounterTop",
				}
			)
		end
	end
	-- The screen: a pane a wicket between brass posts, a rail along its head, a bulkhead above.
	local top = FLOOR + 9
	local posts = { x0 }
	for i = 1, #WICKETS - 1 do
		table.insert(posts, (WICKETS[i] + WICKETS[i + 1]) / 2)
	end
	table.insert(posts, x1)
	local screen = piece("TellerScreen", inner)
	for i, x in posts do
		local post =
			Kit.box(b, screen, x - 0.14, x + 0.14, FLOOR + 3.6, top, TELLER_Z - 0.14, TELLER_Z + 0.14, BRASS, M.Metal, {
				Name = "ScreenPost",
			})
		screen.PrimaryPart = screen.PrimaryPart or post
		if i < #posts then
			local nx = posts[i + 1]
			-- (a slot under each pane for the notes, a brass tray through it)
			Kit.box(
				b,
				inner,
				x + 0.14,
				nx - 0.14,
				FLOOR + 3.95,
				top,
				TELLER_Z - 0.06,
				TELLER_Z + 0.06,
				C.Glass,
				M.Glass,
				{
					Name = "TellerGlass",
					Transparency = 0.7,
					CastShadow = false,
				}
			)
			local mid = (x + nx) / 2
			Kit.dbox(
				b,
				screen,
				mid - 0.9,
				mid + 0.9,
				FLOOR + 3.6,
				FLOOR + 3.66,
				TELLER_Z - 0.5,
				TELLER_Z + 0.5,
				BRASS,
				M.Metal,
				{
					Name = "PassTray",
				}
			)
			Kit.dbox(
				b,
				screen,
				x + 0.14,
				nx - 0.14,
				FLOOR + 3.9,
				FLOOR + 4.0,
				TELLER_Z - 0.1,
				TELLER_Z + 0.1,
				BRASS,
				M.Metal,
				{
					Name = "SlotRail",
				}
			)
		end
	end
	Kit.box(
		b,
		inner,
		x0,
		x1,
		top,
		FLOOR + H,
		TELLER_Z - 0.25,
		TELLER_Z + 0.25,
		PLASTER,
		M.SmoothPlastic,
		{ Name = "Bulkhead" }
	)
	Kit.dbox(
		b,
		inner,
		x0,
		x1,
		top - 0.12,
		top + 0.16,
		TELLER_Z - 0.3,
		TELLER_Z + 0.3,
		BRASS,
		M.Metal,
		{ Name = "ScreenHead" }
	)
	for _, x in WICKETS do
		tellerPlace(inner, Kit.cf(b, x, FLOOR, TELLER_Z + 1.66), loot)
	end
	wallClock(inner, Kit.cf(b, (x0 + x1) / 2, FLOOR + 11.4, TELLER_Z - 0.25), 2.6)
	for _, x in { -18, -2 } do
		Kit.ceiling(
			b,
			inner,
			x,
			FLOOR + H,
			TELLER_Z + 4.2,
			20,
			{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.9 }
		)
	end
	return loot
end

-- The banking hall in front of the teller line, and the managers' side east of it.
local function hall(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	-- (the floor's border: a band of dark marble a stud in from the walls, and the door's mat)
	for _, r in
		{
			{ BX0 + 1.4, BX1 - 1.4, BZ0 + 1.4, BZ0 + 1.8 },
			{ BX0 + 1.4, GATE_X - 1.4, TELLER_Z - 2.4, TELLER_Z - 2.0 },
			{ BX0 + 1.4, BX0 + 1.8, BZ0 + 1.8, TELLER_Z - 2.4 },
			{ BX1 - 1.8, BX1 - 1.4, BZ0 + 1.8, PART_Z - 1.4 },
		}
	do
		Kit.dbox(b, inner, r[1], r[2], FLOOR, FLOOR + 0.02, r[3], r[4], INLAY, M.Marble, { Name = "FloorBand" })
	end
	if
		not LandmarkLooks.seats(
			inner,
			Kit.cf(b, BX0 + IN + 0.8, FLOOR, 0.6, -math.pi / 2),
			7,
			Color3.fromRGB(58, 76, 68)
		)
	then
		Kit.box(
			b,
			inner,
			BX0 + IN + 0.3,
			BX0 + IN + 1.6,
			FLOOR + 1.3,
			FLOOR + 1.7,
			-2.9,
			4.1,
			Color3.fromRGB(58, 76, 68),
			M.SmoothPlastic,
			{
				Name = "Seats",
			}
		)
	end
	for _, p in { { BX0 + 2.0, BZ0 + 2.0 }, { BX1 - 2.0, BZ0 + 2.0 }, { GATE_X + 1.6, PART_Z - 1.6 } } do
		LandmarkLooks.planter(inner, Kit.cf(b, p[1], FLOOR, p[2]), {
			pot = Color3.fromRGB(70, 60, 54),
			leaf = Color3.fromRGB(52, 92, 58),
		})
	end
	Kit.dbox(
		b,
		inner,
		-3.4,
		3.4,
		FLOOR,
		FLOOR + 0.05,
		BZ0 + IN,
		BZ0 + 4.4,
		Color3.fromRGB(44, 36, 34),
		M.Fabric,
		{ Name = "DoorMat" }
	)
	queueRail(b, inner, V(-21, 2.4), V(-5, 2.4), 5)
	queueRail(b, inner, V(-21, -0.4), V(-5, -0.4), 5)
	writingDesk(inner, Kit.cf(b, -12, FLOOR, -4.0))
	-- The managers' side: a balustrade off the hall, two desks, cabinets on the east wall.
	balustrade(b, inner, V(GATE_X + 1.6, BZ0 + 1.2), V(GATE_X + 1.6, 1.2))
	for _, x in { 13.6, 21 } do
		local deskZ = 6.2
		local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, x, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
		if desk then
			local top = Kit.topOf(desk) - b.frame.Position.Y
			table.insert(loot, Kit.cf(b, x - 1.1, top, deskZ + 0.9))
			table.insert(loot, Kit.cf(b, x + 1.1, top, deskZ + 0.9))
			Kit.mark(loot, "desk", 2)
		else
			Kit.add(loot, Kit.piece(b, inner, "desk", x, FLOOR, deskZ, 0).loot)
		end
	end
	Kit.piece(b, inner, "filing", BX1 - IN - 0.9, FLOOR, 10.4, math.pi / 2, { w = 2, d = 1.6, h = 4.6 })
	Kit.piece(b, inner, "filing", BX1 - IN - 0.9, FLOOR, 12.5, math.pi / 2, { w = 2, d = 1.6, h = 4.6 })
	for _, x in { -18, -6, 6, 18 } do
		for _, z in { -2.4, 2.6 } do
			Kit.ceiling(b, inner, x, FLOOR + H, z, 26, {
				panel = Vector3.new(1.8, 0.15, 1.8),
				color = Color3.fromRGB(255, 240, 216),
				brightness = 1.1,
			})
		end
	end
	Kit.ceiling(
		b,
		inner,
		17,
		FLOOR + H,
		9.5,
		22,
		{ panel = Vector3.new(1.8, 0.15, 1.8), color = Color3.fromRGB(255, 240, 216) }
	)
	return loot
end

-- The manager's office: a desk, the CCTV, cabinets, a safe.
local function office(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local backIn = BZ1 - IN
	local deskZ = backIn - 1.9
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, -19.5, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(loot, Kit.cf(b, -20.6, top, deskZ + 0.9))
		table.insert(loot, Kit.cf(b, -18.4, top, deskZ + 0.9))
		Kit.mark(loot, "desk", 2)
	else
		Kit.add(loot, Kit.piece(b, inner, "desk", -19.5, FLOOR, deskZ, 0).loot)
	end
	Kit.safe(b, inner, OFFICE_X - VW - 1.9, FLOOR, backIn - 1.5, 0)
	local cx = BX0 + IN
	if not ShopLooks.cctv(inner, Kit.cf(b, cx + 1.1, FLOOR, 19.5, -math.pi / 2), 3, { -0.7, 0.9 }, WOOD) then
		Kit.box(b, inner, cx, cx + 2.2, FLOOR + 2.5, FLOOR + 2.7, 18, 21, WOOD, M.Wood, { Name = "MonitorDesk" })
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 18.2, 18.6, WOOD, M.Wood, { Name = "MonitorDesk" })
		Kit.box(b, inner, cx, cx + 2, FLOOR, FLOOR + 2.5, 20.4, 20.8, WOOD, M.Wood, { Name = "MonitorDesk" })
	end
	for _, x in { -23.4, -11.6 } do
		Kit.piece(b, inner, "filing", x, FLOOR, PART_Z + IW + 0.8, math.pi, { w = 2, d = 1.6, h = 4.6 })
		table.insert(loot, Kit.cf(b, x, FLOOR + 4.6, PART_Z + IW + 0.8))
	end
	Kit.ceiling(b, inner, -17, FLOOR + H, 22, 18, { panel = Vector3.new(3, 0.15, 1.4), brightness = 1.0 })
	return loot
end

-- The vault: the boxes down both sides, the table, the cart, the shelves, two safes.
local function vault(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local backIn = BZ1 - IN
	local x0, x1 = OFFICE_X + VW, VAULT_X - VW
	Kit.dbox(b, inner, x0, x1, FLOOR, FLOOR + 0.04, PART_Z + VW, backIn, STEEL, M.DiamondPlate, { Name = "VaultFloor" })
	for _, z in { 17.9, 23.3 } do
		depositBoxes(inner, Kit.cf(b, x0 + 0.7, FLOOR, z, -math.pi / 2), 5.2, 9, 6, 6, loot)
		depositBoxes(inner, Kit.cf(b, x1 - 0.7, FLOOR, z, math.pi / 2), 5.2, 9, 6, 6, loot)
	end
	local tableCf = Kit.cf(b, 1, FLOOR, 20.4)
	if not LandmarkLooks.table(inner, tableCf, 5, 2.4, { color = Color3.fromRGB(60, 62, 66), h = 3, metal = true }) then
		Kit.box(b, inner, -1.5, 3.5, FLOOR + 2.8, FLOOR + 3, 19.2, 21.6, Color3.fromRGB(60, 62, 66), M.Metal, {
			Name = "VaultTable",
		})
	end
	Kit.grid(Kit.cf(b, 1, FLOOR + 3.04, 20.4), 4, 1.4, 3, 2, loot, b.rng)
	Kit.mark(loot, "table", 6)
	cashCart(inner, Kit.cf(b, 1, FLOOR, 24.6), loot)
	strongShelves(inner, Kit.cf(b, 1, FLOOR, backIn - 1.0), 6, loot, true)
	Kit.safe(b, inner, x0 + 2.1, FLOOR, backIn - 1.7, 0, 1.15)
	Kit.safe(b, inner, x1 - 2.1, FLOOR, backIn - 1.7, 0, 1.15)
	for _, z in { 18.5, 25.5 } do
		Kit.ceiling(
			b,
			inner,
			1,
			FLOOR + H,
			z,
			20,
			{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 1.0 }
		)
	end
	return loot
end

-- The counting room: the table and its note counter, shelves, a bench by the back door.
local function counting(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local x0 = VAULT_X + VW
	local tableCf = Kit.cf(b, 15.4, FLOOR, 22)
	if not LandmarkLooks.table(inner, tableCf, 6, 2.6, { color = Color3.fromRGB(60, 62, 66), h = 3, metal = true }) then
		Kit.box(b, inner, 12.4, 18.4, FLOOR + 2.8, FLOOR + 3, 20.7, 23.3, Color3.fromRGB(60, 62, 66), M.Metal, {
			Name = "CountingTable",
		})
	end
	noteCounter(inner, Kit.cf(b, 17.4, FLOOR + 3.02, 22, math.pi))
	Kit.grid(Kit.cf(b, 14.6, FLOOR + 3.04, 22), 3.4, 1.4, 3, 1, loot, b.rng)
	Kit.mark(loot, "table", 3)
	strongShelves(inner, Kit.cf(b, BX1 - IN - 1.0, FLOOR, 19.5, math.pi / 2), 6, loot, false)
	Kit.piece(b, inner, "bench", x0 + 0.9, FLOOR, 25.5, -math.pi / 2, { w = 5, d = 1.6, h = 1.6 })
	Kit.ceiling(
		b,
		inner,
		18,
		FLOOR + H,
		22,
		18,
		{ panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.95 }
	)
	return loot
end

-- The fittings, for the compound's builder (Neighborhood/BankCompound).
Bank.fittings = {
	column = column,
	pilaster = pilaster,
	nightDeposit = nightDeposit,
	queueRail = queueRail,
	writingDesk = writingDesk,
	balustrade = balustrade,
	wallClock = wallClock,
	tellerPlace = tellerPlace,
	depositBoxes = depositBoxes,
	strongShelves = strongShelves,
	cashCart = cashCart,
	noteCounter = noteCounter,
	vaultFace = vaultFace,
	vaultFrame = vaultFrame,
}

function Bank.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	-- (The big plot: the compound. Layout hands out the small one with BANK_COMPOUND off, and
	-- in a town where the big one found no site.)
	if W >= BankCompound.MIN.X and D >= BankCompound.MIN.Y then
		return BankCompound.build(parent, plot, Bank.fittings)
	end
	local b = Kit.new(parent, plot, {
		id = "Bank",
		name = "the bank",
		kind = "Bank",
		tier = 4,
		floors = 1,
		seed = 9241,
		trim = Color3.fromRGB(214, 208, 196),
	})
	local house = b.house
	-- Anchor the building to the back of the plot (a deeper plot gets a longer lot).
	local oz = D / 2 - (BZ1 + 6)
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)

	grounds(b, W, FE, BE, roadEdge)
	shell(b)
	walls(b)
	Kit.room(b, "teller line", 0, tellers(b))
	Kit.room(b, "banking hall", 0, hall(b))
	Kit.room(b, "back office", 0, office(b))
	Kit.room(b, "vault", 0, vault(b))
	Kit.room(b, "counting room", 0, counting(b))

	-- Inside boxes: the hall (the tellers' side with it), the office, the vault, the counting room.
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, FLOOR + H, BZ0 + IN, PART_Z - IW, 0)
	Kit.inside(b, BX0 + IN, OFFICE_X - VW, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)
	Kit.inside(b, OFFICE_X + VW, VAULT_X - VW, FLOOR, FLOOR + H, PART_Z + VW, BZ1 - IN, 0)
	Kit.inside(b, VAULT_X + VW, BX1 - IN, FLOOR, FLOOR + H, PART_Z + IW, BZ1 - IN, 0)

	-- Outside lights: two lot poles, wall packs on the sides and over the back door; a dumpster.
	local g, sh = b.grounds, b.shell
	for _, x in { -(W / 2 - 6), W / 2 - 6 } do
		Kit.lampPost(b, g, x, FE + 5, 16, Vector3.new(0, 0, 1), 46, 1.8, { angle = 130 })
	end
	Kit.wallPack(b, sh, Vector3.new(BX0 - IN - 0.4, FLOOR + 9, 18), Vector3.new(-1, 0, 0), 30, 1.3)
	Kit.wallPack(b, sh, Vector3.new(BX1 + IN + 0.4, FLOOR + 9, 18), Vector3.new(1, 0, 0), 30, 1.3)
	Kit.wallPack(b, sh, Vector3.new(21, FLOOR + 8.6, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
	local green = Color3.fromRGB(52, 60, 78)
	if not OutLooks.dumpster(g, Kit.cf(b, 5, 0.2, BZ1 + IN + 1.4), 6, 2.4, 4.2, green, true) then
		Kit.box(b, g, 2, 8, 0.2, 4.4, BZ1 + IN + 0.2, BZ1 + IN + 2.6, green, M.Metal, { Name = "Dumpster" })
	end

	-- Cameras: the hall from both front corners, the tellers' side, the office, the vault, the
	-- counting room, the lot and the back door.
	Kit.camera(b, Vector3.new(BX0 + 1.6, FLOOR + 12.4, BZ0 + 1.6), Vector3.new(-6, FLOOR, 2), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.6, FLOOR + 12.4, BZ0 + 1.6), Vector3.new(8, FLOOR, 2), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(BX0 + 1.6, FLOOR + 12, PART_Z - 1.4), Vector3.new(-6, FLOOR, 9.5), Vector3.new(1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(BX0 + 1.6, FLOOR + 12, PART_Z + 1.4),
		Vector3.new(-16, FLOOR, BZ1 - 3),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(
		b,
		Vector3.new(OFFICE_X + VW + 1.2, FLOOR + 12, PART_Z + VW + 1.2),
		Vector3.new(2, FLOOR, BZ1 - 4),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(
		b,
		Vector3.new(BX1 - 1.6, FLOOR + 12, PART_Z + 1.4),
		Vector3.new(16, FLOOR, BZ1 - 3),
		Vector3.new(0, 0, 1)
	)
	Kit.camera(b, Vector3.new(-20, FLOOR + 11, BZ0 - 1.4), Vector3.new(0, 0, FE + 8), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(16, FLOOR + 10, BZ1 + 1.4), Vector3.new(21, 0, BZ1 + 10), Vector3.new(0, 0, 1))

	-- Guards: one round the hall, one on the managers' side, one round the building.
	Kit.route(b, FLOOR, { { -21, -1.7 }, { 5.6, -1.7 }, { 5.6, 3.8 }, { -21, 3.8 } })
	Kit.route(b, FLOOR, { { 10.6, -3.6 }, { 24.2, -3.6 }, { 24.2, 1.6 }, { 10.6, 1.6 } })
	local ox = math.min(W / 2 - 4, BX1 + 7)
	Kit.route(b, 0.2, { { -ox, FE + 8 }, { ox, FE + 8 }, { ox, BZ1 + 4.2 }, { -ox, BZ1 + 4.2 } })

	-- Corners (somewhere to cower), the front (cops, the alarm box), the leash (the plot).
	for _, p in
		{
			{ BX0 + 1.4, BZ0 + 1.4 },
			{ BX1 - 1.4, BZ0 + 1.4 },
			{ BX0 + 1.4, PART_Z - 1.4 },
			{ BX0 + 1.4, BZ1 - 1.4 },
			{ BX1 - 1.4, BZ1 - 1.4 },
			{ BX1 - 1.4, PART_Z - 1.4 },
		}
	do
		Kit.corner(b, p[1], FLOOR, p[2])
	end
	-- (Where `night career bank <word>` stands the tester: Career/ShopAlarm's debug.)
	house.stand = {
		go = Kit.facing(b, 0, FLOOR + 3, BZ0 - 12, 0, BZ0),
		door = Kit.facing(b, 0, FLOOR + 3, BZ0 - 3, 0, BZ0),
		hall = Kit.facing(b, 2, FLOOR + 3, BZ0 + 4, -8, TELLER_Z),
		tellers = Kit.facing(b, -8, FLOOR + 3, TELLER_Z + 5, -8, TELLER_Z),
		vaultdoor = Kit.facing(b, VAULT_DOOR, FLOOR + 3, TELLER_Z + 2.4, VAULT_DOOR, PART_Z),
		vault = Kit.facing(b, 1, FLOOR + 3, PART_Z + 3, 1, BZ1),
		office = Kit.facing(b, -17, FLOOR + 3, PART_Z + 4, -17, BZ1),
		counting = Kit.facing(b, 18, FLOOR + 3, PART_Z + 3, 18, BZ1),
		back = Kit.facing(b, 21, 3.2, BZ1 + 6, 21, BZ1),
	}
	house.front = Kit.facing(b, 0, FLOOR, BZ0 - 4, 0, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return Bank
