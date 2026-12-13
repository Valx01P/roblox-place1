-- ModuleScript → Server.Nights.Night2.Areas
-- The side areas off the main workings, and everything in the mine you can search or read:
--
--   Miners' Camp   south off the main drift, near the landing: bunks, lockers, footlockers, a
--                  cold stove. The MAGAZINE KEY is in one of its containers
--   The Chapel     east of the Black Pool, behind a locked bulkhead (CHAPEL KEY, foreman's
--                  office): the candle-keeper's altar in a heap of tallow, pews, a vestry chest
--   The Grotto     south off the shaft drift: pale glowing fungus, crystals, a geologist's camp
--   Shaft yard     east of the main shaft (behind the cave-in): old lift gear and the LIFT ROOM
--                  (LIFT ROOM KEY), where a sound ladder section was put by
--
-- Plus containers and notes in the older areas, the powder magazine's iron cage, and two rubble
-- falls of which one closes its tunnel each round (Objectives picks).
--
-- Map.luau owns the terrain: Areas.carve runs inside its terrain pass (before the floors are
-- flattened), Areas.paint after its materials, and Areas.build once the workings are dressed.
-- Everything stands on the rock (raycast placement, `spot`) or on something that does.

local Props = require(script.Parent.Props)
-- (The shared kickable-clutter rules: Map/Props.loosen makes a LOOSE kind kickable.)
local LooseProps = require(script.Parent.Parent.Parent.Map.Props)

local Areas = {}

local C = Props.C
local R = Props.rand

export type Container = {
	part: BasePart,
	label: string,
	time: number?,
	noise: number?, -- how far the rummaging carries (Search's default: 12)
	lid: BasePart?,
	lidOpen: CFrame?,
	tags: { [string]: boolean },
}
export type Note = { part: BasePart, title: string, text: string }
export type Door = { door: BasePart, hinge: CFrame, label: string, angle: number }
export type CarveHelpers = {
	L: (number, number, number) -> Vector3,
	T: Terrain,
	carvePassage: (Vector3, Vector3, number) -> (),
	region: (number, number, number, number, number, number) -> Region3,
}
export type Helpers = {
	L: (number, number, number) -> Vector3,
	floorAt: (number, number, boolean?) -> Vector3,
	scatter: (Instance, number, number, number, number, { [string]: any }) -> (),
	sign: (Instance, Vector3, Vector3, string, number?, Color3?) -> BasePart,
}

local WAX = Color3.fromRGB(214, 202, 172)
local WAX_OLD = Color3.fromRGB(178, 164, 132)
local TIN = Color3.fromRGB(84, 80, 74)
local PAPER = Color3.fromRGB(196, 186, 152)
local LOCKER = Color3.fromRGB(70, 74, 70)
local BOXWOOD = Color3.fromRGB(70, 56, 40)

-- Terrain ------------------------------------------------------------------------------------------

function Areas.carve(h: CarveHelpers)
	local L, T, AIR = h.L, h.T, Enum.Material.Air
	-- Miners' camp: a passage south from the main drift into a low hall, and a niche.
	h.carvePassage(Vector3.new(-178, 5, 6), Vector3.new(-177, 5, 64), 5.2)
	T:FillBlock(CFrame.new(L(-176, 7, 88)), Vector3.new(40, 14, 34), AIR)
	T:FillBall(L(-176, 8, 88), 20, AIR)
	T:FillBall(L(-198, 6, 100), 9, AIR)
	-- The chapel: a passage east out of the Black Pool's cavern into a tall nave and an apse.
	h.carvePassage(Vector3.new(110, 5, 125), Vector3.new(146, 5, 128), 5)
	T:FillBlock(CFrame.new(L(160, 9, 128)), Vector3.new(22, 18, 34), AIR)
	T:FillBall(L(160, 12, 128), 16, AIR)
	T:FillBall(L(160, 7, 147), 8, AIR)
	-- The grotto: south off the shaft drift, west of the ore cart.
	h.carvePassage(Vector3.new(100, 5, -6), Vector3.new(112, 5, -46), 5)
	T:FillBall(L(120, 7, -64), 18, AIR)
	T:FillBall(L(134, 5, -54), 9, AIR)
	T:FillBall(L(110, 5, -78), 8, AIR)
	-- The shaft-bottom yard, east of the shaft chamber.
	T:FillBlock(CFrame.new(L(230, 7, -2)), Vector3.new(44, 14, 40), AIR)
	T:FillBall(L(238, 7, -2), 17, AIR)
end

-- Materials, after Map's own passes: a pale limestone grotto with a mud floor.
function Areas.paint(h: CarveHelpers)
	local T = h.T
	T:ReplaceMaterial(h.region(98, -24, -88, 146, 64, -40), 4, Enum.Material.Rock, Enum.Material.Limestone)
	T:ReplaceMaterial(h.region(98, -8, -88, 146, 0, -40), 4, Enum.Material.Ground, Enum.Material.Mud)
end

-- Placement -----------------------------------------------------------------------------------------

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

-- A clear floor spot for something `size` big (X wide, Z deep) near local (x, z). With `wall`
-- (a direction) it backs up against the rock that way and faces out of it. It slides sideways
-- until nothing already built is in the way. Returns the floor point and the facing.
local function spot(h: Helpers, x: number, z: number, size: Vector3, wall: Vector3?): (Vector3, Vector3)
	local f = h.floorAt(x, z)
	local facing = if wall then -wall.Unit else Vector3.zAxis
	if wall then
		local hit = Props.cast(f + Vector3.new(0, 1.5, 0), wall.Unit * 30)
		if hit then
			local back = hit.Position - wall.Unit * (size.Z / 2 + 0.25)
			f = Props.floor(Vector3.new(back.X, f.Y, back.Z), 3) or f
		end
	end
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	local along = Vector3.new(-facing.Z, 0, facing.X)
	for _, k in { 0, 1.5, -1.5, 3, -3, 4.5, -4.5, 6, -6, 8, -8 } do
		local g = Props.floor(f + along * k, 3)
		if g then
			local c = g + Vector3.new(0, size.Y / 2 + 0.15, 0)
			local cf = CFrame.lookAt(c, c + facing)
			if #workspace:GetPartBoundsInBox(cf, size + Vector3.new(0.3, 0, 0.3), overlap) == 0 then
				return g, facing
			end
		end
	end
	return f, facing
end

-- Small builders ----------------------------------------------------------------------------------

local function box(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3?, mat: Enum.Material?): Part
	return Props.part(parent, {
		Name = name,
		Size = size,
		CFrame = cf,
		Color = color or C.Timber,
		Material = mat or Enum.Material.Wood,
	})
end

local function deco(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3?,
	mat: Enum.Material?
): Part
	local p = box(parent, name, size, cf, color, mat)
	p.CanCollide = false
	return p
end

local function stick(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	w: number,
	color: Color3?,
	mat: Enum.Material?
): Part
	return deco(parent, name, Vector3.new(w, w, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, mat)
end

local function weld(to: BasePart, p: BasePart)
	p.Anchored = false
	p.CanCollide = false
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = p
	w.Parent = p
end

local function frameAt(f: Vector3, facing: Vector3): CFrame
	return CFrame.lookAt(f, f + Vector3.new(facing.X, 0, facing.Z))
end

-- A tall tin locker, its door facing `facing`. Returns body, door, the door's open CFrame.
local function locker(parent: Instance, f: Vector3, facing: Vector3): (Part, Part, CFrame)
	local cf = frameAt(f, facing) * CFrame.new(0, 3, 0)
	local body = box(parent, "Locker", Vector3.new(2.2, 6, 2), cf, LOCKER, Enum.Material.CorrodedMetal)
	local door = deco(
		parent,
		"LockerDoor",
		Vector3.new(2.05, 5.7, 0.14),
		cf * CFrame.new(0, 0, -1.07),
		LOCKER:Lerp(Color3.new(1, 1, 1), 0.06),
		Enum.Material.CorrodedMetal
	)
	for i = 1, 3 do
		deco(
			parent,
			"Vent",
			Vector3.new(1.2, 0.08, 0.05),
			door.CFrame * CFrame.new(0, 2.25 - i * 0.25, -0.09),
			Color3.fromRGB(20, 20, 20),
			Enum.Material.SmoothPlastic
		)
	end
	local hinge = cf * CFrame.new(-1.02, 0, -1.07)
	return body, door, hinge * CFrame.Angles(0, 1.9, 0) * hinge:ToObjectSpace(door.CFrame)
end

-- A footlocker / toolbox: a box with a lid hinged along its back edge.
local function chest(
	parent: Instance,
	f: Vector3,
	facing: Vector3,
	size: Vector3,
	color: Color3,
	mat: Enum.Material
): (Part, Part, CFrame)
	local cf = frameAt(f, facing) * CFrame.new(0, size.Y / 2, 0)
	local body = box(parent, "Chest", size, cf, color, mat)
	local lid = deco(
		parent,
		"Lid",
		Vector3.new(size.X + 0.06, 0.2, size.Z + 0.06),
		cf * CFrame.new(0, size.Y / 2 + 0.1, 0),
		color:Lerp(Color3.new(0, 0, 0), 0.18),
		mat
	)
	local hinge = cf * CFrame.new(0, size.Y / 2 + 0.1, size.Z / 2)
	return body, lid, hinge * CFrame.Angles(1.9, 0, 0) * hinge:ToObjectSpace(lid.CFrame)
end

local TOOLBOX = Vector3.new(2.2, 1, 1.1)
local function toolbox(parent: Instance, f: Vector3, facing: Vector3): (Part, Part, CFrame)
	local b, lid, open = chest(parent, f, facing, TOOLBOX, C.Red, Enum.Material.CorrodedMetal)
	deco(parent, "Handle", Vector3.new(1, 0.14, 0.14), lid.CFrame * CFrame.new(0, 0.17, 0), C.Iron, Enum.Material.Metal)
	return b, lid, open
end

local function sack(parent: Instance, f: Vector3): Part
	local s = Props.egg(
		parent,
		Vector3.new(1.7, 1.1, 1.3),
		CFrame.new(f + Vector3.new(0, 0.42, 0)) * CFrame.Angles(0, R(0, 6.28), R(-0.12, 0.12)),
		C.Canvas,
		Enum.Material.Fabric
	)
	s.Name = "Sack"
	deco(
		parent,
		"Strap",
		Vector3.new(0.12, 0.8, 0.12),
		s.CFrame * CFrame.new(0.3, 0.7, 0),
		C.Rope,
		Enum.Material.Fabric
	)
	return s
end

local function paper(parent: Instance, cf: CFrame): Part
	return deco(parent, "Note", Vector3.new(1.0, 0.04, 0.75), cf, PAPER, Enum.Material.Fabric)
end

-- A candle stub left standing on a surface at `at` (unlit).
local function stub(parent: Instance, at: Vector3, hgt: number?)
	local hh = hgt or R(0.3, 0.8)
	local w = R(0.22, 0.34)
	local p = deco(
		parent,
		"Stub",
		Vector3.new(hh, w, w),
		CFrame.new(at + Vector3.new(0, hh / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		WAX:Lerp(WAX_OLD, R()),
		Enum.Material.SmoothPlastic
	)
	p.Shape = Enum.PartType.Cylinder
end

local BUNK = Vector3.new(6.8, 5.6, 2.8)
-- A two-tier bunk; `along` is the way it runs (its length).
local function bunk(parent: Instance, f: Vector3, along: Vector3)
	local cf = CFrame.lookAt(f, f + Vector3.new(along.X, 0, along.Z)) * CFrame.Angles(0, math.rad(90), 0)
	for _, x in { -3.1, 3.1 } do
		for _, z in { -1.2, 1.2 } do
			box(parent, "Post", Vector3.new(0.35, 5.6, 0.35), cf * CFrame.new(x, 2.8, z), C.TimberDark)
		end
	end
	for _, y in { 0.9, 3.6 } do
		box(parent, "Frame", Vector3.new(6.6, 0.3, 2.7), cf * CFrame.new(0, y, 0), C.Timber)
		deco(
			parent,
			"Mattress",
			Vector3.new(6, 0.35, 2.3),
			cf * CFrame.new(0, y + 0.32, 0),
			Color3.fromRGB(86, 78, 62),
			Enum.Material.Fabric
		)
		deco(
			parent,
			"Blanket",
			Vector3.new(3.2, 0.12, 2.4),
			cf * CFrame.new(R(0.4, 1.6), y + 0.55, R(-0.1, 0.1)) * CFrame.Angles(R(-0.05, 0.05), R(-0.15, 0.15), 0),
			Color3.fromRGB(70, 46, 40):Lerp(Color3.fromRGB(52, 58, 66), R()),
			Enum.Material.Fabric
		)
	end
end

local function pew(parent: Instance, f: Vector3, facing: Vector3)
	local cf = frameAt(f, facing)
	box(parent, "Seat", Vector3.new(6, 0.3, 1.4), cf * CFrame.new(0, 1.6, 0), C.Timber)
	box(
		parent,
		"Back",
		Vector3.new(6, 1.6, 0.22),
		cf * CFrame.new(0, 2.5, 0.62) * CFrame.Angles(-0.12, 0, 0),
		C.TimberDark
	)
	for _, x in { -2.6, 2.6 } do
		box(parent, "Leg", Vector3.new(0.3, 1.5, 1.2), cf * CFrame.new(x, 0.72, 0), C.TimberDark)
	end
end

-- A timber bulkhead across a tunnel running along x, at local (x, z): planks either side of a
-- door `w` wide, sunk into the rock. Returns the door (hinged on its -z edge, swings to +x).
local function bulkhead(
	parent: Instance,
	h: Helpers,
	x: number,
	z: number,
	span: number,
	w: number,
	label: string
): Door
	local f = h.floorAt(x, z)
	local y0 = f.Y
	local function at(dz: number, y: number): CFrame
		return CFrame.new(f.X, y0 + y, f.Z + dz)
	end
	for _, side in { -1, 1 } do
		local edge = side * w / 2
		box(parent, "DoorPost", Vector3.new(0.7, 11.6, 0.7), at(edge, 5.2), C.TimberDark)
		local n = math.ceil((span / 2 - w / 2) / 1.1)
		for i = 0, n - 1 do
			local dz = edge + side * (0.35 + (i + 0.5) * 1.1)
			box(
				parent,
				"Plank",
				Vector3.new(0.35, 11.6, 1.05),
				at(dz, 5.2) * CFrame.new(R(-0.05, 0.05), 0, 0) * CFrame.Angles(R(-0.02, 0.02), 0, 0),
				C.Timber:Lerp(C.TimberDark, R()),
				Enum.Material.WoodPlanks
			)
		end
	end
	box(parent, "Lintel", Vector3.new(0.8, 0.8, w + 1.4), at(0, 8.1), C.TimberDark)
	box(parent, "Above", Vector3.new(0.35, 3.4, w), at(0, 10.2), C.Timber, Enum.Material.WoodPlanks)
	local door = box(
		parent,
		"Door",
		Vector3.new(0.3, 7.6, w - 0.15),
		at(0, 3.85),
		Color3.fromRGB(70, 52, 36),
		Enum.Material.WoodPlanks
	)
	for _, yy in { -2.6, 2.4 } do
		weld(
			door,
			box(
				parent,
				"Band",
				Vector3.new(0.36, 0.3, w - 0.2),
				door.CFrame * CFrame.new(0, yy, 0),
				C.Iron,
				Enum.Material.CorrodedMetal
			)
		)
	end
	weld(
		door,
		box(
			parent,
			"Ring",
			Vector3.new(0.4, 0.4, 0.4),
			door.CFrame * CFrame.new(-0.25, 0, w / 2 - 0.6),
			C.Iron,
			Enum.Material.Metal
		)
	)
	return { door = door, hinge = at(-w / 2 + 0.1, 3.85), label = label, angle = 100 }
end

-- Glowing fungus: a clump of pale caps on the floor around `f`.
local function fungus(parent: Instance, f: Vector3, n: number, glow: boolean)
	for _ = 1, n do
		local g = Props.floor(f + Vector3.new(R(-1.6, 1.6), 0, R(-1.6, 1.6)), 2)
		if not g then
			continue
		end
		local hh = R(0.4, 1.4)
		deco(
			parent,
			"Stem",
			Vector3.new(0.14, hh + 0.1, 0.14),
			CFrame.new(g + Vector3.new(0, hh / 2 - 0.05, 0)),
			Color3.fromRGB(170, 176, 160),
			Enum.Material.SmoothPlastic
		)
		local cap = Props.egg(
			parent,
			Vector3.new(R(0.5, 1.1), R(0.18, 0.3), R(0.5, 1.1)),
			CFrame.new(g + Vector3.new(0, hh, 0)) * CFrame.Angles(R(-0.2, 0.2), R(0, 6), R(-0.2, 0.2)),
			Color3.fromRGB(96, 150, 140):Lerp(Color3.fromRGB(150, 170, 120), R()),
			Enum.Material.Neon
		)
		cap.Name = "Cap"
		cap.CanCollide = false
		cap.Transparency = 0.3
	end
	if glow then
		local holder = Props.part(parent, {
			Name = "FungusGlow",
			Size = Vector3.new(0.4, 0.4, 0.4),
			CFrame = CFrame.new(f + Vector3.new(0, 0.8, 0)),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		})
		local l = Instance.new("PointLight")
		l.Color = Color3.fromRGB(110, 200, 180)
		l.Range = 12
		l.Brightness = 0.4
		l.Shadows = false
		l.Parent = holder
	end
end

local function crystals(parent: Instance, f: Vector3, n: number)
	for _ = 1, n do
		local g = Props.floor(f + Vector3.new(R(-1.4, 1.4), 0, R(-1.4, 1.4)), 2)
		if not g then
			continue
		end
		local len = R(0.8, 2.6)
		local tilt = CFrame.Angles(R(-0.5, 0.5), R(0, 6.28), R(-0.5, 0.5))
		Props.part(parent, {
			Name = "Crystal",
			Size = Vector3.new(R(0.25, 0.5), len, R(0.25, 0.5)),
			CFrame = CFrame.new(g) * tilt * CFrame.new(0, len / 2 - 0.3, 0),
			Color = Color3.fromRGB(176, 196, 206),
			Material = Enum.Material.Glass,
			Transparency = 0.25,
			Reflectance = 0.15,
			CanCollide = false,
		})
	end
end

-- A rubble fall that closes a tunnel (shown or hidden per round): rocks stacked in layers so
-- each rests on the one below, a broken prop beam, and an invisible wall behind it all.
local function rubbleWall(parent: Instance, h: Helpers, x: number, z: number, along: Vector3, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	local f = h.floorAt(x, z)
	local fwd = along.Unit
	local across = Vector3.new(-fwd.Z, 0, fwd.X)
	for layer = 0, 3 do
		local half = 7.5 - layer * 1.6
		local n = 6 - layer
		for i = 0, n - 1 do
			local s = R(2.6, 3.8)
			local off = across * (-half + (i + 0.5) * (2 * half / n) + R(-0.4, 0.4)) + fwd * R(-1.2, 1.2)
			local base = f + off
			local g = if layer == 0 then (Props.floor(base, 3) or base) else base
			Props.part(m, {
				Name = "Rock",
				Size = Vector3.new(s * R(1, 1.4), s * R(0.75, 0.95), s * R(1, 1.3)),
				CFrame = CFrame.new(g + Vector3.new(0, layer * 2.3 + s * 0.3, 0))
					* CFrame.Angles(R(-0.4, 0.4), R(0, 6.28), R(-0.4, 0.4)),
				Color = C.StoneDark:Lerp(C.Stone, R(0, 0.5)),
				Material = if (layer + i) % 3 == 0 then Enum.Material.Rock else Enum.Material.Slate,
			})
		end
	end
	local beam = Props.beam(
		m,
		f + across * 6 + fwd * 1.8 + Vector3.new(0, 0.4, 0),
		f - across * 3 + fwd * 1.6 + Vector3.new(0, 6.4, 0),
		0.9,
		0.9,
		C.TimberDark
	)
	beam.CanCollide = false
	Props.part(m, {
		Name = "Blocker",
		Size = Vector3.new(22, 14, 4),
		CFrame = CFrame.lookAt(f + Vector3.new(0, 7, 0), f + Vector3.new(0, 7, 0) + fwd),
		Transparency = 1,
		CanQuery = false,
	})
	return m
end

-- Build -------------------------------------------------------------------------------------------

export type Result = {
	Containers: { Container },
	Notes: { Note },
	Doors: { [string]: Door },
	Cage: Door,
	RouteBlocks: { Model },
	Lanterns: { Props.Lantern },
	Lockers: { Props.Locker },
	Places: { [string]: Vector3 },
	Patrol: { Camp: { Vector3 }, Grotto: { Vector3 }, Chapel: { Vector3 }, Yard: { Vector3 } },
	MonsterSpawns: { Vector3 },
	NestSites: { Vector3 },
	LadderSpots: { { cf: CFrame, zone: string } },
	BatterySpots: { CFrame },
	CoinSpots: { Vector3 },
	LooseCount: number?, -- (kickable clutter placed)
}

function Areas.build(h: Helpers, folders: { [string]: Instance }): Result
	local dressing, writing, objective, hides, rock =
		folders.Dressing, folders.Writing, folders.Objectives, folders.Hiding, folders.Formations
	local L, floorAt = h.L, h.floorAt
	local out: any = {
		Containers = {},
		Notes = {},
		Doors = {},
		RouteBlocks = {},
		Lanterns = {},
		Lockers = {},
		Places = {},
		Patrol = { Camp = {}, Grotto = {}, Chapel = {}, Yard = {} },
		MonsterSpawns = {},
		NestSites = {},
		LadderSpots = {},
		BatterySpots = {},
		CoinSpots = {},
	}
	local function container(
		part: BasePart,
		label: string,
		tags: { string },
		lid: BasePart?,
		lidOpen: CFrame?,
		time: number?,
		noise: number?
	)
		local t = {}
		for _, k in tags do
			t[k] = true
		end
		table.insert(
			out.Containers,
			{ part = part, label = label, time = time, noise = noise, lid = lid, lidOpen = lidOpen, tags = t }
		)
	end
	local function note(part: BasePart, title: string, text: string)
		table.insert(out.Notes, { part = part, title = title, text = text })
	end
	local function patrol(list: { Vector3 }, x: number, z: number)
		table.insert(list, floorAt(x, z) + Vector3.new(0, 3, 0))
	end
	local function on(x: number, z: number, lift: number?): CFrame
		return CFrame.new(floorAt(x, z) + Vector3.new(0, lift or 0.4, 0))
	end
	local function aToolbox(x: number, z: number, wall: Vector3, label: string, tags: { string })
		local f, facing = spot(h, x, z, TOOLBOX, wall)
		local b, lid, open = toolbox(dressing, f, facing)
		container(b, label, tags, lid, open, 1.3)
	end
	local function aSack(x: number, z: number, label: string, tags: { string })
		local f = spot(h, x, z, Vector3.new(1.8, 1.2, 1.8))
		container(sack(dressing, f), label, tags, nil, nil, 1.2)
	end
	-- A small tin with a hinged lid (a dinner pail, a candle tin, a shot-firer's box).
	local function aTin(
		x: number,
		z: number,
		wall: Vector3?,
		size: Vector3,
		color: Color3,
		label: string,
		tags: { string }
	): (Part, Vector3, Vector3)
		local f, facing = spot(h, x, z, size + Vector3.new(0.2, 0, 0.2), wall)
		local b, lid, open = chest(dressing, f, facing, size, color, Enum.Material.CorrodedMetal)
		container(b, label, tags, lid, open, 1.2)
		return b, f, facing
	end
	local function aCrate(x: number, z: number, size: Vector3, label: string, tags: { string }, stencil: string?)
		local f = spot(h, x, z, size + Vector3.new(0.4, 0, 0.4))
		container(Props.crate(dressing, f, size, R(-0.4, 0.4), stencil), label, tags, nil, nil, 1.5)
	end

	-- Miners' camp ----------------------------------------------------------------------------
	for i, z in { 77, 88, 99 } do
		local f, facing = spot(h, -190, z, BUNK, Vector3.new(-1, 0, 0))
		bunk(dressing, f, Vector3.new(-facing.Z, 0, facing.X))
		local cf = frameAt(f, facing)
		local fl, lid, open = chest(
			dressing,
			(cf * CFrame.new(-1.8, 0, -2.6)).Position,
			facing,
			Vector3.new(2.6, 1.3, 1.5),
			BOXWOOD,
			Enum.Material.WoodPlanks
		)
		container(fl, "Footlocker", { "Camp" }, lid, open, 1.6)
		if i == 2 then
			container(
				sack(dressing, (cf * CFrame.new(1.6, 1.15, 0)).Position),
				"Miner's bag",
				{ "Camp" },
				nil,
				nil,
				1.2
			)
		end
	end
	for _, z in { 78, 82, 86 } do
		local f, facing = spot(h, -160, z, Vector3.new(2.2, 6, 2), Vector3.new(1, 0, 0))
		local body, door, open = locker(dressing, f, facing)
		container(body, "Miner's locker", { "Camp" }, door, open, 1.4)
	end
	do -- table, benches, plates; the camp journal
		local f = floorAt(-176, 86)
		box(dressing, "Table", Vector3.new(3.6, 0.3, 8), CFrame.new(f + Vector3.new(0, 2.75, 0)), C.Timber)
		for _, d in
			{
				Vector3.new(-1.5, 0, -3.5),
				Vector3.new(1.5, 0, -3.5),
				Vector3.new(-1.5, 0, 3.5),
				Vector3.new(1.5, 0, 3.5),
			}
		do
			box(dressing, "Leg", Vector3.new(0.3, 2.7, 0.3), CFrame.new(f + d + Vector3.new(0, 1.3, 0)), C.TimberDark)
		end
		for _, x in { -2.7, 2.7 } do
			box(dressing, "Bench", Vector3.new(1.1, 0.25, 7.5), CFrame.new(f + Vector3.new(x, 1.55, 0)), C.TimberDark)
			for _, z in { -3, 3 } do
				box(
					dressing,
					"BenchLeg",
					Vector3.new(0.9, 1.5, 0.25),
					CFrame.new(f + Vector3.new(x, 0.72, z)),
					C.TimberDark
				)
			end
		end
		local top = f.Y + 2.9
		for i = 1, 5 do
			local p = Vector3.new(f.X + R(-1.1, 1.1), top + 0.04, f.Z - 3.6 + i * 1.25)
			local plate = deco(
				dressing,
				"Plate",
				Vector3.new(0.08, 0.95, 0.95),
				CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)),
				TIN,
				Enum.Material.CorrodedMetal
			)
			plate.Shape = Enum.PartType.Cylinder
			if i % 2 == 0 then
				local mug = deco(
					dressing,
					"Mug",
					Vector3.new(0.5, 0.36, 0.36),
					CFrame.new(p + Vector3.new(0.6, 0.23, 0.25)) * CFrame.Angles(0, 0, math.rad(90)),
					TIN,
					Enum.Material.CorrodedMetal
				)
				mug.Shape = Enum.PartType.Cylinder
			end
		end
		stub(dressing, Vector3.new(f.X - 0.9, top, f.Z + 2.6), 0.5)
		note(
			paper(dressing, CFrame.new(f.X + 0.6, top + 0.02, f.Z + 1.8) * CFrame.Angles(0, 0.3, 0)),
			"A miner's journal",
			"Day 9. The chapel candles light themselves now. Brother Amos says he keeps them for us. He's stopped eating. So pale. So soft."
		)
	end
	do -- the stove, a dead man by it, tools against the wall, writing; a lantern on a pole
		local f = floorAt(-178, 99)
		Props.part(dressing, {
			Name = "Stove",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3, 2.4, 2.4),
			CFrame = CFrame.new(f + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = C.Iron,
			Material = Enum.Material.CorrodedMetal,
		})
		local ceiling = Props.ceiling(f + Vector3.new(0, 3.5, 0), 30)
		local pipeTop = if ceiling then ceiling.Y + 1.5 else f.Y + 9
		box(
			dressing,
			"Flue",
			Vector3.new(0.5, pipeTop - (f.Y + 2.8), 0.5),
			CFrame.new(f.X, (pipeTop + f.Y + 2.8) / 2, f.Z),
			C.Iron,
			Enum.Material.CorrodedMetal
		)
		local sf, sfacing = spot(h, -171, 101, Vector3.new(2, 2, 2), Vector3.new(0, 0, 1))
		Props.skeleton(dressing, sf, sfacing, {})
		for i = 1, 4 do
			local tf = spot(h, -166 + i * 1.4, 102, Vector3.new(0.5, 4, 0.5), Vector3.new(0, 0, 1))
			stick(
				dressing,
				if i % 2 == 0 then "Pick" else "Shovel",
				tf + Vector3.new(0, 0.05, -0.5),
				tf + Vector3.new(0.15, 4.2, 0.45),
				0.16
			)
		end
		Props.writing(writing, L(-176, 5, 95), Vector3.new(1, 0, 0), "IIII IIII\nNINE DAYS", 6, 3, { scratched = true })
		Props.writing(
			writing,
			L(-186, 5, 92),
			Vector3.new(0, 0, 1),
			"THE LIGHTS WENT OUT\nON THE NINTH NIGHT",
			7,
			2.6,
			{ scratched = true }
		)
		Props.writing(writing, L(-177, 5, 50), Vector3.new(-1, 0, 0), "CAMP", 3, 1.6)
		local pole = floorAt(-167, 93)
		box(dressing, "Pole", Vector3.new(0.4, 7.6, 0.4), CFrame.new(pole + Vector3.new(0, 3.6, 0)), C.TimberDark)
		box(dressing, "Arm", Vector3.new(0.3, 0.3, 2), CFrame.new(pole + Vector3.new(0, 7.2, -0.9)), C.TimberDark)
		table.insert(
			out.Lanterns,
			Props.lantern(
				dressing,
				pole + Vector3.new(0, 7.05, -1.7),
				true,
				{ drop = 0.7, flicker = 0.4, brightness = 0.85 }
			)
		)
	end
	do
		local f, facing = spot(h, -198, 103, Vector3.new(4, 3, 3), Vector3.new(0, 0, 1))
		table.insert(out.Lockers, Props.chestHide(hides, f - Vector3.new(0, 0.2, 0), facing))
	end
	out.Places.Camp = floorAt(-176, 86)
	patrol(out.Patrol.Camp, -176, 80)
	patrol(out.Patrol.Camp, -177, 40)
	patrol(out.Patrol.Camp, -196, 98)
	table.insert(out.LadderSpots, { cf = on(-170, 74, 0.3), zone = "Camp" })
	table.insert(out.BatterySpots, on(-182, 102))

	-- The chapel --------------------------------------------------------------------------------
	out.Doors.Chapel = bulkhead(objective, h, 141, 127.6, 15, 5, "Chapel door")
	h.sign(dressing, floorAt(141, 127.6) + Vector3.new(-0.3, 9.6, 0), Vector3.new(-1, 0, 0), "CHAPEL", 3.6)
	for row = 0, 3 do
		for _, z in { 123, 133 } do
			pew(dressing, floorAt(152 + row * 3.4, z), Vector3.new(1, 0, 0))
		end
	end
	do -- the altar, half buried in old tallow, and the candle-keeper's ledger
		local f = floorAt(167, 128)
		box(
			dressing,
			"Altar",
			Vector3.new(2.6, 3, 5.5),
			CFrame.new(f + Vector3.new(0, 1.4, 0)),
			C.StoneDark,
			Enum.Material.Slate
		)
		for _ = 1, 16 do
			local g = Props.floor(f + Vector3.new(R(-3, 3.5), 0, R(-4.5, 4.5)), 2)
			if g then
				local s = R(0.8, 2)
				local lump = Props.egg(
					dressing,
					Vector3.new(s * 1.4, s * 0.7, s * 1.2),
					CFrame.new(g + Vector3.new(0, s * 0.1, 0)),
					WAX_OLD:Lerp(WAX, R()),
					Enum.Material.SmoothPlastic
				)
				lump.Name = "Tallow"
				lump.CanCollide = false
			end
		end
		for i = 1, 9 do
			stub(dressing, Vector3.new(f.X + R(-0.9, 0.9), f.Y + 2.9, f.Z - 2.6 + i * 0.55), R(0.3, 1.1))
		end
		table.insert(out.Lanterns, Props.candles(dressing, f + Vector3.new(-2.3, 0.05, 0), 7))
		note(
			paper(dressing, CFrame.new(f.X + 0.2, f.Y + 2.92, f.Z + 1.7) * CFrame.Angles(0, -0.4, 0)),
			"The keeper's ledger",
			"I will keep the lights for them. I will keep them warm. When the tallow runs out I will make more. From what they have."
		)
		Props.writing(
			writing,
			L(160, 7.5, 128),
			Vector3.new(1, 0, 0),
			"HE KEEPS THE\nLIGHTS FOR US",
			7,
			3,
			{ scratched = true }
		)
		Props.writing(writing, L(160, 5, 128), Vector3.new(0, 0, 1), "DON'T LET\nIT GO OUT", 5, 2.4)
		Props.writing(
			writing,
			L(158, 5, 128),
			Vector3.new(0, 0, -1),
			"AMOS AMOS AMOS\nAMOS AMOS",
			7,
			2.2,
			{ scratched = true }
		)
	end
	do -- the vestry chest and the collection box
		local size = Vector3.new(3, 1.6, 1.8)
		local f, facing = spot(h, 163, 142, size, Vector3.new(0, 0, 1))
		local vb, vlid, vopen = chest(dressing, f, facing, size, Color3.fromRGB(64, 48, 34), Enum.Material.WoodPlanks)
		container(vb, "Vestry chest", { "Chapel", "Wire" }, vlid, vopen, 1.8)
		local s = spot(h, 150, 118, Vector3.new(1.4, 4, 1.4), Vector3.new(0, 0, -1))
		box(dressing, "Stand", Vector3.new(0.6, 2.7, 0.6), CFrame.new(s + Vector3.new(0, 1.25, 0)), C.TimberDark)
		local cb = box(
			dressing,
			"CollectionBox",
			Vector3.new(1.4, 1, 1),
			CFrame.new(s + Vector3.new(0, 3.05, 0)),
			Color3.fromRGB(60, 44, 30),
			Enum.Material.WoodPlanks
		)
		container(cb, "Collection box", { "Chapel", "Lift" }, nil, nil, 1)
	end
	do
		local f, facing = spot(h, 154, 144, Vector3.new(4, 3, 3), Vector3.new(0, 0, 1))
		table.insert(out.Lockers, Props.chestHide(hides, f - Vector3.new(0, 0.2, 0), facing))
	end
	out.Places.Chapel = floorAt(156, 128)
	patrol(out.Patrol.Chapel, 156, 128)
	patrol(out.Patrol.Chapel, 128, 126)
	table.insert(out.LadderSpots, { cf = on(170, 120, 0.3), zone = "Chapel" })
	table.insert(out.BatterySpots, on(164, 118))
	table.insert(out.CoinSpots, floorAt(152, 140) + Vector3.new(0, 1.4, 0))

	-- The grotto ----------------------------------------------------------------------------------
	h.scatter(
		rock,
		120,
		-64,
		15,
		15,
		{ mites = 12, tites = 14, h = { 1.5, 5 }, th = { 1.5, 4 }, maxGap = 22, wet = true }
	)
	for i, p in
		{
			Vector2.new(112, -58),
			Vector2.new(126, -70),
			Vector2.new(118, -76),
			Vector2.new(132, -56),
			Vector2.new(108, -72),
			Vector2.new(124, -52),
		}
	do
		fungus(dressing, floorAt(p.X, p.Y), math.floor(R(4, 8)), i <= 3)
	end
	for _, p in { Vector2.new(130, -66), Vector2.new(114, -66), Vector2.new(108, -80), Vector2.new(136, -58) } do
		crystals(dressing, floorAt(p.X, p.Y), math.floor(R(4, 8)))
	end
	do -- a geologist's camp: satchel, sample crate, hammer, notebook
		local f = floorAt(122, -62)
		aSack(119.5, -62, "Geologist's satchel", { "Grotto", "Wire" })
		local cr = Props.crate(dressing, f + Vector3.new(2.2, 0, 1), Vector3.new(2.6, 2, 2.2), 0.3, "SAMPLES")
		container(cr, "Sample crate", { "Grotto", "Lift" }, nil, nil, 1.5)
		stick(
			dressing,
			"Hammer",
			f + Vector3.new(0.4, 0.08, -1.4),
			f + Vector3.new(0.8, 0.2, -0.3),
			0.14,
			C.Iron,
			Enum.Material.Metal
		)
		note(
			paper(dressing, cr.CFrame * CFrame.new(0.2, 1.02, 0) * CFrame.Angles(0, 0.5, 0)),
			"A geologist's notebook",
			"The pale crawlers nest by the fungus. Blind, but scrape a boot and they come. Two good blows kill one. Their screaming carries."
		)
	end
	out.Places.Grotto = floorAt(120, -64)
	patrol(out.Patrol.Grotto, 120, -64)
	patrol(out.Patrol.Grotto, 106, -26)
	table.insert(out.LadderSpots, { cf = on(130, -72, 0.3), zone = "Grotto" })
	table.insert(out.BatterySpots, on(116, -56))
	table.insert(out.CoinSpots, floorAt(128, -60) + Vector3.new(0, 1.4, 0))

	-- Shaft-bottom yard + the lift room ----------------------------------------------------------
	Props.rails(dressing, floorAt(206, 2) + Vector3.new(0, 0.05, 0), floorAt(238, 2) + Vector3.new(0, 0.05, 0))
	do -- (a full cart: dig through the ore, slow and grinding, like the ones on the drift)
		local fc = Props.cart(dressing, floorAt(230, 2), math.rad(90), false)
		local ore = fc:FindFirstChild("Ore") or fc:FindFirstChild("Plate")
		if ore and ore:IsA("BasePart") then
			container(ore, "Ore cart", { "General" }, nil, nil, 2.2, 20)
		end
	end
	do
		local yc = Props.cart(dressing, floorAt(226, 12), math.rad(70), true)
		yc.Name = "OverturnedCart"
		local plate = yc:FindFirstChild("Plate") :: BasePart
		container(plate, "Overturned cart", { "Yard" }, nil, nil, 1.6)
	end
	Props.part(dressing, {
		Name = "WinchDrum",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(5, 4, 4),
		CFrame = CFrame.new(floorAt(236, 13) + Vector3.new(0, 1.9, 0)),
		Color = C.Iron,
		Material = Enum.Material.CorrodedMetal,
	})
	for i = 1, 3 do
		local f = spot(h, 246, 4 + i * 3, Vector3.new(2.6, 2.4, 2.6), Vector3.new(1, 0, 0))
		local cr = Props.crate(dressing, f, Vector3.new(2.6, 2.4, 2.6), R(-0.2, 0.2))
		-- (Every crate you'd think to look in, you can: no lid nailed down but the powder store's.)
		container(cr, "Crate", { "General" }, nil, nil, 1.5)
	end
	aToolbox(226, -12, Vector3.new(0, 0, -1), "Toolbox", { "Yard", "Lift" })
	do -- a timber gantry over the rails with the yard's one lantern
		local a, b = floorAt(220, -6), floorAt(220, 10)
		local capY = math.max(a.Y, b.Y) + 8
		for _, p in { a, b } do
			box(
				dressing,
				"Post",
				Vector3.new(0.9, capY - p.Y + 0.6, 0.9),
				CFrame.new(p.X, (capY + p.Y - 0.6) / 2, p.Z),
				C.TimberDark
			)
		end
		Props.beam(
			dressing,
			Vector3.new(a.X, capY + 0.45, a.Z - 0.8),
			Vector3.new(b.X, capY + 0.45, b.Z + 0.8),
			1,
			1,
			C.Timber
		)
		table.insert(
			out.Lanterns,
			Props.lantern(
				dressing,
				Vector3.new(a.X, capY - 0.05, a.Z + 9),
				true,
				{ drop = 1.6, flicker = 0.6, brightness = 0.75 }
			)
		)
	end
	do -- the lift room: a plank hut against the yard's east side
		local f = floorAt(244, -14)
		local y0 = f.Y
		local function wall(cx: number, cz: number, sx: number, sz: number)
			box(
				objective,
				"HutWall",
				Vector3.new(sx, 8.4, sz),
				CFrame.new(f.X + cx, y0 + 4, f.Z + cz),
				C.Timber,
				Enum.Material.WoodPlanks
			)
		end
		wall(-5, 0, 0.4, 9.4)
		wall(5, 0, 0.4, 9.4)
		wall(0, -4.5, 10.4, 0.4)
		wall(-3.4, 4.5, 3.6, 0.4)
		wall(3.4, 4.5, 3.6, 0.4)
		box(objective, "HutHeader", Vector3.new(3.4, 1.1, 0.4), CFrame.new(f.X, y0 + 7.55, f.Z + 4.5), C.TimberDark)
		box(
			objective,
			"HutRoof",
			Vector3.new(10.8, 0.4, 9.8),
			CFrame.new(f.X, y0 + 8.35, f.Z),
			C.TimberDark,
			Enum.Material.WoodPlanks
		)
		local door = box(
			objective,
			"Door",
			Vector3.new(3.15, 6.9, 0.3),
			CFrame.new(f.X, y0 + 3.5, f.Z + 4.5),
			Color3.fromRGB(66, 50, 36),
			Enum.Material.WoodPlanks
		)
		weld(
			door,
			box(
				objective,
				"Ring",
				Vector3.new(0.4, 0.4, 0.4),
				door.CFrame * CFrame.new(1.1, 0, 0.25),
				C.Iron,
				Enum.Material.Metal
			)
		)
		out.Doors.Lift = {
			door = door,
			hinge = CFrame.new(f.X - 1.55, y0 + 3.5, f.Z + 4.5),
			label = "Lift room door",
			angle = 100,
		}
		h.sign(dressing, Vector3.new(f.X, y0 + 7.4, f.Z + 4.85), Vector3.new(0, 0, 1), "LIFT CONTROL", 3.4)
		-- Pinned up by the door: what's in there, and who had the spare keys (Objectives reads its
		-- title: the HUD names the key's places once someone's read it).
		note(
			paper(dressing, CFrame.new(f.X + 3.1, y0 + 4.3, f.Z + 4.725) * CFrame.Angles(math.rad(90), 0, math.rad(4))),
			"A notice on the lift room",
			"LIFT CONTROL. Authorised men only. Spare ladder section kept inside. Spare keys: the yard toolbox, the survey party's crate in the grotto, the chapel collection box."
		)
		local body, ldoor, lopen = locker(dressing, Vector3.new(f.X + 3.6, y0, f.Z - 2.6), Vector3.new(-1, 0, 0))
		container(body, "Lift-man's locker", { "LiftRoom" }, ldoor, lopen, 1.5)
		box(
			dressing,
			"Panel",
			Vector3.new(3.6, 3.2, 1.2),
			CFrame.new(f.X - 3.0, y0 + 1.55, f.Z - 3.4),
			C.Iron,
			Enum.Material.CorrodedMetal
		)
		for i = 1, 3 do
			local x = f.X - 4.2 + i * 0.6
			stick(
				dressing,
				"Lever",
				Vector3.new(x, y0 + 3.1, f.Z - 3.4),
				Vector3.new(x, y0 + 4.3, f.Z - 3.2 + (i - 2) * 0.3),
				0.14,
				C.Iron,
				Enum.Material.Metal
			)
		end
		note(
			paper(dressing, CFrame.new(f.X - 2.4, y0 + 3.17, f.Z - 3.3) * CFrame.Angles(0, 0.2, 0)),
			"The lift log",
			"Hoist jammed. Ladder rotten below the adit. Spare section in my locker. It kicks out on loose rubble: two men brace it, or wedge the foot."
		)
		table.insert(out.Lanterns, Props.lantern(dressing, Vector3.new(f.X, y0 + 8.15, f.Z), false, { drop = 0.8 }))
	end
	do
		local f, facing = spot(h, 232, -17, Vector3.new(4, 3, 4), Vector3.new(0, 0, -1))
		table.insert(out.Lockers, Props.cartHide(hides, f - Vector3.new(0, 0.2, 0), facing))
	end
	out.Places.Yard = floorAt(230, 0)
	patrol(out.Patrol.Yard, 230, 0)
	patrol(out.Patrol.Yard, 244, 8)
	table.insert(out.BatterySpots, on(240, 10))
	table.insert(out.CoinSpots, floorAt(214, -12) + Vector3.new(0, 1.4, 0))

	-- The magazine cage round the dynamite crate (powder store) --------------------------------------
	do
		local f = floorAt(84, -70)
		local y0 = f.Y
		local hw, hd = 3.4, 2.6
		local x0, x1, z0, z1 = f.X - hw, f.X + hw, f.Z - hd, f.Z + hd
		local function bars(a: Vector2, b: Vector2)
			local n = math.max(1, math.floor((b - a).Magnitude / 0.7))
			for i = 0, n do
				local p = a:Lerp(b, i / n)
				box(
					objective,
					"Bar",
					Vector3.new(0.14, 6.6, 0.14),
					CFrame.new(p.X, y0 + 3.15, p.Y),
					C.Iron,
					Enum.Material.CorrodedMetal
				)
			end
		end
		bars(Vector2.new(x0, z0), Vector2.new(x1, z0))
		bars(Vector2.new(x0, z1), Vector2.new(x1, z1))
		bars(Vector2.new(x1, z0), Vector2.new(x1, z1))
		bars(Vector2.new(x0, z0 + 2.45), Vector2.new(x0, z1))
		box(
			objective,
			"CageTop",
			Vector3.new(hw * 2 + 0.3, 0.2, hd * 2 + 0.3),
			CFrame.new(f.X, y0 + 6.5, f.Z),
			C.Iron,
			Enum.Material.CorrodedMetal
		)
		-- The gate, on the west side, padlocked; it swings outward.
		local gate = Props.part(objective, {
			Name = "CageGate",
			Size = Vector3.new(0.2, 6.2, 2.3),
			CFrame = CFrame.new(x0, y0 + 3.2, z0 + 1.22),
			Transparency = 1,
		})
		for i = 0, 3 do
			weld(
				gate,
				box(
					objective,
					"GateBar",
					Vector3.new(0.16, 6.2, 0.16),
					CFrame.new(x0, y0 + 3.2, z0 + 0.25 + i * 0.64),
					C.Iron,
					Enum.Material.CorrodedMetal
				)
			)
		end
		for _, y in { -2.6, 2.6 } do
			weld(
				gate,
				box(
					objective,
					"GateRail",
					Vector3.new(0.18, 0.18, 2.2),
					CFrame.new(x0, y0 + 3.2 + y, z0 + 1.22),
					C.Iron,
					Enum.Material.CorrodedMetal
				)
			)
		end
		weld(
			gate,
			box(
				objective,
				"Padlock",
				Vector3.new(0.4, 0.5, 0.3),
				CFrame.new(x0 - 0.22, y0 + 3.2, z0 + 2.2),
				Color3.fromRGB(120, 96, 50),
				Enum.Material.Metal
			)
		)
		out.Cage = { door = gate, hinge = CFrame.new(x0, y0 + 3.2, z0 + 0.05), label = "Magazine cage", angle = -105 }
		h.sign(
			dressing,
			Vector3.new(x0 - 0.15, y0 + 5.6, z0 + 4),
			Vector3.new(-1, 0, 0),
			"MAGAZINE",
			2.6,
			Color3.fromRGB(190, 60, 40)
		)
	end

	-- Containers and notes in the older areas ---------------------------------------------------------
	aSack(-224, 14, "Miner's bag", { "General" })
	aToolbox(-240, -2, Vector3.new(-1, 0, 0), "Toolbox", { "General" })
	note(
		paper(dressing, CFrame.new(floorAt(-218, -9) + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 1.1, 0)),
		"A letter, trodden into the dirt",
		"If the cage fails, follow the main drift east to the shaft. Don't stop. Don't run with a light. Whatever you hear in the rock, don't look up. - Hale"
	)
	aToolbox(-100, 8, Vector3.new(0, 0, 1), "Toolbox", { "General" })
	aSack(-68.5, -89.5, "Dead miner's satchel", { "General" })
	aSack(-44, 132, "Miner's bag", { "General" })
	do -- the shrine's offering box
		local f = spot(h, -32, 128, Vector3.new(1.4, 1, 1.2))
		local ob = box(
			dressing,
			"OfferingBox",
			Vector3.new(1.4, 0.9, 1.1),
			CFrame.new(f + Vector3.new(0, 0.42, 0)) * CFrame.Angles(0, 0.4, 0),
			Color3.fromRGB(60, 44, 30),
			Enum.Material.WoodPlanks
		)
		container(ob, "Offering box", { "General" }, nil, nil, 1)
	end
	do -- the toolbox on the Black Pool's island
		local b, lid, open = toolbox(dressing, floorAt(70, 112.5), Vector3.new(-1, 0, 0))
		container(b, "Rusted toolbox", { "Wire" }, lid, open, 1.4)
	end
	do -- the junction's crate, the office drawers and cabinet, the store's toolbox
		local cf = spot(h, 88, 12, Vector3.new(2.6, 2.2, 2.4))
		container(
			Props.crate(dressing, cf, Vector3.new(2.6, 2.2, 2.4), 0.5),
			"Crate",
			{ "General", "Caps" },
			nil,
			nil,
			1.5
		)
		local f = floorAt(-22, -40)
		for _, x in { -1.9, 1.9 } do
			local ped = box(
				dressing,
				"Drawers",
				Vector3.new(1.5, 2.75, 2.2),
				CFrame.new(f + Vector3.new(x, 1.37, 0)),
				Color3.fromRGB(64, 48, 32),
				Enum.Material.Wood
			)
			for k = 0, 2 do
				deco(
					dressing,
					"Knob",
					Vector3.new(0.2, 0.2, 0.2),
					ped.CFrame * CFrame.new(0, 0.8 - k * 0.8, -1.15),
					C.Iron,
					Enum.Material.Metal
				)
			end
			container(ped, "Desk drawers", { "Office", "Caps" }, nil, nil, 1.3)
		end
		local kf, kfacing = spot(h, -13, -44, Vector3.new(2.2, 4.4, 1.8), Vector3.new(1, 0, 0))
		local cab = box(
			dressing,
			"Cabinet",
			Vector3.new(2.2, 4.4, 1.8),
			frameAt(kf, kfacing) * CFrame.new(0, 2.2, 0),
			Color3.fromRGB(68, 72, 66),
			Enum.Material.CorrodedMetal
		)
		container(cab, "Filing cabinet", { "Office", "Caps" }, nil, nil, 1.5)
		note(
			paper(dressing, CFrame.new(f.X + 0.6, f.Y + 3.23, f.Z - 0.8) * CFrame.Angles(0, -0.5, 0)),
			"A foreman's memo",
			"No. 9 level SEALED 3rd Oct by company order. Men unaccounted for: 14. Brother Amos (chaplain) refused to come up. Chapel key kept in this office."
		)
		aToolbox(64, -74, Vector3.new(-1, 0, 0), "Toolbox", { "General" })
	end

	-- More places to look, all over the mine (what's in them is dealt each round) --------------------
	do -- the landing: the lamp-man's locker, by the wreck
		local f, facing = spot(h, -232, -16, Vector3.new(2.4, 6, 2.2), Vector3.new(0, 0, -1))
		local body, door, open = locker(dressing, f, facing)
		container(body, "Lamp-man's locker", { "General" }, door, open, 1.4)
	end
	aToolbox(-170, 5, Vector3.new(0, 0, 1), "Tool chest", { "General" }) -- the main drift
	-- the Warrens: what the lost men dropped
	aTin(-164, -30, nil, Vector3.new(1.4, 0.8, 1), Color3.fromRGB(120, 110, 90), "Candle tin", { "General" })
	aTin(-150, -80, nil, Vector3.new(1.2, 0.9, 0.9), Color3.fromRGB(96, 98, 92), "Dinner pail", { "General" })
	aSack(-122, -146, "Ore sample bag", { "General" })
	aSack(-92, 70, "Knapsack", { "General" }) -- the Teeth
	aTin(36, 88, nil, Vector3.new(1.5, 0.8, 1.1), Color3.fromRGB(110, 92, 64), "Tin box", { "General" }) -- pool shore
	do -- the junction: the shot-firer's box (the blasting caps live apart from the powder)
		local _, f, facing = aTin(
			88,
			-15,
			Vector3.new(0, 0, -1),
			Vector3.new(1.9, 1.2, 1.2),
			Color3.fromRGB(70, 74, 66),
			"Shot-firer's box",
			{ "Caps" }
		)
		out.Places.ShotFirer = f
		local side = Vector3.new(-facing.Z, 0, facing.X)
		local at = Props.floor(f + side * 2.4 + facing * 0.6, 2) or (f + side * 2.4)
		note(
			paper(dressing, CFrame.new(at + Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0.7, 0)),
			"The shot-firer's log",
			"2nd Oct. Caps kept APART from the powder, per regulations: my box here, spares in the foreman's office. Fuse wire: a spool in the toolbox on the Black Pool island, one with the survey man in the grotto, one in the chapel vestry (the foreman has that key). No cap, no shot."
		)
	end
	aToolbox(104, 3.5, Vector3.new(0, 0, 1), "Tool chest", { "General" }) -- the shaft drift
	aCrate(90, -86, Vector3.new(2.4, 2, 2.2), "Crate", { "General" }) -- the powder store
	aCrate(214, -16, Vector3.new(2.6, 2.2, 2.4), "Crate", { "General" }, "No. 1") -- the shaft yard

	-- Still more to rummage through: every search takes a while and makes a noise, and the
	-- more of them a group opens, the more chances it has to find them at it. Detailed ones:
	-- the lamp room's shelves, dead men with their snap bags, barrels and drums.
	-- (A Creator Store mesh where there's one, else a part-built stand-in.)
	local function aStore(
		name: string,
		x: number,
		z: number,
		size: Vector3,
		wall: Vector3?,
		label: string,
		tags: { string },
		time: number,
		noise: number
	)
		local f, facing = spot(h, x, z, size + Vector3.new(0.4, 0, 0.4), wall)
		local cf = CFrame.lookAt(f, f + facing) * CFrame.Angles(0, R(-0.6, 0.6), 0)
		local m = Props.store(name, cf * CFrame.new(0, -0.05, 0), dressing)
		local part = m and Props.mainPart(m)
		if m and part then
			m.Name = label
		else
			if m then
				m:Destroy()
			end
			part = Props.part(dressing, {
				Name = label,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(size.Y, math.min(size.X, size.Z), math.min(size.X, size.Z)),
				CFrame = CFrame.new(f + Vector3.new(0, size.Y / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = if name == "WoodBarrel" then BOXWOOD else C.Rust,
				Material = if name == "WoodBarrel" then Enum.Material.WoodPlanks else Enum.Material.CorrodedMetal,
			})
		end
		container(part :: BasePart, label, tags, nil, nil, time, noise)
	end
	-- A dead man sat against the rock, his snap bag (canvas, a strap, a tin cup tied on) by him.
	local function aDeadMan(x: number, z: number, wall: Vector3?, label: string, tags: { string })
		local f, facing = spot(h, x, z, Vector3.new(2.4, 2, 2.2), wall)
		Props.skeleton(dressing, f, facing, {})
		local cf = CFrame.lookAt(f, f + facing)
		local side = (cf * CFrame.new(1.7, 0, 0.3)).Position
		local g = Props.floor(side, 2) or f
		local bag = Props.egg(
			dressing,
			Vector3.new(1.4, 0.75, 1.05),
			CFrame.new(g + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, R(0, 6.28), R(-0.1, 0.1)),
			C.Canvas:Lerp(Color3.fromRGB(60, 50, 40), R()),
			Enum.Material.Fabric
		)
		bag.Name = "SnapBag"
		deco(
			dressing,
			"Strap",
			Vector3.new(0.1, 0.1, 1.6),
			bag.CFrame * CFrame.new(0, 0.34, 0),
			C.Rope,
			Enum.Material.Fabric
		)
		local cup = deco(
			dressing,
			"Cup",
			Vector3.new(0.4, 0.34, 0.34),
			bag.CFrame * CFrame.new(0.55, 0.2, 0.3) * CFrame.Angles(0, 0, math.rad(90)),
			TIN,
			Enum.Material.CorrodedMetal
		)
		cup.Shape = Enum.PartType.Cylinder
		container(bag, label, tags, nil, nil, 1.8, 10)
	end
	-- Shelves against the rock with whatever's left on them (lamps, pails, tins).
	local function aShelf(x: number, z: number, wall: Vector3, label: string, tags: { string }, what: string)
		local size = Vector3.new(4.2, 5.6, 1.3)
		local f, facing = spot(h, x, z, size, wall)
		local cf = frameAt(f, facing)
		for _, sx in { -1.95, 1.95 } do
			box(dressing, "Upright", Vector3.new(0.3, 5.6, 1.3), cf * CFrame.new(sx, 2.8, 0), C.TimberDark)
		end
		local boards = {}
		for _, y in { 0.45, 2.15, 3.85, 5.45 } do
			table.insert(
				boards,
				box(
					dressing,
					"Shelf",
					Vector3.new(3.6, 0.18, 1.25),
					cf * CFrame.new(0, y, 0),
					C.Timber:Lerp(C.TimberDark, R()),
					Enum.Material.WoodPlanks
				)
			)
		end
		for i = 1, 3 do
			local y = ({ 0.54, 2.24, 3.94 })[i]
			for k = 1, 3 do
				if R() < 0.25 then
					continue -- a gap where something was taken
				end
				local at = cf * CFrame.new(-1.15 + (k - 1) * 1.15 + R(-0.15, 0.15), y, R(-0.15, 0.15))
				if what == "lamps" then
					-- a miner's oil lamp: brass pot, glass, a wire hook
					local pot = deco(
						dressing,
						"Lamp",
						Vector3.new(0.45, 0.42, 0.42),
						at * CFrame.new(0, 0.22, 0) * CFrame.Angles(0, 0, math.rad(90)),
						Color3.fromRGB(150, 118, 58),
						Enum.Material.Metal
					)
					pot.Shape = Enum.PartType.Cylinder
					local glass = deco(
						dressing,
						"LampGlass",
						Vector3.new(0.5, 0.3, 0.3),
						at * CFrame.new(0, 0.68, 0) * CFrame.Angles(0, 0, math.rad(90)),
						Color3.fromRGB(150, 150, 130),
						Enum.Material.Glass
					)
					glass.Shape = Enum.PartType.Cylinder
					glass.Transparency = 0.5
					deco(
						dressing,
						"LampHook",
						Vector3.new(0.06, 0.4, 0.06),
						at * CFrame.new(0, 1.05, 0),
						C.Iron,
						Enum.Material.Metal
					)
				else
					local pail = deco(
						dressing,
						"Pail",
						Vector3.new(0.75, 0.62, 0.62),
						at * CFrame.new(0, 0.37, 0) * CFrame.Angles(0, 0, math.rad(90)),
						TIN:Lerp(C.Rust, R()),
						Enum.Material.CorrodedMetal
					)
					pail.Shape = Enum.PartType.Cylinder
				end
			end
		end
		container(boards[2], label, tags, nil, nil, 1.9, 14)
	end
	local toN, toS, toW = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0)
	aShelf(-224, -18, toN, "Lamp-room shelves", { "General" }, "lamps") -- the landing
	aStore("WoodBarrel", -231, 17, Vector3.new(3, 2.9, 3), toS, "Water barrel", { "General" }, 1.6, 16)
	aStore("WoodBarrel", -118, 10, Vector3.new(3, 2.9, 3), toS, "Barrel", { "General" }, 1.6, 16) -- main drift
	-- the Warrens: a pack dropped in a passage, a lamp tin, and a man who got no further
	aSack(-137, -92, "Knapsack", { "General" })
	aTin(-88, -127, nil, Vector3.new(1.3, 0.8, 0.9), Color3.fromRGB(104, 96, 80), "Lamp tin", { "General" })
	aDeadMan(-165, -125, toW, "Dead miner's snap bag", { "General" })
	-- the Teeth
	aDeadMan(-82, 134, toS, "Dead miner's snap bag", { "General" })
	do
		local f = spot(h, -34, 80, Vector3.new(3.2, 3, 3.2))
		local m =
			Props.store("Crate", CFrame.new(f - Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, R(0, 6.28), 0), dressing)
		local part = m and Props.mainPart(m)
		if not part then
			part = Props.crate(dressing, f, Vector3.new(2.8, 2.6, 2.8), R(0, 6.28), "No. 9")
		end
		container(part :: BasePart, "Supply crate", { "General" }, nil, nil, 1.7, 16)
	end
	aStore("WoodBarrel", 42, 78, Vector3.new(3, 2.9, 3), toN, "Rotten barrel", { "General" }, 1.6, 16) -- pool shore
	-- the junction: the first-aid tin (white once)
	do
		local b =
			aTin(71, 13, toS, Vector3.new(1.6, 0.9, 1), Color3.fromRGB(176, 170, 152), "First-aid tin", { "General" })
		-- (on its front: the lid swings open)
		for _, sz in { Vector3.new(0.5, 0.14, 0.04), Vector3.new(0.14, 0.5, 0.04) } do
			deco(dressing, "Cross", sz, b.CFrame * CFrame.new(0, 0, -0.51), C.Red, Enum.Material.SmoothPlastic)
		end
	end
	aStore("RustyDrum", 67, -85, Vector3.new(2.2, 2.9, 2.2), toN, "Oil drum", { "General" }, 1.5, 18) -- the store
	aTin(132, -48, nil, Vector3.new(1.4, 0.7, 1), Color3.fromRGB(86, 92, 80), "Specimen box", { "General" }) -- grotto
	aShelf(-184, 73, toN, "Dinner-pail shelf", { "General" }, "pails") -- the camp

	-- One of these two tunnels caves in each round.
	table.insert(out.RouteBlocks, rubbleWall(objective, h, 6, 109.4, Vector3.new(1, 0, -0.1), "FallTeethPool"))
	table.insert(out.RouteBlocks, rubbleWall(objective, h, 79.4, 30, Vector3.new(0, 0, 1), "FallJunctionPool"))

	-- Where the teacher may start the night, and where blindlings may nest.
	out.MonsterSpawns = {
		floorAt(-62, 120) + Vector3.new(0, 4, 0),
		floorAt(92, 120) + Vector3.new(0, 4, 0),
		floorAt(120, -66) + Vector3.new(0, 4, 0),
	}
	out.NestSites = { floorAt(-96, 128), floorAt(128, -58), floorAt(-198, 98) }

	-- Clutter to walk into in the dark: a bucket, a lamp, an oil can lying where people walk
	-- (a few per place, off the middle of the way). Kicked, they clatter and carry (server/Map/
	-- Props CLATTER); each round puts them back.
	local CLUTTER = {
		{ "OreBucket", -172, 80 }, -- the camp
		{ "OilCan", -181, 93 },
		{ "MineLamp", -168, 91 },
		{ "MineLamp", -207, -5 }, -- the landing
		{ "OreBucket", -56, 92 }, -- the Teeth
		{ "OreBucket", 74, 4 }, -- the junction
		{ "OilCan", 84, -5 },
		{ "MineLamp", 46, 81 }, -- the pool shore
		{ "OreBucket", 122, 126.5 }, -- the chapel passage
		{ "MineLamp", 115, -58 }, -- the grotto
		{ "OilCan", 223, -5 }, -- the shaft yard
		{ "OreBucket", 238, 9 },
		{ "MineLamp", -26, -33 }, -- the foreman's office
		{ "OreBucket", 190, -5 }, -- the shaft
	}
	local looseCount = 0
	for _, c in CLUTTER do
		local f = spot(h, c[2], c[3], Vector3.new(1.6, 1.6, 1.6))
		local m = Props.clutter(dressing, c[1], f + Vector3.new(0, 0.05, 0), R(0, math.pi * 2))
		if m and LooseProps.loosen(m) then
			looseCount += 1
		end
	end
	out.LooseCount = looseCount
	return out
end

return Areas
