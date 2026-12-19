-- ModuleScript → ServerScriptService.Server.Map.TruckLobby
-- The crew's lobby: a freight depot's back lot at night, far from anywhere. Four box trucks stand
-- nose to the depot with their roll-up doors open and their ramps down, backs to the middle of the
-- lot where you spawn. Walk up a ramp with your friends and you're a party (server/Tents reads the
-- Tents returned below, exactly as it read the canvas tents of the campfire lobby this replaced on
-- 2026-12-13, which went with the horror game: who's in, the host's mode, leaving). Round it: a chain-link fence with a chained gate, two sodium lamps, a burn barrel
-- with crates to sit on, the depot's shuttered dock, then earth, brush, conifers and low hills, so
-- the lot stands by itself in the dark with no edge of the world to see.
--
--   TruckLobby.build(parent) -> { Model, Center, Spawn, SpawnCFrame, Tents }   (Map/init: Map.Lobby)
--
-- Each of Tents (a truck's cargo box; the internal names stay "Tent"):
--   Id "Tent1".., Index, Name "Truck 1".., Model,
--   Base     the middle of the box's floor, looking out of the open back; with
--   Width, Depth, Height it is the box server/Tents.inside tests (the inside of the cargo box),
--   Door     an invisible part across the opening (Tents.atDoor: the top half of the ramp),
--   Sign     the TextLabel on the bay sign beside the ramp (the truck's name and who's in it),
--   Countdown the TextLabel over the back while a party's leaving,
--   Occupied the dome lamp's PointLight (Tents turns it on while someone's inside),
--   Slots    five places to stand in the box, facing out (a heist crew is up to five),
--   Exit     on the asphalt past the ramp's foot, facing away from the truck.
--
-- The trucks are the crew's own box truck (Nights/Career/Base.luau buildTruck), copied part for part
-- (Map can't require a night's modules): same sizes, paint and materials, so the lobby and the
-- game match. What differs is said where it does.
--
-- Everything is anchored and stands on the asphalt slab or on something that does. Lights: six cast
-- shadows (the two lot lamps and the four dome lamps); the rest don't.

local CollectionService = game:GetService("CollectionService")

local Build = require(script.Parent.Build)
local Nature = require(script.Parent.Nature)
local TruckLook = require(script.Parent.TruckLook)
local YardLook = require(script.Parent.YardLook)

local TruckLobby = {}

local M = Enum.Material

-- The lot -------------------------------------------------------------------------------------------
-- CENTER is the middle of the lot at the terrain's surface, where the campfire lobby's fire was
-- (client Atmosphere measures "at the lobby" from this x/z). The terrain is
-- filled up to SOIL, 2 below: smooth terrain settles its surface half a voxel above where a fill
-- stops. The asphalt is a slab whose top (TOP) is 0.4 over that, as at Career's base camp, and
-- everything on the lot stands on the slab: a raycast in the same frame as a terrain write misses
-- it, so nothing here measures the ground.
local CENTER = Vector3.new(0, 2, 1600)
local SOIL = CENTER - Vector3.new(0, 2, 0)
local TOP = CENTER.Y + 0.4
-- Lot coordinates, used by everything below: x east, y up from the asphalt, z south, from the
-- middle of the lot. You spawn in the south half looking north (-z) at the trucks.
local LOT = { x0 = -46, x1 = 46, z0 = -50, z1 = 44 } -- the asphalt; z0 is the depot's front wall
local FENCE_IN = 0.5 -- the fence line, in from the asphalt's edge
local FENCE_H = 9
local GATE = 8 -- half the gate's width (in the south fence, behind the spawn)
local DEPOT = { x0 = -52, x1 = 52, z0 = -81, h = 30 } -- the depot behind its front wall
local DOCK = { x0 = -34, x1 = 34, h = 4, d = 4 } -- its loading dock, along the wall
-- The terrain: bare earth under the asphalt and a voxel or two round it (grass blades would come
-- up through the slab's edge), grass beyond, out to EDGE either way. All of it on the 4-stud grid.
local EARTH = { x0 = -56, x1 = 56, z0 = -84, z1 = 48 }
local EDGE = 200
local DRIVE = 8 -- half the width of the drive out of the gate, south to the ROAD (z0..z1)
local ROAD = { z0 = 112, z1 = 128 }
local SPAWN_Z = 18
local PINES = 90 -- conifers outside the fence...
local TREE_PARTS = 600 -- ...as long as everything out there is under this many parts

-- Party trucks --------------------------------------------------------------------------------------
-- A truck's frame is Career's: the pivot on the asphalt under it, LookVector the cab's way (north).
-- The cab's front is 13.5 ahead of the pivot, the cargo box runs from 5.5 ahead to 11 behind, its
-- floor 3.6 up, and the ramp's foot is 19 behind.
local TRUCK_X = { -27, -9, 9, 27 } -- Truck 1..4, left to right as you spawn: 8.4 between boxes
local TRUCK_Z = -26
local FLOOR = 3.6 -- the cargo box's floor top
local BOX = { w = 9.6, z0 = -5.5, z1 = 11, top = 12 } -- outside width, front and rear edges, ceiling
local OPENING = { w = 8.6, h = 7.4 } -- the open back: between the corner posts, floor to the rolled door
local RAMP_RUN = 8 -- (FLOOR of rise: 24 degrees)
-- Where a party stands (x across, z along; the box's own frame, -z out of the back): two well in,
-- two nearer the door, a fifth between them. Clear of the bench (x 2.95 on) and the cargo up front.
local SLOTS = { { -1.7, 1.75 }, { 1.7, 1.75 }, { -1.7, -2.25 }, { 1.7, -2.25 }, { 0, -0.25 } }
local EXIT_PAST = 3 -- the Exit, this far past the ramp's foot (11 from the door: server/Tents DOOR_CLEAR is 8)

-- Career's truck paint (Base.luau buildTruck).
local PAINT = Color3.fromRGB(178, 176, 168) -- (an old white, never pure: the night grade blows pure white out)
local TRIM = Color3.fromRGB(120, 122, 124)
local DARK = Color3.fromRGB(34, 34, 36)
local TIRE = Color3.fromRGB(26, 26, 28)
local PLY = Color3.fromRGB(150, 118, 82)
local WINDOW = Color3.fromRGB(40, 46, 52)
local WARM = Color3.fromRGB(255, 222, 176) -- the dome lamp, lit
local DOME_OFF = Color3.fromRGB(122, 114, 100)
-- The lot's.
local ASPHALT = Color3.fromRGB(62, 62, 64)
local CONCRETE = Color3.fromRGB(146, 144, 138)
local LINE = Color3.fromRGB(204, 200, 188) -- (lot paint)
local YELLOW = Color3.fromRGB(196, 160, 58)
local STEEL = Color3.fromRGB(96, 100, 104)
local POST = Color3.fromRGB(104, 106, 108)
local MESH = Color3.fromRGB(120, 124, 126)
local SODIUM = Color3.fromRGB(255, 160, 80) -- the lot lamps' lenses (Map/Woods' road lamps)
local SODIUM_LIGHT = Color3.fromRGB(255, 166, 92)
local BULB = Color3.fromRGB(255, 212, 166) -- the small white lamps: bay signs, wall packs
local INK = Color3.fromRGB(40, 30, 24)
local PAPER = Color3.fromRGB(206, 194, 160)

-- Never touched, never in a ray's way, no shadow: trim, paint, anything out of reach.
local DECO = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
-- Invisible and solid: what stands in for a shape nobody should get into or past.
local BLOCK = { Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false }
local GLASS = { Transparency = 0.45, Reflectance = 0.08, CastShadow = false }

-- Builders ------------------------------------------------------------------------------------------

local function with(props: { [string]: any }, more: { [string]: any }): { [string]: any }
	local out = table.clone(props)
	for k, v in more do
		out[k] = v
	end
	return out
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	-- (nothing in the lobby listens for a touch)
	local p =
		Build.part({ Name = name, Size = size, CFrame = cf, Color = color, Material = material, CanTouch = false })
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- A frame in lot coordinates.
local function lot(x: number, y: number, z: number): CFrame
	return CFrame.new(CENTER.X + x, TOP + y, CENTER.Z + z)
end

-- A part by its extents in lot coordinates, unturned.
local function slab(
	parent: Instance,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	return part(
		parent,
		name,
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		lot((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		color,
		material,
		props
	)
end

-- An upright cylinder standing at `y0` on (x, z) in lot coordinates, turned `yaw` about its axis.
local function drum(
	parent: Instance,
	name: string,
	x: number,
	y0: number,
	z: number,
	height: number,
	diameter: number,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
): Part
	local p = part(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		lot(x, y0 + height / 2, z) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local label = Build.new("TextLabel", {
		BackgroundTransparency = 1,
		TextScaled = true,
		TextWrapped = true,
		Font = Enum.Font.Oswald,
		TextColor3 = Color3.fromRGB(232, 224, 210),
	})
	for k, v in props do
		(label :: any)[k] = v
	end
	label.Parent = parent
	return label
end

-- The trucks ----------------------------------------------------------------------------------------

type Put = (
	name: string,
	size: Vector3,
	lcf: CFrame,
	color: Color3,
	material: Enum.Material,
	props: { [string]: any }?
) -> Part

-- Chassis, wheels, tank, bumper. (Career's, but: the chassis runs 0.4 further back, so the rear
-- bumper is on it and not hanging behind it; the mud flaps reach up to the floor they hang from.)
local function truckChassis(put: Put)
	put("Chassis", Vector3.new(7.6, 1.4, 24.4), CFrame.new(0, 2.3, -1.3), DARK, M.Metal)
	for _, z in { -9.8, 5.5, 8.8 } do
		local xs = if z < 0 then { 4.1 } else { 3.5, 4.75 }
		for _, x in xs do
			for _, side in { -1, 1 } do
				put("Wheel", Vector3.new(1.2, 3.4, 3.4), CFrame.new(side * x, 1.7, z), TIRE, M.Rubber, {
					Shape = Enum.PartType.Cylinder,
				})
			end
		end
		for _, side in { -1, 1 } do
			local outer = if z < 0 then 4.1 else 4.75
			put(
				"Hub",
				Vector3.new(0.12, 1.7, 1.7),
				CFrame.new(side * (outer + 0.62), 1.7, z),
				TRIM,
				M.Metal,
				with(DECO, { Shape = Enum.PartType.Cylinder })
			)
		end
	end
	for _, side in { -1, 1 } do
		put("MudFlap", Vector3.new(1.4, 2.3, 0.1), CFrame.new(side * 4.1, 1.95, 10.6), TIRE, M.Rubber, DECO)
	end
	put(
		"FuelTank",
		Vector3.new(3.4, 1.6, 1.6),
		CFrame.new(-3.9, 2.4, -4.2) * CFrame.Angles(0, math.pi / 2, 0),
		TRIM,
		M.Metal,
		{ Shape = Enum.PartType.Cylinder }
	)
	put("RearBumper", Vector3.new(9, 0.6, 0.5), CFrame.new(0, 2.2, 11.05), DARK, M.Metal)
end

-- (Career's, but the fascia is 0.04 narrower than the cab, whose sides it shared a plane with, and
-- the headlamps stand 0.04 proud of the grille they overlap.)
local function truckCab(put: Put)
	put("Cab", Vector3.new(9, 5.6, 6.3), CFrame.new(0, 6.2, -9.5), PAINT, M.SmoothPlastic)
	put("Fascia", Vector3.new(8.96, 2.4, 1.2), CFrame.new(0, 3.4, -13), PAINT, M.SmoothPlastic)
	put("Grille", Vector3.new(6.4, 1.6, 0.15), CFrame.new(0, 3.6, -13.65), DARK, M.DiamondPlate, DECO)
	put("Bumper", Vector3.new(9.6, 0.9, 0.6), CFrame.new(0, 2.3, -13.8), DARK, M.Metal)
	for _, side in { -1, 1 } do
		put(
			"Headlamp",
			Vector3.new(1.4, 0.8, 0.19),
			CFrame.new(side * 3.5, 3.9, -13.67),
			Color3.fromRGB(196, 190, 170),
			M.SmoothPlastic,
			DECO
		)
		put("SideWindow", Vector3.new(0.2, 2.2, 3.2), CFrame.new(side * 4.52, 7.4, -10.2), WINDOW, M.Glass, GLASS)
		put("Handle", Vector3.new(0.1, 0.2, 0.6), CFrame.new(side * 4.55, 6, -8.6), DARK, M.Metal, DECO)
		put("MirrorArm", Vector3.new(0.9, 0.15, 0.15), CFrame.new(side * 4.9, 7.6, -11.6), DARK, M.Metal, DECO)
		put("Mirror", Vector3.new(0.25, 1.3, 0.7), CFrame.new(side * 5.4, 7.6, -11.6), DARK, M.Metal, DECO)
	end
	put(
		"Windshield",
		Vector3.new(8, 2.5, 0.2),
		CFrame.new(0, 7.5, -12.7) * CFrame.Angles(math.rad(10), 0, 0),
		WINDOW,
		M.Glass,
		GLASS
	)
	for i = -1, 1 do
		put(
			"Marker",
			Vector3.new(0.4, 0.2, 0.3),
			CFrame.new(i * 1.1, 9.1, -12.4),
			Color3.fromRGB(190, 120, 50),
			M.SmoothPlastic,
			DECO
		)
	end
end

-- The cargo box: an aluminium shell, plywood lining, the back open with its door rolled up under
-- the roof. Returns the header over the opening. (Career's, but where two faces shared a plane one
-- is now 0.02 or more proud: the rear posts and the header of the box's sides, the roof trims and
-- skirts of its ends.)
local function truckBox(put: Put): Part
	local len, mid = BOX.z1 - BOX.z0, (BOX.z0 + BOX.z1) / 2
	put(
		"Floor",
		Vector3.new(BOX.w, 0.5, len),
		CFrame.new(0, FLOOR - 0.25, mid),
		Color3.fromRGB(110, 84, 60),
		M.WoodPlanks
	)
	for _, side in { -1, 1 } do
		put("Wall", Vector3.new(0.3, 8.4, len), CFrame.new(side * 4.65, 7.8, mid), PAINT, M.SmoothPlastic)
		put("Lining", Vector3.new(0.08, 7.6, 16), CFrame.new(side * 4.46, 7.6, mid), PLY, M.Wood)
		for _, y in { 5, 7.4, 9.8 } do
			put(
				"RubRail",
				Vector3.new(0.12, 0.35, 16),
				CFrame.new(side * 4.38, y, mid),
				Color3.fromRGB(96, 72, 50),
				M.Wood,
				DECO
			)
		end
		put("ETrack", Vector3.new(0.06, 0.25, 16), CFrame.new(side * 4.4, 8.6, mid), TRIM, M.Metal, DECO)
		-- (Map/TruckLook's CLEAN_FACES, 2026-12-18: 0.04 proud of the box's side, not 0.02, and the
		-- header below 0.04 proud of the posts.)
		put(
			"Post",
			Vector3.new(0.5, 8.4, 0.5),
			CFrame.new(side * TruckLook.proud(4.59, 4.57), 7.8, BOX.z1),
			TRIM,
			M.Metal
		)
		put("Corner", Vector3.new(0.4, 8.4, 0.4), CFrame.new(side * 4.7, 7.8, BOX.z0 + 0.1), TRIM, M.Metal, DECO)
		put("RoofTrim", Vector3.new(0.4, 0.4, len + 0.06), CFrame.new(side * 4.7, 12.2, mid), TRIM, M.Metal, DECO)
		put("Skirt", Vector3.new(0.4, 0.6, len + 0.06), CFrame.new(side * 4.75, 3.3, mid), DARK, M.Metal, DECO)
	end
	put("Bulkhead", Vector3.new(BOX.w, 8.4, 0.3), CFrame.new(0, 7.8, BOX.z0 + 0.15), PAINT, M.SmoothPlastic)
	put("BulkheadLining", Vector3.new(8.8, 7.6, 0.08), CFrame.new(0, 7.6, BOX.z0 + 0.34), PLY, M.Wood, DECO)
	put("Roof", Vector3.new(BOX.w, 0.3, len), CFrame.new(0, BOX.top + 0.15, mid), PAINT, M.SmoothPlastic)
	local header =
		put("Header", Vector3.new(TruckLook.proud(9.76, 9.68), 0.9, 0.56), CFrame.new(0, 11.6, BOX.z1), TRIM, M.Metal)
	-- (Career's door, as it is when open.)
	put(
		"DoorRoll",
		Vector3.new(OPENING.w, 0.9, 0.9),
		CFrame.new(0, 11.45, 10.3),
		Color3.fromRGB(165, 163, 155),
		M.Metal
	)
	return header
end

-- The pinboard on the left wall (where the crew's truck has its job board; this one has no prompt:
-- the host picks the job in the party panel).
local function pinboard(put: Put)
	local onWall = CFrame.Angles(0, math.rad(90), 0)
	put(
		"BoardFrame",
		Vector3.new(4.8, 3.4, TruckLook.proud(0.18, 0.1)), -- (CLEAN_FACES: its face was 0.02 off the rub rail's)
		CFrame.new(TruckLook.proud(-4.36, -4.35), 7.9, -0.6) * onWall,
		Color3.fromRGB(70, 52, 36),
		M.Wood,
		DECO
	)
	local board = put(
		"Pinboard",
		Vector3.new(4.4, 3.0, 0.15),
		CFrame.new(-4.25, 7.9, -0.6) * onWall,
		Color3.fromRGB(150, 112, 70),
		M.Fabric,
		DECO
	)
	local gui = Build.new("SurfaceGui", {
		Face = Enum.NormalId.Back,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = 60,
		LightInfluence = 1,
		MaxDistance = 90,
		Parent = board,
	})
	text(gui, { Size = UDim2.fromScale(1, 0.2), Position = UDim2.fromScale(0, 0.04), Text = "JOBS", TextColor3 = INK })
	local paper = Build.new("Frame", {
		Size = UDim2.fromScale(0.62, 0.62),
		Position = UDim2.fromScale(0.19, 0.28),
		Rotation = -2,
		BackgroundColor3 = PAPER,
		BorderSizePixel = 0,
		Parent = gui,
	})
	text(paper, {
		Size = UDim2.fromScale(0.9, 0.3),
		Position = UDim2.fromScale(0.05, 0.08),
		Text = "NIGHT WORK",
		Font = Enum.Font.SpecialElite,
		TextColor3 = INK,
	})
	text(paper, {
		Size = UDim2.fromScale(0.86, 0.44),
		Position = UDim2.fromScale(0.07, 0.46),
		Text = "Drivers, movers, no questions\nCash every morning",
		Font = Enum.Font.SpecialElite,
		TextColor3 = INK,
	})
end

-- Inside: the dome lamp, the bench with its blankets, the pinboard, and cargo strapped up front.
-- Returns the dome's light, off. (Career's bench, but its legs reach the floor.)
-- (2026-12-18, Map/YardLook, the crew's own truck's too: the lamp's fitting, a slatted bench, folded
-- blankets, framed crates and a duffel, each a piece of its own in the truck `m` at `at`. Each
-- answers nil when its kind is kept old, and then what was here is laid. The dice are drawn as
-- they always were.)
local function truckInside(put: Put, rng: Random, m: Instance, at: CFrame): PointLight
	local dome = put("Lamp", Vector3.new(1.4, 0.3, 0.8), CFrame.new(0, 11.85, 3), DOME_OFF, M.Glass, {
		CanCollide = false,
		CastShadow = false,
		Transparency = 0.15,
	})
	-- On while someone's inside (server/Tents), so a party's truck glows out of its open back. It
	-- casts shadows: a light that doesn't shines straight through the box's walls onto the lot.
	local occupied = Build.new("PointLight", {
		Name = "Occupied",
		Color = WARM,
		Range = 18,
		Brightness = 1.3,
		Shadows = true,
		Enabled = false,
		Parent = dome,
	})
	occupied:GetPropertyChangedSignal("Enabled"):Connect(function()
		dome.Material = if occupied.Enabled then M.Neon else M.Glass
		dome.Color = if occupied.Enabled then WARM else DOME_OFF
	end)

	YardLook.quiet(YardLook.dome(m, at * CFrame.new(0, BOX.top, 3), 1.4, 0.8, 7.5))
	if not YardLook.quiet(YardLook.bench(m, at * CFrame.new(-3.6, FLOOR, 4.5), 7, 1.825)) then
		put("Bench", Vector3.new(1.3, 0.25, 7), CFrame.new(-3.6, 5.3, 4.5), Color3.fromRGB(104, 80, 56), M.WoodPlanks)
		for _, z in { 1.4, 7.6 } do
			put(
				"BenchLeg",
				Vector3.new(1.1, 1.575, 0.3),
				CFrame.new(-3.6, 4.3875, z),
				Color3.fromRGB(80, 62, 44),
				M.Wood
			)
		end
	end
	local wool = if rng:NextNumber() < 0.5 then Color3.fromRGB(62, 70, 84) else Color3.fromRGB(84, 62, 58)
	local wool2 = Color3.fromRGB(74, 66, 60)
	if not YardLook.quiet(YardLook.blankets(m, at * CFrame.new(-3.6, 5.425, 6.6), wool, wool2)) then
		put("Blankets", Vector3.new(1.15, 0.5, 1.7), CFrame.new(-3.6, 5.675, 6.6), wool, M.Fabric)
		put(
			"Blankets",
			Vector3.new(1.05, 0.32, 1.5),
			CFrame.new(-3.62, 6.085, 6.55) * CFrame.Angles(0, math.rad(6), 0),
			wool2,
			M.Fabric
		)
	end
	pinboard(put)
	-- Up against the bulkhead, on the right: a crate, a smaller one on it, a duffel beside them.
	-- (The left corner stays clear.)
	local crate = Color3.fromRGB(110, 84, 54)
	local shown = { math.pi, math.pi / 2 } -- (the sides that show: the back's and the middle's)
	local big = Vector3.new(2.4, 2, 1.9)
	if not YardLook.quiet(YardLook.crate(m, at * CFrame.new(2.9, FLOOR, -4), big, crate, "truckcargo", shown)) then
		put("Crate", big, CFrame.new(2.9, FLOOR + 1, -4), crate, M.WoodPlanks)
	end
	local small = Vector3.new(1.6, 1.3, 1.5)
	local onIt = CFrame.new(3, FLOOR + 2, -4.05) * CFrame.Angles(0, math.rad(rng:NextNumber(-14, 14)), 0)
	local darker = crate:Lerp(Color3.new(0, 0, 0), 0.18)
	if not YardLook.quiet(YardLook.crate(m, at * onIt, small, darker, "truckcargo", shown)) then
		put("Crate", small, onIt * CFrame.new(0, 0.65, 0), darker, M.WoodPlanks)
	end
	local lying = CFrame.new(0.2, FLOOR, -4.3) * CFrame.Angles(0, math.rad(rng:NextNumber(-10, 10)), 0)
	local canvas = if rng:NextNumber() < 0.5 then Color3.fromRGB(52, 58, 50) else Color3.fromRGB(46, 48, 56)
	if not YardLook.quiet(YardLook.duffel(m, at * lying, canvas)) then
		put("Duffel", Vector3.new(2.5, 1.1, 1.1), lying * CFrame.new(0, 0.55, 0), canvas, M.Fabric, {
			Shape = Enum.PartType.Cylinder,
		})
	end
	return occupied
end

-- The ramp down from the back (Career's: a plate RAMP_RUN long with a rail each side), and an
-- unseen wedge filling the space under it, so nothing gets in there. (Under the box nothing's
-- needed: with the chassis and the wheels there's no room for a body, on its feet or knocked flat,
-- anywhere the box Tents tests reaches down to.)
local function truckRamp(put: Put, m: Instance, at: CFrame)
	local len = math.sqrt(RAMP_RUN * RAMP_RUN + FLOOR * FLOOR)
	local tilt = math.atan2(FLOOR, RAMP_RUN) -- (its -Z end, at the truck, is the high one)
	local cf = CFrame.new(0, FLOOR / 2 - 0.22, BOX.z1 + RAMP_RUN / 2) * CFrame.Angles(tilt, 0, 0)
	-- (the plate is 0.2 longer at each end than the run: its lip lies on the cargo floor, its foot
	-- is in the asphalt, and there's no notch to cross at the top)
	put("Ramp", Vector3.new(5, 0.4, len + 0.4), cf, TRIM, M.DiamondPlate)
	for _, side in { -1, 1 } do
		put("RampRail", Vector3.new(0.2, 0.5, len), cf * CFrame.new(side * 2.6, 0.35, 0), DARK, M.Metal, DECO)
	end
	-- Under the plate: a wedge just below its underside (a WedgePart is tall at its +Z, so it's
	-- turned to put that end at the truck).
	local h = FLOOR - (0.4 / math.cos(tilt) + 0.03)
	local run = h * RAMP_RUN / FLOOR
	Build.new(
		"WedgePart",
		with(BLOCK, {
			Name = "RampFill",
			Size = Vector3.new(5, h, run),
			CFrame = at * CFrame.new(0, h / 2, BOX.z1 + run / 2) * CFrame.Angles(0, math.pi, 0),
			Parent = m,
		})
	)
end

-- The bay sign: a plate on a steel post beside the ramp, a small lamp over it. Returns its label.
local function baySign(put: Put, index: number): TextLabel?
	local x, z = 6.4, BOX.z1 + 2.2
	put("SignPost", Vector3.new(0.35, 6.4, 0.35), CFrame.new(x, 3.2, z), STEEL, M.Metal)
	-- (Turned to face out of the back: a SurfaceGui's Front is the part's -Z.)
	local plate = put(
		"Sign",
		Vector3.new(3.8, 2.6, 0.15),
		CFrame.new(x, 4.6, z + 0.25) * CFrame.Angles(0, math.pi, 0),
		Color3.fromRGB(40, 36, 32),
		M.SmoothPlastic
	)
	local sign = Build.label(plate, "TRUCK " .. index, {
		PixelsPerStud = 60, -- (up to four lines go on it: the truck, the job, the party, "friends only")
		Font = Enum.Font.Oswald,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		LightInfluence = 0.25,
	})
	put("SignLampArm", Vector3.new(0.2, 0.2, 0.9), CFrame.new(x, 6.28, z + 0.55), STEEL, M.Metal, DECO)
	put("SignLampHead", Vector3.new(0.9, 0.25, 0.5), CFrame.new(x, 6.35, z + 0.95), DARK, M.Metal, DECO)
	local glow = put("SignLampGlow", Vector3.new(0.7, 0.08, 0.36), CFrame.new(x, 6.185, z + 0.95), BULB, M.Neon, DECO)
	Build.new("SpotLight", {
		Face = Enum.NormalId.Bottom,
		Angle = 130,
		Range = 12,
		Brightness = 1,
		Color = BULB,
		Shadows = false,
		Parent = glow,
	})
	return sign:FindFirstChildOfClass("TextLabel")
end

local function buildTruck(parent: Instance, index: number, at: CFrame, rng: Random)
	local m = Build.model("Tent" .. index, parent)
	local function put(
		name: string,
		size: Vector3,
		lcf: CFrame,
		color: Color3,
		material: Enum.Material,
		props: { [string]: any }?
	): Part
		return part(m, name, size, at * lcf, color, material, props)
	end
	truckChassis(put)
	truckCab(put)
	local header = truckBox(put)
	TruckLook.detail(put) -- (the outside's detail, the crew's own truck's too; TruckLook.ON = false: none)
	local occupied = truckInside(put, rng, m, at)
	truckRamp(put, m, at)
	local sign = baySign(put, index)

	-- The box as server/Tents sees it: the middle of its floor, looking out of the open back.
	local depth = BOX.z1 - BOX.z0
	local base = at * CFrame.new(0, FLOOR, (BOX.z0 + BOX.z1) / 2) * CFrame.Angles(0, math.pi, 0)
	local function point(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	-- The door: the whole opening. With Tents' DOOR_TAKES_YOU (off since 2026-12-14: you walk in
	-- on your own feet), Tents.atDoor takes you from 3.6 studs out in front of it and
	-- within 4 studs of its middle's height: anywhere on the top half of the ramp, but not from
	-- the asphalt beside the ramp (your middle is 4.3 under the door's there), so nobody walking
	-- by a truck's back corner is pulled in. Walk right in over the edge and you're in as well.
	local door = Build.part(with(BLOCK, {
		Name = "Door",
		Size = Vector3.new(OPENING.w, OPENING.h, 0.4),
		CFrame = base * CFrame.new(0, OPENING.h / 2, -depth / 2 - 0.2),
		CanCollide = false,
		Parent = m,
	}))
	door:SetAttribute("Floating", true)
	-- Countdown over the back while a party is leaving.
	local board = Build.new("BillboardGui", {
		Name = "Countdown",
		Size = UDim2.fromOffset(260, 60),
		StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0),
		MaxDistance = 90,
		LightInfluence = 0,
		Adornee = header,
		Parent = header,
	})
	local countdown = Build.new("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = Enum.Font.Oswald,
		TextScaled = true,
		TextColor3 = Color3.fromRGB(232, 224, 210),
		TextStrokeTransparency = 0.4,
		Text = "",
		Parent = board,
	})

	local slots = {}
	for _, s in SLOTS do
		local pos = point(s[1], 3, s[2])
		table.insert(slots, CFrame.lookAt(pos, pos + base.LookVector))
	end
	local out = point(0, 3 - FLOOR, -depth / 2 - RAMP_RUN - EXIT_PAST)

	return {
		Id = "Tent" .. index,
		Index = index,
		Name = "Truck " .. index,
		Model = m,
		Base = base,
		Width = BOX.w,
		Depth = depth,
		Height = BOX.top - FLOOR,
		Door = door,
		Sign = sign,
		Countdown = countdown,
		Occupied = occupied,
		Slots = slots,
		Exit = CFrame.lookAt(out, out + base.LookVector),
	}
end

-- The ground ----------------------------------------------------------------------------------------

-- The ground is blocks on the voxel grid, each filled once with its own material and none over
-- another (repainting terrain in the frame it was written doesn't always take). The leaf litter
-- and the hills go on top of that, as round the campfire lobby's clearing.
local function ground(rng: Random)
	local t = workspace.Terrain
	local function fill(x0: number, x1: number, z0: number, z1: number, material: Enum.Material)
		t:FillBlock(
			CFrame.new(CENTER.X + (x0 + x1) / 2, SOIL.Y - 6, CENTER.Z + (z0 + z1) / 2),
			Vector3.new(x1 - x0, 12, z1 - z0),
			material
		)
	end
	local E = EARTH
	fill(E.x0, E.x1, E.z0, LOT.z1, M.Ground) -- under the depot and the lot
	fill(E.x0, -DRIVE, LOT.z1, E.z1, M.Ground) -- and along the south fence, either side of the drive
	fill(DRIVE, E.x1, LOT.z1, E.z1, M.Ground)
	fill(-EDGE, EDGE, -EDGE, E.z0, M.Grass) -- north of it
	fill(-EDGE, E.x0, E.z0, E.z1, M.Grass) -- west
	fill(E.x1, EDGE, E.z0, E.z1, M.Grass) -- east
	-- South: the drive from the asphalt's edge at the gate to the road, the road, grass either
	-- side and beyond.
	fill(-DRIVE, DRIVE, LOT.z1, ROAD.z0, M.Asphalt)
	fill(-EDGE, -DRIVE, E.z1, ROAD.z0, M.Grass)
	fill(DRIVE, EDGE, E.z1, ROAD.z0, M.Grass)
	fill(-EDGE, EDGE, ROAD.z0, ROAD.z1, M.Asphalt)
	fill(-EDGE, EDGE, ROAD.z1, EDGE, M.Grass)
	-- Leaf litter under the trees, east and west (clear of the drive and the road).
	for _, p in
		{ { -92, -44, 18 }, { -104, 22, 22 }, { -80, 78, 14 }, { 96, -30, 20 }, { 88, 40, 16 }, { 120, 84, 12 } }
	do
		t:FillCylinder(CFrame.new(SOIL + Vector3.new(p[1], -2, p[2])), 4, p[3], M.LeafyGrass)
	end
	-- A ring of low hills round it all: the horizon, wherever you look from.
	for i = 0, 13 do
		local a = i / 14 * math.pi * 2 + rng:NextNumber() * 0.25
		local r = 168 + rng:NextNumber() * 20
		local hr = 38 + rng:NextNumber() * 18
		t:FillBall(
			SOIL + Vector3.new(math.cos(a) * r, -(hr - 10 - rng:NextNumber() * 14), math.sin(a) * r),
			hr,
			M.Grass
		)
	end
end

-- The asphalt and what's painted on it: bay lines between the trucks, a hatched box inside the
-- gate, oil under the engines, a few puddles for the lamps to lie in.
local function asphalt(parent: Instance)
	local m = Build.model("Lot", parent)
	slab(m, "Pad", LOT.x0, LOT.x1, -2, 0, LOT.z0, LOT.z1, ASPHALT, M.Asphalt)
	local function paint(name: string, x0: number, x1: number, z0: number, z1: number, color: Color3)
		slab(m, name, x0, x1, 0, 0.04, z0, z1, color, M.SmoothPlastic, with(DECO, { Transparency = 0.25 }))
	end
	for i = 0, #TRUCK_X do
		local x = TRUCK_X[1] - 9 + i * 18
		paint("BayLine", x - 0.2, x + 0.2, LOT.z0 + DOCK.d + 0.6, TRUCK_Z + BOX.z1 + 6, LINE)
	end
	paint("GateBox", -GATE, GATE, 33.6, 34, YELLOW)
	paint("GateBox", -GATE, -GATE + 0.4, 34, LOT.z1 - 1, YELLOW)
	paint("GateBox", GATE - 0.4, GATE, 34, LOT.z1 - 1, YELLOW)
	-- (Flat discs lying on the slab, none of them over a line. No two tops are level.)
	local function disc(name: string, x: number, z: number, d: number, thick: number, props: { [string]: any })
		drum(m, name, x, 0, z, thick, d, Color3.fromRGB(30, 30, 31), M.SmoothPlastic, with(DECO, props))
	end
	for i, x in TRUCK_X do
		disc(
			"Oil",
			x + (if i % 2 == 0 then 0.9 else -0.7),
			TRUCK_Z - 9.4,
			3.4 + (i % 3) * 0.5,
			0.03,
			{ Transparency = 0.35 }
		)
	end
	disc("Oil", -31, 12, 2.8, 0.03, { Transparency = 0.35 })
	disc("Oil", 33, 31, 2.4, 0.03, { Transparency = 0.35 })
	-- A puddle is two discs, the smaller off to one side and lower: not a circle.
	local wet = { Transparency = 0.3, Reflectance = 0.3, Material = M.Glass }
	for _, p in { { 12.5, 14, 5.2, 2.1, 1 }, { -13, 21, 4.2, -1.6, 1.2 }, { 29, 4, 3.6, 1.2, -1.3 } } do
		disc("Puddle", p[1], p[2], p[3], 0.06, wet)
		disc("Puddle", p[1] + p[4], p[2] + p[5], p[3] * 0.62, 0.03, wet)
	end
end

-- The fence -----------------------------------------------------------------------------------------
-- Chain link on steel posts (Career's base camp fence), from the depot's wall down both sides and
-- along the south, where the gate is: two leaves chained shut on heavier posts. You don't leave by
-- it: invisible walls stand just outside the mesh and inside the depot's front wall, well above
-- anything a truck's roof could give a jump to.
local function fence(parent: Instance)
	local f = Build.model("Fence", parent)
	local H = FENCE_H
	local west, east, south = LOT.x0 + FENCE_IN, LOT.x1 - FENCE_IN, LOT.z1 - FENCE_IN
	-- A run of posts and panels from a to b (lot x/z); `first` / `last`: its end posts are its own.
	local function run(ax: number, az: number, bx: number, bz: number, first: boolean, last: boolean)
		local a, d = Vector3.new(ax, 0, az), Vector3.new(bx - ax, 0, bz - az)
		local n = math.max(1, math.floor(d.Magnitude / 10 + 0.5))
		local seg = d.Magnitude / n
		local turn = CFrame.lookAt(Vector3.zero, d.Unit).Rotation * CFrame.Angles(0, math.pi / 2, 0)
		for i = if first then 0 else 1, if last then n else n - 1 do
			local p = a + d * (i / n)
			part(f, "Post", Vector3.new(0.45, H + 2, 0.45), lot(p.X, H / 2 - 1, p.Z), POST, M.Metal)
		end
		for i = 0, n - 1 do
			local mid = a + d * ((i + 0.5) / n)
			part(
				f,
				"Mesh",
				Vector3.new(seg - 0.1, H - 0.6, 0.08),
				lot(mid.X, H / 2 + 0.2, mid.Z) * turn,
				MESH,
				M.Metal,
				{
					Transparency = 0.6,
					CastShadow = false,
				}
			)
			part(f, "Rail", Vector3.new(seg, 0.25, 0.25), lot(mid.X, H, mid.Z) * turn, POST, M.Metal, DECO)
		end
	end
	run(west, LOT.z0 + 0.225, west, south, true, true)
	run(east, LOT.z0 + 0.225, east, south, true, true)
	run(west, south, -GATE, south, false, false)
	run(GATE, south, east, south, false, false)
	for _, x in { west, east } do
		-- (over the corner, where the two runs' top rails cross)
		part(f, "PostCap", Vector3.new(0.6, 0.4, 0.6), lot(x, H + 0.05, south), POST, M.Metal, DECO)
	end
	-- The gate.
	for _, side in { -1, 1 } do
		local x = side * GATE
		part(f, "GatePost", Vector3.new(0.9, H + 4, 0.9), lot(x, H / 2, south), STEEL, M.Metal)
		part(f, "PostCap", Vector3.new(1.2, 0.3, 1.2), lot(x, H + 2.15, south), STEEL, M.Metal, DECO)
		local w = GATE - 0.5
		local mid = side * (w / 2 + 0.05)
		part(f, "Gate", Vector3.new(w, H - 0.6, 0.08), lot(mid, H / 2 + 0.2, south), POST, M.Metal, {
			Transparency = 0.35,
			CastShadow = false,
		})
		for _, y in { 0.5, H } do
			-- (a hair longer than the leaf, so their ends aren't in one plane)
			part(f, "GateRail", Vector3.new(w + 0.04, 0.25, 0.25), lot(mid, y, south), STEEL, M.Metal, DECO)
		end
	end
	part(f, "Chain", Vector3.new(0.3, 1.8, 0.25), lot(0, H / 2, south), Color3.fromRGB(80, 82, 84), M.Metal, DECO)
	part(
		f,
		"Padlock",
		Vector3.new(0.5, 0.7, 0.35),
		lot(0, H / 2 - 0.6, south),
		Color3.fromRGB(70, 66, 60),
		M.Metal,
		DECO
	)
	-- The walls nobody sees.
	local x0, x1, z0, z1 = west - 0.6, east + 0.6, LOT.z0 - 0.7, south + 0.6
	for _, w in
		{
			{ x0, x0, z0 - 1, z1 + 1 },
			{ x1, x1, z0 - 1, z1 + 1 },
			{ x0 - 1, x1 + 1, z0, z0 },
			{ x0 - 1, x1 + 1, z1, z1 },
		}
	do
		slab(f, "Boundary", w[1] - 0.5, w[2] + 0.5, -2, 58, w[3] - 0.5, w[4] + 0.5, POST, M.SmoothPlastic, BLOCK)
	end
end

-- The depot -----------------------------------------------------------------------------------------
-- The lot's north side: a freight warehouse's front, 30 high, so it stands over the trucks parked
-- nose to it. A loading dock along it with three shuttered doors, steps at its east end up to a
-- steel door, a wall pack at either end of the dock, and the firm's faded board up under the
-- parapet with one lamp still lit over it. Closed for the night: nothing opens.
local function wallPack(parent: Instance, x: number, y: number, range: number, brightness: number)
	local p = lot(x, y, LOT.z0 + 0.35).Position
	local south = Vector3.new(0, 0, 1)
	part(
		parent,
		"WallPack",
		Vector3.new(1.2, 0.9, 0.7),
		CFrame.lookAt(p, p + south),
		Color3.fromRGB(70, 70, 72),
		M.Metal,
		DECO
	)
	local lens = part(
		parent,
		"WallPackGlow",
		Vector3.new(0.9, 0.5, 0.1),
		CFrame.lookAt(p + south * 0.36, p + south * 6 - Vector3.new(0, 5, 0)),
		BULB,
		M.Neon,
		DECO
	)
	Build.new("SpotLight", {
		Face = Enum.NormalId.Front,
		Angle = 110,
		Range = range,
		Brightness = brightness,
		Color = BULB,
		Shadows = false,
		Parent = lens,
	})
end

local function depot(parent: Instance)
	local m = Build.model("Depot", parent)
	local D, H = DEPOT, DEPOT.h
	local wall = Color3.fromRGB(84, 94, 98)
	local z = LOT.z0 -- the front wall's face
	slab(m, "Wall", D.x0, D.x1, -1.4, H, z - 1, z, wall, M.Concrete)
	slab(m, "SideWall", D.x0, D.x0 + 1, -1.4, H, D.z0 + 1, z - 1, wall, M.Concrete, DECO)
	slab(m, "SideWall", D.x1 - 1, D.x1, -1.4, H, D.z0 + 1, z - 1, wall, M.Concrete, DECO)
	slab(m, "BackWall", D.x0, D.x1, -1.4, H, D.z0, D.z0 + 1, wall, M.Concrete, DECO)
	slab(m, "Roof", D.x0 + 1, D.x1 - 1, H - 2, H - 1, D.z0 + 1, z - 1, Color3.fromRGB(58, 58, 60), M.Metal, DECO)
	slab(m, "Coping", D.x0 - 0.2, D.x1 + 0.2, H, H + 0.4, z - 1.2, z + 0.2, TRIM, M.Metal, DECO)
	for _, x in { -40, 40 } do
		slab(m, "Downpipe", x - 0.25, x + 0.25, 0, H, z, z + 0.5, STEEL, M.Metal)
	end

	-- The dock: a concrete ledge, a steel edge, rubber bumpers under each door.
	local K = DOCK
	slab(m, "Dock", K.x0, K.x1, 0, K.h, z, z + K.d, CONCRETE, M.Concrete)
	slab(
		m,
		"DockEdge",
		K.x0 + 0.02,
		K.x1 - 0.02,
		K.h - 0.3,
		K.h + 0.03,
		z + K.d - 0.1,
		z + K.d + 0.06,
		YELLOW,
		M.Metal,
		DECO
	)
	-- (the wall's footing, either side of the dock and its steps)
	slab(m, "Plinth", LOT.x0, K.x0, 0, 2.6, z, z + 0.3, CONCRETE, M.Concrete, DECO)
	slab(m, "Plinth", K.x1 + 3.6, LOT.x1, 0, 2.6, z, z + 0.3, CONCRETE, M.Concrete, DECO)
	for _, c in { -20, 0, 20 } do
		slab(m, "DockDoor", c - 5, c + 5, K.h, K.h + 11, z, z + 0.25, Color3.fromRGB(150, 148, 140), M.Metal, DECO)
		for _, side in { -1, 1 } do
			local x = c + side * 5.2
			slab(m, "DoorJamb", x - 0.2, x + 0.2, K.h, K.h + 11, z, z + 0.35, STEEL, M.Metal, DECO)
			local b = c + side * 3.8
			slab(m, "DockBumper", b - 0.5, b + 0.5, K.h - 2.2, K.h - 0.4, z + K.d, z + K.d + 0.45, DARK, M.Rubber)
		end
		slab(m, "DoorHead", c - 5.4, c + 5.4, K.h + 11, K.h + 11.4, z, z + 0.35, STEEL, M.Metal, DECO)
	end
	-- Steps up the dock's east end, and the steel door they're for.
	for i = 1, 3 do
		local x = K.x1 + (3 - i) * 1.2
		slab(m, "Step", x, x + 1.2, 0, i, z, z + K.d, CONCRETE, M.Concrete)
	end
	local dx = K.x1 - 4
	slab(m, "StaffDoor", dx - 1.8, dx + 1.8, K.h, K.h + 7, z, z + 0.2, Color3.fromRGB(70, 78, 76), M.Metal, DECO)
	for _, side in { -1, 1 } do
		local x = dx + side * 1.95
		slab(m, "DoorJamb", x - 0.15, x + 0.15, K.h, K.h + 7, z, z + 0.3, STEEL, M.Metal, DECO)
	end
	slab(m, "DoorHead", dx - 2.1, dx + 2.1, K.h + 7, K.h + 7.3, z, z + 0.3, STEEL, M.Metal, DECO)
	slab(m, "DoorHandle", dx + 1.2, dx + 1.4, K.h + 3.2, K.h + 3.7, z + 0.2, z + 0.4, TRIM, M.Metal, DECO)
	wallPack(m, dx, K.h + 9.2, 28, 1.3)
	wallPack(m, K.x0 + 4, K.h + 9.2, 28, 1.1)
	-- On the dock: a pallet of boxes left out.
	-- (2026-12-18, Map/YardLook: the pallet is boards on stringers, the boxes are taped and
	-- labelled; kept old, a slab and bare boxes)
	local px = -11
	local wood = Color3.fromRGB(118, 92, 62)
	if not YardLook.quiet(YardLook.pallets(m, { { cf = lot(px, K.h, z + 2.1), color = wood } }, 4, 3.2, 0.5)) then
		slab(m, "Pallet", px - 2, px + 2, K.h, K.h + 0.5, z + 0.5, z + 3.7, wood, M.WoodPlanks)
	end
	local cartons = {}
	for i, b in { { -1.8, -0.1, 1.6, 0.9, 3.2 }, { 0.1, 1.8, 1.3, 1.1, 3.4 }, { -1.5, -0.3, 1.1, 1.2, 2.9 } } do
		local y = if i == 3 then K.h + 2.1 else K.h + 0.5
		slab(m, "Box", px + b[1], px + b[2], y, y + b[3], z + b[4], z + b[5], Color3.fromRGB(150, 122, 86), M.Cardboard)
		table.insert(cartons, {
			cf = lot(px + (b[1] + b[2]) / 2, y, z + (b[4] + b[5]) / 2),
			size = Vector3.new(b[2] - b[1], b[3], b[5] - b[4]),
		})
	end
	YardLook.quiet(YardLook.cartons(m, cartons))

	-- The firm's board (Career's parts supplier, the store on the truck's computer) and its lamp.
	local board =
		slab(m, "SignBoard", -22, 22, H - 6.8, H - 3, z, z + 0.2, Color3.fromRGB(168, 160, 144), M.SmoothPlastic, DECO)
	Build.label(board, "LATE SHIFT SUPPLY", {
		Face = Enum.NormalId.Back, -- (the unturned slab's south face)
		PixelsPerStud = 20,
		Font = Enum.Font.Oswald,
		TextColor3 = Color3.fromRGB(58, 56, 52),
	})
	slab(m, "SignLampHood", -1.6, 1.6, H - 2.7, H - 2.4, z, z + 1.5, DARK, M.Metal, DECO)
	local glow = slab(m, "SignLampGlow", -1.2, 1.2, H - 2.78, H - 2.7, z + 0.9, z + 1.4, BULB, M.Neon, DECO)
	Build.new("SpotLight", {
		Face = Enum.NormalId.Bottom,
		Angle = 150,
		Range = 20,
		Brightness = 1.4,
		Color = BULB,
		Shadows = false,
		Parent = glow,
	})
end

-- The lamps -----------------------------------------------------------------------------------------
-- A lot light (Career's base camp pole, shorter): a steel pole on a concrete footing, an arm to the
-- north and a flat head with a sodium lens under it (Map/Woods' road lamps: the lens, the light
-- and the faint cone hanging under it). `buzz`: the client stutters it now and then ("BuzzLight").
local function lotLamp(parent: Instance, x: number, z: number, buzz: boolean)
	local m = Build.model("LotLamp", parent)
	local H = 20
	drum(m, "Footing", x, -0.7, z, 2, 1.6, CONCRETE, M.Concrete)
	part(m, "Pole", Vector3.new(0.5, H, 0.5), lot(x, 1.3 + H / 2, z), STEEL, M.Metal)
	local arm = lot(x, 1.3 + H - 0.4, z)
	part(m, "Arm", Vector3.new(0.3, 0.3, 4), arm * CFrame.new(0, 0, -2), STEEL, M.Metal, DECO)
	local head = part(
		m,
		"Head",
		Vector3.new(1.4, 0.45, 2.4),
		arm * CFrame.new(0, -0.2, -4.6),
		Color3.fromRGB(70, 72, 74),
		M.Metal,
		DECO
	)
	local lens =
		part(m, "SodiumLamp", Vector3.new(1, 0.12, 1.9), head.CFrame * CFrame.new(0, -0.27, 0), SODIUM, M.Neon, DECO)
	Build.new("SpotLight", {
		Face = Enum.NormalId.Bottom,
		Angle = 115,
		Range = 52,
		Brightness = 2.3,
		Color = SODIUM_LIGHT,
		Shadows = true,
		Parent = lens,
	})
	local a0 = Build.new("Attachment", { Name = "ConeTop", Parent = lens })
	local a1 = Build.new("Attachment", { Name = "ConeBottom", CFrame = CFrame.new(0, -17, 0), Parent = lens })
	Build.new("Beam", {
		Name = "Cone",
		Attachment0 = a0,
		Attachment1 = a1,
		Width0 = 1.4,
		Width1 = 20,
		FaceCamera = true,
		Segments = 1,
		LightEmission = 1,
		LightInfluence = 0,
		Color = ColorSequence.new(Color3.fromRGB(255, 170, 95)),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.8),
			NumberSequenceKeypoint.new(0.55, 0.93),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Parent = lens,
	})
	if buzz then
		CollectionService:AddTag(lens, "BuzzLight")
	end
end

-- The burn barrel -----------------------------------------------------------------------------------
-- A rusted drum with a fire in it, and crates round it to wait on. Its light is a "FlameLight" (the
-- client flickers those: Atmosphere, Flame); it casts no shadows.

-- Somewhere to sit: from a prompt (E), never by walking into it; jump to get up. `cf` is the
-- seat's top, facing the way you'll sit. (As the campfire lobby's chairs were: client Avatar turns whoever
-- sits on a "SitSpot" the way it faces.)
local function sitSpot(parent: Instance, cf: CFrame, label: string)
	local seat = Build.new("Seat", {
		Name = "SitSpot",
		Size = Vector3.new(1.6, 0.2, 1.6),
		CFrame = cf * CFrame.new(0, -0.1, 0),
		Transparency = 1,
		CanCollide = false,
		CanTouch = false, -- (no sitting by bumping into it)
		CanQuery = false,
		CastShadow = false,
		Parent = parent,
	})
	seat:SetAttribute("Floating", true)
	local prompt = Build.new("ProximityPrompt", {
		ActionText = "Sit",
		ObjectText = label,
		HoldDuration = 0,
		MaxActivationDistance = 6,
		RequiresLineOfSight = false,
		Parent = seat,
	})
	prompt.Triggered:Connect(function(player: Player)
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		if h and h.Health > 0 and not h.SeatPart and not seat.Occupant and not player:GetAttribute("Ragdoll") then
			seat:Sit(h)
		end
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		prompt.Enabled = seat.Occupant == nil
	end)
end

local function burnBarrel(parent: Instance, x: number, z: number, rng: Random)
	local m = Build.model("BurnBarrel", parent)
	local rust = Color3.fromRGB(98, 62, 46)
	drum(m, "Drum", x, 0, z, 2.9, 2, rust, M.CorrodedMetal)
	-- (2026-12-18, Map/YardLook: its chimes and hoops, the hoops clear of the holes)
	YardLook.quiet(YardLook.drumFittings(m, lot(x, 0, z), 2.9, 2, rust, M.CorrodedMetal, true, { 0.25, 0.71 }))
	-- Holes punched round it, glowing.
	for i = 0, 3 do
		local a = i / 4 * math.pi * 2 + 0.5
		part(
			m,
			"Vent",
			Vector3.new(0.3, 0.4, 0.1),
			lot(x, 1.1 + (i % 2) * 0.5, z) * CFrame.Angles(0, a, 0) * CFrame.new(0, 0, -0.97),
			Color3.fromRGB(230, 96, 30),
			M.Neon,
			DECO
		)
	end
	local embers = drum(m, "Embers", x, 2.7, z, 0.26, 1.7, Color3.fromRGB(220, 80, 24), M.Neon, DECO)
	-- The flame has an upright part of its own. A `Fire` burns along its part's +Y, and the embers
	-- are a drum (a cylinder turned so its +X is up), so on them the flame lay over on its side
	-- (the owner, 2026-12-13: "sideways blowing in the wind").
	local flame = part(
		m,
		"Flame",
		Vector3.new(1.2, 0.2, 1.2),
		lot(x, 2.86, z),
		Color3.fromRGB(220, 80, 24),
		M.Neon,
		with(DECO, { Transparency = 1 })
	)
	flame:SetAttribute("Floating", true)
	Build.new("Fire", {
		Size = 3.5,
		Heat = 8,
		Color = Color3.fromRGB(255, 130, 40),
		SecondaryColor = Color3.fromRGB(255, 60, 20),
		Parent = flame,
	})
	local light = Build.new("PointLight", {
		Name = "FireLight",
		Color = Color3.fromRGB(255, 138, 58),
		Range = 24,
		Brightness = 1.5,
		Shadows = false,
		Parent = embers,
	})
	light:SetAttribute("Flicker", 0.28)
	CollectionService:AddTag(light, "FlameLight")
	Build.new("ParticleEmitter", {
		Name = "Sparks",
		Texture = "rbxasset://textures/particles/sparkles_main.dds",
		Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 80, 20)),
		LightEmission = 1,
		LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.05) }),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Lifetime = NumberRange.new(1.2, 2.4),
		Rate = 4,
		Speed = NumberRange.new(3, 6),
		SpreadAngle = Vector2.new(18, 18),
		Acceleration = Vector3.new(0.6, 1.5, 0.3),
		Drag = 0.6,
		EmissionDirection = Enum.NormalId.Right, -- (the upright drum's +X is up)
		Parent = embers,
	})
	-- Crates to sit on, on the south side: whoever sits looks over the fire at the trucks.
	for _, s in { { -4.3, 1.4 }, { 4.2, 1.9 }, { 0.5, 4.5 } } do
		local at = lot(x + s[1], 0, z + s[2])
		local to = lot(x, 0, z).Position
		local face = CFrame.lookAt(at.Position, to) * CFrame.Angles(0, math.rad(rng:NextNumber(-12, 12)), 0)
		local size, wood = Vector3.new(1.9, 1.5, 1.9), Color3.fromRGB(110, 84, 54)
		-- (2026-12-18, Map/YardLook: a framed crate, its top where it was; kept old, a box)
		if not YardLook.quiet(YardLook.crate(m, face, size, wood, "seatcrate")) then
			part(m, "Crate", size, face * CFrame.new(0, 0.75, 0), wood, M.WoodPlanks)
		end
		sitSpot(m, CFrame.lookAt(at.Position + Vector3.new(0, 1.5, 0), to + Vector3.new(0, 1.5, 0)), "Crate")
	end
end

-- What's lying about --------------------------------------------------------------------------------
-- Along the fences, out of the way of the trucks: a dumpster, pallets and drums, old tyres, and a
-- concrete barrier either side of the gate.
local function clutter(parent: Instance, rng: Random)
	local m = Build.model("Yard", parent)
	-- The dumpster, against the east fence.
	local green = Color3.fromRGB(52, 74, 60)
	for _, z in { 17, 23.4 } do
		slab(m, "Skid", 39.6, 43.4, 0, 0.3, z, z + 0.6, DARK, M.Metal)
	end
	slab(m, "Dumpster", 39.4, 43.6, 0.3, 4.8, 16, 25, green, M.Metal)
	slab(m, "DumpsterLid", 39.3, 43.7, 4.8, 5.05, 15.9, 20.45, DARK, M.SmoothPlastic)
	slab(m, "DumpsterLid", 39.3, 43.7, 4.8, 5.05, 20.55, 25.1, DARK, M.SmoothPlastic)
	for _, z in { 17.2, 22.6 } do
		slab(m, "ForkPocket", 39.1, 39.4, 2.1, 2.9, z, z + 1.4, green:Lerp(Color3.new(0, 0, 0), 0.25), M.Metal, DECO)
	end
	-- (2026-12-18, Map/YardLook, here and below: what each of these is fitted with, or the thing
	-- itself finer. A kind kept old is laid as it was; the dice are drawn as they always were.)
	-- (the dumpster's front is its west side, toward the lot)
	local west = CFrame.Angles(0, math.pi / 2, 0)
	local lids = { lot(41.5, 5.05, 18.175) * west, lot(41.5, 5.05, 22.825) * west }
	YardLook.quiet(
		YardLook.dumpsterFittings(m, lot(41.5, 0, 20.5) * west, 9, 4.2, 0.3, 4.8, green, false, 5.11, lids, 4.55, 4.4)
	)
	-- Pallets stacked by the west fence, a tarp over a crate on them, drums beside.
	local wood = Color3.fromRGB(118, 92, 62)
	local stack = {}
	for i = 0, 3 do
		local turn = CFrame.Angles(0, math.rad(rng:NextNumber(-7, 7)), 0)
		table.insert(stack, { cf = lot(-40, i * 0.6, 20) * turn, color = wood })
	end
	if not YardLook.quiet(YardLook.pallets(m, stack, 4, 4, 0.6)) then
		for _, p in stack do
			part(
				m,
				"PalletFeet",
				Vector3.new(3.6, 0.4, 3.8),
				p.cf * CFrame.new(0, 0.2, 0),
				wood:Lerp(Color3.new(0, 0, 0), 0.3),
				M.Wood
			)
			part(m, "Pallet", Vector3.new(4, 0.2, 4), p.cf * CFrame.new(0, 0.5, 0), wood, M.WoodPlanks)
		end
	end
	local tarped = lot(-40.2, 2.4, 20.1) * CFrame.Angles(0, math.rad(12), 0)
	if not YardLook.quiet(YardLook.tarp(m, tarped)) then
		part(
			m,
			"Tarp",
			Vector3.new(2.8, 1.5, 2.4),
			tarped * CFrame.new(0, 0.75, 0),
			Color3.fromRGB(58, 70, 84),
			M.Fabric
		)
	end
	for _, d in
		{
			{ -41, 27.4, Color3.fromRGB(56, 78, 96), M.Metal },
			{ -38.6, 28.4, Color3.fromRGB(112, 60, 44), M.CorrodedMetal },
			{ -40.7, 30.1, Color3.fromRGB(60, 62, 60), M.Metal },
		}
	do
		drum(m, "OilDrum", d[1], 0, d[2], 2.9, 2, d[3], d[4])
		YardLook.quiet(YardLook.drumFittings(m, lot(d[1], 0, d[2]), 2.9, 2, d[3], d[4]))
	end
	-- Tyres, by the east fence further down.
	local tyres = {}
	for i = 0, 2 do
		local x = 40.5 + rng:NextNumber(-0.25, 0.25)
		local z = 33 + rng:NextNumber(-0.25, 0.25)
		table.insert(tyres, { x, i * 0.9, z })
	end
	local lying = {}
	for _, t in tyres do
		table.insert(lying, lot(t[1], t[2], t[3]))
	end
	if not YardLook.quiet(YardLook.tyres(m, lying, 3.2, 0.9)) then
		for _, t in tyres do
			drum(m, "Tyre", t[1], t[2], t[3], 0.9, 3.2, TIRE, M.Rubber)
		end
	end
	-- The barriers.
	for _, side in { -1, 1 } do
		local x = side * (GATE + 5.5)
		slab(m, "Barrier", x - 3, x + 3, 0, 1, 39.6, 41.6, CONCRETE, M.Concrete)
		slab(m, "Barrier", x - 3, x + 3, 1, 2.9, 40.2, 41, CONCRETE, M.Concrete)
		YardLook.quiet(YardLook.barrierFittings(m, lot(x, 0, 40.6), 6, 2, 1, 0.8, 2.9, CONCRETE))
	end
end

-- Outside the fence ---------------------------------------------------------------------------------
-- Brush against the fence, conifers behind it thinning out to the hills, and a far row of
-- flat pine outlines (turned to the lot) in front of the hills. Nothing stands where the depot hides
-- it, on the drive or on the road.

-- How far (x, z) is outside the fenced lot and the depot (0: inside either).
local function outside(x: number, z: number): number
	local function from(x0: number, x1: number, z0: number, z1: number): number
		local dx = math.max(x0 - x, 0, x - x1)
		local dz = math.max(z0 - z, 0, z - z1)
		return math.sqrt(dx * dx + dz * dz)
	end
	return math.min(from(LOT.x0, LOT.x1, LOT.z0, LOT.z1), from(DEPOT.x0, DEPOT.x1, DEPOT.z0, LOT.z0))
end

local function clearGround(x: number, z: number, margin: number): boolean
	if z > LOT.z1 and math.abs(x) < DRIVE + margin then
		return false -- the drive
	elseif z > ROAD.z0 - margin and z < ROAD.z1 + margin then
		return false -- the road
	end
	return not (z < DEPOT.z0 and math.abs(x) < DEPOT.x1 - 8) -- behind the depot
end

local function backdrop(parent: Instance, rng: Random)
	local trees = Build.folder("Trees", parent)
	local function spot(x: number, z: number, y: number): Vector3
		return Vector3.new(CENTER.X + x, CENTER.Y + y, CENTER.Z + z)
	end
	-- Low brush between the fence and the trees (a clump reaches up to 5 from its middle).
	local brush = 0
	for _ = 1, 400 do
		if brush >= 22 then
			break
		end
		local x, z = rng:NextNumber(-70, 70), rng:NextNumber(-100, 62)
		local d = outside(x, z)
		if d >= 5.5 and d <= 14 and clearGround(x, z, 2) then
			brush += 1
			Nature.undergrowth(trees, spot(x, z, -0.5), rng)
		end
	end
	-- The far row.
	for i = 0, 43 do
		local a = i / 44 * math.pi * 2 + rng:NextNumber() * 0.08
		local r = 126 + rng:NextNumber() * 24
		local x, z = math.cos(a) * r, math.sin(a) * r
		if clearGround(x, z, 6) then
			Nature.silhouette(trees, spot(x, z, -1), rng, 1.25, true, CENTER)
		end
	end
	-- Conifers: thick behind the fence, thinner further out, none within 15 of it (the broadest
	-- of Nature's, at its tallest, reaches 14.3 from its trunk: it would come through the mesh)
	-- or within 7 of each other. Planted from the fence outward until the parts run out: Nature's
	-- mesh conifers are 3 or 4 parts each and all of them fit; its primitive ones (no
	-- CreatorStore) are a dozen and more, and only the nearer ones do.
	local places: { Vector3 } = {} -- (x, how far outside, z)
	for _ = 1, 1200 do
		if #places >= PINES then
			break
		end
		local x, z = rng:NextNumber(-150, 150), rng:NextNumber(-150, 150)
		local d = outside(x, z)
		local ok = d >= 15 and d <= 96 and clearGround(x, z, 5) and rng:NextNumber() < 1 - (d - 15) / 100
		for _, p in places do
			if ok and (p.X - x) ^ 2 + (p.Z - z) ^ 2 < 49 then
				ok = false
			end
		end
		if ok then
			table.insert(places, Vector3.new(x, d, z))
		end
	end
	table.sort(places, function(a, b)
		return a.Y < b.Y
	end)
	local parts = 0
	for _, d in trees:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	for _, p in places do
		if parts >= TREE_PARTS then
			break
		end
		local m = Nature.pine(trees, spot(p.X, p.Z, -0.4), rng, 1, { narrow = rng:NextNumber() < 0.4 })
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				parts += 1
			end
		end
	end
end

function TruckLobby.build(parent: Instance)
	local rng = Random.new(99)
	local model = Build.model("Lobby", parent)
	ground(rng)
	asphalt(model)
	fence(model)
	depot(model)
	-- The lamps stand south of the ramps, either side of the middle, their heads toward the
	-- trucks: the open backs, the ramps and the middle of the lot are lit, the cabs and the dock
	-- behind them are in the trucks' shadows. The west one's failing.
	lotLamp(model, -18, 8, true)
	lotLamp(model, 18, 8, false)
	burnBarrel(model, 0, 1.5, rng)
	clutter(model, rng)

	-- The trucks, in their bays.
	local tents = {}
	local folder = Build.folder("Tents", model)
	for i, x in TRUCK_X do
		table.insert(tents, buildTruck(folder, i, lot(x, 0, TRUCK_Z), rng))
	end

	backdrop(model, rng)

	-- South of the barrel, facing up the lot at the trucks' open backs.
	local spawn = Build.new("SpawnLocation", {
		Name = "LobbySpawn",
		Size = Vector3.new(10, 1, 5),
		CFrame = lot(0, -0.45, SPAWN_Z),
		Transparency = 1,
		CanCollide = false,
		Anchored = true,
		Neutral = true,
		Duration = 0,
		Parent = model,
	})
	for _, d in spawn:GetChildren() do
		if d:IsA("Decal") then
			d:Destroy()
		end
	end

	return {
		Model = model,
		Center = CENTER,
		Spawn = spawn,
		SpawnCFrame = CFrame.lookAt(lot(0, 3.5, SPAWN_Z).Position, lot(0, 3.5, 0).Position),
		Tents = tents,
	}
end

return TruckLobby
