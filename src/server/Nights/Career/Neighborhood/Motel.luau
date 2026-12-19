-- ModuleScript → Server.Nights.Career.Neighborhood.Motel
-- The motel (kind "Motel", tier 1): a classic two-storey roadside motel. 2026-12-18, the
-- owner: "maybe another place which is like a motel, two floors". Its name, MOONPINE MOTEL, is
-- made up for this town. Written as Neighborhood/Apartments is, on LandmarkKit, on a plot of
-- 94 × 64 at the least with a road along its front.
--
-- THE SWITCH is Layout.MOTEL (no plot for it); Motel.ON = false builds nothing.
--
--   • The rooms: a row of six, two storeys, twelve rooms (101..106, 201..206), each with its
--     own door and window straight onto the walk (below) or the balcony (above): a bed, a
--     nightstand, a dresser with the television, an air conditioner under the window, a
--     picture; a dressing place at the back with the basin, and the bathroom (a tub, a
--     toilet). Some doors are locked. A guest in some rooms (Career/Residents: a room is its
--     guest's own, as an apartment is its tenant's).
--   • The balcony along the upper rooms, on posts, with a railing; an outdoor stair at each
--     end, up to a landing (real steps: players and the people of the town climb them).
--   • The office, one storey at the right: a glass front, the counter with its register (a
--     `Till`: Career/Holdup works on the night manager, who stands behind it: `posts`), the key
--     rack, seats; behind a locked door the back room with the safe. The office is open: it
--     and the lot, the walk and the balcony are anybody's. A room is not.
--   • The alcove between the office and the rooms: an ice machine, a vending machine, a
--     bench. The lot: parking bays in front of the rooms, a small pool with loungers and an
--     umbrella, and the sign by the road with VACANCY in neon.
--   • One camera (over the counter), no guards.
-- Built to come apart (Career/Demolish): each room's walls its own, the floors and the roof
-- in slabs no longer than 12 studs, every fitting its own Model.
-- Plot frame (LandmarkKit): local -Z faces the street. No state is kept between builds.

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local ShopLooks = require(script.Parent.ShopLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local PropLooks = require(script.Parent.PropLooks)
local L = require(script.Parent.LodgingLooks)

local Motel = {}

-- (false: `build` builds nothing and answers nil; Landmarks warns and goes on)
Motel.ON = true
Motel.KIND = "Motel"
Motel.SIZE = Vector2.new(94, 64) -- the least plot: across, deep

local M = Parts.M
local C = Parts.C
local K = Kit.C
local T = PropLooks.tools
local at, dark = T.at, T.dark
local trim, rod = T.trim, T.rod
local V3 = Vector3.new
local rgb = Color3.fromRGB
local SMOOTH = M.SmoothPlastic

local FLOOR0 = 0.6 -- the ground floor above the ground
local STOREY = 11 -- floor to floor
local SLAB = 0.6
local WALL_H = STOREY - SLAB
local ROOMS = 6 -- a storey
local ROOM_W = 11
local RX0 = -44 -- the row's left wall
local RX1 = RX0 + ROOMS * ROOM_W
local ZF, ZP, ZB = 10, 22, 28 -- the rooms' front wall, the bathroom's wall, the back wall
local WALK_Z = 5 -- the walk and the balcony: from here to the front wall
local BATH_W = 7 -- the bathroom, from the room's left wall
local STAIR_LEN, STAIR_Z = 16, 0.5 -- a flight: along x, from STAIR_Z to WALK_Z
local STEPS = 14
local LAND = 4 -- a landing, past each end of the row
local OX0, OX1, OZ0, OZ1 = 27, 43, -26, -6 -- the office's outside walls' centre lines
local OPART = -13 -- the office in front of this wall, its back room behind
local AZ1 = 6 -- the alcove: from the office's back wall to here
local IN = 0.4
local IW = 0.25

local STUCCO = rgb(226, 214, 190)
local INNER = rgb(232, 226, 212)
local TEAL = rgb(48, 118, 122)
local WHITE = rgb(238, 236, 228)
local ROOF = rgb(86, 66, 58)
local WOOD = rgb(120, 84, 58)
local RAIL = rgb(236, 232, 222)
local NEON_RED = rgb(255, 70, 80)
local NEON_BLUE = rgb(110, 200, 255)
local WARM = rgb(255, 214, 150)

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function floorY(k: number): number
	return FLOOR0 + STOREY * k
end

-- A square post from y0 to y1 at local (x, z), with its trim.
local function post(b: Kit.B, x: number, z: number, y0: number, y1: number, d: number, color: Color3)
	Kit.box(b, b.shell, x - d / 2, x + d / 2, y0, y1, z - d / 2, z + d / 2, color, M.Metal, { Name = "Post" })
	if y0 < 1 then -- (a foot and a cap on the ground's posts only: the balcony's are plain)
		OutLooks.postTrim(b.shell, Kit.cf(b, x, y0, z), y1 - y0, d, color)
	end
end

-- The lot: the paving, the bays, the pool, the sign, the lamps. --------------------------------------
local function lot(b: Kit.B, XL: number, XR: number, FE: number, BE: number, roadEdge: number, cache: L.Cache)
	local grounds = b.grounds
	Kit.paint(b, XL + 1, FE + 1, XR - 1, BE - 1, M.Concrete)
	Kit.slab(b, grounds, XL, XR, FE, WALK_Z, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	Kit.slab(b, grounds, XL, RX0 - LAND, WALK_Z, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	Kit.slab(b, grounds, RX1 + LAND, XR, AZ1, BE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Lot" })
	if roadEdge < FE - 0.5 then
		Kit.slab(b, grounds, XL + 2, XR - 2, roadEdge, FE, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Apron" })
	end
	-- The walk along the rooms, in lengths; a pad at the foot of each flight.
	local xs = L.cuts(RX0 - LAND, RX1 + LAND, 16)
	for i = 1, #xs - 1 do
		Kit.slab(b, grounds, xs[i], xs[i + 1], WALK_Z, ZF - IN, 0.5, 1.5, K.Paving, M.Concrete, nil, { Name = "Walk" })
	end
	for _, x in { RX0 + STAIR_LEN, RX1 - STAIR_LEN - 4 } do
		Kit.slab(b, grounds, x, x + 4, STAIR_Z, WALK_Z, 0.5, 1.5, K.Paving, M.Concrete, nil, { Name = "Walk" })
	end
	-- Bays in front of the rooms, between the flights: nose to the walk.
	local bx0, bx1 = RX0 + STAIR_LEN + 5, RX1 - STAIR_LEN - 5
	local n = math.floor((bx1 - bx0) / 9)
	local bw = (bx1 - bx0) / n
	for i = 0, n do
		local x = bx0 + i * bw
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, WALK_Z - 16, WALK_Z - 0.6, 0.2)
	end
	for i = 1, n do
		OutLooks.wheelStop(grounds, Kit.cf(b, bx0 + (i - 0.5) * bw, 0.2, WALK_Z - 1.6), 5)
	end
	-- Three more along the street edge, nose to the road (the way in is to their right).
	for _, x in { -17, -8, 1, 10 } do
		Kit.stripe(b, grounds, x - 0.15, x + 0.15, FE + 1.5, FE + 13, 0.2)
	end
	for _, x in { -12.5, -3.5, 5.5 } do
		OutLooks.wheelStop(grounds, Kit.cf(b, x, 0.2, FE + 2.6), 5)
	end
	-- The pool at the front left: a deck round it, loungers, an umbrella and its table.
	local px, pz, pw, pd = -36, -19, 14, 9
	local deck = rgb(196, 188, 170)
	Kit.slab(b, grounds, px - 11, px + 11, pz - 9, pz + 9, 0.9, 0.7, deck, M.Concrete, {
		{ x0 = px - pw / 2, x1 = px + pw / 2, z0 = pz - pd / 2, z1 = pz + pd / 2 },
	}, { Name = "PoolDeck" })
	L.pool(grounds, Kit.cf(b, px, 0.9, pz), pw, pd, rgb(206, 200, 186))
	for i, x in { px - 4.5, px, px + 4.5 } do
		local cloth = if i == 2 then rgb(236, 232, 220) else TEAL
		L.stamp(cache, "lounger" .. i % 2, "Lounger", grounds, Kit.cf(b, x, 0.9, pz + 6.6, math.pi), L.lounger(cloth))
	end
	L.piece("Umbrella", grounds, Kit.cf(b, px - 8.6, 0.9, pz - 5.4), L.umbrella(7, TEAL, WHITE))
	L.piece("PoolTable", grounds, Kit.cf(b, px - 8.6, 0.9, pz - 2.6), L.loungeTable(2.2))
	-- (a low fence along the deck's street side and its left: the railing's)
	L.railing(grounds, Kit.pos(b, px - 10.8, 0.9, pz - 8.8), Kit.pos(b, px + 10.8, 0.9, pz - 8.8), RAIL)
	L.railing(grounds, Kit.pos(b, px - 10.8, 0.9, pz - 8.8), Kit.pos(b, px - 10.8, 0.9, pz + 8.8), RAIL)
	-- The sign by the road, the lot's lamps, a dumpster round the left side.
	L.motelSign(grounds, Kit.cf(b, 19, 0.2, FE + 3.5), 26, "MOONPINE MOTEL", rgb(255, 196, 90))
	Kit.lampPost(b, grounds, -8, FE + 1, 16, V3(0, 0, 1), 44, 1.5, { angle = 120 })
	Kit.lampPost(b, grounds, XL + 1.5, 16, 14, V3(1, 0, 0), 30, 1.2, { angle = 110 })
	local green = rgb(46, 84, 62)
	if not OutLooks.dumpster(grounds, Kit.cf(b, XL + 3.2, 0.2, 22, math.pi / 2), 6, 3, 4.17, green, true) then
		Kit.box(b, grounds, XL + 1.7, XL + 4.7, 0.2, 4.4, 19, 25, green, M.Metal, { Name = "Dumpster" })
	end
end

-- A room: its walls, its floor above, what's in it. -------------------------------------------------
local function room(b: Kit.B, k: number, i: number, cache: L.Cache)
	local shell, inner = b.shell, b.interior
	local rng = b.rng
	local y = floorY(k)
	local ceil = y + WALL_H
	local x0 = RX0 + (i - 1) * ROOM_W
	local x1 = x0 + ROOM_W
	local num = tostring((k + 1) * 100 + i)
	local name = "room " .. num
	local locked = rng:NextNumber() < 0.6
	-- The front: the door and the window; the back: the bathroom's small window.
	Kit.wall(b, {
		a = V(x0, ZF),
		b = V(x1, ZF),
		y0 = y,
		h = WALL_H,
		floor = k,
		ext = true,
		out = -1,
		color = STUCCO,
		mat = M.Concrete,
		inColor = INNER,
		ops = {
			{
				c = x0 + 2.6,
				w = 3.6,
				kind = "door",
				label = "Room " .. num,
				key = if locked then Kit.KEY else nil,
				leaf = TEAL,
			},
			{ c = x0 + 7.6, w = 4.6, kind = "window" },
		},
	})
	Kit.wall(b, {
		a = V(x0, ZB),
		b = V(x1, ZB),
		y0 = y,
		h = WALL_H,
		floor = k,
		ext = true,
		out = 1,
		color = STUCCO,
		mat = M.Concrete,
		inColor = INNER,
		ops = { { c = x0 + 3.6, w = 2.4, kind = "window", bottom = 5, top = 7.4 } },
	})
	-- The wall to the next room (the row's two ends are outside walls: `row`).
	if i > 1 then
		Kit.wall(b, { a = V(x0, ZF), b = V(x0, ZB), y0 = y, h = WALL_H, floor = k, inset = IN, t = 0.8, color = INNER })
	end
	-- The bathroom's two walls: its door is off the dressing place.
	Kit.wall(b, { a = V(x0 + IN, ZP), b = V(x0 + BATH_W + IW, ZP), y0 = y, h = WALL_H, floor = k, color = INNER })
	Kit.wall(b, {
		a = V(x0 + BATH_W, ZP + IW),
		b = V(x0 + BATH_W, ZB - IN),
		y0 = y,
		h = WALL_H,
		floor = k,
		color = INNER,
		ops = { { c = ZP + 1.75, w = 2.6, kind = "door", label = "Bathroom", swing = -1, inside = -1 } },
	})
	-- The floor's finish: carpet, tiles in the bathroom.
	local carpet = if k == 0 then rgb(112, 78, 70) else rgb(70, 96, 104)
	Kit.dbox(b, inner, x0 + IN, x1 - IN, y, y + 0.04, ZF + IN, ZP - IW, carpet, M.Fabric)
	Kit.dbox(b, inner, x0 + BATH_W + IW, x1 - IN, y, y + 0.04, ZP - IW, ZB - IN, carpet, M.Fabric)
	Kit.dbox(b, inner, x0 + IN, x0 + BATH_W - IW, y, y + 0.04, ZP + IW, ZB - IN, rgb(206, 212, 214), M.Slate)

	-- The bedroom: the bed's head to the bathroom's wall, a nightstand, the dresser and the
	-- television along the right wall, the air conditioner under the window.
	local loot: { CFrame } = {}
	Kit.piece(b, inner, "bed", x0 + 4.3, y, ZP - IW - 3.5, 0, { w = 5 })
	Kit.add(loot, Kit.piece(b, inner, "nightstand", x0 + 7.9, y, ZP - IW - 0.85, 0).loot, 1)
	local dresser = Kit.piece(b, inner, "dresser", x1 - IN - 1.0, y, 15.5, math.pi / 2, { w = 5 })
	local top = y + 3.4
	if dresser.loot[1] then
		top = b.frame:PointToObjectSpace(dresser.loot[1].Position).Y
	end
	L.stamp(cache, "tv", "Television", inner, Kit.cf(b, x1 - IN - 0.9, top, 14.9, math.pi / 2), L.tv(3.0))
	table.insert(loot, Kit.cf(b, x1 - IN - 1.0, top, 17.3, math.pi / 2))
	L.stamp(cache, "ac", "AirConditioner", inner, Kit.cf(b, x0 + 7.6, y, ZF + IN, math.pi), L.acUnit())
	local sky = if (i + k) % 2 == 0 then rgb(150, 190, 220) else rgb(232, 170, 120)
	L.stamp(
		cache,
		"picture" .. (i + k) % 2,
		"Picture",
		inner,
		Kit.cf(b, x0 + 4.3, y + 6.2, ZP - IW),
		L.picture(3.2, 2.2, WOOD, sky)
	)
	-- The dressing place: the basin and its mirror; a case by the dresser, where somebody's staying.
	Kit.piece(b, inner, "vanity", x1 - IN - 1.7, y, ZB - IN - 0.95, 0)
	if rng:NextNumber() < 0.6 then
		local col = Parts.pick(rng, { rgb(40, 60, 96), rgb(120, 40, 44), rgb(52, 56, 60), rgb(60, 96, 70) })
		L.piece("Suitcase", inner, Kit.cf(b, x1 - IN - 0.7, y, 19.3, math.pi / 2), L.suitcase(col))
		-- (what was in the case: on the floor beside it)
		table.insert(loot, Kit.cf(b, x1 - IN - 1.0, y, 20.9, rng:NextNumber(-0.4, 0.4)))
		Kit.mark(loot, "suitcase")
	end
	-- The bathroom.
	Kit.piece(b, inner, "tub", x0 + IN + 3.2, y, ZB - IN - 1.45, 0)
	Kit.piece(b, inner, "toilet", x0 + IN + 1.35, y, ZP + IW + 1.0, -math.pi / 2)

	local people = { Kit.facing(b, x0 + 5.2, y, 12.8, x0 + 5.2, 20) }
	local rec: any = Kit.room(b, name, k, loot, people)
	rec.unit = num -- (Career/Residents: a room is its guest's own)
	Kit.ceiling(b, inner, x0 + 5.6, ceil, 16, 15, { panel = V3(1.8, 0.15, 1.8), brightness = 0.9, color = WARM })
	Kit.lightRoom(b, { name = name, floor = k, x0 = x0, x1 = x1, z0 = ZF, z1 = ZB, y0 = y, y1 = ceil })
	Kit.inside(b, x0 + IN, x1 - IN, y, ceil, ZF + IN, ZB - IN, k, { Unit = num })
	Kit.corner(b, x1 - 1.6, y, ZP - 1.4)
	-- Outside: the room's number by the door, a lamp over it (no Light in it).
	local plate =
		Parts.deco(shell, V3(1.1, 0.6, 0.06), Kit.cf(b, x0 + 5.0, y + 5.6, ZF - IN - 0.03), rgb(30, 34, 40), SMOOTH, {
			Name = "RoomNumber",
		})
	L.lettering(plate, Enum.NormalId.Front, num, rgb(240, 226, 180))
	L.piece("DoorLamp", shell, Kit.cf(b, x0 + 0.7, y + 6.6, ZF - IN, math.pi), function(m, c)
		local body = trim(m, c, 0, 0, -0.12, 0.4, 0.5, 0.24, dark(TEAL, 0.3), M.Metal, "LampBack")
		rod(m, at(c, 0, -0.1, -0.34), 0.42, 0.5, "y", WARM, M.Neon, "LightBox")
		trim(m, c, 0, 0.2, -0.34, 0.56, 0.08, 0.56, dark(TEAL, 0.3), M.Metal, "LampCap")
		return body
	end)
end

-- The row: its foundation, floors, end walls, roof; the balcony, the posts, the stairs. ----------------
local function row(b: Kit.B, cache: L.Cache)
	local shell = b.shell
	Kit.box(b, shell, RX0 - IN, RX1 + IN, -0.8, FLOOR0 - 0.2, ZF - IN, ZB + IN, K.Concrete, M.Concrete, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	local zs = { ZF - IN, (ZF + ZB) / 2, ZB + IN }
	local F1, F2 = floorY(1), floorY(2)
	for i = 1, ROOMS do
		local x0 = RX0 + (i - 1) * ROOM_W - (if i == 1 then IN else 0)
		local x1 = RX0 + i * ROOM_W + (if i == ROOMS then IN else 0)
		for j = 1, 2 do
			Kit.box(
				b,
				shell,
				x0,
				x1,
				FLOOR0 - 0.2,
				FLOOR0,
				zs[j],
				zs[j + 1],
				rgb(150, 144, 132),
				M.Concrete,
				{ Name = "Floor" }
			)
			Kit.box(
				b,
				shell,
				x0,
				x1,
				F1 - SLAB,
				F1,
				zs[j],
				zs[j + 1],
				rgb(170, 164, 152),
				M.Concrete,
				{ Name = "Slab" }
			)
			Kit.box(b, shell, x0, x1, F2 - SLAB, F2, zs[j], zs[j + 1], ROOF, M.Slate, { Name = "Roof" })
		end
		-- The balcony's deck, and the roof over it.
		local bx0, bx1 = RX0 + (i - 1) * ROOM_W, RX0 + i * ROOM_W
		Kit.box(
			b,
			shell,
			bx0,
			bx1,
			F1 - SLAB,
			F1,
			WALK_Z,
			ZF - IN,
			rgb(170, 164, 152),
			M.Concrete,
			{ Name = "Balcony" }
		)
		Kit.box(b, shell, x0, x1, F2 - SLAB, F2, WALK_Z - 0.8, ZF - IN, ROOF, M.Slate, { Name = "Roof" })
		Kit.dbox(
			b,
			shell,
			x0,
			x1,
			F2 - SLAB - 0.5,
			F2 + 0.3,
			WALK_Z - 1.0,
			WALK_Z - 0.8,
			WHITE,
			SMOOTH,
			{ Name = "Fascia" }
		)
		Kit.dbox(b, shell, x0, x1, F1 - SLAB - 0.3, F1 + 0.1, WALK_Z - 0.2, WALK_Z, WHITE, SMOOTH, { Name = "Fascia" })
		Kit.dbox(b, shell, x0, x1, F2 - 0.4, F2 + 0.5, ZB + IN, ZB + IN + 0.2, WHITE, SMOOTH, { Name = "Fascia" })
	end
	-- The end walls, a storey each.
	for k = 0, 1 do
		for _, x in { RX0, RX1 } do
			Kit.wall(b, {
				a = V(x, ZF),
				b = V(x, ZB),
				y0 = floorY(k),
				h = WALL_H,
				floor = k,
				ext = true,
				out = if x == RX0 then -1 else 1,
				color = STUCCO,
				mat = M.Concrete,
				inColor = INNER,
			})
		end
		for i = 1, ROOMS do
			room(b, k, i, cache)
		end
	end
	-- The posts along the balcony's edge, in two lengths; the railing between them.
	for i = 0, ROOMS do
		local x = RX0 + i * ROOM_W
		post(b, x, WALK_Z + 0.3, 0.5, F1 - SLAB, 0.5, WHITE)
		post(b, x, WALK_Z + 0.3, F1, F2 - SLAB, 0.4, WHITE)
	end
	L.railing(shell, Kit.pos(b, RX0, F1, WALK_Z + 0.3), Kit.pos(b, RX1, F1, WALK_Z + 0.3), RAIL)

	-- The stairs: a flight at each end up to a landing past the row's end.
	local stairColor = rgb(160, 156, 148)
	for _, s in { -1, 1 } do
		local xe = if s < 0 then RX0 else RX1 -- the row's end
		local lx0, lx1 = math.min(xe, xe + s * LAND), math.max(xe, xe + s * LAND)
		Kit.box(b, shell, lx0, lx1, F1 - SLAB, F1, STAIR_Z, ZF, rgb(170, 164, 152), M.Concrete, { Name = "Landing" })
		local rect = {
			x0 = math.min(xe, xe - s * STAIR_LEN),
			x1 = math.max(xe, xe - s * STAIR_LEN),
			z0 = STAIR_Z,
			z1 = WALK_Z,
		}
		Kit.stairs(b, shell, rect, 0.5, F1, if s < 0 then "-x" else "+x", STEPS, stairColor, M.Concrete)
		-- The landing's posts and its rails (open where the flight and the balcony meet it).
		local ox = xe + s * (LAND - 0.3)
		for _, z in { STAIR_Z + 0.3, ZF - 0.3 } do
			post(b, ox, z, 0.2, F1 - SLAB, 0.5, WHITE)
		end
		local ex = xe + s * (LAND - 0.2)
		L.railing(shell, Kit.pos(b, ex, F1, STAIR_Z + 0.2), Kit.pos(b, ex, F1, ZF - 0.2), RAIL)
		L.railing(shell, Kit.pos(b, xe, F1, STAIR_Z + 0.2), Kit.pos(b, ex, F1, STAIR_Z + 0.2), RAIL)
		L.railing(shell, Kit.pos(b, xe + s * IN, F1, ZF - 0.2), Kit.pos(b, ex, F1, ZF - 0.2), RAIL)
		-- The flight's handrails, on posts off the steps.
		local foot, head = xe - s * STAIR_LEN, xe
		for _, z in { STAIR_Z + 0.2, WALK_Z - 0.2 } do
			local a, c = Kit.pos(b, foot, 0.5 + 3.4, z), Kit.pos(b, head, F1 + 3.4, z)
			if not RoomLooks.handrail(shell, a, c, 0.26, RAIL) then
				Parts.beam(shell, a, c, 0.26, 0.26, RAIL, M.Metal, { Name = "Handrail", CanCollide = false })
			end
			for j = 0, 4 do
				local f = (j + 0.5) / 5
				local px = foot + (head - foot) * f
				local base = 0.5 + (F1 - 0.5) * f
				Kit.dbox(b, shell, px - 0.1, px + 0.1, base - 0.4, base + 3.4, z - 0.1, z + 0.1, RAIL, M.Metal, {
					Name = "RailPost",
				})
			end
		end
	end
	-- The walk's lamps under the balcony, the balcony's under the roof (one real light each end).
	for _, x in { RX0 + 18, RX1 - 18 } do
		Kit.spot(b, shell, V3(x, F1 - SLAB - 0.06, 7.4), V3(x, 0, 6.5), 30, 130, 1.0, {
			head = V3(1.6, 1.0, 0.12),
			color = WARM,
			headColor = WARM,
		})
		Kit.spot(b, shell, V3(x, F2 - SLAB - 0.06, 7.4), V3(x, F1, 6.5), 30, 130, 0.9, {
			head = V3(1.6, 1.0, 0.12),
			color = WARM,
			headColor = WARM,
		})
	end
end

-- The office and the alcove. ------------------------------------------------------------------------
local function office(b: Kit.B, cache: L.Cache): { CFrame }
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local y = FLOOR0
	local ceil = y + WALL_H
	Kit.box(
		b,
		shell,
		OX0 - IN,
		OX1 + IN,
		-0.8,
		y - 0.2,
		OZ0 - IN,
		AZ1 + IN,
		K.Concrete,
		M.Concrete,
		{ Name = "Footing" }
	)
	Kit.box(b, shell, OX0 - IN, OX1 + IN, y - 0.2, y, OZ0 - IN, OZ1 + IN, K.Lino, SMOOTH, { Name = "Floor" })
	Kit.box(b, shell, OX0 - IN, OX1 + IN, y - 0.2, y, OZ1 + IN, AZ1 + IN, K.Paving, M.Concrete, { Name = "Floor" })
	Kit.slab(b, grounds, OX0 - 4, OX1 + IN, OZ0 - 4, OZ0 - IN, 0.5, 1.5, K.Paving, M.Concrete, nil, { Name = "Walk" })
	Kit.slab(b, grounds, OX0 - 4, OX0 - IN, OZ0 - IN, AZ1 + IN, 0.5, 1.5, K.Paving, M.Concrete, nil, { Name = "Walk" })
	Kit.shell(b, (OX0 + OX1) / 2, (OZ0 + OZ1) / 2, OX1 - OX0, OZ1 - OZ0, y, WALL_H, 0, STUCCO, M.Concrete, INNER, {
		front = {
			{ c = 30.4, w = 4.2, kind = "door", style = "glass", doorKind = "Front", label = "Office" },
			{ c = 35.6, w = 5, kind = "store", top = 8.4 },
			{ c = 40.2, w = 3.6, kind = "store", top = 8.4 },
		},
		left = { { c = -20, w = 6, kind = "window" } },
		right = { { c = -20, w = 5, kind = "window" }, { c = -9.5, w = 2.4, kind = "window", bottom = 5, top = 7.4 } },
		back = {
			{
				c = 40,
				w = 3.6,
				kind = "door",
				doorKind = "Back",
				key = Kit.KEY,
				label = "Back door",
				leaf = rgb(110, 114, 118),
				leafMaterial = M.Metal,
			},
		},
	})
	Kit.wall(b, {
		a = V(OX0, OPART),
		b = V(OX1, OPART),
		y0 = y,
		h = WALL_H,
		floor = 0,
		inset = IN,
		color = INNER,
		ops = { { c = 29.6, w = 3.4, kind = "door", label = "Staff only", key = Kit.KEY, swing = 1, inside = 1 } },
	})
	-- The roof over the office and the alcove, in slabs; a parapet band, the OFFICE sign.
	local roofY = y + WALL_H + SLAB
	for _, z in { { OZ0 - IN - 3.4, OZ0 + 7 }, { OZ0 + 7, OZ1 + IN }, { OZ1 + IN, AZ1 + IN } } do
		Kit.box(b, shell, OX0 - IN - 0.6, OX1 + IN, roofY - SLAB, roofY, z[1], z[2], ROOF, M.Slate, { Name = "Roof" })
	end
	Kit.dbox(
		b,
		shell,
		OX0 - IN - 0.6,
		OX1 + IN,
		roofY - SLAB - 0.4,
		roofY + 0.4,
		OZ0 - IN - 3.6,
		OZ0 - IN - 3.4,
		WHITE,
		SMOOTH,
		{
			Name = "Fascia",
		}
	)
	for _, x in { OX0 + 0.4, OX1 - 0.4 } do
		post(b, x, OZ0 - IN - 3.0, 0.5, roofY - SLAB, 0.5, WHITE)
	end
	post(b, OX0 - 0.4, AZ1, 0.5, roofY - SLAB, 0.5, WHITE)
	L.sign(shell, Kit.cf(b, 35, roofY + 1.2, OZ0 - IN - 3.3), 9, 2.0, "OFFICE", {
		color = WHITE,
		tube = NEON_RED,
		ground = dark(TEAL, 0.45),
		t = 0.4,
	})
	L.sign(shell, Kit.cf(b, 40.2, y + 5.6, OZ0 + IN + 0.3), 3.0, 1.1, "OPEN", {
		color = NEON_BLUE,
		tube = NEON_BLUE,
		t = 0.16,
	})
	Kit.spot(b, shell, V3(32, roofY - SLAB - 0.06, OZ0 - 2.2), V3(32, 0, OZ0 - 3), 24, 130, 1.0, {
		head = V3(1.6, 1.0, 0.12),
		color = WARM,
		headColor = WARM,
	})

	-- The front office: the counter and its register, the key rack, seats, a rack of leaflets.
	local loot: { CFrame } = {}
	local look = { color = WOOD, material = M.Wood, top = rgb(60, 56, 54), topMaterial = SMOOTH, inlay = C.Steel }
	local cz = -18.4
	if not ShopLooks.counter(inner, Kit.cf(b, 37, y, cz), 11, 1.9, 3.6, look) then
		Kit.box(b, inner, 31.5, 42.5, y, y + 3.6, cz - 0.95, cz + 0.95, WOOD, M.Wood, { Name = "Counter" })
	end
	local tillCf = Kit.cf(b, 36, y + 3.6, cz + 0.1, math.pi)
	if Kit.real then
		table.insert(loot, tillCf)
		Kit.mark(loot, "register")
	else
		Kit.store("CashRegister", inner, tillCf, V3(1.8, 1.4, 1.6))
	end
	table.insert(loot, Kit.cf(b, 33.2, y + 3.6, cz, 0.3))
	table.insert(loot, Kit.cf(b, 40.6, y + 3.6, cz, -0.2))
	L.piece("DeskBell", inner, Kit.cf(b, 38.4, y + 3.6, cz - 0.4), function(m, c)
		local body = rod(m, at(c, 0, 0.04, 0), 0.5, 0.08, "y", L.INK, SMOOTH, "BellBase")
		rod(m, at(c, 0, 0.16, 0), 0.4, 0.18, "y", L.BRASS, M.Metal, "Bell")
		rod(m, at(c, 0, 0.3, 0), 0.08, 0.12, "y", L.BRASS, M.Metal, "BellButton")
		return body
	end)
	L.piece("KeyRack", inner, Kit.cf(b, 37.6, y + 3.6, OPART - IW), L.keyRack(6, 3.4, WOOD))
	LandmarkLooks.seats(inner, Kit.cf(b, OX0 + IN + 0.9, y, -19.4, -math.pi / 2), 5.4, TEAL)
	if
		not LandmarkLooks.planter(
			inner,
			Kit.cf(b, OX0 + IN + 1.1, y, -15.2),
			{ pot = rgb(150, 96, 70), leaf = rgb(52, 104, 60) }
		)
	then
		Kit.column(b, inner, OX0 + IN + 1.1, y, -15.2, 1.8, 1.4, rgb(120, 84, 60), M.Slate)
	end
	L.piece("Leaflets", inner, Kit.cf(b, OX1 - IN, y + 3.2, -23.4, math.pi / 2), function(m, c)
		local body = trim(m, c, 0, 1.4, -0.12, 3.0, 2.8, 0.2, WOOD, M.Wood, "LeafletRack")
		local r = Parts.own(c)
		for tier = 0, 2 do
			trim(m, c, 0, 0.5 + tier * 0.9, -0.3, 2.8, 0.06, 0.2, dark(WOOD, 0.2), M.Wood, "Ledge")
			for col = 0, 4 do
				local hue = Color3.fromHSV(r:NextNumber(), 0.45, 0.85)
				trim(m, c, -1.1 + col * 0.55, 0.86 + tier * 0.9, -0.26, 0.4, 0.64, 0.04, hue, SMOOTH, "Leaflet")
			end
		end
		return body
	end)
	L.stamp(
		cache,
		"picture0",
		"Picture",
		inner,
		Kit.cf(b, OX0 + IN, y + 6.4, -19.4, -math.pi / 2),
		L.picture(3.2, 2.2, WOOD, rgb(150, 190, 220))
	)
	if not RoomLooks.mat(inner, Kit.cf(b, 30.4, y, OZ0 + 2), 3.6, 2.4, rgb(44, 46, 50)) then
		Kit.dbox(b, inner, 28.6, 32.2, y, y + 0.04, OZ0 + 0.8, OZ0 + 3.2, rgb(44, 46, 50), M.Fabric)
	end
	local posts = { Kit.facing(b, 37, y, cz + 2.4, 37, OZ0) }
	Kit.room(b, "motel office", 0, loot, posts).unit = "core"
	Kit.ceiling(b, inner, 35, ceil, -19.5, 22, { panel = V3(3.6, 0.15, 1.4), brightness = 1.1, color = WARM })
	Kit.lightRoom(b, {
		name = "motel office",
		floor = 0,
		x0 = OX0,
		x1 = OX1,
		z0 = OZ0,
		z1 = OPART,
		y0 = y,
		y1 = ceil,
		on = true,
		plate = false,
	})
	Kit.inside(b, OX0 + IN, OX1 - IN, y, ceil, OZ0 + IN, OPART - IW, 0, { Unit = "core" })
	Kit.camera(b, V3(OX1 - IN - 1.0, y + 9.2, OZ0 + 1.2), V3(OX1 - 8, y, cz), V3(-1, 0, 0))

	-- The back room: the desk, the safe, a cabinet, spare linen.
	local back: { CFrame } = {}
	Kit.add(back, Kit.piece(b, inner, "desk", 34.6, y, OZ1 - IN - 1.9, 0).loot, 2)
	if #back > 0 then
		Kit.mark(back, "desk", #back)
	end
	if Kit.real then
		Kit.safe(b, inner, OX0 + IN + 1.2, y, OZ1 - IN - 1.6, -math.pi / 2, 0.7)
	end
	LandmarkLooks.cabinet(inner, Kit.cf(b, 36, y, OPART + IW + 0.8, math.pi), 4, 1.5, 3.2, WOOD, { top = C.Steel })
	Kit.add(back, Kit.piece(b, inner, "boxes", 38.6, y, OZ1 - IN - 1.4, 0).loot, 1)
	Kit.room(b, "motel back room", 0, back).unit = "staff"
	Kit.ceiling(
		b,
		inner,
		34,
		ceil,
		(OPART + OZ1) / 2,
		14,
		{ panel = V3(2.4, 0.15, 1.0), brightness = 0.9, color = K.Cold }
	)
	Kit.lightRoom(
		b,
		{ name = "motel back room", floor = 0, x0 = OX0, x1 = OX1, z0 = OPART, z1 = OZ1, y0 = y, y1 = ceil }
	)
	Kit.inside(b, OX0 + IN, OX1 - IN, y, ceil, OPART + IW, OZ1 - IN, 0, { Unit = "staff" })
	Kit.corner(b, OX1 - 1.6, y, OZ1 - 1.6)
	Kit.corner(b, OX1 - 1.6, y, OPART - 1.6)

	-- The alcove behind the office, open to the lot: its two walls, the machines, a bench.
	Kit.wall(b, {
		a = V(OX1, OZ1),
		b = V(OX1, AZ1),
		y0 = y,
		h = WALL_H,
		floor = 0,
		ext = true,
		out = 1,
		color = STUCCO,
		mat = M.Concrete,
		inColor = STUCCO,
	})
	Kit.wall(b, {
		a = V(OX0, AZ1),
		b = V(OX1, AZ1),
		y0 = y,
		h = WALL_H,
		floor = 0,
		ext = true,
		out = 1,
		color = STUCCO,
		mat = M.Concrete,
		inColor = STUCCO,
	})
	L.piece("IceMachine", grounds, Kit.cf(b, OX1 - IN - 1.5, y, -3.2, math.pi / 2), L.iceMachine())
	for i, col in { rgb(190, 52, 48) } do
		local z = 0.8 + (i - 1) * 3.2
		local vcf = Kit.cf(b, OX1 - IN - 1.35, y, z, math.pi / 2)
		if
			not LandmarkLooks.vending(
				grounds,
				vcf,
				2.8,
				2.5,
				6.2,
				{ color = rgb(52, 54, 60), accent = col, glow = K.Cold }
			)
		then
			Kit.box(
				b,
				grounds,
				OX1 - IN - 2.6,
				OX1 - IN - 0.1,
				y,
				y + 6.2,
				z - 1.4,
				z + 1.4,
				col,
				M.Metal,
				{ Name = "Vending" }
			)
		end
	end
	if not RoomLooks.bench(grounds, Kit.cf(b, 33.5, y, AZ1 - IN - 0.9), 5, 1.4, 1.6, C.DarkWood) then
		Kit.box(b, grounds, 31, 36, y, y + 1.6, AZ1 - 2, AZ1 - 0.6, C.DarkWood, M.Wood, { Name = "Bench" })
	end
	if not Parts.breakable(Parts.store("TrashCan", grounds, Kit.cf(b, 29.2, y, AZ1 - IN - 1.0), 2.6), "Bin") then
		local can = Parts.model("TrashCan", grounds)
		Kit.column(b, can, 29.2, y, AZ1 - IN - 1.0, 2.6, 1.3, rgb(36, 38, 42), M.Metal)
		Parts.breakable(can, "Bin")
	end
	L.sign(shell, Kit.cf(b, OX0 - IN - 0.7, roofY - 0.9, (OZ1 + AZ1) / 2, math.pi / 2), 8, 1.3, "ICE · VENDING", {
		color = WHITE,
		tube = NEON_BLUE,
		ground = dark(TEAL, 0.45),
		t = 0.3,
	})
	Kit.wallPack(b, shell, V3(OX1 - IN - 0.4, y + 8.6, 0), V3(-1, 0, 0), 20, 1.0, K.Cold)
	return posts
end

function Motel.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Motel.ON then
		return nil
	end
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Motel",
		name = "the motel",
		kind = Motel.KIND,
		tier = 1,
		floors = 2,
		seed = 6203,
		trim = WHITE,
	})
	local house = b.house
	-- (the plot's frame: its left edge at x = -50, its back edge at z = 32, whatever its size)
	b.frame = plot.cf * CFrame.new(-W / 2 + 50, 0, D / 2 - 32)
	local FE, BE = 32 - D, 32
	local XL, XR = -50, -50 + W
	local curbL = b.frame:PointToObjectSpace(house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, FE - 30, FE)
	local cache: L.Cache = {}

	lot(b, XL, XR, FE, BE, roadEdge, cache)
	row(b, cache)
	house.posts = office(b, cache)
	L.panels(b.shell, { "Wall" }, 16)

	house.front = Kit.facing(b, 36.4, 0.5, OZ0 - 2.6, 36.4, OZ0)
	house.leash = { center = plot.cf.Position, radius = math.sqrt((W / 2) ^ 2 + (D / 2) ^ 2) + 2 }
	local F1 = floorY(1)
	-- (places to stand and look, for a test or a picture: `night career motel "go <name>"`)
	house.views = {
		front = Kit.facing(b, -8, 5, FE - 18, -8, ZF),
		lot = Kit.facing(b, 20, 2, -24, -20, ZF),
		pool = Kit.facing(b, -24, 0.9, -8, -36, -19),
		sign = Kit.facing(b, 4, 3, FE - 10, 19, FE + 3.5),
		office = Kit.facing(b, 36.4, 0.5, OZ0 - 7, 36.4, OZ0),
		inside = Kit.facing(b, 36.4, FLOOR0, OZ0 + 2.4, 43, -18),
		counter = Kit.facing(b, 41, FLOOR0, -21.5, 42, -18),
		backroom = Kit.facing(b, 36, FLOOR0, OPART + 2.2, 44, OZ1),
		alcove = Kit.facing(b, OX0 - 3, 0.5, 0, OX1, 0),
		walk = Kit.facing(b, RX0 + 20, 0.5, 7.5, RX1, 7.5),
		room = Kit.facing(b, RX0 + 12 + 2.6, FLOOR0, ZF + 2.2, RX0 + 12 + 8, 18),
		bath = Kit.facing(b, RX0 + 12 + 4.9, FLOOR0, ZP - 2, RX0 + 12 + 3, ZB),
		stairs = Kit.facing(b, RX0 + STAIR_LEN + 2, 0.5, 2.75, RX0, 2.75),
		landing = Kit.facing(b, RX0 - 2, F1, 4, RX0 + 10, 7.5),
		balcony = Kit.facing(b, RX0 + 3, F1, 7.5, RX1, 7.5),
		upper = Kit.facing(b, RX0 + 24 + 2.6, F1, ZF + 2.2, RX0 + 24 + 8, 18),
		back = Kit.facing(b, -8, 3, BE + 14, -8, ZB),
		side = Kit.facing(b, XL - 10, 4, -6, RX0, 8),
	}
	return Kit.finish(b)
end

return Motel
