-- ModuleScript → Server.Nights.Career.Neighborhood.Houses
-- The town's houses, from six templates, each optionally mirrored and painted its own way:
--   • ranch (one storey, 44 × 30, optional detached garage), cottage (one storey, 32 × 24) and
--     farmhouse (two storeys, 36 × 28, stairs in the back hall): the plain "Home"s;
--   • bungalow (one storey, 28 × 22): the run-down "Hood" homes (spec.rundown: faded siding, a
--     sagging porch, a boarded window, a bare bulb);
--   • colonial (two storeys, 52 × 36, a stair hall, a locked study): the "Rich" homes, with
--     security cameras and flood lights on the corners and a safe;
--   • party (one storey, 56 × 34, a 34 × 34 great room opening onto a back deck under string
--     lights): the "Party" home, with its speakers, dance floor and 12–18 guest spots.
-- The farmhouse and the colonial can have a basement (spec.basement): stairs down from a hole in
-- the ground floor, two rooms ("basement ..."), a bare bulb in each.
--
-- A house is lit inside (warm ceiling lights in most rooms, a porch light; the glass of a lit
-- room glows warm from outside), furnished room by room (Furniture.furnish), and has real glass
-- in every window (tag "CareerWindow", attr Floor 0 = ground: Career/Handling breaks them and lets
-- you climb through) and hinged doors (Search.door, group "Career": some locked; attr Kind
-- Front | Back | Inner).
--
-- Frame: a house is built in `frame`, a world CFrame on the ground floor's surface at the
-- footprint's centre whose LookVector is the way the front faces (frame-local front = -Z). The
-- ground is FL studs below the floor (a foundation and porch steps make up the difference).
-- Floors: 0 = basement, 1 = ground, 2 = upstairs in the templates; the records the town hands out
-- (window / inside-box attr Floor, room.floor) count from the ground: -1 basement, 0, 1.
--
-- Basements: the neighborhood carves the terrain over `Houses.basementRect` (frame-local, sized
-- in whole 4-stud voxels; it snaps the frame so the box lands on the voxel grid). Terrain bulges
-- about 2 studs into a carved box, so the basement's concrete walls are BASE_WALL thick inside it.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Furniture = require(script.Parent.Furniture)
local PropLooks = require(script.Parent.PropLooks)
local OutLooks = require(script.Parent.OutLooks)
local Search = require(script.Parent.Parent.Parent.Parent.Search)
local RoomLights = require(script.Parent.Parent.RoomLights)

local Houses = {}

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

Houses.FL = 1.4 -- floor above the ground
local FL = Houses.FL
local GROUP = "Career" -- Search group (Search.reset("Career") shuts and relocks every door)
Houses.GROUP = GROUP
local OUT_T, IN_T = 0.4, 0.4 -- exterior wall: siding layer + drywall layer (0.8 in all)
local SILL = 0.9 -- an outside wall's line → the outer edge of its windows' sills
local INT_T = 0.5 -- interior walls
local UP_SLAB, CEIL_T = 0.6, 0.4 -- the upstairs floor's and the top ceiling's thickness
local LOCKED_TEXT = "Locked."
local BASE_Y = -8 -- a basement's floor (frame-local; its ceiling is the ground floor's underside)
local BASE_WALL = 2.4 -- basement walls, inside the carved box
local LIT_GLASS = Color3.fromRGB(222, 196, 150) -- a lit room's window from outside
local DIM_GLASS = Color3.fromRGB(198, 188, 140) -- a run-down house's yellowed bulb behind the glass

-- The houses' fronts have their trim (2026-12-14, the owner: "do quality checks all around the game
-- to ensure it looks good and not too blocky or simplistic"). A house's face was bare: a window
-- was a pane with a head and a sill, a door one slab, the porch a floor, a flat roof and two round
-- posts. With FACADE: casings down a window's sides and its sash's two bars over the glass (the
-- bars are the pane's own children and go when it's broken or cut out, Handling's "Broken");
-- shutters on some houses' front windows; two panels a door leaf and a frame round every doorway
-- and archway; square porch posts with a base and a cap under a beam, a fascia round the porch
-- roof; rake and eave boards on the roofs and a vent in each gable; corner boards; a belt board
-- at a two-storey house's upstairs floor; a cap and a flue on the chimney. All of it is trim
-- (Parts.deco: nothing collides with it, no ray stops on it), drawn with no roll of the house's
-- own dice (ctx.own has its own), so false is the houses exactly as they were.
local FACADE = true
-- The porch's railings (with FACADE): a top and a bottom rail between the posts and the wall and
-- along the front either side of the steps, balusters between. The two rails are solid (you go
-- up the steps, or over the rail: walk at it and the body climbs it like a ladder and drops on
-- the far side, about a second) but no ray stops on them (CanQuery off: a hand, a round and the
-- camera pass). false: an open porch, as it was.
local FACADE_RAILS = true
local DOOR_FRAME = Color3.fromRGB(226, 222, 212) -- an inside doorway's frame
local LAP = 0.04 -- a casing laps this far into its opening (its edge is never flush with the wall's end)

local OPEN = {
	window = { w = 5, bottom = 2.6, top = 7.6 },
	small = { w = 3, bottom = 4.6, top = 7.4 },
	door = { w = 4.2, bottom = 0, top = 7.6 },
	arch = { w = 4, bottom = 0, top = 8 },
}

type Op = {
	c: number,
	kind: string,
	w: number?,
	label: string?,
	locked: boolean?,
	board: boolean?,
	inside: number?, -- an inside wall's door: the side it guards (+1 / -1 along the wall's normal: +z, or +x)
}
type WallDef = { a: Vector2, b: Vector2, ext: boolean, ops: { Op }, floor: number }
type RoomDef = {
	name: string,
	kind: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	floor: number,
	add: { string }?,
}
type Rect = { x0: number, x1: number, z0: number, z1: number }
-- A flight of stairs over x0..x1 × z0..z1, rising toward `dir` (±1) along `axis` ("x" default).
type Flight = { x0: number, x1: number, z0: number, z1: number, dir: number, axis: string? }
type Template = {
	type: string,
	w: number,
	d: number,
	floors: number,
	walls: { WallDef },
	rooms: { RoomDef },
	stairs: Flight?, -- up (two storeys)
	down: Flight?, -- to the basement (when it's built)
	basement: { rect: Rect, walls: { WallDef }, rooms: { RoomDef } }?,
	deck: Rect?, -- a back deck at floor height (the party)
	party: string?, -- the room the party fills (its `name`)
	porch: number,
	rise: number,
	ridge: string,
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

local function W(a: Vector2, b: Vector2, ext: boolean, ops: { Op }?, floor: number?): WallDef
	return { a = a, b = b, ext = ext, ops = ops or {}, floor = floor or 1 }
end

local function R(name: string, kind: string, x0: number, x1: number, z0: number, z1: number, floor: number?): RoomDef
	return { name = name, kind = kind, x0 = x0, x1 = x1, z0 = z0, z1 = z1, floor = floor or 1 }
end

local function win(c: number): Op
	return { c = c, kind = "window" }
end

local function small(c: number): Op
	return { c = c, kind = "small" }
end

-- Templates (frame-local, front at -Z) ---------------------------------------------------------------

local TEMPLATES: { [string]: (spec: { [string]: any }) -> Template } = {}

function TEMPLATES.ranch(spec)
	local bed2 = spec.bed2 or "kidroom"
	return {
		type = "ranch house",
		w = 44,
		d = 30,
		floors = 1,
		porch = -1,
		rise = 6.5,
		ridge = "x",
		walls = {
			W(V(-22, -15), V(22, -15), true, {
				{ c = -16, kind = "window" },
				{ c = -8, kind = "window" },
				{ c = -1, kind = "door", label = "Front door" },
				{ c = 11, kind = "window" },
				{ c = 17, kind = "window" },
			}),
			W(V(-22, 15), V(22, 15), true, {
				{ c = -13, kind = "window" },
				{ c = 1, kind = "small" },
				{ c = 14, kind = "window" },
			}),
			W(V(-22, -15), V(-22, 15), true, { { c = -8, kind = "window" }, { c = 8, kind = "window" } }),
			W(V(22, -15), V(22, 15), true, {
				{ c = -9, kind = "door", label = "Side door" },
				{ c = 8, kind = "window" },
			}),
			W(V(-22, 2), V(22, 2), false, {
				{ c = -13, kind = "arch", w = 3.8 },
				{ c = 1, kind = "arch", w = 3.4 },
				{ c = 14, kind = "arch", w = 3.8 },
			}),
			W(V(4, -15), V(4, 2), false, { { c = -7, kind = "arch", w = 6.5 } }),
			W(V(-4, 2), V(-4, 15), false),
			W(V(6, 2), V(6, 15), false),
		},
		rooms = {
			R("living room", "living", -22, 4, -15, 2),
			R("kitchen", "kitchen", 4, 22, -15, 2),
			R("bedroom", "bedroom", -22, -4, 2, 15),
			R("bathroom", "bath", -4, 6, 2, 15),
			R(if bed2 == "office" then "study" else "kid's room", bed2, 6, 22, 2, 15),
		},
	}
end

function TEMPLATES.cottage(_spec)
	return {
		type = "cottage",
		w = 32,
		d = 24,
		floors = 1,
		porch = -2,
		rise = 7,
		ridge = "z",
		walls = {
			W(V(-16, -12), V(16, -12), true, {
				{ c = -10, kind = "window" },
				{ c = -2, kind = "door", label = "Front door" },
				{ c = 8, kind = "window" },
			}),
			W(V(-16, 12), V(16, 12), true, { { c = -8, kind = "window" }, { c = 10, kind = "small" } }),
			W(V(-16, -12), V(-16, 12), true, { { c = -5, kind = "window" }, { c = 7, kind = "window" } }),
			W(V(16, -12), V(16, 12), true, {
				{ c = -6, kind = "door", label = "Back door" },
				{ c = 7, kind = "small" },
			}),
			W(V(-16, 2), V(16, 2), false, { { c = -6, kind = "arch", w = 3.8 }, { c = 9, kind = "arch", w = 3.4 } }),
			W(V(4, 2), V(4, 12), false),
		},
		rooms = {
			R("front room", "great", -16, 16, -12, 2),
			R("bedroom", "bedroom", -16, 4, 2, 12),
			R("bathroom", "bath", 4, 16, 2, 12),
		},
	}
end

function TEMPLATES.farmhouse(_spec)
	return {
		type = "farmhouse",
		w = 36,
		d = 28,
		floors = 2,
		porch = -1,
		rise = 9,
		ridge = "x",
		stairs = { x0 = -15, x1 = 0.6, z0 = 9.4, z1 = 13.6, dir = 1 },
		-- Down from the living room's back corner, along the side wall (the top's by the front).
		down = { x0 = -15.4, x1 = -11.8, z0 = -9.4, z1 = 1.4, dir = -1, axis = "z" },
		basement = {
			rect = { x0 = -18, x1 = 18, z0 = -14, z1 = 14 },
			walls = { W(V(-2, -11.6), V(-2, 11.6), false, { { c = 6, kind = "arch", w = 4 } }, 0) },
			rooms = {
				R("basement storage", "storage", -15.6, -2, -11.6, 11.6, 0),
				R("basement den", "rec", -2, 15.6, -11.6, 11.6, 0),
			},
		},
		walls = {
			-- Ground floor.
			W(V(-18, -14), V(18, -14), true, {
				-- (Clear of the door: a window at -5 ran 0.6 into its frame.)
				{ c = -12.8, kind = "window" },
				{ c = -6.6, kind = "window" },
				{ c = -1, kind = "door", label = "Front door" },
				{ c = 12, kind = "window" },
			}),
			W(V(-18, 14), V(18, 14), true, {
				{ c = 6, kind = "door", label = "Back door" },
				{ c = 12.5, kind = "window" },
			}),
			W(V(-18, -14), V(-18, 14), true, { { c = -6, kind = "window" }, { c = 8.5, kind = "window" } }),
			W(V(18, -14), V(18, 14), true, { { c = -6, kind = "window" }, { c = 8, kind = "window" } }),
			W(V(-18, 4), V(18, 4), false, { { c = -4, kind = "arch", w = 4 }, { c = 9, kind = "arch", w = 4 } }),
			W(V(2, -14), V(2, 4), false, { { c = -5, kind = "arch", w = 6 } }),
			W(V(2, 4), V(2, 14), false, { { c = 6.8, kind = "arch", w = 3.6 } }),
			-- Upstairs.
			W(V(-18, -14), V(18, -14), true, {
				{ c = -12.8, kind = "window" },
				{ c = -6.6, kind = "window" },
				{ c = 5, kind = "window" },
				{ c = 12, kind = "window" },
			}, 2),
			W(V(-18, 14), V(18, 14), true, { { c = -8, kind = "window" }, { c = 12, kind = "small" } }, 2),
			W(V(-18, -14), V(-18, 14), true, { { c = -6, kind = "window" }, { c = 6, kind = "window" } }, 2),
			W(V(18, -14), V(18, 14), true, { { c = -6, kind = "window" }, { c = 8, kind = "small" } }, 2),
			W(V(-18, 2), V(18, 2), false, { { c = -6, kind = "arch", w = 3.8 }, { c = 3, kind = "arch", w = 3.6 } }, 2),
			W(V(0, -14), V(0, 2), false, nil, 2),
			W(V(6, 2), V(6, 14), false, { { c = 5, kind = "arch", w = 3.4 } }, 2),
		},
		rooms = {
			R("living room", "living", -18, 2, -14, 4),
			R("kitchen", "kitchen", 2, 18, -14, 4),
			R("hall", "hall", -18, 2, 4, 14),
			R("dining room", "dining", 2, 18, 4, 14),
			R("main bedroom", "bedroom", -18, 0, -14, 2, 2),
			R("back bedroom", "kidroom", 0, 18, -14, 2, 2),
			R("landing", "landing", -18, 6, 2, 14, 2),
			R("upstairs bathroom", "bath", 6, 18, 2, 14, 2),
		},
	}
end

-- The big house behind the wall: a foyer and a stair hall up the middle, the living room and the
-- (locked) study on one side, dining and kitchen on the other; four rooms and a sitting room up.
function TEMPLATES.colonial(spec)
	local study: RoomDef = R("study", "office", -26, -11, 3, 18)
	if spec.safeIn == "study" then
		study.add = { "safe" }
	end
	local storage: RoomDef = R("basement storage", "storage", -23.6, 23.6, -15.6, -2, 0)
	if spec.safeIn == "basement" then
		storage.add = { "safe" }
	end
	return {
		type = "colonial house",
		w = 52,
		d = 36,
		floors = 2,
		porch = 0,
		rise = 10,
		ridge = "x",
		stairs = { x0 = -7, x1 = 7.4, z0 = 13.4, z1 = 17.6, dir = 1 },
		-- Down from the stair hall, beside the stairs up (both start at the hall's far end).
		down = { x0 = -7.4, x1 = 3.4, z0 = 9.4, z1 = 13, dir = -1 },
		basement = {
			rect = { x0 = -26, x1 = 26, z0 = -18, z1 = 18 },
			walls = {
				W(V(-23.6, -2), V(23.6, -2), false, {
					{ c = -14, kind = "arch", w = 4 },
					{ c = 12, kind = "arch", w = 4 },
				}, 0),
			},
			rooms = { storage, R("basement rec room", "rec", -23.6, 23.6, -2, 15.6, 0) },
		},
		walls = {
			-- Ground floor.
			W(V(-26, -18), V(26, -18), true, {
				win(-21),
				win(-15),
				small(-5.5),
				{ c = 0, kind = "door", label = "Front door" },
				small(5.5),
				win(15),
				win(21),
			}),
			W(V(-26, 18), V(26, 18), true, {
				win(-21),
				win(-15),
				win(14),
				{ c = 21, kind = "door", label = "Back door" },
			}),
			W(V(-26, -18), V(-26, 18), true, { win(-12), win(-4), win(10) }),
			W(V(26, -18), V(26, 18), true, { win(-12), win(-4), win(9) }),
			W(V(-11, -18), V(-11, 18), false, { { c = -8, kind = "arch", w = 6 } }),
			W(V(11, -18), V(11, 18), false, { { c = -9, kind = "arch", w = 6 }, { c = 10, kind = "arch", w = 3.6 } }),
			W(V(-26, 3), V(-11, 3), false, {
				{ c = -18.5, kind = "door", label = "Study door", locked = spec.studyLocked == true, inside = 1 },
			}),
			W(V(11, 1), V(26, 1), false, { { c = 18.5, kind = "arch", w = 4 } }),
			W(V(-11, 4), V(11, 4), false, { { c = 0, kind = "arch", w = 8 } }),
			-- Upstairs.
			W(V(-26, -18), V(26, -18), true, { win(-21), win(-15), win(-4), win(4), win(15), win(21) }, 2),
			W(V(-26, 18), V(26, 18), true, { small(-18.5), win(15), win(21) }, 2),
			W(V(-26, -18), V(-26, 18), true, { win(-12), win(-4), small(10) }, 2),
			W(V(26, -18), V(26, 18), true, { win(-12), win(-4), win(9) }, 2),
			W(V(-11, -18), V(-11, 18), false, {
				{ c = -1, kind = "arch", w = 3.6 },
				{ c = 10, kind = "arch", w = 3.4 },
			}, 2),
			W(V(11, -18), V(11, 18), false, {
				{ c = -1, kind = "arch", w = 3.6 },
				{ c = 8, kind = "arch", w = 3.6 },
			}, 2),
			W(V(-26, 3), V(-11, 3), false, nil, 2),
			W(V(11, 1), V(26, 1), false, nil, 2),
			W(V(-11, -4), V(11, -4), false, { { c = 0, kind = "arch", w = 6 } }, 2),
		},
		rooms = {
			R("living room", "living", -26, -11, -18, 3),
			study,
			R("foyer", "foyer", -11, 11, -18, 4),
			R("hall", "hall", -11, 11, 4, 18),
			R("dining room", "dining", 11, 26, -18, 1),
			R("kitchen", "kitchen", 11, 26, 1, 18),
			R("main bedroom", "bedroom", -26, -11, -18, 3, 2),
			R("upstairs bathroom", "bath", -26, -11, 3, 18, 2),
			R("sitting room", "den", -11, 11, -18, -4, 2),
			R("landing", "landing", -11, 11, -4, 18, 2),
			R("guest bedroom", "bedroom", 11, 26, -18, 1, 2),
			R("back bedroom", "kidroom", 11, 26, 1, 18, 2),
		},
	}
end

-- The party house: one big great room (the dance floor) with two patio doors onto the deck, an
-- open kitchen through a wide arch, a bedroom and a bathroom behind it.
function TEMPLATES.party(_spec)
	return {
		type = "ranch house",
		w = 56,
		d = 34,
		floors = 1,
		porch = -6,
		rise = 7,
		ridge = "x",
		party = "living room",
		deck = { x0 = -28, x1 = 6, z0 = 17.4, z1 = 29 },
		walls = {
			W(V(-28, -17), V(28, -17), true, {
				win(-23),
				win(-15),
				{ c = -6, kind = "door", label = "Front door" },
				win(10),
				win(17),
				win(24),
			}),
			W(V(-28, 17), V(28, 17), true, {
				win(-24),
				{ c = -17, kind = "door", label = "Patio door" },
				win(-9.5),
				{ c = -2, kind = "door", label = "Patio door" },
				small(10),
				win(21),
			}),
			W(V(-28, -17), V(-28, 17), true, { win(-10), win(0), win(10) }),
			W(V(28, -17), V(28, 17), true, {
				{ c = -11, kind = "door", label = "Side door" },
				win(-3),
				win(9),
			}),
			W(V(6, -17), V(6, 17), false, { { c = -8.5, kind = "arch", w = 8 }, { c = 8, kind = "arch", w = 3.4 } }),
			W(V(6, 0), V(28, 0), false, { { c = 20, kind = "arch", w = 3.6 } }),
			W(V(14, 0), V(14, 17), false),
		},
		rooms = {
			R("living room", "partyroom", -28, 6, -17, 17),
			R("kitchen", "kitchen", 6, 28, -17, 0),
			R("bathroom", "bath", 6, 14, 0, 17),
			R("bedroom", "bedroom", 14, 28, 0, 17),
		},
	}
end

-- The small, tired house at the poor end of town.
function TEMPLATES.bungalow(_spec)
	return {
		type = "bungalow",
		w = 28,
		d = 22,
		floors = 1,
		porch = 1,
		rise = 5,
		ridge = "x",
		walls = {
			W(V(-14, -11), V(14, -11), true, { win(-8), { c = 1, kind = "door", label = "Front door" }, win(8) }),
			W(V(-14, 11), V(14, 11), true, { win(-8), small(8) }),
			W(V(-14, -11), V(-14, 11), true, { win(-5), { c = 6, kind = "small", board = true } }),
			W(V(14, -11), V(14, 11), true, { { c = -5, kind = "door", label = "Back door" }, win(6) }),
			W(V(-14, 1), V(14, 1), false, { { c = -6, kind = "arch", w = 3.6 }, { c = 7, kind = "arch", w = 3.4 } }),
			W(V(2, 1), V(2, 11), false),
		},
		rooms = {
			R("front room", "great", -14, 14, -11, 1),
			R("bedroom", "bedroom", -14, 2, 1, 11),
			R("bathroom", "bath", 2, 14, 1, 11),
		},
	}
end

local function mirrorFlight(s: Flight?)
	if s then
		s.x0, s.x1 = -s.x1, -s.x0
		if (s.axis or "x") == "x" then
			s.dir = -s.dir
		end
	end
end

local function mirrorWalls(walls: { WallDef })
	for _, wd in walls do
		wd.a = V(-wd.a.X, wd.a.Y)
		wd.b = V(-wd.b.X, wd.b.Y)
		if wd.a.Y == wd.b.Y then
			for _, o in wd.ops do
				o.c = -o.c
			end
		end
	end
end

local function mirrorRooms(rooms: { RoomDef })
	for _, r in rooms do
		r.x0, r.x1 = -r.x1, -r.x0
	end
end

-- Flip a template left ↔ right (x → -x).
local function mirror(t: Template): Template
	mirrorWalls(t.walls)
	mirrorRooms(t.rooms)
	mirrorFlight(t.stairs)
	mirrorFlight(t.down)
	local b = t.basement
	if b then
		b.rect.x0, b.rect.x1 = -b.rect.x1, -b.rect.x0
		mirrorWalls(b.walls)
		mirrorRooms(b.rooms)
	end
	local dk = t.deck
	if dk then
		dk.x0, dk.x1 = -dk.x1, -dk.x0
	end
	t.porch = -t.porch
	return t
end

-- Storey geometry: floor height and wall height.
local function floorY(_t: Template, floor: number): number
	if floor == 0 then
		return BASE_Y
	end
	return if floor == 1 then 0 else 10.6
end
local function wallH(t: Template, floor: number): number
	if floor == 0 then
		return -0.2 - BASE_Y
	end
	if t.floors == 1 then
		return 10.4
	end
	return if floor == 1 then 10.6 else 9.8
end
local function topY(t: Template): number
	return if t.floors == 1 then 10.4 else 20.4
end

-- Pieces --------------------------------------------------------------------------------------------

type Ctx = {
	frame: CFrame,
	t: Template,
	spec: { [string]: any },
	rng: Random,
	model: Model,
	shell: Instance,
	furniture: Instance,
	openings: { [number]: { Furniture.Opening } }, -- by floor
	house: { [string]: any },
	defs: { RoomDef }, -- every room, basement too
	lit: { [number]: boolean }, -- defs[i]'s light is on
	shutters: boolean, -- FACADE: its front windows have shutters
	rl: any, -- Career/RoomLights' record of this house (nil with its NIGHT_LIGHTS off)
}

-- Is the room at frame-local (x, z) on `floor` lit? (For a window's glow; nil: no room there.)
local function litAt(ctx: Ctx, floor: number, x: number, z: number): boolean?
	for i, r in ctx.defs do
		if r.floor == floor and x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then
			return ctx.lit[i]
		end
	end
	return nil
end

-- One slab of wall between along-coordinates s0..s1 and heights y0..y1 (frame-local).
local function wallPiece(
	ctx: Ctx,
	alongX: boolean,
	line: number,
	offset: number,
	thick: number,
	s0: number,
	s1: number,
	y0: number,
	y1: number,
	color: Color3,
	material: Enum.Material
)
	if s1 - s0 < 0.05 or y1 - y0 < 0.05 then
		return
	end
	local mid = (s0 + s1) / 2
	local size, pos
	if alongX then
		size = Vector3.new(s1 - s0, y1 - y0, thick)
		pos = Vector3.new(mid, (y0 + y1) / 2, line + offset)
	else
		size = Vector3.new(thick, y1 - y0, s1 - s0)
		pos = Vector3.new(line + offset, (y0 + y1) / 2, mid)
	end
	part(ctx.shell, size, ctx.frame * CFrame.new(pos), color, material, { Name = "Wall" })
end

local function localPoint(alongX: boolean, line: number, s: number, y: number, out: number): Vector3
	if alongX then
		return Vector3.new(s, y, line + out)
	end
	return Vector3.new(line + out, y, s)
end

-- Notes a piece of the house that stands on the ground (frame-local x0..x1 × z0..z1) on
-- `house.solids`: what the yard's bushes are kept clear of (Parts.standClear).
local function solid(ctx: Ctx, x0: number, x1: number, z0: number, z1: number)
	table.insert(ctx.house.solids, {
		x0 = math.min(x0, x1),
		x1 = math.max(x0, x1),
		z0 = math.min(z0, z1),
		z1 = math.max(z0, z1),
	})
end

-- A glass pane in an opening. `floorAttr` counts from the ground (0); `lit` = the room behind it
-- has its light on (the glass glows warm from the street).
local function window(
	ctx: Ctx,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	dims,
	floorAttr: number,
	lit: boolean?,
	gapL: number?, -- FACADE: the wall between this opening and the one before it / after it
	gapR: number?, -- along the wall (nil: none that side)
	shutters: boolean?
)
	local frame = ctx.frame
	if ctx.rl then
		lit = false -- (RoomLights' to say: it tints the glass with the room's light, as that goes on and off)
	end
	local w = s1 - s0
	local h = dims.top - dims.bottom
	local mid = (s0 + s1) / 2
	local center = localPoint(alongX, line, mid, y0 + dims.bottom + h / 2, 0)
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local glass = C.Glass
	if lit then
		glass = if ctx.spec.rundown then DIM_GLASS else LIT_GLASS
	end
	local pane =
		part(ctx.house.windowsFolder, Vector3.new(w, h, 0.2), frame * CFrame.new(center) * rot, glass, M.Glass, {
			Name = "Window",
			Transparency = if lit then 0.45 else 0.55,
			CastShadow = false,
		})
	CollectionService:AddTag(pane, "CareerWindow")
	pane:SetAttribute("HouseId", ctx.house.id)
	pane:SetAttribute("Floor", floorAttr)
	local inward = if alongX then Vector3.new(0, 0, -outward) else Vector3.new(-outward, 0, 0)
	pane:SetAttribute("Inward", frame:VectorToWorldSpace(inward))
	table.insert(ctx.house.windows, pane)
	-- Trim: an outside sill and a head; curtains in some.
	local trim = ctx.spec.trim or C.Trim
	local function at(s: number, y: number, out: number): CFrame
		return frame * CFrame.new(localPoint(alongX, line, s, y, out)) * rot
	end
	deco(ctx.shell, Vector3.new(w + 0.8, 0.3, 0.7), at(mid, y0 + dims.bottom - 0.15, outward * 0.55), trim, M.Wood)
	deco(ctx.shell, Vector3.new(w + 0.8, 0.45, 0.35), at(mid, y0 + dims.top + 0.22, outward * 0.5), trim, M.Wood)
	if FACADE then
		local cy = y0 + dims.bottom + h / 2
		-- Casings down both sides. Two windows side by side share one post: the first one's, as
		-- wide as the wall between them.
		-- (LAP into the opening: a casing's edge is never flush with the wall's end under it.)
		local side = 0.4
		local shared = side * 2 + 0.05
		if not (gapL and gapL < shared) then
			deco(
				ctx.shell,
				Vector3.new(side + LAP, h, 0.3),
				at(s0 - side / 2 + LAP / 2, cy, outward * 0.5),
				trim,
				M.Wood,
				{ Name = "Casing" }
			)
		end
		local between = gapR ~= nil and gapR < shared
		deco(
			ctx.shell,
			Vector3.new(if between then gapR :: number + LAP * 2 else side + LAP, h, 0.3),
			at(if between then s1 + (gapR :: number) / 2 else s1 + side / 2 - LAP / 2, cy, outward * 0.5),
			trim,
			M.Wood,
			{ Name = "Casing" }
		)
		-- The sash: a meeting rail across the glass, and an upright in a full window. The pane's
		-- own children: gone with the glass (Handling marks a pane "Broken" when it's broken or
		-- cut out, and clears the mark when it's whole again in the morning).
		local bars = { deco(pane, Vector3.new(w, 0.2, 0.3), at(mid, cy, 0), trim, M.Wood, { Name = "Sash" }) }
		if w > 3.5 then
			table.insert(bars, deco(pane, Vector3.new(0.14, h, 0.28), at(mid, cy, 0), trim, M.Wood, { Name = "Sash" }))
		end
		pane:GetAttributeChangedSignal("Broken"):Connect(function()
			local gone = pane:GetAttribute("Broken") == true
			for _, bar in bars do
				bar.Transparency = if gone then 1 else 0
			end
		end)
		-- Shutters flat on the siding either side (buildWall says which walls: a front wall whose
		-- windows all have the room).
		if shutters then
			local color = (ctx.spec.door or Color3.fromRGB(64, 78, 70)):Lerp(Color3.new(), 0.25)
			for _, s in { s0 - side - 0.6, s1 + side + 0.6 } do
				deco(ctx.shell, Vector3.new(1.05, h + 0.2, 0.14), at(s, cy, outward * 0.47), color, M.WoodPlanks, {
					Name = "Shutter",
				})
			end
		end
	end
	if ctx.rng:NextNumber() < 0.3 then
		local cloth = ctx.spec.curtain or Color3.fromRGB(190, 170, 140)
		for _, s in { s0 - 0.3, s1 + 0.3 } do
			deco(
				ctx.shell,
				Vector3.new(1.3, h + 1.2, 0.12),
				at(s, y0 + dims.bottom + h / 2 + 0.3, -outward * 0.6),
				cloth,
				M.Fabric
			)
		end
	end
end

-- A boarded-up window (run-down houses): plywood over the hole outside, no glass.
local function boarded(
	ctx: Ctx,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	dims
)
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local mid = (s0 + s1) / 2
	local h = dims.top - dims.bottom
	local cf = ctx.frame * CFrame.new(localPoint(alongX, line, mid, y0 + dims.bottom + h / 2, outward * 0.55)) * rot
	part(ctx.shell, Vector3.new(s1 - s0 + 1, h + 1, 0.25), cf * CFrame.Angles(0, 0, math.rad(2)), C.Plywood, M.Wood, {
		Name = "Plywood",
	})
end

local function door(
	ctx: Ctx,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	op: Op,
	ext: boolean,
	gapL: number?, -- FACADE: as window()'s
	gapR: number?
)
	local frame = ctx.frame
	local dims = OPEN.door
	local along = if alongX then Vector3.xAxis else Vector3.zAxis
	local inward = if alongX then Vector3.new(0, 0, -outward) else Vector3.new(-outward, 0, 0)
	-- Hinge at the end that makes a positive swing open inward.
	local dv = Vector3.new(along.Z, 0, -along.X)
	local hingeAtStart = dv:Dot(inward) > 0
	local hs = if hingeAtStart then s0 + 0.05 else s1 - 0.05
	local leafW = (s1 - s0) - 0.2
	local leafH = dims.top - 0.1
	local mid = (s0 + s1) / 2
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local front = op.label == "Front door"
	local kind = if front then "Front" elseif ext then "Back" else "Inner"
	local m = Parts.model(kind .. "Door", ctx.house.doorsFolder)
	local leaf = part(
		m,
		Vector3.new(leafW, leafH, 0.3),
		frame * CFrame.new(localPoint(alongX, line, mid, y0 + leafH / 2 + 0.02, 0)) * rot,
		if ext then ctx.spec.door or Color3.fromRGB(120, 60, 52) else Parts.jitter(ctx.rng, C.PaleWood, 0.1),
		M.Wood,
		{ Name = "Leaf" }
	)
	m.PrimaryPart = leaf
	local knobS = if hingeAtStart then s1 - 0.5 else s0 + 0.5
	for _, side in { -1, 1 } do
		local ball = deco(
			m,
			Vector3.new(0.35, 0.35, 0.35),
			frame * CFrame.new(localPoint(alongX, line, knobS, y0 + 3.4, side * 0.25)),
			C.Steel,
			M.Metal
		)
		ball.Shape = Enum.PartType.Ball
	end
	if ext then
		-- Head trim outside.
		deco(
			ctx.shell,
			Vector3.new((s1 - s0) + 0.9, 0.5, 0.35),
			frame * CFrame.new(localPoint(alongX, line, mid, y0 + dims.top + 0.25, outward * 0.5)) * rot,
			ctx.spec.trim or C.Trim,
			M.Wood
		)
	end
	if FACADE then
		-- Two panels a leaf, through it and proud of both its faces: a shade darker on a pale
		-- door, lighter on a dark one (a dark panel on a dark door doesn't read at night). (In the
		-- door's model: they swing with it, Motion.hinge.)
		local _, _, value = leaf.Color:ToHSV()
		local shade = if value < 0.45
			then leaf.Color:Lerp(Color3.new(1, 1, 1), 0.16)
			else leaf.Color:Lerp(Color3.new(), 0.22)
		for _, band in { { 0.55, 3.0 }, { 3.8, leafH - 0.55 } } do
			deco(
				m,
				Vector3.new(leafW - 1.1, band[2] - band[1], 0.42),
				frame * CFrame.new(localPoint(alongX, line, mid, y0 + 0.02 + (band[1] + band[2]) / 2, 0)) * rot,
				shade,
				M.Wood,
				{ Name = "Panel" }
			)
		end
		if front then
			-- A front door's brass: a kick plate and a letter slot, on its outside face.
			local brass = Color3.fromRGB(176, 146, 84)
			for _, e in { { leafW - 0.5, 0.6, 0.36 }, { 1.1, 0.24, 3.4 } } do
				deco(
					m,
					Vector3.new(e[1], e[2], 0.06),
					frame * CFrame.new(localPoint(alongX, line, mid, y0 + e[3], outward * 0.2)) * rot,
					brass,
					M.Metal,
					{ Name = "Brass" }
				)
			end
		end
		-- Its frame: outside, casings under the head trim (a window hard by on the left has the
		-- post between them); inside, a frame through the wall, proud of both its faces.
		local function post(s: number, wide: number, deep: number, out: number, color: Color3)
			deco(
				ctx.shell,
				Vector3.new(wide, dims.top, deep),
				frame * CFrame.new(localPoint(alongX, line, s, y0 + dims.top / 2, out)) * rot,
				color,
				M.Wood,
				{ Name = "Casing" }
			)
		end
		if ext then
			local side = 0.45
			local trim = ctx.spec.trim or C.Trim
			if not (gapL and gapL < side + 0.45) then
				post(s0 - side / 2 + LAP / 2, side + LAP, 0.3, outward * 0.5, trim)
			end
			if gapR and gapR < side + 0.45 then
				post(s1 + gapR / 2, gapR + LAP * 2, 0.3, outward * 0.5, trim)
			else
				post(s1 + side / 2 - LAP / 2, side + LAP, 0.3, outward * 0.5, trim)
			end
		else
			local wide = 0.3
			post(s0 - wide / 2 + LAP, wide, INT_T + 0.14, 0, DOOR_FRAME)
			post(s1 + wide / 2 - LAP, wide, INT_T + 0.14, 0, DOOR_FRAME)
			deco(
				ctx.shell,
				Vector3.new((s1 - s0) + (wide - LAP) * 2, wide, INT_T + 0.14),
				frame * CFrame.new(localPoint(alongX, line, mid, y0 + dims.top + wide / 2 - LAP, 0)) * rot,
				DOOR_FRAME,
				M.Wood,
				{ Name = "Casing" }
			)
		end
	end
	local hinge = frame * CFrame.new(localPoint(alongX, line, hs, y0, 0))
	local locked = op.locked
	if locked == nil then
		locked = if front then ctx.spec.frontLocked else ctx.spec.backLocked
	end
	-- The side it guards (Search.door's `inside`: it opens from there with no key): the house,
	-- for an outside door; for an inside one the room its `inside` names (the study).
	local guards: Vector3? = nil
	if ext then
		guards = inward
	elseif op.inside then
		guards = if alongX then Vector3.new(0, 0, op.inside) else Vector3.new(op.inside, 0, 0)
	end
	RoomLights.door(ctx.rl, hinge.Position, leafW, leaf.Position)
	local state = Search.door(m, hinge, {
		group = GROUP,
		label = op.label or "Door",
		angle = 95,
		key = if locked then "Key_CareerHouse" else nil,
		lockedText = LOCKED_TEXT,
		noise = 14,
		inside = if guards then frame:VectorToWorldSpace(guards) else nil,
	})
	m:SetAttribute("HouseId", ctx.house.id)
	m:SetAttribute("Kind", kind)
	table.insert(ctx.house.doors, m)
	table.insert(ctx.house.doorStates, state)
	if front or not ext then
		return
	end
	-- A step (or two) down to the yard outside a back door (a deck needs none).
	local dk = ctx.t.deck
	local onDeck = dk ~= nil and alongX and outward > 0 and mid > dk.x0 and mid < dk.x1
	if not onDeck then
		local w = (s1 - s0) + 1.4
		local function step(depth: number, y1: number, out: number)
			local size = if alongX then Vector3.new(w, y1 + FL, depth) else Vector3.new(depth, y1 + FL, w)
			part(
				ctx.shell,
				size,
				frame * CFrame.new(localPoint(alongX, line, mid, (y1 - FL) / 2, out)),
				C.Concrete,
				M.Concrete
			)
		end
		step(2.4, -0.05, outward * (OUT_T + 1.2))
		step(1.3, -FL / 2, outward * (OUT_T + 2.4 + 0.65))
		local far = line + outward * (OUT_T + 2.4 + 1.3)
		if alongX then
			solid(ctx, mid - w / 2, mid + w / 2, line, far)
		else
			solid(ctx, line, far, mid - w / 2, mid + w / 2)
		end
	end
	if ctx.rng:NextNumber() < 0.6 then
		local lamp = deco(
			ctx.shell,
			Vector3.new(0.5, 0.8, 0.4),
			frame
				* CFrame.new(
					localPoint(alongX, line, hs + (if hingeAtStart then -1.6 else 1.6), y0 + 6.4, outward * 0.6)
				),
			C.Bulb,
			M.Neon
		)
		Parts.pointLight(lamp, 12, 1, C.Warm, true)
		-- (OutLooks' "lantern": its -Z out from this wall, whichever way the wall runs)
		local turn = if alongX
			then (if outward > 0 then math.pi else 0)
			else (if outward > 0 then -math.pi / 2 else math.pi / 2)
		local lw, ld = if alongX then 0.5 else 0.4, if alongX then 0.4 else 0.5
		OutLooks.lantern(ctx.shell, lamp.CFrame * CFrame.Angles(0, turn, 0), lw, 0.8, ld, 0.3)
	end
end

local function buildWall(ctx: Ctx, wd: WallDef)
	local t = ctx.t
	local alongX = math.abs(wd.a.Y - wd.b.Y) < 1e-3
	local line = if alongX then wd.a.Y else wd.a.X
	local s0 = if alongX then math.min(wd.a.X, wd.b.X) else math.min(wd.a.Y, wd.b.Y)
	local s1 = if alongX then math.max(wd.a.X, wd.b.X) else math.max(wd.a.Y, wd.b.Y)
	local y0 = floorY(t, wd.floor)
	local h = wallH(t, wd.floor)
	local outward = if line > 0 then 1 else -1
	local siding, sideMat = ctx.spec.siding, ctx.spec.sidingMaterial or M.WoodPlanks
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "basement": a basement's inner wall is painted block,
	-- not a smooth grey sheet)
	local block = wd.floor == 0 and PropLooks.on("basement")
	local paint = if block
		then Color3.fromRGB(176, 172, 162)
		elseif wd.floor == 0 then Color3.fromRGB(150, 148, 140)
		else ctx.spec.paint
	local ops = table.clone(wd.ops)
	table.sort(ops, function(a, b)
		return a.c < b.c
	end)
	-- Side walls' siding runs on over the corners (so it meets the front's and back's); inside
	-- walls stop at the outside walls' drywall.
	if wd.ext and not alongX then
		s0 -= OUT_T
		s1 += OUT_T
	elseif not wd.ext then
		local half = (if alongX then t.w else t.d) / 2 - IN_T
		s0 = math.max(s0, -half)
		s1 = math.min(s1, half)
	end
	-- The drywall and inside walls stop under the slab over them (the upstairs floor, the top
	-- ceiling: it covers their line), or their tops show in its top; only the siding runs on up.
	local cap = h - (if wd.floor == 0 then 0 elseif wd.floor == t.floors then CEIL_T else UP_SLAB)
	local function piece(a0: number, a1: number, ya: number, yb: number)
		local under = yb <= cap + 1e-3
		if wd.ext then
			wallPiece(ctx, alongX, line, outward * OUT_T / 2, OUT_T, a0, a1, y0 + ya, y0 + yb, siding, sideMat)
			-- (The drywall stays inside the corner.)
			local i0, i1 = a0, a1
			if not alongX then
				i0 = math.max(a0, s0 + OUT_T + IN_T)
				i1 = math.min(a1, s1 - OUT_T - IN_T)
			end
			if under then
				local o = -outward * IN_T / 2
				wallPiece(ctx, alongX, line, o, IN_T, i0, i1, y0 + ya, y0 + yb, paint, M.SmoothPlastic)
			end
		elseif under then
			wallPiece(
				ctx,
				alongX,
				line,
				0,
				INT_T,
				a0,
				a1,
				y0 + ya,
				y0 + yb,
				paint,
				if block then M.Brick else M.SmoothPlastic
			)
		end
	end
	-- Horizontal bands split at every opening's sill and head: within a band, the wall is the
	-- runs between the openings that cover it (far fewer parts than per-opening pieces).
	local list = ctx.openings[wd.floor]
	local cuts = { 0, h }
	if cap > 0 and cap < h - 1e-3 then
		table.insert(cuts, cap)
	end
	local spans = {}
	-- (FACADE: the wall either side of an opening, to the next one or the wall's end.)
	local function edges(op: Op): (number, number)
		local w = op.w or OPEN[op.kind].w
		return op.c - w / 2, op.c + w / 2
	end
	-- Shutters (ctx.shutters: this house has them) on a front wall only when every window in it
	-- has SHUT clear each side (half the wall to the next opening, or all of it to the wall's
	-- end) and none would sit behind the porch lamp: all of a wall's windows, or none.
	local shut = false
	if FACADE and ctx.shutters and wd.ext and alongX and outward < 0 then
		local SHUT = 1.65
		local lamp = ctx.t.porch + 3.3
		local n = 0
		shut = true
		for i, op in ops do
			if op.kind ~= "window" or (op.board and ctx.spec.rundown) then
				continue
			end
			n += 1
			local a0, a1 = edges(op)
			local left = if ops[i - 1] then (a0 - select(2, edges(ops[i - 1]))) / 2 else a0 - s0
			local right = if ops[i + 1] then ((edges(ops[i + 1])) - a1) / 2 else s1 - a1
			local byLamp = wd.floor == 1 and a1 + SHUT > lamp - 0.4 and a0 - SHUT < lamp + 0.4
			if left < SHUT or right < SHUT or byLamp then
				shut = false
				break
			end
		end
		shut = shut and n > 0
	end
	for i, op in ops do
		local dims = OPEN[op.kind]
		local w = op.w or dims.w
		local a0, a1 = op.c - w / 2, op.c + w / 2
		local gapL, gapR = a0 - s0, s1 - a1
		if ops[i - 1] then
			local _, before = edges(ops[i - 1])
			gapL = a0 - before
		end
		if ops[i + 1] then
			gapR = (edges(ops[i + 1])) - a1
		end
		table.insert(spans, { a0 = a0, a1 = a1, y0 = dims.bottom, y1 = math.min(dims.top, h) })
		for _, y in { dims.bottom, dims.top } do
			if y > 0 and y < h and not table.find(cuts, y) then
				table.insert(cuts, y)
			end
		end
		table.insert(list, {
			axis = if alongX then "z" else "x",
			c = line,
			a0 = a0,
			a1 = a1,
			kind = op.kind,
			bottom = dims.bottom,
		})
		if op.kind == "window" or op.kind == "small" then
			if op.board and ctx.spec.rundown then
				boarded(ctx, alongX, line, outward, a0, a1, y0, dims)
			else
				local probe = localPoint(alongX, line, op.c, 0, -outward * 1.5)
				local lit = litAt(ctx, wd.floor, probe.X, probe.Z)
				local shutters = shut and op.kind == "window"
				window(ctx, alongX, line, outward, a0, a1, y0, dims, wd.floor - 1, lit, gapL, gapR, shutters)
			end
		elseif op.kind == "door" then
			door(ctx, alongX, line, outward, a0, a1, y0, op, wd.ext, gapL, gapR)
		elseif FACADE and op.kind == "arch" and not wd.ext then
			-- An inside archway's frame: through the wall, proud of both its faces.
			local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
			local top = math.min(dims.top, h)
			local wide = 0.28
			for _, s in { a0 - wide / 2 + LAP, a1 + wide / 2 - LAP } do
				deco(
					ctx.shell,
					Vector3.new(wide, top, INT_T + 0.14),
					ctx.frame * CFrame.new(localPoint(alongX, line, s, y0 + top / 2, 0)) * rot,
					DOOR_FRAME,
					M.Wood,
					{ Name = "Casing" }
				)
			end
			if top < h - 0.3 then
				deco(
					ctx.shell,
					Vector3.new(w + (wide - LAP) * 2, wide, INT_T + 0.14),
					ctx.frame * CFrame.new(localPoint(alongX, line, op.c, y0 + top + wide / 2 - LAP, 0)) * rot,
					DOOR_FRAME,
					M.Wood,
					{ Name = "Casing" }
				)
			end
		end
	end
	table.sort(cuts)
	for i = 1, #cuts - 1 do
		local ya, yb = cuts[i], cuts[i + 1]
		local cursor = s0
		for _, sp in spans do
			if sp.y0 <= ya + 1e-3 and sp.y1 >= yb - 1e-3 then
				piece(cursor, sp.a0, ya, yb)
				cursor = sp.a1
			end
		end
		piece(cursor, s1, ya, yb)
	end
end

-- A horizontal slab over frame-local x0..x1 × z0..z1, top at y, `thick` deep, minus `hole`.
local function slab(
	ctx: Ctx,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y: number,
	thick: number,
	color: Color3,
	material: Enum.Material,
	hole: Rect?
)
	local function rect(a0: number, a1: number, b0: number, b1: number)
		if a1 - a0 > 0.05 and b1 - b0 > 0.05 then
			part(
				ctx.shell,
				Vector3.new(a1 - a0, thick, b1 - b0),
				ctx.frame * CFrame.new((a0 + a1) / 2, y - thick / 2, (b0 + b1) / 2),
				color,
				material,
				{ Name = "Slab" }
			)
		end
	end
	if not hole then
		rect(x0, x1, z0, z1)
		return
	end
	local h = hole :: Rect
	rect(x0, x1, z0, h.z0) -- in front of the hole (full width)
	rect(x0, x1, h.z1, z1) -- behind it
	rect(x0, h.x0, h.z0, h.z1) -- either side
	rect(h.x1, x1, h.z0, h.z1)
end

-- A flight's steps: `n` solid blocks from yBase, the i-th topping out at yBase + i × rise, rising
-- toward s.dir along its axis.
local function flight(ctx: Ctx, s: Flight, yBase: number, yTop: number, n: number, color: Color3)
	local axisX = (s.axis or "x") == "x"
	local lo, hi = if axisX then s.x0 else s.z0, if axisX then s.x1 else s.z1
	local rise = (yTop - yBase) / n
	local run = (hi - lo) / n
	for i = 1, n do
		local a = if s.dir > 0 then lo + (i - 1) * run else hi - i * run
		local hgt = rise * i
		local size, pos
		if axisX then
			size = Vector3.new(run, hgt, s.z1 - s.z0)
			pos = Vector3.new(a + run / 2, yBase + hgt / 2, (s.z0 + s.z1) / 2)
		else
			size = Vector3.new(s.x1 - s.x0, hgt, run)
			pos = Vector3.new((s.x0 + s.x1) / 2, yBase + hgt / 2, a + run / 2)
		end
		part(ctx.shell, size, ctx.frame * CFrame.new(pos), color, M.WoodPlanks, { Name = "Step" })
	end
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "stairs": nosings, risers and closed-in sides on the
	-- blocks, which stay what is walked on. Nothing of it collides.)
	PropLooks.flight(ctx.shell, ctx.frame, s, yBase, yTop, n, color)
end

-- Floor kept clear round a flight: the flight itself, plus 3.5 studs off its top end (`top`) or
-- its bottom end, where you step on or off.
local function flightRects(s: Flight, top: boolean): { Furniture.Rect }
	local out: { Furniture.Rect } = { { x0 = s.x0 - 0.4, x1 = s.x1 + 0.4, z0 = s.z0 - 0.4, z1 = s.z1 + 0.4 } }
	local axisX = (s.axis or "x") == "x"
	local atMax = (s.dir > 0) == top -- the end we keep clear is at the axis's high side
	local sgn = if atMax then 1 else -1
	if axisX then
		local e = if atMax then s.x1 else s.x0
		table.insert(out, {
			x0 = math.min(e, e + sgn * 3.5),
			x1 = math.max(e, e + sgn * 3.5),
			z0 = s.z0 - 0.6,
			z1 = s.z1 + 0.4,
		})
	else
		local e = if atMax then s.z1 else s.z0
		table.insert(out, {
			x0 = s.x0 - 0.6,
			x1 = s.x1 + 0.6,
			z0 = math.min(e, e + sgn * 3.5),
			z1 = math.max(e, e + sgn * 3.5),
		})
	end
	return out
end

-- Rails round a stairwell hole at floor height y: both long sides and the end you can't walk on
-- from (the end away from the flight's top).
local function holeRails(ctx: Ctx, s: Flight, y: number)
	local wood = Parts.jitter(ctx.rng, C.Wood, 0.15)
	local axisX = (s.axis or "x") == "x"
	local h = { x0 = s.x0 - 0.2, x1 = s.x1 + 0.2, z0 = s.z0 - 0.2, z1 = s.z1 + 0.2 }
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "stairs": balustrades on the lines the planks stood
	-- on, a newel at the two corners and at each end you walk in past. Kept old: the planks below.)
	do
		-- (u along the flight, v across it: the hole's two long sides and its closed end)
		local u0, u1 = if axisX then h.x0 else h.z0, if axisX then h.x1 else h.z1
		local v0, v1 = (if axisX then h.z0 else h.x0) - 0.15, (if axisX then h.z1 else h.x1) + 0.15
		local closed = if s.dir > 0 then u0 - 0.15 else u1 + 0.15
		local open = if s.dir > 0 then u1 - 0.18 else u0 + 0.18
		local function baluster(ua: number, va: number, ub: number, vb: number, pa: boolean, pb: boolean): Model?
			if axisX then
				return PropLooks.rail(ctx.shell, ctx.frame, ua, va, ub, vb, y, wood, pa, pb)
			end
			return PropLooks.rail(ctx.shell, ctx.frame, va, ua, vb, ub, y, wood, pa, pb)
		end
		if baluster(open, v0, closed, v0, true, false) then
			baluster(closed, v0, closed, v1, true, true)
			baluster(closed, v1, open, v1, false, true)
			return
		end
	end
	local function rail(x0: number, x1: number, z0: number, z1: number)
		part(
			ctx.shell,
			Vector3.new(x1 - x0, 3, z1 - z0),
			ctx.frame * CFrame.new((x0 + x1) / 2, y + 1.5, (z0 + z1) / 2),
			wood,
			M.Wood,
			{ Name = "Rail" }
		)
	end
	if axisX then
		rail(h.x0, h.x1, h.z0 - 0.3, h.z0)
		rail(h.x0, h.x1, h.z1, h.z1 + 0.3)
		if s.dir > 0 then
			rail(h.x0 - 0.3, h.x0, h.z0 - 0.3, h.z1 + 0.3)
		else
			rail(h.x1, h.x1 + 0.3, h.z0 - 0.3, h.z1 + 0.3)
		end
	else
		rail(h.x0 - 0.3, h.x0, h.z0, h.z1)
		rail(h.x1, h.x1 + 0.3, h.z0, h.z1)
		if s.dir > 0 then
			rail(h.x0 - 0.3, h.x1 + 0.3, h.z0 - 0.3, h.z0)
		else
			rail(h.x0 - 0.3, h.x1 + 0.3, h.z1, h.z1 + 0.3)
		end
	end
end

-- Gable roof over a w × d box (in `rf`'s local axes, ridge along X), eaves at `eave`.
local function gable(ctx: Ctx, rf: CFrame, w: number, d: number, eave: number, rise: number, over: number)
	local color = ctx.spec.roof or C.Roof
	local theta = math.atan(rise / (d / 2))
	local dz = d / 2 + over
	local dy = rise * dz / (d / 2)
	local len = dz / math.cos(theta)
	local t = 0.5
	for _, side in { -1, 1 } do
		local zc = side * dz / 2
		local yc = eave + rise - dy / 2
		local normal = Vector3.new(0, math.cos(theta), side * math.sin(theta))
		local c = Vector3.new(0, yc, zc) + normal * (t / 2)
		local slope = rf * CFrame.new(c) * CFrame.Angles(side * theta, 0, 0)
		part(ctx.shell, Vector3.new(w + over * 2, t, len), slope, color, M.Slate, { Name = "Roof" })
		if FACADE then
			-- A rake board on each end of the slope and a fascia along its eave.
			local trim = ctx.spec.trim or C.Trim
			for _, e in { -1, 1 } do
				deco(
					ctx.shell,
					Vector3.new(0.12, t + 0.2, len),
					slope * CFrame.new(e * (w / 2 + over + 0.06), -0.1, 0),
					trim,
					M.Wood,
					{ Name = "Rake" }
				)
			end
			deco(
				ctx.shell,
				Vector3.new(w + over * 2 + 0.24, t + 0.2, 0.12),
				slope * CFrame.new(0, -0.1, side * (len / 2 + 0.06)),
				trim,
				M.Wood,
				{ Name = "Fascia" }
			)
		end
	end
	if FACADE and rise >= 3.5 then
		-- A louvred vent high in each gable end.
		for _, e in { -1, 1 } do
			local at = rf * CFrame.new(e * (w / 2 + 0.03), eave + rise * 0.42, 0)
			deco(ctx.shell, Vector3.new(0.08, 1.5, 1.9), at, ctx.spec.trim or C.Trim, M.Wood, { Name = "Vent" })
			deco(
				ctx.shell,
				Vector3.new(0.12, 1.1, 1.5),
				at,
				Color3.fromRGB(52, 54, 58),
				M.DiamondPlate,
				{ Name = "Vent" }
			)
		end
	end
	deco(
		ctx.shell,
		Vector3.new(w + over * 2, 0.4, 0.9),
		rf * CFrame.new(0, eave + rise + 0.3, 0),
		color:Lerp(Color3.new(), 0.2),
		M.Slate
	)
	-- Gable ends: two wedges each, flush with the end walls' siding.
	-- (`w` and `d` include the walls: the end walls' centre lines are OUT_T in from w / 2.)
	for _, x in { -(w / 2 - OUT_T), w / 2 - OUT_T } do
		local size = Vector3.new(OUT_T + IN_T, rise, d / 2)
		Parts.wedge(
			ctx.shell,
			size,
			rf * CFrame.new(x, eave + rise / 2, -d / 4),
			ctx.spec.siding,
			ctx.spec.sidingMaterial or M.WoodPlanks
		)
		Parts.wedge(
			ctx.shell,
			size,
			rf * CFrame.new(x, eave + rise / 2, d / 4) * CFrame.Angles(0, math.pi, 0),
			ctx.spec.siding,
			ctx.spec.sidingMaterial or M.WoodPlanks
		)
	end
end

local function insideBox(ctx: Ctx, cf: CFrame, size: Vector3, floor: number)
	local p = part(ctx.house.insideFolder, size, cf, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Name = "Inside",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	CollectionService:AddTag(p, "CareerInside")
	p:SetAttribute("HouseId", ctx.house.id)
	p:SetAttribute("Floor", floor)
	table.insert(ctx.house.inside, p)
end

-- (`kind`, `turn`: Shared.CareerLooks' NEW_HOUSE_PROPS, "lights": the fitting PropLooks builds
-- in place of the bare disc, a room's bowl unless it says a basement's "bulb" or a garage's "shop".)
local function ceilingLight(
	ctx: Ctx,
	x: number,
	y: number,
	z: number,
	range: number,
	on: boolean,
	kind: string?,
	turn: boolean?
)
	if RoomLights.wired(ctx.rl) then
		on = true -- (every fixture is built whole: whether it's lit is its room's switch, RoomLights')
	end
	local fixture = PropLooks.fitting(ctx.shell, ctx.frame * CFrame.new(x, y, z), kind or "room", on, turn)
		or deco(
			ctx.shell,
			Vector3.new(0.25, 1.8, 1.8),
			ctx.frame * CFrame.new(x, y - 0.14, z) * CFrame.Angles(0, 0, math.rad(90)),
			if on then Color3.fromRGB(255, 232, 200) else Color3.fromRGB(150, 146, 136),
			if on then M.Neon else M.SmoothPlastic,
			{ Name = "Fixture", Shape = Enum.PartType.Cylinder }
		)
	if on then
		local warm = if ctx.spec.rundown then Color3.fromRGB(255, 220, 160) else Color3.fromRGB(255, 214, 172)
		Parts.pointLight(fixture, range, if ctx.spec.rundown then 0.9 else 1.15, warm, true)
	end
end

local function porch(ctx: Ctx)
	local t, frame = ctx.t, ctx.frame
	local c = t.porch
	local x0 = math.max(-t.w / 2, c - 6.5)
	local x1 = math.min(t.w / 2, c + 6.5)
	local zf = -t.d / 2 - OUT_T
	local depth = 6.5
	local rundown = ctx.spec.rundown == true
	local wood = if rundown then Color3.fromRGB(116, 104, 90) else Color3.fromRGB(150, 128, 102)
	local w = x1 - x0
	local cx = (x0 + x1) / 2
	part(
		ctx.shell,
		Vector3.new(w, FL, depth),
		frame * CFrame.new(cx, -FL / 2, zf - depth / 2),
		wood,
		M.WoodPlanks,
		{ Name = "Porch" }
	)
	part(
		ctx.shell,
		Vector3.new(4.6, FL / 2, 1.4),
		frame * CFrame.new(c, -FL * 0.75, zf - depth - 0.7),
		wood,
		M.WoodPlanks,
		{ Name = "Step" }
	)
	solid(ctx, x0, x1, zf - depth, zf)
	solid(ctx, c - 2.3, c + 2.3, zf - depth - 1.4, zf - depth)
	-- (A run-down porch has lost a post, and its roof sags toward the gap.)
	local sag = if rundown then CFrame.Angles(math.rad(-9), 0, math.rad(-3)) else CFrame.Angles(math.rad(-6), 0, 0)
	local roofCF = frame * CFrame.new(cx, if rundown then 8.6 else 8.8, zf - depth / 2 - 0.2) * sag
	local trim = ctx.spec.trim or C.Trim
	local pz = zf - depth + 0.4 -- the posts' line
	if FACADE then
		-- A beam under the roof's front edge and one down each side, in the roof's own tilt; the
		-- posts square, each as tall as the beam over it is high, on a base and under a cap.
		local BEAM = 0.5
		local function under(x: number, z: number): number
			local at = roofCF:PointToObjectSpace((frame * CFrame.new(x, 0, z)).Position)
			-- (the roof's underside over frame-local x, z, less the beam: near enough upright)
			return (frame:ToObjectSpace(roofCF * CFrame.new(at.X, -0.2 - BEAM, at.Z))).Position.Y
		end
		deco(
			ctx.shell,
			Vector3.new(w - 0.2, BEAM, 0.5),
			roofCF * CFrame.new(0, -0.2 - BEAM / 2, pz - (zf - depth / 2 - 0.2)),
			trim,
			M.Wood,
			{ Name = "PorchBeam" }
		)
		for i, x in { x0 + 0.4, x1 - 0.4 } do
			deco(
				ctx.shell,
				Vector3.new(0.4, BEAM - 0.06, depth - 0.2),
				roofCF * CFrame.new(x - cx, -0.2 - BEAM / 2, 0.3),
				trim,
				M.Wood,
				{ Name = "PorchBeam" }
			)
			if not (rundown and i == 2) then
				local tall = under(x, pz) + 0.06
				part(ctx.shell, Vector3.new(0.6, tall, 0.6), frame * CFrame.new(x, tall / 2, pz), trim, M.Wood, {
					Name = "PorchPost",
				})
				deco(ctx.shell, Vector3.new(0.95, 0.5, 0.95), frame * CFrame.new(x, 0.25, pz), trim, M.Wood)
				deco(ctx.shell, Vector3.new(0.95, 0.28, 0.95), frame * CFrame.new(x, tall - 0.2, pz), trim, M.Wood)
			end
		end
		-- A fascia round the roof's three open edges.
		local rw, rd = w + 1, depth + 1
		deco(ctx.shell, Vector3.new(rw + 0.24, 0.55, 0.12), roofCF * CFrame.new(0, -0.06, -rd / 2 - 0.06), trim, M.Wood)
		for _, side in { -1, 1 } do
			deco(
				ctx.shell,
				Vector3.new(0.12, 0.55, rd),
				roofCF * CFrame.new(side * (rw / 2 + 0.06), -0.06, 0),
				trim,
				M.Wood
			)
		end
		if FACADE_RAILS then
			-- Railings: wall to post down each side, post to the steps along the front. A run-down
			-- porch keeps the side that still has its post, less a baluster here and there.
			local TOP, LOW = 2.7, 0.45
			local function run(ax: number, az: number, bx: number, bz: number, gaps: boolean)
				local a, b = Vector3.new(ax, 0, az), Vector3.new(bx, 0, bz)
				local len = (b - a).Magnitude
				if len < 1.2 then
					return
				end
				local mid = (a + b) / 2
				local cf = frame * CFrame.lookAt(mid, b)
				for _, r in { { TOP, 0.25, 0.34 }, { LOW, 0.2, 0.2 } } do
					part(ctx.shell, Vector3.new(r[3], r[2], len), cf * CFrame.new(0, r[1], 0), trim, M.Wood, {
						Name = "PorchRail",
						CanQuery = false,
					})
				end
				local n = math.max(1, math.floor(len / 0.85))
				for k = 1, n do
					if not (gaps and k % 3 == 2) then
						deco(
							ctx.shell,
							Vector3.new(0.16, TOP - LOW, 0.16),
							cf * CFrame.new(0, (TOP + LOW) / 2, -len / 2 + len * (k - 0.5) / n),
							trim,
							M.Wood,
							{ Name = "Baluster" }
						)
					end
				end
			end
			local function newel(x: number)
				part(
					ctx.shell,
					Vector3.new(0.42, TOP + 0.35, 0.42),
					frame * CFrame.new(x, (TOP + 0.35) / 2, pz),
					trim,
					M.Wood,
					{
						Name = "PorchPost",
						CanQuery = false,
					}
				)
				deco(ctx.shell, Vector3.new(0.6, 0.14, 0.6), frame * CFrame.new(x, TOP + 0.42, pz), trim, M.Wood)
			end
			local stepL, stepR = c - 2.55, c + 2.55
			run(x0 + 0.4, zf - 0.05, x0 + 0.4, pz + 0.3, rundown)
			if stepL - 0.2 - (x0 + 0.7) >= 1.2 then
				run(x0 + 0.7, pz, stepL - 0.2, pz, rundown)
				newel(stepL)
			end
			if not rundown then
				run(x1 - 0.4, zf - 0.05, x1 - 0.4, pz + 0.3, false)
				if (x1 - 0.7) - (stepR + 0.2) >= 1.2 then
					run(stepR + 0.2, pz, x1 - 0.7, pz, false)
					newel(stepR)
				end
			end
		end
	else
		for i, x in { x0 + 0.4, x1 - 0.4 } do
			if not (rundown and i == 2) then
				Parts.post(ctx.shell, (frame * CFrame.new(x, 0, pz)).Position, 8.6, 0.6, trim, M.Wood)
			end
		end
	end
	part(
		ctx.shell,
		Vector3.new(w + 1, 0.4, depth + 1),
		roofCF,
		ctx.spec.roof or C.Roof,
		M.Slate,
		{ Name = "PorchRoof" }
	)
	-- The porch light by the door (a bare bulb at a run-down house). It's the house's face from
	-- across the road at night, so it reaches the whole porch and the front wall.
	local lamp = deco(
		ctx.shell,
		if rundown then Vector3.new(0.45, 0.6, 0.45) else Vector3.new(0.6, 0.9, 0.4),
		frame * CFrame.new(c + 3.3, 6.5, zf - 0.3),
		C.Bulb,
		M.Neon,
		{ Name = "PorchLamp" }
	)
	-- (OutLooks' "lantern": a carriage lantern round it, or a bare bulb's holder and conduit)
	OutLooks.lantern(ctx.shell, lamp.CFrame, lamp.Size.X, lamp.Size.Y, lamp.Size.Z, 0.22, rundown)
	if ctx.spec.porchLight ~= false then
		ctx.house.porchLight = if rundown
			then Parts.pointLight(lamp, 16, 1.1, Color3.fromRGB(255, 224, 150), true)
			else Parts.pointLight(lamp, 20, 1.35, C.Warm, true)
	else
		lamp.Material = M.SmoothPlastic
		lamp.Color = Color3.fromRGB(150, 146, 136)
	end
	-- Where a visitor stands: off the porch steps, facing the door.
	local spot = frame * CFrame.new(c, -FL, zf - depth - 5)
	ctx.house.front = CFrame.lookAt(spot.Position, spot.Position - frame.LookVector)
end

-- The garage's size (the lead, 2026-12-13: "the garage is way too small for the car"). It was
-- 22 × 24 with 9-high walls and a doorway 7.2 high (5.8 under the rolled-up door); the biggest car
-- Career/Parked leaves at a garage home, a pickup, is 10.6 wide, 9.7 tall and 26.6 long. Now that
-- one stands in the bay with GARAGE_WALK clear on both sides and past its nose, and the doorway is
-- over a stud taller than it.
-- The day after, having seen it, the owner: "for the big garage house, revert the garage size".
-- So GARAGE_BIG is false: the garage as it was before (22 × 24, 9-high walls, the doorway 7.4
-- high with the door a roll in its head) and no bay, since no car fits it: Career/Parked stands
-- the car on the driveway in front of it again. true is the big one, car inside.
local GARAGE_BIG = false
local GARAGE_W = 22 -- across (the lot's width and the driveway's line hang off it, Layout)
local GARAGE_D = if GARAGE_BIG then 36 else 24 -- front to back
local GARAGE_H = if GARAGE_BIG then 12.2 else 9 -- its walls
local GARAGE_HEAD = if GARAGE_BIG then 1.2 else 1.6 -- the wall over the doorway (big: the doorway is 10.8 high)
local GARAGE_CAR_W, GARAGE_CAR_L = 10.6, 26.6 -- the biggest car's footprint (the pickups')
local GARAGE_BAY_Z = 16.6 -- the front wall's line → the bay's middle: a pickup's tail 3 inside the door
local GARAGE_WALK = 2.5 -- kept clear all round the biggest car: no bench, shelf or loot nearer

-- The detached garage beside a ranch house (open front, workbench and shelves inside, a bay for
-- one car down the middle: `house.garageBay`, where Career/Parked stands it).
local function garage(ctx: Ctx)
	local t, frame = ctx.t, ctx.frame
	local side = if ctx.spec.mirror then -1 else 1
	local gx0, gx1 = t.w / 2 + 6, t.w / 2 + 6 + GARAGE_W
	if side < 0 then
		gx0, gx1 = -t.w / 2 - 6 - GARAGE_W, -t.w / 2 - 6
	end
	local gz0, gz1 = -t.d / 2 + 2, -t.d / 2 + 2 + GARAGE_D
	local gy = -FL
	local h = GARAGE_H
	local gw, gd = gx1 - gx0, gz1 - gz0
	local cx, cz = (gx0 + gx1) / 2, (gz0 + gz1) / 2
	local siding, mat = ctx.spec.siding, ctx.spec.sidingMaterial or M.WoodPlanks
	part(
		ctx.shell,
		Vector3.new(gw, 0.3, gd),
		frame * CFrame.new(cx, gy + 0.05, cz),
		C.Concrete,
		M.Concrete,
		{ Name = "GarageFloor" }
	)
	local paint = ctx.spec.paint
	local function wallZ(z: number)
		part(ctx.shell, Vector3.new(gw, h, 0.6), frame * CFrame.new(cx, gy + h / 2, z), siding, mat)
	end
	wallZ(gz1)
	part(
		ctx.shell,
		Vector3.new(gw, GARAGE_HEAD, 0.6),
		frame * CFrame.new(cx, gy + h - GARAGE_HEAD / 2, gz0),
		siding,
		mat
	)
	-- Side walls; the one away from the house has a window.
	local far = if side > 0 then gx1 else gx0
	local near = if side > 0 then gx0 else gx1
	part(ctx.shell, Vector3.new(0.6, h, gd + 0.6), frame * CFrame.new(near, gy + h / 2, cz), siding, mat)
	local wz0, wz1 = cz - 2.5, cz + 2.5
	local function farPiece(z0: number, z1: number, y0: number, y1: number)
		part(
			ctx.shell,
			Vector3.new(0.6, y1 - y0, z1 - z0),
			frame * CFrame.new(far, gy + (y0 + y1) / 2, (z0 + z1) / 2),
			siding,
			mat
		)
	end
	farPiece(gz0 - 0.3, wz0, 0, h)
	farPiece(wz1, gz1 + 0.3, 0, h)
	farPiece(wz0, wz1, 0, OPEN.window.bottom)
	farPiece(wz0, wz1, OPEN.window.top, h)
	local on = ctx.rng:NextNumber() < 0.7
	window(ctx, false, far, side, wz0, wz1, gy, OPEN.window, 0, on)
	-- The door, up. Big: run back on its tracks under the ceiling, clear of the doorway. Else, as
	-- it was: a 1.4-high roll hanging 1.4 below the head of the doorway.
	local roofFrom = #ctx.shell:GetChildren()
	if GARAGE_BIG then
		deco(
			ctx.shell,
			Vector3.new(gw - 1.6, 0.3, 9),
			frame * CFrame.new(cx, gy + h - 0.75, gz0 + 5),
			Color3.fromRGB(190, 186, 176),
			M.Metal
		)
	elseif
		-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "garagedoor": slats on a bottom bar under the roll in
		-- its hood, guides and a hand chain, PropLooks'. Else the plain slab.)
		not PropLooks.garageDoor(
			ctx.shell,
			frame * CFrame.new(cx, gy + 0.2, gz0 + 0.3),
			gw - 0.6,
			h - GARAGE_HEAD - 0.2,
			h - 0.5
		)
	then
		deco(
			ctx.shell,
			Vector3.new(gw - 1.6, 1.4, 0.3),
			frame * CFrame.new(cx, gy + h - 2.3, gz0 + 0.7),
			Color3.fromRGB(190, 186, 176),
			M.Metal
		)
	end
	gable(ctx, frame * CFrame.new(cx, 0, cz) * CFrame.Angles(0, math.pi / 2, 0), gd, gw, gy + h, 4, 1)
	slab(ctx, gx0, gx1, gz0, gz1, gy + h, 0.3, paint, M.SmoothPlastic)
	-- A car is put down in the bay from above: FreeCar looks for the ground under a new car from 40
	-- studs up (Sim's first probe; a respawn's from 30), so over the bay everything is CarIgnore
	-- (the roof, its gable ends, the ceiling, the door): it comes down through them onto the slab
	-- instead of on the roof. (No car reaches them any other way.)
	if GARAGE_BIG then
		local shellParts = ctx.shell:GetChildren()
		for i = roofFrom + 1, #shellParts do
			shellParts[i]:SetAttribute("CarIgnore", true)
		end
	end
	insideBox(ctx, frame * CFrame.new(cx, gy + h / 2, cz), Vector3.new(gw - 0.6, h - 0.4, gd - 0.6), 0)
	ceilingLight(ctx, cx, gy + h - 0.3, cz, if GARAGE_BIG then 26 else 20, on, "shop") -- (26: the room's bigger)
	local room: Furniture.Room =
		{ name = "garage", kind = "garage", x0 = gx0, x1 = gx1, z0 = gz0, z1 = gz1, y = gy + 0.2, floor = 0 }
	local openings = {
		{ axis = "z", c = gz0, a0 = gx0 + 0.5, a1 = gx1 - 0.5, kind = "arch", bottom = 0 },
		{ axis = "x", c = far, a0 = wz0, a1 = wz1, kind = "window", bottom = 2.6 },
	}
	-- The bay: the biggest car's footprint and the walking room round it (less the 0.3 the
	-- furnisher keeps off a taken rect itself). Nothing is stood there and no loot lies there.
	RoomLights.room(ctx.rl, {
		name = "garage",
		floor = "garage",
		x0 = gx0,
		x1 = gx1,
		z0 = gz0,
		z1 = gz1,
		y0 = gy + 0.2,
		y1 = gy + h,
		openings = openings,
	})
	local bayZ = gz0 + GARAGE_BAY_Z
	local bx, bz = GARAGE_CAR_W / 2 + GARAGE_WALK - 0.3, GARAGE_CAR_L / 2 + GARAGE_WALK - 0.3
	local bay = { x0 = cx - bx, x1 = cx + bx, z0 = bayZ - bz, z1 = bayZ + bz }
	local f =
		Furniture.furnish(ctx.furniture, frame, room, openings :: any, if GARAGE_BIG then { bay } else nil, ctx.rng)
	table.insert(ctx.house.rooms, { name = "garage", loot = f.loot, big = f.big, people = {}, floor = 0 })
	for _, p in f.corners do
		table.insert(ctx.house.corners, p)
	end
	ctx.house.garage = { x0 = gx0, x1 = gx1, z0 = gz0, z1 = gz1 }
	-- Where a car stands in it: the bay's middle on the slab, the frame's axes (as `drive`'s).
	-- (Only the big garage has one: with none, Career/Parked uses the driveway.)
	if GARAGE_BIG then
		ctx.house.garageBay = frame * CFrame.new(cx, gy + 0.2, bayZ)
	end
	solid(ctx, gx0 - SILL, gx1 + SILL, gz0 - 0.3, gz1 + 0.3)
end

-- The basement's shell: thick concrete walls from the outside line in past the terrain's bulge,
-- a concrete floor, the inner walls, the stairs down and its inside volume. (The ground floor's
-- underside is its ceiling.)
local function basementShell(ctx: Ctx)
	local t, frame = ctx.t, ctx.frame
	local b = t.basement :: { rect: Rect, walls: { WallDef }, rooms: { RoomDef } }
	local r = b.rect
	local inner = { x0 = r.x0 + BASE_WALL, x1 = r.x1 - BASE_WALL, z0 = r.z0 + BASE_WALL, z1 = r.z1 - BASE_WALL }
	local ox0, ox1 = -t.w / 2 - OUT_T - 0.15, t.w / 2 + OUT_T + 0.15
	local oz0, oz1 = -t.d / 2 - OUT_T - 0.15, t.d / 2 + OUT_T + 0.15
	local y0, y1 = BASE_Y - 1, -0.2
	local color = if ctx.spec.sidingMaterial == M.Brick then Color3.fromRGB(96, 90, 84) else C.Foundation
	local first: BasePart? = nil
	local function block(x0: number, x1: number, z0: number, z1: number)
		local p = part(
			ctx.shell,
			Vector3.new(x1 - x0, y1 - y0, z1 - z0),
			frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
			color,
			M.Concrete,
			{ Name = "Foundation" }
		)
		first = first or p
	end
	block(ox0, ox1, oz0, inner.z0)
	block(ox0, ox1, inner.z1, oz1)
	block(ox0, inner.x0, inner.z0, inner.z1)
	block(inner.x1, ox1, inner.z0, inner.z1)
	local cx, cz = (inner.x0 + inner.x1) / 2, (inner.z0 + inner.z1) / 2
	part(
		ctx.shell,
		Vector3.new(inner.x1 - inner.x0, 1, inner.z1 - inner.z0),
		frame * CFrame.new(cx, BASE_Y - 0.5, cz),
		Color3.fromRGB(120, 118, 112),
		M.Concrete,
		{ Name = "BasementFloor" }
	)
	for _, wd in b.walls do
		buildWall(ctx, wd)
	end
	flight(ctx, t.down :: Flight, BASE_Y, 0, 9, Parts.jitter(ctx.rng, C.Wood, 0.15))
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "basement": joists, a duct, pipes, the panel, a floor
	-- drain, posts at the inner wall's openings. PropLooks'; none of it collides, and a blast
	-- leaves it where it is, as it does the rest of a basement: its model's tag.)
	PropLooks.basement(ctx.shell, frame, {
		x0 = inner.x0,
		x1 = inner.x1,
		z0 = inner.z0,
		z1 = inner.z1,
		floor = BASE_Y,
		ceil = -0.2,
		walls = b.walls,
		down = t.down,
	})
	insideBox(
		ctx,
		frame * CFrame.new(cx, (BASE_Y - 0.4) / 2, cz),
		Vector3.new(inner.x1 - inner.x0 - 0.2, -0.4 - BASE_Y, inner.z1 - inner.z0 - 0.2),
		-1
	)
	ctx.model.PrimaryPart = first
end

-- The party's back deck (at floor height, off the patio doors) under two strings of bulbs.
-- Returns the deck's guest spots.
local function deck(ctx: Ctx): { CFrame }
	local frame = ctx.frame
	local dk = ctx.t.deck :: Rect
	local cx, cz = (dk.x0 + dk.x1) / 2, (dk.z0 + dk.z1) / 2
	local w, d = dk.x1 - dk.x0, dk.z1 - dk.z0
	part(ctx.shell, Vector3.new(w, FL, d), frame * CFrame.new(cx, -FL / 2, cz), C.Deck, M.WoodPlanks, { Name = "Deck" })
	part(
		ctx.shell,
		Vector3.new(6, FL / 2, 1.4),
		frame * CFrame.new(cx, -FL * 0.75, dk.z1 + 0.7),
		C.Deck,
		M.WoodPlanks,
		{ Name = "Step" }
	)
	solid(ctx, dk.x0, dk.x1, dk.z0, dk.z1)
	solid(ctx, cx - 3, cx + 3, dk.z1, dk.z1 + 1.4)
	-- (OutLooks' "partydeck": a fascia over a boarded skirt, a border, the step's tread and riser)
	OutLooks.deck(ctx.shell, frame * CFrame.new(cx, 0, cz), w, d, FL, 6, 1.4)
	-- Two poles at the deck's far corners, a string of bulbs from each to the eave.
	for i, x in { dk.x0 + 1, dk.x1 - 1 } do
		local base = (frame * CFrame.new(x, 0, dk.z1 - 0.6)).Position
		local a = (frame * CFrame.new(x + (if i == 1 then 6 else -6), 9.4, dk.z0 + 0.2)).Position
		local b = base + Vector3.new(0, 8.4, 0)
		-- (OutLooks' "stringlights": the pole and the five bulbs go into its Model, under a wire
		-- that hangs as they do, with a socket each and a bulb more between. Kept old: one
		-- straight wire.)
		local strung = OutLooks.stringLights(ctx.shell, a, b, base, 0.35)
		local into: Instance = strung or ctx.shell
		Parts.post(into, base, 8.6, 0.4, C.DarkWood, M.Wood)
		if not strung then
			Parts.beam(ctx.shell, a, b, 0.08, 0.08, C.Black, M.SmoothPlastic, {
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
		end
		for k = 1, 5 do
			local p = a:Lerp(b, k / 6) - Vector3.new(0, 0.35 * math.sin(math.pi * k / 6), 0)
			local bulb = deco(into, Vector3.new(0.35, 0.35, 0.35), CFrame.new(p), C.Bulb, M.Neon, {
				Name = "Bulb",
				Shape = Enum.PartType.Ball,
			})
			if k == 3 then
				Parts.pointLight(bulb, 20, 0.9, C.Warm, false)
			end
		end
	end
	local spots = {}
	for _, o in { { -0.3, -0.3 }, { 0.3, -0.25 }, { -0.25, 0.3 }, { 0.3, 0.3 } } do
		local x, z = cx + o[1] * w, cz + o[2] * d
		local pos = (frame * CFrame.new(x, 0, z)).Position
		local yaw = ctx.rng:NextNumber() * math.pi * 2
		table.insert(spots, CFrame.new(pos) * CFrame.Angles(0, yaw, 0))
	end
	return spots
end

-- A security camera on a bracket off the wall at frame-local `at`, looking along `dir`. Its head
-- is tagged "CareerCamera" (attr HouseId; LookVector = the view axis): Career/Cameras sweeps it.
local function camera(ctx: Ctx, wall: Vector3, at: Vector3, dir: Vector3)
	local frame = ctx.frame
	local m = Parts.model("SecurityCamera", ctx.model)
	local pos = frame * at
	local look = CFrame.lookAt(pos, pos + frame:VectorToWorldSpace(dir.Unit))
	local head =
		part(m, Vector3.new(0.8, 0.8, 1.7), look, Color3.fromRGB(214, 214, 208), M.SmoothPlastic, { Name = "Head" })
	m.PrimaryPart = head
	-- (OutLooks' "camerabracket": a round arm off a block across the corner, a collar, a brace, a
	-- ring and the camera's lead, into the camera's own Model. Kept old: a square stick.)
	local top = pos + Vector3.new(0, 0.35, 0)
	if not OutLooks.cameraArm(m, frame * wall, top, C.Steel, true) then
		Parts.beam(m, frame * wall, top, 0.25, 0.25, C.Steel, M.Metal, { Name = "Bracket" })
	end
	if Parts.fit("SecurityCamera", m, look * CFrame.new(0, -0.45, 0), Vector3.new(0.9, 0.9, 1.8)) then
		head.Transparency = 1
	else
		deco(m, Vector3.new(0.6, 0.6, 0.1), look * CFrame.new(0, 0, -0.86), C.Black, M.Glass, { Name = "Lens" })
	end
	deco(m, Vector3.new(0.12, 0.12, 0.06), look * CFrame.new(0.26, 0.26, -0.87), Color3.fromRGB(210, 40, 36), M.Neon, {
		Name = "Led",
	})
	CollectionService:AddTag(head, "CareerCamera")
	head:SetAttribute("HouseId", ctx.house.id)
	table.insert(ctx.house.cameras, head)
end

-- A security flood light high on a corner, aimed down across the yard.
local function flood(ctx: Ctx, at: Vector3, dir: Vector3)
	local pos = ctx.frame * at
	local look = CFrame.lookAt(pos, pos + ctx.frame:VectorToWorldSpace(dir.Unit))
	local housing = part(ctx.shell, Vector3.new(1.4, 0.9, 0.7), look, C.Black, M.Metal, {
		Name = "Flood",
		CastShadow = false,
	})
	deco(
		ctx.shell,
		Vector3.new(1.2, 0.7, 0.05),
		look * CFrame.new(0, 0, -0.37),
		C.Flood,
		M.Neon,
		{ Name = "FloodLens" }
	)
	Parts.spotLight(housing, Enum.NormalId.Front, 54, 80, 2.4, C.Flood, false)
	-- (OutLooks' "floodlight": a visor, fins, and an arm back to the corner it's 0.4 off)
	local corner = Vector3.new(at.X - math.sign(at.X) * 0.4, at.Y + 0.3, at.Z - math.sign(at.Z) * 0.4)
	OutLooks.houseFlood(ctx.shell, look, ctx.frame * corner)
end

-- What's fixed to a side wall out of doors (OutLooks' "housemeter" and "houseac": both new, on
-- walls that were bare siding): the electric meter, and on a house that's kept up the outdoor
-- unit of its air conditioning. Each on a run of the ground floor's wall that's clear of every
-- window, door and corner; the meter toward the street and on the side away from a garage, the
-- unit toward the back. Dice of their own: the house's are not rolled.
type Run = { side: number, z0: number, z1: number }
local METER_RUN, AC_RUN = 3.4, 3.9 -- (the wall each takes; its middle is 0.12 and 0.35 past the piece's own origin)
local function service(ctx: Ctx)
	local t = ctx.t
	local own = Random.new(ctx.spec.seed + 57)
	local runs: { Run } = {}
	local garageSide = if ctx.spec.mirror then -1 else 1 -- (the side its drive is on)
	for _, side in { -1, 1 } do
		local lo, hi = math.huge, -math.huge
		local shut: { { number } } = {}
		for _, wd in t.walls do
			local onSide = math.abs(wd.a.X - wd.b.X) < 1e-3 and math.abs(wd.a.X - side * t.w / 2) < 1e-3
			if wd.ext and wd.floor == 1 and onSide then
				lo = math.min(lo, wd.a.Y, wd.b.Y)
				hi = math.max(hi, wd.a.Y, wd.b.Y)
				for _, op in wd.ops do
					-- (a door's steps and its lamp reach further than a window's casing)
					local half = (op.w or OPEN[op.kind].w) / 2 + (if op.kind == "door" then 2.2 else 0.7)
					table.insert(shut, { op.c - half, op.c + half })
				end
			end
		end
		-- (a run-down lot's mattress leans on the wall away from its drive: Neighborhood's hoodJunk)
		if ctx.spec.rundown and side == -garageSide then
			table.insert(shut, { -1, 5 })
		end
		table.sort(shut, function(a, b)
			return a[1] < b[1]
		end)
		local cursor = lo + 1.6
		table.insert(shut, { hi - 1.6, hi })
		for _, s in shut do
			local z1 = math.min(s[1], hi - 1.6)
			if z1 > cursor then
				table.insert(runs, { side = side, z0 = cursor, z1 = z1 })
			end
			cursor = math.max(cursor, s[2])
		end
	end
	local first = if ctx.house.garage then -garageSide elseif own:NextNumber() < 0.5 then -1 else 1
	-- (the run for a piece `len` long: on `side` if one there is long enough, the one nearest
	-- the street or the back)
	local function run(len: number, side: number, back: boolean): Run?
		local best: Run? = nil
		for _, r in runs do
			if r.z1 - r.z0 >= len then
				local better = best == nil
					or (r.side == side and best.side ~= side)
					or (r.side == best.side and (if back then r.z1 > best.z1 else r.z0 < best.z0))
				if better then
					best = r
				end
			end
		end
		return best
	end
	local function face(side: number, y: number, z: number): CFrame
		return ctx.frame * CFrame.new(side * (t.w / 2 + OUT_T), y, z) * CFrame.Angles(0, -side * math.pi / 2, 0)
	end
	local r = run(METER_RUN, first, false)
	if r then
		local zc = r.z0 + METER_RUN / 2
		OutLooks.houseMeter(ctx.shell, face(r.side, 3.4, zc - r.side * 0.12), 3.4 + FL, ctx.spec.rundown)
		r.z0 += METER_RUN + 0.8
	end
	if ctx.spec.rundown or own:NextNumber() < 0.2 then
		return
	end
	r = run(AC_RUN, if r then r.side else first, true)
	if r then
		local zc = r.z1 - AC_RUN / 2
		OutLooks.houseAC(ctx.shell, face(r.side, 5.3, zc - r.side * 0.35))
	end
end

-- Build ----------------------------------------------------------------------------------------------

export type HouseSpec = {
	id: string,
	template: string,
	mirror: boolean?,
	siding: Color3,
	sidingMaterial: Enum.Material?,
	colorName: string,
	paint: Color3,
	trim: Color3?,
	roof: Color3?,
	door: Color3?,
	curtain: Color3?,
	garage: boolean?,
	chimney: boolean?,
	frontLocked: boolean?,
	backLocked: boolean?,
	studyLocked: boolean?, -- (colonial) the study's inner door
	porchLight: boolean?,
	bed2: string?,
	lit: number?, -- chance each room's light is on (default 0.85)
	basement: boolean?, -- (farmhouse, colonial)
	safeIn: string?, -- (colonial) "study" | "basement"
	cameras: number?, -- security cameras on the corners (0–2)
	floods: boolean?, -- security flood lights on the corners
	rundown: boolean?, -- a Hood house: tired paint, a sagging porch, a boarded window, bare bulbs
	lootCap: number?, -- most loot spots kept (default 15)
	seed: number,
}

-- Does this template have a basement to build? (The neighborhood carves the terrain for it.)
function Houses.basementRect(template: string, mirrored: boolean?): Rect?
	local make = TEMPLATES[template]
	if not make then
		return nil
	end
	local t = make({})
	if mirrored then
		t = mirror(t)
	end
	local b = t.basement
	return if b and t.down then table.clone(b.rect) else nil
end

-- Builds one house in `frame`. Returns the house record (docs/CAREER.md `out.Houses[i]`, minus
-- `curb`, `kind`, `tier`, `leash` and `guardRoutes`, which the neighborhood sets from the lot)
-- plus `frame`, `doorStates` (Search.door states: :set(true) opens one), `footprint`
-- (frame-local x0..x1 × z0..z1, garage and deck included), `solids` (frame-local rectangles:
-- the walls out to their sills, the porch and its step, the garage, the deck, the back doors'
-- steps; the yard's bushes are stood clear of them) and, with a garage, `garageBay` (where a car
-- stands in it: the bay's middle on the slab, the frame's axes).
function Houses.build(parent: Instance, frame: CFrame, spec: HouseSpec): { [string]: any }
	local rng = Random.new(spec.seed)
	local t = TEMPLATES[spec.template](spec)
	if spec.mirror then
		t = mirror(t)
	end
	local hasBasement = spec.basement == true and t.basement ~= nil and t.down ~= nil
	local model = Parts.model("House_" .. spec.id, parent)
	local name = "the " .. spec.colorName .. " " .. t.type
	model:SetAttribute("HouseId", spec.id)
	model:SetAttribute("HouseName", name)
	local house: { [string]: any } = {
		id = spec.id,
		name = name,
		model = model,
		inside = {},
		doors = {},
		doorStates = {},
		windows = {},
		rooms = {},
		frame = frame,
		floors = t.floors,
		basement = hasBasement,
		corners = {},
		cameras = {},
		safes = {},
		speakers = {},
		solids = {},
	}
	house.windowsFolder = Parts.folder("Windows", model)
	house.doorsFolder = Parts.folder("Doors", model)
	house.insideFolder = Parts.folder("Inside", model)
	local defs: { RoomDef } = table.clone(t.rooms)
	if hasBasement then
		for _, r in (t.basement :: any).rooms do
			table.insert(defs, r)
		end
	end
	local ctx: Ctx = {
		frame = frame,
		t = t,
		spec = spec :: any,
		rng = rng,
		model = model,
		shell = Parts.folder("Shell", model),
		furniture = Parts.folder("Furniture", model),
		openings = { [0] = {}, [1] = {}, [2] = {} },
		house = house,
		defs = defs,
		lit = {},
		shutters = false,
		rl = nil,
	}
	-- (Its room lights and switches: Career/RoomLights. The party house is lit; every other is dark.)
	ctx.rl = RoomLights.begin(model, {
		id = spec.id,
		kind = if t.party then "Party" else "Home",
		frame = frame,
		shell = ctx.shell,
		tint = { on = if spec.rundown then DIM_GLASS else LIT_GLASS, off = C.Glass },
	})
	-- (FACADE's own dice: the house's stay as they were.)
	local own = Random.new(spec.seed + 31)
	ctx.shutters = FACADE and not spec.rundown and own:NextNumber() < 0.55
	-- Which rooms have their light on, decided first so the windows can glow to match. (Its own
	-- random stream: the furnishing rolls stay the same as before.)
	local litRng = Random.new(spec.seed + 7)
	for i, r in defs do
		local chance = if r.floor == 0 then 0.75 else spec.lit or 0.85
		ctx.lit[i] = litRng:NextNumber() < chance
	end
	local w, d = t.w, t.d
	local top = topY(t)

	-- Foundation (or the basement's walls) + the ground floor (with the stairwell down).
	if hasBasement then
		basementShell(ctx)
	else
		local base = part(
			ctx.shell,
			Vector3.new(w + OUT_T * 2 + 0.3, FL + 0.8, d + OUT_T * 2 + 0.3),
			frame * CFrame.new(0, -0.2 - (FL + 0.8) / 2, 0),
			if spec.sidingMaterial == M.Brick then Color3.fromRGB(96, 90, 84) else C.Foundation,
			M.Concrete,
			{ Name = "Foundation" }
		)
		model.PrimaryPart = base
	end
	solid(ctx, -w / 2 - SILL, w / 2 + SILL, -d / 2 - SILL, d / 2 + SILL)
	local downHole: Rect? = nil
	local dn = t.down
	if hasBasement and dn then
		downHole = { x0 = dn.x0 - 0.2, x1 = dn.x1 + 0.2, z0 = dn.z0 - 0.2, z1 = dn.z1 + 0.2 }
		holeRails(ctx, dn, 0)
	end
	-- (The ground floor runs out under the walls, so a doorway has no gap at the threshold.)
	slab(
		ctx,
		-w / 2 - OUT_T,
		w / 2 + OUT_T,
		-d / 2 - OUT_T,
		d / 2 + OUT_T,
		0,
		0.2,
		Parts.jitter(rng, C.Floor, 0.2),
		M.WoodPlanks,
		downHole
	)

	-- Walls (openings recorded per floor for the furnisher).
	for _, wd in t.walls do
		buildWall(ctx, wd)
	end

	-- Upstairs floor (with the stairwell) and the ceiling under the roof.
	local s = t.stairs
	if t.floors == 2 and s then
		-- (The hole stays inside the drywall: the walls under the floor stop at its underside.)
		local hole = {
			x0 = math.max(s.x0 - 0.2, -w / 2 + IN_T),
			x1 = math.min(s.x1 + 0.2, w / 2 - IN_T),
			z0 = math.max(s.z0 - 0.2, -d / 2 + IN_T),
			z1 = math.min(s.z1 + 0.2, d / 2 - IN_T),
		}
		slab(ctx, -w / 2, w / 2, -d / 2, d / 2, 10.6, UP_SLAB, Parts.jitter(rng, C.Floor, 0.2), M.WoodPlanks, hole)
		-- 12 steps, rising toward s.dir.
		flight(ctx, s, 0, 10.6, 12, Parts.jitter(rng, C.Wood, 0.15))
		-- A rail along the open side of the stairwell, upstairs (a balustrade with "stairs" on,
		-- Shared.CareerLooks' NEW_HOUSE_PROPS; else the plank).
		local railWood = Parts.jitter(rng, C.Wood, 0.15)
		local rz = hole.z0 - 0.15
		if not PropLooks.rail(ctx.shell, frame, hole.x0 + 0.18, rz, hole.x1 - 0.18, rz, 10.6, railWood, true, true) then
			part(
				ctx.shell,
				Vector3.new(hole.x1 - hole.x0, 3, 0.3),
				frame * CFrame.new((hole.x0 + hole.x1) / 2, 10.6 + 1.5, rz),
				railWood,
				M.Wood,
				{ Name = "Rail" }
			)
		end
	end
	slab(ctx, -w / 2, w / 2, -d / 2, d / 2, top, CEIL_T, Color3.fromRGB(222, 218, 208), M.SmoothPlastic)

	-- Roof.
	if t.ridge == "x" then
		gable(ctx, frame, w + OUT_T * 2, d + OUT_T * 2, top, t.rise, 1.4)
	else
		gable(ctx, frame * CFrame.Angles(0, math.pi / 2, 0), d + OUT_T * 2, w + OUT_T * 2, top, t.rise, 1.4)
	end
	if spec.chimney then
		local cx = (if spec.mirror then -1 else 1) * (w / 2 - 5)
		part(
			ctx.shell,
			Vector3.new(2.6, t.rise + 5, 2.6),
			frame * CFrame.new(cx, top + (t.rise + 5) / 2 - 1, 3),
			Color3.fromRGB(116, 70, 56),
			M.Brick,
			{ Name = "Chimney" }
		)
		if FACADE then
			local cy = top + t.rise + 4
			deco(ctx.shell, Vector3.new(3.1, 0.3, 3.1), frame * CFrame.new(cx, cy + 0.15, 3), C.Concrete, M.Concrete)
			deco(
				ctx.shell,
				Vector3.new(1.3, 0.9, 1.3),
				frame * CFrame.new(cx, cy + 0.75, 3),
				Color3.fromRGB(58, 50, 46),
				M.Brick
			)
		end
	end
	if FACADE then
		local trim = spec.trim or C.Trim
		local ox, oz = w / 2 + OUT_T, d / 2 + OUT_T
		-- Corner boards on a sided house (brick turns its own corners).
		if spec.sidingMaterial ~= M.Brick then
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					deco(
						ctx.shell,
						Vector3.new(0.6, top, 0.6),
						frame * CFrame.new(sx * (ox - 0.22), top / 2, sz * (oz - 0.22)),
						trim,
						M.Wood,
						{ Name = "CornerBoard" }
					)
				end
			end
		end
		-- A belt board round a two-storey house at the upstairs floor.
		if t.floors == 2 then
			local by = 10.6 - UP_SLAB / 2
			for _, sz in { -1, 1 } do
				deco(
					ctx.shell,
					Vector3.new(ox * 2 + 0.2, 0.45, 0.12),
					frame * CFrame.new(0, by, sz * (oz + 0.05)),
					trim,
					M.Wood,
					{ Name = "Belt" }
				)
			end
			for _, sx in { -1, 1 } do
				deco(
					ctx.shell,
					Vector3.new(0.12, 0.45, oz * 2 + 0.2),
					frame * CFrame.new(sx * (ox + 0.05), by, 0),
					trim,
					M.Wood,
					{ Name = "Belt" }
				)
			end
		end
	end

	porch(ctx)
	if spec.garage and t.type == "ranch house" and not t.party then
		garage(ctx)
	end
	local deckSpots: { CFrame } = if t.deck then deck(ctx) else {}

	-- Inside volumes, one a storey.
	for floor = 1, t.floors do
		local y0 = floorY(t, floor)
		local y1 = if floor == t.floors then top - 0.4 else 10.0
		insideBox(ctx, frame * CFrame.new(0, (y0 + y1) / 2, 0), Vector3.new(w - 0.4, y1 - y0, d - 0.4), floor - 1)
	end

	-- Floor kept clear round the stairs, per floor: up — its foot downstairs, its head upstairs;
	-- down — its head on the ground floor, its foot in the basement.
	local blocked: { [number]: { Furniture.Rect } } = { [0] = {}, [1] = {}, [2] = {} }
	local function addRects(floor: number, list: { Furniture.Rect })
		for _, r in list do
			table.insert(blocked[floor], r)
		end
	end
	if s and t.floors == 2 then
		addRects(1, flightRects(s, false))
		addRects(2, flightRects(s, true))
	end
	if hasBasement and dn then
		addRects(1, flightRects(dn, true))
		addRects(0, flightRects(dn, false))
		-- (COPS_INDOORS, 2026-12-15, the owner: "if you're inside a building, cops should be able to
		-- get to you, any kind of building". The head of the stairs down is a pad in a corner, and
		-- with a sofa stood against it on its one open side nobody could walk onto it: 1.1 studs
		-- between the sofa and the stairwell's rail, measured in town 7's red farmhouse. The pad's
		-- own depth is kept clear 3.2 studs further to each side of it. Career/CopsIndoor's switch.)
		if require(script.Parent.Parent.CopsIndoor).ON then
			local head = flightRects(dn, true)[2]
			local alongX = (dn.axis or "x") == "x"
			table.insert(blocked[1], {
				x0 = head.x0 - (if alongX then 0 else 3.2),
				x1 = head.x1 + (if alongX then 0 else 3.2),
				z0 = head.z0 - (if alongX then 3.2 else 0),
				z1 = head.z1 + (if alongX then 3.2 else 0),
			})
		end
	end

	-- Rooms: furniture, lights, spots.
	local partyRoom: { [string]: any }? = nil
	local partyTaken: { Furniture.Rect } = {}
	local partyDef: RoomDef? = nil
	for i, r in defs do
		local y = floorY(t, r.floor)
		local room: Furniture.Room = {
			name = r.name,
			kind = r.kind,
			x0 = r.x0,
			x1 = r.x1,
			z0 = r.z0,
			z1 = r.z1,
			y = y,
			floor = r.floor,
			add = r.add,
		}
		if r.kind == "kitchen" or r.kind == "bath" then
			deco(
				ctx.furniture,
				Vector3.new(r.x1 - r.x0 - 0.8, 0.04, r.z1 - r.z0 - 0.8),
				frame * CFrame.new((r.x0 + r.x1) / 2, y + 0.02, (r.z0 + r.z1) / 2),
				Parts.jitter(rng, C.Tile, 0.1),
				M.Slate,
				{ Name = "Tile" }
			)
		end
		local f = Furniture.furnish(ctx.furniture, frame, room, ctx.openings[r.floor], blocked[r.floor], rng)
		local rec = { name = r.name, loot = f.loot, big = f.big, people = f.people, floor = r.floor - 1 }
		table.insert(house.rooms, rec)
		for _, p in f.corners do
			table.insert(house.corners, p)
		end
		for _, m in f.safes do
			m:SetAttribute("HouseId", house.id)
			table.insert(house.safes, m)
		end
		for _, sp in f.speakers do
			sp:SetAttribute("HouseId", house.id)
			table.insert(house.speakers, sp)
		end
		if t.party and r.name == t.party then
			partyRoom, partyTaken, partyDef = rec, f.taken, r
		end
		-- The ceiling light (off the stairwell).
		local ceil = if r.floor == 0 then -0.2 elseif r.floor == t.floors then top - 0.4 else 10.0
		local lx, lz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		if s and (r.kind == "hall" or r.kind == "landing") then
			lz = (r.z0 + s.z0) / 2
		end
		local range = math.clamp(math.max(r.x1 - r.x0, r.z1 - r.z0) * 0.75 + 5, 14, 24)
		RoomLights.room(
			ctx.rl,
			{ name = r.name, floor = r.floor, x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1, y0 = y, y1 = ceil }
		)
		if t.party and r.name == t.party then
			-- The great room: two fixtures (one 34-stud room), so the far corners aren't dim.
			local span = (r.x1 - r.x0) / 4
			ceilingLight(ctx, lx - span, ceil, lz, 24, true)
			ceilingLight(ctx, lx + span, ceil, lz, 24, true)
		elseif r.floor == 0 and t.basement then
			-- (a basement's: a bare bulb on a board across the joists, under them)
			local drop, alongX = PropLooks.joists(t.basement.walls, t.basement.rect)
			ceilingLight(ctx, lx, ceil - drop, lz, range, ctx.lit[i], "bulb", alongX)
		else
			ceilingLight(ctx, lx, ceil, lz, range, ctx.lit[i])
		end
	end

	-- The party: a clear dance floor in the great room's middle, a crowd spread over it, a few
	-- more in the kitchen and out on the deck (12–18 in all), and one coloured light low by the DJ.
	local pr, pd = partyRoom, partyDef
	if pr and pd then
		local margin = 5
		local fx0, fx1, fz0, fz1 = pd.x0 + margin, pd.x1 - margin, pd.z0 + margin, pd.z1 - margin
		local c = frame * Vector3.new((fx0 + fx1) / 2, 0, (fz0 + fz1) / 2)
		local size = frame:VectorToWorldSpace(Vector3.new(fx1 - fx0, 8, fz1 - fz0))
		house.partyFloor = {
			center = c,
			size = Vector3.new(math.abs(size.X), 8, math.abs(size.Z)),
		}
		local spots = {}
		local x = fx0 + 1
		while x <= fx1 - 1 do
			local z = fz0 + 1
			while z <= fz1 - 1 do
				local px, pz = x + rng:NextNumber(-0.9, 0.9), z + rng:NextNumber(-0.9, 0.9)
				local clear = true
				for _, r in partyTaken do
					if px > r.x0 - 1 and px < r.x1 + 1 and pz > r.z0 - 1 and pz < r.z1 + 1 then
						clear = false
						break
					end
				end
				if clear then
					table.insert(spots, Vector3.new(px, 0, pz))
				end
				z += 4.2
			end
			x += 4.2
		end
		for i = #spots, 2, -1 do
			local j = rng:NextInteger(1, i)
			spots[i], spots[j] = spots[j], spots[i]
		end
		local people = {}
		for i = 1, math.min(10, #spots) do
			local p = spots[i]
			local pos = (frame * CFrame.new(p.X, 0, p.Z)).Position
			table.insert(people, CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
		end
		pr.people = people
		-- The bedroom and bathroom keep one guest at most; the deck takes four.
		for _, rec in house.rooms do
			if rec ~= pr and rec.name ~= "kitchen" and #rec.people > 1 then
				rec.people = { rec.people[1] }
			end
		end
		table.insert(house.rooms, { name = "back deck", loot = {}, big = {}, people = deckSpots, floor = 0 })
		local glow = deco(
			ctx.shell,
			Vector3.new(0.3, 0.3, 0.3),
			frame * CFrame.new((pd.x0 + pd.x1) / 2, 7.5, pd.z1 - 3),
			Color3.fromRGB(150, 90, 220),
			M.Neon,
			{ Name = "PartyGlow", Shape = Enum.PartType.Ball }
		)
		Parts.pointLight(glow, 26, 0.7, Color3.fromRGB(150, 96, 230), false)
		-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "lights": it hangs in a mirror ball, PropLooks')
		PropLooks.mirrorBall(ctx.shell, glow.CFrame, (if pd.floor == t.floors then top - 0.4 else 10.0) - 7.5)
	end

	-- Loot spots kept: every room keeps at least one; up to lootCap in all; `big` keeps the lot.
	local cap = spec.lootCap or 15
	local pool = {}
	for ri, room in house.rooms do
		for si, cf in room.loot do
			table.insert(pool, { ri = ri, si = si, cf = cf })
		end
		for _, cf in room.big do
			table.insert(pool, { ri = ri, si = 0, cf = cf })
		end
	end
	for i = #pool, 2, -1 do
		local j = rng:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local keep: { [number]: { CFrame } } = {}
	local count = 0
	for ri in house.rooms do
		keep[ri] = {}
	end
	for _, e in pool do
		if #keep[e.ri] == 0 then
			table.insert(keep[e.ri], e.cf)
			count += 1
		end
	end
	for _, e in pool do
		if count >= cap then
			break
		end
		if not table.find(keep[e.ri], e.cf) then
			table.insert(keep[e.ri], e.cf)
			count += 1
		end
	end
	for ri, room in house.rooms do
		room.loot = keep[ri]
	end

	-- Security: cameras under the eaves on two corners, flood lights on the other two.
	local eave = if t.floors == 2 then 10.2 else 9.2
	local hx, hz = w / 2 + OUT_T, d / 2 + OUT_T
	local cams = spec.cameras or 0
	if cams >= 1 then
		camera(
			ctx,
			Vector3.new(-hx, eave, -hz),
			Vector3.new(-hx - 0.9, eave - 0.3, -hz - 0.9),
			Vector3.new(-0.5, -0.38, -1)
		)
	end
	if cams >= 2 then
		camera(ctx, Vector3.new(hx, eave, hz), Vector3.new(hx + 0.9, eave - 0.3, hz + 0.9), Vector3.new(0.5, -0.38, 1))
	end
	if spec.floods then
		flood(ctx, Vector3.new(hx + 0.4, eave - 0.6, -hz - 0.4), Vector3.new(0.35, -0.6, -1))
		flood(ctx, Vector3.new(-hx - 0.4, eave - 0.6, hz + 0.4), Vector3.new(-0.35, -0.6, 1))
	end
	service(ctx)

	local fp = { x0 = -w / 2 - 1, x1 = w / 2 + 1, z0 = -d / 2 - 8, z1 = d / 2 + 3 }
	local g = house.garage
	if g then
		fp.x0 = math.min(fp.x0, g.x0 - 1)
		fp.x1 = math.max(fp.x1, g.x1 + 1)
	end
	local dk = t.deck
	if dk then
		fp.z1 = math.max(fp.z1, dk.z1 + 2)
	end
	house.footprint = fp
	house.template = t.type
	house.w, house.d = w, d
	-- The house is whole: its lamps are RoomLights' from here, and its switch plates go up.
	if ctx.rl then
		local big: { CFrame } = {}
		for _, rec in house.rooms do
			for _, cf in rec.big do
				table.insert(big, cf)
			end
		end
		RoomLights.finish(ctx.rl, { openings = ctx.openings, windows = house.windows, spots = big })
	end
	house.windowsFolder, house.doorsFolder, house.insideFolder = nil, nil, nil
	return house
end

Houses.TEMPLATE_SIZE = {
	ranch = Vector2.new(44, 30),
	cottage = Vector2.new(32, 24),
	farmhouse = Vector2.new(36, 28),
	colonial = Vector2.new(52, 36),
	party = Vector2.new(56, 34),
	bungalow = Vector2.new(28, 22),
}

return Houses
