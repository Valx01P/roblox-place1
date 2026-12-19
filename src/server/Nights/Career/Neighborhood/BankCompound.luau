-- ModuleScript → Server.Nights.Career.Neighborhood.BankCompound
-- The bank in its compound (2026-12-18, the owner: "i think the bank should have some kind of
-- wall perimater around it, like a larger land it's covering with the concrete floor and then
-- wall surrounding or something cool ... the bank should also be a bit bigger since there will
-- be guards inside"). Neighborhood/Bank builds this when its plot is the big one
-- (Layout.BANK_COMPOUND; MIN below), with its own fittings handed over (`F`: Bank.fittings).
--   • The plot (132 × 112 at the least): paved in concrete slabs with joints and drains, inside
--     a wall 8.5 high: a panel between stone piers every 13 studs or so, a coping, a steel
--     railing of spear-headed pickets on it. The gateway in the middle of the front, 20 wide,
--     between two tall piers with lanterns: the sliding gate's two leaves stand run back along
--     the wall, the barrier is up, so a car drives in. A guard's hut beside it, a locked side
--     gate for people on foot, bollards before the portico, two flagpoles, planted beds, a
--     staff car park down the west side, an armoured van's bay by the service door's dock on
--     the east, floodlights on the building (lit lenses; the real lamps are four posts in the
--     corners, the gate's lanterns and the wall packs), cameras on the wall.
--   • The building (68 × 52): a tall banking hall across the front, 22 to its ceiling, behind a
--     portico of six columns; a gallery along the back of the hall, up a flight by each side
--     wall, over the teller line and its colonnade; behind them a lower block: the manager's
--     office, the security room (the screens), the strongroom's lobby with the vault behind it,
--     the counting room with the back door and the service door.
--   • Everything the bank had is here: the doors and their keys, the vault door (Kind "Vault",
--     Key_CareerVault), the safes, the rooms' loot by the same names and marks (Career/LootPlaces'
--     RULES.Bank; new: "gallery", "security room", "guard hut"), the alarm box's wall beside the
--     front door, `night career bank <word>`'s stops (and gate, yard, bay, lobby, security,
--     gallery).
--   • Guards (Career/Guards, kind "Bank"): six loops: two round the yard, the gate, and last,
--     indoors, the hall, the corridor under the gallery and the strongroom's lobby.
-- Built to break (Career/Demolish): the wall a panel at a time, the outside walls in lengths of
-- 14 studs or less, the roofs and the gallery in slabs no longer than 18.
-- Plot frame (LandmarkKit): local -Z faces the street; the building keeps 14 studs behind it.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local ShopLooks = require(script.Parent.ShopLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local BankLooks = require(script.Parent.BankLooks)

local Compound = {}

-- The plot this needs (a smaller one gets the bank as it was: Neighborhood/Bank).
Compound.MIN = Vector2.new(130, 110)

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0 -- the hall's floor above the ground
local TALL = 22 -- the hall: floor to ceiling
local LOW = 12 -- the rooms behind it, and the gallery's floor above the hall's
local F2 = FLOOR + LOW -- the gallery's floor
local X0, X1 = -34, 34 -- outside walls' centre lines
local Z0, ZP, Z1 = -12, 16, 40 -- the front wall, the hall's back wall, the back wall
local GAL_Z = 6 -- the gallery's front edge
local TELLER_Z = 8.4 -- the teller counter's middle line
local TX = 13.25 -- the teller line's end walls, either side
local OFFICE_X = -19 -- the office west of this wall, the security room east of it
local VX = 11 -- the lobby and the vault between these, either side
local VAULT_Z = 24 -- the lobby in front of this wall, the vault behind it
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local VW = 0.7 -- half a vault wall
local WICKETS = { -9.75, -3.25, 3.25, 9.75 } -- the tellers' places, along the counter
local GATE = 10 -- the gateway is x -10..10
local PIER = 2.4 -- a wall pier, square
local BACK = 14 -- the plot's back edge behind the back wall

local STONE = Color3.fromRGB(204, 198, 184)
local BASE = Color3.fromRGB(150, 146, 138)
local PLASTER = Color3.fromRGB(232, 226, 212)
local MARBLE = Color3.fromRGB(226, 222, 214)
local INLAY = Color3.fromRGB(46, 72, 62)
local WOOD = Color3.fromRGB(86, 52, 38)
local BRASS = Color3.fromRGB(186, 156, 92)
local STEEL = Color3.fromRGB(150, 154, 158)
local GLOW = Color3.fromRGB(255, 238, 212)
local WARM = Color3.fromRGB(255, 240, 216)
local VAULT_WALL = Color3.fromRGB(176, 172, 164)
local YELLOW = Color3.fromRGB(226, 186, 52)

-- The plot's edges and the wall's lines, building-local.
type G = { W: number, XE: number, FE: number, BE: number, WX: number, WZ0: number, WZ1: number, roadEdge: number }

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- An outside wall from `a` to `c` built in lengths that meet at `joints` (along it), so a blast
-- takes a length and not the wall. (Kit.wall runs an X wall's skin half a wall past each end and
-- stops its inner face half a wall short, for the corners: at a joint the lengths are drawn in
-- by that much and a strip of the inner face is laid across it.)
local function extWall(
	b: Kit.B,
	a: Vector2,
	c: Vector2,
	out: number,
	y0: number,
	h: number,
	floor: number,
	joints: { number },
	ops: { Kit.Op }?
)
	local alongX = math.abs(a.Y - c.Y) < 1e-3
	local line = if alongX then a.Y else a.X
	local s0 = if alongX then math.min(a.X, c.X) else math.min(a.Y, c.Y)
	local s1 = if alongX then math.max(a.X, c.X) else math.max(a.Y, c.Y)
	local cuts = { s0 }
	for _, j in joints do
		table.insert(cuts, j)
	end
	table.insert(cuts, s1)
	for i = 1, #cuts - 1 do
		local p, q = cuts[i], cuts[i + 1]
		local lo, hi = p, q
		if alongX then
			lo = if i > 1 then p + IN else p
			hi = if i < #cuts - 1 then q - IN else q
		end
		local mine: { Kit.Op } = {}
		for _, op in ops or {} do
			if op.c > p and op.c < q then
				table.insert(mine, op)
			end
		end
		Kit.wall(b, {
			a = if alongX then V(lo, line) else V(line, lo),
			b = if alongX then V(hi, line) else V(line, hi),
			y0 = y0,
			h = h,
			floor = floor,
			ext = true,
			out = out,
			color = STONE,
			mat = M.Limestone,
			inColor = PLASTER,
			ops = mine,
		})
		if alongX and i > 1 then
			Kit.box(b, b.shell, p - 2 * IN, p + 2 * IN, y0, y0 + h, line - out * IN, line, PLASTER, M.SmoothPlastic, {
				Name = "Wall",
			})
		end
	end
end

-- A flat deck over x0..x1 × z0..z1, its top at `top`, in nx × nz slabs.
local function deck(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	top: number,
	thick: number,
	color: Color3,
	material: Enum.Material,
	name: string,
	nx: number,
	nz: number
)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			Kit.box(
				b,
				parent,
				x0 + (x1 - x0) * i / nx,
				x0 + (x1 - x0) * (i + 1) / nx,
				top - thick,
				top,
				z0 + (z1 - z0) * j / nz,
				z0 + (z1 - z0) * (j + 1) / nz,
				color,
				material,
				{ Name = name }
			)
		end
	end
end

-- A band round the rectangle x0..x1 × z0..z1 from `o0` to `o1` outside it (inside it, negative),
-- y0 to y1, in lengths of 17 studs or less. `sides`: which of "f" (front, -Z), "b", "l", "r".
-- A detail: none of it collides.
local function ring(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	o0: number,
	o1: number,
	y0: number,
	y1: number,
	color: Color3,
	name: string,
	sides: string
)
	local function run(alongX: boolean, lo: number, hi: number, a: number, c: number)
		local n = math.max(1, math.ceil((hi - lo) / 17))
		for i = 0, n - 1 do
			local p, q = lo + (hi - lo) * i / n, lo + (hi - lo) * (i + 1) / n
			if alongX then
				Kit.dbox(b, parent, p, q, y0, y1, a, c, color, M.Limestone, { Name = name })
			else
				Kit.dbox(b, parent, a, c, y0, y1, p, q, color, M.Limestone, { Name = name })
			end
		end
	end
	if string.find(sides, "f", 1, true) then
		run(true, x0 - o1, x1 + o1, z0 - o1, z0 - o0)
	end
	if string.find(sides, "b", 1, true) then
		run(true, x0 - o1, x1 + o1, z1 + o0, z1 + o1)
	end
	if string.find(sides, "l", 1, true) then
		run(false, z0 - o0, z1 + o0, x0 - o1, x0 - o0)
	end
	if string.find(sides, "r", 1, true) then
		run(false, z0 - o0, z1 + o0, x1 + o0, x1 + o1)
	end
end

-- The yard -----------------------------------------------------------------------------------------------

-- The paving: a dark bed with concrete slabs laid on it a finger apart (the joints), each a
-- shade of its own.
local function paving(b: Kit.B, g: G)
	local grounds = b.grounds
	Kit.paint(b, -g.XE, g.FE, g.XE, g.BE, M.Concrete)
	Kit.slab(b, grounds, -g.XE, g.XE, g.FE, g.BE, 0.14, 1.2, Color3.fromRGB(86, 86, 84), M.Concrete, nil, {
		Name = "YardBed",
	})
	if g.roadEdge < g.FE - 0.5 then
		Kit.slab(
			b,
			grounds,
			-GATE - 2,
			GATE + 2,
			g.roadEdge,
			g.FE,
			0.2,
			1.2,
			K.Asphalt,
			M.Asphalt,
			nil,
			{ Name = "Apron" }
		)
	end
	local dice = Random.new(4127)
	local nx = math.max(1, math.floor(g.W / 12 + 0.5))
	local nz = math.max(1, math.floor((g.BE - g.FE) / 12 + 0.5))
	local sx, sz = g.W / nx, (g.BE - g.FE) / nz
	local tone = Color3.fromRGB(166, 164, 158)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local x0, z0 = -g.XE + i * sx, g.FE + j * sz
			local x1, z1 = x0 + sx, z0 + sz
			-- (none under the building: its foundation is there)
			if x0 >= X0 - IN - 0.1 and x1 <= X1 + IN + 0.1 and z0 >= Z0 - IN - 0.1 and z1 <= Z1 + IN + 0.1 then
				continue
			end
			Kit.box(
				b,
				grounds,
				x0 + 0.07,
				x1 - 0.07,
				0.06,
				0.2,
				z0 + 0.07,
				z1 - 0.07,
				Parts.jitter(dice, tone, 0.035),
				M.Concrete,
				{ Name = "Paving" }
			)
		end
	end
end

-- A run of the wall from (ax, az) to (bx, bz) in `n` panels with a pier between each two (the
-- piers at its ends are the caller's, `e0` and `e1` across). `yaw`: a panel's turn, its -Z out.
local function wallRun(
	b: Kit.B,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	n: number,
	yaw: number,
	e0: number,
	e1: number,
	skip: { [number]: boolean }?
): { { number } }
	local grounds = b.grounds
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	local ux, uz = (bx - ax) / len, (bz - az) / len
	local spans: { { number } } = {}
	for i = 1, n do
		local d0 = len * (i - 1) / n + (if i == 1 then e0 else PIER) / 2
		local d1 = len * i / n - (if i == n then e1 else PIER) / 2
		local mid = (d0 + d1) / 2
		spans[i] = { ax + ux * d0, az + uz * d0, ax + ux * d1, az + uz * d1 }
		if not (skip and skip[i]) then
			BankLooks.wallPanel(grounds, Kit.cf(b, ax + ux * mid, 0, az + uz * mid, yaw), d1 - d0)
		end
		if i < n then
			local d = len * i / n
			BankLooks.pier(grounds, Kit.cf(b, ax + ux * d, 0, az + uz * d, yaw), PIER, 9.4, "ball")
		end
	end
	return spans
end

-- The wall round the plot, the gateway and what stands at it.
local function perimeter(b: Kit.B, g: G)
	local grounds = b.grounds
	local WX, WZ0, WZ1 = g.WX, g.WZ0, g.WZ1
	local CORNER, GP = 3.0, 3.2 -- a corner pier and a gate pier, across
	local gx = GATE + GP / 2 -- a gate pier's middle
	local per = function(len: number): number
		return math.max(1, math.floor(len / 13.2 + 0.5))
	end
	-- (the front, either side of the gateway; the side gate is the west run's third panel)
	local nf = per(WX - gx)
	local west = wallRun(b, -WX, WZ0, -gx, WZ0, nf, 0, CORNER, GP, { [math.min(3, nf)] = true })
	wallRun(b, gx, WZ0, WX, WZ0, nf, 0, GP, CORNER)
	wallRun(b, -WX, WZ0, -WX, WZ1, per(WZ1 - WZ0), math.pi / 2, CORNER, CORNER)
	wallRun(b, WX, WZ0, WX, WZ1, per(WZ1 - WZ0), -math.pi / 2, CORNER, CORNER)
	wallRun(b, -WX, WZ1, WX, WZ1, per(2 * WX), math.pi, CORNER, CORNER)
	for _, sx in { -1, 1 } do
		for _, z in { WZ0, WZ1 } do
			BankLooks.pier(grounds, Kit.cf(b, sx * WX, 0, z), CORNER, 10.2, "ball")
		end
	end
	-- The side gate: a barred door in its own length of wall (locked: Kit.KEY), the coping over it.
	local sp = west[math.min(3, nf)]
	local gc = (sp[1] + sp[3]) / 2
	Kit.wall(b, {
		a = V(sp[1], WZ0),
		b = V(sp[3], WZ0),
		y0 = 0,
		h = 8,
		floor = 0,
		t = 1.2,
		color = BankLooks.STONE,
		mat = M.Concrete,
		ops = {
			{
				c = gc,
				w = 4.4,
				kind = "door",
				style = "bars",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Side gate",
				top = 7.4,
				swing = 1,
				inside = 1, -- (the yard, behind the front wall)
			},
		},
	})
	Kit.box(b, grounds, sp[1], sp[3], 8, 8.5, WZ0 - 0.8, WZ0 + 0.8, BankLooks.PALE, M.Concrete, { Name = "WallCoping" })
	for _, s in { -1, 1 } do
		Kit.dbox(
			b,
			grounds,
			gc + s * 2.2 - 0.3,
			gc + s * 2.2 + 0.3,
			0,
			7.4,
			WZ0 - 0.7,
			WZ0 + 0.7,
			BankLooks.PALE,
			M.Concrete,
			{ Name = "GateJamb" }
		)
	end
	Kit.dbox(b, grounds, gc - 2.6, gc + 2.6, 7.4, 8, WZ0 - 0.7, WZ0 + 0.7, BankLooks.PALE, M.Concrete, {
		Name = "GateHead",
	})

	-- The gateway: two tall piers, a lantern on each, the leaves run back, their guides and track.
	for _, sx in { -1, 1 } do
		BankLooks.pier(grounds, Kit.cf(b, sx * gx, 0, WZ0), GP, 11.6, "lamp")
		Kit.bulb(b, grounds, sx * gx, 13.6, WZ0, 34, 1.4, {
			size = Vector3.new(1.1, 1.5, 1.1),
			shadows = false,
			name = "GateLantern",
		})
		OutLooks.lantern(grounds, Kit.cf(b, sx * gx, 13.6, WZ0), 1.1, 1.5, 1.1, 0)
		BankLooks.gateLeaf(grounds, Kit.cf(b, sx * (GATE + 0.8 + 5.2), 0.2, WZ0 + 2.0), 10.4, 8.2, -sx)
		BankLooks.gateGuide(grounds, Kit.cf(b, sx * (GATE + 0.1), 0.2, WZ0 + 2.0), 9.2)
	end
	for _, r in { { -21.6, -7.2 }, { -7.2, 7.2 }, { 7.2, 21.6 } } do
		Kit.dbox(b, grounds, r[1], r[2], 0.2, 0.26, WZ0 + 1.9, WZ0 + 2.1, STEEL, M.Metal, { Name = "GateTrack" })
	end
	BankLooks.intercom(grounds, Kit.cf(b, -gx, 4.6, WZ0 - GP / 2))
	for _, x in { -5, 5 } do
		BankLooks.channel(grounds, Kit.cf(b, x, 0.2, WZ0 + 3.4), 10)
	end
	Kit.stripe(b, grounds, -GATE + 1, GATE - 1, WZ0 + 6.2, WZ0 + 6.8, 0.2)
	-- (the barrier, up: its cabinet by the hut, the arm's rest across the drive)
	BankLooks.boom(grounds, Kit.cf(b, GATE - 1.4, 0.2, WZ0 + 5, math.pi), 16.4, 82)
end

-- The guard's hut by the gate: 8 × 8, a window on the drive and one on the yard, its door at
-- the back; inside, a desk with the gate's screens and a stool. Returns its loot spots.
local function hut(b: Kit.B, g: G): { CFrame }
	local shell, inner = b.shell, b.interior
	local hx, hz = GATE + 7.6, g.WZ0 + 8 -- its middle
	local BF = 0.6 -- its floor
	local clad = Color3.fromRGB(188, 184, 172)
	Kit.box(b, shell, hx - 4.4, hx + 4.4, -0.6, BF, hz - 4.4, hz + 4.4, K.Concrete, M.Concrete, { Name = "HutFloor" })
	Kit.shell(b, hx, hz, 8, 8, BF, 8.4, 0, clad, M.Concrete, PLASTER, {
		left = { { c = hz, w = 5, kind = "window", bottom = 2.8, top = 6.8 } },
		right = { { c = hz, w = 2.4, kind = "window", bottom = 2.8, top = 6.8 } },
		back = { { c = hx + 1.2, w = 3.6, kind = "door", doorKind = "Back", label = "Hut door", leaf = BASE } },
	})
	Kit.box(b, shell, hx - 5, hx + 5, BF + 8.4, BF + 8.9, hz - 5, hz + 5.4, BankLooks.PALE, M.Concrete, {
		Name = "HutRoof",
	})
	ring(b, shell, hx - 5, hx + 5, hz - 5, hz + 5.4, 0, 0.14, BF + 8.9, BF + 9.1, BASE, "HutRoofEdge", "fblr")
	ring(b, shell, hx - 4, hx + 4, hz - 4, hz + 4, IN, IN + 0.14, 0.2, BF + 1.0, BASE, "HutPlinth", "fblr")
	local loot: { CFrame } = {}
	local wx = hx - 4 + IN
	if ShopLooks.cctv(inner, Kit.cf(b, wx + 1.2, BF, hz, -math.pi / 2), 5, { -1, 0.8 }, Color3.fromRGB(70, 74, 80)) then
		table.insert(loot, Kit.cf(b, wx + 1.3, BF + 2.7, hz + 2.0, -math.pi / 2))
	else
		Kit.box(b, inner, wx + 0.1, wx + 2.3, BF + 2.5, BF + 2.7, hz - 2.5, hz + 2.5, BASE, M.Metal, { Name = "Desk" })
		table.insert(loot, Kit.cf(b, wx + 1.2, BF + 2.7, hz + 1.6, -math.pi / 2))
	end
	Kit.mark(loot, "desk")
	BankLooks.stool(inner, Kit.cf(b, hx - 0.4, BF, hz - 0.4))
	BankLooks.keyCabinet(inner, Kit.cf(b, hx + 4 - IN, BF + 5, hz - 2.5, math.pi / 2))
	Kit.ceiling(b, inner, hx, BF + 8.4, hz, 14, { panel = Vector3.new(2, 0.15, 1), color = K.Cold, brightness = 0.9 })
	return loot
end

-- The forecourt, the car park, the van's bay and the dock, the back.
local function yard(b: Kit.B, g: G)
	local grounds, sh = b.grounds, b.shell
	local WX, WZ0, WZ1 = g.WX, g.WZ0, g.WZ1
	-- The steps up to the portico: a low one, then the stoop at the floor.
	Kit.slab(b, grounds, -21.4, 21.4, Z0 - 9.6, Z0 - 8.2, 0.6, 1.6, STONE, M.Limestone, nil, { Name = "Step" })
	Kit.slab(b, grounds, -20.2, 20.2, Z0 - 8.2, Z0 - IN, FLOOR, 2.0, STONE, M.Limestone, nil, { Name = "Stoop" })
	for _, r in { { -20.3, 0 }, { 0, 20.3 } } do
		Kit.dbox(b, grounds, r[1], r[2], FLOOR - 0.16, FLOOR + 0.02, Z0 - 8.3, Z0 - 8.1, BASE, M.Limestone, {
			Name = "StoopNose",
		})
	end
	-- Bollards before it, a flagpole either side of the way up, beds under the hall's windows.
	for i = -4, 4 do
		local at = Kit.cf(b, i * 5, 0.2, Z0 - 12.4)
		if not OutLooks.bollard(grounds, at, 3.4, 0.9, Color3.fromRGB(96, 100, 106)) then
			Kit.column(b, grounds, i * 5, 0.2, Z0 - 12.4, 3.4, 0.9, Color3.fromRGB(96, 100, 106), M.Metal).Name =
				"Bollard"
		end
	end
	for _, sx in { -1, 1 } do
		local flag = { field = Color3.fromRGB(40, 78, 62), stripe = BRASS, w = 7, h = 4.2, y = 22.4 }
		if
			not OutLooks.flagpole(
				grounds,
				Kit.cf(b, sx * 27, 0.2, Z0 - 17, -math.pi / 2),
				26,
				0.5,
				Color3.fromRGB(196, 198, 200),
				flag
			)
		then
			Kit.column(b, grounds, sx * 27, 0.2, Z0 - 17, 26, 0.5, Color3.fromRGB(196, 198, 200), M.Metal).Name =
				"Flagpole"
		end
		BankLooks.bed(grounds, Kit.cf(b, sx * 27.6, 0.2, Z0 - 3.2), 12, 4.4, 0.9)
		Kit.hedge(b, grounds, sx * 22.4, sx * 32.8, Z0 - 4.6, Z0 - 1.8, 2.8)
		if not OutLooks.planter(grounds, Kit.cf(b, sx * 23, 0.2, Z0 - 10.8), 2.4, 2.0, 2.6, BASE, K.Hedge) then
			Kit.box(b, grounds, sx * 23 - 1.2, sx * 23 + 1.2, 0.2, 2.2, Z0 - 12, Z0 - 9.6, BASE, M.Concrete, {
				Name = "PlanterBox",
			})
		end
	end
	-- (a bed along the inside of the front wall, west of the side gate)
	BankLooks.bed(grounds, Kit.cf(b, -WX + 9, 0.2, WZ0 + 3.2), 14, 3.6, 0.9)
	Kit.hedge(b, grounds, -WX + 2.8, -WX + 15.2, WZ0 + 2.2, WZ0 + 4.2, 2.6)
	OutLooks.planter(grounds, Kit.cf(b, -GATE - 5, 0.2, WZ0 + 5.4), 2.4, 2.0, 2.6, BASE, K.Hedge)

	-- The staff car park down the west side: bays nose in to the wall, a wheel stop in each.
	local z = -34
	while z <= WZ1 - 8 do
		Kit.stripe(b, grounds, -WX + 1.4, -WX + 13.4, z - 0.15, z + 0.15, 0.2)
		if z + 8 <= WZ1 - 8 then
			OutLooks.wheelStop(grounds, Kit.cf(b, -WX + 3, 0.2, z + 4, math.pi / 2), 4.4)
		end
		z += 8
	end

	-- The service door's dock on the east side, its ramp, its canopy; the armoured van's bay.
	local dx0, dx1 = X1 + IN, X1 + IN + 5
	Kit.box(b, grounds, dx0, dx1, 0.2, FLOOR, 25, 35, K.Concrete, M.Concrete, { Name = "Dock" })
	Parts.wedge(
		grounds,
		Vector3.new(5, FLOOR - 0.2, 6),
		Kit.cf(b, (dx0 + dx1) / 2, (FLOOR + 0.2) / 2, 22),
		K.Concrete,
		M.Concrete,
		{
			Name = "DockRamp",
		}
	)
	Kit.stripe(b, grounds, dx1 - 0.5, dx1, 25, 35, FLOOR, YELLOW)
	for _, bz in { 27, 30, 33 } do
		BankLooks.bumper(grounds, Kit.cf(b, dx1, 0.62, bz, -math.pi / 2))
	end
	BankLooks.tubeRail(grounds, Kit.pos(b, dx0 + 0.3, FLOOR, 34.8), Kit.pos(b, dx1 - 0.2, FLOOR, 34.8))
	BankLooks.tubeRail(grounds, Kit.pos(b, dx1 - 0.2, 0.2, 19.2), Kit.pos(b, dx1 - 0.2, FLOOR, 25))
	Kit.box(b, sh, dx0, dx1 + 0.6, FLOOR + 9.4, FLOOR + 9.7, 25.2, 34.8, Color3.fromRGB(96, 100, 106), M.Metal, {
		Name = "Canopy",
	})
	OutLooks.awning(sh, Kit.cf(b, dx0, FLOOR + 9.4, 30, -math.pi / 2), 9.6, 5.6, 0.3, {
		rise = 2.2,
		color = Color3.fromRGB(96, 100, 106),
		accent = YELLOW,
	})
	BankLooks.hatchBay(grounds, Kit.cf(b, dx1 + 6.6, 0.2, 30), 11, 22)
	for _, p in { { dx1 + 0.8, 18 }, { dx1 + 0.8, 36.4 }, { dx1 + 12.6, 18 }, { dx1 + 12.6, 42 } } do
		if not OutLooks.bollard(grounds, Kit.cf(b, p[1], 0.2, p[2]), 3.4, 0.9, YELLOW) then
			Kit.column(b, grounds, p[1], 0.2, p[2], 3.4, 0.9, YELLOW, M.Metal).Name = "Bollard"
		end
	end

	-- The back door's step, the bins.
	Kit.box(b, grounds, 24, 30, 0.2, FLOOR, Z1 + IN, Z1 + IN + 3.6, K.Concrete, M.Concrete, { Name = "BackStep" })
	Kit.box(
		b,
		grounds,
		24.6,
		29.4,
		0.2,
		0.6,
		Z1 + IN + 3.6,
		Z1 + IN + 4.8,
		K.Concrete,
		M.Concrete,
		{ Name = "BackStep" }
	)
	local green = Color3.fromRGB(52, 60, 78)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 8, 0.2, Z1 + IN + 1.4), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 5, 11, 0.2, 4.4, Z1 + IN + 0.2, Z1 + IN + 2.6, green, M.Metal, { Name = "Dumpster" })
	end

	-- Drains in the paving.
	for _, p in
		{ { 0, WZ0 + 20 }, { -WX + 20, -6 }, { -WX + 20, 30 }, { WX - 14, -10 }, { WX - 20, 12 }, { -14, WZ1 - 5 } }
	do
		BankLooks.drain(grounds, Kit.cf(b, p[1], 0.2, p[2]), 1.8)
	end

	-- The real lamps: a post inside each corner; and what the building carries (lit lenses only).
	for _, sx in { -1, 1 } do
		Kit.lampPost(b, grounds, sx * (WX - 5), WZ0 + 9, 16, Vector3.new(-sx, 0, 1), 46, 1.8, { angle = 130 })
		Kit.lampPost(b, grounds, sx * (WX - 5), WZ1 - 5, 16, Vector3.new(-sx, 0, -1), 46, 1.8, { angle = 130 })
		BankLooks.flood(sh, Kit.cf(b, sx * 31, FLOOR + 19.6, Z0 - IN))
		BankLooks.flood(sh, Kit.cf(b, sx * (X1 + IN), FLOOR + 19.6, 2, -sx * math.pi / 2))
		BankLooks.flood(sh, Kit.cf(b, sx * 16, FLOOR + 10.2, Z1 + IN, math.pi))
	end
	Kit.wallPack(b, sh, Vector3.new(X0 - IN - 0.4, FLOOR + 9, 30), Vector3.new(-1, 0, 0), 30, 1.3)
	Kit.wallPack(b, sh, Vector3.new(X1 + IN + 0.4, FLOOR + 9, 22.6), Vector3.new(1, 0, 0), 26, 1.3)
	Kit.wallPack(b, sh, Vector3.new(27, FLOOR + 8.6, Z1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
end

-- The building --------------------------------------------------------------------------------------------

-- The floors, the outside walls and the roofs.
local function shell(b: Kit.B, F: { [string]: any })
	local sh = b.shell
	Kit.box(b, sh, X0 - IN, X1 + IN, -0.8, FLOOR - 0.2, Z0 - IN, Z1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = sh:FindFirstChild("Foundation") :: BasePart
	Kit.box(b, sh, X0 - IN, X1 + IN, FLOOR - 0.2, FLOOR, Z0 - IN, ZP, MARBLE, M.Marble, { Name = "Floor" })
	Kit.box(b, sh, X0 - IN, X1 + IN, FLOOR - 0.2, FLOOR, ZP, Z1 + IN, Color3.fromRGB(150, 148, 144), M.Concrete, {
		Name = "Floor",
	})
	local function tall(c: number): Kit.Op
		return { c = c, w = 5, kind = "window", bottom = 1.8, top = 15 }
	end
	-- The hall's walls, 22 high: the front, the two sides, and its back over the lower roof.
	extWall(b, V(X0, Z0), V(X1, Z0), -1, FLOOR, TALL, 0, { -24.6, -14.5, -4.5, 4.5, 14.5, 24.6 }, {
		tall(-29),
		tall(-20),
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
		tall(20),
		tall(29),
	})
	for _, sx in { -1, 1 } do
		extWall(b, V(sx * X1, Z0), V(sx * X1, ZP), sx, FLOOR, TALL, 0, { 2 }, {
			{ c = -4, w = 5, kind = "window", bottom = 10, top = 17 },
		})
	end
	extWall(b, V(X0, ZP), V(X1, ZP), 1, F2, TALL - LOW, 1, { -22, -11, 0, 11, 22 }, nil)
	-- The lower block's: its sides (the office's window, the service door) and the back.
	extWall(b, V(X0, ZP), V(X0, Z1), -1, FLOOR, LOW, 0, { 28 }, {
		{ c = 22, w = 5, kind = "window", bottom = 2.6, top = 8.6 },
	})
	extWall(b, V(X1, ZP), V(X1, Z1), 1, FLOOR, LOW, 0, { 26 }, {
		{
			c = 30,
			w = 4.6,
			kind = "door",
			doorKind = "Back",
			key = Kit.KEY,
			label = "Service door",
			leaf = Color3.fromRGB(110, 114, 118),
			leafMaterial = M.Metal,
			top = 8.4,
		},
	})
	extWall(b, V(X0, Z1), V(X1, Z1), 1, FLOOR, LOW, 0, { -22, -11, 0, 11, 22 }, {
		{
			c = 27,
			w = 4.2,
			kind = "door",
			doorKind = "Back",
			key = Kit.KEY,
			label = "Back door",
			leaf = Color3.fromRGB(110, 114, 118),
			leafMaterial = M.Metal,
		},
	})

	-- The roofs in slabs, a parapet, a cornice and its bed round each, a plinth round the foot.
	local roofCol = Color3.fromRGB(236, 234, 230)
	local hiY, loY = FLOOR + TALL + 0.8, F2 + 0.8
	deck(b, sh, X0 - IN, X1 + IN, Z0 - IN, ZP + IN, hiY, 0.8, roofCol, M.SmoothPlastic, "Roof", 4, 2)
	deck(b, sh, X0 - IN, X1 + IN, ZP + IN, Z1 + IN, loY, 0.8, roofCol, M.SmoothPlastic, "Roof", 4, 2)
	ring(b, sh, X0, X1, Z0, ZP, 0, IN, hiY, hiY + 2.4, STONE, "Parapet", "fblr")
	ring(b, sh, X0, X1, Z0, ZP, IN, IN + 0.5, hiY - 0.5, hiY + 0.3, STONE, "Cornice", "fblr")
	ring(b, sh, X0, X1, Z0, ZP, IN, IN + 0.3, hiY - 0.9, hiY - 0.5, STONE, "CorniceBed", "fblr")
	ring(b, sh, X0, X1, ZP + 0.8, Z1, 0, IN, loY, loY + 2.4, STONE, "Parapet", "blr")
	ring(b, sh, X0, X1, ZP + 0.8, Z1, IN, IN + 0.5, loY - 0.5, loY + 0.3, STONE, "Cornice", "blr")
	ring(b, sh, X0, X1, ZP + 0.8, Z1, IN, IN + 0.3, loY - 0.9, loY - 0.5, STONE, "CorniceBed", "blr")
	ring(b, sh, X0, X1, Z0, Z1, IN, IN + 0.2, 0.2, FLOOR + 1.0, BASE, "Plinth", "fblr")
	-- (a string course round the hall at the gallery's floor)
	ring(b, sh, X0, X1, Z0, ZP, IN, IN + 0.16, F2 + 3.2, F2 + 3.7, STONE, "StringCourse", "f")
	for _, x in { -20, 4 } do
		if not OutLooks.condenser(sh, Kit.cf(b, x, loY, 30), 6, 5, 2.76) then
			Kit.dbox(b, sh, x - 3, x + 3, loY, loY + 3, 27.5, 32.5, Color3.fromRGB(150, 152, 150), M.Metal)
		end
	end
	OutLooks.roofVent(sh, Kit.cf(b, 22, loY, 30), 1.4, 1.6)
	OutLooks.roofVent(sh, Kit.cf(b, -18, hiY, 6), 1.4, 1.6)
	OutLooks.roofVent(sh, Kit.cf(b, 18, hiY, 6), 1.4, 1.6)

	-- Pilasters on the front between the windows and at its ends, and on the sides' corners.
	for _, x in { -33, -24.6, -14.5, 14.5, 24.6, 33 } do
		F.pilaster(sh, Kit.cf(b, x, FLOOR, Z0 - IN), 2.0, TALL - 0.2)
	end
	for _, sx in { -1, 1 } do
		for _, z in { Z0 + 1.4, ZP - 1.4 } do
			F.pilaster(sh, Kit.cf(b, sx * (X1 + IN), FLOOR, z, -sx * math.pi / 2), 2.0, TALL - 0.2)
		end
		F.pilaster(sh, Kit.cf(b, sx * (X1 + IN), FLOOR, Z1 - 1.4, -sx * math.pi / 2), 2.0, LOW - 0.2)
	end
	F.nightDeposit(sh, Kit.cf(b, 4.6, FLOOR + 4.2, Z0 - IN))
end

-- The portico: six columns on the stoop, the entablature they carry, the pediment, the sign.
local function portico(b: Kit.B, F: { [string]: any })
	local sh = b.shell
	local colH = 18
	for _, x in { -17.2, -10.8, -4.4, 4.4, 10.8, 17.2 } do
		F.column(sh, Kit.cf(b, x, FLOOR, Z0 - 6.2), colH, 2.4)
	end
	local e0 = FLOOR + colH -- (the entablature's foot)
	local zf = Z0 - 7.6 -- (its face)
	for _, r in { { -19.2, 0 }, { 0, 19.2 } } do
		Kit.box(b, sh, r[1], r[2], e0, e0 + 0.9, zf, Z0 - IN, STONE, M.Limestone, { Name = "Architrave" })
		Kit.box(b, sh, r[1] * 0.99, r[2] * 0.99, e0 + 0.9, e0 + 2.7, zf + 0.2, Z0 - IN, STONE, M.Limestone, {
			Name = "Frieze",
		})
		Kit.dbox(b, sh, r[1] * 1.015, r[2] * 1.015, e0 + 0.8, e0 + 1.0, zf - 0.2, zf + 0.2, STONE, M.Limestone, {
			Name = "Fillet",
		})
		Kit.box(b, sh, r[1] * 1.04, r[2] * 1.04, e0 + 2.7, e0 + 3.3, zf - 0.6, Z0 - IN, STONE, M.Limestone, {
			Name = "PorticoCornice",
		})
	end
	for i = 0, 18 do -- (the dentils under the cornice)
		local x = -18 + i * 2
		Kit.dbox(
			b,
			sh,
			x - 0.3,
			x + 0.3,
			e0 + 2.3,
			e0 + 2.7,
			zf - 0.1,
			zf + 0.2,
			STONE,
			M.Limestone,
			{ Name = "Dentil" }
		)
	end
	-- (the pediment: two wedges rising to the middle, a sunk field on its face, a cap on the peak)
	local pedH, pedD = 4.8, 7.8
	for _, sx in { -1, 1 } do
		Parts.wedge(
			sh,
			Vector3.new(pedD, pedH, 20),
			Kit.cf(b, sx * 10, e0 + 3.3 + pedH / 2, Z0 - IN - pedD / 2, -sx * math.pi / 2),
			STONE,
			M.Limestone,
			{ Name = "Pediment" }
		)
		Parts.wedge(
			sh,
			Vector3.new(0.1, pedH - 1.4, 14),
			Kit.cf(b, sx * 7, e0 + 3.8 + (pedH - 1.4) / 2, Z0 - IN - pedD - 0.03, -sx * math.pi / 2),
			STONE:Lerp(Color3.new(), 0.1),
			M.Limestone,
			{ Name = "PedimentField", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
		)
	end
	Kit.dbox(
		b,
		sh,
		-0.8,
		0.8,
		e0 + 3.3 + pedH - 0.5,
		e0 + 3.3 + pedH + 0.6,
		Z0 - IN - pedD - 0.1,
		Z0 - IN,
		STONE,
		M.Limestone,
		{ Name = "PedimentCap" }
	)
	-- (the sign on the frieze: the plain word, gilt on a dark panel; a brass frame round it)
	local sign = Kit.dbox(
		b,
		sh,
		-7,
		7,
		e0 + 1.05,
		e0 + 2.55,
		zf + 0.06,
		zf + 0.2,
		Color3.fromRGB(34, 44, 40),
		M.SmoothPlastic,
		{ Name = "BankSign" }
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
		{ { -7.1, 7.1, 2.55, 2.65 }, { -7.1, 7.1, 0.95, 1.05 }, { -7.1, -7, 1.05, 2.55 }, { 7, 7.1, 1.05, 2.55 } }
	do
		Kit.dbox(b, sh, r[1], r[2], e0 + r[3], e0 + r[4], zf + 0.02, zf + 0.2, BRASS, M.Metal, { Name = "SignFrame" })
	end
	-- (two lamps under the portico, either side of the door)
	for _, x in { -7.6, 7.6 } do
		Kit.spot(b, sh, Vector3.new(x, e0 - 0.1, Z0 - 3.4), Vector3.new(x, 0, Z0 - 5), 30, 120, 1.2, {
			head = Vector3.new(1.0, 1.0, 0.2),
			color = Color3.fromRGB(255, 232, 204),
			headColor = GLOW,
		})
	end
end

-- The inside walls and the vault door.
local function walls(b: Kit.B, F: { [string]: any })
	-- The hall's back wall, under the gallery: the office's door, the strongroom's gate, the
	-- counting room's door.
	local function back(x0: number, x1: number, ops: { Kit.Op }?)
		Kit.wall(b, { a = V(x0, ZP), b = V(x1, ZP), y0 = FLOOR, h = LOW, floor = 0, color = PLASTER, ops = ops })
	end
	back(X0 + IN, OFFICE_X, {
		{
			c = -27,
			w = 4.2,
			kind = "door",
			label = "Manager's office",
			key = Kit.KEY,
			swing = 1,
			inside = 1,
			leaf = WOOD,
		},
	})
	back(OFFICE_X, -VX, nil)
	back(-VX, VX, {
		{
			c = 0,
			w = 4.4,
			kind = "door",
			style = "bars",
			label = "Strongroom gate",
			key = Kit.KEY,
			swing = 1,
			inside = 1,
			top = 8,
		},
	})
	back(VX, X1 - IN, {
		{ c = 24, w = 4.2, kind = "door", label = "Staff only", key = Kit.KEY, swing = 1, inside = 1, leaf = WOOD },
	})
	Kit.wall(b, { a = V(OFFICE_X, ZP + IW), b = V(OFFICE_X, Z1 - IN), y0 = FLOOR, h = LOW, floor = 0, color = PLASTER })
	-- The lobby's side walls: the security room's door, the counting room's.
	Kit.wall(b, {
		a = V(-VX, ZP + IW),
		b = V(-VX, VAULT_Z - VW),
		y0 = FLOOR,
		h = LOW,
		floor = 0,
		color = PLASTER,
		ops = {
			{
				c = 20,
				w = 3.8,
				kind = "door",
				label = "Security room",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = WOOD,
			},
		},
	})
	Kit.wall(b, {
		a = V(VX, ZP + IW),
		b = V(VX, VAULT_Z - VW),
		y0 = FLOOR,
		h = LOW,
		floor = 0,
		color = PLASTER,
		ops = {
			{
				c = 20,
				w = 3.8,
				kind = "door",
				label = "Counting room",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = WOOD,
			},
		},
	})
	-- The vault: its front wall with the door, its two sides.
	local vault = Kit.wall(b, {
		a = V(-VX - VW, VAULT_Z),
		b = V(VX + VW, VAULT_Z),
		y0 = FLOOR,
		h = LOW,
		floor = 0,
		t = VW * 2,
		color = VAULT_WALL,
		mat = M.Concrete,
		ops = {
			{
				c = 0,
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
		F.vaultFace(door)
	end
	F.vaultFrame(b.shell, Kit.cf(b, 0, FLOOR, VAULT_Z - VW), 6, 8.6)
	for _, x in { -VX, VX } do
		Kit.wall(b, {
			a = V(x, VAULT_Z + VW),
			b = V(x, Z1 - IN),
			y0 = FLOOR,
			h = LOW,
			floor = 0,
			t = VW * 2,
			color = VAULT_WALL,
			mat = M.Concrete,
		})
	end
	-- The teller line's end walls, up to the gallery; the staff gate in the east one.
	Kit.wall(
		b,
		{ a = V(-TX, TELLER_Z - 0.9), b = V(-TX, ZP - IW), y0 = FLOOR, h = LOW - 0.6, floor = 0, color = PLASTER }
	)
	Kit.wall(b, {
		a = V(TX, TELLER_Z - 0.9),
		b = V(TX, ZP - IW),
		y0 = FLOOR,
		h = LOW - 0.6,
		floor = 0,
		color = PLASTER,
		ops = {
			{
				c = 12.4,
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

-- The teller line under the gallery: the counter, the glass over it, the wickets, the tellers' places.
local function tellers(b: Kit.B, F: { [string]: any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local x0, x1 = -TX + IW, TX - IW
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
				{ Name = "CounterTop" }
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
	local screen = Parts.model("TellerScreen", inner)
	screen:SetAttribute("PropLook", "build")
	for i, x in posts do
		local post =
			Kit.box(b, screen, x - 0.14, x + 0.14, FLOOR + 3.6, top, TELLER_Z - 0.14, TELLER_Z + 0.14, BRASS, M.Metal, {
				Name = "ScreenPost",
			})
		screen.PrimaryPart = screen.PrimaryPart or post
		if i < #posts then
			local nx = posts[i + 1]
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
	for _, r in { { x0, 0 }, { 0, x1 } } do
		Kit.box(b, inner, r[1], r[2], top, F2 - 0.6, TELLER_Z - 0.25, TELLER_Z + 0.25, PLASTER, M.SmoothPlastic, {
			Name = "Bulkhead",
		})
		Kit.dbox(b, inner, r[1], r[2], top - 0.12, top + 0.16, TELLER_Z - 0.3, TELLER_Z + 0.3, BRASS, M.Metal, {
			Name = "ScreenHead",
		})
	end
	for _, x in WICKETS do
		F.tellerPlace(inner, Kit.cf(b, x, FLOOR, TELLER_Z + 1.66), loot)
	end
	F.wallClock(inner, Kit.cf(b, 0, FLOOR + 10.2, TELLER_Z - 0.25), 2.0)
	for _, x in { -6.5, 6.5 } do
		Kit.ceiling(b, inner, x, F2 - 0.6, TELLER_Z + 4, 20, {
			panel = Vector3.new(4, 0.15, 0.8),
			color = K.Cold,
			brightness = 0.9,
		})
	end
	return loot
end

-- The banking hall: the public's floor, the stairs, the colonnade under the gallery, and what
-- stands under the gallery either side of the teller line.
local function hall(b: Kit.B, F: { [string]: any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	-- (the floor's border, a band of dark marble in from the walls, a roundel in the middle, the mat)
	for _, r in
		{
			{ X0 + 1.4, -17, Z0 + 1.4, Z0 + 1.8 },
			{ -17, 0, Z0 + 1.4, Z0 + 1.8 },
			{ 0, 17, Z0 + 1.4, Z0 + 1.8 },
			{ 17, X1 - 1.4, Z0 + 1.4, Z0 + 1.8 },
			{ -28, -14, GAL_Z - 1.6, GAL_Z - 1.2 },
			{ -14, 0, GAL_Z - 1.6, GAL_Z - 1.2 },
			{ 0, 14, GAL_Z - 1.6, GAL_Z - 1.2 },
			{ 14, 28, GAL_Z - 1.6, GAL_Z - 1.2 },
			{ -28.4, -28, Z0 + 1.8, GAL_Z - 1.2 },
			{ 28, 28.4, Z0 + 1.8, GAL_Z - 1.2 },
		}
	do
		Kit.dbox(b, inner, r[1], r[2], FLOOR, FLOOR + 0.02, r[3], r[4], INLAY, M.Marble, { Name = "FloorBand" })
	end
	Parts.disc(inner, Kit.pos(b, 0, FLOOR + 0.012, -4), 9, 0.02, INLAY, M.Marble, {
		Name = "Roundel",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	Parts.disc(inner, Kit.pos(b, 0, FLOOR + 0.016, -4), 8.2, 0.02, MARBLE, M.Marble, {
		Name = "Roundel",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	Parts.disc(inner, Kit.pos(b, 0, FLOOR + 0.02, -4), 3, 0.02, BRASS, M.Metal, {
		Name = "Roundel",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	Kit.dbox(b, inner, -3.4, 3.4, FLOOR, FLOOR + 0.05, Z0 + IN, Z0 + 4.4, Color3.fromRGB(44, 36, 34), M.Fabric, {
		Name = "DoorMat",
	})
	-- (waiting seats under the front windows, plants in the corners and by the stairs)
	for _, x in { -14.5, 14.5 } do
		local green = Color3.fromRGB(58, 76, 68)
		if not LandmarkLooks.seats(inner, Kit.cf(b, x, FLOOR, Z0 + IN + 0.9, math.pi), 5, green) then
			Kit.box(
				b,
				inner,
				x - 2.5,
				x + 2.5,
				FLOOR + 1.3,
				FLOOR + 1.7,
				Z0 + IN + 0.3,
				Z0 + IN + 1.6,
				green,
				M.SmoothPlastic,
				{
					Name = "Seats",
				}
			)
		end
	end
	for _, p in { { X0 + 2.0, Z0 + 2.0 }, { X1 - 2.0, Z0 + 2.0 }, { -24.6, Z0 + 1.6 }, { 24.6, Z0 + 1.6 } } do
		LandmarkLooks.planter(inner, Kit.cf(b, p[1], FLOOR, p[2]), {
			pot = Color3.fromRGB(70, 60, 54),
			leaf = Color3.fromRGB(52, 92, 58),
		})
	end
	F.queueRail(b, inner, V(-11, 3.2), V(11, 3.2), 6)
	F.queueRail(b, inner, V(-11, 5.4), V(11, 5.4), 6)
	F.writingDesk(inner, Kit.cf(b, -16, FLOOR, -3.4))
	F.writingDesk(inner, Kit.cf(b, 16, FLOOR, -3.4))

	-- The stairs to the gallery: a flight up each side wall, a banister on its open side.
	for _, sx in { -1, 1 } do
		local r = { x0 = math.min(sx * 29.6, sx * 33.6), x1 = math.max(sx * 29.6, sx * 33.6), z0 = -8, z1 = GAL_Z }
		Kit.stairs(b, inner, r, FLOOR, F2, "+z", 16, MARBLE, M.Marble)
		Kit.banister(b, inner, r, sx * 29.6, FLOOR, F2, "+z", 16, 3.4, WOOD)
	end
	-- The colonnade under the gallery's edge.
	for _, x in { -23.5, -TX, TX, 23.5 } do
		F.column(inner, Kit.cf(b, x, FLOOR, GAL_Z + 0.8), LOW - 0.6, 1.5)
	end

	-- Under the gallery, west: the cash machines in the side wall, seats by the office's door.
	for _, z in { 9, 13 } do
		BankLooks.cashMachine(inner, Kit.cf(b, X0 + IN, FLOOR, z, -math.pi / 2))
	end
	if not LandmarkLooks.seats(inner, Kit.cf(b, -19, FLOOR, ZP - IW - 0.9, 0), 6, Color3.fromRGB(58, 76, 68)) then
		Kit.box(
			b,
			inner,
			-22,
			-16,
			FLOOR + 1.3,
			FLOOR + 1.7,
			ZP - 1.9,
			ZP - 0.6,
			Color3.fromRGB(58, 76, 68),
			M.SmoothPlastic,
			{
				Name = "Seats",
			}
		)
	end
	-- East: an adviser's desk against the back wall (the corridor before it is the guards').
	for _, x in { 30 } do
		local deskZ = 13.2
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

	-- The ceiling: two beams across the hall, three chandeliers; lamps under the gallery.
	local ceil = FLOOR + TALL
	for _, z in { -8.4, 1.6 } do
		for i = 0, 3 do
			local a, c = X0 + IN + i * 16.8, X0 + IN + (i + 1) * 16.8
			Kit.dbox(b, inner, a, c, ceil - 1.1, ceil, z - 0.6, z + 0.6, PLASTER, M.SmoothPlastic, { Name = "Beam" })
			BankLooks.beamTrim(inner, Kit.cf(b, (a + c) / 2, ceil - 1.1, z), c - a, 1.2, PLASTER)
		end
	end
	for _, x in { -20, 0, 20 } do
		Kit.ceiling(b, inner, x, ceil - 4.6, -3.4, 34, {
			panel = Vector3.new(2.6, 0.5, 2.6),
			color = WARM,
			brightness = 0.85,
			hoop = 7,
		})
		Kit.dbox(b, inner, x - 0.08, x + 0.08, ceil - 4.6, ceil, -3.48, -3.32, BRASS, M.Metal, { Name = "Rod" })
	end
	for _, x in { -24, 24 } do
		Kit.ceiling(b, inner, x, F2 - 0.6, 11, 22, { panel = Vector3.new(1.8, 0.15, 1.8), color = WARM })
	end
	return loot
end

-- The gallery over the back of the hall: its floor in slabs, its rail, the managers' desks, a
-- table for meetings, cabinets.
local function gallery(b: Kit.B): { CFrame }
	local inner, sh = b.interior, b.shell
	local loot: { CFrame } = {}
	deck(b, sh, X0 + IN, X1 - IN, GAL_Z, ZP - IW, F2, 0.6, MARBLE, M.Marble, "Gallery", 4, 1)
	for i = 0, 3 do
		local a, c = X0 + IN + i * 16.8, X0 + IN + (i + 1) * 16.8
		Kit.dbox(
			b,
			sh,
			a,
			c,
			F2 - 0.9,
			F2 + 0.06,
			GAL_Z - 0.2,
			GAL_Z,
			PLASTER,
			M.SmoothPlastic,
			{ Name = "GalleryFascia" }
		)
		Kit.dbox(b, sh, a, c, F2 - 0.36, F2 - 0.24, GAL_Z - 0.24, GAL_Z - 0.2, BRASS, M.Metal, { Name = "FasciaLine" })
	end
	for _, r in { { -29.4, -14.7 }, { -14.7, 0 }, { 0, 14.7 }, { 14.7, 29.4 } } do
		Kit.rail(b, inner, r[1], GAL_Z + 0.3, r[2], GAL_Z + 0.3, F2, WOOD, "turned")
	end
	for _, x in { -21, 21 } do
		local deskZ = 13
		local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, x, F2, deskZ), Vector3.new(4.6, 3, 3.8))
		if desk then
			local top = Kit.topOf(desk) - b.frame.Position.Y
			table.insert(loot, Kit.cf(b, x - 1.1, top, deskZ + 0.9))
			table.insert(loot, Kit.cf(b, x + 1.1, top, deskZ + 0.9))
			Kit.mark(loot, "desk", 2)
		else
			Kit.add(loot, Kit.piece(b, inner, "desk", x, F2, deskZ, 0).loot)
		end
	end
	local tableCf = Kit.cf(b, 0, F2, 12.6)
	if LandmarkLooks.table(inner, tableCf, 9, 3.4, { color = WOOD, h = 3 }) then
		Kit.grid(Kit.cf(b, 0, F2 + 3.04, 12.6), 6, 1.6, 3, 1, loot, b.rng)
		Kit.mark(loot, "table", 3)
		-- (chairs along its hall side and at its ends: each faces the table)
		for _, x in { -3, 0, 3 } do
			RoomLooks.chair(inner, Kit.cf(b, x, F2, 10.0, math.pi), WOOD, WOOD)
		end
		RoomLooks.chair(inner, Kit.cf(b, -5.6, F2, 12.6, -math.pi / 2), WOOD, WOOD)
		RoomLooks.chair(inner, Kit.cf(b, 5.6, F2, 12.6, math.pi / 2), WOOD, WOOD)
	end
	for _, x in { -11, 11 } do
		LandmarkLooks.cabinet(
			inner,
			Kit.cf(b, x, F2, ZP - IN - 0.85),
			5,
			1.6,
			3.4,
			WOOD,
			{ top = MARBLE, metal = BRASS }
		)
	end
	for _, x in { -31.5, 31.5 } do
		Kit.piece(b, inner, "filing", x, F2, ZP - IN - 0.9, math.pi, { w = 2, d = 1.6, h = 4.6 })
	end
	for _, x in { -27, 27 } do
		LandmarkLooks.planter(inner, Kit.cf(b, x, F2, ZP - 1.8), {
			pot = Color3.fromRGB(70, 60, 54),
			leaf = Color3.fromRGB(52, 92, 58),
		})
	end
	for _, x in { -17, 17 } do
		Kit.ceiling(b, inner, x, FLOOR + TALL, 11, 26, { panel = Vector3.new(1.8, 0.15, 1.8), color = WARM })
	end
	return loot
end

-- The manager's office: a desk, two chairs before it, books, cabinets, a safe.
local function office(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local backIn = Z1 - IN
	local deskZ = backIn - 1.9
	local dx = -26.6
	local desk = Kit.store("OfficeDesk", inner, Kit.cf(b, dx, FLOOR, deskZ), Vector3.new(4.6, 3, 3.8))
	if desk then
		local top = Kit.topOf(desk) - b.frame.Position.Y
		table.insert(loot, Kit.cf(b, dx - 1.1, top, deskZ + 0.9))
		table.insert(loot, Kit.cf(b, dx + 1.1, top, deskZ + 0.9))
		Kit.mark(loot, "desk", 2)
	else
		Kit.add(loot, Kit.piece(b, inner, "desk", dx, FLOOR, deskZ, 0).loot)
	end
	Kit.safe(b, inner, OFFICE_X - IW - 2.0, FLOOR, backIn - 1.5, 0)
	Kit.piece(b, inner, "rug", dx, FLOOR, 32.6, 0, { w = 9, d = 7 })
	for _, x in { dx - 2.2, dx + 2.2 } do
		Kit.piece(b, inner, "armchair", x, FLOOR, 32.4, math.pi)
	end
	Kit.add(loot, Kit.piece(b, inner, "bookshelf", OFFICE_X - IW - 0.8, FLOOR, 25, math.pi / 2).loot, 2)
	for _, x in { -32.2, -21.6 } do
		Kit.piece(b, inner, "filing", x, FLOOR, ZP + IW + 0.8, math.pi, { w = 2, d = 1.6, h = 4.6 })
		table.insert(loot, Kit.cf(b, x, FLOOR + 4.6, ZP + IW + 0.8))
	end
	LandmarkLooks.planter(inner, Kit.cf(b, X0 + 1.8, FLOOR, backIn - 1.6), {
		pot = Color3.fromRGB(70, 60, 54),
		leaf = Color3.fromRGB(52, 92, 58),
	})
	Kit.ceiling(b, inner, dx, F2, 28, 22, { panel = Vector3.new(3, 0.15, 1.4), brightness = 1.0 })
	return loot
end

-- The security room: the desk and the wall of screens, the key cabinet, lockers, a bench.
local function security(b: Kit.B): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local wx = OFFICE_X + IW -- (its west wall's face)
	local grey = Color3.fromRGB(70, 74, 80)
	if ShopLooks.cctv(inner, Kit.cf(b, wx + 1.2, FLOOR, 27, -math.pi / 2), 6, { -1.6, 0, 1.6 }, grey) then
		table.insert(loot, Kit.cf(b, wx + 1.3, FLOOR + 2.7, 29.6, -math.pi / 2))
	else
		Kit.box(b, inner, wx + 0.1, wx + 2.3, FLOOR + 2.5, FLOOR + 2.7, 24, 30, grey, M.Metal, { Name = "Desk" })
		table.insert(loot, Kit.cf(b, wx + 1.2, FLOOR + 2.7, 29, -math.pi / 2))
	end
	Kit.mark(loot, "desk")
	BankLooks.monitorWall(inner, Kit.cf(b, wx, FLOOR + 7.4, 27, -math.pi / 2), 3, 2)
	BankLooks.stool(inner, Kit.cf(b, wx + 3.6, FLOOR, 27))
	BankLooks.keyCabinet(inner, Kit.cf(b, -VX - VW, FLOOR + 5.4, 32, math.pi / 2))
	BankLooks.lockers(
		inner,
		Kit.cf(b, (OFFICE_X - VX) / 2 - 0.2, FLOOR, Z1 - IN - 0.8),
		4,
		1.6,
		Color3.fromRGB(86, 98, 112)
	)
	if not RoomLooks.bench(inner, Kit.cf(b, wx + 1.0, FLOOR, 34.6, math.pi / 2), 5, 1.6, 1.6, WOOD) then
		Kit.piece(b, inner, "bench", wx + 0.9, FLOOR, 34.6, -math.pi / 2, { w = 5, d = 1.6, h = 1.6 })
	end
	table.insert(loot, Kit.cf(b, wx + 1.0, FLOOR + 1.6, 33.6, 0))
	table.insert(loot, Kit.cf(b, wx + 1.0, FLOOR + 1.6, 35.6, 0))
	Kit.ceiling(b, inner, (OFFICE_X - VX) / 2, F2, 27, 20, {
		panel = Vector3.new(0.8, 0.15, 4),
		color = K.Cold,
		brightness = 0.95,
	})
	return loot
end

-- The strongroom's lobby, in front of the vault door: a sign-in lectern, a bench.
local function lobby(b: Kit.B)
	local inner = b.interior
	-- (both against the vault's wall, outside its door's swing: the side walls have doors)
	BankLooks.lectern(inner, Kit.cf(b, 7.6, FLOOR, VAULT_Z - VW - 0.9))
	if not RoomLooks.bench(inner, Kit.cf(b, -7.4, FLOOR, VAULT_Z - VW - 0.8), 4, 1.4, 1.6, WOOD) then
		Kit.piece(b, inner, "bench", -7.4, FLOOR, VAULT_Z - VW - 0.8, 0, { w = 4, d = 1.4, h = 1.6 })
	end
	Kit.dbox(b, inner, -VX + IW, VX - IW, FLOOR, FLOOR + 0.03, ZP + IW, VAULT_Z - VW, STEEL, M.DiamondPlate, {
		Name = "LobbyFloor",
	})
	Kit.ceiling(b, inner, 0, F2, 20, 20, { panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 1.0 })
end

-- The vault: the boxes down both sides, the table, the cart, the shelves, two safes.
local function vault(b: Kit.B, F: { [string]: any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local backIn = Z1 - IN
	local x0, x1 = -VX + VW, VX - VW
	Kit.dbox(
		b,
		inner,
		x0,
		x1,
		FLOOR,
		FLOOR + 0.04,
		VAULT_Z + VW,
		backIn,
		STEEL,
		M.DiamondPlate,
		{ Name = "VaultFloor" }
	)
	for _, z in { 27.9, 33.3 } do
		F.depositBoxes(inner, Kit.cf(b, x0 + 0.7, FLOOR, z, -math.pi / 2), 5.2, 9, 6, 6, loot)
		F.depositBoxes(inner, Kit.cf(b, x1 - 0.7, FLOOR, z, math.pi / 2), 5.2, 9, 6, 6, loot)
	end
	local tableCf = Kit.cf(b, 0, FLOOR, 30.4)
	if not LandmarkLooks.table(inner, tableCf, 5, 2.4, { color = Color3.fromRGB(60, 62, 66), h = 3, metal = true }) then
		Kit.box(b, inner, -2.5, 2.5, FLOOR + 2.8, FLOOR + 3, 29.2, 31.6, Color3.fromRGB(60, 62, 66), M.Metal, {
			Name = "VaultTable",
		})
	end
	Kit.grid(Kit.cf(b, 0, FLOOR + 3.04, 30.4), 4, 1.4, 3, 2, loot, b.rng)
	Kit.mark(loot, "table", 6)
	F.cashCart(inner, Kit.cf(b, 0, FLOOR, 34.6), loot)
	F.strongShelves(inner, Kit.cf(b, 0, FLOOR, backIn - 1.0), 6, loot, true)
	Kit.safe(b, inner, x0 + 5.4, FLOOR, backIn - 1.7, 0, 1.15)
	Kit.safe(b, inner, x1 - 5.4, FLOOR, backIn - 1.7, 0, 1.15)
	for _, z in { 28.5, 35.5 } do
		Kit.ceiling(b, inner, 0, F2, z, 20, { panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 1.0 })
	end
	return loot
end

-- The counting room: the table and its note counter, shelves, a bench; the back door and the
-- service door.
local function counting(b: Kit.B, F: { [string]: any }): { CFrame }
	local inner = b.interior
	local loot: { CFrame } = {}
	local x0 = VX + VW
	local tableCf = Kit.cf(b, 19, FLOOR, 27)
	if not LandmarkLooks.table(inner, tableCf, 6, 2.6, { color = Color3.fromRGB(60, 62, 66), h = 3, metal = true }) then
		Kit.box(b, inner, 16, 22, FLOOR + 2.8, FLOOR + 3, 25.7, 28.3, Color3.fromRGB(60, 62, 66), M.Metal, {
			Name = "CountingTable",
		})
	end
	F.noteCounter(inner, Kit.cf(b, 21, FLOOR + 3.02, 27, math.pi))
	Kit.grid(Kit.cf(b, 18.2, FLOOR + 3.04, 27), 3.4, 1.4, 3, 1, loot, b.rng)
	Kit.mark(loot, "table", 3)
	F.strongShelves(inner, Kit.cf(b, 18, FLOOR, Z1 - IN - 1.0), 6, loot, false)
	Kit.piece(b, inner, "bench", x0 + 0.9, FLOOR, 33, -math.pi / 2, { w = 5, d = 1.6, h = 1.6 })
	BankLooks.lockers(inner, Kit.cf(b, 30, FLOOR, ZP + IW + 0.8, math.pi), 3, 1.6, Color3.fromRGB(110, 104, 92))
	for _, z in { 22, 33 } do
		Kit.ceiling(b, inner, 22, F2, z, 20, { panel = Vector3.new(4, 0.15, 0.8), color = K.Cold, brightness = 0.95 })
	end
	return loot
end

-- Cameras: indoors as the bank had them (and the gallery, the lobby); outdoors the forecourt,
-- the gate, the two side yards from the wall, the van's bay and the back door.
local function cameras(b: Kit.B, g: G)
	local function cam(x: number, y: number, z: number, lx: number, ly: number, lz: number, wx: number, wz: number)
		Kit.camera(b, Vector3.new(x, y, z), Vector3.new(lx, ly, lz), Vector3.new(wx, 0, wz))
	end
	cam(X0 + 1.6, FLOOR + 14, Z0 + 1.6, -8, FLOOR, 0, 1, 0)
	cam(X1 - 1.6, FLOOR + 14, Z0 + 1.6, 8, FLOOR, 0, -1, 0)
	cam(-TX + 1.4, FLOOR + 9.6, ZP - 1.4, 2, FLOOR, 11.5, 0, -1)
	cam(X0 + 1.6, F2 + 7.6, ZP - 1.6, 0, F2, 10, 1, 0)
	cam(X0 + 1.6, FLOOR + 10, ZP + 1.4, -24, FLOOR, Z1 - 3, 0, 1)
	cam(-VX + 1.4, FLOOR + 10, ZP + 1.4, 3, FLOOR, VAULT_Z - 1.5, 0, 1)
	cam(-VX + VW + 1.2, FLOOR + 10, VAULT_Z + VW + 1.2, 2, FLOOR, Z1 - 4, 0, 1)
	cam(X1 - 1.6, FLOOR + 10, ZP + 1.4, 20, FLOOR, Z1 - 3, 0, 1)
	cam(-26, FLOOR + 12, Z0 - 1.4, 0, 0, g.WZ0 + 14, 0, -1)
	cam(-GATE - 1.6, 9.6, g.WZ0 + 2.7, 4, 0, g.WZ0 + 8, 0, 1)
	cam(-g.WX + 1.7, 7.2, g.WZ1 - 4, -g.WX + 14, 0, 10, 1, 0)
	cam(g.WX - 1.7, 7.2, g.WZ0 + 14, g.WX - 14, 0, 20, -1, 0)
	cam(X1 + 1.4, FLOOR + 10.6, 21, X1 + 12, 0, 30, 1, 0)
	cam(20, FLOOR + 9.6, Z1 + 1.4, 27, 0, Z1 + 10, 0, 1)
end

function Compound.build(parent: Instance, plot: Kit.Plot, F: { [string]: any }): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Bank",
		name = "the bank",
		kind = "Bank",
		tier = 4,
		floors = 2,
		seed = 9241,
		trim = Color3.fromRGB(214, 208, 196),
	})
	local house = b.house
	-- Anchor the building to the back of the plot (a deeper plot gets a longer forecourt).
	local oz = D / 2 - (Z1 + BACK)
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE, BE = -D / 2 - oz, D / 2 - oz -- the plot's front and back edges (local)
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local g: G = {
		W = W,
		XE = W / 2,
		FE = FE,
		BE = BE,
		WX = W / 2 - 2,
		WZ0 = FE + 2,
		WZ1 = BE - 2,
		roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE),
	}

	paving(b, g)
	perimeter(b, g)
	yard(b, g)
	shell(b, F)
	portico(b, F)
	walls(b, F)
	Kit.room(b, "teller line", 0, tellers(b, F))
	Kit.room(b, "banking hall", 0, hall(b, F))
	Kit.room(b, "gallery", 1, gallery(b))
	Kit.room(b, "back office", 0, office(b))
	Kit.room(b, "security room", 0, security(b))
	lobby(b)
	Kit.room(b, "vault", 0, vault(b, F))
	Kit.room(b, "counting room", 0, counting(b, F))
	Kit.room(b, "guard hut", 0, hut(b, g))

	-- Inside boxes: the hall, under the gallery (the tellers' side with it), the gallery, the
	-- office, the security room, the lobby, the vault, the counting room.
	Kit.inside(b, X0 + IN, X1 - IN, FLOOR, FLOOR + TALL, Z0 + IN, GAL_Z, 0)
	Kit.inside(b, X0 + IN, X1 - IN, FLOOR, F2 - 0.6, GAL_Z, ZP - IW, 0)
	Kit.inside(b, X0 + IN, X1 - IN, F2, FLOOR + TALL, GAL_Z, ZP - IN, 1)
	Kit.inside(b, X0 + IN, OFFICE_X - IW, FLOOR, F2, ZP + IW, Z1 - IN, 0)
	Kit.inside(b, OFFICE_X + IW, -VX - IW, FLOOR, F2, ZP + IW, Z1 - IN, 0)
	Kit.inside(b, -VX + IW, VX - IW, FLOOR, F2, ZP + IW, VAULT_Z - VW, 0)
	Kit.inside(b, -VX + VW, VX - VW, FLOOR, F2, VAULT_Z + VW, Z1 - IN, 0)
	Kit.inside(b, VX + IW, X1 - IN, FLOOR, F2, ZP + IW, Z1 - IN, 0)

	cameras(b, g)

	-- Guards: two round the yard (the same ring, begun at opposite corners), one at the gate;
	-- then, last, the indoor loops (Career/Guards sends the men over its loops round the highest
	-- again, and of those the first listed): the hall, the corridor under the gallery, the lobby.
	local rx, rz0, rz1 = g.WX - 16, g.WZ0 + 18, g.WZ1 - 6
	Kit.route(b, 0.2, { { -rx, rz0 }, { rx, rz0 }, { rx, rz1 }, { -rx, rz1 } })
	Kit.route(b, 0.2, { { rx, rz1 }, { -rx, rz1 }, { -rx, rz0 }, { rx, rz0 } })
	Kit.route(b, 0.2, { { -6, g.WZ0 + 8 }, { 6, g.WZ0 + 8 }, { 6, g.WZ0 + 14 }, { -6, g.WZ0 + 14 } })
	Kit.route(b, FLOOR, { { -26, -7.4 }, { 26, -7.4 }, { 26, 0.6 }, { -26, 0.6 } })
	Kit.route(b, FLOOR, { { 16, 9.4 }, { 31, 9.4 }, { 31, 10.4 }, { 16, 10.4 } })
	Kit.route(b, FLOOR, { { -5, 18.2 }, { 5, 18.2 }, { 5, 20.4 }, { -5, 20.4 } })

	-- Corners (somewhere to cower), the front (cops, the alarm box), the leash (the plot).
	for _, p in
		{
			{ X0 + 1.4, FLOOR, Z0 + 1.4 },
			{ X1 - 1.4, FLOOR, Z0 + 1.4 },
			{ X0 + 1.4, FLOOR, ZP - 1.4 },
			{ X0 + 1.4, FLOOR, Z1 - 1.4 },
			{ X1 - 1.4, FLOOR, Z1 - 1.4 },
			{ X1 - 1.4, FLOOR, ZP - 1.4 },
			{ X0 + 1.4, F2, ZP - 1.4 },
			{ X1 - 1.4, F2, ZP - 1.4 },
		}
	do
		Kit.corner(b, p[1], p[2], p[3])
	end
	-- (Where `night career bank <word>` stands the tester: Career/ShopAlarm's debug.)
	house.stand = {
		go = Kit.facing(b, 0, 3.2, Z0 - 15, 0, Z0),
		door = Kit.facing(b, 0, FLOOR + 3, Z0 - 3, 0, Z0),
		hall = Kit.facing(b, 2, FLOOR + 3, Z0 + 4, -8, TELLER_Z),
		tellers = Kit.facing(b, -6, FLOOR + 3, TELLER_Z + 5, -6, TELLER_Z),
		vaultdoor = Kit.facing(b, 0, FLOOR + 3, ZP + 2.4, 0, VAULT_Z),
		vault = Kit.facing(b, 0, FLOOR + 3, VAULT_Z + 3, 0, Z1),
		office = Kit.facing(b, -27, FLOOR + 3, ZP + 4, -27, Z1),
		counting = Kit.facing(b, 25, FLOOR + 3, ZP + 3, 25, Z1),
		back = Kit.facing(b, 27, 3.2, Z1 + 8, 27, Z1),
		gate = Kit.facing(b, 0, 3.2, g.WZ0 - 14, 0, Z0),
		yard = Kit.facing(b, 0, 3.2, g.WZ0 + 12, 0, Z0),
		bay = Kit.facing(b, X1 + 18, 3.2, 30, X1, 30),
		lobby = Kit.facing(b, 0, FLOOR + 3, ZP + 2.4, 0, VAULT_Z),
		security = Kit.facing(b, -14, FLOOR + 3, 20, -18, 22),
		gallery = Kit.facing(b, 0, F2 + 3, 8.4, 0, Z0),
		undergallery = Kit.facing(b, 22, FLOOR + 3, 9.6, 30, 9.6),
	}
	house.front = Kit.facing(b, 0, FLOOR, Z0 - 4, 0, Z0)
	house.plot = { cf = plot.cf, size = plot.size }
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return Compound
