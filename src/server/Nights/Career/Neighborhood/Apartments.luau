-- ModuleScript → Server.Nights.Career.Neighborhood.Apartments
-- The apartment block (kind "Apartment", tier 1): four storeys of red brick, 56 × 34, two units a
-- floor either side of a central core.
--   • The core: the lobby (a locked glass door, mailboxes) in front, then a straight stair flight
--     up the west side of the core to every floor (flights stack a storey apart), a corridor and a
--     back landing; the fire exit (locked) out the back of the ground floor.
--   • Each unit (1A..4B): a kitchen and living room in front, a bedroom and a bathroom behind,
--     furnished by Furniture's layouts; a door off the core (some locked); 1–2 people spots;
--     six breakable windows, all facing out (front, side, back), on every floor. Break them,
--     throw the loot down and pick it up outside, or jump.
--   • Outside: a front walk, an entrance canopy, lamp posts, façade floods, bushes to hide in.
-- Plot frame (LandmarkKit): local -Z faces the street. Layout is for the minimum plot, 70 × 50.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLights = require(script.Parent.Parent.RoomLights)
local Nature = require(script.Parent.Parent.Parent.Parent.Map.Nature)

local Apartments = {}

local M = Parts.M
local C = Parts.C
local K = Kit.C

local FLOORS = 4
local FLOOR0 = 1.0 -- the ground floor above the ground
local STOREY = 11 -- floor to floor
local SLAB = 0.6
local WALL_H = STOREY - SLAB
local BX0, BX1, BZ0, BZ1 = -28, 28, -16, 18 -- outside walls' centre lines
local CORE = 7 -- core walls at x = ±7
local SPLIT_Z = 2 -- front rooms / back rooms
local BACK_X = if Kit.ROOMS_ROOMIER then 15 else 14 -- bedroom / bathroom wall at x = ±15 (±14 before Kit.ROOMS_ROOMIER)
local IN = 0.4
local IW = 0.25
-- The stair band (one flight a storey, rising toward +Z, stacked).
local SX0, SX1, SZ0, SZ1 = -CORE + IW, -1.25, -4, 14
local STEPS = 13
local MAX_LOOT_PER_UNIT = 6

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function floorY(k: number): number
	return FLOOR0 + STOREY * k
end

-- Keep `max` spots out of a unit's rooms (one in each room first), the rest dropped.
local function trimLoot(rooms: { Kit.Room }, max: number, rng: Random)
	local pool = {}
	for ri, room in rooms do
		for _, cf in room.loot do
			table.insert(pool, { ri = ri, cf = cf })
		end
	end
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local keep: { { CFrame } } = {}
	for ri in rooms do
		keep[ri] = {}
	end
	local n = 0
	for _, e in pool do
		if #keep[e.ri] == 0 then
			table.insert(keep[e.ri], e.cf)
			n += 1
		end
	end
	for _, e in pool do
		if n >= max then
			break
		end
		if not table.find(keep[e.ri], e.cf) then
			table.insert(keep[e.ri], e.cf)
			n += 1
		end
	end
	for ri, room in rooms do
		room.loot = keep[ri]
	end
end

function Apartments.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Apartments",
		name = "the apartment block",
		kind = "Apartment",
		tier = 1,
		floors = FLOORS,
		seed = 7411,
		trim = Color3.fromRGB(176, 170, 158),
	})
	local house = b.house
	local rng = b.rng
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local FE = -D / 2
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local brick, plaster = K.Brick, Color3.fromRGB(222, 216, 204)
	local units = {}
	house.units = units

	-- Ground: paint under the building and the walks; foundation; the front walk and landing.
	Kit.paint(b, BX0 - 1, BZ0 - 4, BX1 + 1, BZ1 + 3, M.Concrete)
	Kit.paint(b, -3, FE + 1, 3, BZ0 - 4, M.Concrete)
	Kit.box(b, shell, BX0 - IN, BX1 + IN, -0.8, FLOOR0 - SLAB, BZ0 - IN, BZ1 + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = b.shell:FindFirstChild("Foundation") :: BasePart
	Kit.slab(b, grounds, -2.5, 2.5, roadEdge, BZ0 - 4, 0.3, 1.2, K.Concrete, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, -6, 6, BZ0 - 4, BZ0 - IN, 0.6, 1.5, K.Concrete, M.Concrete, nil, { Name = "Landing" })
	Kit.slab(b, grounds, -1, 7, BZ1 + IN, BZ1 + 3, 0.3, 1.2, K.Concrete, M.Concrete, nil, { Name = "BackStep" })

	local hole = { x0 = SX0, x1 = SX1, z0 = SZ0, z1 = SZ1 }
	local stairColor = Color3.fromRGB(150, 146, 140)
	for k = 0, FLOORS - 1 do
		local y = floorY(k)
		local ceil = y + WALL_H
		local num = tostring(k + 1)

		-- The floor (with the stairwell from below), a lino finish in the core.
		Kit.slab(
			b,
			shell,
			BX0 - IN,
			BX1 + IN,
			BZ0 - IN,
			BZ1 + IN,
			y,
			SLAB,
			Parts.jitter(rng, C.Floor, 0.12),
			M.WoodPlanks,
			if k > 0 then { hole } else nil
		)
		Kit.dbox(b, inner, -CORE + IW, CORE - IW, y, y + 0.04, BZ0 + IN, SZ0, K.Lino, M.Slate)
		Kit.dbox(b, inner, SX1, CORE - IW, y, y + 0.04, SZ0, BZ1 - IN, K.Lino, M.Slate)
		Kit.dbox(b, inner, SX0, SX1, y, y + 0.04, SZ1, BZ1 - IN, K.Lino, M.Slate)

		-- Outside walls: each unit's windows; the lobby door and fire exit on the ground floor.
		local front: { Kit.Op } = {
			{ c = -23, w = 5, kind = "window" },
			{ c = -13, w = 5, kind = "window" },
			{ c = 13, w = 5, kind = "window" },
			{ c = 23, w = 5, kind = "window" },
		}
		local back: { Kit.Op } = {
			{ c = -21, w = 5, kind = "window" },
			{ c = -10.5, w = 3, kind = "window", bottom = 4.6, top = 7.4 },
			{ c = 10.5, w = 3, kind = "window", bottom = 4.6, top = 7.4 },
			{ c = 21, w = 5, kind = "window" },
		}
		if k == 0 then
			table.insert(front, {
				c = 0,
				w = 4.6,
				kind = "door",
				style = "glass",
				doorKind = "Front",
				-- (The block's halls are shared: its front door isn't locked. RoomLights.APARTMENT_OPEN;
				-- off, it's locked as it was. The fire exit stays locked from outside: it opens from
				-- inside by its latch, as every outside door does, Search.door's `inside`.)
				key = if RoomLights.APARTMENT_OPEN then nil else Kit.KEY,
				label = "Lobby door",
			})
			table.insert(front, { c = -3.6, w = 1.6, kind = "window", bottom = 0.6, top = 7.6, sill = false })
			table.insert(front, { c = 3.6, w = 1.6, kind = "window", bottom = 0.6, top = 7.6, sill = false })
			table.insert(back, {
				c = 3.5,
				w = 4.2,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Fire exit",
				leaf = Color3.fromRGB(120, 52, 46),
				leafMaterial = M.Metal,
			})
		else
			table.insert(front, { c = 0, w = 4, kind = "window" })
			table.insert(back, { c = 3, w = 3, kind = "window", bottom = 4.6, top = 7.4 })
		end
		Kit.shell(b, 0, (BZ0 + BZ1) / 2, BX1 - BX0, BZ1 - BZ0, y, WALL_H, k, brick, M.Brick, plaster, {
			front = front,
			back = back,
			left = { { c = -7, w = 5, kind = "window" }, { c = 10, w = 5, kind = "window" } },
			right = { { c = -7, w = 5, kind = "window" }, { c = 10, w = 5, kind = "window" } },
		})

		-- Core walls, with the unit doors (some locked).
		for _, sx in { -1, 1 } do
			local letter = if sx < 0 then "A" else "B"
			Kit.wall(b, {
				a = V(sx * CORE, BZ0),
				b = V(sx * CORE, BZ1),
				y0 = y,
				h = WALL_H,
				floor = k,
				inset = IN,
				color = plaster,
				ops = {
					{
						c = -12,
						w = 4.2,
						kind = "door",
						label = "Apartment " .. num .. letter,
						key = if rng:NextNumber() < 0.5 then Kit.KEY else nil,
						swing = sx,
						inside = sx, -- (the flat: away from the core)
					},
				},
			})
			-- Unit walls: front rooms / back rooms, bedroom / bathroom.
			local outerX = sx * (math.abs(BX0) - IN)
			local coreX = sx * (CORE + IW)
			Kit.wall(b, {
				a = V(math.min(outerX, coreX), SPLIT_Z),
				b = V(math.max(outerX, coreX), SPLIT_Z),
				y0 = y,
				h = WALL_H,
				floor = k,
				color = plaster,
				ops = {
					{ c = sx * 21, w = 3.8, kind = "arch" },
					{ c = sx * 10.5, w = 3.2, kind = "arch" },
				},
			})
			Kit.wall(b, {
				a = V(sx * BACK_X, SPLIT_Z + IW),
				b = V(sx * BACK_X, BZ1 - IN),
				y0 = y,
				h = WALL_H,
				floor = k,
				color = plaster,
			})
		end

		-- The stairwell: this storey's flight up, the rail round the hole from below, and on the
		-- ground floor a wall under the flight.
		if k < FLOORS - 1 then
			Kit.stairs(b, shell, hole, y, floorY(k + 1), "+z", STEPS, stairColor, M.Concrete)
			-- ("roundhandrail": the rail is round. RoomLooks'; kept old, a square stick.)
			local railFrom = Kit.pos(b, SX0 + 0.2, y + 3.2, SZ0)
			local railTo = Kit.pos(b, SX0 + 0.2, floorY(k + 1) + 3.2, SZ1)
			if not RoomLooks.handrail(shell, railFrom, railTo, 0.25, C.DarkWood) then
				Parts.beam(shell, railFrom, railTo, 0.25, 0.25, C.DarkWood, M.Wood, {
					Name = "Handrail",
					CanCollide = false,
					CastShadow = false,
				})
			end
			-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "railbrackets": the rail hangs on brackets off
			-- the wall. LandmarkLooks'.)
			LandmarkLooks.brackets(
				shell,
				Kit.pos(b, SX0 + 0.2, y + 3.2, SZ0),
				Kit.pos(b, SX0 + 0.2, floorY(k + 1) + 3.2, SZ1),
				b.frame:VectorToWorldSpace(Vector3.new(-1, 0, 0)),
				0.2,
				Color3.fromRGB(44, 42, 40)
			)
		end
		if k > 0 then
			Kit.rail(b, shell, SX1 + 0.15, SZ0, SX1 + 0.15, SZ1, y, C.DarkWood, "iron")
		end
		if k == FLOORS - 1 then
			Kit.rail(b, shell, SX0, SZ0 - 0.15, SX1, SZ0 - 0.15, y, C.DarkWood, "iron")
		end
		if k == 0 then
			Kit.wall(b, { a = V(SX1 + IW, -1), b = V(SX1 + IW, SZ1), y0 = y, h = WALL_H, floor = 0, color = plaster })
		end

		-- Core lights: the front hall (or the lobby) and the corridor at the back.
		Kit.ceiling(b, inner, 0, ceil, -10, if k == 0 then 20 else 16, {
			panel = Vector3.new(2.4, 0.15, 2.4),
			brightness = if k == 0 then 1.25 else 1.05,
		})
		Kit.ceiling(b, inner, 3, ceil, 15.6, 15, { panel = Vector3.new(2.4, 0.15, 1.2), brightness = 1.0 })
		Kit.inside(b, -CORE + IW, CORE - IW, y, ceil, BZ0 + IN, BZ1 - IN, k, { Unit = "core" })
		-- (The shared hall and stairs: lit all night, and its switch isn't a visitor's. RoomLights.)
		Kit.lightRoom(b, {
			name = "shared hall, floor " .. num,
			floor = k,
			x0 = -CORE,
			x1 = CORE,
			z0 = BZ0,
			z1 = BZ1,
			y0 = y,
			y1 = ceil,
			on = true,
			plate = false,
		})
		-- (the lobby's mailboxes take that corner downstairs: there, just past them)
		Kit.corner(b, CORE - 1.4, y, if k == 0 then -8 else BZ0 + 1.4)

		-- The two units.
		for _, sx in { -1, 1 } do
			local letter = if sx < 0 then "A" else "B"
			local unit = num .. letter
			local function X(a: number, c: number): (number, number)
				return math.min(sx * a, sx * c), math.max(sx * a, sx * c)
			end
			local gx0, gx1 = X(math.abs(BX0), CORE)
			local bx0, bx1 = X(math.abs(BX0), BACK_X)
			local tx0, tx1 = X(BACK_X, CORE)
			-- (Furniture keeps its pieces 0.42 off a room's wall lines, as for a house's walls;
			-- the inside walls here are thinner, so those sides move out to keep pieces flush.)
			local S = 0.42 - IW - 0.02
			local inLo, inHi = if sx > 0 then S else 0, if sx < 0 then S else 0
			local great = Kit.furnish(b, inner, "great", gx0 - inLo, gx1 + inHi, BZ0, SPLIT_Z + S, y, k)
			local bed = Kit.furnish(b, inner, "bedroom", bx0 - inLo, bx1 + inHi, SPLIT_Z - S, BZ1, y, k)
			local bath = Kit.furnish(b, inner, "bath", tx0 - S, tx1 + S, SPLIT_Z - S, BZ1, y, k)
			-- 1–2 people: one in the front room (or the bedroom), sometimes one in the bedroom.
			local gPeople, bPeople = {}, {}
			if great.people[1] then
				table.insert(gPeople, great.people[1])
				if bed.people[1] and rng:NextNumber() < 0.5 then
					table.insert(bPeople, bed.people[1])
				end
			elseif bed.people[1] then
				table.insert(bPeople, bed.people[1])
			end
			local prefix = "apartment " .. unit .. " "
			local rooms = {
				Kit.room(b, prefix .. "kitchen and living room", k, great.loot, gPeople, great.big),
				Kit.room(b, prefix .. "bedroom", k, bed.loot, bPeople, bed.big),
				Kit.room(b, prefix .. "bathroom", k, bath.loot, {}, bath.big),
			}
			trimLoot(rooms, MAX_LOOT_PER_UNIT, rng)
			-- Corners to cower in: the bare floor along the walls (the furnisher's big spots), or
			-- the rooms' far corners.
			local nCorners = 0
			for _, list in { great.big, bed.big } do
				for _, cf in list do
					table.insert(house.corners, cf.Position)
					nCorners += 1
				end
			end
			if nCorners < 2 then
				Kit.corner(b, sx * (math.abs(BX0) - 1.4), y, BZ0 + 1.4)
				Kit.corner(b, sx * (math.abs(BX0) - 1.4), y, BZ1 - 1.4)
			end
			-- Lights: the front room most nights, the bedroom sometimes.
			Kit.ceiling(b, inner, sx * 17.5, ceil, -7, 21, { on = rng:NextNumber() < 0.8 })
			Kit.ceiling(b, inner, sx * 21, ceil, 10, 15, { on = rng:NextNumber() < 0.55 })
			-- The flat's three rooms, each with its own switch; the bathroom gets the light it never
			-- had (RoomLights only: no dice, and nothing with its NIGHT_LIGHTS off).
			if b.rl then
				Kit.ceiling(b, inner, sx * 11, ceil, 10, 12, {
					panel = Vector3.new(1.6, 0.15, 1.6),
					brightness = 0.9,
					shadows = false,
				})
				for _, rm in
					{
						{ "kitchen and living room", gx0, gx1, BZ0, SPLIT_Z },
						{ "bedroom", bx0, bx1, SPLIT_Z, BZ1 },
						{ "bathroom", tx0, tx1, SPLIT_Z, BZ1 },
					} :: { { any } }
				do
					Kit.lightRoom(b, {
						name = prefix .. rm[1],
						floor = k,
						x0 = rm[2],
						x1 = rm[3],
						z0 = rm[4],
						z1 = rm[5],
						y0 = y,
						y1 = ceil,
					})
				end
			end
			local ix0 = if sx < 0 then gx0 + IN else gx0 + IW
			local ix1 = if sx < 0 then gx1 - IW else gx1 - IN
			local box = Kit.inside(b, ix0, ix1, y, ceil, BZ0 + IN, BZ1 - IN, k, { Unit = unit })
			local n = #house.rooms
			table.insert(units, { name = unit, floor = k, rooms = { n - 2, n - 1, n }, inside = box })
		end
	end

	-- Roof, parapet, cornice bands at every floor line.
	local roofY = floorY(FLOORS)
	Kit.box(
		b,
		shell,
		BX0 - IN,
		BX1 + IN,
		roofY - SLAB,
		roofY,
		BZ0 - IN,
		BZ1 + IN,
		Color3.fromRGB(226, 222, 214),
		M.SmoothPlastic,
		{
			Name = "Roof",
		}
	)
	for _, r in
		{
			{ BX0 - IN - 0.3, BX1 + IN + 0.3, BZ0 - IN - 0.3, BZ0 - IN },
			{ BX0 - IN - 0.3, BX1 + IN + 0.3, BZ1 + IN, BZ1 + IN + 0.3 },
			{ BX0 - IN - 0.3, BX0 - IN, BZ0 - IN, BZ1 + IN },
			{ BX1 + IN, BX1 + IN + 0.3, BZ0 - IN, BZ1 + IN },
		}
	do
		Kit.dbox(b, shell, r[1], r[2], roofY - 1.2, roofY + 2.4, r[3], r[4], K.PaleStone, M.Concrete)
		for k = 1, FLOORS - 1 do
			local y = floorY(k)
			Kit.dbox(b, shell, r[1], r[2], y - 0.9, y - 0.3, r[3], r[4], K.PaleStone, M.Concrete)
		end
	end

	-- The entrance: a canopy on two posts with a downlight, mailboxes and a bench in the lobby.
	local cy = FLOOR0 + 9
	Kit.box(b, shell, -5.5, 5.5, cy, cy + 0.5, BZ0 - 4.5, BZ0 - IN, K.DarkAlu, M.Metal, { Name = "Canopy" })
	for _, x in { -5, 5 } do
		Kit.column(b, shell, x, 0.6, BZ0 - 4, cy - 0.6, 0.45, K.DarkAlu, M.Metal)
		OutLooks.postTrim(shell, Kit.cf(b, x, 0.6, BZ0 - 4), cy - 0.6, 0.45, K.DarkAlu) -- (a base plate, a collar, a capital)
	end
	-- (OutLooks' "awning": its edge channel and the ribs under it; it stands on its posts)
	OutLooks.awning(shell, Kit.cf(b, 0, cy, BZ0 - IN), 11, 4.5 - IN, 0.5, { color = K.DarkAlu, rise = 0 })
	Kit.spot(b, shell, Vector3.new(0, cy - 0.1, BZ0 - 2.4), Vector3.new(0, 0, BZ0 - 3), 20, 120, 1.3, {
		head = Vector3.new(1.2, 1.2, 0.2),
	})
	-- (2026-12-14, the lead: "the first two doors at the bottom floor were blocked by objects or
	-- furniture". The mailboxes hung across 1B's doorway and the bench stood across 1A's: both
	-- doors are at z -14.1..-9.9. Both moved up the lobby's side walls, past the doors, LZ0..LZ1.)
	local LZ0, LZ1 = -9.2, -4.4
	local mx = CORE - IW
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "mailboxwall": the same block is a bank of twenty
	-- boxes, each with its door, lock, blank card and slot, in a frame. Neighborhood/RoomLooks'.
	-- Kept old: a block with three lines across it.)
	local boxesAt = Kit.cf(b, mx - 0.6, FLOOR0 + 4.25, (LZ0 + LZ1) / 2, -math.pi / 2)
	local boxes = Color3.fromRGB(150, 146, 120)
	if not RoomLooks.mailboxes(inner, boxesAt, LZ1 - LZ0, 4.5, 0.6, 4, 5, boxes) then
		Kit.box(b, inner, mx - 0.6, mx, FLOOR0 + 2, FLOOR0 + 6.5, LZ0, LZ1, boxes, M.Metal, {
			Name = "Mailboxes",
		})
		for i = 1, 3 do
			Kit.dbox(
				b,
				inner,
				mx - 0.64,
				mx - 0.6,
				FLOOR0 + 2 + i * 1.12,
				FLOOR0 + 2.06 + i * 1.12,
				LZ0 + 0.1,
				LZ1 - 0.1,
				C.Black,
				M.Metal
			)
		end
	end
	-- (The bench: shorter and shallower than it was, 1.4 deep, so the way to the stairs behind it
	-- stays wide.)
	-- ("lobbybench": four planks on two leg frames, a stretcher between, where the block stood and
	-- as high. RoomLooks'; kept old, a block.)
	local benchAt = Kit.cf(b, -5.9, FLOOR0, (LZ0 + LZ1 - 1.2) / 2, -math.pi / 2)
	if not RoomLooks.bench(inner, benchAt, LZ1 - 1.2 - LZ0, 1.4, 1.6, C.DarkWood) then
		Kit.box(b, inner, -6.6, -5.2, FLOOR0, FLOOR0 + 1.6, LZ0, LZ1 - 1.2, C.DarkWood, M.Wood, { Name = "Bench" })
	end
	Kit.room(b, "lobby", 0, { Kit.cf(b, -5.9, FLOOR0 + 1.6, (LZ0 + LZ1 - 1.2) / 2, -math.pi / 2) })

	-- Outside light: two lamp posts by the walk, two floods washing the front, a wall pack
	-- over the fire exit, one at each end wall.
	for _, x in { -11, 11 } do
		Kit.lampPost(b, grounds, x, FE + 3, 13, Vector3.new(0, 0, 1), 40, 1.6)
	end
	for _, x in { BX0 - 2, BX1 + 2 } do
		Kit.spot(b, grounds, Vector3.new(x, 0.8, BZ0 - 3), Vector3.new(x * 0.4, 30, BZ0), 70, 45, 1.0, {
			head = Vector3.new(1.4, 1.0, 0.5),
		})
		Parts.part(grounds, Vector3.new(1.6, 0.8, 1.2), Kit.cf(b, x, 0.4, BZ0 - 3), C.Lamp, M.Metal, {
			Name = "FloodBase",
		})
		OutLooks.floodBase(grounds, Kit.cf(b, x, 0, BZ0 - 3), 1.6, 1.2, 0.8) -- (a pad, bolts, its conduit)
	end
	Kit.wallPack(b, shell, Vector3.new(3.5, FLOOR0 + 8.6, BZ1 + IN + 0.4), Vector3.new(0, 0, 1), 26, 1.3)
	Kit.wallPack(b, shell, Vector3.new(BX0 - IN - 0.4, FLOOR0 + 9, 2), Vector3.new(-1, 0, 0), 30, 1.2)
	Kit.wallPack(b, shell, Vector3.new(BX1 + IN + 0.4, FLOOR0 + 9, 2), Vector3.new(1, 0, 0), 30, 1.2)
	-- A dumpster out the back; bushes along the front (somewhere to hide): planted under the
	-- windows, then stood clear (Parts.standClear) of the walls and their sills, the landing, the
	-- walk, the floods and the lamp posts, on the plot or the verge in front of it.
	local green = Color3.fromRGB(46, 84, 62)
	-- (OutLooks' "lotdumpster": lids, ribs, fork pockets, its back to the wall. Kept old, a box.)
	if not OutLooks.dumpster(grounds, Kit.cf(b, 15, 0, BZ1 + IN + 1.8), 6, 2.8, 4.2, green, true) then
		Kit.box(b, grounds, 12, 18, 0, 4.2, BZ1 + IN + 0.4, BZ1 + IN + 3.2, green, M.Metal, { Name = "Dumpster" })
	end
	local keep: { Parts.Solid } = {
		{ x0 = BX0 - IN - 0.5, x1 = BX1 + IN + 0.5, z0 = BZ0 - IN - 0.5, z1 = BZ1 + IN + 0.5 },
		{ x0 = -6, x1 = 6, z0 = BZ0 - 4.3, z1 = BZ0 },
		{ x0 = -2.5, x1 = 2.5, z0 = roadEdge, z1 = BZ0 - 4, gap = 0 },
	}
	for _, sx in { -1, 1 } do
		local fx, lx = sx * (BX1 + 2), sx * 11
		table.insert(keep, { x0 = fx - 0.8, x1 = fx + 0.8, z0 = BZ0 - 3.6, z1 = BZ0 - 2.4 })
		table.insert(keep, { x0 = lx - 0.3, x1 = lx + 0.3, z0 = FE + 2.7, z1 = FE + 3.3 })
	end
	local verge: Parts.Solid = { x0 = -W / 2, x1 = W / 2, z0 = math.min(roadEdge, FE - 4), z1 = D / 2 }
	for _, x in { -24, -15, 15, 24 } do
		local ok, bush = pcall(Nature.bush, grounds, Kit.pos(b, x, 0, BZ0 - 2.6), rng, true)
		if ok then
			Parts.standClear(bush, b.frame, keep, verge)
		end
	end

	house.front = Kit.facing(b, 0, 0.6, BZ0 - 5, 0, BZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	return Kit.finish(b)
end

return Apartments
