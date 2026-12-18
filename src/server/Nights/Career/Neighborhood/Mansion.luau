-- ModuleScript → Server.Nights.Career.Neighborhood.Mansion
-- The estate (kind "Mansion", tier 5): a walled, gated, flood-lit property with a two-storey
-- pale stone house, a basement and a vault. Insane loot, very well defended.
--   • Grounds: an 8-stud stone wall round the plot with pillars, the main gate (standing open,
--     lanterns on its pillars) and a locked service gate at the back; a hedged driveway with lamp
--     posts to a paved forecourt and a fountain; lawns, trees, bushes; a back terrace and a
--     lit pool. Floods on the wall corners, uplights on the façade.
--   • The house (84 × 44): a columned portico; the grand hall with a straight grand stair up to
--     the gallery; living room, dining room, the study (locked; a safe) and the kitchen
--     downstairs; the master bedroom, its bathroom and dressing room (a safe), two more bedrooms
--     upstairs. The basement stair goes down from the back of the hall to the cellar storeroom, the
--     storage room, the security room and the vault (a steel door, Key_CareerVault; a safe).
--   • 8 cameras, 6 guard routes (five on the grounds, one in the hall), 3 family spots, 3 safes.
-- Plot frame (LandmarkKit): local -Z faces the street. The wall follows the plot's edges; the
-- house keeps to the middle. Layout is for the minimum plot, 180 × 160.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local ShopLooks = require(script.Parent.ShopLooks)
local Nature = require(script.Parent.Parent.Parent.Parent.Map.Nature)

local Mansion = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOOR = 1.4 -- the ground floor above the ground
local WALL_H = 12
local SLAB = 1.0
local F2 = FLOOR + WALL_H + SLAB -- 14.4
local BFLOOR = FLOOR - 12 -- the basement floor (-10.6)
local BCEIL = FLOOR - SLAB -- the basement ceiling (the ground floor's underside)
local HX0, HX1, HZ0, HZ1 = -42, 42, -14, 30 -- the house's outside walls
local HALL = 12 -- hall walls at x = ±12
local WING_Z = 8 -- front rooms / back rooms in the wings
local BX0, BX1, BZ0, BZ1 = -22, 22, -4, 26 -- the basement
-- The basement's hole (2026-12-14, as the abandoned house's cellar: Kit.pit). Dug exactly to the
-- basement's walls, the earth rounded back in along them and over the floor. With BASEMENT_DRY
-- the hole is BASEMENT_PACK wider and deeper and the gap is packed with stone. false: as it was.
local BASEMENT_DRY = true
local BASEMENT_PACK = 4.4
local VAULT_Z = 12 -- basement: the cellar behind this wall, the vault (and two rooms) in front
local IN = 0.4
local IW = 0.25
-- The grand stair (solid), hall floor → gallery, rising toward +Z.
local GS = { x0 = -4, x1 = 4, z0 = -1, z1 = 17 }
-- The basement stair (treads), rising toward +X from the cellar to the back of the hall.
local BS = { x0 = -9.2, x1 = 9, z0 = 20.5, z1 = 25 }
local UPLIGHTS = { -32, -20, 20, 32 } -- the façade's uplights (x), on the ground 1.6 off the wall

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A display pedestal (art, a statue) at local (x, y, z): one loot spot on top.
local function pedestal(b: Kit.B, parent: Instance, x: number, y: number, z: number, yaw: number, loot: { CFrame })
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "pedestal": a reeded column on a plinth under the
	-- same cap. LandmarkLooks'; else the block.)
	if not LandmarkLooks.pedestal(parent, Kit.cf(b, x, y, z), { color = K.Marble, cap = K.PaleStone }) then
		Kit.box(b, parent, x - 0.8, x + 0.8, y, y + 3.4, z - 0.8, z + 0.8, K.Marble, M.Marble, { Name = "Pedestal" })
		Kit.dbox(b, parent, x - 0.95, x + 0.95, y + 3.4, y + 3.6, z - 0.95, z + 0.95, K.PaleStone, M.Marble)
	end
	table.insert(loot, Kit.cf(b, x, y + 3.6, z, yaw))
	Kit.mark(loot, "pedestal") -- (Kit.real: what the spot stands on, for Career/LootPlaces)
end

-- A long table at local (x, z) (w along X, d along Z, 3 tall): nx × nz spots on top. `metal`:
-- the vault's, steel.
local function table_(
	b: Kit.B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	nx: number,
	nz: number,
	loot: { CFrame },
	color: Color3?,
	metal: boolean?
)
	local col = color or C.DarkWood
	-- ("worktable": a top on an apron and four legs; steel, a rimmed top with a mat. LandmarkLooks'.)
	if not LandmarkLooks.table(parent, Kit.cf(b, x, y, z), w, d, { color = col, metal = metal }) then
		Kit.box(b, parent, x - w / 2, x + w / 2, y + 2.75, y + 3, z - d / 2, z + d / 2, col, M.Wood, { Name = "Table" })
		for _, sx in { -1, 1 } do
			Kit.box(
				b,
				parent,
				x + sx * (w / 2 - 0.5) - 0.25,
				x + sx * (w / 2 - 0.5) + 0.25,
				y,
				y + 2.75,
				z - d / 2 + 0.3,
				z + d / 2 - 0.3,
				col,
				M.Wood,
				{
					Name = "TableLeg",
				}
			)
		end
	end
	Kit.grid(Kit.cf(b, x, y + 3, z), w - 1.2, d - 0.8, nx, nz, loot, b.rng)
end

-- A low cabinet against a wall (a storeroom cabinet, a sideboard): spots along its top.
local function cabinet(
	b: Kit.B,
	parent: Instance,
	x0: number,
	x1: number,
	y: number,
	z0: number,
	z1: number,
	h: number,
	yaw: number,
	n: number,
	loot: { CFrame },
	color: Color3
)
	-- ("sideboard": doors, drawers and a top on a kick, its front the way `yaw` faces. LandmarkLooks'.)
	local turned = math.abs(math.sin(yaw)) > 0.5
	local cw, cd = if turned then z1 - z0 else x1 - x0, if turned then x1 - x0 else z1 - z0
	if not LandmarkLooks.cabinet(parent, Kit.cf(b, (x0 + x1) / 2, y, (z0 + z1) / 2, yaw), cw, cd, h, color, {}) then
		Kit.box(b, parent, x0, x1, y, y + h, z0, z1, color, M.Wood, { Name = "Cabinet" })
	end
	local alongX = (x1 - x0) >= (z1 - z0)
	for i = 1, n do
		local t = (i - 0.5) / n
		local x = if alongX then x0 + (x1 - x0) * t else (x0 + x1) / 2
		local z = if alongX then (z0 + z1) / 2 else z0 + (z1 - z0) * t
		table.insert(loot, Kit.cf(b, x, y + h, z, yaw))
	end
end

function Mansion.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Mansion",
		name = "the estate",
		kind = "Mansion",
		tier = 5,
		floors = 2,
		basement = true,
		seed = 7529,
		trim = K.PaleStone,
	})
	local house = b.house
	local rng = b.rng
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local WX, WZ = W / 2 - 1, D / 2 - 1 -- the estate wall's centre lines
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, -D / 2 - 30, -D / 2)
	local stone, plaster = K.Cream, Color3.fromRGB(232, 226, 214)
	local wood = Color3.fromRGB(96, 66, 48)

	-- Terrain: paint the paving, carve the basement and the pool. --------------------------------
	Kit.paint(b, HX0 - 1, HZ0 - 10, HX1 + 1, HZ1 + 6, M.Concrete)
	Kit.paint(b, -7, -WZ - 1, 7, -42, M.Concrete)
	Kit.paint(b, -24, -42, 24, -24, M.Concrete)
	Kit.paint(b, -21, 40, 21, 64, M.Concrete)
	if BASEMENT_DRY then
		-- (All of the packing is out of sight: under the house's foundation slab, and at the back
		-- under the terrace's paving.)
		Kit.pit(b, grounds, BX0 - IN, BX1 + IN, BFLOOR - 1, 2, BZ0 - IN, BZ1 + IN, {
			x0 = BASEMENT_PACK,
			x1 = BASEMENT_PACK,
			z0 = BASEMENT_PACK,
			z1 = BASEMENT_PACK,
			y = BASEMENT_PACK,
		}, K.Stone, M.Concrete)
	else
		Kit.carve(b, BX0 - IN, BX1 + IN, BFLOOR - 1.2, 2, BZ0 - IN, BZ1 + IN)
	end
	Kit.carve(b, -16, 16, -4.6, 2, 44, 60)

	-- The estate wall, its pillars, the gates. ------------------------------------------------------
	local wallH, wallT = 8, 1.6
	local wallCol = K.Stone
	local function wallRun(x0: number, x1: number, z0: number, z1: number)
		Kit.box(b, grounds, x0, x1, -0.6, wallH, z0, z1, wallCol, M.Concrete, { Name = "EstateWall" })
		Kit.dbox(b, grounds, x0 - 0.2, x1 + 0.2, wallH, wallH + 0.4, z0 - 0.2, z1 + 0.2, K.PaleStone, M.Concrete)
	end
	local gateX = 9 -- the gateway is x -9..9
	wallRun(-WX - wallT / 2, -gateX - 3.2, -WZ - wallT / 2, -WZ + wallT / 2)
	wallRun(gateX + 3.2, WX + wallT / 2, -WZ - wallT / 2, -WZ + wallT / 2)
	wallRun(-WX - wallT / 2, -WX + wallT / 2, -WZ + wallT / 2, WZ - wallT / 2)
	wallRun(WX - wallT / 2, WX + wallT / 2, -WZ + wallT / 2, WZ - wallT / 2)
	-- The back wall carries the service gate (barred, locked).
	Kit.wall(b, {
		a = V(-WX - wallT / 2, WZ),
		b = V(WX + wallT / 2, WZ),
		y0 = 0,
		h = wallH,
		floor = 0,
		t = wallT,
		color = wallCol,
		mat = M.Concrete,
		ops = {
			{
				c = 50,
				w = 4.4,
				kind = "door",
				style = "bars",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Service gate",
				top = 7.6,
				swing = -1,
				inside = -1, -- (the grounds, this side of the back wall)
			},
		},
	})
	Kit.dbox(b, grounds, -WX - 1, WX + 1, wallH, wallH + 0.4, WZ - 1, WZ + 1, K.PaleStone, M.Concrete)
	-- Pillars every ~24 along the wall.
	local function pillar(x: number, z: number, big: boolean?)
		local s = if big then 1.6 else 1.3
		local h = if big then 11 else 9.4
		Kit.box(b, grounds, x - s, x + s, -0.6, h, z - s, z + s, K.PaleStone, M.Concrete, { Name = "Pillar" })
		Kit.dbox(b, grounds, x - s - 0.25, x + s + 0.25, h, h + 0.5, z - s - 0.25, z + s + 0.25, K.Stone, M.Concrete)
		-- (OutLooks' "gatepier": a plinth, a necking, and steps and a ball on the cap)
		OutLooks.pillar(grounds, Kit.cf(b, x, 0, z), s, h, K.PaleStone, big == true)
	end
	local nx = math.max(2, math.floor((2 * WX) / 24 + 0.5))
	for i = 0, nx do
		local x = -WX + 2 * WX * i / nx
		if math.abs(x) > gateX + 4 then
			pillar(x, -WZ)
		end
		if math.abs(x - 50) > 4 then
			pillar(x, WZ)
		end
	end
	local nz = math.max(2, math.floor((2 * WZ) / 24 + 0.5))
	for i = 1, nz - 1 do
		local z = -WZ + 2 * WZ * i / nz
		pillar(-WX, z)
		pillar(WX, z)
	end
	-- The main gate: two tall pillars with lanterns, the iron leaves standing open.
	for _, sx in { -1, 1 } do
		pillar(sx * (gateX + 1.6), -WZ, true)
		Kit.bulb(b, grounds, sx * (gateX + 1.6), 12.3, -WZ, 30, 1.4, {
			size = Vector3.new(1.1, 1.5, 1.1),
			shadows = false,
			name = "GateLantern",
		})
		-- (OutLooks' "lantern": bars, a roof and a foot round it, on the pillar)
		OutLooks.lantern(grounds, Kit.cf(b, sx * (gateX + 1.6), 12.3, -WZ), 1.1, 1.5, 1.1, 0)
		-- (a leaf folded back along the hedge line: rails and bars, decorative)
		local hx = sx * gateX
		local z0, z1 = -WZ + 0.6, -WZ + 9.4
		for _, y in { 0.8, 6.6, 7.4 } do
			Kit.dbox(b, grounds, hx - 0.12, hx + 0.12, y, y + 0.3, z0, z1, K.Iron, M.Metal)
		end
		for i = 0, 10 do
			local z = z0 + (z1 - z0) * i / 10
			Kit.dbox(b, grounds, hx - 0.09, hx + 0.09, 0.4, 7.9, z - 0.09, z + 0.09, K.Iron, M.Metal)
		end
	end
	Kit.bulb(b, grounds, 50, 7.2, WZ - 1.5, 18, 1.1, { size = Vector3.new(0.7, 0.9, 0.5), name = "GateLamp" })
	OutLooks.lantern(grounds, Kit.cf(b, 50, 7.2, WZ - 1.5), 0.7, 0.9, 0.5, 0.7)

	-- Driveway, forecourt, fountain, hedges, lamp posts. ----------------------------------------------
	Kit.slab(b, grounds, -7, 7, -WZ - wallT / 2, -42, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Driveway" })
	if roadEdge < -WZ - wallT / 2 - 0.5 then
		Kit.slab(b, grounds, -8, 8, roadEdge, -WZ - wallT / 2, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Apron" })
	end
	Kit.slab(b, grounds, -24, 24, -42, -24.8, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Forecourt" })
	local fz = -33.4
	Parts.disc(grounds, Kit.pos(b, 0, 0.9, fz), 9, 1.4, K.PaleStone, M.Concrete).Name = "Fountain"
	local water = Parts.disc(grounds, Kit.pos(b, 0, 1.62, fz), 8, 0.06, K.Water, M.Glass)
	water.Transparency = 0.3
	water.CanCollide = false
	water.CastShadow = false
	Kit.column(b, grounds, 0, 1.6, fz, 3.4, 1.0, K.PaleStone, M.Concrete)
	Parts.disc(grounds, Kit.pos(b, 0, 5.1, fz), 3, 0.4, K.PaleStone, M.Concrete)
	Kit.bulb(b, grounds, 0, 1.75, fz, 22, 1.1, {
		size = Vector3.new(0.6, 0.2, 0.6),
		glow = Color3.fromRGB(200, 230, 255),
		color = Color3.fromRGB(190, 220, 255),
		name = "FountainLight",
	})
	-- (OutLooks' "fountain": a course and a lip round the basin, collars, a spout and a ball)
	OutLooks.fountain(grounds, Kit.cf(b, 0, 0.2, fz), 9, K.PaleStone)
	for _, sx in { -1, 1 } do
		Kit.hedge(b, grounds, sx * 8.4 - 0.8, sx * 8.4 + 0.8, -WZ + 11, -44, 3.4)
		for _, z in { -66, -50 } do
			Kit.lampPost(b, grounds, sx * 11.5, z, 12, Vector3.new(-sx, 0, 0), 38, 1.6, {
				glow = C.Bulb,
				color = C.Warm,
			})
		end
	end

	-- Garden: terrace, pool, trees, bushes. --------------------------------------------------------------
	Kit.slab(
		b,
		grounds,
		HX0 - IN,
		HX1 + IN,
		HZ1 + IN,
		HZ1 + 6,
		0.2,
		1.2,
		K.Paving,
		M.Concrete,
		nil,
		{ Name = "Terrace" }
	)
	Kit.slab(b, grounds, -3, 3, HZ1 + 6, 40, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "GardenPath" })
	Kit.slab(b, grounds, -21, 21, 40, 64, 0.2, 1.2, K.Paving, M.Concrete, { { x0 = -16, x1 = 16, z0 = 44, z1 = 60 } }, {
		Name = "PoolDeck",
	})
	local poolFloor = -3.8
	Kit.box(b, grounds, -16, 16, poolFloor - 0.6, poolFloor, 44, 60, Color3.fromRGB(120, 170, 190), M.SmoothPlastic, {
		Name = "PoolFloor",
	})
	for _, r in { { -16.4, 16.4, 43.6, 44 }, { -16.4, 16.4, 60, 60.4 }, { -16.4, -16, 44, 60 }, { 16, 16.4, 44, 60 } } do
		Kit.box(
			b,
			grounds,
			r[1],
			r[2],
			poolFloor - 0.6,
			0.2,
			r[3],
			r[4],
			Color3.fromRGB(150, 186, 198),
			M.SmoothPlastic,
			{
				Name = "PoolWall",
			}
		)
	end
	-- Steps out at the east end.
	for i = 1, 3 do
		local top = poolFloor + i * 1.0
		Kit.box(
			b,
			grounds,
			16 - i * 1.4,
			16 - (i - 1) * 1.4,
			poolFloor,
			top,
			54,
			60,
			Color3.fromRGB(150, 186, 198),
			M.SmoothPlastic,
			{
				Name = "PoolStep",
			}
		)
	end
	Kit.box(b, grounds, -16, 16, poolFloor, -0.4, 44, 60, K.Water, M.Glass, {
		Name = "PoolWater",
		Transparency = 0.45,
		CanCollide = false,
		CanQuery = false,
		CastShadow = false,
	})
	for _, x in { -8, 8 } do
		Kit.bulb(b, grounds, x, poolFloor + 1.2, 44.3, 26, 1.2, {
			size = Vector3.new(0.8, 0.8, 0.15),
			glow = Color3.fromRGB(190, 230, 255),
			color = Color3.fromRGB(150, 210, 255),
			name = "PoolLight",
		})
	end
	for _, p in { { -70, -60 }, { 70, -60 }, { -74, 12 }, { 74, 12 }, { -60, 64 }, { 60, 64 } } do
		if math.abs(p[1]) < WX - 6 and math.abs(p[2]) < WZ - 6 then
			pcall(Nature.forestTree, grounds, Kit.pos(b, p[1], 0, p[2]), rng, "mixed")
		end
	end
	-- (Planted along the front, then stood clear of the walls and their sills, the portico and
	-- its steps, and the uplights: Parts.standClear.)
	local keep: { Parts.Solid } = {
		{ x0 = HX0 - IN - 0.5, x1 = HX1 + IN + 0.5, z0 = HZ0 - IN - 0.5, z1 = HZ1 + IN + 0.5 },
		{ x0 = -11, x1 = 11, z0 = -24.8, z1 = HZ0 },
	}
	for _, x in UPLIGHTS do
		table.insert(keep, { x0 = x - 0.5, x1 = x + 0.5, z0 = HZ0 - 1.9, z1 = HZ0 - 1.3 })
	end
	for _, x in { -36, -26, -16, 16, 26, 36 } do
		local ok, bush = pcall(Nature.bush, grounds, Kit.pos(b, x, 0, HZ0 - 3.2), rng, true)
		if ok then
			Parts.standClear(bush, b.frame, keep)
		end
	end

	-- Outside lights: floods on the wall's corners, uplights on the façade, terrace lanterns.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (WX - 3.5), sz * (WZ - 3.5)
			Kit.column(b, grounds, x, 0, z, 15, 0.6, C.Pole, M.Metal)
			OutLooks.mast(grounds, Kit.cf(b, x, 0, z), 15, 0.6, C.Pole) -- (a footing, a base section, bands)
			Kit.spot(b, grounds, Vector3.new(x, 15.4, z), Vector3.new(sx * 18, 0, sz * 12 + 8), 95, 60, 1.6, {
				head = Vector3.new(2, 1.4, 0.6),
				color = Color3.fromRGB(255, 236, 214),
			})
		end
	end
	for _, x in UPLIGHTS do
		Kit.spot(b, grounds, Vector3.new(x, 0.5, HZ0 - 1.6), Vector3.new(x, 26, HZ0), 32, 50, 0.9, {
			head = Vector3.new(0.9, 0.6, 0.4),
		})
	end
	for _, x in { -14, 14 } do
		Kit.bulb(
			b,
			shell,
			x,
			FLOOR + 8.6,
			HZ1 + IN + 0.5,
			24,
			1.2,
			{ size = Vector3.new(0.8, 1.2, 0.8), name = "Lantern" }
		)
		-- (OutLooks' "lantern": its -Z out from the back wall)
		OutLooks.lantern(shell, Kit.cf(b, x, FLOOR + 8.6, HZ1 + IN + 0.5, math.pi), 0.8, 1.2, 0.8, 0.5)
	end

	-- The house: foundation, floors, the portico. ------------------------------------------------------
	Kit.slab(
		b,
		shell,
		HX0 - IN,
		HX1 + IN,
		HZ0 - IN,
		HZ1 + IN,
		BCEIL,
		BCEIL + 0.8,
		K.Stone,
		M.Concrete,
		{ { x0 = BX0 - IN, x1 = BX1 + IN, z0 = BZ0 - IN, z1 = BZ1 + IN } },
		{ Name = "Foundation" }
	)
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	local floorCol = Parts.jitter(rng, C.Floor, 0.1)
	Kit.slab(b, shell, HX0 - IN, HX1 + IN, HZ0 - IN, HZ1 + IN, FLOOR, SLAB, floorCol, M.WoodPlanks, { BS })
	-- Marble in the hall, both floors.
	local marbleProps = { Name = "Marble", CanCollide = false, CanQuery = false, CastShadow = false }
	Kit.slab(
		b,
		inner,
		-HALL + IW,
		HALL - IW,
		HZ0 + IN,
		HZ1 - IN,
		FLOOR + 0.04,
		0.04,
		K.Marble,
		M.Marble,
		{ BS },
		marbleProps
	)
	Kit.slab(b, shell, HX0 - IN, HX1 + IN, HZ0 - IN, HZ1 + IN, F2, SLAB, floorCol, M.WoodPlanks, { GS })
	Kit.slab(
		b,
		inner,
		-HALL + IW,
		HALL - IW,
		HZ0 + IN,
		HZ1 - IN,
		F2 + 0.04,
		0.04,
		K.Marble,
		M.Marble,
		{ GS },
		marbleProps
	)
	local roofY = F2 + WALL_H + 0.8
	Kit.box(
		b,
		shell,
		HX0 - 0.8,
		HX1 + 0.8,
		F2 + WALL_H,
		roofY,
		HZ0 - 0.8,
		HZ1 + 0.8,
		Color3.fromRGB(236, 232, 224),
		M.SmoothPlastic,
		{
			Name = "Roof",
		}
	)
	for _, r in
		{
			{ HX0 - 0.8, HX1 + 0.8, HZ0 - 0.8, HZ0 - 0.2 },
			{ HX0 - 0.8, HX1 + 0.8, HZ1 + 0.2, HZ1 + 0.8 },
			{ HX0 - 0.8, HX0 - 0.2, HZ0 - 0.2, HZ1 + 0.2 },
			{ HX1 + 0.2, HX1 + 0.8, HZ0 - 0.2, HZ1 + 0.2 },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY, roofY + 2.4, r[3], r[4], K.PaleStone, M.Concrete)
		Kit.dbox(b, shell, r[1] - 0.3, r[2] + 0.3, F2 - 1.2, F2 - 0.4, r[3] - 0.3, r[4] + 0.3, K.PaleStone, M.Concrete)
	end
	for _, x in { -36, 36 } do
		Kit.dbox(b, shell, x - 1.6, x + 1.6, roofY, roofY + 6, 18, 21, Color3.fromRGB(150, 140, 128), M.Brick) -- chimneys
	end
	-- Portico: a stone floor and steps, four columns, a roof and a pediment.
	Kit.box(b, shell, -11, 11, BCEIL, FLOOR, -22, HZ0 - IN, K.PaleStone, M.Concrete, { Name = "Portico" })
	Kit.box(b, shell, -11, 11, -0.6, 0.8, -23.4, -22, K.PaleStone, M.Concrete, { Name = "Step" })
	Kit.box(b, shell, -11, 11, -0.6, 0.3, -24.8, -23.4, K.PaleStone, M.Concrete, { Name = "Step" })
	for _, x in { -9.5, -3.5, 3.5, 9.5 } do
		Kit.column(b, shell, x, FLOOR, -21, F2 + WALL_H - FLOOR, 1.6, K.Marble, M.Marble)
	end
	Kit.box(
		b,
		shell,
		-11.5,
		11.5,
		F2 + WALL_H,
		roofY,
		-22.5,
		HZ0 - 0.8,
		Color3.fromRGB(236, 232, 224),
		M.SmoothPlastic,
		{
			Name = "PorticoRoof",
		}
	)
	for _, sx in { -1, 1 } do
		Parts.wedge(
			shell,
			Vector3.new(0.8, 4, 11.5),
			Kit.cf(b, sx * 5.75, roofY + 2, -22.1) * CFrame.Angles(0, -sx * math.pi / 2, 0),
			K.PaleStone,
			M.Concrete,
			{ Name = "Pediment" }
		)
	end
	Kit.bulb(b, shell, 0, F2 + WALL_H - 2.6, -18, 26, 1.3, {
		size = Vector3.new(1.2, 1.8, 1.2),
		name = "PorticoLantern",
	})

	-- Ground floor walls. ----------------------------------------------------------------------------------
	local tall = { bottom = 2.4, top = 10 }
	local function win(c: number, w: number?, t: { bottom: number, top: number }?): Kit.Op
		local d = t or tall
		return { c = c, w = w or 6, kind = "window", bottom = d.bottom, top = d.top }
	end
	Kit.shell(b, 0, (HZ0 + HZ1) / 2, HX1 - HX0, HZ1 - HZ0, FLOOR, WALL_H, 0, stone, M.Concrete, plaster, {
		front = {
			win(-35),
			win(-24),
			win(-7.5, 3, { bottom = 1.0, top = 10 }),
			{
				c = 0,
				w = 5,
				kind = "door",
				doorKind = "Front",
				key = Kit.KEY,
				label = "Front door",
				leaf = wood,
				top = 9,
			},
			win(7.5, 3, { bottom = 1.0, top = 10 }),
			win(24),
			win(35),
		},
		back = {
			win(-34),
			{
				c = -27,
				w = 4.6,
				kind = "door",
				style = "glass",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Garden door",
			},
			win(-20),
			win(-6, 3.6),
			win(6, 3.6),
			win(20),
			win(34),
		},
		left = { win(-9), win(-1), win(15), win(23) },
		right = {
			win(-9),
			win(-1),
			win(14),
			{
				c = 24,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Kitchen door",
				leaf = Color3.fromRGB(200, 196, 186),
			},
		},
	})
	Kit.wall(b, {
		a = V(-HALL, HZ0),
		b = V(-HALL, HZ1),
		y0 = FLOOR,
		h = WALL_H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = { { c = -3, w = 6, kind = "arch", top = 9 }, { c = 19, w = 5, kind = "arch", top = 9 } },
	})
	Kit.wall(b, {
		a = V(HALL, HZ0),
		b = V(HALL, HZ1),
		y0 = FLOOR,
		h = WALL_H,
		floor = 0,
		inset = IN,
		color = plaster,
		ops = {
			{ c = -3, w = 4.2, kind = "door", label = "Study", key = Kit.KEY, swing = 1, inside = 1, leaf = wood },
			{ c = 19, w = 5, kind = "arch", top = 9 },
		},
	})
	Kit.wall(b, {
		a = V(HX0 + IN, WING_Z),
		b = V(-HALL - IW, WING_Z),
		y0 = FLOOR,
		h = WALL_H,
		floor = 0,
		color = plaster,
		ops = { { c = -27, w = 5, kind = "arch", top = 9 } },
	})
	Kit.wall(
		b,
		{ a = V(HALL + IW, WING_Z), b = V(HX1 - IN, WING_Z), y0 = FLOOR, h = WALL_H, floor = 0, color = plaster }
	)

	-- Upstairs walls. -------------------------------------------------------------------------------------------
	local bathWin = { bottom = 4.4, top = 9 }
	Kit.shell(b, 0, (HZ0 + HZ1) / 2, HX1 - HX0, HZ1 - HZ0, F2, WALL_H, 1, stone, M.Concrete, plaster, {
		front = { win(-35), win(-24), win(0, 8), win(24), win(35) },
		back = { win(-34, 4, bathWin), win(-19, 4, bathWin), win(0, 6), win(20), win(34) },
		left = { win(-9), win(-1), win(19, 4, bathWin) },
		right = { win(-9), win(-1), win(15), win(23) },
	})
	Kit.wall(b, {
		a = V(-HALL, HZ0),
		b = V(-HALL, HZ1),
		y0 = F2,
		h = WALL_H,
		floor = 1,
		inset = IN,
		color = plaster,
		ops = { { c = -3, w = 4.2, kind = "door", label = "Bedroom", swing = -1, leaf = wood } },
	})
	Kit.wall(b, {
		a = V(HALL, HZ0),
		b = V(HALL, HZ1),
		y0 = F2,
		h = WALL_H,
		floor = 1,
		inset = IN,
		color = plaster,
		ops = { { c = -3, w = 4, kind = "arch" }, { c = 19, w = 4, kind = "arch" } },
	})
	Kit.wall(b, {
		a = V(HX0 + IN, WING_Z),
		b = V(-HALL - IW, WING_Z),
		y0 = F2,
		h = WALL_H,
		floor = 1,
		color = plaster,
		ops = { { c = -34, w = 4, kind = "arch" }, { c = -19, w = 4, kind = "arch" } },
	})
	Kit.wall(b, { a = V(-26, WING_Z + IW), b = V(-26, HZ1 - IN), y0 = F2, h = WALL_H, floor = 1, color = plaster })
	Kit.wall(b, { a = V(HALL + IW, WING_Z), b = V(HX1 - IN, WING_Z), y0 = F2, h = WALL_H, floor = 1, color = plaster })

	-- Stairs: the grand stair (solid) with its balustrade; the basement stair with rails.
	-- (a marble kerb down each side, for the banisters' balusters to stand on: PropLooks', "stairs")
	Kit.stairs(b, shell, GS, FLOOR, F2, "+z", 15, K.Marble, M.Marble, true, nil, { kerb = 0.5 })
	for _, sx in { -1, 1 } do
		Kit.banister(b, shell, GS, sx * (GS.x1 + 0.2), FLOOR, F2, "+z", 15, 3.2, wood)
		Parts.beam(
			shell,
			Kit.pos(b, sx * (GS.x1 + 0.2), FLOOR + 3.2, GS.z0),
			Kit.pos(b, sx * (GS.x1 + 0.2), F2 + 3.2, GS.z1),
			0.35,
			0.35,
			wood,
			M.Wood,
			{ Name = "Banister", CanCollide = false, CastShadow = false }
		)
		Kit.rail(b, shell, sx * (GS.x1 + 0.15), GS.z0, sx * (GS.x1 + 0.15), GS.z1, F2, wood, "turned")
	end
	Kit.rail(b, shell, GS.x0, GS.z0 - 0.15, GS.x1, GS.z0 - 0.15, F2, wood, "turned")
	Kit.stairs(b, shell, BS, BFLOOR, FLOOR, "+x", 14, K.Stone, M.Concrete)
	Kit.rail(b, shell, BS.x0, BS.z0 - 0.15, BS.x1, BS.z0 - 0.15, FLOOR, wood, "turned")
	Kit.rail(b, shell, BS.x0, BS.z1 + 0.15, BS.x1, BS.z1 + 0.15, FLOOR, wood, "turned")
	Kit.rail(b, shell, BS.x0 - 0.15, BS.z0, BS.x0 - 0.15, BS.z1, FLOOR, wood, "turned")

	-- Basement: floor, walls, rooms. -------------------------------------------------------------------------
	Kit.box(b, shell, BX0 - IN, BX1 + IN, BFLOOR - 1, BFLOOR, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "BasementFloor",
	})
	local bh = BCEIL - BFLOOR
	Kit.shell(
		b,
		0,
		(BZ0 + BZ1) / 2,
		BX1 - BX0,
		BZ1 - BZ0,
		BFLOOR,
		bh,
		-1,
		K.Stone,
		M.Concrete,
		Color3.fromRGB(200, 194, 182),
		{}
	)
	Kit.wall(b, {
		a = V(BX0, VAULT_Z),
		b = V(BX1, VAULT_Z),
		y0 = BFLOOR,
		h = bh,
		floor = -1,
		inset = IN,
		t = 1.0,
		color = Color3.fromRGB(176, 172, 164),
		mat = M.Concrete,
		ops = {
			{
				c = 0,
				w = 5,
				kind = "door",
				style = "steel",
				doorKind = "Vault",
				key = Kit.KEY_VAULT,
				label = "Vault door",
				swing = -1,
				inside = -1, -- (the vault, in front of the wall)
				top = 8,
			},
			{ c = -17, w = 4, kind = "arch" },
			{
				c = 17,
				w = 4.2,
				kind = "door",
				label = "Security room",
				swing = -1,
				leaf = Color3.fromRGB(130, 134, 138),
			},
		},
	})
	for _, sx in { -1, 1 } do
		Kit.wall(b, {
			a = V(sx * 12, BZ0 + IN),
			b = V(sx * 12, VAULT_Z - 0.5),
			y0 = BFLOOR,
			h = bh,
			floor = -1,
			t = 1.0,
			color = Color3.fromRGB(176, 172, 164),
			mat = M.Concrete,
		})
	end

	-- Ground floor rooms. ------------------------------------------------------------------------------------------
	local function corners(list: { CFrame })
		for _, cf in list do
			table.insert(house.corners, cf.Position)
		end
	end
	local living = Kit.furnish(b, inner, "living", HX0, -HALL, HZ0, WING_Z, FLOOR, 0)
	Kit.room(b, "living room", 0, living.loot, { living.people[1] }, living.big)
	corners(living.big)
	-- The dining room: a long table and two sideboards.
	local diningLoot: { CFrame } = {}
	local dt = Kit.piece(b, inner, "diningtable", -27, FLOOR, 19, 0, { w = 12, d = 4, chairs = 4 })
	Kit.add(diningLoot, dt.loot)
	cabinet(b, inner, HX0 + IN, HX0 + IN + 2, FLOOR, 11, 19, 2.3, -math.pi / 2, 2, diningLoot, wood)
	cabinet(b, inner, -HALL - IW - 2, -HALL - IW, FLOOR, 23.5, 29.2, 3.2, math.pi / 2, 2, diningLoot, wood)
	Kit.dbox(b, inner, -34, -20, FLOOR, FLOOR + 0.05, 14.5, 23.5, Color3.fromRGB(120, 48, 44), M.Fabric)
	Kit.room(b, "dining room", 0, diningLoot)
	-- The study: a reserved corner for its safe.
	local study = Kit.furnish(b, inner, "office", HALL, HX1, HZ0, WING_Z, FLOOR, 0, {
		{ x0 = HX1 - IN - 3.6, x1 = HX1 - IN, z0 = 1.6, z1 = WING_Z - IW },
	})
	Kit.safe(b, inner, HX1 - IN - 1.6, FLOOR, 4.8, math.pi / 2)
	Kit.room(b, "study", 0, study.loot, {}, study.big)
	corners(study.big)
	local kitchen = Kit.furnish(b, inner, "kitchen", HALL, HX1, WING_Z, HZ1, FLOOR, 0)
	Kit.room(b, "kitchen", 0, kitchen.loot, {}, kitchen.big)
	corners(kitchen.big)
	-- The grand hall: pedestals with art along the walls, a console, two settees.
	local hallLoot: { CFrame } = {}
	for _, sx in { -1, 1 } do
		for _, z in { -10, 10 } do
			pedestal(b, inner, sx * (HALL - IW - 1.0), FLOOR, z, sx * math.pi / 2, hallLoot)
		end
	end
	Kit.dbox(b, inner, -7, 7, FLOOR, FLOOR + 0.05, -12.5, -2.5, Color3.fromRGB(110, 44, 42), M.Fabric)
	Kit.room(b, "grand hall", 0, hallLoot)
	Kit.corner(b, -HALL + 1.4, FLOOR, HZ1 - 1.4)
	Kit.corner(b, HALL - 1.4, FLOOR, HZ1 - 1.4)

	-- Upstairs rooms. --------------------------------------------------------------------------------------------------
	local master = Kit.furnish(b, inner, "bedroom", HX0, -HALL, HZ0, WING_Z, F2, 1)
	Kit.room(b, "master bedroom", 1, master.loot, { master.people[1] }, master.big)
	corners(master.big)
	local bath = Kit.furnish(b, inner, "bath", HX0, -26, WING_Z, HZ1, F2, 1)
	Kit.room(b, "master bathroom", 1, bath.loot, {}, bath.big)
	-- The dressing room: wardrobes, a jewellery dresser, the second safe.
	local dressLoot: { CFrame } = {}
	for _, z in { 12, 17 } do
		Kit.piece(b, inner, "wardrobe", -HALL - IW - 1.05, F2, z, math.pi / 2)
	end
	local dr = Kit.piece(b, inner, "dresser", -19, F2, HZ1 - IN - 0.95, 0, { w = 5 })
	Kit.add(dressLoot, dr.loot)
	cabinet(b, inner, -25.75, -23.75, F2, 14, 20, 3.4, -math.pi / 2, 2, dressLoot, Color3.fromRGB(230, 224, 214))
	Kit.safe(b, inner, -HALL - IW - 1.6, F2, 25.6, math.pi / 2)
	Kit.room(b, "bedroom dressing room", 1, dressLoot)
	local bed2 = Kit.furnish(b, inner, "bedroom", HALL, HX1, HZ0, WING_Z, F2, 1)
	Kit.room(b, "guest bedroom", 1, bed2.loot, { bed2.people[1] }, bed2.big)
	corners(bed2.big)
	local bed3 = Kit.furnish(b, inner, "kidroom", HALL, HX1, WING_Z, HZ1, F2, 1)
	Kit.room(b, "kid's room", 1, bed3.loot, {}, bed3.big)
	corners(bed3.big)
	-- The gallery: pedestals round the stairwell, a settee at the window.
	local galleryLoot: { CFrame } = {}
	for _, sx in { -1, 1 } do
		for _, z in { 1, 13 } do
			pedestal(b, inner, sx * (HALL - IW - 1.0), F2, z, sx * math.pi / 2, galleryLoot)
		end
	end
	local settee = Kit.piece(b, inner, "sofa", 0, F2, HZ0 + IN + 1.7, math.pi, { w = 7 })
	Kit.add(galleryLoot, settee.loot)
	Kit.room(b, "upstairs hall gallery", 1, galleryLoot)
	Kit.corner(b, -HALL + 1.4, F2, HZ1 - 1.4)
	Kit.corner(b, HALL - 1.4, F2, HZ1 - 1.4)

	-- Basement rooms. ----------------------------------------------------------------------------------------------------
	local cellarLoot: { CFrame } = {}
	local cellarCol = Color3.fromRGB(74, 50, 38)
	cabinet(b, inner, BX0 + IN + 0.2, -13, BFLOOR, BZ1 - IN - 1.6, BZ1 - IN, 3.4, 0, 3, cellarLoot, cellarCol)
	cabinet(b, inner, 13, BX1 - IN - 0.2, BFLOOR, BZ1 - IN - 1.6, BZ1 - IN, 3.4, 0, 3, cellarLoot, cellarCol)
	for _, sx in { -1, 1 } do
		-- Storage racks up the side walls (a dark wooden grid, no spots).
		-- ("cellarrack": an open rack of bays with crates and jars in them. LandmarkLooks'.)
		local x = sx * (BX1 - IN - 0.8)
		if
			not LandmarkLooks.cellarRack(inner, Kit.cf(b, x, BFLOOR, 16.35, sx * math.pi / 2), 6.3, 1.6, 7, cellarCol)
		then
			Kit.box(
				b,
				inner,
				x - 0.8,
				x + 0.8,
				BFLOOR,
				BFLOOR + 7,
				13.2,
				19.5,
				cellarCol,
				M.Wood,
				{ Name = "StorageRack" }
			)
			Kit.dbox(
				b,
				inner,
				x - sx * 0.82,
				x - sx * 0.78,
				BFLOOR + 0.4,
				BFLOOR + 6.6,
				13.5,
				19.2,
				Color3.fromRGB(40, 54, 44),
				M.Glass
			)
		end
	end
	table_(b, inner, 0, BFLOOR, 15.6, 4.6, 2.4, 2, 1, cellarLoot, cellarCol)
	Kit.room(b, "basement cellar", -1, cellarLoot)
	Kit.corner(b, BX0 + 1.4, BFLOOR, 21.5)
	Kit.corner(b, BX1 - 1.4, BFLOOR, 21.5)
	-- The vault: tables of gold, shelves, pedestals, the third safe.
	local vaultLoot: { CFrame } = {}
	for _, sx in { -1, 1 } do
		for _, z in { 1, 6.5 } do
			table_(b, inner, sx * 7, BFLOOR, z, 4, 2.4, 2, 2, vaultLoot, Color3.fromRGB(60, 62, 66), true)
		end
		local rack = Kit.piece(b, inner, "shelfrack", sx * 7, BFLOOR, BZ0 + IN + 1.0, 0, { w = 6 })
		Kit.add(vaultLoot, rack.loot)
		Kit.add(vaultLoot, rack.big)
		pedestal(b, inner, sx * 10.4, BFLOOR, 9.4, sx * math.pi / 2, vaultLoot)
	end
	Kit.safe(b, inner, 0, BFLOOR, BZ0 + IN + 1.7, math.pi, 1.15)
	Kit.room(b, "vault", -1, vaultLoot)
	-- Storage and the security room.
	local storeLoot: { CFrame } = {}
	for _, z in { 0, 7 } do
		local rack = Kit.piece(b, inner, "shelfrack", BX0 + IN + 1.0, BFLOOR, z, -math.pi / 2, { w = 6 })
		Kit.add(storeLoot, rack.loot)
		Kit.add(storeLoot, rack.big)
	end
	-- (their labels face the room, -x: LandmarkLooks' front is -Z)
	local card = Color3.fromRGB(170, 140, 98)
	if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, -14.5, BFLOOR, -1.1, math.pi / 2), 3, 3, 2.4, card) then
		Kit.box(b, inner, -16, -13, BFLOOR, BFLOOR + 2.4, -2.6, 0.4, card, M.Cardboard, { Name = "Boxes" })
	end
	Kit.room(b, "basement storage", -1, storeLoot)
	Kit.corner(b, -13.6, BFLOOR, 10)
	local secLoot: { CFrame } = {}
	local sx0 = 12.5
	-- ("cctv": the desk on two ends with a pedestal of drawers, a keyboard, a recorder, and the
	-- four monitors on feet, their screens where they were. ShopLooks'; else the planks.)
	if
		not ShopLooks.cctv(inner, Kit.cf(b, sx0 + 1.2, BFLOOR, 2, -math.pi / 2), 8, { -3, -1.2, 0.6, 2.4 }, C.DarkWood)
	then
		Kit.box(
			b,
			inner,
			sx0 + 0.1,
			sx0 + 2.3,
			BFLOOR + 2.5,
			BFLOOR + 2.7,
			-2,
			6,
			C.DarkWood,
			M.Wood,
			{ Name = "MonitorDesk" }
		)
		Kit.box(
			b,
			inner,
			sx0 + 0.1,
			sx0 + 2.1,
			BFLOOR,
			BFLOOR + 2.5,
			-2,
			-1.6,
			C.DarkWood,
			M.Wood,
			{ Name = "MonitorDesk" }
		)
		Kit.box(
			b,
			inner,
			sx0 + 0.1,
			sx0 + 2.1,
			BFLOOR,
			BFLOOR + 2.5,
			5.6,
			6,
			C.DarkWood,
			M.Wood,
			{ Name = "MonitorDesk" }
		)
		for i = 0, 3 do
			local z = -1 + i * 1.8
			Kit.dbox(
				b,
				inner,
				sx0 + 0.3,
				sx0 + 0.5,
				BFLOOR + 3.3,
				BFLOOR + 4.5,
				z - 0.75,
				z + 0.75,
				C.Black,
				M.SmoothPlastic
			)
			Kit.dbox(
				b,
				inner,
				sx0 + 0.5,
				sx0 + 0.52,
				BFLOOR + 3.4,
				BFLOOR + 4.4,
				z - 0.65,
				z + 0.65,
				Color3.fromRGB(70, 96, 120),
				M.Neon,
				{ Name = "Screen" } -- (a monitor: it stays on with the room dark, Career/RoomLights)
			)
		end
	end
	table.insert(secLoot, Kit.cf(b, sx0 + 1.4, BFLOOR + 2.7, 4.6, -math.pi / 2))
	Kit.room(b, "basement security room", -1, secLoot)
	Kit.corner(b, BX1 - 1.4, BFLOOR, BZ0 + 1.4)

	-- Lights. ------------------------------------------------------------------------------------------------------------------
	local warm = Color3.fromRGB(255, 218, 176)
	-- A chandelier hangs `drop` below the ceiling at `ceil` on a rod.
	-- (`hoop`, Shared.CareerLooks' "chandelier": a wider one, two tiers, that many studs across)
	local function chandelier(x: number, ceil: number, z: number, range: number, drop: number, hoop: number?)
		Kit.ceiling(b, inner, x, ceil - drop, z, range, {
			panel = Vector3.new(2.6, 0.5, 2.6),
			color = warm,
			brightness = 1.2,
			hoop = hoop,
		})
		Kit.dbox(
			b,
			inner,
			x - 0.08,
			x + 0.08,
			ceil - drop,
			ceil,
			z - 0.08,
			z + 0.08,
			Color3.fromRGB(176, 150, 90),
			M.Metal
		)
	end
	chandelier(0, FLOOR + WALL_H, -8, 30, 1.4)
	chandelier(0, FLOOR + WALL_H, 22, 26, 1.4)
	chandelier(-27, FLOOR + WALL_H, -3, 28, 1.2)
	chandelier(-27, FLOOR + WALL_H, 19, 26, 1.2, 4.6) -- (the dining room's, over a table 12 long)
	Kit.ceiling(b, inner, 27, FLOOR + WALL_H, -3, 24, { color = warm })
	Kit.ceiling(b, inner, 27, FLOOR + WALL_H, 19, 24, { color = warm })
	chandelier(0, F2 + WALL_H, -8, 26, 1.2)
	chandelier(0, F2 + WALL_H, 22, 24, 1.2)
	Kit.ceiling(b, inner, -27, F2 + WALL_H, -3, 24, { color = warm, on = rng:NextNumber() < 0.8 })
	Kit.ceiling(b, inner, -34, F2 + WALL_H, 19, 16, { color = warm, on = rng:NextNumber() < 0.6 })
	Kit.ceiling(b, inner, -19, F2 + WALL_H, 19, 16, { color = warm })
	Kit.ceiling(b, inner, 27, F2 + WALL_H, -3, 22, { color = warm, on = rng:NextNumber() < 0.7 })
	Kit.ceiling(b, inner, 27, F2 + WALL_H, 19, 22, { color = warm, on = rng:NextNumber() < 0.5 })
	Kit.ceiling(b, inner, -10, BCEIL, 19, 22, { color = warm, brightness = 1.0 })
	Kit.ceiling(b, inner, 10, BCEIL, 16, 20, { color = warm, brightness = 1.0 })
	Kit.ceiling(b, inner, 0, BCEIL, 4, 22, { color = K.Cold, brightness = 1.2 })
	Kit.ceiling(b, inner, -17, BCEIL, 4, 14, { color = K.Cold, brightness = 0.9 })
	Kit.ceiling(b, inner, 17, BCEIL, 4, 14, { color = K.Cold, brightness = 0.9 })

	-- Inside boxes.
	Kit.inside(b, HX0 + IN, HX1 - IN, FLOOR, F2 - SLAB, HZ0 + IN, HZ1 - IN, 0)
	Kit.inside(b, HX0 + IN, HX1 - IN, F2, F2 + WALL_H, HZ0 + IN, HZ1 - IN, 1)
	Kit.inside(b, BX0 + IN, BX1 - IN, BFLOOR, BCEIL, BZ0 + IN, BZ1 - IN, -1)
	-- Its rooms, for their lights and switches (Career/RoomLights): on their walls' lines.
	for _, rm in
		{
			{ "grand hall", 0, -HALL, HALL, HZ0, HZ1 },
			{ "living room", 0, HX0, -HALL, HZ0, WING_Z },
			{ "dining room", 0, HX0, -HALL, WING_Z, HZ1 },
			{ "study", 0, HALL, HX1, HZ0, WING_Z },
			{ "kitchen", 0, HALL, HX1, WING_Z, HZ1 },
			{ "upstairs hall gallery", 1, -HALL, HALL, HZ0, HZ1 },
			{ "master bedroom", 1, HX0, -HALL, HZ0, WING_Z },
			{ "master bathroom", 1, HX0, -26, WING_Z, HZ1 },
			{ "bedroom dressing room", 1, -26, -HALL, WING_Z, HZ1 },
			{ "guest bedroom", 1, HALL, HX1, HZ0, WING_Z },
			{ "kid's room", 1, HALL, HX1, WING_Z, HZ1 },
			{ "basement cellar", -1, BX0, BX1, VAULT_Z, BZ1 },
			{ "vault", -1, -12, 12, BZ0, VAULT_Z },
			{ "basement storage", -1, BX0, -12, BZ0, VAULT_Z },
			{ "basement security room", -1, 12, BX1, BZ0, VAULT_Z },
		} :: { { any } }
	do
		local y0 = if rm[2] == 0 then FLOOR elseif rm[2] == 1 then F2 else BFLOOR
		Kit.lightRoom(b, {
			name = rm[1],
			floor = rm[2],
			x0 = rm[3],
			x1 = rm[4],
			z0 = rm[5],
			z1 = rm[6],
			y0 = y0,
			y1 = if rm[2] == -1 then BCEIL else y0 + WALL_H,
		})
	end

	-- Cameras.
	Kit.camera(b, Vector3.new(-gateX - 0.6, 9.8, -WZ + 2.4), Vector3.new(0, 0, -50), Vector3.new(0, 0, 1))
	Kit.camera(b, Vector3.new(-13, 11.5, HZ0 - 1.2), Vector3.new(0, 0, -36), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(HX1 - 1, 11.5, HZ0 - 1.2), Vector3.new(60, 0, -60), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(0, 11.5, HZ1 + 1.2), Vector3.new(0, 0, 52), Vector3.new(0, 0, 1))
	Kit.camera(b, Vector3.new(-HALL + 1.4, FLOOR + 10.5, HZ0 + 1.4), Vector3.new(6, FLOOR, 16), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(HALL - 1.4, F2 + 10.5, HZ1 - 1.4), Vector3.new(-4, F2, -8), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(HX1 - 1.4, FLOOR + 10.5, HZ0 + 1.4), Vector3.new(24, FLOOR, 4), Vector3.new(-1, 0, 0))
	Kit.camera(
		b,
		Vector3.new(BX1 - 1.4, BFLOOR + 9.2, BZ1 - 1.4),
		Vector3.new(0, BFLOOR, VAULT_Z + 0.5),
		Vector3.new(-1, 0, 0)
	)

	-- Guard routes: the front lawns (two), the sides and back (two), the pool, the hall.
	local fx, sxr = WX - 8, WX - 40
	for _, s in { -1, 1 } do
		Kit.route(b, 0, { { s * 14, -WZ + 6 }, { s * fx, -WZ + 6 }, { s * fx, -36 }, { s * 30, -36 } })
	end
	for _, s in { -1, 1 } do
		Kit.route(b, 0, { { s * fx, -28 }, { s * fx, WZ - 8 }, { s * sxr, WZ - 8 }, { s * sxr, -28 } })
	end
	Kit.route(b, 0, { { -28, 38.5 }, { 28, 38.5 }, { 28, WZ - 9 }, { -28, WZ - 9 } })
	Kit.route(b, FLOOR, { { -8, -8 }, { 8, -8 }, { 8, 18.8 }, { -8, 18.8 } })

	house.front = Kit.facing(b, 0, 0.2, -27, 0, HZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt(WX ^ 2 + WZ ^ 2) + 2 }
	return Kit.finish(b)
end

return Mansion
