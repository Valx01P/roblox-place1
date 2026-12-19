-- ModuleScript → Server.Nights.Career.Neighborhood.Hotel
-- The hotel (kind "Hotel", tier 2): three storeys of pale stone, 64 × 34, the town's grand
-- place to stay. 2026-12-18, the owner: "maybe you can add another apartment somewhere, and this
-- is like a rich person hotal, three floors". Its name, THE BRASS HERON, is made up for this
-- town. Written as Neighborhood/Apartments is, on LandmarkKit, on a plot of 88 × 66 at the least
-- with a road along its front.
--
-- THE SWITCH is Layout.HOTEL (no plot for it); Hotel.ON = false builds nothing.
--
--   • The front: a landing up two steps under a canopy on brass-trimmed columns, a revolving
--     door (a look: its wings never turn) between two glass doors that are the way in, the
--     name over the canopy and a blade sign on the corner.
--   • The ground floor. The lobby, open all night to anybody (Career/Residents: its inside
--     boxes' Unit "core", as the apartments' halls): the reception desk with the key rack
--     behind it and the night clerk at it (`posts`; a `Till` in its drawer, so Career/Holdup
--     works on the clerk), a bell cart, sofas under a chandelier, the lifts (a look: they never
--     open) and the stairs at the back. The lounge off it: a bar of soft drinks, stools,
--     tables. Behind locked doors off the lobby: the luggage room, the office with the safe,
--     the service room and the back door.
--   • The first floor, up real stairs (one flight a storey, stacked: players and the people
--     of the town climb them): a hall, two rooms (a bed, nightstands, a wardrobe, a desk, a
--     minibar, the television, a bathroom) and at each end a suite (a bedroom, a bathroom, a
--     sitting room with a small safe).
--   • The second floor: two penthouses, each an end suite with the room beside it thrown in
--     as its living room, and a bigger safe. The best of the hotel is up here.
--   • A guest in some of the rooms: a room is its guest's own, as an apartment is its
--     tenant's; upstairs is not the public's. Four cameras (the lobby's two, a hall's each),
--     three guard loops (the lobby, each hall: Career/Guards).
-- Built to come apart (Career/Demolish): the walls in panels of 16 studs at the most, the
-- floors and the roof in slabs of 16 × 17, every fitting its own Model.
-- Plot frame (LandmarkKit): local -Z faces the street. No state is kept between builds.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local PropLooks = require(script.Parent.PropLooks)
local L = require(script.Parent.LodgingLooks)

local Hotel = {}

-- (false: `build` builds nothing and answers nil; Landmarks warns and goes on)
Hotel.ON = true
Hotel.KIND = "Hotel"
Hotel.SIZE = Vector2.new(88, 66) -- the least plot: across, deep

local M = Parts.M
local K = Kit.C
local T = PropLooks.tools
local dark = T.dark
local V3 = Vector3.new
local rgb = Color3.fromRGB
local PI = math.pi

local FLOORS = 3
local FLOOR0 = 1.0 -- the ground floor above the ground
local STOREY = 12 -- floor to floor
local SLAB = 0.8
local WALL_H = STOREY - SLAB
local BX0, BX1, BZ0, BZ1 = -32, 32, -10, 24 -- outside walls' centre lines
local CORE = 16 -- the lobby and the halls: between the walls at x = ±16
local CZ = 6 -- upstairs: the rooms in front of this wall, the hall behind
local HZ = 12 -- the suites: the foyer and the bathroom between CZ and here
-- The stair band (one flight a storey, rising toward +X, stacked) against the back wall.
local SX0, SX1, SZ0, SZ1 = -11, 7, 18.25, 23.6
local STEPS = 14
local IN = 0.4
local IW = 0.25

local STONE = rgb(214, 204, 184)
local PLASTER = rgb(236, 230, 216)
local TRIM = rgb(238, 234, 222)
local GREEN = rgb(28, 62, 52) -- the hotel's colour: the canopy, the signs' ground, the seats
local GOLD = rgb(255, 204, 110)
local WOOD = rgb(96, 62, 44)
local WINE = rgb(112, 34, 44)
local WARM = rgb(255, 214, 160)
local MARBLE = rgb(226, 222, 212)
local SUITCASES = { rgb(40, 60, 96), rgb(120, 40, 44), rgb(52, 56, 60), rgb(60, 96, 70), rgb(150, 110, 70) }

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function floorY(k: number): number
	return FLOOR0 + STOREY * k
end

-- The grounds: the forecourt, the landing and its steps, the canopy, the signs. ------------------------
local function grounds(b: Kit.B, XL: number, XR: number, FE: number, BE: number, roadEdge: number)
	local g, shell = b.grounds, b.shell
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BE - 1, M.Concrete)
	Kit.slab(b, g, XL, XR, FE, BZ0 - IN, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Forecourt" })
	for _, s in { -1, 1 } do
		local x0, x1 = math.min(s * (BX1 + IN), s * -XL), math.max(s * (BX1 + IN), s * -XL)
		Kit.slab(b, g, x0, x1, BZ0 - IN, BE, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Forecourt" })
	end
	Kit.slab(b, g, BX0 - IN, BX1 + IN, BZ1 + IN, BE, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Forecourt" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, g, XL + 2, XR - 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	-- The landing, two steps up, a runner down its middle to each door.
	Kit.slab(b, g, -14.6, 14.6, -23.2, BZ0 - IN, 0.6, 1.4, STONE, M.Concrete, nil, { Name = "Step" })
	Kit.slab(b, g, -13.4, 13.4, -22, BZ0 - IN, FLOOR0, 1.0, MARBLE, M.Marble, nil, { Name = "Landing" })
	for _, x in { -8, 8 } do
		Kit.dbox(b, g, x - 2, x + 2, FLOOR0, FLOOR0 + 0.04, -21.8, BZ0 - IN, WINE, M.Fabric, { Name = "Runner" })
		for _, sx in { -3.4, 3.4 } do
			if
				not OutLooks.planter(
					g,
					Kit.cf(b, x + sx, FLOOR0, BZ0 - IN - 1.3),
					1.8,
					1.8,
					2.2,
					rgb(60, 58, 56),
					rgb(52, 96, 58)
				)
			then
				Kit.box(
					b,
					g,
					x + sx - 0.9,
					x + sx + 0.9,
					FLOOR0,
					FLOOR0 + 1.8,
					BZ0 - 2.6,
					BZ0 - 0.8,
					rgb(60, 58, 56),
					M.Concrete,
					{
						Name = "Planter",
					}
				)
			end
		end
	end
	for _, s in { -1, 1 } do
		local a, c = s * 15.4, s * (BX1 - 1)
		Kit.hedge(b, g, math.min(a, c), math.max(a, c), BZ0 - IN - 2.6, BZ0 - IN - 0.6, 2.4)
		-- Bays at each end of the forecourt, nose to the plot's edge.
		local edge = s * (-XL - 1)
		for _, z in { FE + 3, FE + 11, FE + 19 } do
			Kit.stripe(b, g, math.min(edge, edge - s * 12), math.max(edge, edge - s * 12), z - 0.15, z + 0.15, 0.2)
		end
		for _, z in { FE + 7, FE + 15 } do
			OutLooks.wheelStop(g, Kit.cf(b, edge - s * 1.6, 0.2, z, PI / 2), 5)
		end
		Kit.lampPost(b, g, s * (-XL - 2), FE + 2, 16, V3(-s, 0, 0), 40, 1.4, { angle = 120, color = WARM })
	end
	-- The canopy: two slabs on two columns, a gilt edge, lit lenses under it (two real lamps).
	local cy = FLOOR0 + 10.4
	for _, x in { { -11, 0 }, { 0, 11 } } do
		Kit.box(b, shell, x[1], x[2], cy, cy + 0.7, -22.4, BZ0 - IN, GREEN, M.Metal, { Name = "Canopy" })
		Kit.dbox(b, shell, x[1], x[2], cy - 0.2, cy + 0.1, -22.6, -22.4, L.BRASS, M.Metal, { Name = "CanopyEdge" })
		Kit.dbox(b, shell, x[1], x[2], cy + 0.6, cy + 0.9, -22.6, -22.4, L.BRASS, M.Metal, { Name = "CanopyEdge" })
	end
	for _, x in { -11.1, 11.1 } do
		Kit.dbox(
			b,
			shell,
			x - 0.1,
			x + 0.1,
			cy - 0.2,
			cy + 0.9,
			-22.6,
			BZ0 - IN,
			L.BRASS,
			M.Metal,
			{ Name = "CanopyEdge" }
		)
	end
	for _, x in { -10, 10 } do
		Kit.box(b, shell, x - 0.5, x + 0.5, FLOOR0, cy, -21.9, -20.9, TRIM, M.Marble, { Name = "Column" })
		OutLooks.postTrim(shell, Kit.cf(b, x, FLOOR0, -21.4), cy - FLOOR0, 1.0, L.BRASS)
	end
	for _, x in { -8, 0, 8 } do
		for _, z in { -19, -14 } do
			Kit.dbox(b, shell, x - 0.8, x + 0.8, cy - 0.1, cy, z - 0.8, z + 0.8, WARM, M.Neon, { Name = "LightBox" })
		end
	end
	for _, x in { -8, 8 } do
		Kit.spot(b, shell, V3(x, cy - 0.06, -16.5), V3(x, 0, -17), 26, 130, 1.2, {
			head = V3(1.2, 1.0, 0.12),
			color = WARM,
			headColor = WARM,
		})
	end
	L.sign(shell, Kit.cf(b, 0, cy + 2.2, -22.3), 16, 2.4, "THE BRASS HERON", {
		color = GOLD,
		tube = GOLD,
		ground = dark(GREEN, 0.3),
		frame = L.BRASS,
		t = 0.5,
		font = Enum.Font.Garamond,
	})
	-- The blade sign on the front left corner, on two brackets.
	local bx, by = BX0 - IN - 2.2, floorY(1) + 7
	L.sign(shell, Kit.cf(b, bx, by, BZ0 - IN - 0.2, PI / 2), 2.6, 12, "H\nO\nT\nE\nL", {
		color = GOLD,
		tube = GOLD,
		ground = dark(GREEN, 0.3),
		frame = L.BRASS,
		t = 0.6,
		both = true,
	})
	for _, y in { by - 4.5, by + 4.5 } do
		Kit.dbox(b, shell, bx + 1.3, BX0 - IN, y - 0.12, y + 0.12, BZ0 - IN - 0.35, BZ0 - IN - 0.05, L.INK, M.Metal, {
			Name = "SignBracket",
		})
	end
	-- Round the back: the service step, a dumpster, a lamp over the door.
	Kit.slab(b, g, 23, 31, BZ1 + IN, BZ1 + 4, 0.7, 1.2, K.Concrete, M.Concrete, nil, { Name = "BackStep" })
	local green = rgb(46, 84, 62)
	if not OutLooks.dumpster(g, Kit.cf(b, 12, 0.2, BZ1 + 3.4), 6, 3, 4.17, green, true) then
		Kit.box(b, g, 9, 15, 0.2, 4.4, BZ1 + 1.9, BZ1 + 4.9, green, M.Metal, { Name = "Dumpster" })
	end
	Kit.wallPack(b, shell, V3(27, FLOOR0 + 9, BZ1 + IN + 0.4), V3(0, 0, 1), 22, 1.1)
end

-- The shell: the foundation, the floors, a storey's outside walls, the roof and the trim. --------------
local function structure(b: Kit.B)
	local shell = b.shell
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR0 - SLAB, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	local xs = { BX0 - IN, -CORE, 0, CORE, BX1 + IN }
	local zs = { BZ0 - IN, (BZ0 + BZ1) / 2, BZ1 + IN }
	local hole = { x0 = SX0, x1 = SX1, z0 = SZ0, z1 = SZ1 }
	for k = 0, FLOORS do
		local y = floorY(k)
		local roof = k == FLOORS
		for i = 1, #xs - 1 do
			for j = 1, #zs - 1 do
				Kit.slab(
					b,
					shell,
					xs[i],
					xs[i + 1],
					zs[j],
					zs[j + 1],
					y,
					SLAB,
					if roof then rgb(206, 202, 194) else rgb(150, 146, 138),
					M.Concrete,
					if k > 0 and not roof then { hole } else nil,
					{ Name = if roof then "Roof" else "Slab" }
				)
			end
			-- The band at the floor's line, front and back; the parapet on the roof.
			for _, z in { BZ0 - IN - 0.3, BZ1 + IN } do
				if k > 0 then
					Kit.dbox(
						b,
						shell,
						xs[i],
						xs[i + 1],
						y - 1.0,
						y - 0.3,
						z,
						z + 0.3,
						TRIM,
						M.Concrete,
						{ Name = "Band" }
					)
				end
				if roof then
					Kit.dbox(
						b,
						shell,
						xs[i],
						xs[i + 1],
						y - 0.3,
						y + 2.6,
						z,
						z + 0.3,
						TRIM,
						M.Concrete,
						{ Name = "Parapet" }
					)
					Kit.dbox(
						b,
						shell,
						xs[i],
						xs[i + 1],
						y + 2.6,
						y + 3.0,
						z - 0.2,
						z + 0.5,
						TRIM,
						M.Concrete,
						{ Name = "Cornice" }
					)
				end
			end
		end
		for j = 1, #zs - 1 do
			for _, x in { BX0 - IN - 0.3, BX1 + IN } do
				if k > 0 then
					Kit.dbox(
						b,
						shell,
						x,
						x + 0.3,
						y - 1.0,
						y - 0.3,
						zs[j],
						zs[j + 1],
						TRIM,
						M.Concrete,
						{ Name = "Band" }
					)
				end
				if roof then
					Kit.dbox(
						b,
						shell,
						x,
						x + 0.3,
						y - 0.3,
						y + 2.6,
						zs[j],
						zs[j + 1],
						TRIM,
						M.Concrete,
						{ Name = "Parapet" }
					)
				end
			end
		end
	end
	-- Pilasters up the front at the bays' lines, a storey each.
	for k = 0, FLOORS - 1 do
		local y = floorY(k)
		for _, x in { BX0, -CORE, CORE, BX1 } do
			Kit.dbox(b, shell, x - 0.7, x + 0.7, y, y + WALL_H - 0.2, BZ0 - IN - 0.25, BZ0 - IN, TRIM, M.Concrete, {
				Name = "Pilaster",
			})
		end
	end
	-- On the roof: the plant.
	local roofY = floorY(FLOORS)
	for _, x in { -22, -4, 20 } do
		OutLooks.condenser(shell, Kit.cf(b, x, roofY, 14), 4.6, 3.2, 2.4)
	end
	OutLooks.roofVent(shell, Kit.cf(b, 10, roofY, 2), 1.0, 1.9)
	OutLooks.roofVent(shell, Kit.cf(b, -14, roofY, 0), 0.7, 1.5)
end

local function win(c: number, w: number?): Kit.Op
	return { c = c, w = w or 5, kind = "window" }
end

local function high(c: number): Kit.Op
	return { c = c, w = 2.6, kind = "window", bottom = 5.6, top = 8.0 }
end

-- The stairs: a storey's flight, its handrail, the rails round the hole. -----------------------------
local function stairs(b: Kit.B, k: number)
	local shell = b.shell
	local y = floorY(k)
	if k < FLOORS - 1 then
		local y1 = floorY(k + 1)
		Kit.stairs(b, shell, { x0 = SX0, x1 = SX1, z0 = SZ0, z1 = SZ1 }, y, y1, "+x", STEPS, MARBLE, M.Marble)
		local z = SZ0 + 0.2
		local a, c = Kit.pos(b, SX0, y + 3.3, z), Kit.pos(b, SX1, y1 + 3.3, z)
		if not RoomLooks.handrail(shell, a, c, 0.26, L.BRASS) then
			Parts.beam(shell, a, c, 0.26, 0.26, L.BRASS, M.Metal, { Name = "Handrail", CanCollide = false })
		end
		for j = 0, 5 do
			local f = (j + 0.5) / 6
			local px = SX0 + (SX1 - SX0) * f
			local base = y + (y1 - y) * f
			Kit.dbox(b, shell, px - 0.08, px + 0.08, base - 0.5, base + 3.3, z - 0.08, z + 0.08, L.BRASS, M.Metal, {
				Name = "Baluster",
			})
		end
		-- (a runner up the middle of the flight: a strip on every tread)
		local run = (SX1 - SX0) / STEPS
		local rise = (y1 - y) / STEPS
		for i = 1, STEPS do
			Kit.dbox(
				b,
				shell,
				SX0 + (i - 1) * run,
				SX0 + i * run,
				y + rise * i,
				y + rise * i + 0.03,
				SZ0 + 1.2,
				SZ1 - 1.2,
				WINE,
				M.Fabric,
				{
					Name = "Runner",
				}
			)
		end
	end
	if k > 0 then
		Kit.rail(b, shell, SX0, SZ0 - 0.15, SX1, SZ0 - 0.15, y, WOOD, "turned")
	end
	if k == FLOORS - 1 then
		Kit.rail(b, shell, SX0 - 0.15, SZ0, SX0 - 0.15, SZ1, y, WOOD, "turned")
	end
	-- The lifts on the back wall, past the head of the flight.
	for i, x in { 9.7, 13.6 } do
		L.piece("Lift", b.interior, Kit.cf(b, x, y, BZ1 - IN), L.lift(3.2, 7.8, if i == 1 then k + 1 else 3 - k))
	end
end

-- The ground floor. -------------------------------------------------------------------------------------
local function ground(b: Kit.B, cache: L.Cache): { CFrame }
	local shell, inner = b.shell, b.interior
	local y = FLOOR0
	local ceil = y + WALL_H
	local tall = { bottom = 1.4, top = 9.4 }
	local function big(c: number): Kit.Op
		return { c = c, w = 5, kind = "window", bottom = tall.bottom, top = tall.top }
	end
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, y, WALL_H, 0, STONE, M.Concrete, PLASTER, {
		front = {
			big(-28),
			big(-21),
			{ c = -13, w = 3, kind = "window", bottom = tall.bottom, top = tall.top },
			{ c = -8, w = 4.6, kind = "door", style = "glass", doorKind = "Front", label = "Hotel entrance" },
			{ c = 0, w = 8.6, kind = "gap", bottom = 0, top = 9.6, sill = false },
			{ c = 8, w = 4.6, kind = "door", style = "glass", doorKind = "Front", label = "Hotel entrance" },
			{ c = 13, w = 3, kind = "window", bottom = tall.bottom, top = tall.top },
			high(21),
			high(27),
		},
		back = {
			high(-13.5),
			high(20),
			{
				c = 27,
				w = 3.8,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Service door",
				leaf = rgb(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
		left = { big(-3), big(6), big(15) },
		right = { high(-4), win(8, 4), high(19) },
	})
	-- The revolving door in the middle of the front, and the head of its opening.
	L.piece("RevolvingDoor", shell, Kit.cf(b, 0, y, BZ0), L.revolving(8.2, 8.6))
	-- The walls off the lobby: the lounge's two arches; the staff rooms' doors and walls.
	Kit.wall(b, {
		a = V(-CORE, BZ0),
		b = V(-CORE, BZ1),
		y0 = y,
		h = WALL_H,
		floor = 0,
		inset = IN,
		color = PLASTER,
		ops = { { c = -2, w = 9, kind = "arch", top = 9.4 }, { c = 13, w = 7, kind = "arch", top = 9.4 } },
	})
	Kit.wall(b, {
		a = V(CORE, BZ0),
		b = V(CORE, BZ1),
		y0 = y,
		h = WALL_H,
		floor = 0,
		inset = IN,
		color = PLASTER,
		ops = {
			{ c = -5.6, w = 3.6, kind = "door", label = "Luggage room", key = Kit.KEY, swing = 1, inside = 1 },
			{ c = 8, w = 3.6, kind = "door", label = "Office", key = Kit.KEY, swing = 1, inside = 1 },
			{ c = 19, w = 3.6, kind = "door", label = "Staff only", key = Kit.KEY, swing = 1, inside = 1 },
		},
	})
	for _, z in { 2, 14 } do
		Kit.wall(b, { a = V(CORE + IW, z), b = V(BX1 - IN, z), y0 = y, h = WALL_H, floor = 0, color = PLASTER })
	end
	-- Floors' finish: marble in the lobby with a carpet under the seats, wood in the lounge.
	Kit.dbox(b, inner, -CORE + IW, CORE - IW, y, y + 0.04, BZ0 + IN, BZ1 - IN, MARBLE, M.Marble)
	Kit.dbox(b, inner, -10, 3, y + 0.04, y + 0.08, 0.5, 12.5, WINE, M.Fabric, { Name = "Carpet" })
	Kit.dbox(b, inner, BX0 + IN, -CORE - IW, y, y + 0.04, BZ0 + IN, BZ1 - IN, rgb(120, 84, 60), M.WoodPlanks)

	-- The lobby: the desk along the right wall, the key rack behind it, the clerk's place.
	local lobby: { CFrame } = {}
	local deskZ, deskW = -2.6, 11
	local dcf = Kit.cf(b, 10.8, y, deskZ, PI / 2)
	if
		not LandmarkLooks.frontDesk(
			inner,
			dcf,
			deskW,
			{ color = WOOD, panel = GREEN, top = MARBLE, screens = { -2.4, 2.6 } }
		)
	then
		Kit.box(
			b,
			inner,
			9.8,
			11.8,
			y,
			y + 3.6,
			deskZ - deskW / 2,
			deskZ + deskW / 2,
			WOOD,
			M.Wood,
			{ Name = "FrontDesk" }
		)
	end
	local tillCf = Kit.cf(b, 11.0, y + 3.6, deskZ + 4.2, PI / 2)
	if Kit.real then
		table.insert(lobby, tillCf)
		Kit.mark(lobby, "register")
	end
	table.insert(lobby, Kit.cf(b, 10.8, y + 3.6, deskZ - 4.4, PI / 2))
	L.piece("KeyRack", inner, Kit.cf(b, CORE - IW, y + 3.4, 1.2, PI / 2), L.keyRack(6.4, 4.0, WOOD))
	L.sign(inner, Kit.cf(b, CORE - IW - 0.2, y + 8.8, 1.2, PI / 2), 6, 1.0, "RECEPTION", {
		color = GOLD,
		tube = GOLD,
		ground = dark(GREEN, 0.3),
		frame = L.BRASS,
		t = 0.2,
	})
	local posts = { Kit.facing(b, 13.6, y, -1.6, 0, -1.6) }
	-- The bell cart by the doors, the seats under the chandelier, plants.
	L.piece("BellCart", inner, Kit.cf(b, -11.6, y, -6.4, PI / 2), L.bellCart(WINE))
	Kit.piece(b, inner, "sofa", -3.5, y + 0.08, 2.4, PI)
	Kit.piece(b, inner, "sofa", -3.5, y + 0.08, 10.6, 0)
	Kit.add(lobby, Kit.piece(b, inner, "coffeetable", -3.5, y + 0.08, 6.5, 0).loot, 1)
	Kit.piece(b, inner, "armchair", -8.6, y + 0.08, 6.5, -PI / 2)
	Kit.piece(b, inner, "armchair", 1.6, y + 0.08, 6.5, PI / 2)
	for _, p in { { -14.2, -8.4 }, { 14.2, -8.4 }, { 14.3, 15.4 } } do
		LandmarkLooks.planter(inner, Kit.cf(b, p[1], y, p[2]), { pot = rgb(60, 58, 56), leaf = rgb(52, 104, 60) })
	end
	Kit.ceiling(b, inner, -3.5, ceil, 6.5, 30, { panel = V3(2.4, 1.6, 2.4), hoop = 9, brightness = 1.3, color = WARM })
	Kit.ceiling(b, inner, 6, ceil, -4, 22, { panel = V3(2.0, 0.15, 2.0), brightness = 1.0, color = WARM })
	Kit.ceiling(b, inner, 2, ceil, 18, 20, { panel = V3(2.0, 0.15, 2.0), brightness = 1.0, color = WARM })
	local rec: any = Kit.room(b, "hotel lobby", 0, lobby, posts)
	rec.unit = "core"
	Kit.inside(b, -CORE + IW, CORE - IW, y, ceil, BZ0 + IN, BZ1 - IN, 0, { Unit = "core" })
	Kit.lightRoom(b, {
		name = "hotel lobby",
		floor = 0,
		x0 = -CORE,
		x1 = CORE,
		z0 = BZ0,
		z1 = BZ1,
		y0 = y,
		y1 = ceil,
		on = true,
		plate = false,
	})
	Kit.camera(b, V3(CORE - IW - 1.0, y + 10, BZ0 + 1.4), V3(4, y, 0), V3(-1, 0, 0))
	Kit.camera(b, V3(-CORE + IW + 1.0, y + 10, BZ1 - 1.6), V3(0, y, 6), V3(1, 0, 0))
	Kit.route(b, y, { { -11, -3 }, { 6, -6 }, { 6, 14 }, { -12, 15 } })

	-- The lounge: the bar along the back wall, stools, tables and chairs.
	local lounge: { CFrame } = {}
	L.piece("BackBar", inner, Kit.cf(b, -24, y, BZ1 - IN), L.backBar(11, WOOD))
	local look = { color = WOOD, material = M.Wood, top = MARBLE, topMaterial = M.Marble, inlay = L.BRASS }
	if not ShopLooks.counter(inner, Kit.cf(b, -24, y, 18.4), 11, 1.8, 3.7, look) then
		Kit.box(b, inner, -29.5, -18.5, y, y + 3.7, 17.5, 19.3, WOOD, M.Wood, { Name = "Bar" })
	end
	for i = 0, 3 do
		L.stamp(cache, "stool", "Stool", inner, Kit.cf(b, -28.2 + i * 2.8, y, 16.4), L.stool(GREEN))
	end
	table.insert(lounge, Kit.cf(b, -27, y + 3.7, 18.4, 0.2))
	table.insert(lounge, Kit.cf(b, -21, y + 3.7, 18.4, -0.3))
	for i, p in { { -27.5, -5 }, { -21, 0.5 }, { -27.5, 6.5 } } do
		L.stamp(cache, "ltable", "LoungeTable", inner, Kit.cf(b, p[1], y, p[2], i * 1.3), L.loungeTable(2.6))
		Kit.piece(b, inner, "armchair", p[1], y, p[2] - 3.2, PI)
		Kit.piece(b, inner, "armchair", p[1], y, p[2] + 3.2, 0)
		table.insert(lounge, Kit.cf(b, p[1] - 0.5, y + 2.1, p[2] - 0.3, i))
	end
	L.stamp(
		cache,
		"pictureA",
		"Picture",
		inner,
		Kit.cf(b, -CORE - IW, y + 6.5, 6, PI / 2),
		L.picture(4.4, 3.0, L.BRASS, rgb(150, 190, 220))
	)
	Kit.ceiling(b, inner, -24, ceil, 0, 22, { panel = V3(2.0, 0.15, 2.0), brightness = 0.9, color = WARM })
	Kit.ceiling(b, inner, -24, ceil, 15, 20, { panel = V3(2.0, 0.15, 2.0), brightness = 0.9, color = WARM })
	rec = Kit.room(b, "hotel lounge", 0, lounge)
	rec.unit = "core"
	Kit.inside(b, BX0 + IN, -CORE - IW, y, ceil, BZ0 + IN, BZ1 - IN, 0, { Unit = "core" })
	Kit.lightRoom(b, {
		name = "hotel lounge",
		floor = 0,
		x0 = BX0,
		x1 = -CORE,
		z0 = BZ0,
		z1 = BZ1,
		y0 = y,
		y1 = ceil,
		on = true,
		plate = false,
	})

	-- The luggage room: racks of what the guests left with the desk.
	local luggage: { CFrame } = {}
	L.piece("LuggageRack", inner, Kit.cf(b, 24.4, y, 2 - IW - 1.3), L.luggageRack(11))
	for _, x in { 20, 28.8 } do
		table.insert(luggage, Kit.cf(b, x, y + 1.3, 2 - IW - 1.3, b.rng:NextNumber(-0.3, 0.3)))
	end
	L.piece("LuggageRack", inner, Kit.cf(b, BX1 - IN - 1.3, y, -5.4, PI / 2), L.luggageRack(7))
	table.insert(luggage, Kit.cf(b, BX1 - IN - 1.3, y + 1.3, -8, 0.4))
	for i, p in { { 21, -8.4 }, { 23.4, -8.6 }, { 26, -8.2 } } do
		local col = SUITCASES[i]
		L.stamp(cache, "case" .. i, "Suitcase", inner, Kit.cf(b, p[1], y, p[2], PI + (i - 2) * 0.2), L.suitcase(col))
	end
	table.insert(luggage, Kit.cf(b, 27.8, y, -8.0, 0.3))
	Kit.ceiling(b, inner, 24, ceil, -4, 16, { panel = V3(3, 0.15, 1.0), brightness = 0.9, color = K.Cold })
	rec = Kit.room(b, "luggage room", 0, luggage)
	rec.unit = "staff"
	Kit.inside(b, CORE + IW, BX1 - IN, y, ceil, BZ0 + IN, 2 - IW, 0, { Unit = "staff" })
	Kit.lightRoom(b, { name = "luggage room", floor = 0, x0 = CORE, x1 = BX1, z0 = BZ0, z1 = 2, y0 = y, y1 = ceil })
	Kit.corner(b, BX1 - 1.6, y, BZ0 + 1.6)

	-- The office: the manager's desk, the safe, cabinets.
	local office: { CFrame } = {}
	Kit.add(office, Kit.piece(b, inner, "desk", 26, y, 14 - IW - 1.9, 0).loot, 2)
	if #office > 0 then
		Kit.mark(office, "desk", #office)
	end
	if Kit.real then
		Kit.safe(b, inner, BX1 - IN - 1.5, y, 4.4, PI / 2, 1)
	end
	LandmarkLooks.cabinet(inner, Kit.cf(b, 21.5, y, 2 + IW + 0.8, PI), 6, 1.6, 3.2, WOOD, { top = MARBLE })
	table.insert(office, Kit.cf(b, 21.5, y + 3.2, 2 + IW + 0.8, 0.2))
	Kit.piece(b, inner, "bookshelf", 18.2, y, 14 - IW - 0.75, 0)
	Kit.ceiling(b, inner, 24, ceil, 8, 16, { panel = V3(3, 0.15, 1.0), brightness = 0.9, color = WARM })
	rec = Kit.room(b, "hotel office", 0, office)
	rec.unit = "staff"
	Kit.inside(b, CORE + IW, BX1 - IN, y, ceil, 2 + IW, 14 - IW, 0, { Unit = "staff" })
	Kit.lightRoom(b, { name = "hotel office", floor = 0, x0 = CORE, x1 = BX1, z0 = 2, z1 = 14, y0 = y, y1 = ceil })
	Kit.corner(b, BX1 - 1.6, y, 12.4)

	-- The service room: linen on racks, cartons, the back door.
	local service: { CFrame } = {}
	Kit.add(service, Kit.piece(b, inner, "shelfrack", 20.6, y, BZ1 - IN - 1.0, 0, { w = 6 }).loot, 2)
	Kit.add(service, Kit.piece(b, inner, "boxes", BX1 - IN - 1.4, y, 16.2, PI / 2).loot, 1)
	Kit.ceiling(b, inner, 24, ceil, 19, 14, { panel = V3(3, 0.15, 1.0), brightness = 0.9, color = K.Cold })
	rec = Kit.room(b, "service room", 0, service)
	rec.unit = "staff"
	Kit.inside(b, CORE + IW, BX1 - IN, y, ceil, 14 + IW, BZ1 - IN, 0, { Unit = "staff" })
	Kit.lightRoom(b, { name = "service room", floor = 0, x0 = CORE, x1 = BX1, z0 = 14, z1 = BZ1, y0 = y, y1 = ceil })
	return posts
end

-- A guest's case on the floor, and the spot beside it for what was in it.
local function case(b: Kit.B, loot: { CFrame }, x: number, y: number, z: number, yaw: number, sx: number, sz: number)
	if b.rng:NextNumber() < 0.65 then
		L.piece("Suitcase", b.interior, Kit.cf(b, x, y, z, yaw), L.suitcase(Parts.pick(b.rng, SUITCASES)))
		table.insert(loot, Kit.cf(b, x + sx, y, z + sz, b.rng:NextNumber(-0.4, 0.4)))
		Kit.mark(loot, "suitcase")
	end
end

-- A bathroom's three pieces: the tub along the wall at +Z, the toilet and the basin where told.
local function bath(b: Kit.B, y: number, tubX: number, tubZ: number, toilet: { number }, vanity: { number })
	local inner = b.interior
	Kit.piece(b, inner, "tub", tubX, y, tubZ, 0)
	Kit.piece(b, inner, "toilet", toilet[1], y, toilet[2], toilet[3])
	Kit.piece(b, inner, "vanity", vanity[1], y, vanity[2], vanity[3])
end

-- A room on the first floor: x from 0 to s × 16, in front of the hall. ---------------------------------
local function standard(b: Kit.B, k: number, s: number, num: string, cache: L.Cache)
	local inner = b.interior
	local y = floorY(k)
	local ceil = y + WALL_H
	local yawIn, yawOut = -s * PI / 2, s * PI / 2
	-- The bathroom in the corner by the hall and the suite's wall.
	Kit.wall(b, { a = V(s * 8.75, -1), b = V(s * (CORE - IW), -1), y0 = y, h = WALL_H, floor = k, color = PLASTER })
	Kit.wall(b, {
		a = V(s * 9, -1 + IW),
		b = V(s * 9, CZ - IW),
		y0 = y,
		h = WALL_H,
		floor = k,
		color = PLASTER,
		ops = { { c = 2.6, w = 2.6, kind = "door", label = "Bathroom", swing = -s, inside = s } },
	})
	local x0, x1 = math.min(s * 9.25, s * 15.75), math.max(s * 9.25, s * 15.75)
	Kit.dbox(b, inner, x0, x1, y, y + 0.04, -0.75, CZ - IW, rgb(214, 218, 220), M.Marble)
	bath(b, y, s * 12.45, CZ - IW - 1.45, { s * 14.4, 0.4, yawOut }, { s * 10.9, 0.2, PI })
	-- The bedroom.
	local loot: { CFrame } = {}
	Kit.piece(b, inner, "bed", s * 3.75, y, -5, yawIn, { w = 5 })
	Kit.add(loot, Kit.piece(b, inner, "nightstand", s * 1.15, y, -8.55, yawIn).loot, 1)
	Kit.add(loot, Kit.piece(b, inner, "nightstand", s * 1.15, y, -1.45, yawIn).loot, 1)
	L.stamp(cache, "minibar", "Minibar", inner, Kit.cf(b, s * 1.2, y, 0.5, yawIn), L.minibar(WOOD))
	Kit.piece(b, inner, "wardrobe", s * 1.3, y, 3.6, yawIn)
	Kit.add(loot, Kit.piece(b, inner, "desk", s * 13.85, y, -6.3, yawOut).loot, 2)
	local dresser = Kit.piece(b, inner, "dresser", s * 12.3, y, -2.2, 0, { w = 5 })
	local top = y + 3.4
	if dresser.loot[1] then
		top = b.frame:PointToObjectSpace(dresser.loot[1].Position).Y
	end
	L.stamp(cache, "tv", "Television", inner, Kit.cf(b, s * 12.9, top, -2.1, 0), L.tv(3.4))
	table.insert(loot, Kit.cf(b, s * 10.4, top, -2.2, 0.2))
	Kit.piece(b, inner, "armchair", s * 9.4, y, -8.0, PI)
	L.stamp(
		cache,
		"pictureB",
		"Picture",
		inner,
		Kit.cf(b, s * IW, y + 6.6, -5, yawIn),
		L.picture(3.6, 2.4, L.BRASS, rgb(232, 170, 120))
	)
	case(b, loot, s * 8.2, y, -0.1, yawOut, -s * 1.6, -0.6)
	local people = { Kit.facing(b, s * 8.6, y, -4.4, s * 3, -4.4) }
	local name = "room " .. num
	local rec: any = Kit.room(b, name, k, loot, people)
	rec.unit = num
	Kit.ceiling(b, inner, s * 7.5, ceil, -4, 16, { panel = V3(2.0, 0.15, 2.0), brightness = 0.95, color = WARM })
	local ix0, ix1 = math.min(s * IW, s * (CORE - IW)), math.max(s * IW, s * (CORE - IW))
	Kit.inside(b, ix0, ix1, y, ceil, BZ0 + IN, CZ - IW, k, { Unit = num })
	Kit.lightRoom(b, {
		name = name,
		floor = k,
		x0 = math.min(0, s * CORE),
		x1 = math.max(0, s * CORE),
		z0 = BZ0,
		z1 = CZ,
		y0 = y,
		y1 = ceil,
	})
	Kit.corner(b, s * 14.2, y, -8.6)
end

-- A penthouse's living room: the room beside its suite, with no bathroom in it. -----------------------
local function living(b: Kit.B, k: number, s: number, unit: string, name: string, cache: L.Cache)
	local inner = b.interior
	local y = floorY(k)
	local ceil = y + WALL_H
	local yawIn, yawOut = -s * PI / 2, s * PI / 2
	local loot: { CFrame } = {}
	Kit.dbox(
		b,
		inner,
		math.min(s * 2.4, s * 11),
		math.max(s * 2.4, s * 11),
		y,
		y + 0.05,
		-9,
		-1,
		WINE,
		M.Fabric,
		{ Name = "Rug" }
	)
	local stand = Kit.piece(b, inner, "tvstand", s * 1.25, y, -5, yawIn)
	local top = y + 2.2
	if stand.loot[1] then
		top = b.frame:PointToObjectSpace(stand.loot[1].Position).Y
	end
	L.stamp(cache, "tvbig", "Television", inner, Kit.cf(b, s * 1.2, top, -5, yawIn), L.tv(4.4))
	Kit.piece(b, inner, "sofa", s * 8.2, y + 0.05, -5, yawOut)
	Kit.add(loot, Kit.piece(b, inner, "coffeetable", s * 4.8, y + 0.05, -5, yawOut).loot, 2)
	Kit.add(loot, Kit.piece(b, inner, "bookshelf", s * 1.0, y, 2.4, yawIn).loot, 2)
	Kit.add(loot, Kit.piece(b, inner, "diningtable", s * 11.3, y, 2.0, PI / 2, { w = 6, d = 3.6, chairs = 4 }).loot, 2)
	Kit.piece(b, inner, "armchair", s * 10.5, y, -8.0, PI)
	L.stamp(cache, "minibar", "Minibar", inner, Kit.cf(b, s * 14.4, y, -8.5, PI), L.minibar(WOOD))
	L.stamp(
		cache,
		"pictureA",
		"Picture",
		inner,
		Kit.cf(b, s * 11.3, y + 6.6, CZ - IW, 0),
		L.picture(4.4, 3.0, L.BRASS, rgb(150, 190, 220))
	)
	local rec: any = Kit.room(b, name .. " living room", k, loot)
	rec.unit = unit
	Kit.ceiling(
		b,
		inner,
		s * 7.5,
		ceil,
		-3,
		20,
		{ panel = V3(2.2, 1.4, 2.2), hoop = 6, brightness = 1.1, color = WARM }
	)
	local ix0, ix1 = math.min(s * IW, s * (CORE - IW)), math.max(s * IW, s * (CORE - IW))
	Kit.inside(b, ix0, ix1, y, ceil, BZ0 + IN, CZ - IW, k, { Unit = unit })
	Kit.lightRoom(b, {
		name = name .. " living room",
		floor = k,
		x0 = math.min(0, s * CORE),
		x1 = math.max(0, s * CORE),
		z0 = BZ0,
		z1 = CZ,
		y0 = y,
		y1 = ceil,
	})
end

-- A suite at the end of a floor: x from s × 16 to s × 32, the building's whole depth. -------------------
local function suite(b: Kit.B, k: number, s: number, unit: string, name: string, pent: boolean, cache: L.Cache)
	local inner = b.interior
	local y = floorY(k)
	local ceil = y + WALL_H
	local yawIn, yawOut = -s * PI / 2, s * PI / 2
	-- Its walls: the bedroom | the foyer and the bathroom | the sitting room.
	for _, z in { CZ, HZ } do
		Kit.wall(b, {
			a = V(s * (CORE + IW), z),
			b = V(s * (BX1 - IN), z),
			y0 = y,
			h = WALL_H,
			floor = k,
			color = PLASTER,
			ops = { { c = s * 20.5, w = 4, kind = "arch" } },
		})
	end
	Kit.wall(b, {
		a = V(s * 25, CZ + IW),
		b = V(s * 25, HZ - IW),
		y0 = y,
		h = WALL_H,
		floor = k,
		color = PLASTER,
		ops = { { c = 9, w = 2.6, kind = "door", label = "Bathroom", swing = -s, inside = s } },
	})
	local bx0, bx1 = math.min(s * 25.25, s * 31.6), math.max(s * 25.25, s * 31.6)
	Kit.dbox(b, inner, bx0, bx1, y, y + 0.04, CZ + IW, HZ - IW, rgb(214, 218, 220), M.Marble)
	bath(b, y, s * 28.5, HZ - IW - 1.45, { s * 30.5, CZ + IW + 1.35, PI }, { s * 27.3, CZ + IW + 0.95, PI })

	-- The bedroom.
	local bed: { CFrame } = {}
	Kit.piece(b, inner, "bed", s * 28.1, y, -3, yawOut, { w = 5 })
	Kit.add(bed, Kit.piece(b, inner, "nightstand", s * 30.7, y, -6.55, yawOut).loot, 1)
	Kit.add(bed, Kit.piece(b, inner, "nightstand", s * 30.7, y, 0.55, yawOut).loot, 1)
	local dz = if pent then 2.9 else -3
	local dresser = Kit.piece(b, inner, "dresser", s * 17.2, y, dz, yawIn, { w = 5 })
	local top = y + 3.4
	if dresser.loot[1] then
		top = b.frame:PointToObjectSpace(dresser.loot[1].Position).Y
	end
	L.stamp(cache, "tv", "Television", inner, Kit.cf(b, s * 17.1, top, dz - 0.6, yawIn), L.tv(3.4))
	table.insert(bed, Kit.cf(b, s * 17.2, top, dz + 1.8, yawIn))
	Kit.piece(b, inner, "wardrobe", s * 28.5, y, CZ - IW - 1.05, 0)
	Kit.piece(b, inner, "armchair", s * 21.5, y, -8.0, PI)
	L.stamp(
		cache,
		"pictureB",
		"Picture",
		inner,
		Kit.cf(b, s * 24, y + 6.6, CZ - IW, 0),
		L.picture(3.6, 2.4, L.BRASS, rgb(232, 170, 120))
	)
	case(b, bed, s * 24.6, y, -8.6, PI, s * 1.8, 0.4)
	local rec: any = Kit.room(b, name .. " bedroom", k, bed)
	rec.unit = unit
	Kit.ceiling(b, inner, s * 23.5, ceil, -2, 16, { panel = V3(2.0, 0.15, 2.0), brightness = 0.95, color = WARM })

	-- The sitting room: the sofa and the television, a desk, the minibar, the safe.
	local sit: { CFrame } = {}
	Kit.piece(b, inner, "sofa", s * 30, y, 18.6, yawOut)
	Kit.add(sit, Kit.piece(b, inner, "coffeetable", s * 26.3, y, 18.6, yawOut).loot, 2)
	local stand = Kit.piece(b, inner, "tvstand", s * 17.25, y, 18.6, yawIn)
	local st = y + 2.2
	if stand.loot[1] then
		st = b.frame:PointToObjectSpace(stand.loot[1].Position).Y
	end
	L.stamp(cache, "tv", "Television", inner, Kit.cf(b, s * 17.2, st, 18.6, yawIn), L.tv(3.4))
	Kit.add(sit, Kit.piece(b, inner, "desk", s * 22, y, BZ1 - IN - 1.9, 0).loot, 2)
	L.stamp(cache, "minibar", "Minibar", inner, Kit.cf(b, s * 26.4, y, BZ1 - IN - 0.95, 0), L.minibar(WOOD))
	if Kit.real then
		local scale = if pent then 0.85 else 0.6
		Kit.safe(b, inner, s * 27.6, y, HZ + IW + 1.4 * scale + 0.1, PI, scale)
	end
	local people = { Kit.facing(b, s * 23.5, y, 16, s * 23.5, 22) }
	rec = Kit.room(b, name .. " sitting room", k, sit, people)
	rec.unit = unit
	Kit.ceiling(b, inner, s * 24, ceil, 18, 16, { panel = V3(2.0, 0.15, 2.0), brightness = 0.95, color = WARM })
	local ix0, ix1 = math.min(s * (CORE + IW), s * (BX1 - IN)), math.max(s * (CORE + IW), s * (BX1 - IN))
	Kit.inside(b, ix0, ix1, y, ceil, BZ0 + IN, BZ1 - IN, k, { Unit = unit })
	local lx0, lx1 = math.min(s * CORE, s * BX1), math.max(s * CORE, s * BX1)
	Kit.lightRoom(b, { name = name .. " bedroom", floor = k, x0 = lx0, x1 = lx1, z0 = BZ0, z1 = HZ, y0 = y, y1 = ceil })
	Kit.lightRoom(
		b,
		{ name = name .. " sitting room", floor = k, x0 = lx0, x1 = lx1, z0 = HZ, z1 = BZ1, y0 = y, y1 = ceil }
	)
	Kit.corner(b, s * 30.4, y, 22.4)
	Kit.corner(b, s * 30.4, y, -8.6)
end

-- A floor of rooms: its outside walls, the hall, the rooms' walls and doors. -------------------------
local function upper(b: Kit.B, k: number, cache: L.Cache)
	local inner = b.interior
	local rng = b.rng
	local y = floorY(k)
	local ceil = y + WALL_H
	local pent = k == FLOORS - 1
	Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, y, WALL_H, k, STONE, M.Concrete, PLASTER, {
		front = { win(-28), win(-20.5), win(-11.5), win(-4.5), win(4.5), win(11.5), win(20.5), win(28) },
		back = { win(-28), win(-21), high(-13.5), win(21), win(28) },
		left = { high(9), win(18) },
		right = { high(9), win(18) },
	})
	local function lock(chance: number): string?
		return if rng:NextNumber() < chance then Kit.KEY else nil
	end
	local labels = if pent
		then { [-1] = "Penthouse A", [1] = "Penthouse B" }
		else { [-1] = "Room " .. (k + 1) .. "01", [1] = "Room " .. (k + 1) .. "02" }
	Kit.wall(b, {
		a = V(-CORE + IW, CZ),
		b = V(CORE - IW, CZ),
		y0 = y,
		h = WALL_H,
		floor = k,
		color = PLASTER,
		ops = {
			{
				c = -4.6,
				w = 3.6,
				kind = "door",
				label = labels[-1],
				key = lock(if pent then 1 else 0.6),
				swing = -1,
				inside = -1,
			},
			{
				c = 4.6,
				w = 3.6,
				kind = "door",
				label = labels[1],
				key = lock(if pent then 1 else 0.6),
				swing = -1,
				inside = -1,
			},
		},
	})
	Kit.wall(b, { a = V(0, BZ0 + IN), b = V(0, CZ - IW), y0 = y, h = WALL_H, floor = k, color = PLASTER, t = 0.8 })
	for _, s in { -1, 1 } do
		local letter = if s < 0 then "A" else "B"
		local num = tostring((k + 1) * 100 + (if s < 0 then 3 else 4))
		local ops: { Kit.Op } = {
			{
				c = 9,
				w = 3.6,
				kind = "door",
				label = if pent then "Penthouse " .. letter else "Suite " .. num,
				key = lock(if pent then 1 else 0.7),
				swing = s,
				inside = s,
			},
		}
		if pent then
			table.insert(ops, { c = -4, w = 5, kind = "arch" })
		end
		Kit.wall(b, {
			a = V(s * CORE, BZ0),
			b = V(s * CORE, BZ1),
			y0 = y,
			h = WALL_H,
			floor = k,
			inset = IN,
			color = PLASTER,
			ops = ops,
		})
		if pent then
			local unit = "P" .. letter
			local name = "penthouse " .. letter
			suite(b, k, s, unit, name, true, cache)
			living(b, k, s, unit, name, cache)
		else
			suite(b, k, s, num, "suite " .. num, false, cache)
			standard(b, k, s, tostring((k + 1) * 100 + (if s < 0 then 1 else 2)), cache)
		end
	end
	-- The hall: a carpet, a console and a plant, its lights; the camera, the guard's round.
	Kit.dbox(b, inner, -CORE + IW, CORE - IW, y, y + 0.04, CZ + IW, SZ0 - 0.3, WINE, M.Fabric, { Name = "Carpet" })
	Kit.dbox(b, inner, SX1, CORE - IW, y, y + 0.04, SZ0 - 0.3, BZ1 - IN, WINE, M.Fabric, { Name = "Carpet" })
	Kit.dbox(b, inner, -CORE + IW, SX0, y, y + 0.04, SZ0 - 0.3, BZ1 - IN, WINE, M.Fabric, { Name = "Carpet" })
	LandmarkLooks.cabinet(inner, Kit.cf(b, 0, y, CZ + IW + 0.7, PI), 4, 1.3, 3.0, WOOD, { top = MARBLE })
	LandmarkLooks.planter(inner, Kit.cf(b, 14.4, y, 16.6), { pot = rgb(60, 58, 56), leaf = rgb(52, 104, 60) })
	L.stamp(
		cache,
		"pictureA",
		"Picture",
		inner,
		Kit.cf(b, 0, y + 6.6, CZ + IW, PI),
		L.picture(4.4, 3.0, L.BRASS, rgb(150, 190, 220))
	)
	Kit.ceiling(b, inner, -9, ceil, 11, 18, { panel = V3(2.0, 0.15, 2.0), brightness = 0.9, color = WARM })
	Kit.ceiling(b, inner, 10, ceil, 13, 18, { panel = V3(2.0, 0.15, 2.0), brightness = 0.9, color = WARM })
	local name = "hall, floor " .. (k + 1)
	Kit.room(b, name, k, {})
	Kit.inside(b, -CORE + IW, CORE - IW, y, ceil, CZ + IW, BZ1 - IN, k)
	Kit.lightRoom(b, {
		name = name,
		floor = k,
		x0 = -CORE,
		x1 = CORE,
		z0 = CZ,
		z1 = BZ1,
		y0 = y,
		y1 = ceil,
		on = true,
		plate = false,
	})
	Kit.camera(b, V3(CORE - IW - 1.0, y + 10, CZ + IW + 1.2), V3(-4, y, 12), V3(-1, 0, 0))
	Kit.route(b, y, { { -13, 9 }, { 13, 9 }, { 12, 15.5 }, { -13, 15.5 } })
	Kit.corner(b, 14.2, y, 22)
end

function Hotel.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Hotel.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Hotel",
		name = "the hotel",
		kind = Hotel.KIND,
		tier = 2,
		floors = FLOORS,
		seed = 8117,
		trim = TRIM,
	})
	local house = b.house
	-- (the plot's frame: its back edge at z = 33, its middle at x = 0, whatever its size)
	b.frame = plot.cf * CFrame.new(0, 0, D / 2 - 33)
	local FE, BE = 33 - D, 33
	local XL, XR = -W / 2, W / 2
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local cache: L.Cache = {}

	grounds(b, XL, XR, FE, BE, roadEdge)
	structure(b)
	house.posts = ground(b, cache)
	stairs(b, 0)
	for k = 1, FLOORS - 1 do
		upper(b, k, cache)
		stairs(b, k)
	end
	L.panels(b.shell, { "Wall" }, 16)

	house.front = Kit.facing(b, -8, FLOOR0, BZ0 - 3, -8, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	local F1, F2 = floorY(1), floorY(2)
	-- (places to stand and look, for a test or a picture: `night career hotel "go <name>"`)
	house.views = {
		front = Kit.facing(b, 0, 6, FE - 22, 0, BZ0),
		corner = Kit.facing(b, XL - 14, 8, FE - 12, BX0, BZ0),
		entrance = Kit.facing(b, -8, FLOOR0, -20, -8, BZ0),
		lobby = Kit.facing(b, -8, FLOOR0, BZ0 + 2.4, 2, 10),
		desk = Kit.facing(b, 5, FLOOR0, -2.6, CORE, -2.6),
		seats = Kit.facing(b, 4, FLOOR0, 15, -6, 4),
		lounge = Kit.facing(b, -18, FLOOR0, -2, -28, 12),
		bar = Kit.facing(b, -24, FLOOR0, 10, -24, BZ1),
		stairs = Kit.facing(b, SX0 - 2.5, FLOOR0, 21, SX1, 21),
		lifts = Kit.facing(b, 11.6, FLOOR0, 15, 11.6, BZ1),
		luggage = Kit.facing(b, 18, FLOOR0, -5.6, BX1, -4),
		office = Kit.facing(b, 18, FLOOR0, 8, BX1, 8),
		service = Kit.facing(b, 18, FLOOR0, 19, BX1, 19),
		hall = Kit.facing(b, 13, F1, 14, -10, 10),
		room = Kit.facing(b, -4.6, F1, CZ - 2.4, -8, -6),
		bath = Kit.facing(b, -8, F1, 2.6, -14, 2.6),
		suite = Kit.facing(b, -18, F1, 9, -28, -2),
		sitting = Kit.facing(b, -20.5, F1, 14, -28, 20),
		hall2 = Kit.facing(b, 13, F2, 14, -10, 10),
		penthouse = Kit.facing(b, -4.6, F2, CZ - 2.4, -9, -6),
		master = Kit.facing(b, -18, F2, -4, -28, -3),
		vault = Kit.facing(b, -22, F2, 17, -27.6, 13),
		back = Kit.facing(b, 20, 3, BE + 16, 20, BZ1),
		roof = Kit.facing(b, 0, floorY(FLOORS), 0, 0, BZ0),
	}
	return Kit.finish(b)
end

return Hotel
