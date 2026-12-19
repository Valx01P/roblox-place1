-- ModuleScript → Server.Nights.Career.Neighborhood.Lab
-- The research lab (kind "Lab", tier 6; 2026-12-18, the owner: "it's also be cool if there was
-- a two story science lab building that you could rob, and it had a lab and the security have
-- like energy weapons, the laser rifle, plasma caster, and they have super strong armor"). The
-- hardest target in town: a modern two-storey research building in a fenced plot.
--   • Outside: a steel fence round the plot with a gate (its sliding leaf run back, a boom
--     barrier stood up) and a guard booth beside it; a car park in front and a service drive
--     down the right side to the loading shutter; a canopy over the glass entrance and a lit
--     emblem over that (no lettering anywhere); a cryogenic tank in the back corner; on the
--     roof two condensers, vents, the fume cupboards' stacks and a dish. Lot lamps, wall packs.
--   • Ground floor (64 × 44): the lobby (a reception desk, a row of badge gates), an admin
--     office and the director's office (a safe) either side of it; behind them the corridor,
--     and off it the server room, the stairwell (two flights round a spine wall, a landing
--     half way) with a lift's doors beside it (a look-alike: they don't open), and the loading
--     bay (the shutter, a back door, pallets, racks, a cage of gas bottles).
--   • Upper floor: the main laboratory behind a glass partition (benches with a microscope,
--     glassware, a centrifuge and analysers, two fume cupboards, a specimen fridge, and in the
--     middle of it the containment chamber, lit from its core, with its console), the test bay
--     next to it (the rig on its optical table, trolleys), the sample store (two more fridges),
--     and the secure vault behind a steel door (Key_CareerVault): the big safe, steel tables
--     and racks of the best of it. (With Lab.TALL the vault is in the basement: see below.)
--   • 10 cameras, 8 guard routes (four on the grounds, the lobby, the ground corridor, the
--     upper corridor, the laboratory), 2 safes. Nobody lives here: no people spots.
-- Its guards are Career/Guards' by the building's kind: "Lab" (a route each, as the estate's).
-- Its loot is Career/LootPlaces' "Lab" rules; its new kinds' looks are Career/LootLooks/Lab.
-- Built to come apart (Career/Demolish): every wall a panel in bands, the glass the kit's
-- panes, the upper floor and the roof in slabs no longer than 17 studs, the fence span by span.
--
-- Lab.ON = false: Lab.build builds nothing and answers nil (whoever places it leaves its plot
-- as it would be without it).
--
-- Lab.TALL (2026-12-18, the owner: "and also for the lab, maybe a way to get in via the roof
-- would be good, like you could make the lab building 3 stories actually, and with a basement
-- too, and it would be huge inside like it already is, with guards inside"). With it the same
-- building on the same plot is three storeys over a basement:
--   • The stairwell runs from the basement to the roof (two flights a storey round the spine
--     wall, as before), and the lift's doors stand on every floor.
--   • The basement (floor -1, dug with Kit.pit as the mansion's): the secure vault, bigger, behind
--     the steel door (Key_CareerVault) with the big safe, deposit lockers, racks and steel
--     tables; the reactor hall (a second chamber, two generator sets, switchgear) seen through
--     glass from the corridor; cold storage (fridges, dewars); the quarantine bay (two isolation
--     cells, a decontamination shower). The best of the loot is down here.
--   • The upper floor keeps the laboratory, the test bay and the sample store; the vault's old
--     room is a specimen store behind an ordinary door.
--   • The top floor: the clean laboratory under the skylight, the chief scientist's office, the
--     records room, a research office.
--   • The roof: flat and walked on, behind a parapet that collides. Ways in: the stair's head
--     (a steel door, locked: Kit.KEY), the skylight over the clean laboratory (six panes of the
--     kit's glass lying flat: break one and drop a storey, which costs nothing), and up from
--     outside the caged service ladder on the back wall (client Career/Ladders climbs it) or a
--     helicopter set down on the landing pad. The plant stands round those.
--   • 14 cameras, 12 guard routes (four on the grounds, one on the roof, then the seven indoors,
--     so any men over the routes are stood indoors, top floor first), 2 safes.
-- false: the two-storey lab exactly as it was (every line of it is kept below).
--
-- Plot frame (LandmarkKit): local -Z faces the street. The building keeps 14 studs behind it; a
-- deeper plot just gets a longer car park, a wider one wider side yards. Laid out for the
-- minimum plot, Lab.SIZE (120 × 100).

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local LabLooks = require(script.Parent.LabLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local ShopLooks = require(script.Parent.ShopLooks)

local Lab = {}

-- THE SWITCH (the header). false: no lab.
Lab.ON = true
Lab.SIZE = Vector2.new(120, 100) -- the least plot it's laid out for (across, deep)
-- THE OTHER SWITCH (the header). false: the two-storey lab with no basement, as it was.
Lab.TALL = true
local TALL = Lab.TALL

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.0 -- the ground floor above the ground
local H = 12 -- a storey, floor to ceiling
local SLAB = 1.0
local F2 = FLOOR + H + SLAB -- the upper floor (14)
local F3 = F2 + H + SLAB -- (TALL) the top floor (27)
local TOP = if TALL then F3 else F2 -- the highest floor
local ROOF = TOP + H + 0.8 -- the roof's top (26.8; TALL 39.8)
local BSMT = FLOOR - 13 -- (TALL) the basement's floor (-12): a storey under the ground floor
local BH = 12 -- (TALL) the basement, floor to ceiling: its walls end at the ground (0)
local BX0, BX1, BZ0, BZ1 = -32, 32, -8, 36 -- outside walls' centre lines
local LOBBY = 14 -- the lobby's side walls, x = ±14
local COR0, COR1 = 12, 18 -- the corridor's walls (z), both floors
local SX0, SX1 = -10, 2 -- the stairwell's side walls (x)
local LIFT_X, LIFT_Z = 9, 26 -- the lift shaft's east and north walls
local LAB_X = 10 -- upstairs: the laboratory west of this wall, the test bay east
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
-- The stair: flight A up the west half to the landing, flight B back down the east half's line
-- to the upper floor, a spine wall between them.
local STEPS = 8
local FA = { x0 = SX0 + 0.5, x1 = -4.5, z0 = 20, z1 = 30 }
local FB = { x0 = -3.5, x1 = SX1 - 0.5, z0 = 20, z1 = 30 }
local MID = FLOOR + (F2 - FLOOR) / 2 -- the landing
local WELL = { x0 = SX0 + IW, x1 = SX1 - IW, z0 = 20, z1 = BZ1 - IN } -- the hole in the upper floor
-- (TALL)
local VX = -4 -- basement: the vault west of this wall, the reactor hall east
local SKY = { x0 = -22, x1 = -6, z0 = -5, z1 = 7 } -- the skylight's hole in the roof
local KERB = 0.6 -- the upstand round it
local PH = 9.2 -- the stair's head on the roof, floor to ceiling
local LADDER_X = -26 -- the service ladder, on the back wall
local PAD = { x = 18, z = 8, r = 9 } -- the landing pad's ring
local LADDER_TAG = "CareerLadder" -- (client Career/Ladders stands a truss where a part has it)

local CLADDING = Color3.fromRGB(226, 229, 232)
local BASE = Color3.fromRGB(76, 80, 86)
local PLASTER = Color3.fromRGB(234, 236, 238)
local TRIM = Color3.fromRGB(58, 62, 68)
local TEAL = Color3.fromRGB(44, 150, 160)
local COLD = K.Cold
local STEEL = Color3.fromRGB(156, 160, 164)
local VAULT_WALL = Color3.fromRGB(150, 154, 160)
local STEEL_LEAF = Color3.fromRGB(110, 114, 120)
local OFFICE_LEAF = Color3.fromRGB(196, 200, 204)
local STAIR = Color3.fromRGB(140, 142, 146)
local LINO = Color3.fromRGB(186, 190, 192)
local CARD = Color3.fromRGB(170, 140, 98)
local POT = { pot = Color3.fromRGB(70, 72, 76), leaf = Color3.fromRGB(40, 84, 46) }

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function win(c: number, w: number?, bottom: number?, top: number?): Kit.Op
	return { c = c, w = w or 6, kind = "window", bottom = bottom or 2.6, top = top or 9 }
end
local function store(c: number, w: number): Kit.Op
	return { c = c, w = w, kind = "store", bottom = 0.05, top = 10 }
end

-- A run of the perimeter fence from local (ax, az) to (bx, bz): a post every 10 studs or less
-- with a cap, and a span between each pair: the mesh (see-through, solid), a top rail and a
-- strand of wire over it. Span by span, so a blast or a car takes what it hits.
local function fence(b: Kit.B, parent: Instance, ax: number, az: number, bx: number, bz: number)
	local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
	if len < 1 then
		return
	end
	local n = math.max(1, math.ceil(len / 10))
	local prev: Vector3? = nil
	for i = 0, n do
		local t = i / n
		local x, z = ax + (bx - ax) * t, az + (bz - az) * t
		Kit.column(b, parent, x, -0.4, z, 9.6, 0.4, STEEL, M.Metal).Name = "FencePost"
		local here = Kit.pos(b, x, 0, z)
		if prev then
			local up = Vector3.new(0, 4.5, 0)
			Parts.beam(parent, prev + up, here + up, 0.12, 8.2, C.Chainlink, M.DiamondPlate, {
				Name = "FenceMesh",
				Transparency = 0.5,
				CastShadow = false,
			})
			for j, y in { 8.7, 9.1 } do
				local at = Vector3.new(0, y, 0)
				Parts.beam(parent, prev + at, here + at, 0.14, 0.14, STEEL, M.Metal, {
					Name = if j == 1 then "FenceRail" else "FenceWire",
					CanCollide = j == 1,
					CastShadow = false,
				})
			end
		end
		prev = here
	end
end

-- A steel table for the best of it, `w` by `d`, its top 3 up: nx × nz spots on it.
local function steelTable(
	b: Kit.B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	nx: number,
	nz: number,
	loot: { CFrame }
)
	local look = { color = Color3.fromRGB(70, 74, 80), metal = true }
	if not LandmarkLooks.table(parent, Kit.cf(b, x, y, z), w, d, look) then
		Kit.box(b, parent, x - w / 2, x + w / 2, y + 2.75, y + 3, z - d / 2, z + d / 2, look.color, M.Metal, {
			Name = "Table",
		})
		for _, sx in { -1, 1 } do
			local lx = x + sx * (w / 2 - 0.4)
			Kit.box(b, parent, lx - 0.2, lx + 0.2, y, y + 2.75, z - d / 2 + 0.3, z + d / 2 - 0.3, look.color, M.Metal, {
				Name = "TableLeg",
			})
		end
	end
	Kit.grid(Kit.cf(b, x, y + 3, z), w - 1.2, d - 0.8, nx, nz, loot, b.rng)
	Kit.mark(loot, "table", nx * nz)
end

-- A storage rack (LabLooks.rack) at local (x, y, z) turned to `yaw`: a spot on its middle shelf
-- and one on the upper (marked "shelfrack"), and the bottom shelf's (marked "shelfrack/big").
local function rack(b: Kit.B, parent: Instance, x: number, y: number, z: number, yaw: number, loot: { CFrame })
	local cf = Kit.cf(b, x, y, z, yaw)
	LabLooks.rack(parent, cf, 6)
	table.insert(loot, cf * CFrame.new(-1.5, LabLooks.RACK[2], 0))
	table.insert(loot, cf * CFrame.new(1.5, LabLooks.RACK[3], 0))
	Kit.mark(loot, "shelfrack", 2)
	table.insert(loot, cf * CFrame.new(0, LabLooks.RACK[1], 0))
	Kit.mark(loot, "shelfrack/big")
end

-- A laboratory bench (LabLooks.bench) at local (x, y, z) turned to `yaw`, with what stands on
-- it: `things` are { kind, along }, `spots` the loot's places along it (marked "bench").
local function bench(
	b: Kit.B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	yaw: number,
	w: number,
	o: { [string]: any },
	things: { { any } },
	spots: { number },
	loot: { CFrame }
)
	local cf = Kit.cf(b, x, y, z, yaw)
	LabLooks.bench(parent, cf, w, o)
	local top = LabLooks.BENCH_TOP
	for _, t in things do
		local at = cf * CFrame.new(t[2], top, t[3] or 0)
		if t[1] == "microscope" then
			LabLooks.microscope(parent, at)
		elseif t[1] == "glassware" then
			LabLooks.glassware(parent, at)
		elseif t[1] == "centrifuge" then
			LabLooks.centrifuge(parent, at)
		elseif t[1] == "analyser" then
			LabLooks.analyser(parent, at)
		end
	end
	for _, along in spots do
		table.insert(loot, cf * CFrame.new(along, top, -0.2))
		Kit.mark(loot, "bench")
	end
end

-- Lab.TALL: the storeys it adds ------------------------------------------------------------------------------

-- The stair, basement to roof: the two flights and their landing on every storey, the spine
-- wall between them in a length a storey, a handrail up each flight, the rail at its head.
local function tallStairs(b: Kit.B)
	local shell = b.shell
	local levels = { BSMT, FLOOR, F2, F3, ROOF }
	for i = 1, #levels - 1 do
		local y0, y1 = levels[i], levels[i + 1]
		local mid = y0 + (y1 - y0) / 2
		local last = i == #levels - 1
		Kit.stairs(b, shell, FA, y0, mid, "+z", STEPS, STAIR, M.Concrete)
		Kit.stairs(b, shell, FB, mid, y1, "-z", STEPS, STAIR, M.Concrete)
		Kit.box(b, shell, SX0 + IW, SX1 - IW, mid - 0.6, mid, FA.z1, BZ1 - IN, STAIR, M.Concrete, { Name = "Landing" })
		Kit.box(b, shell, FA.x1, FB.x0, y0, if last then y1 + 3.4 else y1, FA.z0, FA.z1, PLASTER, M.SmoothPlastic, {
			Name = "Wall",
		})
		RoomLooks.handrail(
			shell,
			Kit.pos(b, FA.x1 - 0.25, y0 + 3.2, FA.z0),
			Kit.pos(b, FA.x1 - 0.25, mid + 3.2, FA.z1),
			0.22,
			STEEL
		)
		RoomLooks.handrail(
			shell,
			Kit.pos(b, FB.x0 + 0.25, mid + 3.2, FB.z1),
			Kit.pos(b, FB.x0 + 0.25, y1 + 3.2, FB.z0),
			0.22,
			STEEL
		)
	end
	Kit.dbox(b, shell, FA.x1 - 0.1, FB.x0 + 0.1, ROOF + 3.4, ROOF + 3.6, FA.z0 - 0.1, FA.z1, TRIM, M.Metal)
	Kit.rail(b, shell, SX0 + IW, FA.z0 + 0.15, FA.x1, FA.z0 + 0.15, ROOF, TRIM, "iron")
	-- (boxes in the nook under the basement's upper flight)
	if not LandmarkLooks.storedBoxes(b.interior, Kit.cf(b, -1, BSMT, 26.5), 3, 3, 2.4, CARD) then
		Kit.box(b, b.interior, -2.5, 0.5, BSMT, BSMT + 2.4, 25, 28, CARD, M.Cardboard, { Name = "Boxes" })
	end
end

-- The upper floor's back room, where the vault was: a specimen store.
local function specimenStore(b: Kit.B)
	local inner = b.interior
	local loot: { CFrame } = {}
	for i, x in { -29.5, -25.5, -21.5 } do
		local at = Kit.cf(b, x, F2, BZ1 - IN - 1.3)
		local shelf = if i == 2 then 3 else 2
		LabLooks.fridge(inner, at, { shelf = shelf })
		table.insert(loot, at * CFrame.new(0, if shelf == 3 then 3.43 else 2.08, -0.55))
		Kit.mark(loot, "fridge")
	end
	for _, z in { 22, 28.5 } do
		rack(b, inner, BX0 + IN + 1.05, F2, z, -math.pi / 2, loot)
	end
	bench(
		b,
		inner,
		SX0 - IW - LabLooks.BENCH_DEEP / 2,
		F2,
		27,
		math.pi / 2,
		8,
		{ shelf = true },
		{ { "analyser", 2.2 }, { "glassware", -0.4 } },
		{ -2.6, -3.5 },
		loot
	)
	LabLooks.stool(inner, Kit.cf(b, -14.4, F2, 29))
	LabLooks.trolley(inner, Kit.cf(b, -17, F2, 23.6))
	table.insert(loot, Kit.cf(b, -17, F2 + 2.97, 23.6))
	Kit.mark(loot, "trolley")
	Kit.ceiling(b, inner, -21, F2 + H, 27, 22, { color = COLD, brightness = 1.0 })
	Kit.room(b, "specimen store", 1, loot)
end

-- The basement: its floor and walls, the vault, the reactor hall, cold storage, the quarantine
-- bay. Everything in it lies under the ground: Career/Demolish never moves any of it.
local function tallBasement(b: Kit.B)
	local shell, inner = b.shell, b.interior
	local y = BSMT
	local top = BSMT + BH -- (its ceiling: the underside of the ground's slab)
	Kit.box(b, shell, BX0 - IN, BX1 + IN, y - 1, y, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "BasementFloor",
	})
	for _, f in
		{
			{ BX0 + IN, VX, BZ0 + IN, COR0, Color3.fromRGB(96, 100, 106), M.DiamondPlate }, -- the vault
			{ VX, BX1 - IN, BZ0 + IN, COR0, Color3.fromRGB(112, 114, 118), M.Concrete }, -- the reactor hall
			{ BX0 + IN, BX1 - IN, COR0, COR1, LINO, M.SmoothPlastic }, -- the corridor
			{ BX0 + IN, SX0, COR1, BZ1 - IN, Color3.fromRGB(206, 222, 232), M.SmoothPlastic }, -- cold storage
			{ SX1, BX1 - IN, COR1, BZ1 - IN, Color3.fromRGB(226, 228, 222), M.SmoothPlastic }, -- quarantine
		} :: { { any } }
	do
		Kit.dbox(b, shell, f[1], f[2], y, y + 0.04, f[3], f[4], f[5], f[6], { Name = "FloorFinish" })
	end
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, y, BH, -1, BASE, M.Concrete, VAULT_WALL, {})
	-- (the corridor's front wall: the vault's thick wall and its steel door, then the reactor
	-- hall's, with a door and two panes to look through)
	Kit.wall(b, {
		a = V(BX0 + IN, COR0),
		b = V(VX, COR0),
		y0 = y,
		h = BH,
		floor = -1,
		t = 1.0,
		color = VAULT_WALL,
		mat = M.Concrete,
		ops = {
			{
				c = -18,
				w = 5,
				kind = "door",
				style = "steel",
				doorKind = "Vault",
				key = Kit.KEY_VAULT,
				label = "Vault door",
				swing = -1,
				inside = -1,
				top = 8,
			},
		},
	})
	Kit.wall(b, {
		a = V(VX, COR0),
		b = V(BX1 - IN, COR0),
		y0 = y,
		h = BH,
		floor = -1,
		color = PLASTER,
		ops = {
			{
				c = 5,
				w = 4.2,
				kind = "door",
				label = "Reactor hall",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
			store(13.5, 7),
			store(22, 7),
		},
	})
	Kit.wall(b, {
		a = V(VX, BZ0 + IN),
		b = V(VX, COR0 - 0.5),
		y0 = y,
		h = BH,
		floor = -1,
		t = 1.0,
		color = VAULT_WALL,
		mat = M.Concrete,
	})
	Kit.wall(b, {
		a = V(BX0, COR1),
		b = V(BX1, COR1),
		y0 = y,
		h = BH,
		floor = -1,
		inset = IN,
		color = PLASTER,
		ops = {
			{
				c = -21,
				w = 4.2,
				kind = "door",
				label = "Cold storage",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
			{ c = -4, w = 11, kind = "arch", top = 10 },
			{
				c = 20,
				w = 4.2,
				kind = "door",
				label = "Quarantine bay",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
			store(27.5, 6),
		},
	})
	LabLooks.keypad(shell, Kit.cf(b, -14.2, y + 4, COR0 + 0.5, math.pi))

	-- The vault: the safe at the far wall, lockers down both sides, racks, three steel tables.
	local vaultLoot: { CFrame } = {}
	for _, x in { -26, -18, -10 } do
		steelTable(b, inner, x, y, 2.6, 4, 2.4, 2, 2, vaultLoot)
	end
	for _, x in { -27.5, -8.6 } do
		rack(b, inner, x, y, BZ0 + IN + 1.05, math.pi, vaultLoot)
		rack(b, inner, x, y, COR0 - 0.5 - 1.05, 0, vaultLoot)
	end
	LabLooks.depositWall(inner, Kit.cf(b, BX0 + IN + 0.6, y, 2, -math.pi / 2), 12)
	LabLooks.depositWall(inner, Kit.cf(b, VX - 0.5 - 0.6, y, 2, math.pi / 2), 12)
	Kit.safe(b, inner, -18, y, BZ0 + IN + 1.8, math.pi, 1.15)
	for _, x in { -25, -11 } do
		Kit.ceiling(b, inner, x, top, 2, 22, { color = COLD, brightness = 1.0 })
	end
	Kit.room(b, "secure vault", -1, vaultLoot)

	-- The reactor hall: the chamber and its console, two generator sets, the switchgear.
	local hallLoot: { CFrame } = {}
	local glow = Color3.fromRGB(150, 255, 170)
	LabLooks.reactor(inner, Kit.cf(b, 14, y, 2), { rise = BH - 9.3, glow = glow, range = 22 })
	LabLooks.console(inner, Kit.cf(b, 6.6, y, 2, math.pi / 2))
	Kit.dbox(b, shell, 8.4, 19.6, y + 0.04, y + 0.07, -3.6, 7.6, Color3.fromRGB(66, 68, 72), M.DiamondPlate, {
		Name = "ChamberDeck",
	})
	for _, e in
		{ { 8.4, 19.6, -3.9, -3.6 }, { 8.4, 19.6, 7.6, 7.9 }, { 8.1, 8.4, -3.9, 7.9 }, { 19.6, 19.9, -3.9, 7.9 } }
	do
		Kit.dbox(b, shell, e[1], e[2], y + 0.04, y + 0.08, e[3], e[4], Color3.fromRGB(226, 186, 52), M.SmoothPlastic, {
			Name = "HazardLine",
		})
	end
	LabLooks.generator(inner, Kit.cf(b, 25.6, y, 8.4, 0))
	LabLooks.generator(inner, Kit.cf(b, 25.6, y, -4.4, math.pi))
	LabLooks.switchgear(inner, Kit.cf(b, 5, y, BZ0 + IN + 0.9, math.pi), 6)
	LabLooks.pipeRun(inner, Kit.pos(b, 16.4, top - 1.3, 4.2), Kit.pos(b, 31, top - 1.3, 4.2), 1.3)
	LabLooks.pipeRun(inner, Kit.pos(b, 28.6, top - 2.2, -7), Kit.pos(b, 28.6, top - 2.2, 8), 2.2)
	steelTable(b, inner, -0.4, y, -3, 5, 2.4, 3, 1, hallLoot)
	LabLooks.trolley(inner, Kit.cf(b, 21, y, 2))
	table.insert(hallLoot, Kit.cf(b, 21, y + 2.97, 2))
	Kit.mark(hallLoot, "trolley")
	LabLooks.stool(inner, Kit.cf(b, 4.4, y, 3))
	for _, x in { 3, 25 } do
		Kit.ceiling(b, inner, x, top, 2, 24, { color = COLD, brightness = 0.9 })
	end
	Kit.room(b, "reactor hall", -1, hallLoot)

	-- Cold storage: four fridges, dewars, two racks.
	local coldLoot: { CFrame } = {}
	for i, x in { -29.5, -25.5, -21.5, -17.5 } do
		local at = Kit.cf(b, x, y, BZ1 - IN - 1.3)
		local shelf = if i % 2 == 0 then 3 else 2
		LabLooks.fridge(inner, at, { shelf = shelf })
		table.insert(coldLoot, at * CFrame.new(0, if shelf == 3 then 3.43 else 2.08, -0.55))
		Kit.mark(coldLoot, "fridge")
	end
	for _, z in { 22, 28.5 } do
		rack(b, inner, BX0 + IN + 1.05, y, z, -math.pi / 2, coldLoot)
	end
	for _, p in { { -12, 33.6 }, { -12, 30.4 }, { -12.4, 26.4 } } do
		LabLooks.dewar(inner, Kit.cf(b, p[1], y, p[2], math.pi / 2))
	end
	LabLooks.trolley(inner, Kit.cf(b, -15.6, y, 22))
	table.insert(coldLoot, Kit.cf(b, -15.6, y + 2.97, 22))
	Kit.mark(coldLoot, "trolley")
	Kit.ceiling(b, inner, -21, top, 27, 22, { color = Color3.fromRGB(206, 232, 255), brightness = 1.0 })
	Kit.room(b, "cold storage", -1, coldLoot)

	-- The quarantine bay: two isolation cells on the east wall, a bench, the shower behind the lift.
	local bayLoot: { CFrame } = {}
	for _, z in { 22.6, 31 } do
		local at = Kit.cf(b, BX1 - IN - 3, y, z, math.pi / 2)
		LabLooks.isolationCell(inner, at, 7, 6)
		table.insert(bayLoot, at * CFrame.new(1.3, LabLooks.CELL_PLINTH, 0.4))
		Kit.mark(bayLoot, "cell")
	end
	bench(
		b,
		inner,
		15,
		y,
		BZ1 - IN - LabLooks.BENCH_DEEP / 2,
		0,
		8,
		{ shelf = true, sink = -2.6 },
		{ { "analyser", 2.2 }, { "microscope", 0.2 } },
		{ -1.0, 3.5 },
		bayLoot
	)
	LabLooks.stool(inner, Kit.cf(b, 15.4, y, 32))
	LabLooks.deconShower(inner, Kit.cf(b, 5.6, y, BZ1 - IN - 1.3))
	LabLooks.trolley(inner, Kit.cf(b, 12.4, y, 21.6))
	table.insert(bayLoot, Kit.cf(b, 12.4, y + 2.97, 21.6))
	Kit.mark(bayLoot, "trolley")
	Kit.ceiling(b, inner, 19, top, 27, 24, { color = COLD, brightness = 1.0 })
	Kit.room(b, "quarantine bay", -1, bayLoot)

	-- The corridor: its lights, the services along its ceiling.
	for _, x in { -17, 17 } do
		Kit.ceiling(b, inner, x, top, 15, 22, { panel = Vector3.new(4, 0.15, 1), color = COLD, brightness = 1.0 })
	end
	Kit.ceiling(b, inner, -4, top, 27, 24, { color = COLD, brightness = 1.0 })
	for _, x in { -30, -15, 0, 15 } do
		LabLooks.pipeRun(inner, Kit.pos(b, x, top - 1.2, 16.6), Kit.pos(b, x + 15, top - 1.2, 16.6), 1.2)
	end
end

-- The top floor: its outside walls and its rooms.
local function tallTop(b: Kit.B)
	local shell, inner = b.shell, b.interior
	local y = F3
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, y, H, 2, CLADDING, M.Metal, PLASTER, {
		front = {
			win(-27, 6, 4.2, 9.6),
			win(-20, 6, 4.2, 9.6),
			win(-13, 6, 4.2, 9.6),
			win(-6, 6, 4.2, 9.6),
			win(1, 6, 4.2, 9.6),
			win(16, 6, 2.6, 9.6),
			win(24, 6, 2.6, 9.6),
		},
		back = { win(-18, 6, 4.2, 9.6), win(-4, 5, 3, 9), win(16, 6, 2.6, 9), win(25, 6, 2.6, 9) },
		left = { win(2, 6, 4.2, 9.6), win(15, 4), win(27, 5, 4.4, 8.4) },
		right = { win(2, 6, 2.6, 9.6), win(15, 4), win(27, 6, 2.6, 9) },
	})
	Kit.wall(b, {
		a = V(BX0 + IN, COR0),
		b = V(BX1 - IN, COR0),
		y0 = y,
		h = H,
		floor = 2,
		color = PLASTER,
		ops = {
			store(-27.5, 7),
			store(-20, 7),
			{
				c = -14,
				w = 4.6,
				kind = "door",
				style = "glass",
				label = "Clean laboratory",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
			},
			store(-8, 7),
			store(-0.5, 7),
			store(6, 5),
			{
				c = 21,
				w = 4.2,
				kind = "door",
				label = "Chief scientist",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = OFFICE_LEAF,
			},
		},
	})
	Kit.wall(b, { a = V(LAB_X, BZ0 + IN), b = V(LAB_X, COR0 - IW), y0 = y, h = H, floor = 2, color = PLASTER })
	Kit.wall(b, {
		a = V(BX0 + IN, COR1),
		b = V(BX1 - IN, COR1),
		y0 = y,
		h = H,
		floor = 2,
		color = PLASTER,
		ops = {
			{
				c = -21,
				w = 4.2,
				kind = "door",
				label = "Records",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = OFFICE_LEAF,
			},
			{ c = -4, w = 11, kind = "arch", top = 10 },
			{ c = 20, w = 4.2, kind = "door", label = "Research office", swing = 1, leaf = OFFICE_LEAF },
		},
	})
	LabLooks.keypad(shell, Kit.cf(b, -10.6, y + 4, COR0 + IW, math.pi), Color3.fromRGB(90, 230, 130))

	-- The clean laboratory, under the skylight (the floor under it is left clear: it's the way in).
	local labLoot: { CFrame } = {}
	local wallZ = BZ0 + IN + LabLooks.BENCH_DEEP / 2
	bench(
		b,
		inner,
		-26,
		y,
		wallZ,
		math.pi,
		8,
		{},
		{ { "analyser", 2.6 }, { "glassware", -0.2 } },
		{ -2.2, -3.3 },
		labLoot
	)
	bench(
		b,
		inner,
		-15,
		y,
		wallZ,
		math.pi,
		8,
		{ sink = -2.6 },
		{ { "microscope", 2.6 }, { "centrifuge", 0.4 } },
		{ -1.0 },
		labLoot
	)
	bench(
		b,
		inner,
		-4,
		y,
		wallZ,
		math.pi,
		8,
		{},
		{ { "glassware", 2.4 }, { "analyser", -1.4 } },
		{ 0.6, -3.3 },
		labLoot
	)
	bench(b, inner, -24.5, y, 3.5, math.pi / 2, 7, { island = true }, { { "centrifuge", -2.2 } }, { 0.4 }, labLoot)
	bench(
		b,
		inner,
		0,
		y,
		2.5,
		math.pi / 2,
		7,
		{ island = true },
		{ { "microscope", 2.4 }, { "glassware", -1.8, 0.2 } },
		{ 0.2, 1.3 },
		labLoot
	)
	for _, p in { { -22.4, 2 }, { -26.6, 5 }, { 2.2, 1 }, { -2.2, 4.4 } } do
		LabLooks.stool(inner, Kit.cf(b, p[1], y, p[2]))
	end
	for _, z in { -2.5, 5 } do
		local at = Kit.cf(b, BX0 + IN + 1.45, y, z, -math.pi / 2)
		LabLooks.fumeCupboard(inner, at, 6, { duct = H - 8.6 })
		table.insert(labLoot, at * CFrame.new(0, 3.3, -0.3))
		Kit.mark(labLoot, "fume")
	end
	for _, z in { -3.4, 4.6 } do
		local at = Kit.cf(b, LAB_X - IW - 1.4, y, z, math.pi / 2)
		LabLooks.gloveBox(inner, at)
		table.insert(labLoot, at * CFrame.new(2.1, LabLooks.GLOVEBOX_TOP, -1.05))
		Kit.mark(labLoot, "glovebox")
	end
	-- (the floor under the skylight: an inlay, and nothing stood on it)
	Kit.dbox(
		b,
		shell,
		SKY.x0 + 1,
		SKY.x1 - 1,
		y,
		y + 0.03,
		SKY.z0 + 1,
		SKY.z1 - 1,
		Color3.fromRGB(190, 214, 220),
		M.SmoothPlastic,
		{
			Name = "Inlay",
		}
	)
	for _, x in { -27, 4 } do
		Kit.ceiling(b, inner, x, y + H, 2, 24, { color = COLD, brightness = 1.1 })
	end
	Kit.room(b, "clean laboratory", 2, labLoot)

	-- The chief scientist's office; the research office.
	local chief = Kit.furnish(b, inner, "office", LAB_X, BX1, BZ0, COR0, y, 2)
	Kit.room(b, "chief scientist's office", 2, chief.loot, {}, chief.big)
	Kit.ceiling(b, inner, 21, y + H, 2, 22, { color = COLD, brightness = 1.0 })
	local research = Kit.furnish(b, inner, "office", LIFT_X, BX1, COR1, BZ1, y, 2)
	Kit.room(b, "research office", 2, research.loot, {}, research.big)
	Kit.ceiling(b, inner, 20, y + H, 27, 24, { color = COLD, brightness = 1.0 })
	if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, 5.5, y, 33.6), 3, 3, 2.4, CARD) then
		Kit.box(b, inner, 4, 7, y, y + 2.4, 32.1, 35.1, CARD, M.Cardboard, { Name = "Boxes" })
	end

	-- The records room: archive bays in two rows, a reading table, a rack.
	local recLoot: { CFrame } = {}
	for _, x in { -27, -18 } do
		LabLooks.archive(inner, Kit.cf(b, x, y, BZ1 - IN - 1.2, 0), 8)
		LabLooks.archive(inner, Kit.cf(b, x, y, 27.6, math.pi), 8)
	end
	steelTable(b, inner, -14.6, y, 21.6, 5, 2.4, 3, 1, recLoot)
	rack(b, inner, BX0 + IN + 1.05, y, 22, -math.pi / 2, recLoot)
	LabLooks.stool(inner, Kit.cf(b, -14.6, y, 24))
	Kit.ceiling(b, inner, -21, y + H, 24, 22, { color = COLD, brightness = 1.0 })
	Kit.room(b, "records room", 2, recLoot)

	-- The halls: lights, somewhere to sit, a board, a plant.
	for _, x in { -17, 17 } do
		Kit.ceiling(b, inner, x, y + H, 15, 22, { panel = Vector3.new(4, 0.15, 1), color = COLD, brightness = 1.0 })
	end
	Kit.ceiling(b, inner, -4, y + H, 27, 24, { color = COLD, brightness = 1.0 })
	LandmarkLooks.seats(inner, Kit.cf(b, 12, y, COR1 - IW - 0.8, 0), 6, TEAL)
	LandmarkLooks.noticeBoard(
		inner,
		Kit.cf(b, 27, y + 6, COR1 - IW, 0),
		5,
		3.2,
		{ { -1.4, 0.4, 1.6, 2.0 }, { 0.5, -0.3, 1.4, 1.8 }, { 1.9, 0.6, 1.0, 1.4 } },
		{ cork = Color3.fromRGB(170, 140, 100), frame = TRIM, paper = Color3.fromRGB(236, 236, 230), accent = TEAL }
	)
	LandmarkLooks.planter(inner, Kit.cf(b, BX0 + IN + 1.2, y, 16.6), POT)
end

-- The roof: the stair's head and its door, the skylight and its panes, the service ladder up
-- the back wall, the landing pad.
local function tallRoof(b: Kit.B)
	local shell = b.shell
	-- The stair's head: four walls on the stairwell's lines, a steel door to the roof.
	Kit.shell(b, (SX0 + SX1) / 2, (COR1 + BZ1) / 2, SX1 - SX0, BZ1 - COR1, ROOF, PH, 3, CLADDING, M.Metal, PLASTER, {
		front = {
			{
				c = -1,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Roof door",
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
		},
	})
	Kit.box(b, shell, SX0 - 0.9, SX1 + 0.9, ROOF + PH, ROOF + PH + 0.5, COR1 - 0.9, BZ1 + 0.7, TRIM, M.Metal, {
		Name = "Roof",
		CastShadow = true,
	})
	Kit.dbox(b, shell, SX0 - 1, SX1 + 1, ROOF + PH + 0.5, ROOF + PH + 0.64, COR1 - 1, BZ1 + 0.8, STEEL, M.Metal)
	Kit.dbox(
		b,
		shell,
		-1.6,
		-0.4,
		ROOF + 8.3,
		ROOF + 8.6,
		COR1 - IN - 0.3,
		COR1 - IN,
		TRIM,
		M.Metal,
		{ Name = "LampBody" }
	)
	Kit.dbox(b, shell, -1.5, -0.5, ROOF + 8.2, ROOF + 8.3, COR1 - IN - 0.28, COR1 - IN - 0.04, COLD, M.Neon, {
		Name = "Led",
	})
	Kit.ceiling(b, b.interior, -4, ROOF + PH, 27, 18, { color = COLD, brightness = 0.9 })

	-- The skylight: its frame, and six panes of the building's own glass lying on it (Career/
	-- Handling breaks one as it breaks a window; a pane that's gone is a hole to drop through).
	local w, d = SKY.x1 - SKY.x0, SKY.z1 - SKY.z0
	local nx, nz = 3, 2
	LabLooks.skylight(shell, Kit.cf(b, (SKY.x0 + SKY.x1) / 2, ROOF, (SKY.z0 + SKY.z1) / 2), w, d, nx, nz, KERB)
	for i = 1, nx do
		for j = 1, nz do
			local pane = Kit.box(
				b,
				b.windowsFolder,
				SKY.x0 + w * (i - 1) / nx,
				SKY.x0 + w * i / nx,
				ROOF + KERB + 0.02,
				ROOF + KERB + 0.22,
				SKY.z0 + d * (j - 1) / nz,
				SKY.z0 + d * j / nz,
				C.Glass,
				M.Glass,
				{ Name = "Skylight", Transparency = 0.55, CastShadow = false }
			)
			CollectionService:AddTag(pane, "CareerWindow")
			pane:SetAttribute("HouseId", b.id)
			pane:SetAttribute("Floor", 2)
			pane:SetAttribute("Inward", -Vector3.yAxis)
			pane:SetAttribute("GlassHealth", 1) -- (one blow or one round: it's the way in)
			table.insert(b.house.windows, pane)
		end
	end

	-- The service ladder: its rails, rungs and cage (trim), and the mark the climb is stood on
	-- (2 across and an even number of studs long, its top a short step over the roof).
	local wall = BZ1 + IN
	LabLooks.ladder(shell, Kit.cf(b, LADDER_X, 0.2, wall), ROOF + 3.4 - 0.2, 2.3, 9)
	local long = 2 * math.ceil((ROOF + 0.5 + 1) / 2)
	local mark = Kit.dbox(
		b,
		shell,
		LADDER_X - 1,
		LADDER_X + 1,
		ROOF + 0.5 - long,
		ROOF + 0.5,
		wall + 0.2,
		wall + 2.2,
		STEEL,
		M.Metal,
		{ Name = "LadderClimb", Transparency = 1 }
	)
	CollectionService:AddTag(mark, LADDER_TAG)
	-- (a plate to step off onto, through the parapet's gap)
	Kit.dbox(
		b,
		shell,
		LADDER_X - 1.5,
		LADDER_X + 1.5,
		ROOF,
		ROOF + 0.06,
		wall - 1.6,
		wall + 0.3,
		STEEL,
		M.DiamondPlate,
		{
			Name = "StepPlate",
		}
	)

	LabLooks.helipad(shell, Kit.cf(b, PAD.x, ROOF, PAD.z), PAD.r)
end

function Lab.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Lab.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Lab",
		name = "the research lab",
		kind = "Lab",
		tier = 6,
		floors = if TALL then 3 else 2,
		basement = TALL,
		seed = 7643,
		trim = TRIM,
	})
	local house = b.house
	-- Anchor the building to the back of the plot (a deeper plot gets a longer car park).
	local oz = D / 2 - 50
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge (50)
	local XE = W / 2 -- its side edges
	local FX, FZ0, FZ1 = XE - 2, FE + 2, BE - 2 -- the fence's lines
	local GATE = 8 -- the gateway is x -8..8
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local shell, inner, grounds = b.shell, b.interior, b.grounds

	if TALL then
		-- (the basement's hole, dry: all of the packing lies under the lot, the drive and the walks)
		Kit.pit(b, grounds, BX0 - IN, BX1 + IN, BSMT - 1, 2, BZ0 - IN, BZ1 + IN, {
			x0 = 4.4,
			x1 = 4.4,
			z0 = 4.4,
			z1 = 4.4,
			y = 4.4,
		}, K.Concrete, M.Concrete)
	end

	-- Ground: the car park, the service drive, the walks. ------------------------------------------
	Kit.slab(b, grounds, -XE, XE, FE, BZ0 - 6, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	Kit.slab(b, grounds, BX1 + IN, XE, BZ0 - 6, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Drive" })
	Kit.slab(b, grounds, -XE, BX0 - IN, BZ0 - 6, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, BZ1 + IN, BE, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, BX0 - IN, BX1 + IN, BZ0 - 6, BZ0 - IN, 0.5, 1.5, K.Concrete, M.Concrete, nil, {
		Name = "Sidewalk",
	})
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, -GATE - 2, GATE + 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	-- (the bays either side of the drive in, a wheel stop at the head of each)
	for _, side in { -1, 1 } do
		local x0 = if side < 0 then -FX + 2 else 22
		local n = math.max(1, math.floor(((if side < 0 then -14 else FX - 2) - x0) / 6))
		for i = 0, n do
			local x = x0 + i * 6
			Kit.stripe(b, grounds, x - 0.15, x + 0.15, FZ0 + 1.5, FZ0 + 13, 0.2)
			if i < n then
				OutLooks.wheelStop(grounds, Kit.cf(b, x + 3, 0.2, FZ0 + 2.8), 4.4)
			end
		end
	end
	Kit.box(b, grounds, BX1 + IN, BX1 + 3.4, 0.2, 0.7, 21, 33, K.Concrete, M.Concrete, { Name = "Dock" })

	-- The fence, the gate, the booth. ---------------------------------------------------------------
	fence(b, grounds, -FX, FZ0, -GATE - 1, FZ0)
	fence(b, grounds, GATE + 1, FZ0, FX, FZ0)
	fence(b, grounds, -FX, FZ0, -FX, FZ1)
	fence(b, grounds, FX, FZ0, FX, FZ1)
	fence(b, grounds, -FX, FZ1, FX, FZ1)
	for _, sx in { -1, 1 } do
		local x = sx * (GATE + 0.5)
		Kit.box(b, grounds, x - 0.5, x + 0.5, -0.4, 10, FZ0 - 0.5, FZ0 + 0.5, TRIM, M.Metal, { Name = "GatePost" })
		Kit.dbox(b, grounds, x - 0.6, x + 0.6, 10, 10.2, FZ0 - 0.6, FZ0 + 0.6, STEEL, M.Metal)
		Kit.dbox(
			b,
			grounds,
			x - 0.25,
			x + 0.25,
			10.2,
			10.7,
			FZ0 - 0.25,
			FZ0 + 0.25,
			Color3.fromRGB(255, 178, 60),
			M.Neon,
			{
				Name = "Led",
			}
		)
	end
	Kit.dbox(b, grounds, -GATE, GATE, 0.2, 0.26, FZ0 + 0.8, FZ0 + 1.1, STEEL, M.Metal, { Name = "GateTrack" })
	do
		-- (the sliding leaf, run back along the inside of the fence: a frame and its pickets)
		local leaf = Parts.model("SlidingGate", grounds)
		leaf:SetAttribute("PropLook", "build")
		local z = FZ0 + 0.95
		local x0, x1 = -GATE - 16.6, -GATE - 0.6
		leaf.PrimaryPart = Kit.dbox(b, leaf, x0, x1, 0.5, 0.9, z - 0.15, z + 0.15, TRIM, M.Metal, { Name = "GateRail" })
		Kit.dbox(b, leaf, x0, x1, 8.2, 8.6, z - 0.15, z + 0.15, TRIM, M.Metal, { Name = "GateRail" })
		for _, x in { x0 + 0.2, x1 - 0.2 } do
			Kit.dbox(b, leaf, x - 0.2, x + 0.2, 0.3, 8.8, z - 0.2, z + 0.2, TRIM, M.Metal, { Name = "GateStile" })
		end
		for i = 1, 7 do
			local x = x0 + i * 2
			Kit.dbox(b, leaf, x - 0.07, x + 0.07, 0.9, 8.2, z - 0.07, z + 0.07, STEEL, M.Metal, { Name = "GatePicket" })
		end
		for _, x in { x0 + 2, x1 - 2 } do
			Parts.deco(leaf, Vector3.new(0.3, 0.5, 0.5), Kit.cf(b, x, 0.4, z), Color3.fromRGB(30, 32, 36), M.Metal, {
				Name = "GateWheel",
				Shape = Enum.PartType.Cylinder,
			})
		end
	end
	LabLooks.barrier(grounds, Kit.cf(b, GATE - 0.2, 0.2, FZ0 + 4, math.pi), 13, 80)
	-- The booth: 8 × 8, a window to the drive and one to the street, its door at the back.
	local bx, bz = GATE + 6, FZ0 + 7 -- its middle
	local BF = 0.6 -- its floor
	Kit.box(b, shell, bx - 4.4, bx + 4.4, -0.6, BF, bz - 4.4, bz + 4.4, K.Concrete, M.Concrete, { Name = "BoothFloor" })
	Kit.shell(b, bx, bz, 8, 8, BF, 8.4, 0, CLADDING, M.Metal, PLASTER, {
		front = { { c = bx, w = 5, kind = "window", bottom = 2.8, top = 6.8 } },
		left = { { c = bz, w = 5, kind = "window", bottom = 2.8, top = 6.8 } },
		back = { { c = bx + 1, w = 3.6, kind = "door", doorKind = "Back", label = "Booth door", leaf = BASE } },
	})
	Kit.box(b, shell, bx - 5, bx + 5, BF + 8.4, BF + 8.9, bz - 5.4, bz + 5, TRIM, M.Metal, { Name = "BoothRoof" })
	Kit.dbox(b, shell, bx - 5.1, bx + 5.1, BF + 8.9, BF + 9.05, bz - 5.5, bz + 5.1, STEEL, M.Metal)
	local boothLoot: { CFrame } = {}
	if
		ShopLooks.cctv(
			inner,
			Kit.cf(b, bx - 4 + IN + 1.2, BF, bz, -math.pi / 2),
			5,
			{ -1, 0.8 },
			Color3.fromRGB(70, 74, 80)
		)
	then
		table.insert(boothLoot, Kit.cf(b, bx - 4 + IN + 1.3, BF + 2.7, bz + 2.0, -math.pi / 2))
	else
		Kit.box(b, inner, bx - 3.6, bx - 1.4, BF + 2.5, BF + 2.7, bz - 2.5, bz + 2.5, BASE, M.Metal, { Name = "Desk" })
		table.insert(boothLoot, Kit.cf(b, bx - 2.5, BF + 2.7, bz + 1.6, -math.pi / 2))
	end
	Kit.mark(boothLoot, "desk")
	LabLooks.stool(inner, Kit.cf(b, bx - 0.6, BF, bz - 0.4))
	Kit.ceiling(b, inner, bx, BF + 8.4, bz, 14, { panel = Vector3.new(2, 0.15, 1), color = COLD, brightness = 0.9 })
	Kit.room(b, "guard booth", 0, boothLoot)

	-- The building: foundation, floors, the upper floor and the roof in slabs. ------------------------
	if TALL then
		-- (over the basement: the ground's slab, with the stair's well through it. Every piece of it
		-- is a "Foundation": Career/Demolish never moves one.)
		Kit.slab(b, shell, BX0 - IN, BX1 + IN, BZ0 - IN, BZ1 + IN, FLOOR - 0.2, 0.8, K.Concrete, M.Concrete, { WELL }, {
			Name = "Foundation",
		})
	else
		Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
			Name = "Foundation",
		})
	end
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	local lino = LINO
	local dark = Color3.fromRGB(96, 100, 106)
	for _, f in
		{
			{ -LOBBY, LOBBY, BZ0 - IN, COR0, Color3.fromRGB(214, 216, 218), M.Marble }, -- the lobby
			{ BX0 - IN, -LOBBY, BZ0 - IN, COR0, K.Carpet, M.Fabric }, -- the admin office
			{ LOBBY, BX1 + IN, BZ0 - IN, COR0, K.Carpet, M.Fabric }, -- the director's
			{ BX0 - IN, BX1 + IN, COR0, COR1, lino, M.SmoothPlastic }, -- the corridor
			{ BX0 - IN, SX0, COR1, BZ1 + IN, dark, M.DiamondPlate }, -- the server room
			{ SX0, BX1 + IN, COR1, BZ1 + IN, K.Concrete, M.Concrete }, -- the stair, the bay
		} :: { { any } }
	do
		if TALL and f[1] == SX0 then
			-- (the stair's and the bay's: round the well, and named as the slab under it)
			Kit.slab(b, shell, f[1], f[2], f[3], f[4], FLOOR, 0.2, f[5], f[6], { WELL }, { Name = "Foundation" })
		else
			Kit.box(b, shell, f[1], f[2], FLOOR - 0.2, FLOOR, f[3], f[4], f[5], f[6], { Name = "Floor" })
		end
	end
	-- The upper floor: slabs on the rooms' lines, each the colour of the room over it, with the
	-- stair's well left out.
	local xs = { BX0 - IN, -21, SX0, SX1, LAB_X, 21, BX1 + IN }
	local zs = { BZ0 - IN, 2, COR0, COR1, 27, BZ1 + IN }
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
			local color, mat = lino, M.SmoothPlastic
			if cz < COR0 then
				if cx < LAB_X then
					color, mat = Color3.fromRGB(198, 206, 210), M.SmoothPlastic -- the laboratory
				else
					color, mat = Color3.fromRGB(232, 234, 236), M.SmoothPlastic -- the test bay
				end
			elseif cz > COR1 then
				if cx < SX0 then
					if not TALL then
						color, mat = dark, M.DiamondPlate -- the vault
					end
				elseif cx < SX1 then
					color, mat = K.Concrete, M.Concrete -- the stair's head
				end
			end
			Kit.slab(b, shell, xs[i], xs[i + 1], zs[j], zs[j + 1], F2, SLAB, color, mat, { WELL }, { Name = "Slab" })
			if TALL then
				-- (the top floor, on the same lines: the clean laboratory, the offices' carpet, the halls)
				local c3, m3 = lino, M.SmoothPlastic
				if cz < COR0 then
					if cx < LAB_X then
						c3 = Color3.fromRGB(214, 220, 222)
					else
						c3, m3 = K.Carpet, M.Fabric
					end
				elseif cz > COR1 then
					if cx > LIFT_X then
						c3, m3 = K.Carpet, M.Fabric
					elseif cx > SX0 and cx < SX1 then
						c3, m3 = K.Concrete, M.Concrete
					end
				end
				Kit.slab(b, shell, xs[i], xs[i + 1], zs[j], zs[j + 1], F3, SLAB, c3, m3, { WELL }, { Name = "Slab" })
			end
		end
	end
	local rx = { BX0 - IN, -16, 0, 16, BX1 + IN }
	local rz = { BZ0 - IN, 6.5, 21.5, BZ1 + IN }
	local roofColor = Color3.fromRGB(206, 208, 206)
	for i = 1, #rx - 1 do
		for j = 1, #rz - 1 do
			if TALL then
				-- (with the stair's well and the skylight's hole through it)
				Kit.slab(
					b,
					shell,
					rx[i],
					rx[i + 1],
					rz[j],
					rz[j + 1],
					ROOF,
					0.8,
					roofColor,
					M.Concrete,
					{ WELL, SKY },
					{
						Name = "Roof",
					}
				)
			else
				Kit.box(
					b,
					shell,
					rx[i],
					rx[i + 1],
					F2 + H,
					ROOF,
					rz[j],
					rz[j + 1],
					roofColor,
					M.Concrete,
					{ Name = "Roof" }
				)
			end
		end
	end
	-- (the parapet and its coping, in lengths; a teal line where the storeys meet)
	if TALL then
		-- (the roof is walked on: its parapet collides. No length of it where the ladder comes over
		-- the back, nor where the stair's head stands on the back wall's line.)
		local function length(x0: number, x1: number, z0: number, z1: number)
			local alongX = (x1 - x0) > (z1 - z0)
			Kit.box(b, shell, x0, x1, ROOF, ROOF + 2.2, z0, z1, CLADDING, M.Metal, { Name = "Parapet" })
			Kit.dbox(
				b,
				shell,
				x0 - (if alongX then 0 else 0.15),
				x1 + (if alongX then 0 else 0.15),
				ROOF + 2.2,
				ROOF + 2.4,
				z0 - (if alongX then 0.15 else 0),
				z1 + (if alongX then 0.15 else 0),
				TRIM,
				M.Metal
			)
		end
		for i = 1, #rx - 1 do
			length(rx[i], rx[i + 1], BZ0 - IN - 0.3, BZ0 - IN + 0.3)
			for _, y in { F2, F3 } do
				Kit.dbox(b, shell, rx[i], rx[i + 1], y - 1.1, y - 0.5, BZ0 - IN - 0.12, BZ0 - IN, TEAL, M.Metal)
			end
		end
		for _, r in
			{
				{ BX0 - IN, LADDER_X - 1.5 },
				{ LADDER_X + 1.5, -16 },
				{ -16, SX0 - 0.7 },
				{ SX1 + 0.7, 16 },
				{ 16, BX1 + IN },
			}
		do
			length(r[1], r[2], BZ1 + IN - 0.3, BZ1 + IN + 0.3)
		end
		for j = 1, #rz - 1 do
			for _, x in { BX0 - IN, BX1 + IN } do
				length(x - 0.3, x + 0.3, rz[j], rz[j + 1])
			end
		end
	else
		for i = 1, #rx - 1 do
			for _, z in { BZ0 - IN, BZ1 + IN } do
				Kit.dbox(b, shell, rx[i], rx[i + 1], ROOF, ROOF + 2.2, z - 0.3, z + 0.3, CLADDING, M.Metal)
				Kit.dbox(b, shell, rx[i], rx[i + 1], ROOF + 2.2, ROOF + 2.4, z - 0.45, z + 0.45, TRIM, M.Metal)
			end
			Kit.dbox(b, shell, rx[i], rx[i + 1], F2 - 1.1, F2 - 0.5, BZ0 - IN - 0.12, BZ0 - IN, TEAL, M.Metal)
		end
		for j = 1, #rz - 1 do
			for _, x in { BX0 - IN, BX1 + IN } do
				Kit.dbox(b, shell, x - 0.3, x + 0.3, ROOF, ROOF + 2.2, rz[j], rz[j + 1], CLADDING, M.Metal)
				Kit.dbox(b, shell, x - 0.45, x + 0.45, ROOF + 2.2, ROOF + 2.4, rz[j], rz[j + 1], TRIM, M.Metal)
			end
		end
	end

	-- Outside walls. ---------------------------------------------------------------------------------
	local steelLeaf = STEEL_LEAF
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, FLOOR, H, 0, BASE, M.Concrete, PLASTER, {
		front = {
			win(-27),
			win(-19.5),
			store(-9.5, 7),
			{ c = 0, w = 5, kind = "door", style = "glass", doorKind = "Front", key = Kit.KEY, label = "Front door" },
			store(9.5, 7),
			win(19.5),
			win(27),
		},
		back = {
			{
				c = 14,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Loading bay door",
				leaf = steelLeaf,
				leafMaterial = M.Metal,
			},
		},
		left = { win(2), win(15, 4) },
		right = {
			win(2),
			{
				c = 15,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Staff door",
				leaf = steelLeaf,
				leafMaterial = M.Metal,
			},
			{ c = 27, w = 10, kind = "gap", bottom = 0, top = 9.6, sill = false },
		},
	})
	-- (the loading shutter in its gap: the curtain, its ribs, the guides, the hood, a kick plate)
	Kit.box(b, shell, BX1 - 0.15, BX1 + 0.15, FLOOR, FLOOR + 9.6, 22, 32, STEEL, M.Metal, { Name = "Shutter" })
	for i = 1, 7 do
		Kit.dbox(b, shell, BX1 + 0.15, BX1 + 0.2, FLOOR + i * 1.2 - 0.04, FLOOR + i * 1.2 + 0.04, 22, 32, TRIM, M.Metal)
	end
	for _, z in { 21.8, 32.2 } do
		Kit.dbox(b, shell, BX1 + IN, BX1 + IN + 0.3, FLOOR, FLOOR + 9.8, z - 0.2, z + 0.2, TRIM, M.Metal)
	end
	Kit.dbox(b, shell, BX1 + IN, BX1 + IN + 0.9, FLOOR + 9.6, FLOOR + 10.6, 21.4, 32.6, TRIM, M.Metal)
	Kit.dbox(b, shell, BX1 + 0.15, BX1 + 0.22, FLOOR, FLOOR + 0.8, 22, 32, Color3.fromRGB(226, 186, 52), M.Metal)
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, F2, H, 1, CLADDING, M.Metal, PLASTER, {
		front = {
			win(-27, 6, 4.2, 9.6),
			win(-20, 6, 4.2, 9.6),
			win(-13, 6, 4.2, 9.6),
			win(16, 6, 4.2, 9.6),
			win(24, 6, 4.2, 9.6),
		},
		back = { win(-4, 5, 3, 9) },
		left = { win(15, 4) },
		right = { win(2, 6, 4.2, 9.6), win(15, 4), win(27, 5, 4.4, 8.4) },
	})

	-- Inside walls, ground floor. ---------------------------------------------------------------------
	local officeLeaf = OFFICE_LEAF
	for _, x in { -LOBBY, LOBBY } do
		Kit.wall(b, { a = V(x, BZ0 + IN), b = V(x, COR0 - IW), y0 = FLOOR, h = H, floor = 0, color = PLASTER })
	end
	Kit.wall(b, {
		a = V(BX0, COR0),
		b = V(BX1, COR0),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = PLASTER,
		ops = {
			{
				c = -23,
				w = 4.2,
				kind = "door",
				label = "Office",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = officeLeaf,
			},
			{ c = 5, w = 8, kind = "arch", top = 9 },
			{
				c = 23,
				w = 4.2,
				kind = "door",
				label = "Director",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = officeLeaf,
			},
		},
	})
	Kit.wall(b, {
		a = V(BX0, COR1),
		b = V(BX1, COR1),
		y0 = FLOOR,
		h = H,
		floor = 0,
		inset = IN,
		color = PLASTER,
		ops = {
			{
				c = -21,
				w = 4.2,
				kind = "door",
				label = "Server room",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = steelLeaf,
				leafMaterial = M.Metal,
			},
			{ c = -4, w = 11, kind = "arch", top = 10 },
			{ c = 20, w = 4.2, kind = "door", label = "Loading bay", swing = 1, leaf = officeLeaf },
		},
	})
	-- The stairwell's walls and the lift shaft's run both storeys.
	for _, k in if TALL then { -1, 0, 1, 2 } else { 0, 1 } do
		local y = if k == -1 then BSMT elseif k == 0 then FLOOR elseif k == 1 then F2 else F3
		local vault = k == 1 and not TALL
		local hk = if k == -1 then BH else H -- (the basement's walls end at the ground)
		Kit.wall(b, {
			a = V(SX0, COR1 + IW),
			b = V(SX0, BZ1 - IN),
			y0 = y,
			h = hk,
			floor = k,
			t = if vault then 1.0 else nil,
			color = if vault then VAULT_WALL else PLASTER,
			mat = if vault then M.Concrete else nil,
		})
		Kit.wall(b, { a = V(SX1, COR1 + IW), b = V(SX1, BZ1 - IN), y0 = y, h = hk, floor = k, color = PLASTER })
		Kit.wall(b, { a = V(LIFT_X, COR1 + IW), b = V(LIFT_X, LIFT_Z), y0 = y, h = hk, floor = k, color = PLASTER })
		Kit.wall(b, { a = V(SX1 + IW, LIFT_Z), b = V(LIFT_X + IW, LIFT_Z), y0 = y, h = hk, floor = k, color = PLASTER })
		LabLooks.liftDoors(shell, Kit.cf(b, (SX1 + LIFT_X) / 2, y, COR1 - IW), 4.6, 8.4)
	end

	-- Inside walls, upper floor. ----------------------------------------------------------------------
	Kit.wall(b, {
		a = V(BX0 + IN, COR0),
		b = V(BX1 - IN, COR0),
		y0 = F2,
		h = H,
		floor = 1,
		color = PLASTER,
		ops = {
			store(-27.5, 7),
			store(-20, 7),
			{
				c = -14,
				w = 4.6,
				kind = "door",
				style = "glass",
				label = "Laboratory",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
			},
			store(-8, 7),
			store(-0.5, 7),
			store(6, 5),
			store(14, 5),
			{
				c = 21,
				w = 4.2,
				kind = "door",
				label = "Test bay",
				key = Kit.KEY,
				swing = -1,
				inside = -1,
				leaf = officeLeaf,
			},
			store(28, 5),
		},
	})
	Kit.wall(b, {
		a = V(LAB_X, BZ0 + IN),
		b = V(LAB_X, COR0 - IW),
		y0 = F2,
		h = H,
		floor = 1,
		color = PLASTER,
		ops = {
			store(0, 6),
			{ c = 7, w = 4.2, kind = "door", style = "glass", label = "Test bay", swing = 1 },
		},
	})
	-- (the vault's front: a thick wall, the steel door; then the stair's head and the store's door)
	if TALL then
		-- (the vault is in the basement: this is the specimen store's wall and its door)
		Kit.wall(b, {
			a = V(BX0 + IN, COR1),
			b = V(SX0 + 0.5, COR1),
			y0 = F2,
			h = H,
			floor = 1,
			color = PLASTER,
			ops = {
				{
					c = -21,
					w = 4.2,
					kind = "door",
					label = "Specimen store",
					key = Kit.KEY,
					swing = 1,
					inside = 1,
					leaf = steelLeaf,
					leafMaterial = M.Metal,
				},
			},
		})
	else
		Kit.wall(b, {
			a = V(BX0 + IN, COR1),
			b = V(SX0 + 0.5, COR1),
			y0 = F2,
			h = H,
			floor = 1,
			t = 1.0,
			color = VAULT_WALL,
			mat = M.Concrete,
			ops = {
				{
					c = -21,
					w = 5,
					kind = "door",
					style = "steel",
					doorKind = "Vault",
					key = Kit.KEY_VAULT,
					label = "Vault door",
					swing = 1,
					inside = 1,
					top = 8,
				},
			},
		})
	end
	Kit.wall(b, {
		a = V(SX0 + 0.5, COR1),
		b = V(BX1 - IN, COR1),
		y0 = F2,
		h = H,
		floor = 1,
		color = PLASTER,
		ops = {
			{ c = -4, w = 11, kind = "arch", top = 10 },
			{
				c = 20,
				w = 4.2,
				kind = "door",
				label = "Sample store",
				key = Kit.KEY,
				swing = 1,
				inside = 1,
				leaf = officeLeaf,
			},
		},
	})
	if not TALL then
		LabLooks.keypad(shell, Kit.cf(b, -17.2, F2 + 4, COR1 - 0.5))
	end
	LabLooks.keypad(shell, Kit.cf(b, -10.6, F2 + 4, COR0 + IW, math.pi), Color3.fromRGB(90, 230, 130))

	-- The stair. ------------------------------------------------------------------------------------------
	local card = CARD
	if TALL then
		tallStairs(b)
	else
		local stairColor = STAIR
		Kit.stairs(b, shell, FA, FLOOR, MID, "+z", STEPS, stairColor, M.Concrete)
		Kit.stairs(b, shell, FB, MID, F2, "-z", STEPS, stairColor, M.Concrete)
		Kit.box(
			b,
			shell,
			SX0 + IW,
			SX1 - IW,
			MID - 0.6,
			MID,
			FA.z1,
			BZ1 - IN,
			stairColor,
			M.Concrete,
			{ Name = "Landing" }
		)
		Kit.box(b, shell, FA.x1, FB.x0, FLOOR, F2 + 3.4, FA.z0, FA.z1, PLASTER, M.SmoothPlastic, { Name = "Wall" })
		Kit.dbox(b, shell, FA.x1 - 0.1, FB.x0 + 0.1, F2 + 3.4, F2 + 3.6, FA.z0 - 0.1, FA.z1, TRIM, M.Metal)
		Kit.rail(b, shell, SX0 + IW, FA.z0 + 0.15, FA.x1, FA.z0 + 0.15, F2, TRIM, "iron")
		-- (a round handrail up each flight, on the spine wall)
		RoomLooks.handrail(
			shell,
			Kit.pos(b, FA.x1 - 0.25, FLOOR + 3.2, FA.z0),
			Kit.pos(b, FA.x1 - 0.25, MID + 3.2, FA.z1),
			0.22,
			STEEL
		)
		RoomLooks.handrail(
			shell,
			Kit.pos(b, FB.x0 + 0.25, MID + 3.2, FB.z1),
			Kit.pos(b, FB.x0 + 0.25, F2 + 3.2, FB.z0),
			0.22,
			STEEL
		)
		-- (boxes in the nook under the upper flight)
		if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, -1, FLOOR, 33.2), 3, 3, 2.4, card) then
			Kit.box(b, inner, -2.5, 0.5, FLOOR, FLOOR + 2.4, 31.7, 34.7, card, M.Cardboard, { Name = "Boxes" })
		end
	end

	-- The front: the canopy on its posts, the emblem, what lights them. --------------------------------
	local canopyY = FLOOR + 10.3
	Kit.box(b, shell, -10, 10, canopyY, canopyY + 0.5, BZ0 - 5.6, BZ0 - IN, TRIM, M.Metal, {
		Name = "Canopy",
		CastShadow = true,
	})
	OutLooks.awning(shell, Kit.cf(b, 0, canopyY, BZ0 - IN), 20, 5.2, 0.5, { color = TRIM, accent = TEAL, rise = 0 })
	for _, x in { -9.2, 9.2 } do
		Kit.column(b, shell, x, 0.5, BZ0 - 5, canopyY - 0.5, 0.5, STEEL, M.Metal)
		OutLooks.postTrim(shell, Kit.cf(b, x, 0.5, BZ0 - 5), canopyY - 0.5, 0.5, STEEL)
		Kit.spot(
			b,
			shell,
			Vector3.new(x * 0.5, canopyY - 0.1, BZ0 - 2.6),
			Vector3.new(x * 0.5, 0, BZ0 - 3.4),
			22,
			120,
			1.2,
			{
				head = Vector3.new(1.0, 1.0, 0.2),
				color = COLD,
				headColor = COLD,
			}
		)
	end
	LabLooks.emblem(shell, Kit.cf(b, 0, F2 + 6.9, BZ0 - IN - 0.3), 6.4, Color3.fromRGB(120, 226, 255))

	-- The lobby. ------------------------------------------------------------------------------------------
	local lobbyLoot: { CFrame } = {}
	local deskX, deskZ = -7, 1
	local deskLook = { color = Color3.fromRGB(70, 74, 82), panel = TEAL, top = K.Marble, screens = { -2.5, 2.5 } }
	if LandmarkLooks.frontDesk(inner, Kit.cf(b, deskX, FLOOR, deskZ), 10, deskLook) then
		for _, sx in deskLook.screens do
			table.insert(lobbyLoot, Kit.cf(b, deskX + sx + 1.3, FLOOR + 3.6, deskZ + 0.5, math.pi))
		end
	else
		Kit.box(
			b,
			inner,
			deskX - 5,
			deskX + 5,
			FLOOR,
			FLOOR + 3.4,
			deskZ - 1,
			deskZ + 1,
			deskLook.color,
			M.SmoothPlastic,
			{
				Name = "FrontDesk",
			}
		)
		Kit.box(
			b,
			inner,
			deskX - 5,
			deskX + 5,
			FLOOR + 3.4,
			FLOOR + 3.6,
			deskZ - 1.2,
			deskZ + 1.2,
			K.Marble,
			M.Marble,
			{
				Name = "FrontDeskTop",
			}
		)
		for _, sx in deskLook.screens do
			table.insert(lobbyLoot, Kit.cf(b, deskX + sx, FLOOR + 3.6, deskZ + 0.5, math.pi))
		end
	end
	Kit.mark(lobbyLoot, "desk", 2)
	LabLooks.stool(inner, Kit.cf(b, deskX - 2.5, FLOOR, deskZ + 3))
	-- (the badge gates: four pedestals, three lanes, a glass screen on to the wall)
	local gates = { -1.2, 2.9, 7.0, 11.1 }
	for i, x in gates do
		LabLooks.badgeGate(inner, Kit.cf(b, x, FLOOR, 4), if i == #gates then 0 else 1)
	end
	Kit.box(b, inner, 11.55, LOBBY - IW, FLOOR, FLOOR + 3.6, 3.9, 4.1, C.Glass, M.Glass, {
		Name = "GlassScreen",
		Transparency = 0.6,
		CastShadow = false,
	})
	Kit.dbox(b, inner, 11.55, LOBBY - IW, FLOOR + 3.6, FLOOR + 3.72, 3.84, 4.16, STEEL, M.Metal)
	-- (somewhere to wait: seats down the west wall, plants by the door, a mat, a water cooler)
	local seatAt = Kit.cf(b, -LOBBY + IW + 0.8, FLOOR, -4, -math.pi / 2)
	if not LandmarkLooks.seats(inner, seatAt, 6, TEAL) then
		Kit.box(
			b,
			inner,
			-LOBBY + IW + 0.3,
			-LOBBY + IW + 1.9,
			FLOOR + 1.3,
			FLOOR + 1.7,
			-7,
			-1,
			TEAL,
			M.SmoothPlastic,
			{
				Name = "Seat",
			}
		)
	end
	for _, x in { -5, 5 } do
		LandmarkLooks.planter(inner, Kit.cf(b, x, FLOOR, BZ0 + IN + 1.3), {
			pot = Color3.fromRGB(70, 72, 76),
			leaf = Color3.fromRGB(40, 84, 46),
		})
	end
	RoomLooks.mat(inner, Kit.cf(b, 0, FLOOR, BZ0 + IN + 2.3), 5, 3.4, C.Black)
	LandmarkLooks.waterCooler(inner, Kit.cf(b, LOBBY - IW - 0.75, FLOOR, -3, math.pi / 2), {
		color = C.Appliance,
		water = K.Water,
	})
	for _, x in { -6, 7 } do
		Kit.ceiling(b, inner, x, FLOOR + H, 2, 24, { color = COLD, brightness = 1.1 })
	end
	Kit.room(b, "lobby reception", 0, lobbyLoot)

	-- The offices. ----------------------------------------------------------------------------------------
	local admin = Kit.furnish(b, inner, "office", BX0, -LOBBY, BZ0, COR0, FLOOR, 0)
	Kit.room(b, "admin office", 0, admin.loot, {}, admin.big)
	Kit.ceiling(b, inner, -23, FLOOR + H, 2, 22, { color = COLD, brightness = 1.0 })
	local director = Kit.furnish(b, inner, "office", LOBBY, BX1, BZ0, COR0, FLOOR, 0, {
		{ x0 = BX1 - IN - 3.8, x1 = BX1 - IN, z0 = 6.4, z1 = COR0 - IW },
	})
	Kit.safe(b, inner, BX1 - IN - 1.6, FLOOR, 9.4, math.pi / 2)
	Kit.room(b, "director's office", 0, director.loot, {}, director.big)
	Kit.ceiling(b, inner, 23, FLOOR + H, 2, 22, { color = COLD, brightness = 1.0 })
	for _, x in { -17, 17 } do
		Kit.ceiling(b, inner, x, FLOOR + H, 15, 22, { panel = Vector3.new(4, 0.15, 1), color = COLD, brightness = 1.0 })
	end

	-- The server room. -----------------------------------------------------------------------------------
	local serverLoot: { CFrame } = {}
	for i = 0, 3 do
		LabLooks.serverRack(inner, Kit.cf(b, -28.6 + i * 3.2, FLOOR, BZ1 - IN - 1.95))
	end
	local ctlAt = Kit.cf(b, BX0 + IN + 1.2, FLOOR, 24, -math.pi / 2)
	if ShopLooks.cctv(inner, ctlAt, 8, { -3, -1.2, 0.6, 2.4 }, Color3.fromRGB(70, 74, 80)) then
		table.insert(serverLoot, Kit.cf(b, BX0 + IN + 1.4, FLOOR + 2.7, 27.4, -math.pi / 2))
	else
		Kit.box(b, inner, BX0 + IN, BX0 + IN + 2.2, FLOOR + 2.5, FLOOR + 2.7, 20, 28, BASE, M.Metal, { Name = "Desk" })
		table.insert(serverLoot, Kit.cf(b, BX0 + IN + 1.2, FLOOR + 2.7, 26, -math.pi / 2))
	end
	Kit.mark(serverLoot, "desk")
	LabLooks.stool(inner, Kit.cf(b, BX0 + IN + 3.6, FLOOR, 23))
	steelTable(b, inner, -17, FLOOR, 24.5, 5, 2.4, 3, 1, serverLoot)
	Kit.ceiling(b, inner, -21, FLOOR + H, 26, 24, { color = COLD, brightness = 1.0 })
	Kit.room(b, "server room", 0, serverLoot)

	-- The loading bay. -----------------------------------------------------------------------------------
	local bayLoot: { CFrame } = {}
	for _, x in { 13, 27 } do
		rack(b, inner, x, FLOOR, COR1 + IW + 1.05, math.pi, bayLoot)
	end
	for _, x in { 21.5, 27 } do
		if not ShopLooks.pallet(inner, Kit.cf(b, x, FLOOR, 33.4)) then
			Kit.box(
				b,
				inner,
				x - 2,
				x + 2,
				FLOOR,
				FLOOR + 0.5,
				31.4,
				35.4,
				C.PaleWood,
				M.WoodPlanks,
				{ Name = "Pallet" }
			)
		end
		table.insert(bayLoot, Kit.cf(b, x + 1.0, FLOOR + 0.55, 33.4))
		Kit.mark(bayLoot, "pallet")
	end
	if not ShopLooks.cylinderCage(inner, Kit.cf(b, 5.5, FLOOR, 33.9), 3, 2.4, 3.7, C.Chainlink) then
		Kit.box(
			b,
			inner,
			4,
			7,
			FLOOR,
			FLOOR + 3.7,
			32.7,
			35.1,
			C.Chainlink,
			M.Metal,
			{ Name = "Cage", Transparency = 0.4 }
		)
	end
	if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, 5.5, FLOOR, 28.2, math.pi / 2), 3, 3, 2.4, card) then
		Kit.box(b, inner, 4, 7, FLOOR, FLOOR + 2.4, 26.7, 29.7, card, M.Cardboard, { Name = "Boxes" })
	end
	LabLooks.trolley(inner, Kit.cf(b, 11.6, FLOOR, 27))
	table.insert(bayLoot, Kit.cf(b, 11.6, FLOOR + 2.97, 27))
	Kit.mark(bayLoot, "trolley")
	Kit.ceiling(b, inner, 20, FLOOR + H, 27, 26, { color = COLD, brightness = 1.0 })
	Kit.room(b, "loading bay", 0, bayLoot)

	-- The laboratory. -------------------------------------------------------------------------------------
	local labLoot: { CFrame } = {}
	local wallZ = BZ0 + IN + LabLooks.BENCH_DEEP / 2 -- the benches under the front windows
	bench(
		b,
		inner,
		-22,
		F2,
		wallZ,
		math.pi,
		8,
		{},
		{ { "microscope", 2.8 }, { "glassware", 0.2 } },
		{ -2.0, -3.3 },
		labLoot
	)
	bench(
		b,
		inner,
		-12,
		F2,
		wallZ,
		math.pi,
		8,
		{ sink = 2.6 },
		{ { "centrifuge", -0.2 }, { "analyser", -2.6 } },
		{ 1.2 },
		labLoot
	)
	bench(
		b,
		inner,
		-2,
		F2,
		wallZ,
		math.pi,
		8,
		{},
		{ { "glassware", 2.4 }, { "microscope", -0.2 } },
		{ -1.7, -3.1 },
		labLoot
	)
	bench(
		b,
		inner,
		-22,
		F2,
		3,
		0,
		7,
		{ island = true },
		{ { "analyser", -2.0 }, { "glassware", 0.9, 0.2 } },
		{ 2.6 },
		labLoot
	)
	bench(b, inner, 4.5, F2, 3, math.pi / 2, 7, { island = true }, { { "centrifuge", -2.3 } }, { 0, 2.2 }, labLoot)
	for _, p in { { -23.5, 5.4 }, { -20.5, 0.6 }, { 6.9, 2 }, { 2.1, 4.4 } } do
		LabLooks.stool(inner, Kit.cf(b, p[1], F2, p[2]))
	end
	for _, z in { -2.5, 5 } do
		local at = Kit.cf(b, BX0 + IN + 1.45, F2, z, -math.pi / 2)
		LabLooks.fumeCupboard(inner, at, 6, { duct = H - 8.6 })
		table.insert(labLoot, at * CFrame.new(0, 3.3, -0.3))
		Kit.mark(labLoot, "fume")
	end
	do
		local at = Kit.cf(b, LAB_X - IW - 1.3, F2, -5.6, math.pi / 2)
		LabLooks.fridge(inner, at, { shelf = 2 })
		table.insert(labLoot, at * CFrame.new(0, 2.08, -0.55))
		Kit.mark(labLoot, "fridge")
	end
	LabLooks.reactor(inner, Kit.cf(b, -6, F2, 3.5), { rise = H - 9.3 })
	LabLooks.console(inner, Kit.cf(b, -15, F2, 3.5, math.pi / 2))
	for _, p in { { -22, 2 }, { -6, -4.4 }, { 4, 4 } } do
		Kit.ceiling(b, inner, p[1], F2 + H, p[2], 24, { color = COLD, brightness = 1.1 })
	end
	Kit.room(b, "main laboratory", 1, labLoot)

	-- The test bay. -----------------------------------------------------------------------------------------
	local bayTop: { CFrame } = {}
	do
		local at = Kit.cf(b, 21, F2, 1.5)
		LabLooks.testRig(inner, at, {})
		for _, p in { { 3.7, -0.9 }, { 3.7, 1.0 }, { -3.8, 1.2 } } do
			table.insert(bayTop, at * CFrame.new(p[1], LabLooks.RIG_TOP, p[2]))
		end
		Kit.mark(bayTop, "rig", 3)
	end
	for _, p in { { 13.4, -5 }, { 28.6, 8.6 } } do
		LabLooks.trolley(inner, Kit.cf(b, p[1], F2, p[2]))
		table.insert(bayTop, Kit.cf(b, p[1], F2 + 2.97, p[2]))
		Kit.mark(bayTop, "trolley")
	end
	bench(b, inner, 22, F2, wallZ, math.pi, 8, {}, { { "analyser", 2.2 } }, { -0.6, -2.8 }, bayTop)
	bench(
		b,
		inner,
		BX1 - IN - LabLooks.BENCH_DEEP / 2,
		F2,
		4.6,
		math.pi / 2,
		5,
		{},
		{ { "centrifuge", 1.2 } },
		{ -1.2 },
		bayTop
	)
	Kit.ceiling(b, inner, 21, F2 + H, 2, 26, { color = COLD, brightness = 1.2 })
	Kit.room(b, "test bay", 1, bayTop)

	-- The sample store. -------------------------------------------------------------------------------------
	local storeLoot: { CFrame } = {}
	for _, x in { 13.5, 17.5 } do
		local at = Kit.cf(b, x, F2, BZ1 - IN - 1.3)
		LabLooks.fridge(inner, at, { shelf = 3 })
		table.insert(storeLoot, at * CFrame.new(0, 3.43, -0.55))
		Kit.mark(storeLoot, "fridge")
	end
	bench(
		b,
		inner,
		26,
		F2,
		BZ1 - IN - LabLooks.BENCH_DEEP / 2,
		0,
		8,
		{ shelf = true },
		{ { "analyser", -2.2 }, { "glassware", 0.6 } },
		{ 2.4, 3.5 },
		storeLoot
	)
	for _, x in { 13, 27 } do
		rack(b, inner, x, F2, COR1 + IW + 1.05, math.pi, storeLoot)
	end
	if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, 5.5, F2, 33.6), 3, 3, 2.4, card) then
		Kit.box(b, inner, 4, 7, F2, F2 + 2.4, 32.1, 35.1, card, M.Cardboard, { Name = "Boxes" })
	end
	Kit.ceiling(b, inner, 20, F2 + H, 27, 26, { color = COLD, brightness = 1.0 })
	Kit.room(b, "sample store", 1, storeLoot)

	-- The vault. --------------------------------------------------------------------------------------------
	if TALL then
		specimenStore(b)
	else
		local vaultLoot: { CFrame } = {}
		for _, x in { -26.2, -15.8 } do
			steelTable(b, inner, x, F2, 28, 4, 2.4, 2, 2, vaultLoot)
		end
		for _, s in { -1, 1 } do
			local x = if s < 0 then BX0 + IN + 1.05 else SX0 - 0.5 - 1.05
			for _, z in { 24.5, 31.5 } do
				rack(b, inner, x, F2, z, s * math.pi / 2, vaultLoot)
			end
		end
		Kit.safe(b, inner, -21, F2, BZ1 - IN - 1.8, 0, 1.15)
		Kit.ceiling(b, inner, -21, F2 + H, 27, 22, { color = COLD, brightness = 1.0 })
		Kit.room(b, "secure vault", 1, vaultLoot)
	end

	-- The halls' lights; a board and a plant upstairs. ---------------------------------------------------
	for _, x in { -17, 17 } do
		Kit.ceiling(b, inner, x, F2 + H, 15, 22, { panel = Vector3.new(4, 0.15, 1), color = COLD, brightness = 1.0 })
	end
	Kit.ceiling(b, inner, -4, F2 + H, 27, 24, { color = COLD, brightness = 1.0 })
	LandmarkLooks.noticeBoard(
		inner,
		Kit.cf(b, 27, F2 + 6, COR1 - IW, 0),
		5,
		3.2,
		{ { -1.5, 0.5, 1.4, 1.8 }, { 0.3, -0.2, 1.6, 2.0 }, { 1.9, 0.6, 1.0, 1.4 } },
		{ cork = Color3.fromRGB(170, 140, 100), frame = TRIM, paper = Color3.fromRGB(236, 236, 230), accent = TEAL }
	)
	LandmarkLooks.planter(inner, Kit.cf(b, BX1 - IN - 1.2, F2, 16.6), {
		pot = Color3.fromRGB(70, 72, 76),
		leaf = Color3.fromRGB(40, 84, 46),
	})

	-- The roof's plant; the tank in the back corner. -----------------------------------------------------
	-- (TALL: moved off the stair's head, and the dish off the landing pad)
	for _, x in if TALL then { -21, -14 } else { -20, -11 } do
		OutLooks.condenser(shell, Kit.cf(b, x, ROOF, if TALL then 26 else 24), 6, 5, 2.8)
	end
	for _, p in { { 18, 28 }, { 22, 28 }, { 26, 28 } } do
		OutLooks.roofVent(shell, Kit.cf(b, p[1], ROOF, p[2]), 1.2, 2.2)
	end
	for _, z in { -2.2, 5.3 } do
		OutLooks.roofVent(shell, Kit.cf(b, BX0 + IN + 1.45, ROOF, z), 1.6, 5)
	end
	LabLooks.dish(shell, if TALL then Kit.cf(b, 9, ROOF, 30) else Kit.cf(b, 16, ROOF, 4), 6)
	LabLooks.tank(grounds, Kit.cf(b, math.min(FX - 8, BX1 + 16), 0.2, 41), 5, 14)
	for _, p in { { -3.6, -3.6 }, { 3.6, -3.6 }, { -3.6, 0 } } do
		local x, z = math.min(FX - 8, BX1 + 16) + p[1], 41 + p[2]
		if not OutLooks.bollard(grounds, Kit.cf(b, x, 0.2, z), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, x, 0.2, z, 3, 0.5, C.Yellow, M.Metal)
		end
	end
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 24, 0.2, BZ1 + IN + 1.5), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 21, 27, 0.2, 4.4, BZ1 + IN + 0.3, BZ1 + IN + 2.7, green, M.Metal, { Name = "Dumpster" })
	end

	-- Outside lights. -------------------------------------------------------------------------------------
	local lot = { glow = COLD, color = COLD, angle = 130 }
	Kit.lampPost(b, grounds, -30, FZ0 + 15, 18, Vector3.new(0, 0, -1), 50, 1.6, lot)
	Kit.lampPost(b, grounds, 34, FZ0 + 15, 18, Vector3.new(0, 0, -1), 50, 1.6, lot)
	Kit.lampPost(b, grounds, FX - 3, 12, 18, Vector3.new(-1, 0, 0), 46, 1.5, lot)
	Kit.lampPost(b, grounds, -FX + 3, 22, 18, Vector3.new(1, 0, 0), 46, 1.5, lot)
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR + 9.4, 4), Vector3.new(-1, 0, 0), 30, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 10.9, 27), Vector3.new(1, 0, 0), 32, 1.3, COLD)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR + 9.4, 12), Vector3.new(1, 0, 0), 26, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(14, FLOOR + 9.4, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 28, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(-18, FLOOR + 9.4, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 28, 1.2, COLD)

	-- (TALL) The basement, the top floor, the roof. ---------------------------------------------------------
	if TALL then
		tallBasement(b)
		tallTop(b)
		tallRoof(b)
	end

	-- Inside boxes, and its rooms for their lights and switches (Career/RoomLights). ----------------------
	Kit.inside(b, BX0 + IN, BX1 - IN, FLOOR, F2 - SLAB, BZ0 + IN, BZ1 - IN, 0)
	Kit.inside(b, BX0 + IN, BX1 - IN, F2, F2 + H, BZ0 + IN, BZ1 - IN, 1)
	if TALL then
		Kit.inside(b, BX0 + IN, BX1 - IN, BSMT, BSMT + BH, BZ0 + IN, BZ1 - IN, -1)
		Kit.inside(b, BX0 + IN, BX1 - IN, F3, F3 + H, BZ0 + IN, BZ1 - IN, 2)
		Kit.inside(b, SX0 + IN, SX1 - IN, ROOF, ROOF + PH, COR1 + IN, BZ1 - IN, 3)
	end
	Kit.inside(b, bx - 4 + IN, bx + 4 - IN, BF, BF + 8.4, bz - 4 + IN, bz + 4 - IN, 0)
	for _, rm in
		{
			{ "lobby reception", 0, -LOBBY, LOBBY, BZ0, COR0 },
			{ "admin office", 0, BX0, -LOBBY, BZ0, COR0 },
			{ "director's office", 0, LOBBY, BX1, BZ0, COR0 },
			{ "ground corridor", 0, BX0, BX1, COR0, COR1 },
			{ "server room", 0, BX0, SX0, COR1, BZ1 },
			{ "stairwell", 0, SX0, SX1, COR1, BZ1 },
			{ "loading bay", 0, SX1, BX1, COR1, BZ1 },
			{ "main laboratory", 1, BX0, LAB_X, BZ0, COR0 },
			{ "test bay", 1, LAB_X, BX1, BZ0, COR0 },
			{ "upper corridor", 1, BX0, BX1, COR0, COR1 },
			{ if TALL then "specimen store" else "secure vault", 1, BX0, SX0, COR1, BZ1 },
			{ "stair head", 1, SX0, SX1, COR1, BZ1 },
			{ "sample store", 1, SX1, BX1, COR1, BZ1 },
		} :: { { any } }
	do
		local y0 = if rm[2] == 0 then FLOOR else F2
		Kit.lightRoom(b, {
			name = rm[1],
			floor = rm[2],
			x0 = rm[3],
			x1 = rm[4],
			z0 = rm[5],
			z1 = rm[6],
			y0 = y0,
			y1 = y0 + H,
		})
	end
	if TALL then
		for _, rm in
			{
				{ "secure vault", -1, BX0, VX, BZ0, COR0 },
				{ "reactor hall", -1, VX, BX1, BZ0, COR0 },
				{ "basement corridor", -1, BX0, BX1, COR0, COR1 },
				{ "cold storage", -1, BX0, SX0, COR1, BZ1 },
				{ "basement stair", -1, SX0, SX1, COR1, BZ1 },
				{ "quarantine bay", -1, SX1, BX1, COR1, BZ1 },
				{ "clean laboratory", 2, BX0, LAB_X, BZ0, COR0 },
				{ "chief scientist's office", 2, LAB_X, BX1, BZ0, COR0 },
				{ "top corridor", 2, BX0, BX1, COR0, COR1 },
				{ "records room", 2, BX0, SX0, COR1, BZ1 },
				{ "top stair head", 2, SX0, SX1, COR1, BZ1 },
				{ "research office", 2, SX1, BX1, COR1, BZ1 },
				{ "roof stair head", 3, SX0, SX1, COR1, BZ1 },
			} :: { { any } }
		do
			local y0 = if rm[2] == -1 then BSMT elseif rm[2] == 2 then F3 else ROOF
			Kit.lightRoom(b, {
				name = rm[1],
				floor = rm[2],
				x0 = rm[3],
				x1 = rm[4],
				z0 = rm[5],
				z1 = rm[6],
				y0 = y0,
				y1 = y0 + (if rm[2] == 3 then PH else H),
			})
		end
	end
	Kit.lightRoom(b, {
		name = "guard booth",
		floor = 0,
		x0 = bx - 4,
		x1 = bx + 4,
		z0 = bz - 4,
		z1 = bz + 4,
		y0 = BF,
		y1 = BF + 8.4,
	})

	-- Cameras: the front from both corners, the loading side, the back, the west side; the lobby,
	-- both corridors, the laboratory, the vault.
	local camY = FLOOR + 11
	Kit.camera(b, Vector3.new(BX0 + 2, camY, BZ0 - 1.2), Vector3.new(-30, 0, FZ0 + 8), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(BX1 - 2, camY, BZ0 - 1.2), Vector3.new(30, 0, FZ0 + 8), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(BX1 + 1.2, camY, 19.6), Vector3.new(BX1 + 16, 0, 30), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(0, camY, BZ1 + 1.2), Vector3.new(0, 0, BE - 2), Vector3.new(0, 0, 1))
	Kit.camera(b, Vector3.new(BX0 - 1.2, camY, 20), Vector3.new(BX0 - 16, 0, 10), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(-LOBBY + 1.6, camY, BZ0 + 1.8), Vector3.new(4, FLOOR, 6), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX0 + 1.6, camY, 15), Vector3.new(0, FLOOR, 15), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(BX1 - 1.6, F2 + 11, 15), Vector3.new(0, F2, 15), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(BX0 + 1.6, F2 + 11, COR0 - 1.6), Vector3.new(-8, F2, 0), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(SX0 - 1.8, F2 + 11, BZ1 - 1.6), Vector3.new(-22, F2, 22), Vector3.new(-1, 0, 0))
	if TALL then
		-- (the basement's corridor and the vault; the top corridor and the clean laboratory. The
		-- roof has none: its cameras are the grounds'.)
		Kit.camera(b, Vector3.new(BX1 - 1.6, BSMT + 11, 15), Vector3.new(0, BSMT, 15), Vector3.new(-1, 0, 0))
		Kit.camera(b, Vector3.new(VX - 1.8, BSMT + 11, BZ0 + 1.6), Vector3.new(-20, BSMT, 6), Vector3.new(-1, 0, 0))
		Kit.camera(b, Vector3.new(BX0 + 1.6, F3 + 11, 15), Vector3.new(0, F3, 15), Vector3.new(1, 0, 0))
		Kit.camera(b, Vector3.new(LAB_X - 1.6, F3 + 11, COR0 - 1.6), Vector3.new(-12, F3, 1), Vector3.new(-1, 0, 0))
	end

	-- Guard routes: the car park and the gate, the service drive, the west side, the back; the
	-- lobby, the ground corridor; the upper corridor, the laboratory round the chamber.
	Kit.route(b, 0.2, { { -40, -17 }, { -5, -17 }, { -5, FZ0 + 16 }, { -40, FZ0 + 16 } })
	Kit.route(b, 0.2, { { 40, -16 }, { XE - 9, -16 }, { XE - 9, 33 }, { 40, 33 } })
	Kit.route(b, 0.2, { { -XE + 9, -12 }, { -40, -12 }, { -40, 43 }, { -XE + 9, 43 } })
	Kit.route(b, 0.2, { { -30, 41 }, { 30, 41 }, { 30, 45 }, { -30, 45 } })
	if TALL then
		-- (the roof: round the skylight's side of it, clear of the landing pad)
		Kit.route(b, ROOF, { { -27, 12 }, { -27, -6.8 }, { 3.5, -6.8 }, { 3.5, 12 } })
	end
	Kit.route(b, FLOOR, { { -10, -4.4 }, { 11, -4.4 }, { 11, -1.6 }, { -10, -1.6 } })
	Kit.route(b, FLOOR, { { -28, 14 }, { 28, 14 }, { 28, 16 }, { -28, 16 } })
	Kit.route(b, F2, { { -28, 14 }, { 28, 14 }, { 28, 16 }, { -28, 16 } })
	Kit.route(b, F2, { { -11.6, -2.8 }, { 0.6, -2.8 }, { 0.6, 9.7 }, { -11.6, 9.7 } })
	if TALL then
		-- (the top corridor; the basement's corridor, and the reactor hall round its chamber)
		Kit.route(b, F3, { { -28, 14 }, { 28, 14 }, { 28, 16 }, { -28, 16 } })
		Kit.route(b, BSMT, { { -28, 14 }, { 28, 14 }, { 28, 16 }, { -28, 16 } })
		Kit.route(b, BSMT, { { 9, -3.8 }, { 19.6, -3.8 }, { 19.6, 7.8 }, { 9, 7.8 } })
	end

	-- Corners (somewhere to cower), the front (cops, the alarm's box), the leash (the plot).
	for _, p in
		{
			{ -LOBBY + 1.4, FLOOR, 10.4 },
			{ BX0 + 1.4, FLOOR, BZ0 + 1.4 },
			{ BX1 - 1.4, FLOOR, BZ0 + 1.4 },
			{ SX1 + 1.4, FLOOR, BZ1 - 1.4 },
			{ BX0 + 1.4, F2, COR0 - 1.4 },
			{ BX1 - 1.4, F2, BZ0 + 1.4 },
			{ BX1 - 1.4, F2, BZ1 - 1.4 },
		}
	do
		Kit.corner(b, p[1], p[2], p[3])
	end
	if TALL then
		for _, p in
			{
				{ BX1 - 1.4, BSMT, COR1 + 1.4 },
				{ BX0 + 1.4, BSMT, BZ1 - 1.4 },
				{ BX1 - 1.4, BSMT, BZ0 + 1.4 },
				{ BX0 + 1.4, F3, BZ1 - 1.4 },
				{ BX1 - 1.4, F3, BZ0 + 1.4 },
				{ BX1 - 1.4, F3, BZ1 - 1.4 },
			}
		do
			Kit.corner(b, p[1], p[2], p[3])
		end
	end
	house.front = Kit.facing(b, 0, 0.5, BZ0 - 4, 0, BZ0)
	house.plot = { cf = plot.cf, size = plot.size }
	house.leash = { center = plot.cf.Position, radius = math.sqrt(XE ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return Lab
