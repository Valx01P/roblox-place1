-- ModuleScript → Server.Nights.Career.Neighborhood.Prison
-- The prison (kind "Prison"; 2026-12-18, the owner: "another cool place to add might be a
-- prison, so if your character gets arrested, they dont lost their life just yet, they end up in
-- the prison, and there are other prisoners and guards with guns ... there are patrol towers
-- along the corners of the outside prison chainlink walls ideally with barbwire above them for
-- cosmetics ... the prison is 3 stories tall but from the third story and second story can look
-- down past some rails and see the first floor, the prison is very visible to guards, like a
-- real one, so a guard on the first floor with good aim could in theory shoot you on the third
-- floor"). A made-up county lock-up, no real one's name or mark, nothing lettered.
--   • Outside: two chain-link fences nine studs apart with coils of wire along both, a guard
--     tower at each corner between them (a cabin on braced legs, a ladder that climbs, a
--     searchlight); a sally port in the front (a gate in each fence, both shut) and the
--     gatehouse beside it, which is the way through on foot (a locked door each side); inside,
--     a fence down the middle with a locked gate: the yard to the west (a half court and its
--     hoop, weights, tables, a painted track), the staff's court to the east (the drive in,
--     parking); four flood masts.
--   • The cell block (100 x 52, three storeys, one hall): six cells along each long side on
--     every tier, the upper tiers' walkways round an opening 64 x 20 that runs from the ground
--     floor to the skylight, a rail round it on each tier; a stair at each end (two flights a
--     storey round a spine wall); on the ground floor the day room's tables and, in the middle
--     of it, the glass control booth. A cell: a barred front (round bars, solid; its door a
--     barred leaf), a bunk, a toilet, a basin and mirror, a shelf, a caged lamp, a barred slit
--     of a window. Tier two's first four cells on the south side are the holding cells: locked,
--     and where an arrest ends up (Career/Jail). The ground floor's cells and tier two's others
--     stand open; tier three's are locked.
--   • West of it the mess hall (tables with fixed stools, a serving counter) and, in the west
--     stair's back, the showers; east of it the intake and the office (staff only).
--   • Guards (Career/Guards' "Prison" row: AK-47s): a round on each tier, the yard, the court,
--     the mess hall and three stretches of the fence line, the walkway past the holding cells
--     (the one with the keys: Career/Jail), and a standing post in each tower, the control booth
--     and the gatehouse. No cameras that watch (the domes are look-alikes), no loot, nobody home.
--   • Built to come apart (Career/Demolish): the fence span by span, every wall a panel in
--     bands, the tiers and the roof in slabs no longer than 17 studs, the bars a cell's front at a
--     time. Nothing unseen holds a line: what stops a body is what you can see.
-- What the guards see through (house.seeThrough: the bars, the tiers' rails, the chain link,
-- the towers' cabins) Career/Jail hands to Residents' kit, so a look and a round go where they
-- would: across the hall, into a cell, out of a tower.
--
-- Prison.ON = false: Prison.build builds nothing and answers nil (whoever places it leaves its
-- plot as it would be without it), and with no prison in town an arrest is the arrest it was.
--
-- Plot frame (LandmarkKit): local -Z faces the street. Laid out for Prison.SIZE (200 x 176), in
-- the middle of whatever plot it's given.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Looks = require(script.Parent.PrisonLooks)
local LabLooks = require(script.Parent.LabLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local ShopLooks = require(script.Parent.ShopLooks)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Prison = {}

-- THE SWITCH (the header). false: no prison.
Prison.ON = true
Prison.SIZE = Vector2.new(200, 176) -- the least plot it's laid out for (across, deep)

local M = Parts.M
local C = Parts.C
local K = Kit.C
local KEY: string = Shared.Prison.Key

local FLOOR = 1.0 -- the ground floor above the ground
local H = 10 -- a tier, floor to ceiling
local SLAB = 1.0
local PITCH = H + SLAB
local TIERS = 3
local ROOF = FLOOR + PITCH * TIERS -- the roof's top (34)
local BX0, BX1, BZ0, BZ1 = -50, 50, 14, 66 -- the block's outside walls' centre lines
local CX0, CX1 = -38, 38 -- the cells run between the two stair bays
local CELLS = 6
local CW = (CX1 - CX0) / CELLS
local SF, NF = 24, 56 -- the south and the north cells' fronts
local VOID = { x0 = -32, x1 = 32, z0 = 30, z1 = 50 } -- the opening through the upper tiers
local IN = 0.4 -- half an outside wall
local IW = 0.25 -- half an inside wall
local DOOR = 4 -- a cell's doorway
local DOOR_TOP = 7.6
local FO = { x = 97, z = 85 } -- the outer fence's lines
local FI = { x = 88, z = 76 } -- the inner fence's
local FENCE_H = 12
local GATE = { x0 = 42, x1 = 58 } -- the sally port
local GH = { x0 = 62, x1 = 78, z0 = -86.5, z1 = -74.5, floor = 0.6, h = 9 } -- the gatehouse
local MESS = { x0 = -80, x1 = BX0, z0 = 18, z1 = 62 }
local ADMIN = { x0 = BX1, x1 = 80, z0 = BZ0, z1 = 54, split = 34 }
local BOOTH = { x0 = -8, x1 = 8, z0 = 34, z1 = 46, h = 9 }
local STEPS = 8

local WALL = Color3.fromRGB(176, 174, 166) -- the block outside: pale concrete
local BASE = Color3.fromRGB(120, 120, 116)
local INSIDE = Color3.fromRGB(198, 204, 196) -- institutional green-white
local CELL = Color3.fromRGB(184, 190, 184)
local TRIM = Color3.fromRGB(70, 76, 82)
local PAINT: Color3 = Looks.PAINT
local LINO = Color3.fromRGB(150, 156, 150)
local DECK = Color3.fromRGB(128, 132, 132)
local COLD = K.Cold
local STEEL_LEAF = Color3.fromRGB(96, 110, 118)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- The floor of tier `k` (0 the ground floor).
local function tierY(k: number): number
	return FLOOR + PITCH * k
end

function Prison.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Prison.ON then
		return nil
	end
	local t0 = os.clock()
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Prison",
		name = "the prison",
		kind = "Prison",
		tier = 6,
		floors = TIERS,
		seed = 9127,
		trim = TRIM,
	})
	local house = b.house
	local XE, FE, BE = W / 2, -D / 2, D / 2
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	-- (What a look goes through: house.seeThrough, the header.)
	local fences = Parts.folder("Fences", grounds)
	local towerGlass = Parts.folder("TowerCabins", grounds)
	local bars = Parts.folder("Bars", inner)
	local rails = Parts.folder("Rails", inner)
	local seeThrough: { Instance } = { fences, towerGlass, bars, rails }
	local function dir(x: number, z: number): Vector3
		return b.frame:VectorToWorldSpace(Vector3.new(x, 0, z))
	end

	-- Ground. -----------------------------------------------------------------------------------------
	local GY = 0.25 -- the paving's top
	Kit.slab(b, grounds, -XE, XE, FE, BE, 0.15, 1.2, Color3.fromRGB(112, 108, 100), M.Slate, nil, { Name = "Lane" })
	Kit.slab(b, grounds, -FI.x, 0, -FI.z, FI.z, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Yard" })
	Kit.slab(b, grounds, 0, FI.x, BZ0, FI.z, 0.2, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, 0, FI.x, -FI.z, BZ0, GY, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Court" })
	Kit.slab(b, grounds, GATE.x0 - 1, GATE.x1 + 1, -FO.z, -FI.z, GY, 1.2, K.Asphalt, M.Asphalt, nil, {
		Name = "SallyPort",
	})
	Kit.slab(b, grounds, GATE.x0 - 3, GATE.x1 + 3, math.min(roadEdge, FE), -FO.z, GY, 1.2, K.Asphalt, M.Asphalt, nil, {
		Name = "Apron",
	})

	-- The fences, the sally port, the gate between the yard and the court. -----------------------------
	local function fence(ax: number, az: number, bx: number, bz: number, ox: number, oz: number, o: { [string]: any }?)
		Looks.fence(fences, Kit.pos(b, ax, 0.2, az), Kit.pos(b, bx, 0.2, bz), FENCE_H, dir(ox, oz), o)
	end
	local mid = { first = false, last = false }
	for _, f in { FO, FI } do
		local x, z = f.x, f.z
		fence(-x, -z, GATE.x0 - 0.5, -z, 0, -1, { last = false })
		fence(GATE.x1 + 0.5, -z, GH.x0, -z, 0, -1, mid)
		fence(GH.x1, -z, x, -z, 0, -1, { first = false })
		fence(x, -z, x, z, 1, 0, { first = false })
		fence(x, z, -x, z, 0, 1, { first = false })
		fence(-x, z, -x, -z, -1, 0, mid)
		for _, gx in { GATE.x0 - 0.5, GATE.x1 + 0.5 } do
			Looks.gatePost(fences, Kit.cf(b, gx, 0.2, -z), FENCE_H)
		end
		Looks.gate(fences, Kit.cf(b, (GATE.x0 + GATE.x1) / 2, GY, -z), GATE.x1 - GATE.x0, FENCE_H - 0.5)
	end
	for _, gx in { GATE.x0 - 0.5, GATE.x1 + 0.5 } do
		fence(gx, -FO.z, gx, -FI.z, if gx < 50 then -1 else 1, 0, mid)
	end
	-- (the fence between the yard and the court, its gate a barred leaf on the guards' key)
	local YG = { z0 = -32.5, z1 = -27.5 }
	fence(0, -FI.z, 0, YG.z0 - 0.5, 0, 0, { coil = false })
	fence(0, YG.z1 + 0.5, 0, BZ0 - IN, 0, 0, { coil = false, last = false })
	Kit.wall(b, {
		a = V(0, YG.z0),
		b = V(0, YG.z1),
		y0 = GY,
		h = DOOR_TOP,
		floor = 0,
		t = 0.3,
		color = K.Iron,
		ops = {
			{
				c = (YG.z0 + YG.z1) / 2,
				w = YG.z1 - YG.z0,
				kind = "door",
				style = "bars",
				label = "Yard gate",
				key = KEY,
				swing = 1,
			},
		},
	})
	for _, z in { YG.z0 - 0.5, YG.z1 + 0.5 } do
		Kit.dbox(b, fences, -0.25, 0.25, DOOR_TOP + GY, FENCE_H, z - 0.1, z + 0.1, PAINT, M.Metal)
	end
	Parts.beam(
		fences,
		Kit.pos(b, 0, (DOOR_TOP + GY + FENCE_H) / 2, YG.z0 - 0.5),
		Kit.pos(b, 0, (DOOR_TOP + GY + FENCE_H) / 2, YG.z1 + 0.5),
		0.12,
		FENCE_H - DOOR_TOP - GY,
		C.Chainlink,
		M.DiamondPlate,
		{ Name = "FenceMesh", Transparency = 0.55, CastShadow = false }
	)

	-- The towers: one at each corner, between the fences. ------------------------------------------------
	local towers = Parts.folder("Towers", grounds)
	local TX, TZ = (FO.x + FI.x) / 2, (FO.z + FI.z) / 2
	local posts: { { number } } = {}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local cf = Kit.cf(b, sx * TX, 0.2, sz * TZ, if sz > 0 then 0 else math.pi)
			local lens = Looks.tower(towers, towerGlass, cf, dir(-sx, -sz))
			b.lights += 1
			Parts.spotLight(lens, Enum.NormalId.Right, 120, 34, 3, COLD, false)
			-- (his post: the cabin's corner toward the yard, hard by the glass)
			table.insert(posts, { sx * (TX - 2.6), Looks.TOWER_DECK + 0.2, sz * (TZ - 2.6) })
		end
	end

	-- The gatehouse. -----------------------------------------------------------------------------------------
	local gx, gz = (GH.x0 + GH.x1) / 2, (GH.z0 + GH.z1) / 2
	local gw, gd = GH.x1 - GH.x0, GH.z1 - GH.z0
	Kit.box(b, shell, GH.x0 - IN, GH.x1 + IN, -0.6, GH.floor, GH.z0 - IN, GH.z1 + IN, K.Concrete, M.Concrete, {
		Name = "GatehouseFloor",
	})
	Kit.shell(b, gx, gz, gw, gd, GH.floor, GH.h, 0, WALL, M.Concrete, INSIDE, {
		front = {
			{
				c = GH.x0 + 4,
				w = 4.2,
				kind = "door",
				doorKind = "Front",
				key = KEY,
				label = "Gatehouse door",
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
			{ c = GH.x1 - 5, w = 5, kind = "window", bottom = 3, top = 7 },
		},
		back = {
			{ c = GH.x0 + 5, w = 5, kind = "window", bottom = 3, top = 7 },
			{
				c = GH.x1 - 4,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = KEY,
				label = "Gatehouse door",
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
		},
		left = { { c = gz, w = 6, kind = "window", bottom = 3, top = 7 } },
	})
	Kit.box(
		b,
		shell,
		GH.x0 - 1,
		GH.x1 + 1,
		GH.floor + GH.h,
		GH.floor + GH.h + 0.5,
		GH.z0 - 1,
		GH.z1 + 1,
		TRIM,
		M.Metal,
		{
			Name = "GatehouseRoof",
		}
	)
	Kit.dbox(
		b,
		shell,
		GH.x0 - 1.1,
		GH.x1 + 1.1,
		GH.floor + GH.h + 0.5,
		GH.floor + GH.h + 0.65,
		GH.z0 - 1.1,
		GH.z1 + 1.1,
		Looks.GALV,
		M.Metal
	)
	local deskAt = Kit.cf(b, GH.x0 + IN + 1.2, GH.floor, gz, -math.pi / 2)
	if not ShopLooks.cctv(inner, deskAt, 6, { -1.6, 0, 1.6 }, Color3.fromRGB(70, 74, 80)) then
		Kit.box(b, inner, GH.x0 + IN, GH.x0 + IN + 2.2, GH.floor + 2.5, GH.floor + 2.7, gz - 3, gz + 3, TRIM, M.Metal, {
			Name = "Desk",
		})
	end
	LabLooks.stool(inner, Kit.cf(b, GH.x0 + IN + 3.6, GH.floor, gz))
	Looks.lockers(inner, Kit.cf(b, GH.x1 - IN - 0.9, GH.floor, gz, math.pi / 2), 4)
	Looks.detector(inner, Kit.cf(b, gx + 1, GH.floor, gz))
	Kit.ceiling(b, inner, gx, GH.floor + GH.h, gz, 18, { color = COLD, brightness = 1.0 })
	Kit.room(b, "gatehouse", 0)
	table.insert(posts, { gx - 1.5, GH.floor, gz + 2 })

	-- The block: foundation, floors, the tiers and the roof in slabs. ------------------------------------
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR - 0.2, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	Kit.box(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		FLOOR - 0.2,
		FLOOR,
		BZ0 - IN,
		BZ1 + IN,
		LINO,
		M.SmoothPlastic,
		{ Name = "Floor" }
	)
	for _, z in { SF + 1.2, NF - 1.2 } do
		Kit.stripe(b, shell, CX0, CX1, z - 0.15, z + 0.15, FLOOR, Color3.fromRGB(206, 176, 60))
	end
	-- (the stairs: flight A up the outer half to a landing, flight B back to the next tier)
	type Stair = { a: Kit.Rect, bb: Kit.Rect, well: Kit.Rect, spine: { number }, wall: number, sign: number }
	local stairs: { Stair } = {
		{
			a = { x0 = -49.5, x1 = -44.5, z0 = 30, z1 = 40 },
			bb = { x0 = -43.5, x1 = -38.5, z0 = 30, z1 = 40 },
			well = { x0 = BX0 + IN, x1 = CX0 - IW, z0 = 30, z1 = 45 },
			spine = { -44.5, -43.5 },
			wall = CX0,
			sign = -1,
		},
		{
			a = { x0 = 44.5, x1 = 49.5, z0 = 30, z1 = 40 },
			bb = { x0 = 38.5, x1 = 43.5, z0 = 30, z1 = 40 },
			well = { x0 = CX1 + IW, x1 = BX1 - IN, z0 = 30, z1 = 45 },
			spine = { 43.5, 44.5 },
			wall = CX1,
			sign = 1,
		},
	}
	local holes: { Kit.Rect } = { VOID, stairs[1].well, stairs[2].well }
	local xs = { BX0 - IN, CX0, VOID.x0, -16, 0, 16, VOID.x1, CX1, BX1 + IN }
	local zs = { BZ0 - IN, SF, VOID.z0, 40, VOID.z1, NF, BZ1 + IN }
	for k = 1, TIERS - 1 do
		for i = 1, #xs - 1 do
			for j = 1, #zs - 1 do
				local walk = zs[j] >= SF and zs[j + 1] <= NF
				Kit.slab(
					b,
					shell,
					xs[i],
					xs[i + 1],
					zs[j],
					zs[j + 1],
					tierY(k),
					SLAB,
					if walk then DECK else LINO,
					if walk then M.DiamondPlate else M.Concrete,
					holes,
					{ Name = "Slab" }
				)
			end
		end
		-- (the walkways' edge beam, seen from below)
		Kit.dbox(
			b,
			shell,
			VOID.x0,
			VOID.x1,
			tierY(k) - SLAB - 0.4,
			tierY(k) - SLAB,
			VOID.z0 - 0.5,
			VOID.z0,
			TRIM,
			M.Metal
		)
		Kit.dbox(
			b,
			shell,
			VOID.x0,
			VOID.x1,
			tierY(k) - SLAB - 0.4,
			tierY(k) - SLAB,
			VOID.z1,
			VOID.z1 + 0.5,
			TRIM,
			M.Metal
		)
	end
	local roofColor = Color3.fromRGB(96, 98, 100)
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
			if cx > VOID.x0 and cx < VOID.x1 and cz > VOID.z0 and cz < VOID.z1 then
				-- (over the hall: the skylight, a pane a bay, on the trusses below)
				Kit.box(
					b,
					shell,
					xs[i] + 0.3,
					xs[i + 1] - 0.3,
					ROOF - 0.5,
					ROOF - 0.2,
					zs[j] + 0.3,
					zs[j + 1] - 0.3,
					C.Glass,
					M.Glass,
					{
						Name = "Skylight",
						Transparency = 0.55,
						CastShadow = false,
					}
				)
			else
				Kit.box(
					b,
					shell,
					xs[i],
					xs[i + 1],
					ROOF - SLAB,
					ROOF,
					zs[j],
					zs[j + 1],
					roofColor,
					M.Concrete,
					{ Name = "Roof" }
				)
			end
		end
	end
	for _, x in { VOID.x0, -16, 0, 16, VOID.x1 } do
		Kit.dbox(
			b,
			shell,
			x - 0.3,
			x + 0.3,
			ROOF - 1.3,
			ROOF - 0.2,
			VOID.z0,
			VOID.z1,
			TRIM,
			M.Metal,
			{ Name = "Truss" }
		)
		Kit.dbox(
			b,
			shell,
			x - 0.6,
			x + 0.6,
			ROOF - 1.45,
			ROOF - 1.3,
			VOID.z0,
			VOID.z1,
			TRIM,
			M.Metal,
			{ Name = "Truss" }
		)
	end
	for _, z in { VOID.z0, 40, VOID.z1 } do
		for i = 3, 6 do
			Kit.dbox(
				b,
				shell,
				xs[i],
				xs[i + 1],
				ROOF - 0.5,
				ROOF - 0.1,
				z - 0.3,
				z + 0.3,
				TRIM,
				M.Metal,
				{ Name = "Truss" }
			)
		end
	end
	-- (the parapet and its coping, in lengths; a band where the tiers meet; pilasters between the cells)
	for i = 1, #xs - 1 do
		for _, z in { BZ0 - IN, BZ1 + IN } do
			Kit.dbox(b, shell, xs[i], xs[i + 1], ROOF, ROOF + 2, z - 0.3, z + 0.3, WALL, M.Concrete)
			Kit.dbox(b, shell, xs[i], xs[i + 1], ROOF + 2, ROOF + 2.2, z - 0.45, z + 0.45, TRIM, M.Metal)
			local out = if z < 40 then -0.14 else 0.14
			for k = 1, TIERS - 1 do
				Kit.dbox(
					b,
					shell,
					xs[i],
					xs[i + 1],
					tierY(k) - 1.1,
					tierY(k) - 0.3,
					z + out - 0.1,
					z + out + 0.1,
					BASE,
					M.Concrete
				)
			end
		end
	end
	for j = 1, #zs - 1 do
		for _, x in { BX0 - IN, BX1 + IN } do
			Kit.dbox(b, shell, x - 0.3, x + 0.3, ROOF, ROOF + 2, zs[j], zs[j + 1], WALL, M.Concrete)
			Kit.dbox(b, shell, x - 0.45, x + 0.45, ROOF + 2, ROOF + 2.2, zs[j], zs[j + 1], TRIM, M.Metal)
		end
	end
	for i = 0, CELLS do
		local x = CX0 + CW * i
		for _, z in { BZ0 - IN - 0.25, BZ1 + IN + 0.25 } do
			Kit.dbox(
				b,
				shell,
				x - 0.7,
				x + 0.7,
				FLOOR,
				ROOF,
				z - 0.25,
				z + 0.25,
				BASE,
				M.Concrete,
				{ Name = "Pilaster" }
			)
		end
	end

	-- Outside walls: every opening that isn't a door is barred (round bars, solid, glass behind). ---------
	local function barred(_op: Kit.Op, info: Kit.OpeningInfo)
		local m = RoomLooks.barRun(bars)
		local n = math.max(2, math.floor(info.w / 0.7 + 0.5))
		for i = 1, n do
			local x = -info.w / 2 + info.w * (i - 0.5) / n
			local bar = RoomLooks.roundBar(m, info.cf * CFrame.new(x, 0, 0), 0.2, info.h, PAINT)
			bar.CastShadow = false
			if not m.PrimaryPart then
				m.PrimaryPart = bar
			end
		end
		if info.h > 3 then
			Parts.deco(m, Vector3.new(info.w, 0.2, 0.26), info.cf, PAINT, M.Metal, { Name = "BarRail" })
		end
		local pane =
			Parts.deco(m, Vector3.new(info.w, info.h, 0.08), info.cf * CFrame.new(0, 0, 0.25), C.Glass, M.Glass, {
				Name = "Pane",
			})
		pane.Transparency = 0.6
	end
	local function slit(c: number): Kit.Op
		return { c = c, w = 1.4, kind = "gap", bottom = 5.2, top = 8.4, sill = false }
	end
	local function grille(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "gap", bottom = 3.2, top = 7.6, sill = false }
	end
	-- (`staff`: a wall between the block and the staff's side of it. Its "outside" is the block,
	-- so a locked door in it has its latch on the staff's side: nobody in the hall opens it bare-handed.)
	local function outer(
		a: Vector2,
		bb: Vector2,
		out: number,
		k: number,
		y0: number,
		h: number,
		ops: { Kit.Op },
		staff: boolean?
	)
		local skin = if k == 0 then BASE else WALL
		Kit.wall(b, {
			a = a,
			b = bb,
			y0 = y0,
			h = h,
			floor = k,
			ext = true,
			out = out,
			color = if staff then INSIDE else skin,
			mat = if staff then M.SmoothPlastic else M.Concrete,
			inColor = if staff then skin else INSIDE,
			inMat = if staff then M.Concrete else nil,
			ops = ops,
			onOpening = function(op: Kit.Op, info: Kit.OpeningInfo)
				if op.kind == "gap" then
					barred(op, info)
				end
			end,
		})
	end
	local function steelDoor(c: number, label: string, kind: string, key: string?): Kit.Op
		return {
			c = c,
			w = 4.2,
			kind = "door",
			doorKind = kind,
			key = key,
			label = label,
			leaf = STEEL_LEAF,
			leafMaterial = M.Metal,
		}
	end
	for k = 0, TIERS - 1 do
		local y = tierY(k)
		local front: { Kit.Op } = {}
		local back: { Kit.Op } = {}
		for i = 1, CELLS do
			local c = CX0 + CW * (i - 0.5)
			table.insert(front, slit(c))
			table.insert(back, slit(c))
		end
		table.insert(back, slit(-44))
		table.insert(back, slit(44))
		if k == 0 then
			-- (the yard's door, anybody's; the staff's door to the court, locked from the hall)
			table.insert(front, steelDoor(-44, "Yard door", "Back", nil))
			outer(V(BX0, BZ0), V(CX1, BZ0), -1, k, y, H, front)
			outer(V(CX1, BZ0), V(BX1, BZ0), 1, k, y, H, { steelDoor(44, "Staff door", "Back", KEY) }, true)
		else
			table.insert(front, slit(-44))
			table.insert(front, slit(44))
			outer(V(BX0, BZ0), V(BX1, BZ0), -1, k, y, H, front)
		end
		outer(V(BX0, BZ1), V(BX1, BZ1), 1, k, y, H, back)
		if k == 0 then
			outer(V(BX0, BZ0), V(BX0, BZ1), -1, k, y, H, {
				{ c = 23, w = 7, kind = "arch", top = 8 }, -- (to the mess hall)
				grille(37, 5),
			})
			outer(V(BX1, BZ0), V(BX1, BZ1), -1, k, y, H, {
				steelDoor(22, "Intake", "Back", KEY),
				grille(37, 5),
				grille(51, 3),
			}, true)
		else
			outer(V(BX0, BZ0), V(BX0, BZ1), -1, k, y, H, { slit(22), slit(37), slit(55) })
			outer(V(BX1, BZ0), V(BX1, BZ1), 1, k, y, H, { slit(22), slit(37), slit(55) })
		end
	end

	-- The stairs and their walls. ------------------------------------------------------------------------
	local stairColor = Color3.fromRGB(140, 142, 146)
	for _, s in stairs do
		for k = 0, TIERS - 2 do
			local y0, y1 = tierY(k), tierY(k + 1)
			local midY = (y0 + y1) / 2
			Kit.stairs(b, shell, s.a, y0, midY, "+z", STEPS, stairColor, M.Concrete)
			Kit.stairs(b, shell, s.bb, midY, y1, "-z", STEPS, stairColor, M.Concrete)
			Kit.box(b, shell, s.well.x0, s.well.x1, midY - 0.6, midY, 40, s.well.z1, stairColor, M.Concrete, {
				Name = "Landing",
			})
			-- (a round handrail up each flight, on the spine wall)
			local ax = if s.sign < 0 then s.spine[1] - 0.25 else s.spine[2] + 0.25
			local bx = if s.sign < 0 then s.spine[2] + 0.25 else s.spine[1] - 0.25
			RoomLooks.handrail(shell, Kit.pos(b, ax, y0 + 3.2, 30), Kit.pos(b, ax, midY + 3.2, 40), 0.22, PAINT)
			RoomLooks.handrail(shell, Kit.pos(b, bx, midY + 3.2, 40), Kit.pos(b, bx, y1 + 3.2, 30), 0.22, PAINT)
		end
		for k = 0, TIERS - 1 do
			local y = tierY(k)
			-- (the spine between the flights; the stair's own walls to the hall and to the back)
			local top = if k == TIERS - 1 then y + 3.6 else y + PITCH
			Kit.box(b, shell, s.spine[1], s.spine[2], y, top, 30, 40, INSIDE, M.SmoothPlastic, { Name = "Wall" })
			Kit.wall(b, { a = V(s.wall, 30), b = V(s.wall, VOID.z1), y0 = y, h = H, floor = k, color = INSIDE })
			Kit.wall(b, {
				a = V(math.min(s.well.x0, s.well.x1), 45),
				b = V(math.max(s.well.x0, s.well.x1), 45),
				y0 = y,
				h = H,
				floor = k,
				color = INSIDE,
			})
		end
		-- (the top tier: a rail across the head of the flight that goes no higher)
		Looks.rail(rails, Kit.pos(b, s.a.x0, tierY(TIERS - 1), 30.2), Kit.pos(b, s.a.x1, tierY(TIERS - 1), 30.2), PAINT)
	end

	-- The tiers' rails round the opening. ------------------------------------------------------------------
	for k = 1, TIERS - 1 do
		local y = tierY(k)
		local e = 0.2
		Looks.rail(rails, Kit.pos(b, VOID.x0, y, VOID.z0 - e), Kit.pos(b, VOID.x1, y, VOID.z0 - e), PAINT)
		Looks.rail(rails, Kit.pos(b, VOID.x1, y, VOID.z1 + e), Kit.pos(b, VOID.x0, y, VOID.z1 + e), PAINT)
		Looks.rail(rails, Kit.pos(b, VOID.x0 - e, y, VOID.z1), Kit.pos(b, VOID.x0 - e, y, VOID.z0), PAINT)
		Looks.rail(rails, Kit.pos(b, VOID.x1 + e, y, VOID.z0), Kit.pos(b, VOID.x1 + e, y, VOID.z1), PAINT)
	end

	-- The cells. ---------------------------------------------------------------------------------------------
	-- One cell's furniture is built once (the first south cell on the ground floor) and copied
	-- into the rest: a cell's own frame has its front on z = 0 and its back wall at z = -10.
	type Cell = {
		n: number,
		tier: number,
		side: string,
		index: number,
		frame: CFrame,
		door: Model?,
		state: any,
		holding: boolean,
		open: boolean,
		inside: CFrame,
		front: Vector3,
	}
	local cells: { Cell } = {}
	local function cellFrame(k: number, north: boolean, i: number): CFrame
		local cx = CX0 + CW * (i - 0.5)
		return Kit.cf(b, cx, tierY(k), if north then NF else SF, if north then math.pi else 0)
	end
	local first = cellFrame(0, false, 1)
	local template = Parts.folder("CellTemplate", inner)
	do
		local cx = CX0 + CW * 0.5
		-- (the bunk along the west wall, the toilet and the basin on the back wall, the shelf on
		-- the east wall, the lamp on the ceiling)
		Kit.piece(b, template, "bunk", cx - CW / 2 + IW + 1.6, FLOOR, SF - 5.6, -math.pi / 2)
		Kit.piece(b, template, "toilet", cx + CW / 2 - IW - 1.5, FLOOR, BZ0 + IN + 1.3, math.pi, { cell = true })
		Looks.sink(template, first * CFrame.new(CW / 2 - 4.6, 0, -10 + IN + 0.75) * CFrame.Angles(0, math.pi, 0))
		Looks.shelf(template, first * CFrame.new(CW / 2 - IW, 5.6, -4.2) * CFrame.Angles(0, math.pi / 2, 0), 3.4)
		Looks.cageLamp(template, first * CFrame.new(0, H - 0.02, -5) * CFrame.Angles(math.rad(-90), 0, 0))
	end
	local furniture = template:GetChildren()
	for k = 0, TIERS - 1 do
		local y = tierY(k)
		for _, north in { false, true } do
			local frontZ = if north then NF else SF
			local z0, z1 = if north then NF else BZ0 + IN, if north then BZ1 - IN else SF
			for i = 0, CELLS do
				Kit.wall(
					b,
					{ a = V(CX0 + CW * i, z0), b = V(CX0 + CW * i, z1), y0 = y, h = H, floor = k, color = CELL }
				)
			end
			for i = 1, CELLS do
				local cx = CX0 + CW * (i - 0.5)
				local frame = cellFrame(k, north, i)
				local holding = k == 1 and not north and i <= 4
				local locked = holding or k == TIERS - 1
				-- (the doorway toward the nearer stair, so the bars' long run is one piece)
				local dc = cx + (if i <= CELLS / 2 then -1 else 1) * (CW / 2 - DOOR / 2 - 1.2)
				local doors = Kit.wall(b, {
					a = V(dc - DOOR / 2, frontZ),
					b = V(dc + DOOR / 2, frontZ),
					y0 = y,
					h = DOOR_TOP,
					floor = k,
					t = 0.3,
					color = K.Iron,
					ops = {
						{
							c = dc,
							w = DOOR,
							kind = "door",
							style = "bars",
							label = "Cell door",
							key = if locked then KEY else nil,
							swing = if north then -1 else 1,
						},
					},
				})
				local door = doors[1]
				local n = #cells + 1
				if door then
					door:SetAttribute("Cell", n)
					table.insert(seeThrough, door)
				end
				-- (the front: its walkway side is the piece's -Z)
				local turn = if north then 0 else math.pi
				local along = if north then dc - cx else -(dc - cx)
				Looks.cellFront(bars, Kit.cf(b, cx, y, frontZ, turn), CW - IW * 2, H, along, DOOR, DOOR_TOP)
				if not (k == 0 and not north and i == 1) then
					local rel = frame * first:Inverse()
					for _, f in furniture do
						local copy = f:Clone()
						if copy:IsA("PVInstance") then
							copy:PivotTo(rel * (f :: PVInstance):GetPivot())
						end
						copy.Parent = inner
					end
				end
				table.insert(cells, {
					n = n,
					tier = k,
					side = if north then "north" else "south",
					index = i,
					frame = frame,
					door = door,
					state = nil, -- (Career/Jail finds it: house.doorStates beside house.doors)
					holding = holding,
					open = not locked,
					inside = frame * CFrame.new(0.8, 0, -4.5) * CFrame.Angles(0, math.pi, 0),
					front = Kit.pos(b, dc, y, frontZ + (if north then -3 else 3)),
				})
			end
		end
	end
	for _, f in furniture do
		f.Parent = inner
	end
	template:Destroy()
	Kit.room(b, "cell block", 0)

	-- The ground floor: the control booth, the day room. --------------------------------------------------
	local bcx, bcz = (BOOTH.x0 + BOOTH.x1) / 2, (BOOTH.z0 + BOOTH.z1) / 2
	local function pane(c: number, w: number): Kit.Op
		return { c = c, w = w, kind = "window", bottom = 2.8, top = 8 }
	end
	Kit.shell(b, bcx, bcz, BOOTH.x1 - BOOTH.x0, BOOTH.z1 - BOOTH.z0, FLOOR, BOOTH.h, 0, TRIM, M.Metal, INSIDE, {
		front = { pane(-4, 6), pane(4, 6) },
		back = { pane(-4, 6), pane(4, 6) },
		left = { pane(bcz, 8) },
		right = {
			{
				c = bcz + 2.5,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = KEY,
				label = "Control booth",
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
			pane(bcz - 3, 4),
		},
	})
	Kit.box(
		b,
		shell,
		BOOTH.x0 - 0.8,
		BOOTH.x1 + 0.8,
		FLOOR + BOOTH.h,
		FLOOR + BOOTH.h + 0.4,
		BOOTH.z0 - 0.8,
		BOOTH.z1 + 0.8,
		TRIM,
		M.Metal,
		{
			Name = "BoothRoof",
		}
	)
	Kit.dbox(
		b,
		shell,
		BOOTH.x0 - 0.9,
		BOOTH.x1 + 0.9,
		FLOOR + BOOTH.h + 0.4,
		FLOOR + BOOTH.h + 0.5,
		BOOTH.z0 - 0.9,
		BOOTH.z1 + 0.9,
		Color3.fromRGB(226, 186, 52),
		M.Metal
	)
	local consoleAt = Kit.cf(b, BOOTH.x0 + IN + 1.2, FLOOR, bcz, -math.pi / 2)
	if not ShopLooks.cctv(inner, consoleAt, 8, { -3, -1.2, 0.6, 2.4 }, Color3.fromRGB(70, 74, 80)) then
		Kit.box(
			b,
			inner,
			BOOTH.x0 + IN,
			BOOTH.x0 + IN + 2.2,
			FLOOR + 2.5,
			FLOOR + 2.7,
			bcz - 4,
			bcz + 4,
			TRIM,
			M.Metal,
			{
				Name = "Desk",
			}
		)
	end
	LabLooks.stool(inner, Kit.cf(b, BOOTH.x0 + IN + 3.6, FLOOR, bcz - 1))
	Looks.lockers(inner, Kit.cf(b, bcx + 2, FLOOR, BOOTH.z1 - IN - 0.9), 3, TRIM)
	Kit.ceiling(
		b,
		inner,
		bcx,
		FLOOR + BOOTH.h,
		bcz,
		16,
		{ panel = Vector3.new(2, 0.15, 1), color = COLD, brightness = 0.9 }
	)
	Kit.room(b, "control booth", 0)
	table.insert(posts, { bcx + 1.5, FLOOR, bcz - 2 })
	for _, p in { { -22, 33.5 }, { -22, 46.5 }, { 22, 33.5 }, { 22, 46.5 } } do
		Looks.messTable(inner, Kit.cf(b, p[1], FLOOR, p[2]), 9)
	end
	for _, z in { 32, 35.5 } do
		Looks.phone(inner, Kit.cf(b, CX0 + IW, FLOOR + 4.6, z, -math.pi / 2))
	end
	for k = 0, TIERS - 1 do
		Looks.dome(inner, Kit.cf(b, -36, tierY(k) + H, 27.5))
		Looks.dome(inner, Kit.cf(b, 36, tierY(k) + H, 52.5))
	end

	-- The showers (the west stair's back) and the store (the east stair's). ------------------------------
	Kit.box(
		b,
		shell,
		BX0 + IN,
		CX0 - IW,
		FLOOR,
		FLOOR + 0.05,
		45 + IW,
		BZ1 - IN,
		Color3.fromRGB(196, 206, 206),
		M.Marble,
		{
			Name = "Tiles",
		}
	)
	for i, z in { 48.5, 52.8, 57.1, 61.4 } do
		Looks.shower(inner, Kit.cf(b, BX0 + IN, FLOOR, z, -math.pi / 2), i > 1)
	end
	RoomLooks.bench(inner, Kit.cf(b, CX0 - IW - 1.1, FLOOR, 61, math.pi / 2), 6, 1.6, 1.6, C.PaleWood)
	local card = Color3.fromRGB(170, 140, 98)
	LandmarkLooks.storedBoxes(inner, Kit.cf(b, 47, FLOOR, 62.5), 3, 3, 2.4, card)
	LandmarkLooks.storedBoxes(inner, Kit.cf(b, 41.5, FLOOR, 63), 3, 3, 2.4, card)
	LabLooks.trolley(inner, Kit.cf(b, 46.5, FLOOR, 50))
	Looks.lockers(inner, Kit.cf(b, BX1 - IN - 0.9, FLOOR, 56, math.pi / 2), 4)
	for k = 1, TIERS - 1 do
		RoomLooks.bench(inner, Kit.cf(b, BX0 + IN + 1.1, tierY(k), 56, -math.pi / 2), 6, 1.6, 1.6, C.PaleWood)
		Looks.lockers(inner, Kit.cf(b, BX1 - IN - 0.9, tierY(k), 56, math.pi / 2), 4)
	end

	-- The block's lights: under each walkway, in the stairs' lobbies, high in the hall. ------------------
	local strip = { panel = Vector3.new(4, 0.15, 1), color = COLD, brightness = 1.1, shadows = false }
	for k = 0, TIERS - 1 do
		local top = tierY(k) + H
		for _, x in { -19, 19 } do
			Kit.ceiling(b, inner, x, top, SF + 3, 26, strip)
			Kit.ceiling(b, inner, x, top, NF - 3, 26, strip)
		end
		Kit.ceiling(b, inner, -44, top, 21, 22, strip)
		Kit.ceiling(b, inner, 44, top, 21, 22, strip)
	end
	for _, x in { -24, 0, 24 } do
		Kit.ceiling(
			b,
			inner,
			x,
			ROOF - 1.5,
			40,
			44,
			{ panel = Vector3.new(6, 0.2, 1.4), color = COLD, brightness = 1.5 }
		)
	end
	Kit.ceiling(b, inner, -44, FLOOR + H, 56, 20, strip)
	Kit.ceiling(b, inner, 44, FLOOR + H, 56, 20, strip)

	-- The mess hall. -----------------------------------------------------------------------------------------
	local function annex(r: { [string]: number }, name: string)
		-- (from the block's own wall out to its far wall's outside face)
		local xa = if r.x0 < 0 then r.x0 - IN else r.x0 + IN
		local xb = if r.x0 < 0 then r.x1 - IN else r.x1 + IN
		Kit.box(b, shell, xa, xb, -0.8, FLOOR - 0.2, r.z0 - IN, r.z1 + IN, K.Concrete, M.Concrete, {
			Name = "Foundation",
		})
		Kit.box(b, shell, xa, xb, FLOOR - 0.2, FLOOR, r.z0 - IN, r.z1 + IN, LINO, M.SmoothPlastic, { Name = "Floor" })
		local ax = { xa, (xa + xb) / 2, xb }
		local n = math.max(2, math.ceil((r.z1 - r.z0) / 16))
		for i = 1, 2 do
			for j = 1, n do
				local za = r.z0 - IN + (r.z1 - r.z0 + IN * 2) * (j - 1) / n
				local zb = r.z0 - IN + (r.z1 - r.z0 + IN * 2) * j / n
				Kit.box(
					b,
					shell,
					ax[i],
					ax[i + 1],
					FLOOR + H,
					FLOOR + H + 0.8,
					za,
					zb,
					roofColor,
					M.Concrete,
					{ Name = "Roof" }
				)
			end
		end
		Kit.dbox(b, shell, xa, xb, FLOOR + H + 0.8, FLOOR + H + 1.4, r.z0 - IN - 0.3, r.z0 - IN + 0.3, TRIM, M.Metal)
		Kit.dbox(b, shell, xa, xb, FLOOR + H + 0.8, FLOOR + H + 1.4, r.z1 + IN - 0.3, r.z1 + IN + 0.3, TRIM, M.Metal)
		local ox = if r.x0 < 0 then xa else xb
		Kit.dbox(b, shell, ox - 0.3, ox + 0.3, FLOOR + H + 0.8, FLOOR + H + 1.4, r.z0 - IN, r.z1 + IN, TRIM, M.Metal)
		Kit.inside(b, math.min(r.x0, r.x1) + IN, math.max(r.x0, r.x1) - IN, FLOOR, FLOOR + H, r.z0 + IN, r.z1 - IN, 0)
		Kit.lightRoom(b, {
			name = name,
			floor = 0,
			x0 = r.x0,
			x1 = r.x1,
			z0 = r.z0,
			z1 = r.z1,
			y0 = FLOOR,
			y1 = FLOOR + H,
			on = true,
			plate = false,
		})
	end
	annex(MESS, "mess hall")
	outer(V(MESS.x0, MESS.z0), V(MESS.x1 - IN, MESS.z0), -1, 0, FLOOR, H, {
		steelDoor(-72, "Mess hall door", "Back", nil),
		grille(-60, 6),
	})
	outer(V(MESS.x0, MESS.z1), V(MESS.x1 - IN, MESS.z1), 1, 0, FLOOR, H, { grille(-72, 6), grille(-58, 6) })
	outer(V(MESS.x0, MESS.z0), V(MESS.x0, MESS.z1), -1, 0, FLOOR, H, { grille(28, 6), grille(40, 6), grille(52, 6) })
	for _, p in { { -72, 31 }, { -72, 42 }, { -59, 31 }, { -59, 42 } } do
		Looks.messTable(inner, Kit.cf(b, p[1], FLOOR, p[2]), 9)
	end
	Looks.servery(inner, Kit.cf(b, -66, FLOOR, MESS.z1 - IN - 4.2), 14)
	Kit.box(
		b,
		inner,
		-73.5,
		-58.5,
		FLOOR,
		FLOOR + 3.2,
		MESS.z1 - IN - 1.4,
		MESS.z1 - IN,
		Color3.fromRGB(150, 154, 156),
		M.Metal,
		{
			Name = "BackCounter",
		}
	)
	for _, x in { -71, -66, -61 } do
		Kit.column(b, inner, x, FLOOR + 3.2, MESS.z1 - IN - 0.7, 1.4, 1.5, Color3.fromRGB(128, 132, 138), M.Metal).Name =
			"Pot"
	end
	LandmarkLooks.waterCooler(inner, Kit.cf(b, MESS.x0 + IN + 0.75, FLOOR, 22, -math.pi / 2), {
		color = C.Appliance,
		water = K.Water,
	})
	for _, p in { { -72, 30 }, { -58, 30 }, { -72, 50 }, { -58, 50 } } do
		Kit.ceiling(b, inner, p[1], FLOOR + H, p[2], 24, strip)
	end
	Kit.room(b, "mess hall", 0)

	-- The intake and the office (staff only). --------------------------------------------------------------
	annex(ADMIN, "intake")
	outer(V(ADMIN.x0 + IN, ADMIN.z0), V(ADMIN.x1, ADMIN.z0), -1, 0, FLOOR, H, {
		steelDoor(66, "Intake door", "Front", KEY),
		grille(57, 5),
		grille(75, 5),
	})
	outer(V(ADMIN.x0 + IN, ADMIN.z1), V(ADMIN.x1, ADMIN.z1), 1, 0, FLOOR, H, { grille(60, 5), grille(72, 5) })
	outer(V(ADMIN.x1, ADMIN.z0), V(ADMIN.x1, ADMIN.z1), 1, 0, FLOOR, H, { grille(24, 6), grille(44, 6) })
	Kit.wall(b, {
		a = V(ADMIN.x0 + IN, ADMIN.split),
		b = V(ADMIN.x1 - IN, ADMIN.split),
		y0 = FLOOR,
		h = H,
		floor = 0,
		color = INSIDE,
		ops = {
			{
				c = 72,
				w = 4.2,
				kind = "door",
				label = "Office",
				key = KEY,
				swing = 1,
				inside = 1,
				leaf = STEEL_LEAF,
				leafMaterial = M.Metal,
			},
		},
	})
	local deskLook = { color = Color3.fromRGB(70, 74, 82), panel = PAINT, top = K.Marble, screens = { -2 } }
	if not LandmarkLooks.frontDesk(inner, Kit.cf(b, 60, FLOOR, 27, math.pi), 9, deskLook) then
		Kit.box(
			b,
			inner,
			55.5,
			64.5,
			FLOOR,
			FLOOR + 3.4,
			26,
			28,
			deskLook.color,
			M.SmoothPlastic,
			{ Name = "FrontDesk" }
		)
	end
	LabLooks.stool(inner, Kit.cf(b, 60, FLOOR, 30))
	Looks.detector(inner, Kit.cf(b, 66, FLOOR, 18.5))
	Looks.lockers(inner, Kit.cf(b, ADMIN.x1 - IN - 0.9, FLOOR, 24, math.pi / 2), 6)
	if not LandmarkLooks.seats(inner, Kit.cf(b, 54, FLOOR, ADMIN.z0 + IN + 0.8, math.pi), 6, PAINT) then
		Kit.box(
			b,
			inner,
			51,
			57,
			FLOOR + 1.3,
			FLOOR + 1.7,
			ADMIN.z0 + IN + 0.3,
			ADMIN.z0 + IN + 1.9,
			PAINT,
			M.SmoothPlastic,
			{
				Name = "Seat",
			}
		)
	end
	LandmarkLooks.noticeBoard(
		inner,
		Kit.cf(b, 60, FLOOR + 6, ADMIN.split - IW, 0),
		5,
		3.2,
		{ { -1.5, 0.5, 1.4, 1.8 }, { 0.3, -0.2, 1.6, 2.0 }, { 1.9, 0.6, 1.0, 1.4 } },
		{ cork = Color3.fromRGB(170, 140, 100), frame = TRIM, paper = Color3.fromRGB(236, 236, 230), accent = PAINT }
	)
	local office = Kit.furnish(b, inner, "office", ADMIN.x0, ADMIN.x1, ADMIN.split, ADMIN.z1, FLOOR, 0)
	Kit.room(b, "intake", 0)
	Kit.room(b, "office", 0, {}, {}, office.big)
	Kit.ceiling(b, inner, 60, FLOOR + H, 24, 24, strip)
	Kit.ceiling(b, inner, 72, FLOOR + H, 24, 24, strip)
	Kit.ceiling(b, inner, 65, FLOOR + H, 44, 26, strip)

	-- The yard. ------------------------------------------------------------------------------------------------
	local hoopAt = Kit.cf(b, -62, 0.2, 8)
	Looks.hoop(grounds, hoopAt)
	Looks.court(grounds, hoopAt, 26, 28)
	Kit.box(b, grounds, -32, -6, 0.2, 0.32, -24, 2, Color3.fromRGB(40, 42, 46), M.Fabric, { Name = "Mat" })
	Looks.weightBench(grounds, Kit.cf(b, -26, 0.32, -6))
	Looks.weightBench(grounds, Kit.cf(b, -17, 0.32, -6))
	Looks.dumbbells(grounds, Kit.cf(b, -19, 0.32, -22), 8)
	Looks.pullUp(grounds, Kit.cf(b, -11, 0.32, -14, math.pi / 2))
	for _, p in { { -70, -52 }, { -52, -58 }, { -34, -52 } } do
		Looks.yardTable(grounds, Kit.cf(b, p[1], 0.2, p[2]))
	end
	-- (a painted track round the yard)
	local track = Color3.fromRGB(214, 212, 198)
	for _, off in { 0, 3 } do
		local x0, x1, z0, z1 = -84 + off, -4 - off, -72 + off, 10 - off
		Kit.stripe(b, grounds, x0, x1, z0 - 0.12, z0 + 0.12, 0.2, track)
		Kit.stripe(b, grounds, x0, x1, z1 - 0.12, z1 + 0.12, 0.2, track)
		Kit.stripe(b, grounds, x0 - 0.12, x0 + 0.12, z0, z1, 0.2, track)
		Kit.stripe(b, grounds, x1 - 0.12, x1 + 0.12, z0, z1, 0.2, track)
	end

	-- The court: the drive's lines, bays by the intake, bollards at the gates, a dumpster. -------------------
	for _, x in { GATE.x0 + 1, GATE.x1 - 1 } do
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, -FI.z + 2, -10, GY, Color3.fromRGB(206, 176, 60))
	end
	for i = 0, 3 do
		local x = 62 + i * 6
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, -6, 8, GY)
		if i < 3 then
			OutLooks.wheelStop(grounds, Kit.cf(b, x + 3, GY, 7), 4.4)
		end
	end
	for _, x in { GATE.x0 - 2.5, GATE.x1 + 2.5 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, x, GY, -FI.z + 3), 3, 0.5, C.Yellow) then
			Kit.column(b, grounds, x, GY, -FI.z + 3, 3, 0.5, C.Yellow, M.Metal)
		end
	end
	local green = Color3.fromRGB(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 20, GY, BZ0 - IN - 1.6, math.pi), 6, 2.4, 4.2, green, true) then
		Kit.box(b, grounds, 17, 23, GY, 4.4, BZ0 - IN - 2.8, BZ0 - IN - 0.4, green, M.Metal, { Name = "Dumpster" })
	end

	-- The roof's plant. --------------------------------------------------------------------------------------
	for _, x in { -44, 44 } do
		OutLooks.condenser(shell, Kit.cf(b, x, ROOF, 22), 6, 5, 2.8)
	end
	for _, p in { { -44, 58 }, { 44, 58 }, { -20, 19 }, { 20, 61 } } do
		OutLooks.roofVent(shell, Kit.cf(b, p[1], ROOF, p[2]), 1.4, 2.4)
	end

	-- Outside lights: the masts, the doors' packs. ----------------------------------------------------------
	for _, p in { { -84, -34, 1, 0 }, { -4, -62, -1, 0.4 }, { 84, -34, -1, 0 }, { 4, 72, 0, -1 } } do
		local lens = Looks.floodMast(grounds, Kit.cf(b, p[1], 0.2, p[2]), 30, dir(p[3], p[4]))
		b.lights += 1
		Parts.spotLight(lens, Enum.NormalId.Front, 120, 110, 2.2, COLD, false)
	end
	Kit.wallPack(b, shell, Vector3.new(-44, FLOOR + 9, BZ0 - IN - 0.4), Vector3.new(0, 0, -1), 30, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(44, FLOOR + 9, BZ0 - IN - 0.4), Vector3.new(0, 0, -1), 30, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(66, FLOOR + 9, ADMIN.z0 - IN - 0.4), Vector3.new(0, 0, -1), 30, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(-72, FLOOR + 9, MESS.z0 - IN - 0.4), Vector3.new(0, 0, -1), 30, 1.2, COLD)
	Kit.wallPack(b, shell, Vector3.new(gx, GH.floor + 8, GH.z0 - IN - 0.4), Vector3.new(0, 0, -1), 28, 1.2, COLD)

	-- Inside boxes, and its rooms for their lights (all lit, no switches: Career/RoomLights). -----------------
	for k = 0, TIERS - 1 do
		Kit.inside(b, BX0 + IN, BX1 - IN, tierY(k), tierY(k) + H, BZ0 + IN, BZ1 - IN, k)
		Kit.lightRoom(b, {
			name = if k == 0 then "cell block" else "tier " .. (k + 1),
			floor = k,
			x0 = BX0,
			x1 = BX1,
			z0 = BZ0,
			z1 = BZ1,
			y0 = tierY(k),
			y1 = tierY(k) + H,
			on = true,
			plate = false,
		})
	end
	Kit.inside(b, GH.x0 + IN, GH.x1 - IN, GH.floor, GH.floor + GH.h, GH.z0 + IN, GH.z1 - IN, 0)
	Kit.lightRoom(b, {
		name = "gatehouse",
		floor = 0,
		x0 = GH.x0,
		x1 = GH.x1,
		z0 = GH.z0,
		z1 = GH.z1,
		y0 = GH.floor,
		y1 = GH.floor + GH.h,
		on = true,
		plate = false,
	})

	-- Guard routes: the walkway past the holding cells first (the one with the keys), a round on
	-- each tier, the yard, the court, the mess hall, the fence line; then the standing posts.
	local T2 = tierY(1)
	Kit.route(b, T2, { { CX0 + CW * 0.5, SF + 3.4 }, { CX0 + CW * 2, SF + 3.4 }, { CX0 + CW * 3.5, SF + 3.4 } })
	Kit.route(b, FLOOR, { { -30, 27.5 }, { 30, 27.5 }, { 30, 52.5 }, { -30, 52.5 } })
	Kit.route(b, T2, { { 35, 27 }, { 35, 53 }, { -35, 53 }, { -35, 30 } })
	Kit.route(b, tierY(2), { { -35, 27 }, { 35, 27 }, { 35, 53 }, { -35, 53 } })
	Kit.route(b, 0.2, { { -80, -68 }, { -8, -68 }, { -8, 6 }, { -80, 6 } })
	Kit.route(b, GY, { { 8, -68 }, { 80, -68 }, { 80, 6 }, { 8, 6 } })
	Kit.route(b, FLOOR, { { -65.5, 24 }, { -52.5, 24 }, { -52.5, 52 }, { -65.5, 52 } })
	Kit.route(b, 0.15, { { -TX, -66 }, { -TX, 66 } })
	Kit.route(b, 0.15, { { -78, TZ }, { 78, TZ } })
	Kit.route(b, 0.15, { { TX, 66 }, { TX, -66 } })
	for _, p in posts do
		Kit.route(b, p[2], { { p[1], p[3] } })
	end

	-- Corners (somewhere to cower), the front, the leash (the plot).
	for _, p in
		{ { BX0 + 1.6, FLOOR, BZ0 + 1.6 }, { BX1 - 1.6, FLOOR, BZ1 - 1.6 }, { MESS.x0 + 1.6, FLOOR, MESS.z1 - 1.6 } }
	do
		Kit.corner(b, p[1], p[2], p[3])
	end
	house.front = Kit.facing(b, GH.x0 + 4, 0.5, GH.z0 - 5, GH.x0 + 4, GH.z0)
	house.plot = { cf = plot.cf, size = plot.size }
	house.leash = { center = plot.cf.Position, radius = math.sqrt(XE ^ 2 + (D / 2) ^ 2) + 2 }

	-- What Career/Jail goes by. ---------------------------------------------------------------------------------
	house.seeThrough = seeThrough
	house.cells = cells
	house.keyPost = Kit.pos(b, CX0 + CW * 2, T2, SF + 3.4) -- (the guard nearest here carries the ring)
	-- Where a prisoner may be without anyone minding (frame-local boxes): the block's hall on
	-- every tier, the mess hall, the yard. The control booth is cut out of the first.
	house.allowed = {
		{ x0 = BX0, x1 = BX1, y0 = FLOOR - 1, y1 = ROOF, z0 = BZ0, z1 = BZ1 },
		{ x0 = MESS.x0, x1 = MESS.x1, y0 = FLOOR - 1, y1 = FLOOR + H, z0 = MESS.z0, z1 = MESS.z1 },
		{ x0 = -FI.x, x1 = -0.5, y0 = -2, y1 = 12, z0 = -FI.z, z1 = FI.z },
	}
	house.staff = {
		{
			x0 = BOOTH.x0 - 0.5,
			x1 = BOOTH.x1 + 0.5,
			y0 = FLOOR - 1,
			y1 = FLOOR + BOOTH.h,
			z0 = BOOTH.z0 - 0.5,
			z1 = BOOTH.z1 + 0.5,
		},
	}
	-- Where the other prisoners are (Career/Jail): { cf, how far they wander, where }.
	local function spot(
		x: number,
		y: number,
		z: number,
		tx: number,
		tz: number,
		wander: number,
		where: string
	): { [string]: any }
		return { cf = Kit.facing(b, x, y, z, tx, tz), wander = wander, where = where }
	end
	local function inCell(n: number): { [string]: any }
		return { cf = cells[n].inside, wander = 0, where = "cell " .. n }
	end
	house.prisoners = {
		spot(-66, 0.2, -50, -70, -52, 5, "yard"),
		spot(-22, FLOOR, 37.5, -22, 33.5, 4, "day room"),
		spot(-60, 0.2, -6, -62, 8, 7, "court"),
		inCell(2),
		spot(-70, FLOOR, 36.5, -72, 31, 4, "mess hall"),
		spot(-21, 0.32, -12, -26, -6, 4, "weights"),
		spot(20, T2, NF - 3, 20, 40, 5, "tier 2"),
		inCell(CELLS * 4 + 3),
		spot(24, FLOOR, 43, 22, 46.5, 4, "day room"),
		spot(-38, 0.2, -48, -34, -52, 5, "yard"),
		inCell(CELLS + 5),
		spot(-56, FLOOR, 46, -59, 42, 4, "mess hall"),
		inCell(CELLS * 5 + 2),
		spot(-12, tierY(2), SF + 3, -12, 40, 5, "tier 3"),
	}
	-- Named spots (the debug's `prison go <where>`).
	house.spots = {
		gate = Kit.facing(b, 50, 0.5, FE - 6, 50, 0),
		street = Kit.facing(b, GH.x0 + 4, 0.5, GH.z0 - 6, GH.x0 + 4, 0),
		yard = Kit.facing(b, -44, 0.4, -30, -44, 40),
		court = Kit.facing(b, 30, 0.4, -40, 30, 40),
		block = Kit.facing(b, 0, FLOOR, 28, 0, 40),
		atrium = Kit.facing(b, 20, FLOOR, 40, 0, 40),
		rail3 = Kit.facing(b, 20, tierY(2), NF - 4.6, 20, 40),
		tier2 = Kit.facing(b, 0, T2, SF + 3, 0, 40),
		tier3 = Kit.facing(b, 0, tierY(2), SF + 3, 0, 40),
		booth = Kit.facing(b, bcx + 3, FLOOR, bcz, bcx, bcz),
		mess = Kit.facing(b, -65, FLOOR, 36, -65, 60),
		showers = Kit.facing(b, -42, FLOOR, 54, -50, 54),
		intake = Kit.facing(b, 66, FLOOR, 22, 66, 30),
		gatehouse = Kit.facing(b, gx + 3, GH.floor, gz, gx, gz),
		tower = Kit.facing(b, TX - 2.6, Looks.TOWER_DECK + 0.2, -(TZ - 2.6), 0, 0),
		lane = Kit.facing(b, -TX, 0.2, 0, -TX, 40),
		roof = Kit.facing(b, 0, ROOF, 20, 0, 40),
		outside = Kit.facing(b, 50, 0.5, FE - 6, 50, FE - 40),
	}
	local res = Kit.finish(b)
	local parts = 0
	for _, d in b.model:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	print(string.format("[Career] the prison: %d parts, %d cells, built in %.2fs", parts, #cells, os.clock() - t0))
	return res
end

return Prison
