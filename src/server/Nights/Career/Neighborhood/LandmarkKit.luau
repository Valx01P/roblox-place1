-- ModuleScript → Server.Nights.Career.Neighborhood.LandmarkKit
-- The landmark buildings' toolkit (Landmarks.luau: TechShop, Apartments, Mansion, PoliceStation).
-- A building is laid out in its plot's frame; this gives it:
--   • the building record (docs/CAREER.md, phase 2: kind, tier, floors, leash, corners, cameras,
--     guardRoutes, safes, posts, rooms, windows, doors, inside boxes, front, curb);
--   • walls with openings: glass panes tagged "CareerWindow" (attrs HouseId, Floor, Inward; the
--     storefront's also CarSmash), hinged doors (Search.door, group "Career", attrs HouseId, Kind,
--     Key) and open arches; each split in horizontal bands like Houses' walls;
--   • slabs with holes, straight stair flights (thin treads, so flights can stack), rails;
--   • "CareerInside" boxes, ceiling lights, spot / flood lights and lamp posts (counted);
--   • security cameras ("CareerCamera" heads) and safes ("CareerSafe" models);
--   • Creator Store props fitted to a box (ServerStorage.CreatorStore.Career.<Name>, optional);
--   • terrain paint under paved ground, so grass blades don't grow through lots and floors.
-- Parts, Furniture and Houses are agent T's: required read-only, never changed from here.
--
-- Frame: everything is in the plot's frame `B.frame` (the plot's ground centre; local -Z faces
-- the street, like Houses). Local y = 0 is the ground. Floors are numbered from 0 (the ground
-- storey; a basement is -1) for windows, rooms and inside boxes alike.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Furniture = require(script.Parent.Furniture)
local PropLooks = require(script.Parent.PropLooks)
local OutLooks = require(script.Parent.OutLooks)
local SafeLook = require(script.Parent.Parent.SafeLook)
local Search = require(script.Parent.Parent.Parent.Parent.Search)
local RoomLights = require(script.Parent.Parent.RoomLights)

local Kit = {}

local M = Parts.M
local C = Parts.C
local part, deco = Parts.part, Parts.deco

Kit.GROUP = "Career" -- Search group (Search.reset("Career") shuts and relocks every door)
Kit.EXT_T = 0.8 -- exterior walls: an outer skin and an inner face, 0.4 each (as Houses)
Kit.INT_T = 0.5 -- interior walls
-- Rooms a bit bigger (the owner, 2026-12-15: "and yeah, maybe you can make indoor rooms a big
-- bigger so im not always pushed by inside doors when i open them"). The two rooms in town under
-- seven studs between their walls, each by moving one inside wall, the building's outside as it
-- was:
--   GasStation  the back room 6.35 deep to 7.1 (its PART_Z; the sales floor 14.35 to 13.6)
--   Apartments  each flat's bathroom 6.5 wide to 7.5 (its BACK_X; the bedroom 13.35 to 12.35)
-- false: both to the stud as they were. (Each landmark rolls its own dice, Kit.new's seed: the
-- apartment block furnishes its rooms from them in turn, so with this on its flats are furnished
-- anew, and who's home and which doors upstairs are locked with them; nothing outside it moves.)
Kit.ROOMS_ROOMIER = true
-- The openings' trim (2026-12-14, the same pass as Houses' FACADE; the owner asked for a look
-- over the whole game "to ensure it looks good and not too blocky or simplistic"). A window in
-- an outside wall was a pane between a sill and a head; a door, a leaf under a head. With
-- Kit.FACADE a window in an outside wall has casings down its sides and its sash's bars over the
-- glass (the pane's own children: hidden while Handling marks it "Broken"); a wooden or steel
-- door in an outside wall has casings under its head; a wooden door in an inside wall has a
-- frame through the wall. All of it trim: nothing collides with it, no ray stops on it.
-- false: every landmark's walls exactly as they were.
Kit.FACADE = true
local LAP = 0.04 -- a casing laps this far into its opening (its edge is never flush with the wall's end)
local CASING = 0.4 -- a window's casing, across
-- Each place's loot suits the place (2026-12-15, Shared.Nights.Career's LOOT_REALISTIC; the tables
-- are server Career/LootPlaces). The builders read it here: with it a shop's register is the till
-- itself (a spot of its own, in place of the dressing), a room's spots are marked with what they
-- stand on (Kit.mark), and a place may gain a fixture of its goods (the gas station's safe, the
-- station's gear rack). false: every landmark exactly as it was, off the same dice.
Kit.real = require(game:GetService("ReplicatedStorage").Shared.Nights.Career).LootRealistic == true
Kit.KEY = "Key_CareerHouse"
Kit.KEY_EVIDENCE = "Key_CareerEvidence"
Kit.KEY_VAULT = "Key_CareerVault"
local LOCKED_TEXT = "Locked."

-- The landmarks' own palette (Parts.C has the houses').
Kit.C = {
	Brick = Color3.fromRGB(122, 74, 62),
	DarkBrick = Color3.fromRGB(92, 62, 56),
	Stone = Color3.fromRGB(168, 160, 146),
	PaleStone = Color3.fromRGB(196, 190, 176),
	Plaster = Color3.fromRGB(214, 210, 200),
	Cream = Color3.fromRGB(226, 218, 200),
	Marble = Color3.fromRGB(222, 220, 214),
	Alu = Color3.fromRGB(120, 124, 130),
	DarkAlu = Color3.fromRGB(60, 62, 66),
	Steel = C.Steel,
	Iron = Color3.fromRGB(36, 36, 38),
	Asphalt = Color3.fromRGB(52, 52, 54),
	Concrete = C.Concrete,
	Paving = Color3.fromRGB(150, 144, 132),
	Stripe = Color3.fromRGB(212, 210, 196),
	Hedge = Color3.fromRGB(46, 70, 42),
	Water = Color3.fromRGB(70, 140, 170),
	Carpet = Color3.fromRGB(96, 98, 106),
	Lino = Color3.fromRGB(178, 176, 166),
	PoliceBlue = Color3.fromRGB(40, 70, 130),
	Cold = Color3.fromRGB(226, 236, 255), -- fluorescent / LED white
	Warm = C.Warm,
	Sodium = C.Sodium,
}
local K = Kit.C

export type Rect = { x0: number, x1: number, z0: number, z1: number }
export type Plot = { cf: CFrame, size: Vector2, curb: CFrame?, exit: CFrame? }

-- One opening in a wall. Kinds: "window" (a breakable pane with a sill), "store" (a storefront
-- pane from the floor: CarSmash), "door" (hinged, Search.door), "arch" (an open doorway) and
-- "gap" (an empty hole: the builder fills it through WallSpec.onOpening, e.g. with boards).
export type Op = {
	c: number, -- centre along the wall
	w: number,
	kind: string,
	bottom: number?, -- above the wall's floor
	top: number?,
	label: string?, -- doors: the prompt's object text
	doorKind: string?, -- Front | Back | Inner | Evidence | Vault
	key: string?, -- locked until opened with this (or a lockpick / an axe: Career/Tools)
	leaf: Color3?,
	leafMaterial: Enum.Material?,
	thick: number?,
	style: string?, -- doors: "wood" (default) | "glass" | "bars" | "steel"
	time: number?,
	angle: number?,
	swing: number?, -- inside walls' doors: the side they open to (+1 / -1 along the normal)
	inside: number?, -- inside walls' doors: the side they guard (+1 / -1 along the normal: +z, or +x), Search.door's `inside`
	startOpen: boolean?, -- doors: stand open (and go back to open on a reset)
	sill: boolean?, -- windows and gaps: trim outside (default true)
}

-- What WallSpec.onOpening gets for each opening.
export type OpeningInfo = {
	cf: CFrame, -- world, at the opening's centre in the wall plane; X along the wall, Z = the normal
	w: number,
	h: number,
	outward: Vector3, -- world: out of the building (the +normal for an inside wall)
	floor: number,
	bottom: number, -- local y of its foot
}

export type WallSpec = {
	a: Vector2, -- (x, z) ends; the wall runs along X or along Z
	b: Vector2,
	y0: number, -- the floor it stands on
	h: number,
	floor: number,
	ext: boolean?, -- exterior: two layers, the skin running over the corners (along X)
	out: number?, -- exterior: which side is outside along the wall's normal (+1 / -1)
	t: number?,
	inset: number?, -- interior: trim both ends by this (stop at an exterior wall's inner face)
	color: Color3,
	mat: Enum.Material?,
	inColor: Color3?, -- exterior: the inside face
	inMat: Enum.Material?,
	ops: { Op }?,
	props: { [string]: any }?, -- extra properties for every piece (an invisible wall behind bars)
	onOpening: ((Op, OpeningInfo) -> ())?,
}

export type B = {
	frame: CFrame,
	size: Vector2,
	rng: Random,
	id: string,
	model: Model,
	shell: Folder,
	interior: Folder,
	grounds: Folder,
	security: Folder,
	windowsFolder: Folder,
	doorsFolder: Folder,
	insideFolder: Folder,
	house: { [string]: any },
	openings: { [number]: { Furniture.Opening } },
	lights: number,
	trim: Color3,
	rl: any, -- Career/RoomLights' record of this building (nil with its NIGHT_LIGHTS off)
	boxes: { { [string]: any } }, -- its inside volumes, building-local: its rooms, if it declares none (Kit.lightRoom)
}

-- Opening defaults.
local OPEN = {
	window = { bottom = 2.6, top = 7.6 },
	gap = { bottom = 2.6, top = 7.6 },
	store = { bottom = 0.05, top = 10 },
	door = { bottom = 0, top = 7.6 },
	arch = { bottom = 0, top = 8 },
}

-- Context ---------------------------------------------------------------------------------------------

-- A new building in `plot`. spec: { id, name, kind, tier, floors, basement?, seed }.
function Kit.new(parent: Instance, plot: Plot, spec: { [string]: any }): B
	local model = Parts.model("Landmark_" .. spec.id, parent)
	model:SetAttribute("HouseId", spec.id)
	model:SetAttribute("HouseName", spec.name)
	model:SetAttribute("HouseKind", spec.kind)
	local frame = plot.cf
	local curb = plot.curb
	if not curb then
		-- (no curb from the town: a spot 14 past the plot's front edge, along the road)
		local p = frame * Vector3.new(0, 0, -plot.size.Y / 2 - 14)
		curb = CFrame.lookAt(p, p + frame.RightVector)
	end
	local house: { [string]: any } = {
		id = spec.id,
		name = spec.name,
		model = model,
		kind = spec.kind,
		tier = spec.tier,
		floors = spec.floors,
		basement = spec.basement == true,
		inside = {},
		doors = {},
		doorStates = {},
		windows = {},
		rooms = {},
		corners = {},
		cameras = {},
		guardRoutes = {},
		safes = {},
		posts = {},
		front = frame,
		curb = curb,
		frame = frame,
	}
	local b: B = {
		frame = frame,
		size = plot.size,
		rng = Random.new(spec.seed or 1),
		id = spec.id,
		model = model,
		shell = Parts.folder("Shell", model),
		interior = Parts.folder("Interior", model),
		grounds = Parts.folder("Grounds", model),
		security = Parts.folder("Security", model),
		windowsFolder = Parts.folder("Windows", model),
		doorsFolder = Parts.folder("Doors", model),
		insideFolder = Parts.folder("Inside", model),
		house = house,
		openings = {},
		lights = 0,
		trim = spec.trim or C.Trim,
		rl = nil,
		boxes = {},
	}
	-- (Its room lights and switches: Career/RoomLights, by the building's kind.)
	b.rl = RoomLights.begin(model, { id = spec.id, kind = spec.kind, frame = frame, shell = b.shell })
	return b
end

-- The finished record: a leash over the whole plot unless the building set one, and the plot
-- itself (a rectangle about `cf`, `size` across and deep: Residents' kit.onPlot, whose property a
-- point is on; the leash is its circle, which runs out over the road).
function Kit.finish(b: B): { [string]: any }
	local house = b.house
	if not house.leash then
		local r = math.sqrt((b.size.X / 2) ^ 2 + (b.size.Y / 2) ^ 2) + 2
		house.leash = { center = b.frame.Position, radius = r }
	end
	if not house.plot then
		house.plot = { cf = b.frame, size = b.size }
	end
	-- The building is whole: its lamps are RoomLights' from here, and its switch plates go up.
	if b.rl then
		local big: { CFrame } = {}
		for _, rec in house.rooms do
			for _, cf in rec.big or {} do
				table.insert(big, cf)
			end
		end
		RoomLights.finish(b.rl, { openings = b.openings, spots = big, boxes = b.boxes })
	end
	return house
end

-- Local → world.
function Kit.cf(b: B, x: number, y: number, z: number, yaw: number?): CFrame
	return b.frame * CFrame.new(x, y, z) * CFrame.Angles(0, yaw or 0, 0)
end

function Kit.pos(b: B, x: number, y: number, z: number): Vector3
	return b.frame:PointToWorldSpace(Vector3.new(x, y, z))
end

-- A world CFrame at local (x, y, z) facing local point (tx, tz) (level).
function Kit.facing(b: B, x: number, y: number, z: number, tx: number, tz: number): CFrame
	local p = Kit.pos(b, x, y, z)
	local t = Kit.pos(b, tx, y, tz)
	if (t - p).Magnitude < 0.01 then
		return CFrame.new(p) * (b.frame - b.frame.Position)
	end
	return CFrame.lookAt(p, t)
end

-- A part filling the local box x0..x1 × y0..y1 × z0..z1.
function Kit.box(
	b: B,
	parent: Instance,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	return part(
		parent,
		Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		b.frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		color,
		material,
		props
	)
end

-- The same, decorative (no collisions, queries, touches or shadows).
function Kit.dbox(
	b: B,
	parent: Instance,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	return deco(
		parent,
		Vector3.new(math.abs(x1 - x0), math.abs(y1 - y0), math.abs(z1 - z0)),
		b.frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		color,
		material,
		props
	)
end

-- An upright cylinder standing at local (x, y, z).
function Kit.column(
	b: B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	h: number,
	d: number,
	color: Color3,
	material: Enum.Material?
): Part
	return Parts.post(parent, Kit.pos(b, x, y, z), h, d, color, material)
end

-- Walls ----------------------------------------------------------------------------------------------

local function localPoint(alongX: boolean, line: number, s: number, y: number, out: number): Vector3
	if alongX then
		return Vector3.new(s, y, line + out)
	end
	return Vector3.new(line + out, y, s)
end

-- The wall either side of an opening (Kit.FACADE): how much there is to the next opening or the
-- wall's end, and whether a window hard by shares the post between them.
type Sides = {
	ext: boolean, -- in an outside wall
	roomL: number,
	roomR: number,
	shareL: boolean, -- the window before this one owns the post between them
	shareR: boolean, -- this window owns the post between it and the next
	t: number, -- the wall's thickness
	h: number, -- the wall's height
}

local function windowPane(
	b: B,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	bottom: number,
	top: number,
	floor: number,
	op: Op,
	sides: Sides?
)
	local frame = b.frame
	local w = s1 - s0
	local h = top - bottom
	local mid = (s0 + s1) / 2
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local center = localPoint(alongX, line, mid, y0 + bottom + h / 2, 0)
	local pane = part(b.windowsFolder, Vector3.new(w, h, 0.2), frame * CFrame.new(center) * rot, C.Glass, M.Glass, {
		Name = if op.kind == "store" then "Storefront" else "Window",
		Transparency = if op.kind == "store" then 0.62 else 0.55,
		CastShadow = false,
	})
	CollectionService:AddTag(pane, "CareerWindow")
	pane:SetAttribute("HouseId", b.id)
	pane:SetAttribute("Floor", floor)
	local inward = if alongX then Vector3.new(0, 0, -outward) else Vector3.new(-outward, 0, 0)
	pane:SetAttribute("Inward", frame:VectorToWorldSpace(inward))
	if op.kind == "store" then
		pane:SetAttribute("CarSmash", true)
	end
	table.insert(b.house.windows, pane)
	local function at(s: number, y: number, out: number): CFrame
		return frame * CFrame.new(localPoint(alongX, line, s, y, out)) * rot
	end
	if op.kind == "store" then
		-- Aluminium rails top and bottom, outside (the mullions are the building's: see storefront).
		deco(b.shell, Vector3.new(w, 0.3, 0.5), at(mid, y0 + bottom + 0.1, outward * 0.3), K.DarkAlu, M.Metal)
		deco(b.shell, Vector3.new(w, 0.4, 0.5), at(mid, y0 + top - 0.15, outward * 0.3), K.DarkAlu, M.Metal)
	elseif op.sill ~= false then
		deco(b.shell, Vector3.new(w + 0.8, 0.3, 0.7), at(mid, y0 + bottom - 0.15, outward * 0.55), b.trim, M.Concrete)
		deco(b.shell, Vector3.new(w + 0.8, 0.45, 0.35), at(mid, y0 + top + 0.22, outward * 0.5), b.trim, M.Concrete)
		if Kit.FACADE and sides and sides.ext then
			local cy = y0 + bottom + h / 2
			-- Casings down both sides, between the sill and the head, as wide as there's wall for.
			-- Two windows hard by each other share one post: the first one's.
			local function casing(wide: number, s: number)
				deco(
					b.shell,
					Vector3.new(wide, h, 0.3),
					at(s, cy, outward * 0.5),
					b.trim,
					M.Concrete,
					{ Name = "Casing" }
				)
			end
			if not sides.shareL and sides.roomL > 0.15 then
				local wide = math.min(CASING, sides.roomL)
				casing(wide + LAP, s0 - wide / 2 + LAP / 2)
			end
			if sides.shareR then
				casing(sides.roomR + LAP * 2, s1 + sides.roomR / 2)
			elseif sides.roomR > 0.15 then
				local wide = math.min(CASING, sides.roomR)
				casing(wide + LAP, s1 + wide / 2 - LAP / 2)
			end
			-- The sash: a rail across the glass (two in a tall window) and an upright every 3.5 or
			-- so in one wider than that. The pane's own children: gone with the glass (Handling
			-- marks a pane "Broken" when it's broken or cut out, and clears the mark in the morning).
			local bars: { BasePart } = {}
			local rails = if h > 7 then 2 else 1
			for i = 1, rails do
				local y = y0 + bottom + h * i / (rails + 1)
				table.insert(
					bars,
					deco(pane, Vector3.new(w, 0.2, 0.3), at(mid, y, 0), b.trim, M.SmoothPlastic, { Name = "Sash" })
				)
			end
			local ups = if w > 3.5 then math.max(1, math.floor(w / 3.5 + 0.5) - 1) else 0
			for i = 1, ups do
				local sx = s0 + w * i / (ups + 1)
				table.insert(
					bars,
					deco(pane, Vector3.new(0.14, h, 0.28), at(sx, cy, 0), b.trim, M.SmoothPlastic, { Name = "Sash" })
				)
			end
			pane:GetAttributeChangedSignal("Broken"):Connect(function()
				local gone = pane:GetAttribute("Broken") == true
				for _, bar in bars do
					bar.Transparency = if gone then 1 else 0
				end
			end)
		end
	end
end

-- A sill and a head outside an empty gap (as a window's).
local function gapTrim(
	b: B,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	bottom: number,
	top: number
)
	local w = s1 - s0
	local mid = (s0 + s1) / 2
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local function at(s: number, y: number, out: number): CFrame
		return b.frame * CFrame.new(localPoint(alongX, line, s, y, out)) * rot
	end
	if bottom > 0.5 then
		deco(b.shell, Vector3.new(w + 0.8, 0.3, 0.7), at(mid, y0 + bottom - 0.15, outward * 0.55), b.trim, M.Wood)
	end
	deco(b.shell, Vector3.new(w + 0.8, 0.45, 0.35), at(mid, y0 + top + 0.22, outward * 0.5), b.trim, M.Wood)
end

local function doorLeaf(
	b: B,
	alongX: boolean,
	line: number,
	outward: number,
	s0: number,
	s1: number,
	y0: number,
	top: number,
	op: Op,
	sides: Sides?
): (Model, any)
	local frame = b.frame
	local along = if alongX then Vector3.xAxis else Vector3.zAxis
	-- The side it opens to: inside for an outside wall; op.swing (+1 / -1 along the wall's
	-- normal, default +1) for an inside one.
	local into = if outward ~= 0 then -outward else (op.swing or 1)
	local inward = if alongX then Vector3.new(0, 0, into) else Vector3.new(into, 0, 0)
	-- Hinge at the end that makes a positive swing open that way (Houses' rule).
	local dv = Vector3.new(along.Z, 0, -along.X)
	local hingeAtStart = dv:Dot(inward) > 0
	local hs = if hingeAtStart then s0 + 0.05 else s1 - 0.05
	local leafW = (s1 - s0) - 0.2
	local leafH = top - 0.1
	local mid = (s0 + s1) / 2
	local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local style = op.style or "wood"
	local kind = op.doorKind or "Inner"
	local name = if kind == "Front"
		then "FrontDoor"
		elseif kind == "Back" then "BackDoor"
		elseif kind == "Vault" then "VaultDoor"
		elseif kind == "Evidence" then "EvidenceDoor"
		else "Door"
	local m = Parts.model(name, b.doorsFolder)
	local thick = op.thick or (if style == "steel" then 0.6 else 0.3)
	local leafCf = frame * CFrame.new(localPoint(alongX, line, mid, y0 + leafH / 2 + 0.02, 0)) * rot
	local leafColor = op.leaf
		or (if style == "glass" then C.Glass elseif style == "steel" then K.Steel else Color3.fromRGB(110, 76, 56))
	local leafMat = op.leafMaterial
		or (if style == "glass" then M.Glass elseif style == "steel" or style == "bars" then M.Metal else M.Wood)
	local leaf = part(m, Vector3.new(leafW, leafH, thick), leafCf, leafColor, leafMat, { Name = "Leaf" })
	m.PrimaryPart = leaf
	local function onLeaf(x: number, y: number, z: number): CFrame
		return leafCf * CFrame.new(x, y, z)
	end
	if style == "glass" then
		leaf.Transparency = 0.45
		leaf.CastShadow = false
		-- An aluminium frame round the glass, and a push bar.
		for _, sx in { -1, 1 } do
			deco(m, Vector3.new(0.35, leafH, thick + 0.06), onLeaf(sx * (leafW / 2 - 0.175), 0, 0), K.DarkAlu, M.Metal)
		end
		for _, sy in { -1, 1 } do
			deco(m, Vector3.new(leafW, 0.4, thick + 0.06), onLeaf(0, sy * (leafH / 2 - 0.2), 0), K.DarkAlu, M.Metal)
		end
		deco(m, Vector3.new(leafW - 0.8, 0.25, 0.25), onLeaf(0, -0.6, 0.35), K.Alu, M.Metal)
		deco(m, Vector3.new(leafW - 0.8, 0.25, 0.25), onLeaf(0, -0.6, -0.35), K.Alu, M.Metal)
	elseif style == "bars" then
		-- A barred cell door: the leaf is an invisible slab (it blocks; the prompt sits on it).
		leaf.Transparency = 1
		leaf.CastShadow = false
		local n = math.max(3, math.floor(leafW / 0.55))
		for i = 0, n do
			local x = -leafW / 2 + 0.12 + (leafW - 0.24) * i / n
			deco(m, Vector3.new(0.16, leafH, 0.16), onLeaf(x, 0, 0), K.Iron, M.Metal)
		end
		for _, y in { -leafH / 2 + 0.15, 0, leafH / 2 - 0.15 } do
			deco(m, Vector3.new(leafW, 0.25, 0.22), onLeaf(0, y, 0), K.Iron, M.Metal)
		end
	elseif style == "steel" then
		-- A vault-like steel leaf: a wheel and bolts on the outside face.
		local wheel = deco(m, Vector3.new(0.3, 1.6, 1.6), onLeaf(0, 0.6, -(thick / 2 + 0.15)), K.Steel, M.Metal)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.CFrame = onLeaf(0, 0.6, -(thick / 2 + 0.15)) * CFrame.Angles(0, math.pi / 2, 0)
		for _, sy in { -1, 1 } do
			deco(
				m,
				Vector3.new(leafW - 0.4, 0.3, 0.1),
				onLeaf(0, sy * (leafH / 2 - 0.5), -(thick / 2 + 0.05)),
				K.Alu,
				M.Metal
			)
		end
	else
		-- Panels on both faces.
		for _, sz in { -1, 1 } do
			for _, py in { leafH * 0.22, -leafH * 0.2 } do
				deco(
					m,
					Vector3.new(leafW - 1, leafH * 0.32, 0.06),
					onLeaf(0, py, sz * (thick / 2 + 0.02)),
					leafColor:Lerp(Color3.new(), 0.12),
					leafMat
				)
			end
		end
	end
	if style ~= "bars" then
		local knobS = if hingeAtStart then s1 - 0.5 else s0 + 0.5
		for _, side in { -1, 1 } do
			local ball = deco(
				m,
				Vector3.new(0.35, 0.35, 0.35),
				frame * CFrame.new(localPoint(alongX, line, knobS, y0 + 3.4, side * (thick / 2 + 0.1))),
				C.Steel,
				M.Metal
			)
			ball.Shape = Enum.PartType.Ball
		end
	end
	local hinge = frame * CFrame.new(localPoint(alongX, line, hs, y0, 0))
	RoomLights.door(b.rl, hinge.Position, leafW, leafCf.Position)
	-- The side it guards (Search.door's `inside`: a locked one opens from there with no key): the
	-- building, for an outside door; the room op.inside names, for an inside one. (A cell's door
	-- names none: it's there to keep someone in.)
	local guards = if outward ~= 0 then -outward else op.inside
	local guardsDir: Vector3? = nil
	if guards then
		guardsDir = frame:VectorToWorldSpace(if alongX then Vector3.new(0, 0, guards) else Vector3.new(guards, 0, 0))
	end
	local state = Search.door(m, hinge, {
		group = Kit.GROUP,
		label = op.label or "Door",
		angle = op.angle or 95,
		key = op.key,
		lockedText = LOCKED_TEXT,
		noise = if style == "steel" then 22 else 14,
		time = op.time or (if style == "steel" then 1.8 else nil),
		startOpen = op.startOpen,
		inside = guardsDir,
	})
	m:SetAttribute("HouseId", b.id)
	m:SetAttribute("Kind", kind)
	if op.key then
		m:SetAttribute("Key", op.key)
	end
	table.insert(b.house.doors, m)
	table.insert(b.house.doorStates, state)
	-- Head trim outside an exterior door.
	if outward ~= 0 and style ~= "bars" then
		deco(
			b.shell,
			Vector3.new((s1 - s0) + 0.9, 0.5, 0.35),
			frame * CFrame.new(localPoint(alongX, line, mid, y0 + top + 0.25, outward * 0.5)) * rot,
			b.trim,
			M.Concrete
		)
	end
	if Kit.FACADE and sides and (style == "wood" or (style == "steel" and outward ~= 0)) then
		local function post(s: number, wide: number, deep: number, out: number, color: Color3, material: Enum.Material)
			deco(
				b.shell,
				Vector3.new(wide, top, deep),
				frame * CFrame.new(localPoint(alongX, line, s, y0 + top / 2, out)) * rot,
				color,
				material,
				{ Name = "Casing" }
			)
		end
		if outward ~= 0 then
			-- Outside: casings under the head trim, as wide as there's wall for.
			local side = 0.45
			if sides.roomL > 0.15 then
				local wide = math.min(side, sides.roomL)
				post(s0 - wide / 2 + LAP / 2, wide + LAP, 0.3, outward * 0.5, b.trim, M.Concrete)
			end
			if sides.roomR > 0.15 then
				local wide = math.min(side, sides.roomR)
				post(s1 + wide / 2 - LAP / 2, wide + LAP, 0.3, outward * 0.5, b.trim, M.Concrete)
			end
		else
			-- Inside: a frame through the wall, proud of both its faces, a shade off the leaf's.
			local wide = 0.3
			local deep = sides.t + 0.14
			local _, _, value = leafColor:ToHSV()
			local color = if value < 0.45
				then leafColor:Lerp(Color3.new(1, 1, 1), 0.12)
				else leafColor:Lerp(Color3.new(), 0.25)
			local l, r = sides.roomL > wide - LAP, sides.roomR > wide - LAP
			if l then
				post(s0 - wide / 2 + LAP, wide, deep, 0, color, M.Wood)
			end
			if r then
				post(s1 + wide / 2 - LAP, wide, deep, 0, color, M.Wood)
			end
			if top < sides.h - wide then
				local a = if l then s0 - wide + LAP else s0
				local z = if r then s1 + wide - LAP else s1
				deco(
					b.shell,
					Vector3.new(z - a, wide, deep),
					frame * CFrame.new(localPoint(alongX, line, (a + z) / 2, y0 + top + wide / 2 - LAP, 0)) * rot,
					color,
					M.Wood,
					{ Name = "Casing" }
				)
			end
		end
	end
	return m, state
end

-- A wall along X or Z with its openings. Records each opening for the furnisher (B.openings).
function Kit.wall(b: B, w: WallSpec): { Model }
	local alongX = math.abs(w.a.Y - w.b.Y) < 1e-3
	local line = if alongX then w.a.Y else w.a.X
	local s0 = if alongX then math.min(w.a.X, w.b.X) else math.min(w.a.Y, w.b.Y)
	local s1 = if alongX then math.max(w.a.X, w.b.X) else math.max(w.a.Y, w.b.Y)
	local ext = w.ext == true
	local t = w.t or (if ext then Kit.EXT_T else Kit.INT_T)
	local outward = if ext then (w.out or (if line >= 0 then 1 else -1)) else 0
	if w.inset then
		s0 += w.inset
		s1 -= w.inset
	end
	-- Layers: { offset from the line along the normal, thickness, lo, hi, color, material }.
	type Layer = { off: number, th: number, lo: number, hi: number, color: Color3, mat: Enum.Material }
	local layers: { Layer } = {}
	local mat = w.mat or M.SmoothPlastic
	if ext then
		local half = t / 2
		local lo, hi = s0, s1
		if alongX then
			lo, hi = s0 - half, s1 + half
		end
		table.insert(layers, { off = outward * half / 2, th = half, lo = lo, hi = hi, color = w.color, mat = mat })
		local ilo, ihi = s0, s1
		if alongX then
			ilo, ihi = s0 + half, s1 - half
		end
		table.insert(layers, {
			off = -outward * half / 2,
			th = half,
			lo = ilo,
			hi = ihi,
			color = w.inColor or w.color,
			mat = w.inMat or M.SmoothPlastic,
		})
	else
		table.insert(layers, { off = 0, th = t, lo = s0, hi = s1, color = w.color, mat = mat })
	end
	local fullLo, fullHi = math.huge, -math.huge
	for _, L in layers do
		fullLo, fullHi = math.min(fullLo, L.lo), math.max(fullHi, L.hi)
	end
	local frame = b.frame
	local function piece(a0: number, a1: number, ya: number, yb: number)
		if yb - ya < 0.05 then
			return
		end
		for _, L in layers do
			local lo, hi = math.max(a0, L.lo), math.min(a1, L.hi)
			if hi - lo > 0.05 then
				local mid = (lo + hi) / 2
				local size, pos
				if alongX then
					size = Vector3.new(hi - lo, yb - ya, L.th)
					pos = Vector3.new(mid, w.y0 + (ya + yb) / 2, line + L.off)
				else
					size = Vector3.new(L.th, yb - ya, hi - lo)
					pos = Vector3.new(line + L.off, w.y0 + (ya + yb) / 2, mid)
				end
				local props = { Name = "Wall" }
				for k, v in w.props or {} do
					props[k] = v
				end
				part(b.shell, size, frame * CFrame.new(pos), L.color, L.mat, props)
			end
		end
	end
	local ops = table.clone(w.ops or {})
	table.sort(ops, function(p: Op, q: Op)
		return p.c < q.c
	end)
	local h = w.h
	local cuts = { 0, h }
	type Span = { a0: number, a1: number, y0: number, y1: number }
	local spans: { Span } = {}
	local list = b.openings[w.floor]
	if not list then
		list = {}
		b.openings[w.floor] = list
	end
	local doors: { Model } = {}
	-- (Kit.FACADE: a window with trim of its own, whose casing a neighbour leaves room for.)
	local function trimmed(o: Op?): boolean
		return o ~= nil and o.kind == "window" and o.sill ~= false
	end
	for i, op in ops do
		local dims = OPEN[op.kind] or OPEN.arch
		local bottom = op.bottom or dims.bottom
		local top = math.min(op.top or dims.top, h)
		local a0, a1 = op.c - op.w / 2, op.c + op.w / 2
		local before, after = ops[i - 1], ops[i + 1]
		local roomL = if before then a0 - (before.c + before.w / 2) else a0 - s0
		local roomR = if after then (after.c - after.w / 2) - a1 else s1 - a1
		local sides: Sides = {
			ext = ext,
			roomL = roomL,
			roomR = roomR,
			shareL = false,
			shareR = false,
			t = t,
			h = h,
		}
		if op.kind == "window" then
			-- Two trimmed windows closer than two casings: one post, the first one's.
			sides.shareL = trimmed(before) and roomL < CASING * 2 + 0.05
			sides.shareR = trimmed(after) and roomR < CASING * 2 + 0.05
		elseif op.kind == "door" then
			-- A door leaves a window beside it its casing.
			if trimmed(before) then
				sides.roomL = roomL - CASING - 0.02
			end
			if trimmed(after) then
				sides.roomR = roomR - CASING - 0.02
			end
		end
		table.insert(spans, { a0 = a0, a1 = a1, y0 = bottom, y1 = top })
		for _, y in { bottom, top } do
			if y > 0.01 and y < h - 0.01 and not table.find(cuts, y) then
				table.insert(cuts, y)
			end
		end
		local fkind = op.kind
		if fkind == "store" then
			fkind = "window"
		elseif fkind == "gap" then
			fkind = if bottom < 0.5 then "arch" elseif top - bottom < 3.5 then "small" else "window"
		elseif fkind == "window" and top - bottom < 3.5 then
			fkind = "small"
		end
		table.insert(list, {
			axis = if alongX then "z" else "x",
			c = line,
			a0 = a0,
			a1 = a1,
			kind = fkind,
			bottom = bottom,
		})
		if op.kind == "window" or op.kind == "store" then
			windowPane(
				b,
				alongX,
				line,
				if outward == 0 then 1 else outward,
				a0,
				a1,
				w.y0,
				bottom,
				top,
				w.floor,
				op,
				sides
			)
		elseif op.kind == "door" then
			local m = doorLeaf(b, alongX, line, outward, a0, a1, w.y0, top, op, sides)
			table.insert(doors, m)
		elseif op.kind == "gap" and op.sill ~= false and outward ~= 0 then
			gapTrim(b, alongX, line, outward, a0, a1, w.y0, bottom, top)
		end
		if w.onOpening then
			local rot = if alongX then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
			local n = if alongX then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0)
			local sign = if outward ~= 0 then outward else 1
			w.onOpening(op, {
				cf = frame * CFrame.new(localPoint(alongX, line, op.c, w.y0 + (bottom + top) / 2, 0)) * rot,
				w = op.w,
				h = top - bottom,
				outward = frame:VectorToWorldSpace(n * sign),
				floor = w.floor,
				bottom = w.y0 + bottom,
			})
		end
	end
	table.sort(cuts)
	for i = 1, #cuts - 1 do
		local ya, yb = cuts[i], cuts[i + 1]
		local cursor = fullLo
		for _, sp in spans do
			if sp.y0 <= ya + 1e-3 and sp.y1 >= yb - 1e-3 then
				piece(cursor, sp.a0, ya, yb)
				cursor = math.max(cursor, sp.a1)
			end
		end
		piece(cursor, fullHi, ya, yb)
	end
	return doors
end

-- The four outside walls of a w × d box centred on (cx, cz), one storey. `ops` per side:
-- { front (-Z), back (+Z), left (-X), right (+X) }.
function Kit.shell(
	b: B,
	cx: number,
	cz: number,
	w: number,
	d: number,
	y0: number,
	h: number,
	floor: number,
	color: Color3,
	mat: Enum.Material,
	inColor: Color3,
	ops: { front: { Op }?, back: { Op }?, left: { Op }?, right: { Op }? }
)
	local x0, x1, z0, z1 = cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2
	local function W(a: Vector2, bb: Vector2, out: number, o: { Op }?)
		Kit.wall(b, {
			a = a,
			b = bb,
			y0 = y0,
			h = h,
			floor = floor,
			ext = true,
			out = out,
			color = color,
			mat = mat,
			inColor = inColor,
			ops = o,
		})
	end
	W(Vector2.new(x0, z0), Vector2.new(x1, z0), -1, ops.front)
	W(Vector2.new(x0, z1), Vector2.new(x1, z1), 1, ops.back)
	W(Vector2.new(x0, z0), Vector2.new(x0, z1), -1, ops.left)
	W(Vector2.new(x1, z0), Vector2.new(x1, z1), 1, ops.right)
end

-- Slabs, stairs, rails ----------------------------------------------------------------------------------

-- A horizontal slab over local x0..x1 × z0..z1, top at yTop, minus the `holes`.
function Kit.slab(
	b: B,
	parent: Instance,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	yTop: number,
	thick: number,
	color: Color3,
	material: Enum.Material?,
	holes: { Rect }?,
	props: { [string]: any }?
)
	local xs, zs = { x0, x1 }, { z0, z1 }
	local hs: { Rect } = {}
	for _, h in holes or {} do
		local r = {
			x0 = math.max(h.x0, x0),
			x1 = math.min(h.x1, x1),
			z0 = math.max(h.z0, z0),
			z1 = math.min(h.z1, z1),
		}
		if r.x1 - r.x0 > 0.05 and r.z1 - r.z0 > 0.05 then
			table.insert(hs, r)
			for _, v in { r.x0, r.x1 } do
				if not table.find(xs, v) then
					table.insert(xs, v)
				end
			end
			for _, v in { r.z0, r.z1 } do
				if not table.find(zs, v) then
					table.insert(zs, v)
				end
			end
		end
	end
	table.sort(xs)
	table.sort(zs)
	local function inHole(x: number, z: number): boolean
		for _, r in hs do
			if x > r.x0 and x < r.x1 and z > r.z0 and z < r.z1 then
				return true
			end
		end
		return false
	end
	local p = props or { Name = "Slab" }
	for j = 1, #zs - 1 do
		local za, zb = zs[j], zs[j + 1]
		if zb - za > 0.05 then
			local runStart: number? = nil
			local runEnd = 0
			for i = 1, #xs - 1 do
				local xa, xb = xs[i], xs[i + 1]
				if inHole((xa + xb) / 2, (za + zb) / 2) then
					if runStart then
						Kit.box(
							b,
							parent,
							runStart,
							runEnd,
							yTop - thick,
							yTop,
							za,
							zb,
							color,
							material,
							table.clone(p)
						)
						runStart = nil
					end
				else
					if not runStart then
						runStart = xa
					end
					runEnd = xb
				end
			end
			if runStart then
				Kit.box(b, parent, runStart, runEnd, yTop - thick, yTop, za, zb, color, material, table.clone(p))
			end
		end
	end
	-- (Low over the ground: no grass blades up through it, at its edges either.)
	if yTop < 3 and yTop > -1 and yTop - thick < 1.5 then
		Kit.paint(b, math.min(x0, x1), math.min(z0, z1), math.max(x0, x1), math.max(z0, z1), M.Ground, true)
	end
end

-- A straight flight over `r` from y0 up to y1, rising toward `dir` ("+x" | "-x" | "+z" | "-z"),
-- in `n` steps. The last step's top is y1 (flush with the floor it reaches). Treads are two
-- rises deep (so flights can stack a storey apart); `solid` builds each step down to y0.
function Kit.stairs(
	b: B,
	parent: Instance,
	r: Rect,
	y0: number,
	y1: number,
	dir: string,
	n: number,
	color: Color3,
	material: Enum.Material?,
	solid: boolean?,
	skip: { [number]: boolean }?, -- steps left out (a collapsed section)
	look: { plain: boolean?, kerb: number? }? -- (the joinery: `plain` none, `kerb` a string that thick)
)
	local rise = (y1 - y0) / n
	local alongX = dir == "+x" or dir == "-x"
	local len = if alongX then r.x1 - r.x0 else r.z1 - r.z0
	local run = len / n
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "stairs": a nosing on every tread and a string board
	-- down each side, PropLooks'. The blocks below are what's walked on, as they were.)
	if not (look and look.plain) then
		local f = if dir == "+x"
			then Kit.cf(b, r.x0, y0, (r.z0 + r.z1) / 2, 0)
			elseif dir == "-x" then Kit.cf(b, r.x1, y0, (r.z0 + r.z1) / 2, math.pi)
			elseif dir == "+z" then Kit.cf(b, (r.x0 + r.x1) / 2, y0, r.z0, -math.pi / 2)
			else Kit.cf(b, (r.x0 + r.x1) / 2, y0, r.z1, math.pi / 2)
		local wide = if alongX then r.z1 - r.z0 else r.x1 - r.x0
		PropLooks.steps(parent, f, n, rise, run, wide, color, material or M.Concrete, skip, look and look.kerb)
	end
	for i = 1, n do
		local top = y0 + rise * i
		local th = if solid then top - y0 else math.min(rise * 2, top - y0)
		local a0, a1
		if dir == "+x" then
			a0, a1 = r.x0 + (i - 1) * run, r.x0 + i * run
		elseif dir == "-x" then
			a0, a1 = r.x1 - i * run, r.x1 - (i - 1) * run
		elseif dir == "+z" then
			a0, a1 = r.z0 + (i - 1) * run, r.z0 + i * run
		else
			a0, a1 = r.z1 - i * run, r.z1 - (i - 1) * run
		end
		if skip and skip[i] then
			continue
		elseif alongX then
			Kit.box(b, parent, a0, a1, top - th, top, r.z0, r.z1, color, material, { Name = "Step" })
		else
			Kit.box(b, parent, r.x0, r.x1, top - th, top, a0, a1, color, material, { Name = "Step" })
		end
	end
end

-- A rail from local (ax, az) to (bx, bz) on a floor at y, 3.4 high: a balustrade (PropLooks',
-- with Shared.CareerLooks' NEW_HOUSE_PROPS and its "stairs": `style` "turned" | "iron" | "worn",
-- plain square balusters without), else the solid low wall with a cap it was.
function Kit.rail(
	b: B,
	parent: Instance,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	y: number,
	color: Color3,
	style: string?
)
	local h = 3.4
	if PropLooks.rail(parent, b.frame, ax, az, bx, bz, y, color, true, true, { h = h, style = style, once = true }) then
		return
	end
	if math.abs(az - bz) < 1e-3 then
		Kit.box(b, parent, math.min(ax, bx), math.max(ax, bx), y, y + h - 0.2, az - 0.15, az + 0.15, color, M.Wood, {
			Name = "Rail",
		})
		Kit.dbox(
			b,
			parent,
			math.min(ax, bx),
			math.max(ax, bx),
			y + h - 0.2,
			y + h,
			az - 0.25,
			az + 0.25,
			color:Lerp(Color3.new(), 0.25),
			M.Wood
		)
	else
		Kit.box(b, parent, ax - 0.15, ax + 0.15, y, y + h - 0.2, math.min(az, bz), math.max(az, bz), color, M.Wood, {
			Name = "Rail",
		})
		Kit.dbox(
			b,
			parent,
			ax - 0.25,
			ax + 0.25,
			y + h - 0.2,
			y + h,
			math.min(az, bz),
			math.max(az, bz),
			color:Lerp(Color3.new(), 0.25),
			M.Wood
		)
	end
end

-- The balusters and the newel under a raked handrail that runs beside a flight of `Kit.stairs`
-- (same `dir`, `n`, y0 and y1) on the line `line` across it, `h` over the flight's foot at its
-- foot. (PropLooks', with "stairs" on; nothing without.)
function Kit.banister(
	b: B,
	parent: Instance,
	r: Rect,
	line: number,
	y0: number,
	y1: number,
	dir: string,
	n: number,
	h: number,
	color: Color3
)
	local alongX = dir == "+x" or dir == "-x"
	local len = if alongX then r.x1 - r.x0 else r.z1 - r.z0
	local f = if dir == "+x"
		then Kit.cf(b, r.x0, y0, line, 0)
		elseif dir == "-x" then Kit.cf(b, r.x1, y0, line, math.pi)
		elseif dir == "+z" then Kit.cf(b, line, y0, r.z0, -math.pi / 2)
		else Kit.cf(b, line, y0, r.z1, math.pi / 2)
	PropLooks.banister(parent, f, n, (y1 - y0) / n, len / n, h, color)
end

-- Spots, rooms, inside boxes -------------------------------------------------------------------------

function Kit.inside(
	b: B,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	floor: number,
	attrs: { [string]: any }?
): Part
	local p = Kit.box(b, b.insideFolder, x0, x1, y0, y1, z0, z1, Color3.new(1, 1, 1), M.SmoothPlastic, {
		Name = "Inside",
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
	CollectionService:AddTag(p, "CareerInside")
	p:SetAttribute("HouseId", b.id)
	p:SetAttribute("Floor", floor)
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	table.insert(b.house.inside, p)
	table.insert(b.boxes, {
		floor = floor,
		x0 = math.min(x0, x1),
		x1 = math.max(x0, x1),
		y0 = math.min(y0, y1),
		y1 = math.max(y0, y1),
		z0 = math.min(z0, z1),
		z1 = math.max(z0, z1),
	})
	return p
end

-- One of the building's rooms, for its lights and its switch (Career/RoomLights.room: a rectangle
-- on its walls' lines, y0 its floor and y1 its ceiling; `on` / `plate` to differ from the
-- building's kind). A building that names none has its inside volumes for rooms. Nothing with
-- RoomLights' NIGHT_LIGHTS off.
function Kit.lightRoom(b: B, spec: { [string]: any })
	RoomLights.room(b.rl, spec)
end

export type Room = {
	name: string,
	loot: { CFrame },
	big: { CFrame },
	people: { CFrame },
	floor: number,
	marks: { [number]: string }?, -- (Kit.mark: what its loot spots stand on, by their index)
}

-- What loot spots stand on (Kit.real: Career/LootPlaces stocks a room by it). The last `count`
-- spots (1) put on `list` are on `on` ("shelf", "cooler", "register"...): call it after a
-- fixture's spots go in. The room made from the list carries the marks (room.marks). No dice,
-- nothing built; with Kit.real off, nothing at all.
local MARKS: { [{ CFrame }]: { [number]: string } } = setmetatable({}, { __mode = "k" }) :: any
function Kit.mark(list: { CFrame }, on: string, count: number?)
	if not Kit.real then
		return
	end
	local m = MARKS[list]
	if not m then
		m = {}
		MARKS[list] = m
	end
	for i = math.max(1, #list - (count or 1) + 1), #list do
		m[i] = on
	end
end

function Kit.room(b: B, name: string, floor: number, loot: { CFrame }?, people: { CFrame }?, big: { CFrame }?): Room
	local room: Room = { name = name, loot = loot or {}, big = big or {}, people = people or {}, floor = floor }
	if loot and MARKS[loot] then
		room.marks = MARKS[loot]
	end
	table.insert(b.house.rooms, room)
	return room
end

function Kit.corner(b: B, x: number, y: number, z: number)
	table.insert(b.house.corners, Kit.pos(b, x, y, z))
end

-- A patrol loop of local (x, z) points on a floor at y.
function Kit.route(b: B, y: number, pts: { { number } })
	local route = {}
	for _, p in pts do
		table.insert(route, Kit.pos(b, p[1], y, p[2]))
	end
	table.insert(b.house.guardRoutes, route)
end

-- Append spots from one list to another.
function Kit.add(into: { CFrame }, from: { CFrame }?, max: number?)
	local n = 0
	for _, cf in from or {} do
		if max and n >= max then
			break
		end
		table.insert(into, cf)
		n += 1
	end
end

-- Lay a room out with Furniture's layout for `kind` (T's furnisher, read-only), clear of `blocked`
-- rects. Room bounds are wall centre lines (frame-local), the floor at y.
function Kit.furnish(
	b: B,
	parent: Instance,
	kind: string,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	y: number,
	floor: number,
	blocked: { Rect }?
): { loot: { CFrame }, big: { CFrame }, people: { CFrame } }
	local room = { name = kind, kind = kind, x0 = x0, x1 = x1, z0 = z0, z1 = z1, y = y, floor = floor }
	local ok, res = pcall(Furniture.furnish, parent, b.frame, room :: any, b.openings[floor] or {}, blocked, b.rng)
	if ok and typeof(res) == "table" then
		return { loot = res.loot or {}, big = res.big or {}, people = res.people or {} }
	end
	warn("[Career] landmark " .. b.id .. ": furnishing a " .. kind .. " failed: " .. tostring(res))
	return { loot = {}, big = {}, people = {} }
end

-- One of Furniture's pieces (builders.<kind>) at local (x, y, z), front turned to `yaw`
-- (0 = facing -Z; math.pi = facing +Z; -math.pi / 2 = facing +X; math.pi / 2 = facing -X).
function Kit.piece(
	b: B,
	parent: Instance,
	kind: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	opts: { [string]: any }?
): { loot: { CFrame }, big: { CFrame } }
	local build = Furniture.builders and Furniture.builders[kind]
	if not build then
		return { loot = {}, big = {} }
	end
	local ok, res = pcall(build, parent, Kit.cf(b, x, y, z, yaw), b.rng, opts or {})
	if ok and typeof(res) == "table" then
		return { loot = res.loot or {}, big = res.big or {} }
	end
	return { loot = {}, big = {} }
end

-- Loot spots in a grid on a surface: nx × nz over w × d centred on the local CFrame `cf`.
function Kit.grid(cf: CFrame, w: number, d: number, nx: number, nz: number, into: { CFrame }, rng: Random?)
	for i = 1, nx do
		for j = 1, nz do
			local x = if nx == 1 then 0 else -w / 2 + w * (i - 0.5) / nx
			local z = if nz == 1 then 0 else -d / 2 + d * (j - 0.5) / nz
			local yaw = if rng then rng:NextNumber(-0.25, 0.25) else 0
			table.insert(into, cf * CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0))
		end
	end
end

-- Creator Store props ---------------------------------------------------------------------------------

-- ServerStorage.CreatorStore.Career.<name>, cloned, stripped, anchored, scaled to fit inside a box
-- of `size` and set down with its base centre on `cf` (front = -Z). Nil when it isn't stocked.
function Kit.store(name: string, parent: Instance, cf: CFrame, size: Vector3): Model?
	local tpl = Parts.template("Career/" .. name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	Parts.strip(m)
	local any = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			any = true
		end
	end
	if not any then
		m:Destroy()
		return nil
	end
	local _, s = m:GetBoundingBox()
	local k = math.min(size.X / math.max(s.X, 0.05), size.Y / math.max(s.Y, 0.05), size.Z / math.max(s.Z, 0.05))
	if k > 0 and math.abs(k - 1) > 1e-3 then
		m:ScaleTo(m:GetScale() * k)
	end
	local box, s2 = m:GetBoundingBox()
	local base = m:GetPivot():ToObjectSpace(box * CFrame.new(0, -s2.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-base.Position))
	m.Parent = parent
	return m
end

-- The top of a fitted store model, in world space (loot goes on it).
function Kit.topOf(m: Model): number
	local box, s = m:GetBoundingBox()
	return box.Position.Y + s.Y / 2
end

-- Lights -------------------------------------------------------------------------------------------------

-- A ceiling fixture at local (x, yCeil, z): a glowing panel (or a dark one when off) and a
-- PointLight. Shadows default on (so it doesn't light the rooms beyond the walls).
function Kit.ceiling(
	b: B,
	parent: Instance,
	x: number,
	yCeil: number,
	z: number,
	range: number,
	opts: { [string]: any }?
): PointLight?
	local o = opts or {}
	local on = o.on ~= false
	if RoomLights.wired(b.rl) then
		on = true -- (every fixture is built whole: whether it's lit is its room's switch, RoomLights')
	end
	local size = o.panel or Vector3.new(3.6, 0.15, 1.6)
	local color = o.color or Color3.fromRGB(255, 220, 182)
	-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "lights": a tray round a panel; round a block, the
	-- mansion's, a chandelier, and the block itself a globe. PropLooks'.)
	local at = Kit.cf(b, x, yCeil - size.Y / 2 - 0.02, z, o.yaw)
	local globe = PropLooks.chandelier(parent, at, size, on, o.hoop)
	PropLooks.troffer(parent, at, size)
	local fixture = deco(
		parent,
		globe or size,
		at,
		if on then color else Color3.fromRGB(150, 146, 136),
		if on then M.Neon else M.SmoothPlastic,
		{ Name = "Fixture", Shape = if globe then Enum.PartType.Ball else nil }
	)
	if not on then
		return nil
	end
	b.lights += 1
	return Parts.pointLight(fixture, range, o.brightness or 1.15, color, o.shadows ~= false)
end

-- A lamp head at local `at` aimed at local `aim`, with a SpotLight (shadowless by default:
-- outdoor floods light grass terrain better that way).
function Kit.spot(
	b: B,
	parent: Instance,
	at: Vector3,
	aim: Vector3,
	range: number,
	angle: number,
	brightness: number,
	opts: { [string]: any }?
): SpotLight
	local o = opts or {}
	local p, t = Kit.pos(b, at.X, at.Y, at.Z), Kit.pos(b, aim.X, aim.Y, aim.Z)
	local size = o.head or Vector3.new(1.4, 0.9, 0.6)
	local cf = CFrame.lookAt(p, t)
	-- (OutLooks' "floodlight": the lit block is the one it was, in a Model with its housing round
	-- it. Kept old, it's laid where it always was.)
	local fitting = OutLooks.lampHead(parent, cf, size)
	local head =
		deco(fitting or parent, size, cf, o.headColor or Color3.fromRGB(255, 236, 206), M.Neon, { Name = "LampHead" })
	if fitting then
		fitting.PrimaryPart = head
	end
	b.lights += 1
	return Parts.spotLight(head, Enum.NormalId.Front, range, angle, brightness, o.color or K.Warm, o.shadows == true)
end

-- A bulb at local (x, y, z) with a PointLight.
function Kit.bulb(
	b: B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	range: number,
	brightness: number,
	opts: { [string]: any }?
): PointLight
	local o = opts or {}
	local bulb = deco(
		parent,
		o.size or Vector3.new(0.7, 0.9, 0.7),
		Kit.cf(b, x, y, z),
		o.glow or C.Bulb,
		M.Neon,
		{ Name = o.name or "Lamp" }
	)
	if o.ball then
		bulb.Shape = Enum.PartType.Ball
	end
	b.lights += 1
	return Parts.pointLight(bulb, range, brightness, o.color or K.Warm, o.shadows == true)
end

-- A street-style lamp post at local (x, z): a pole, an arm toward `dir` (local, flat) and a
-- downward SpotLight, warm sodium unless opts.color.
function Kit.lampPost(
	b: B,
	parent: Instance,
	x: number,
	z: number,
	h: number,
	dir: Vector3,
	range: number,
	brightness: number,
	opts: { [string]: any }?
)
	local o = opts or {}
	local base = Kit.pos(b, x, 0, z)
	-- (One Model: a car takes the whole post down, and its light with it. Career/Ram.)
	local m = Parts.model("LampPost", parent)
	Parts.post(m, base - Vector3.new(0, 0.4, 0), h + 0.4, 0.55, o.pole or C.Pole, M.Metal, { Name = "Pole" })
	local d = b.frame:VectorToWorldSpace(Vector3.new(dir.X, 0, dir.Z))
	if d.Magnitude < 1e-3 then
		d = b.frame.LookVector
	end
	d = d.Unit
	local arm = o.arm or 2.4
	local top = base + Vector3.new(0, h, 0)
	Parts.beam(m, top, top + d * arm, 0.3, 0.3, o.pole or C.Pole, M.Metal, {
		Name = "Arm",
		CanCollide = false,
		CastShadow = false,
	})
	local headPos = top + d * arm - Vector3.new(0, 0.3, 0)
	part(m, Vector3.new(1.8, 0.4, 0.9), CFrame.lookAt(headPos, headPos + d), C.Lamp, M.Metal, {
		Name = "LampHousing",
		CanCollide = false,
		CastShadow = false,
	})
	local glow = deco(
		m,
		Vector3.new(1.4, 0.12, 0.7),
		CFrame.lookAt(headPos - Vector3.new(0, 0.25, 0), headPos - Vector3.new(0, 0.25, 0) + d),
		o.glow or C.Sodium,
		M.Neon,
		{ Name = "LampGlow" }
	)
	b.lights += 1
	Parts.spotLight(glow, Enum.NormalId.Bottom, range, o.angle or 120, brightness, o.color or C.Sodium, false)
	-- (OutLooks' "lamppost": its footing, its base section and its cobra head, into the same Model.)
	OutLooks.lampPost(m, base, h, d, arm, o.pole or C.Pole)
	Parts.breakable(m, "Lamp")
end

-- A wall pack: a small box on a wall at local `at`, lighting down and out along `out` (local).
function Kit.wallPack(
	b: B,
	parent: Instance,
	at: Vector3,
	out: Vector3,
	range: number,
	brightness: number,
	color: Color3?
)
	local p = Kit.pos(b, at.X, at.Y, at.Z)
	local o = b.frame:VectorToWorldSpace(out.Unit)
	-- (OutLooks' "wallpack": the box and its lens are the ones they were, in a Model with the
	-- hood, the cheeks and the conduit. Kept old, they're laid where they always were.)
	local fitting = OutLooks.wallPack(parent, CFrame.lookAt(p, p + o))
	local box = part(fitting or parent, Vector3.new(1.2, 0.9, 0.7), CFrame.lookAt(p, p + o), C.Lamp, M.Metal, {
		Name = "WallPack",
		CanCollide = false,
		CastShadow = false,
	})
	if fitting then
		fitting.PrimaryPart = box
	end
	local aim = p + o * 6 - Vector3.new(0, 5, 0)
	local lens = deco(
		fitting or parent,
		Vector3.new(0.9, 0.5, 0.1),
		CFrame.lookAt(p + o * 0.36, aim),
		color or Color3.fromRGB(255, 226, 190),
		M.Neon,
		{ Name = "LampGlow" }
	)
	b.lights += 1
	Parts.spotLight(lens, Enum.NormalId.Front, range, 110, brightness, color or K.Warm, false)
end

-- Security ---------------------------------------------------------------------------------------------

-- A security camera on a wall: its head (tagged "CareerCamera", attr HouseId; LookVector = the
-- view axis) sits at local `at` looking at local `look`. The lens is welded to the head, so a
-- sweep that turns the head (Career/Cameras) carries it. A bracket goes back to the wall along
-- -`wall` (local, the wall's outward normal), if given.
function Kit.camera(b: B, at: Vector3, look: Vector3, wall: Vector3?): BasePart
	local p, t = Kit.pos(b, at.X, at.Y, at.Z), Kit.pos(b, look.X, look.Y, look.Z)
	local cf = CFrame.lookAt(p, t)
	local head = part(b.security, Vector3.new(0.9, 0.8, 1.8), cf, Color3.fromRGB(214, 214, 208), M.SmoothPlastic, {
		Name = "CameraHead",
		CastShadow = false,
	})
	CollectionService:AddTag(head, "CareerCamera")
	head:SetAttribute("HouseId", b.id)
	local function welded(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, name: string): Part
		local q = Instance.new("Part")
		q.Name = name
		q.Size = size
		q.CFrame = cf * offset
		q.Color = color
		q.Material = material
		q.Anchored = false
		q.Massless = true
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.CastShadow = false
		q.TopSurface = Enum.SurfaceType.Smooth
		q.BottomSurface = Enum.SurfaceType.Smooth
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = q
		weld.Parent = q
		q.Parent = head
		return q
	end
	local lens = welded(Vector3.new(0.6, 0.55, 0.2), CFrame.new(0, 0, -0.95), K.Iron, M.Glass, "Lens")
	local hood = welded(
		Vector3.new(1.05, 0.12, 2.0),
		CFrame.new(0, 0.46, -0.1),
		Color3.fromRGB(190, 190, 184),
		M.SmoothPlastic,
		"Hood"
	)
	local m = Kit.store("SecurityCamera", head, cf * CFrame.new(0, -0.4, 0), Vector3.new(0.9, 0.8, 1.8))
	if m then
		head.Transparency = 1
		lens.Transparency = 1
		hood.Transparency = 1
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = false
				d.Massless = true
				d.CanCollide = false
				d.CanTouch = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = head
				weld.Part1 = d
				weld.Parent = d
			end
		end
	end
	-- The bracket: from the head's back to the wall (it stays put; the head turns on it).
	if wall then
		local n = b.frame:VectorToWorldSpace(wall.Unit)
		local back = cf * Vector3.new(0, 0.2, 0.7)
		local onWall = back - n * 1.0
		local steel = Color3.fromRGB(170, 170, 166)
		-- (OutLooks' "camerabracket": a round arm on a screwed plate and collar, a brace, a ring,
		-- a neck on into the camera's body and its lead, in a Model of their own. Kept old: a
		-- square stick on a plate.)
		if not OutLooks.cameraArm(b.security, onWall, back, steel, false, cf * Vector3.new(0, 0.12, 0.15)) then
			Parts.beam(b.security, back, onWall, 0.25, 0.25, steel, M.Metal, {
				Name = "Bracket",
				CanCollide = false,
				CanQuery = false,
				CastShadow = false,
			})
			deco(b.security, Vector3.new(0.7, 0.7, 0.12), CFrame.lookAt(onWall, onWall + n), steel, M.Metal)
		end
	end
	table.insert(b.house.cameras, head)
	return head
end

-- A safe on the floor at local (x, y, z), its door facing `yaw` (0 = -Z). Model "Safe" tagged
-- "CareerSafe" (attr HouseId); PrimaryPart "Body" (the plinth: its top is the cavity floor),
-- "Shell" walls, and "Door" (front plate, hinged on its right edge seen from the front: attr
-- Hinge = the world hinge CFrame, a positive turn about its Y opens it; the dial and handle are
-- welded to it). Model attr Inside = the cavity floor's world CFrame, facing out.
function Kit.safe(b: B, parent: Instance, x: number, y: number, z: number, yaw: number, scale: number?): Model
	local k = scale or 1
	local W, H, D, T = 3.2 * k, 3.8 * k, 2.8 * k, 0.35 * k
	local plinth = 0.8 * k
	local base = Kit.cf(b, x, y, z, yaw)
	local body: BasePart
	local door: BasePart
	local m: Model
	-- (the new look, Career/SafeLook, unless Shared.CareerLooks says the old one: then as before)
	local fitted = SafeLook.build(parent, base, Vector3.new(W, H, D), plinth, if k > 1 then "black" else "steel", true)
		or Kit.store("Safe", parent, base, Vector3.new(W, H, D))
	local fb = fitted and fitted:FindFirstChild("Body", true)
	local fd = fitted and fitted:FindFirstChild("Door", true)
	if fitted and fb and fb:IsA("BasePart") and fd and fd:IsA("BasePart") then
		m = fitted
		m.Name = "Safe"
		body, door = fb, fd
		m.PrimaryPart = body
	else
		if fitted then
			fitted:Destroy()
		end
		m = Parts.model("Safe", parent)
		local steel = Color3.fromRGB(70, 74, 78)
		body =
			part(m, Vector3.new(W, plinth, D), base * CFrame.new(0, plinth / 2, 0), steel, M.Metal, { Name = "Body" })
		m.PrimaryPart = body
		local cavH = H - plinth - T
		part(m, Vector3.new(W, cavH, T), base * CFrame.new(0, plinth + cavH / 2, D / 2 - T / 2), steel, M.Metal, {
			Name = "Shell",
		})
		for _, sx in { -1, 1 } do
			part(
				m,
				Vector3.new(T, cavH, D - T),
				base * CFrame.new(sx * (W / 2 - T / 2), plinth + cavH / 2, -T / 2),
				steel,
				M.Metal,
				{ Name = "Shell" }
			)
		end
		part(m, Vector3.new(W, T, D), base * CFrame.new(0, H - T / 2, 0), steel, M.Metal, { Name = "Shell" })
		local dw, dh = W - 2 * T - 0.04, cavH - 0.04
		door = part(
			m,
			Vector3.new(dw, dh, 0.3 * k),
			base * CFrame.new(0, plinth + cavH / 2, -D / 2 + 0.15 * k),
			Color3.fromRGB(82, 86, 92),
			M.DiamondPlate,
			{ Name = "Door" }
		)
		-- The dial and the handle ride on the door.
		local function onDoor(size: Vector3, offset: CFrame, color: Color3, shape: Enum.PartType?)
			local q = Instance.new("Part")
			q.Name = "Fitting"
			q.Size = size
			q.CFrame = door.CFrame * offset
			q.Color = color
			q.Material = M.Metal
			q.Anchored = false
			q.Massless = true
			q.CanCollide = false
			q.CanQuery = false
			q.CanTouch = false
			q.CastShadow = false
			if shape then
				q.Shape = shape
			end
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = door
			weld.Part1 = q
			weld.Parent = q
			q.Parent = door
		end
		onDoor(
			Vector3.new(0.15 * k, 0.9 * k, 0.9 * k),
			CFrame.new(-0.2 * k, 0.35 * k, -0.2 * k) * CFrame.Angles(0, math.pi / 2, 0),
			Color3.fromRGB(176, 170, 150),
			Enum.PartType.Cylinder
		)
		onDoor(
			Vector3.new(0.2 * k, 0.9 * k, 0.2 * k),
			CFrame.new(0.75 * k, -0.4 * k, -0.25 * k),
			Color3.fromRGB(176, 170, 150)
		)
	end
	-- Hinge on the door's -X edge (the right, seen from the front): a positive turn swings it out.
	local hingeCf = door.CFrame * CFrame.new(-door.Size.X / 2, -door.Size.Y / 2, 0)
	door:SetAttribute("Hinge", hingeCf)
	m:SetAttribute("Inside", base * CFrame.new(0, plinth, -0.2 * k))
	m:SetAttribute("HouseId", b.id)
	CollectionService:AddTag(m, "CareerSafe")
	table.insert(b.house.safes, m)
	return m
end

-- Terrain --------------------------------------------------------------------------------------------

-- Repaint the top soil under the local rectangle x0..x1 × z0..z1 (paved ground, floors), so grass
-- blades don't grow through slabs. (From Neighborhood/init's paint: Fill-paint barely lands, see
-- the engine notes; this rewrites voxels.) A grass voxel whose middle is just outside the rectangle
-- still grows blades a couple of studs into it, so grass in a band round it (as far as a voxel
-- reaches, turned with the frame) goes to bare earth. `grassOnly`: only grass is repainted.
local GRASS = { [M.Grass] = true, [M.LeafyGrass] = true }
function Kit.paint(b: B, x0: number, z0: number, x1: number, z1: number, material: Enum.Material, grassOnly: boolean?)
	local T = workspace.Terrain
	local rv = b.frame.RightVector
	local e = 2 * (math.abs(rv.X) + math.abs(rv.Z)) -- (a voxel's half-width, in the frame's axes)
	local lo, hi = Vector3.new(math.huge, 0, math.huge), Vector3.new(-math.huge, 0, -math.huge)
	for _, c in { { x0 - e, z0 - e }, { x1 + e, z0 - e }, { x0 - e, z1 + e }, { x1 + e, z1 + e } } do
		local p = Kit.pos(b, c[1], 0, c[2])
		lo = Vector3.new(math.min(lo.X, p.X), 0, math.min(lo.Z, p.Z))
		hi = Vector3.new(math.max(hi.X, p.X), 0, math.max(hi.Z, p.Z))
	end
	local gy = b.frame.Position.Y
	local y0 = math.floor((gy - 2) / 4) * 4 - 4
	local y1 = y0 + 8
	local step = 128
	local ax = math.floor(lo.X / 4) * 4
	while ax < hi.X do
		local az = math.floor(lo.Z / 4) * 4
		while az < hi.Z do
			local bx, bz = math.min(ax + step, math.ceil(hi.X / 4) * 4), math.min(az + step, math.ceil(hi.Z / 4) * 4)
			if bx - ax >= 4 and bz - az >= 4 then
				local region = Region3.new(Vector3.new(ax, y0, az), Vector3.new(bx, y1, bz))
				local ok, mats, occ = pcall(function()
					return T:ReadVoxels(region, 4)
				end)
				if ok and mats then
					local changed = false
					for ix = 1, #mats do
						local wx = ax + (ix - 0.5) * 4
						for iy = 1, #mats[ix] do
							local row, filled = mats[ix][iy], occ[ix][iy]
							for iz = 1, #row do
								if filled[iz] > 0 and row[iz] ~= M.Water and row[iz] ~= material then
									local wz = az + (iz - 0.5) * 4
									local l = b.frame:PointToObjectSpace(Vector3.new(wx, gy, wz))
									local inside = l.X >= x0 and l.X <= x1 and l.Z >= z0 and l.Z <= z1
									local near = l.X > x0 - e and l.X < x1 + e and l.Z > z0 - e and l.Z < z1 + e
									local to = nil
									if inside and not grassOnly then
										to = material
									elseif near and GRASS[row[iz]] then
										to = if inside then material else M.Ground -- (bare earth round it)
									end
									if to and to ~= row[iz] then
										row[iz] = to
										changed = true
									end
								end
							end
						end
					end
					if changed then
						pcall(function()
							T:WriteVoxels(region, 4, mats, occ)
						end)
					end
				end
			end
			az += step
		end
		ax += step
	end
end

-- Carve the terrain out of the local box (a basement under a building), voxel by voxel.
function Kit.carve(b: B, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number)
	local T = workspace.Terrain
	local cf = b.frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	pcall(function()
		T:FillBlock(cf, Vector3.new(x1 - x0, y1 - y0, z1 - z0), Enum.Material.Air)
	end)
end

-- A dry hole for a room under the ground (2026-12-14). Smooth terrain can't keep a square edge:
-- it rounds off, and stands up to a voxel (4 studs) inside the faces of a hole dug with
-- Kit.carve. A cellar dug exactly to its walls had earth over most of its floor and banked up to
-- its ceiling along the walls. Kit.pit digs the hole `pack` wider than the room's outer box
-- (x0..x1, z0..z1; y0 = the underside of its floor) on each side and under it, up to `top`, and
-- packs the gap with stone up to just over the ground: the earth rounds off inside the stone,
-- unseen, and where the packing passes the building's own wall it shows as a stone footing at
-- the ground (the ground dips a little along it, as it does at any hole's edge).
--   pack: studs on each side and under ({ x0, x1, z0, z1, y }); 4.4 holds a voxel's worth behind
--   a 0.8 wall. The packing's top is 0.1 over the ground (`ground`, 0 by default): under
--   Demolish's "a basement's", so no blast ever moves it.
function Kit.pit(
	b: B,
	parent: Instance,
	x0: number,
	x1: number,
	y0: number,
	top: number,
	z0: number,
	z1: number,
	pack: { x0: number, x1: number, z0: number, z1: number, y: number },
	color: Color3,
	material: Enum.Material?,
	ground: number?
)
	local px0, px1, pz0, pz1 = x0 - pack.x0, x1 + pack.x1, z0 - pack.z0, z1 + pack.z1
	local py = y0 - pack.y
	Kit.carve(b, px0, px1, py, top, pz0, pz1)
	local g = (ground or 0) + 0.1
	local props = { Name = "Packing" }
	Kit.box(b, parent, px0, px1, py, y0, pz0, pz1, color, material, props)
	if pack.x0 > 0 then
		Kit.box(b, parent, px0, x0, y0, g, pz0, pz1, color, material, props)
	end
	if pack.x1 > 0 then
		Kit.box(b, parent, x1, px1, y0, g, pz0, pz1, color, material, props)
	end
	if pack.z0 > 0 then
		Kit.box(b, parent, x0, x1, y0, g, pz0, z0, color, material, props)
	end
	if pack.z1 > 0 then
		Kit.box(b, parent, x0, x1, y0, g, z1, pz1, color, material, props)
	end
end

-- Misc -------------------------------------------------------------------------------------------------

-- A hedge (a clipped box) from local (x0, z0) to (x1, z1), h tall. Its leaves, its rounded top
-- and its stems are GreenLooks' "hedge" (kept old, Parts.hedgeClumps' row of blocks).
function Kit.hedge(b: B, parent: Instance, x0: number, x1: number, z0: number, z1: number, h: number)
	local GreenLooks = require(script.Parent.GreenLooks)
	GreenLooks.hedge(Kit.box(b, parent, x0, x1, 0, h, z0, z1, Parts.jitter(b.rng, K.Hedge, 0.1), M.Grass, {
		Name = "Hedge",
		CastShadow = true,
	}))
end

-- Painted parking stripes: a deco strip on a lot whose top is y.
function Kit.stripe(b: B, parent: Instance, x0: number, x1: number, z0: number, z1: number, y: number, color: Color3?)
	Kit.dbox(b, parent, x0, x1, y, y + 0.04, z0, z1, color or K.Stripe, M.SmoothPlastic, { Name = "Stripe" })
end

return Kit
