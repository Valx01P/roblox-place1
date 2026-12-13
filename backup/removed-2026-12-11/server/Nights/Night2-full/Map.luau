-- ModuleScript → Server.Nights.Night2.Map
-- Widow's Reach Mine, built at server boot inside x ∈ [3700, 4300], z ∈ [-240, 240] (Night 2's
-- region; origin (4000, 0, 0)). A slab of Terrain rock with the workings carved out of it:
--
--   Cage Landing (spawn, west) ── Main Drift (timbered, rails) ──────── Junction ── cave-in ── MAIN SHAFT
--        │                    │            │            │                 │  │                 (east, sky
--   (crawl) Warrens maze   Warrens     The Teeth     Foreman's        Powder  Flooded            far above,
--   (north, chalk arrows,  entrance   (stalagmite    office            store  passage            upper adit
--    dead ends, crowbar)              cavern, south)  (boarded)       (boarded)  │                at +40)
--                                          └──────── Black Pool (wading) ────────┘
--
-- Terrain notes (measured in Studio): a full rock voxel against air puts the walk surface ~2
-- studs above the voxel boundary, and a carved ceiling sits ~1.7 below its box top, so a box
-- carved from y = 0 to 12 walks at y ≈ 2 with ~8.5 studs of headroom. Water needs whole voxels:
-- the Black Pool's basin is one voxel lower (floor ≈ -2) with water in [-4, 0] → knee-deep.
-- Everything is placed by raycasting onto the carved rock. Nothing here touches Terrain
-- outside Night 2's box, and Terrain:Clear() is never called.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Areas = require(script.Parent.Areas)
local Hazards = require(script.Parent.Hazards)
local Hides = require(script.Parent.Hides)
local Props = require(script.Parent.Props)

local Map = {}

local O = Shared.Layout.Origin
local T = workspace.Terrain
local AIR = Enum.Material.Air
local ROCK = Enum.Material.Rock
local SLATE = Enum.Material.Slate
local BASALT = Enum.Material.Basalt
local GROUND = Enum.Material.Ground
local MUD = Enum.Material.Mud
local WATER = Enum.Material.Water
local R = Props.rand
local C = Props.C

local function L(x: number, y: number, z: number): Vector3
	return O + Vector3.new(x, y, z)
end

local function V2(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- Layout ----------------------------------------------------------------------------------------

type Drift = { pts: { Vector2 }, w: number, h: number }
local DRIFTS: { [string]: Drift } = {
	Main = { pts = { V2(-198, 0), V2(-150, 0), V2(-112, 5), V2(-62, 5), V2(-22, -1), V2(62, -1) }, w = 14, h = 12 },
	Store = { pts = { V2(78, -14), V2(78, -64) }, w = 12, h = 12 },
	Office = { pts = { V2(-22, -4), V2(-22, -27) }, w = 11, h = 12 },
	Shaft = { pts = { V2(94, -2), V2(182, -2) }, w = 13, h = 12 },
}

-- The Warrens: a knot of natural passages (local xz). The chalk path runs 1→2→7→9→11→13→14.
local WN: { [number]: Vector2 } = {
	V2(-110, -4),
	V2(-108, -36),
	V2(-138, -46),
	V2(-164, -30),
	V2(-172, -6),
	V2(-150, -80),
	V2(-112, -72),
	V2(-84, -58),
	V2(-124, -104),
	V2(-162, -122),
	V2(-92, -112),
	V2(-66, -92),
	V2(-84, -142),
	V2(-54, -156),
	V2(-122, -146),
}
local WEDGES = {
	{ 1, 2 },
	{ 2, 3 },
	{ 3, 4 },
	{ 4, 5 },
	{ 3, 6 },
	{ 2, 7 },
	{ 7, 8 },
	{ 7, 9 },
	{ 6, 9 },
	{ 6, 10 },
	{ 9, 11 },
	{ 11, 12 },
	{ 11, 13 },
	{ 13, 14 },
	{ 9, 15 },
	{ 15, 13 },
}
local CHALK_PATH = { 1, 2, 7, 9, 11, 13, 14 }

-- Terrain ----------------------------------------------------------------------------------------

local function carveDrift(d: Drift)
	for i = 1, #d.pts - 1 do
		local a, b = d.pts[i], d.pts[i + 1]
		local mid = (a + b) / 2
		local cf = CFrame.lookAt(L(mid.X, d.h / 2, mid.Y), L(b.X, d.h / 2, b.Y))
		T:FillBlock(cf, Vector3.new(d.w, d.h, (b - a).Magnitude), AIR)
	end
	for _, p in d.pts do
		T:FillCylinder(CFrame.new(L(p.X, d.h / 2, p.Y)), d.h, d.w / 2, AIR)
	end
end

-- Natural passage: overlapping balls with a little wander. Floors are re-flattened later.
local function carvePassage(a: Vector3, b: Vector3, r: number)
	local len = (b - a).Magnitude
	local n = math.max(1, math.ceil(len / (r * 0.5)))
	for i = 0, n do
		local p = a:Lerp(b, i / n) + Vector3.new(R(-1, 1) * r * 0.18, R(-0.5, 0.5), R(-1, 1) * r * 0.18)
		T:FillBall(O + p, r * R(0.88, 1.12), AIR)
	end
end

local function region(x0: number, y0: number, z0: number, x1: number, y1: number, z1: number): Region3
	return Region3.new(L(x0, y0, z0), L(x1, y1, z1)):ExpandToGrid(4)
end

local function buildTerrain()
	-- The mountain, and a taller column for the main shaft to rise through.
	T:FillBlock(CFrame.new(L(0, 20, 0)), Vector3.new(600, 88, 480), ROCK) -- y -24 … 64
	T:FillBlock(CFrame.new(L(196, 108, -2)), Vector3.new(92, 88, 92), ROCK) -- y 64 … 152

	-- Cage Landing (spawn) and the choked No. 2 shaft above it.
	T:FillBlock(CFrame.new(L(-220, 8, 0)), Vector3.new(50, 16, 42), AIR)
	T:FillBall(L(-236, 7, -13), 9, AIR)
	T:FillBall(L(-206, 6, 15), 9, AIR)
	T:FillBall(L(-242, 6, 12), 8, AIR)
	T:FillCylinder(CFrame.new(L(-230, 30, -4)), 30, 7, AIR)

	for _, d in DRIFTS do
		carveDrift(d)
	end
	-- Side alcoves for hiding spots and the collapsed side drift.
	T:FillBlock(CFrame.new(L(-130, 6, -8)), Vector3.new(11, 12, 10), AIR)
	T:FillBlock(CFrame.new(L(40, 6, 8)), Vector3.new(11, 12, 9), AIR)
	T:FillBlock(CFrame.new(L(-150, 6, 12.5)), Vector3.new(11, 12, 13), AIR)

	-- The Warrens.
	for _, e in WEDGES do
		local a, b = WN[e[1]], WN[e[2]]
		carvePassage(Vector3.new(a.X, 5, a.Y), Vector3.new(b.X, 5, b.Y), R(5.0, 5.6))
	end
	for i, p in WN do
		T:FillBall(L(p.X, 5, p.Y), if i == 14 then 9.5 elseif i == 10 or i == 12 or i == 8 then 7 else 6.5, AIR)
	end

	-- The Teeth: a vaulted cavern south of the drift.
	carvePassage(Vector3.new(-62, 5, 8), Vector3.new(-60, 5, 56), 6.2)
	T:FillBall(L(-60, 10, 95), 34, AIR)
	T:FillBall(L(-92, 6, 72), 18, AIR)
	T:FillBall(L(-30, 6, 128), 20, AIR)
	T:FillBall(L(-96, 6, 128), 18, AIR)
	T:FillBall(L(-28, 4, 72), 16, AIR)
	T:FillBall(L(-60, 4, 140), 16, AIR)
	for _ = 1, 14 do
		local a = R(0, math.pi * 2)
		T:FillBall(L(-60 + math.cos(a) * R(30, 40), R(3, 9), 100 + math.sin(a) * R(30, 42)), R(6, 11), AIR)
	end

	-- Teeth → Black Pool, the pool cavern, and the passage up to the Junction.
	carvePassage(Vector3.new(-24, 5, 112), Vector3.new(32, 5, 106), 6.4)
	T:FillBall(L(66, 9, 106), 32, AIR)
	T:FillBall(L(40, 6, 90), 16, AIR)
	T:FillBall(L(96, 6, 124), 18, AIR)
	T:FillBall(L(78, 6, 72), 14, AIR)
	carvePassage(Vector3.new(78, 5, 70), Vector3.new(80, 5, 14), 6)

	-- Junction, powder store, foreman's office.
	T:FillBlock(CFrame.new(L(78, 7, -2)), Vector3.new(36, 14, 34), AIR)
	T:FillBall(L(66, 6, 10), 8, AIR)
	T:FillBall(L(92, 6, -14), 8, AIR)
	T:FillBlock(CFrame.new(L(78, 7, -76)), Vector3.new(32, 14, 28), AIR)
	T:FillBlock(CFrame.new(L(-22, 7, -37)), Vector3.new(22, 14, 20), AIR)

	-- The main shaft: a chamber at the bottom, the shaft up to the sky, the upper adit at +40.
	T:FillBall(L(196, 8, -2), 17, AIR)
	T:FillBlock(CFrame.new(L(196, 7, -2)), Vector3.new(30, 14, 30), AIR)
	T:FillCylinder(CFrame.new(L(196, 80, -2)), 160, 9.5, AIR)
	T:FillBlock(CFrame.new(L(196, 46, -21)), Vector3.new(14, 12, 22), AIR)
	-- The ladderway: a slot cut into the shaft's north wall from the chamber to the sky, so the
	-- climb (and the old ladder above the adit) never clips rock. The cylinder's voxel edge bulges
	-- ~3.5 studs in above y 24, which knocked climbers off at y ~27.
	T:FillBlock(CFrame.new(L(196, 68, -11)), Vector3.new(8, 124, 10), AIR)

	-- The side areas: miners' camp, chapel, grotto, shaft yard (Areas.luau).
	Areas.carve({ L = L, T = T, carvePassage = carvePassage, region = region })

	-- Flatten every floor at the same level (walk surface ≈ y 2).
	T:FillBlock(CFrame.new(L(0, -12, 0)), Vector3.new(600, 24, 480), ROCK)

	-- The Black Pool: one voxel lower, flooded knee-deep, with a little island.
	local pool = Shared.Layout.Pool - O
	T:FillCylinder(CFrame.new(L(pool.X, -2, pool.Z)), 4, 30, AIR)
	T:FillCylinder(CFrame.new(L(72, -2, 114)), 4, 5, ROCK)
	T:FillCylinder(CFrame.new(L(52, -2, 92)), 4, 2.5, ROCK)
	T:ReplaceMaterial(region(28, -4, 68, 104, 0, 144), 4, AIR, WATER)

	-- Floor humps, boulders and great pillars in the Teeth.
	for _ = 1, 11 do
		T:FillBall(L(-60 + R(-30, 30), -1.5, 98 + R(-32, 34)), R(4, 6.5), ROCK)
	end
	for _ = 1, 6 do
		T:FillBall(L(-60 + R(-32, 32), 3.5, 98 + R(-30, 34)), R(2.5, 3.6), SLATE)
	end
	for _, p in { V2(-70, 92), V2(-44, 112), V2(-84, 116), V2(-50, 72), V2(-30, 96) } do
		T:FillCylinder(CFrame.new(L(p.X, 24, p.Y)), 48, R(4, 5.5), SLATE)
	end
	-- Pillars in the pool cavern too.
	T:FillCylinder(CFrame.new(L(88, 24, 98)), 48, 4.5, BASALT)
	T:FillCylinder(CFrame.new(L(48, 24, 122)), 48, 4, BASALT)

	-- Materials: dirt floors in the workings, slate caverns, a black basalt pool cavern.
	T:ReplaceMaterial(region(-300, -4, -240, 300, 0, 240), 4, ROCK, GROUND)
	T:ReplaceMaterial(region(-188, -24, -168, -40, 20, -16), 4, ROCK, SLATE)
	T:ReplaceMaterial(region(-120, -24, 48, -4, 64, 160), 4, ROCK, SLATE)
	T:ReplaceMaterial(region(-120, -4, 48, -4, 0, 160), 4, GROUND, SLATE)
	T:ReplaceMaterial(region(20, -24, 56, 120, 64, 148), 4, ROCK, BASALT)
	T:ReplaceMaterial(region(20, -8, 56, 120, 0, 148), 4, GROUND, MUD)
	T:ReplaceMaterial(region(20, -12, 56, 120, -4, 148), 4, ROCK, MUD)
	T:ReplaceMaterial(region(176, -24, -24, 216, 160, 20), 4, ROCK, SLATE)
	Areas.paint({ L = L, T = T, carvePassage = carvePassage, region = region })
end

-- Helpers -------------------------------------------------------------------------------------------

local folder: Folder
local function sub(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = folder
	return f
end

-- Floor point (world) under local (x, z); falls back to y = 2.
local function floorAt(x: number, z: number, water: boolean?): Vector3
	local f = Props.floor(L(x, 8, z), 6, water)
	return f or L(x, 2, z)
end

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis
end

-- A painted board (signs), facing `facing`.
local signOverlap = OverlapParams.new()
signOverlap.FilterType = Enum.RaycastFilterType.Exclude
local function sign(parent: Instance, pos: Vector3, facing: Vector3, text: string, w: number?, color: Color3?)
	local board = Props.part(parent, {
		Name = "Sign",
		Size = Vector3.new(w or 4.5, 1.3, 0.2),
		CFrame = CFrame.lookAt(pos, pos + facing) * CFrame.Angles(0, 0, math.rad(R(-4, 4))),
		Color = Color3.fromRGB(78, 62, 44),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
	})
	Props.label(board, text, {
		Font = Enum.Font.Arcade,
		TextColor3 = color or Color3.fromRGB(210, 196, 160),
		TextTransparency = 0.2,
	})
	-- Not on a timber, post or door? Then it's nailed flat to the rock behind it.
	signOverlap.FilterDescendantsInstances = { board, workspace.Terrain }
	if #workspace:GetPartBoundsInBox(board.CFrame, board.Size + Vector3.new(0.3, 0.3, 0.3), signOverlap) == 0 then
		local back = -flat(facing)
		local hit = Props.cast(pos - back * 2, back * 10)
		if hit then
			local at = hit.Position - back * 0.12
			board.CFrame = CFrame.lookAt(at, at - back) * (CFrame.lookAt(pos, pos + facing):ToObjectSpace(board.CFrame))
			Props.pin(parent, at + back * 0.1, back)
		end
	end
	return board
end

-- Rock formations scattered in an ellipse (local centre). Stalactites only where you could
-- actually see them; they always leave head room.
type Scatter = {
	mites: number,
	tites: number,
	h: { number },
	th: { number },
	maxGap: number?,
	columns: number?,
	wet: boolean?,
	clear: number?, -- min clearance under stalactites
}
local function scatter(parent: Instance, cx: number, cz: number, rx: number, rz: number, s: Scatter)
	local function sample(): Vector3?
		for _ = 1, 6 do
			local u, v = R(-1, 1), R(-1, 1)
			if u * u + v * v <= 1 then
				return L(cx + u * rx, 8, cz + v * rz)
			end
		end
		return nil
	end
	for _ = 1, s.mites do
		local p = sample()
		local f, n
		if p then
			f, n = Props.floor(p, 4)
		end
		if f and n and n.Y > 0.75 then
			local h = R(s.h[1], s.h[2])
			Props.stalagmite(parent, f - Vector3.new(0, 0.3, 0), h, h * R(0.13, 0.2), s.wet)
		end
	end
	local columns = s.columns or 0
	for _ = 1, s.tites do
		local p = sample()
		local f = if p then Props.floor(p, 4) else nil
		local c = if f then Props.ceiling(f + Vector3.new(0, 2, 0), 60) else nil
		if f and c then
			local gap = c.Y - f.Y
			if gap <= (s.maxGap or 30) then
				if columns > 0 and gap < 15 and R() < 0.35 then
					columns -= 1
					Props.column(parent, f, c, R(0.9, 1.6))
				else
					local h = math.min(R(s.th[1], s.th[2]), gap - (s.clear or 6.5))
					if h > 0.8 then
						Props.stalactite(parent, c + Vector3.new(0, 0.4, 0), h, h * R(0.12, 0.2))
					end
				end
			end
		end
	end
end

-- Timber sets every ~8 studs down a drift, rails along its centre. Returns cap mid-points.
local function dressDrift(parent: Instance, d: Drift, rails: boolean): { Vector3 }
	local caps = {}
	for i = 1, #d.pts - 1 do
		local a, b = d.pts[i], d.pts[i + 1]
		local dir2 = (b - a).Unit
		local len = (b - a).Magnitude
		local dir = Vector3.new(dir2.X, 0, dir2.Y)
		local side = Vector3.new(-dir.Z, 0, dir.X)
		local s = 4
		while s < len - 2 do
			local c = L(a.X + dir2.X * s, 0, a.Y + dir2.Y * s)
			local f = Props.floor(c + Vector3.new(0, 4, 0), 4)
			if f then
				local probe = f + Vector3.new(0, 3.5, 0)
				local hl = Props.cast(probe, -side * 12)
				local hr = Props.cast(probe, side * 12)
				local ceil = Props.ceiling(f + Vector3.new(0, 1, 0), 20)
				if hl and hr and ceil then
					local capY = math.min(ceil.Y - 0.55, f.Y + 8)
					local left = hl.Position + side * 0.35
					local right = hr.Position - side * 0.35
					Props.timberSet(parent, left, right, f.Y, capY, R() < 0.12)
					table.insert(caps, Vector3.new(f.X, capY - 0.5, f.Z))
				end
			end
			s += R(7.5, 9)
		end
		if rails then
			local fa = floorAt(a.X, a.Y)
			local fb = floorAt(b.X, b.Y)
			Props.rails(
				parent,
				Vector3.new(fa.X, math.min(fa.Y, fb.Y), fa.Z),
				Vector3.new(fb.X, math.min(fa.Y, fb.Y), fb.Z)
			)
		end
	end
	return caps
end

local function nearestCap(caps: { Vector3 }, x: number, z: number): Vector3
	local best, bestD = caps[1], math.huge
	for _, c in caps do
		local d = (Vector2.new(c.X, c.Z) - Vector2.new(O.X + x, O.Z + z)).Magnitude
		if d < bestD then
			best, bestD = c, d
		end
	end
	return best
end

-- Boarded doorway across a drift (the crowbar pries it). Built once; Objectives resets it.
export type Boards = {
	planks: { { part: BasePart, home: CFrame } },
	blocker: BasePart,
	prompt: ProximityPrompt,
	position: Vector3,
	name: string,
}
local function boards(
	parent: Instance,
	name: string,
	at: Vector3,
	along: Vector3,
	width: number,
	label: string?
): Boards
	local m = Instance.new("Model")
	m.Name = name .. "Boards"
	m.Parent = parent
	local side = Vector3.new(-along.Z, 0, along.X)
	local base = CFrame.lookAt(at, at + along) -- -Z down the drift, X across it
	-- Door frame: two posts and a lintel, then planks nailed across at odd angles.
	for _, s in { -1, 1 } do
		Props.part(m, {
			Name = "Post",
			Size = Vector3.new(1, 9, 1),
			CFrame = base * CFrame.new(s * (width / 2 - 0.4), 3.9, 0),
			Color = C.Timber,
		})
	end
	Props.part(m, {
		Name = "Lintel",
		Size = Vector3.new(width + 1.6, 1, 1),
		CFrame = base * CFrame.new(0, 8, 0),
		Color = C.TimberDark,
	})
	Props.part(m, {
		Name = "Sill",
		Size = Vector3.new(width - 0.2, 0.4, 0.9),
		CFrame = base * CFrame.new(0, 0.12, 0),
		Color = C.TimberDark,
		CanCollide = false,
	})
	local planks = {}
	for i = 1, 7 do
		local y = 0.9 + i * 0.95
		local plank = Props.part(m, {
			Name = "Plank",
			Size = Vector3.new(width + 0.4, 0.75, 0.22),
			CFrame = base * CFrame.new(R(-0.3, 0.3), y, 0.62) * CFrame.Angles(0, 0, math.rad(R(-13, 13))),
			Color = Color3.fromRGB(96, 74, 50):Lerp(Color3.fromRGB(62, 48, 34), R()),
			Material = Enum.Material.WoodPlanks,
		})
		table.insert(planks, { part = plank, home = plank.CFrame })
	end
	local blocker = Props.part(m, {
		Name = "Blocker",
		Size = Vector3.new(width + 2, 10, 1.2),
		CFrame = base * CFrame.new(0, 4.5, 0),
		Transparency = 1,
		CanQuery = false,
	})
	local holder = Props.part(m, {
		Name = "PromptAt",
		Size = Vector3.new(1, 1, 0.2),
		CFrame = base * CFrame.new(0, 3.6, 1.1),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Pry"
	prompt.ActionText = "Inspect"
	prompt.ObjectText = "Boarded up"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("N2Pry", true)
	prompt.Parent = holder
	if label then
		sign(m, (base * CFrame.new(0, 9.1, 0.7)).Position, -along, label, 5)
	end
	local _ = side
	return {
		planks = planks,
		blocker = blocker,
		prompt = prompt,
		position = (base * CFrame.new(0, 3, 0)).Position,
		name = name,
	}
end

-- Cave-in blocking the shaft drift: a heap of rock and broken timber (Objectives blasts it).
export type CaveIn = {
	parts: { { part: BasePart, home: CFrame } },
	blocker: BasePart,
	prompt: ProximityPrompt,
	position: Vector3,
	face: Vector3,
}
local function caveIn(parent: Instance, x0: number, x1: number, z: number): CaveIn
	local m = Instance.new("Model")
	m.Name = "CaveIn"
	m.Parent = parent
	local parts = {}
	local f0 = floorAt((x0 + x1) / 2, z)
	for i = 1, 34 do
		local s = R(1.8, 4.2)
		local p = Vector3.new(O.X + R(x0, x1), f0.Y + R(0, 8.5), O.Z + z + R(-5, 5))
		local rock = Props.part(m, {
			Name = "Rock",
			Size = Vector3.new(s * R(0.8, 1.5), s * R(0.6, 1.1), s * R(0.8, 1.4)),
			CFrame = CFrame.new(p) * CFrame.Angles(R(0, 6.28), R(0, 6.28), R(0, 6.28)),
			Color = C.StoneDark:Lerp(C.Stone, R(0, 0.6)),
			Material = if i % 3 == 0 then Enum.Material.Rock else Enum.Material.Slate,
			CanCollide = false,
		})
		table.insert(parts, { part = rock, home = rock.CFrame })
		if i % 6 == 0 then
			local a = Vector3.new(O.X + R(x0, x1), f0.Y + R(1, 7), O.Z + z - 5)
			local beam = Props.beam(m, a, a + Vector3.new(R(-3, 3), R(-2, 3), 10), 0.9, 0.9, C.TimberDark)
			beam.CanCollide = false
			table.insert(parts, { part = beam, home = beam.CFrame })
		end
	end
	local blocker = Props.part(m, {
		Name = "Blocker",
		Size = Vector3.new(x1 - x0, 14, 16),
		CFrame = CFrame.new(Vector3.new(O.X + (x0 + x1) / 2, f0.Y + 6, O.Z + z)),
		Transparency = 1,
		CanQuery = false,
	})
	local face = Vector3.new(O.X + x0 - 1.5, f0.Y + 3, O.Z + z)
	local holder = Props.part(m, {
		Name = "PromptAt",
		Size = Vector3.new(0.5, 1, 1),
		CFrame = CFrame.new(face),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Plant"
	prompt.ActionText = "Inspect"
	prompt.ObjectText = "Cave-in"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt:SetAttribute("N2Plant", true)
	prompt.Parent = holder
	return {
		parts = parts,
		blocker = blocker,
		prompt = prompt,
		position = Vector3.new(face.X + 6, face.Y, face.Z),
		face = face,
	}
end

-- A loaded ore cart jumped the rails and wedged across the shaft drift. Two survivors heaving
-- together tip it against the wall; alone, you lever it over with the crowbar, slowly and loudly.
export type Cart = {
	model: Model,
	ore: BasePart?,
	blocker: BasePart,
	prompt: ProximityPrompt,
	home: CFrame,
	tipped: CFrame,
	position: Vector3,
}
local function cartBlock(parent: Instance, x: number, z: number): Cart
	local f = floorAt(x, z)
	local m = Props.cart(parent, f, 0)
	m.Name = "DerailedCart"
	m.WorldPivot = CFrame.new(f)
	local home = CFrame.new(f + Vector3.new(0, 0.35, 0))
		* CFrame.Angles(0, math.rad(58), 0)
		* CFrame.Angles(math.rad(5), 0, math.rad(-8))
	m:PivotTo(home)
	local tf = floorAt(x + 2, z + 3.6)
	local tipped = CFrame.new(tf)
		* CFrame.Angles(0, math.rad(90), 0)
		* CFrame.new(0, 2.2, 0)
		* CFrame.Angles(0, 0, math.rad(96))
		* CFrame.new(0, -2.2, 0)
	-- Ore spilled from the jolt, and gouges where it jumped the rail.
	Props.rubble(parent, f + Vector3.new(-3, 0, 2), 6, 2.5, 0.8)
	local blocker = Props.part(parent, {
		Name = "CartBlocker",
		Size = Vector3.new(4, 12, 15),
		CFrame = CFrame.new(Vector3.new(f.X, f.Y + 6, f.Z)),
		Transparency = 1,
		CanQuery = false,
	})
	local holder = Props.part(parent, {
		Name = "CartPromptAt",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(f + Vector3.new(-3.4, 2.6, 0)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Cart"
	prompt.ActionText = "Heave"
	prompt.ObjectText = "Derailed ore cart"
	prompt.HoldDuration = 6
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = holder
	return {
		model = m,
		ore = m:FindFirstChild("Ore") :: BasePart?,
		blocker = blocker,
		prompt = prompt,
		home = home,
		tipped = tipped,
		position = f,
	}
end

-- The blasting plunger, a safe distance back down the drift. The fuse wire runs to its terminals.
export type Plunger = {
	prompt: ProximityPrompt,
	moving: { { part: BasePart, home: CFrame } },
	terminal: Vector3,
	position: Vector3,
}
local function plungerBox(parent: Instance, x: number, z: number, toward: Vector3): Plunger
	local f = floorAt(x, z)
	local m = Instance.new("Model")
	m.Name = "Plunger"
	m.Parent = parent
	local cf = CFrame.lookAt(f, f + flat(toward))
	local box = Props.part(m, {
		Name = "Box",
		Size = Vector3.new(1.9, 1.5, 1.4),
		CFrame = cf * CFrame.new(0, 0.75, 0),
		Color = Color3.fromRGB(84, 60, 40),
		Material = Enum.Material.WoodPlanks,
	})
	Props.part(m, {
		Name = "Lid",
		Size = Vector3.new(2, 0.14, 1.5),
		CFrame = cf * CFrame.new(0, 1.55, 0),
		Color = Color3.fromRGB(62, 46, 32),
		Material = Enum.Material.Wood,
	})
	for _, sx in { -0.6, 0.6 } do
		Props.part(m, {
			Name = "Terminal",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.3, 0.22, 0.22),
			CFrame = cf * CFrame.new(sx, 1.72, -0.45) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(150, 112, 52),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
	end
	local rod = Props.part(m, {
		Name = "Rod",
		Size = Vector3.new(0.18, 1.7, 0.18),
		CFrame = cf * CFrame.new(0, 2.35, 0.15),
		Color = C.Iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	local bar = Props.part(m, {
		Name = "Handle",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.7, 0.26, 0.26),
		CFrame = cf * CFrame.new(0, 3.2, 0.15),
		Color = C.TimberDark,
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	Props.label(box, "DANGER\nBLASTING", {
		Face = Enum.NormalId.Back,
		TextColor3 = Color3.fromRGB(170, 52, 36),
		Font = Enum.Font.Oswald,
		TextTransparency = 0.25,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Plunger"
	prompt.ActionText = "Connect fuse wire"
	prompt.ObjectText = "Blasting plunger"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = box
	return {
		prompt = prompt,
		moving = { { part = rod, home = rod.CFrame }, { part = bar, home = bar.CFrame } },
		terminal = (cf * CFrame.new(0, 1.72, -0.45)).Position,
		position = f,
	}
end

-- The main shaft's ladderway: an old ladder hanging from the upper adit, its bottom 36 studs
-- rotted away. Fixing it shows the missing sections and adds the (invisible) climbing truss.
export type Ladder = {
	sections: { Model },
	truss: TrussPart,
	prompt: ProximityPrompt,
	hook: ProximityPrompt,
	base: Vector3,
	column: Vector3, -- foot of the climb (x, floor y, z)
	topY: number,
	zone: BasePart,
	top: Model,
}
local function ladderSection(parent: Instance, x: number, z: number, y0: number, y1: number, name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	for _, s in { -1.1, 1.1 } do
		Props.part(m, {
			Name = "Rail",
			Size = Vector3.new(0.3, y1 - y0, 0.35),
			CFrame = CFrame.new(x + s, (y0 + y1) / 2, z),
			Color = C.Timber,
			CanCollide = false,
		})
	end
	local y = y0 + 0.7
	while y < y1 - 0.3 do
		Props.part(m, {
			Name = "Rung",
			Size = Vector3.new(2.5, 0.22, 0.3),
			CFrame = CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(R(-3, 3))),
			Color = C.TimberDark,
			CanCollide = false,
		})
		y += 1.4
	end
	return m
end

local function buildShaft(parent: Instance): Ladder
	local cx, cz = O.X + 196, O.Z - 2
	-- The innermost bit of the north wall over the whole climb (voxel walls aren't flat).
	local wallZ = -math.huge
	for y = 12, 40, 4 do
		local hit = Props.cast(L(196, y, -2), Vector3.new(0, 0, -20))
		if hit then
			wallZ = math.max(wallZ, hit.Position.Z)
		end
	end
	if wallZ == -math.huge then
		wallZ = cz - 9.6
	end
	local lz = wallZ + 0.45
	local floorY = floorAt(196, wallZ - O.Z + 2.5).Y
	local aditFloor = Props.floor(L(196, 48, -24), 4)
	local adit = if aditFloor then aditFloor.Y else O.Y + 42
	local topY = adit
	-- Upper ladder from just below the adit up into the dark (decorative; the climb ends at the adit).
	ladderSection(parent, cx, lz, floorY + 36, topY + 2, "LadderStub")
	ladderSection(parent, cx, lz, topY + 2, topY + 70, "LadderUpper")
	-- A rotten piece still dangling off the stub.
	local dangle = Props.beam(
		parent,
		Vector3.new(cx - 1.1, floorY + 36, lz),
		Vector3.new(cx - 1.9, floorY + 31, lz + 0.6),
		0.3,
		0.35
	)
	dangle.CanCollide = false
	-- The three missing sections (shown as they're fixed).
	local sections = {}
	for i = 1, 3 do
		local y0 = floorY + (i - 1) * 12
		local s = ladderSection(parent, cx, lz, y0, y0 + 12.2, "LadderFixed" .. i)
		for _, p in s:GetChildren() do
			if p:IsA("BasePart") then
				p:SetAttribute("Home", p.Transparency)
				p.Transparency = 1
			end
		end
		table.insert(sections, s)
	end
	-- Rotten bits of the old ladder lying at the bottom.
	for _ = 1, 4 do
		local a = Vector3.new(cx + R(-6, 6), floorY + 0.3, cz + R(-6, 2))
		local plank = Props.beam(parent, a, a + Vector3.new(R(-3, 3), 0.1, R(-3, 3)), 0.3, 0.3, C.TimberDark)
		plank.CanCollide = false
	end
	-- Landing platform at the adit mouth, and a broken handrail.
	Props.part(parent, {
		Name = "Platform",
		Size = Vector3.new(10, 0.45, 5.6),
		CFrame = CFrame.new(cx, topY - 0.15, wallZ - 1.8),
		Color = C.Timber,
		Material = Enum.Material.WoodPlanks,
	})
	Props.beam(
		parent,
		Vector3.new(cx + 3.8, topY + 3.2, wallZ + 0.6),
		Vector3.new(cx + 4.8, topY + 0.25, wallZ - 3.5),
		0.3,
		0.3
	).CanCollide =
		false
	-- The climb itself (parented only once the ladder is whole).
	local truss = Instance.new("TrussPart")
	truss.Name = "Climb"
	truss.Size = Vector3.new(2, 2 * math.ceil((topY + 2 - floorY) / 2), 2)
	truss.CFrame = CFrame.new(cx, floorY + truss.Size.Y / 2, lz + 1.25)
	truss.Anchored = true
	truss.Transparency = 1
	truss.CastShadow = false
	truss.Style = Enum.Style.NoSupports
	-- Where survivors fit the ladder.
	local holder = Props.part(parent, {
		Name = "LadderPromptAt",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(cx, floorY + 3, lz + 2.5),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "FixLadder"
	prompt.ActionText = "Inspect"
	prompt.ObjectText = "Broken ladder"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = holder
	-- At the top: hook the ladder to the adit's old iron staples (the climber does it).
	local hookAt = Props.part(parent, {
		Name = "HookPromptAt",
		Size = Vector3.new(1, 1, 1),
		CFrame = CFrame.new(cx, topY + 2.4, wallZ - 0.6),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local hook = Instance.new("ProximityPrompt")
	hook.Name = "HookLadder"
	hook.ActionText = "Hook the ladder"
	hook.ObjectText = "Ladder top"
	hook.HoldDuration = 2
	hook.MaxActivationDistance = 7
	hook.RequiresLineOfSight = false
	hook.KeyboardKeyCode = Enum.KeyCode.E
	hook.Enabled = false
	hook.Parent = hookAt
	for _, sx in { -1.1, 1.1 } do
		Props.part(parent, {
			Name = "Staple",
			Size = Vector3.new(0.2, 0.9, 0.5),
			CFrame = CFrame.new(cx + sx, topY + 1.4, wallZ + 0.2),
			Color = C.Iron,
			Material = Enum.Material.CorrodedMetal,
			CanCollide = false,
		})
	end
	-- Reaching the adit = out.
	local zone = Props.part(parent, {
		Name = "EscapeZone",
		Size = Vector3.new(13, 9, 14),
		CFrame = CFrame.new(cx, topY + 4, O.Z - 26),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	-- A cold glow from the adit, so the way out reads from the bottom.
	local glow = Props.part(parent, {
		Name = "AditGlow",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(cx, topY + 5, O.Z - 28),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Color = Color3.fromRGB(140, 160, 200)
	spot.Range = 30
	spot.Angle = 70
	spot.Brightness = 0.7
	spot.Shadows = true
	spot.Parent = glow
	glow.CFrame = CFrame.lookAt(glow.Position, Vector3.new(cx, topY, cz))
	Props.writing(parent, L(196, 45, -24), Vector3.new(1, 0, 0), "UP & OUT", 4, 1.6)
	Props.writing(
		parent,
		Vector3.new(cx + 3, floorY + 4, cz),
		Vector3.new(1, 0, 0.2),
		"LADDER ROTTED\nBRING TIMBER",
		5,
		2.6,
		{ scratched = true }
	)

	-- Moonlight down the shaft: two pale spots, a faint shaft of light and drifting dust.
	for _, sp in { { 140, 1.1 }, { 72, 0.45 } } do
		local lamp = Props.part(parent, {
			Name = "Moonlight",
			Size = Vector3.new(0.5, 0.5, 0.5),
			CFrame = CFrame.new(cx, O.Y + sp[1], cz),
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
		})
		local l = Instance.new("SpotLight")
		l.Face = Enum.NormalId.Bottom
		l.Angle = 32
		l.Range = 60
		l.Brightness = sp[2]
		l.Color = Color3.fromRGB(150, 172, 215)
		l.Shadows = true
		l.Parent = lamp
	end
	local top = Props.part(parent, {
		Name = "ShaftBeamTop",
		Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = CFrame.new(cx, O.Y + 150, cz),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local a0 = Instance.new("Attachment")
	a0.Parent = top
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, floorY - (O.Y + 150) + 2, 0)
	a1.Parent = top
	local shaftBeam = Instance.new("Beam")
	shaftBeam.Name = "MoonShaft"
	shaftBeam.Attachment0 = a0
	shaftBeam.Attachment1 = a1
	shaftBeam.Width0 = 15
	shaftBeam.Width1 = 11
	shaftBeam.FaceCamera = true
	shaftBeam.LightEmission = 0.6
	shaftBeam.LightInfluence = 0
	shaftBeam.Color = ColorSequence.new(Color3.fromRGB(150, 170, 210))
	shaftBeam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.97),
		NumberSequenceKeypoint.new(0.6, 0.94),
		NumberSequenceKeypoint.new(1, 0.985),
	})
	shaftBeam.Segments = 1
	shaftBeam.Parent = top
	local dust = Props.part(parent, {
		Name = "ShaftDust",
		Size = Vector3.new(14, 40, 14),
		CFrame = CFrame.new(cx, floorY + 22, cz),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.Rate = 9
	motes.Lifetime = NumberRange.new(10, 16)
	motes.Speed = NumberRange.new(0.1, 0.4)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Acceleration = Vector3.new(0, -0.05, 0)
	motes.Size = NumberSequence.new(0.08)
	motes.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0.3),
		NumberSequenceKeypoint.new(0.8, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	motes.LightInfluence = 1
	motes.LightEmission = 0.5
	motes.Color = ColorSequence.new(Color3.fromRGB(220, 226, 240))
	motes.Parent = dust

	-- Headframe at the top: A-frame legs, a sheave wheel and the snapped cable (escape camera).
	local headframe = Instance.new("Model")
	headframe.Name = "Headframe"
	headframe.Parent = parent
	local g = O.Y + 152
	local apex = Vector3.new(cx, g + 24, cz)
	for _, d in { Vector3.new(-9, 0, -9), Vector3.new(9, 0, -9), Vector3.new(-9, 0, 9), Vector3.new(9, 0, 9) } do
		Props.beam(headframe, Vector3.new(cx, g - 1, cz) + d, apex + d * 0.15, 1.4, 1.4, C.TimberDark)
	end
	for _, y in { 8, 16 } do
		local k = 1 - y / 24 * 0.85
		Props.beam(
			headframe,
			Vector3.new(cx - 9 * k, g + y, cz - 9 * k),
			Vector3.new(cx + 9 * k, g + y, cz - 9 * k),
			0.8,
			0.8
		)
		Props.beam(
			headframe,
			Vector3.new(cx - 9 * k, g + y, cz + 9 * k),
			Vector3.new(cx + 9 * k, g + y, cz + 9 * k),
			0.8,
			0.8
		)
	end
	local wheel = Props.part(headframe, {
		Name = "Sheave",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 9, 9),
		CFrame = CFrame.new(apex + Vector3.new(0, 1, 0)),
		Color = C.Iron,
		Material = Enum.Material.CorrodedMetal,
	})
	Props.part(headframe, {
		Name = "Cable",
		Size = Vector3.new(0.18, 40, 0.18),
		CFrame = CFrame.new(apex + Vector3.new(0, -18, 4.3)),
		Color = C.Iron,
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	headframe.PrimaryPart = wheel

	return {
		sections = sections,
		truss = truss,
		prompt = prompt,
		hook = hook,
		base = Vector3.new(cx, floorY + 3, lz + 3.5),
		column = Vector3.new(cx, floorY, lz + 1.25),
		topY = topY,
		zone = zone,
		top = headframe,
	}
end

-- The broken lift cage at the Landing.
local function cageWreck(parent: Instance, floor: Vector3)
	local m = Instance.new("Model")
	m.Name = "LiftCage"
	m.Parent = parent
	local base = CFrame.new(floor)
		* CFrame.Angles(0, math.rad(28), 0)
		* CFrame.new(0, 3, 0)
		* CFrame.Angles(0, 0, math.rad(78))
		* CFrame.new(0, -3, 0)
	local steel = Color3.fromRGB(58, 56, 54)
	local function bar(a: Vector3, b: Vector3, t: number?)
		local p = Props.beam(
			m,
			(base * CFrame.new(a)).Position,
			(base * CFrame.new(b)).Position,
			t or 0.3,
			t or 0.3,
			steel,
			Enum.Material.CorrodedMetal
		)
		p.Name = "Bar"
		return p
	end
	local W, H, D = 3, 8, 3.2
	for _, x in { -W, W } do
		for _, z in { -D, D } do
			bar(Vector3.new(x, 0, z), Vector3.new(x * R(0.9, 1.05), H, z * R(0.9, 1.1)), 0.4)
		end
		bar(Vector3.new(x, H, -D), Vector3.new(x, H, D), 0.4)
		bar(Vector3.new(x, 0, -D), Vector3.new(x, 0, D), 0.4)
	end
	for _, z in { -D, D } do
		bar(Vector3.new(-W, H, z), Vector3.new(W, H * R(0.92, 1), z), 0.4)
		for i = 1, 5 do
			local x = -W + i * (2 * W / 6)
			bar(Vector3.new(x, 0, z), Vector3.new(x + R(-0.4, 0.4), H * R(0.6, 1), z))
		end
	end
	Props.part(m, {
		Name = "Floor",
		Size = Vector3.new(2 * W, 0.3, 2 * D),
		CFrame = base * CFrame.new(0, 0.1, 0),
		Color = C.TimberDark,
		Material = Enum.Material.WoodPlanks,
	})
	-- Snapped cable: coils on the floor and a length still hanging from the No. 2 shaft.
	for i = 1, 10 do
		local a = i * 0.7
		local p = floor + Vector3.new(math.cos(a) * (3 + i * 0.25) - 4, 0.25, math.sin(a) * (3 + i * 0.25) + 5)
		local q = floor
			+ Vector3.new(
				math.cos(a + 0.7) * (3 + (i + 1) * 0.25) - 4,
				0.25,
				math.sin(a + 0.7) * (3 + (i + 1) * 0.25) + 5
			)
		Props.beam(m, p, q, 0.25, 0.25, C.Iron, Enum.Material.Metal).CanCollide = false
	end
	-- Timbers jammed across the shaft overhead (ends pinned into the rock), rubble lodged on them,
	-- and the cable still hanging off the lowest.
	local shaft = L(-230, 0, -4)
	local timbers = {}
	for i, yaw in { 0.3, 1.5, 2.4, 0.9 } do
		local y = 23 + i * 1.7
		local d = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
		local c = Vector3.new(shaft.X, O.Y + y, shaft.Z) + Vector3.new(R(-1, 1), 0, R(-1, 1))
		local a, b = c - d * 6, c + d * 6
		local ha, hb = Props.cast(c, -d * 12), Props.cast(c, d * 12)
		a = if ha then ha.Position + d * 0.4 else a
		b = if hb then hb.Position - d * 0.4 else b
		local t = Props.beam(m, a - d * 0.8, b + d * 0.8, 0.9, 0.9, C.TimberDark)
		t.CanCollide = false
		Props.pin(m, a, -d)
		Props.pin(m, b, d)
		table.insert(timbers, { a = a, b = b, y = O.Y + y })
	end
	for i = 1, 9 do
		local t = timbers[(i - 1) % #timbers + 1]
		local s = R(1.6, 3.2)
		local at = t.a:Lerp(t.b, R(0.25, 0.75))
		Props.part(m, {
			Name = "Jam",
			Size = Vector3.new(s, s * 0.8, s),
			CFrame = CFrame.new(at + Vector3.new(0, 0.45 + s * 0.3, 0)) * CFrame.Angles(R(0, 6), R(0, 6), R(0, 6)),
			Color = C.StoneDark,
			Material = Enum.Material.Slate,
			CanCollide = false,
		})
	end
	local low = timbers[1]
	local hangTop = low.a:Lerp(low.b, 0.5) - Vector3.new(0, 0.45, 0)
	Props.beam(
		m,
		Vector3.new(hangTop.X + 0.4, O.Y + 8, hangTop.Z + 0.3),
		hangTop,
		0.25,
		0.25,
		C.Iron,
		Enum.Material.Metal
	).CanCollide =
		false
end

-- Build -----------------------------------------------------------------------------------------

export type Data = {
	Spawns: { CFrame },
	-- Where a caught survivor can get back up (Objectives.respawns picks one); `gate`: only once
	-- that part of the mine is open (Map.gateOf).
	Respawns: { { cf: CFrame, gate: string? } },
	MonsterSpawn: Vector3,
	Patrol: { [string]: any }, -- Base/Store/Office/Chapel/Shaft/Cart: { Vector3 }; Outside: { [gate]: { Vector3 } }
	Lanterns: { Props.Lantern },
	Lockers: { Props.Locker },
	StoreBoards: Boards,
	OfficeBoards: Boards,
	CaveIn: CaveIn,
	Cart: Cart,
	Plunger: Plunger,
	Ladder: Ladder,
	DynamiteCrate: { prompt: ProximityPrompt, sticks: { BasePart }, position: Vector3 },
	BatterySpots: { CFrame },
	StoreBattery: CFrame,
	CrowbarSpot: CFrame,
	WireSpot: CFrame,
	Nests: { Warrens: { Vector3 }, Office: Vector3, Shaft: { Vector3 }, Sites: { Vector3 } },
	MonsterSpawns: { Vector3 },
	Areas: Areas.Result,
	LadderSpots: { { cf: CFrame, zone: string } },
	CoinSpots: { Vector3 },
	Places: { [string]: Vector3 },
	-- What Hides.luau managed to fit (GigglesDebug "night", "hides").
	HideReport: { total: number, new: number, skipped: { string } },
}

-- Which locked-off part of the mine a point is in (nil: open from the start). The monster's
-- patrol only reaches in there once it's open (Objectives adds those points as it opens).
--   Store: behind the powder store's boards · Office: the foreman's office (boarded) ·
--   Chapel: behind its locked door · Cart: the shaft drift between the ore cart and the
--   cave-in · Shaft: past the cave-in (the main shaft, its chamber and the yard)
function Map.gateOf(p: Vector3): string?
	local x, z = p.X - O.X, p.Z - O.Z
	if x > 58 and x < 98 and z < -27 and z > -94 then
		return "Store"
	elseif x > -36 and x < -8 and z < -13 and z > -50 then
		return "Office"
	elseif x > 141 and x < 178 and z > 104 and z < 158 then
		return "Chapel"
	elseif x > 111 and x < 126 and z > -12 and z < 8 then
		return "Cart"
	elseif x >= 126 and z > -40 and z < 40 then
		return "Shaft"
	end
	return nil
end

local function on(x: number, z: number, lift: number?): CFrame
	local f = floorAt(x, z)
	return CFrame.new(f + Vector3.new(0, lift or 0.4, 0))
end

local function patrolPoint(x: number, z: number): Vector3
	return floorAt(x, z) + Vector3.new(0, 3, 0)
end

function Map.build(root: Folder): Data
	folder = root
	Props.seed(7)
	buildTerrain()
	-- Raycasts only see fresh Terrain writes a frame or two later; everything below is placed
	-- by raycasting onto the rock.
	for _ = 1, 240 do
		if Props.cast(L(-212, 6, 0), Vector3.new(0, -30, 0)) and Props.cast(L(78, 6, -76), Vector3.new(0, -30, 0)) then
			break
		end
		task.wait()
	end

	local workings = sub("Workings")
	local rock = sub("Formations")
	local dressing = sub("Dressing")
	local writing = sub("Writing")
	local hides = sub("Hiding")
	local objective = sub("Objectives")

	local data: any = {
		Patrol = {},
		Lanterns = {},
		Lockers = {},
		Places = {},
	}

	-- Timbered drifts --------------------------------------------------------------------------
	local mainCaps = dressDrift(workings, DRIFTS.Main, true)
	local storeCaps = dressDrift(workings, DRIFTS.Store, true)
	local officeCaps = dressDrift(workings, DRIFTS.Office, false)
	local shaftCaps = dressDrift(workings, DRIFTS.Shaft, true)
	local function lantern(caps: { Vector3 }, x: number, z: number, lit: boolean, opts: { [string]: any }?)
		local top = nearestCap(caps, x, z)
		if top then
			table.insert(data.Lanterns, Props.lantern(dressing, top, lit, opts))
		end
	end
	lantern(mainCaps, -150, 0, true)
	lantern(mainCaps, -100, 5, false)
	lantern(mainCaps, -62, 5, true, { flicker = 0.45 })
	lantern(mainCaps, -32, 2, false)
	lantern(mainCaps, 20, -1, true)
	lantern(mainCaps, 50, -1, false)
	lantern(storeCaps, 78, -40, false)
	lantern(officeCaps, -22, -18, false)
	lantern(shaftCaps, 112, -2, true, { flicker = 0.55, brightness = 0.8 })
	lantern(shaftCaps, 160, -2, false)

	-- Carts on the rails, a few spilled. Each one can be dug through (slow, and the ore grinds):
	-- they join the containers once Areas has built its own.
	local function cart(x: number, z: number, yaw: number, over: boolean?): Model
		return Props.cart(dressing, floorAt(x, z), yaw, over)
	end
	-- (Loose crates you'd think to look in are searchable too: they join with the carts.)
	local plainCrates: { BasePart } = {}
	local diggable = {
		{ cart(-176, 0, math.rad(90)), "Ore cart" },
		{ cart(-84, 6.5, math.rad(96), true), "Spilled ore cart" },
		{ cart(-6, -2, math.rad(80)), "Ore cart" },
		{ cart(150, -3.6, math.rad(90), true), "Spilled ore cart" },
		{ cart(78, -50, 0), "Ore cart" },
	}
	Props.rubble(dressing, L(-84, 0, 7), 7, 3, 1)
	Props.rubble(dressing, L(-40, 0, 4), 5, 3, 0.8)
	Props.rubble(dressing, L(30, 0, -3), 5, 3, 0.8)

	-- Cage Landing ----------------------------------------------------------------------------
	local landing = floorAt(-226, -2)
	cageWreck(dressing, landing)
	local landingLamp = Props.ceiling(floorAt(-210, 11) + Vector3.new(0, 3, 0), 20)
	if landingLamp then
		table.insert(
			data.Lanterns,
			Props.lantern(dressing, landingLamp, true, { drop = 2.4, flicker = 0.5, brightness = 0.95, rock = true })
		)
	end
	Props.timberSet(workings, L(-197, 2, -5.6), L(-197, 2, 5.6), floorAt(-197, 0).Y, floorAt(-197, 0).Y + 7.8)
	sign(workings, floorAt(-197, 0) + Vector3.new(-0.6, 6.68, 0), Vector3.new(-1, 0, 0), "No. 9 LEVEL", 4)
	Props.rubble(dressing, L(-232, 0, 8), 9, 5, 1.2)
	Props.rubble(dressing, L(-210, 0, -14), 6, 4, 1)
	Props.writing(writing, L(-204, 5, 8), Vector3.new(0, 0, 1), "KEEP A LIGHT\nBURNING", 6, 2.6)
	data.Spawns = {}
	for _, p in
		{ V2(-214, -6), V2(-214, 0), V2(-214, 6), V2(-208, -4), V2(-208, 4), V2(-219, 2), V2(-219, -4), V2(-208, 0) }
	do
		local f = floorAt(p.X, p.Y)
		table.insert(data.Spawns, CFrame.lookAt(f + Vector3.new(0, 3.2, 0), f + Vector3.new(10, 3.2, 0)))
	end
	data.Places.Landing = floorAt(-212, 0)

	-- The Warrens -----------------------------------------------------------------------------
	scatter(
		rock,
		-112,
		-84,
		66,
		78,
		{ mites = 34, tites = 46, h = { 0.8, 3 }, th = { 0.8, 2.6 }, clear = 6, maxGap = 14 }
	)
	local function wn(i: number): Vector3
		return floorAt(WN[i].X, WN[i].Y)
	end
	-- The miner's chalk arrows, node to node.
	for k = 1, #CHALK_PATH - 1 do
		local a, b = wn(CHALK_PATH[k]), wn(CHALK_PATH[k + 1])
		local travel = flat(b - a)
		local from = a + travel * 4 + Vector3.new(0, 3.2, 0)
		local left = Vector3.new(-travel.Z, 0, travel.X)
		if not Props.arrow(writing, from, left, travel) then
			Props.arrow(writing, from, -left, travel)
		end
		if k > 2 then
			-- A second, shakier arrow halfway along.
			local mid = a:Lerp(b, 0.55) + Vector3.new(0, 3.6, 0)
			Props.arrow(writing, mid, -left, travel)
		end
	end
	-- Ones he scrubbed out, and his notes as it got worse.
	do
		local a, b = wn(3), wn(6)
		local travel = flat(b - a)
		Props.arrow(writing, a + travel * 3 + Vector3.new(0, 3.4, 0), Vector3.new(-travel.Z, 0, travel.X), travel, true)
		local c, d = wn(11), wn(12)
		local t2 = flat(d - c)
		Props.arrow(writing, c + t2 * 3 + Vector3.new(0, 3.4, 0), Vector3.new(t2.Z, 0, -t2.X), t2, true)
	end
	local start = wn(1)
	Props.writing(
		writing,
		start + Vector3.new(4, 3.5, -2),
		Vector3.new(1, 0, 0),
		"TOOLS IN THE\nWARRENS\nFOLLOW MY MARKS",
		6,
		3.2
	)
	Props.writing(
		writing,
		wn(8) + Vector3.new(0, 3.6, 0),
		flat(wn(8) - wn(7)),
		"NOT THIS WAY",
		6,
		1.8,
		{ scratched = true }
	)
	Props.writing(
		writing,
		wn(12) + Vector3.new(0, 3.4, 0),
		flat(wn(12) - wn(11)),
		"HE WAS HERE\nTHE WHOLE TIME",
		6,
		2.6,
		{ scratched = true }
	)
	Props.writing(
		writing,
		wn(12) + Vector3.new(0, 1.6, 0),
		flat(wn(12) - wn(11)) + Vector3.new(0.4, 0, 0),
		"IIII IIII IIII IIII II",
		6,
		1.2,
		{ scratched = true }
	)
	Props.writing(writing, wn(10) + Vector3.new(0, 3.4, 0), flat(wn(10) - wn(6)), "SHHH", 3, 1.6, { scratched = true })
	local miner = wn(14)
	local intoChamber = flat(miner - wn(13))
	Props.writing(writing, miner + Vector3.new(0, 4, 0), intoChamber, "IT CANT ABIDE A\nLIGHT IN ITS FACE", 7, 2.8)
	Props.writing(
		writing,
		miner + Vector3.new(0, 2.2, 0),
		Vector3.new(-intoChamber.Z, 0, intoChamber.X),
		"MY CANDLE WENT\nOUT BY ITSELF",
		6,
		2.4,
		{ scratched = true }
	)
	do
		local hit = Props.cast(miner + Vector3.new(0, 1.5, 0), intoChamber * 14)
		local wallPt = if hit then hit.Position - intoChamber * 1.6 else miner + intoChamber * 5
		local f = Props.floor(wallPt, 4) or wallPt
		Props.skeleton(dressing, f, -intoChamber)
		table.insert(
			data.Lanterns,
			Props.lantern(
				dressing,
				f + intoChamber * -2.5 + Vector3.new(1.5, 1.6, 0),
				true,
				{ drop = 0.1, flicker = 0.7, brightness = 0.7, range = 12 }
			)
		)
		data.CrowbarSpot = CFrame.new(f - intoChamber * 2.2 + Vector3.new(-1.2, 0.25, 0))
	end
	data.Places.Warrens = wn(9)
	data.Places.WarrensMouth = wn(1)
	data.Places.Miner = miner

	-- The Teeth -------------------------------------------------------------------------------
	scatter(rock, -60, 100, 40, 44, { mites = 78, tites = 70, h = { 2, 13 }, th = { 2, 10 }, maxGap = 30, columns = 8 })
	scatter(rock, -61, 30, 6, 20, { mites = 6, tites = 10, h = { 1, 3 }, th = { 1, 2.5 }, clear = 6, maxGap = 14 })
	local shrine = floorAt(-36, 132)
	table.insert(data.Lanterns, Props.candles(dressing, shrine + Vector3.new(0, 0.05, 0), 6))
	Props.skeleton(dressing, floorAt(-40, 136), flat(L(-60, 0, 100) - L(-40, 0, 136)), { nohat = true })
	Props.writing(writing, L(-60, 5, 60), Vector3.new(1, 0, 0.3), "DONT LOOK UP", 5, 1.8, { scratched = true })
	data.Places.Teeth = floorAt(-60, 96)

	-- The Black Pool ---------------------------------------------------------------------------
	scatter(rock, 66, 106, 34, 34, { mites = 26, tites = 46, h = { 2, 9 }, th = { 2, 9 }, maxGap = 34, wet = true })
	Props.writing(writing, L(32, 5, 104), Vector3.new(0, 0, -1), "IT HEARS\nTHE WATER", 5, 2.6)
	do
		local post = floorAt(80, 74)
		Props.part(dressing, {
			Name = "Post",
			Size = Vector3.new(0.7, 8, 0.7),
			CFrame = CFrame.new(post + Vector3.new(0, 3.4, 0)),
			Color = C.TimberWet,
		})
		Props.part(dressing, {
			Name = "Arm",
			Size = Vector3.new(0.4, 0.4, 2.4),
			CFrame = CFrame.new(post + Vector3.new(0, 7.2, 1)),
			Color = C.TimberWet,
		})
		table.insert(
			data.Lanterns,
			Props.lantern(
				dressing,
				post + Vector3.new(0, 7.0, 2),
				true,
				{ drop = 0.6, brightness = 0.8, flicker = 0.4 }
			)
		)
	end
	data.Places.Pool = floorAt(40, 104)

	-- Junction ---------------------------------------------------------------------------------
	scatter(rock, 78, -2, 14, 14, { mites = 4, tites = 12, h = { 1, 2.5 }, th = { 1, 3 }, maxGap = 14 })
	local jl = Props.ceiling(floorAt(68, 9) + Vector3.new(0, 3, 0), 20)
	if jl then
		table.insert(data.Lanterns, Props.lantern(dressing, jl, true, { drop = 2.6, rock = true }))
	end
	sign(workings, floorAt(72, -14) + Vector3.new(0, 6.4, 0), Vector3.new(0, 0, 1), "POWDER STORE ^", 5)
	sign(workings, floorAt(92, 9) + Vector3.new(0, 6.4, 0), Vector3.new(-1, 0, 0), "< MAIN SHAFT", 5)
	table.insert(plainCrates, Props.crate(dressing, floorAt(66, -12), Vector3.new(3, 2.4, 3), 0.3))
	table.insert(plainCrates, Props.crate(dressing, floorAt(68, -9), Vector3.new(2.4, 2, 2.4), 1.1))
	data.Places.Junction = floorAt(78, 0)

	-- Powder store -------------------------------------------------------------------------------
	data.StoreBoards = boards(objective, "Store", floorAt(78, -26), Vector3.new(0, 0, -1), 11, "KEEP OUT")
	local storeFloor = floorAt(78, -76)
	local sl = Props.ceiling(storeFloor + Vector3.new(0, 3, 0), 20)
	if sl then
		table.insert(data.Lanterns, Props.lantern(dressing, sl, true, { drop = 2.2, brightness = 0.9, rock = true }))
	end
	-- The old powder, stacked against the back wall and nailed shut: battens across every lid
	-- and face, so nobody takes them for something to search (only the caged crate matters).
	local function nailShut(box: BasePart)
		local half = box.Size / 2
		for _, x in { -half.X * 0.45, half.X * 0.45 } do
			Props.part(dressing, {
				Name = "Batten",
				Size = Vector3.new(0.28, 0.12, box.Size.Z + 0.1),
				CFrame = box.CFrame * CFrame.new(x, half.Y + 0.05, 0),
				Color = C.TimberDark,
				Material = Enum.Material.Wood,
				CanCollide = false,
			})
		end
		Props.part(dressing, {
			Name = "Batten",
			Size = Vector3.new(box.Size.X + 0.1, 0.28, 0.12),
			CFrame = box.CFrame * CFrame.new(0, 0, -half.Z - 0.05) * CFrame.Angles(0, 0, math.rad(22)),
			Color = C.TimberDark,
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	for i = 1, 6 do
		local x = 66 + i * 3.4
		nailShut(
			Props.crate(
				dressing,
				floorAt(x, -86),
				Vector3.new(3, 2.6, 2.6),
				R(-0.1, 0.1),
				if i % 2 == 0 then "EXPLOSIVES" else nil
			)
		)
		if i % 3 ~= 0 then
			nailShut(
				Props.crate(
					dressing,
					floorAt(x, -86) + Vector3.new(0, 2.6, 0),
					Vector3.new(2.6, 2.2, 2.4),
					R(-0.2, 0.2)
				)
			)
		end
	end
	sign(
		dressing,
		floorAt(66, -76) + Vector3.new(-1, 5.5, 0),
		Vector3.new(1, 0, 0),
		"NO NAKED FLAMES",
		5,
		Color3.fromRGB(190, 60, 40)
	)
	-- The dynamite crate: lid open, three sticks left.
	do
		local f = floorAt(84, -70)
		local box = Props.crate(objective, f, Vector3.new(3.6, 2.2, 2.4), math.rad(12), "DYNAMITE")
		local sticks = {}
		for i = 1, 3 do
			local stick = Props.part(objective, {
				Name = "Stick",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.6, 0.36, 0.36),
				CFrame = box.CFrame
					* CFrame.new(-0.6 + i * 0.4, 1.2, 0)
					* CFrame.Angles(0, math.rad(90 + R(-10, 10)), 0),
				Color = Color3.fromRGB(176, 40, 30),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			table.insert(sticks, stick)
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "TakeDynamite"
		prompt.ActionText = "Take dynamite"
		prompt.ObjectText = "Crate"
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = box
		data.DynamiteCrate = { prompt = prompt, sticks = sticks, position = box.Position }
	end
	data.StoreBattery = on(70, -70)
	data.Places.Store = storeFloor

	-- Foreman's office -------------------------------------------------------------------------
	data.OfficeBoards = boards(objective, "Office", floorAt(-22, -12), Vector3.new(0, 0, -1), 10, "FOREMAN")
	do
		local f = floorAt(-22, -40)
		Props.part(dressing, {
			Name = "Desk",
			Size = Vector3.new(6, 0.4, 3),
			CFrame = CFrame.new(f + Vector3.new(0, 3, 0)),
			Color = Color3.fromRGB(70, 52, 36),
			Material = Enum.Material.Wood,
		})
		for _, d in
			{
				Vector3.new(-2.7, 0, -1.2),
				Vector3.new(2.7, 0, -1.2),
				Vector3.new(-2.7, 0, 1.2),
				Vector3.new(2.7, 0, 1.2),
			}
		do
			Props.part(dressing, {
				Name = "Leg",
				Size = Vector3.new(0.3, 2.9, 0.3),
				CFrame = CFrame.new(f + d + Vector3.new(0, 1.45, 0)),
			})
		end
		local paper = Props.part(dressing, {
			Name = "Ledger",
			Size = Vector3.new(1.6, 0.05, 1.1),
			CFrame = CFrame.new(f + Vector3.new(-1, 3.23, 0)) * CFrame.Angles(0, 0.3, 0),
			Color = Color3.fromRGB(196, 184, 150),
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
		local _ = paper
		table.insert(data.Lanterns, Props.lantern(dressing, f + Vector3.new(1.8, 4.6, 0.4), false, { drop = 0.05 }))
		table.insert(plainCrates, Props.crate(dressing, floorAt(-30, -44), Vector3.new(2.6, 2.6, 2.6), 0.2))
		Props.writing(
			writing,
			L(-22, 5, -40),
			Vector3.new(0, 0, -1),
			"THEY SEALED THE DRIFT\nTHEY LEFT US",
			8,
			2.6,
			{ scratched = true }
		)
	end
	data.Places.Office = floorAt(-22, -38)

	-- Cave-in and the main shaft ------------------------------------------------------------------
	data.CaveIn = caveIn(objective, 126, 140, -2)
	sign(
		workings,
		floorAt(118, -2) + Vector3.new(0, 6.8, 5.2),
		Vector3.new(0, 0, -1),
		"SHAFT CLOSED - 3RD OCT",
		6,
		Color3.fromRGB(190, 60, 40)
	)
	data.Cart = cartBlock(objective, 111, -2)
	data.Plunger = plungerBox(objective, 95, -6.6, Vector3.new(1, 0, 0))
	Props.writing(writing, L(95, 5, -3), Vector3.new(0, 0, -1), "FIRE FROM HERE\nNOWHERE CLOSER", 5, 2.2)
	-- Tom got this far: the way up is shut, and what it'll take (it ends Objectives' WayOut stage).
	-- (`rotation` given: no draw from the map's seeded dice, so nothing else here moves.)
	Props.writing(
		writing,
		L(103, 5, -2),
		Vector3.new(0, 0, 1),
		"NO WAY THROUGH\nSTORE'S NAILED UP\nBAR IN THE WARRENS\nMAG KEY AT CAMP",
		7,
		3.6,
		{ rotation = -2 }
	)
	data.Ladder = buildShaft(objective)
	scatter(rock, 196, -2, 14, 14, { mites = 6, tites = 8, h = { 1, 3 }, th = { 1, 3 }, maxGap = 16 })
	data.Places.Shaft = floorAt(196, 2)
	data.Places.CaveIn = data.CaveIn.position

	-- Hiding spots ---------------------------------------------------------------------------------
	local function hide(kind: string, x: number, z: number, out: Vector3)
		local f = floorAt(x, z) - Vector3.new(0, 0.2, 0)
		local info = if kind == "cart"
			then Props.cartHide(hides, f, out)
			elseif kind == "crevice" then Props.creviceHide(hides, f, out)
			elseif kind == "collapse" then Props.collapseHide(hides, f, out)
			else Props.chestHide(hides, f, out)
		table.insert(data.Lockers, info)
	end
	hide("cart", -130, -7.5, Vector3.new(0, 0, 1))
	hide("cart", 40, 7.5, Vector3.new(0, 0, -1))
	hide("collapse", -150, 13, Vector3.new(0, 0, -1))
	do
		local w10, w6 = WN[10], WN[6]
		local out = flat(Vector3.new(w6.X - w10.X, 0, w6.Y - w10.Y))
		local at = Vector2.new(w10.X, w10.Y) - Vector2.new(out.X, out.Z) * 2.5
		hide("crevice", at.X, at.Y, out)
	end
	hide("crevice", -102, 120, Vector3.new(1, 0, 0))
	hide("crevice", 30, 92, flat(Vector3.new(1, 0, 0.4)))
	hide("chest", 91, -78, Vector3.new(-1, 0, 0))

	-- Pickup spots -----------------------------------------------------------------------------------
	data.BatterySpots = {
		on(-226, 4),
		on(-176, -3),
		on(WN[8].X, WN[8].Y),
		on(WN[10].X + 2, WN[10].Y),
		on(WN[12].X, WN[12].Y),
		on(WN[15].X, WN[15].Y),
		on(-84, 84),
		on(-40, 122),
		on(72, 114),
		on(90, 120),
		on(70, 8),
		on(-26, -42),
		on(-18, -36),
		on(-146, 9),
	}
	data.WireSpot = on(70, 112.5, 0.05)
	-- Blindlings: two nests in Warrens dead ends (off the chalk path), and where the noisy jobs
	-- let them out (the foreman's office, the main shaft after the blast).
	data.Nests = {
		Warrens = { floorAt(WN[8].X, WN[8].Y), floorAt(WN[10].X + 3, WN[10].Y) },
		Office = floorAt(-22, -36),
		Shaft = { floorAt(188, 4), floorAt(204, 4), floorAt(196, 8) },
	}
	data.LadderSpots = {
		{ cf = on(-92, 76, 0.3), zone = "Teeth" },
		{ cf = on(-50, 128, 0.3), zone = "Teeth" },
		{ cf = on(-28, 82, 0.3), zone = "Teeth" },
		{ cf = on(72, 116, 0.3), zone = "Pool" },
		{ cf = on(98, 122, 0.3), zone = "Pool" },
		{ cf = on(WN[3].X, WN[3].Y, 0.3), zone = "Warrens" },
		{ cf = on(WN[12].X, WN[12].Y, 0.3), zone = "Warrens" },
		{ cf = on(WN[15].X, WN[15].Y, 0.3), zone = "Warrens" },
		{ cf = on(-236, -10, 0.3), zone = "Landing" },
		{ cf = on(80, 40, 0.3), zone = "Junction" },
	}
	data.CoinSpots = {}
	for _, p in { WN[2], WN[3], WN[4], WN[6], WN[7], WN[9], WN[11], WN[13], WN[15] } do
		table.insert(data.CoinSpots, floorAt(p.X + R(-2, 2), p.Y + R(-2, 2)) + Vector3.new(0, 1.4, 0))
	end
	for _, p in
		{
			V2(-80, 80),
			V2(-44, 100),
			V2(-70, 124),
			V2(-30, 76),
			V2(54, 100),
			V2(84, 120),
			V2(-160, 2),
			V2(-100, 5),
			V2(-40, 3),
			V2(30, -1),
			V2(82, -78),
			V2(-240, 4),
			V2(150, -6),
			V2(200, 6),
		}
	do
		table.insert(data.CoinSpots, floorAt(p.X, p.Y) + Vector3.new(0, 1.4, 0))
	end

	-- Side areas, containers, notes, the magazine cage, the rubble falls (Areas.luau).
	local areas = Areas.build({ L = L, floorAt = floorAt, scatter = scatter, sign = sign }, {
		Dressing = dressing,
		Writing = writing,
		Objectives = objective,
		Hiding = hides,
		Formations = rock,
	})
	data.Areas = areas
	for _, d in diggable do
		local m, label = d[1], d[2]
		local part = m:FindFirstChild("Ore") or m:FindFirstChild("Plate")
		if part and part:IsA("BasePart") then
			table.insert(areas.Containers, {
				part = part,
				label = label,
				time = 2.2,
				noise = 20,
				tags = { General = true },
			})
		end
	end
	for _, part in plainCrates do
		table.insert(areas.Containers, {
			part = part,
			label = "Crate",
			time = 1.5,
			tags = { General = true },
		})
	end
	for _, lan in areas.Lanterns do
		table.insert(data.Lanterns, lan)
	end
	for _, l in areas.Lockers do
		table.insert(data.Lockers, l)
	end
	for k, v in areas.Places do
		data.Places[k] = v
	end
	for _, s in areas.LadderSpots do
		table.insert(data.LadderSpots, s)
	end
	for _, s in areas.BatterySpots do
		table.insert(data.BatterySpots, s)
	end
	for _, s in areas.CoinSpots do
		table.insert(data.CoinSpots, s)
	end
	-- Respawn points: clear floor (no prop where you'd stand, no water) in the landing, the main
	-- drift, the camp, the Teeth, the junction and, once the cave-in's down, past it.
	data.Respawns = {}
	do
		local clear = OverlapParams.new()
		clear.FilterType = Enum.RaycastFilterType.Exclude
		clear.FilterDescendantsInstances = { workspace.Terrain }
		clear.RespectCanCollide = true
		local function respawnAt(x: number, z: number, gate: string?)
			for _, off in
				{ V2(0, 0), V2(3, 0), V2(-3, 0), V2(0, 3), V2(0, -3), V2(4, 4), V2(-4, -4), V2(4, -4), V2(-4, 4) }
			do
				local f = floorAt(x + off.X, z + off.Y)
				local stand = f + Vector3.new(0, 3.2, 0)
				local c = Props.ceiling(f + Vector3.new(0, 1, 0), 20)
				if
					c
					and c.Y - f.Y > 6.5
					and not Map.inWater(stand)
					and #workspace:GetPartBoundsInBox(CFrame.new(stand), Vector3.new(3.4, 5.4, 3.4), clear) == 0
				then
					table.insert(data.Respawns, {
						cf = CFrame.lookAt(stand, stand + Vector3.new(1, 0, 0)),
						gate = gate,
					})
					return
				end
			end
		end
		respawnAt(-212, 0) -- the landing (where everyone started)
		respawnAt(-120, 4) -- the main drift, by the Warrens
		respawnAt(-168, 80) -- the miners' camp
		respawnAt(-60, 96) -- the Teeth
		respawnAt(74, 2) -- the junction
		respawnAt(170, -2, "Shaft") -- past the cave-in
		respawnAt(222, 6, "Shaft") -- the shaft yard
	end

	-- Blindling nest sites: three of these are occupied each round (Objectives picks).
	data.Nests.Sites = table.clone(data.Nests.Warrens)
	for _, s in areas.NestSites do
		table.insert(data.Nests.Sites, s)
	end

	-- The teacher --------------------------------------------------------------------------------
	data.MonsterSpawn = floorAt(-62, 120) + Vector3.new(0, 4, 0)
	data.MonsterSpawns = areas.MonsterSpawns
	local base = {}
	for _, p in
		{
			V2(-176, 0),
			V2(-130, 2),
			V2(-86, 5),
			V2(-40, 2),
			V2(10, -1),
			V2(46, -1),
			V2(78, 2),
			V2(80, 40),
			V2(-212, 2),
			V2(98, -2),
		}
	do
		table.insert(base, patrolPoint(p.X, p.Y))
	end
	-- Every node of the Warrens, the dead ends too: nowhere down there is out of its way.
	for i in WN do
		table.insert(base, patrolPoint(WN[i].X, WN[i].Y))
	end
	for _, p in
		{
			V2(-60, 62),
			V2(-82, 82),
			V2(-40, 96),
			V2(-76, 116),
			V2(-46, 132),
			V2(-96, 126),
			V2(-24, 76),
			V2(-60, 142),
			V2(-28, 120),
		}
	do
		table.insert(base, patrolPoint(p.X, p.Y))
	end
	for _, p in { V2(36, 100), V2(80, 76), V2(62, 120), V2(96, 112), V2(44, 90) } do
		table.insert(base, patrolPoint(p.X, p.Y))
	end
	-- The landing's corners, the drift's bends, the junction's corners.
	for _, p in { V2(-236, -8), V2(-232, 12), V2(-150, 2), V2(-62, 4), V2(66, 10), V2(92, -14) } do
		table.insert(base, patrolPoint(p.X, p.Y))
	end
	for _, list in { areas.Patrol.Camp, areas.Patrol.Grotto } do
		for _, p in list do
			table.insert(base, p)
		end
	end
	for _, p in { V2(134, -54), V2(110, -78), V2(-162, 86) } do
		table.insert(base, patrolPoint(p.X, p.Y))
	end
	data.Patrol.Base = base
	data.Patrol.Chapel = areas.Patrol.Chapel
	data.Patrol.Store = { patrolPoint(78, -40), patrolPoint(78, -74), patrolPoint(68, -80) }
	data.Patrol.Office = { patrolPoint(-22, -36) }
	data.Patrol.Shaft = { patrolPoint(150, -2), patrolPoint(196, 0), patrolPoint(186, 8), patrolPoint(204, -6) }
	for _, p in areas.Patrol.Yard do
		table.insert(data.Patrol.Shaft, p)
	end
	data.Patrol.Cart = { patrolPoint(118, -2) }

	-- The mine's own hazards (Hazards.luau): loose roof, the plank walks over the pool, bad air,
	-- tin-can wires. Before the hides, which keep clear of them.
	local hazardSpots = Hazards.build({ L = L, floorAt = floorAt }, sub("Hazards"), writing, rock)

	-- More hiding places, all over the mine (Hides.luau), clear of everything built so far and
	-- of every spot a pickup or a nest may appear.
	local keepOut: { Vector3 } = table.clone(hazardSpots)
	for _, r in data.Respawns do
		table.insert(keepOut, r.cf.Position - Vector3.new(0, 3.2, 0))
	end
	for _, cf in data.BatterySpots do
		table.insert(keepOut, cf.Position)
	end
	for _, sp in data.LadderSpots do
		table.insert(keepOut, sp.cf.Position)
	end
	for _, p in data.CoinSpots do
		table.insert(keepOut, p)
	end
	for _, list in { data.Nests.Sites, data.Nests.Shaft, data.MonsterSpawns } do
		for _, p in list do
			table.insert(keepOut, p)
		end
	end
	for _, p in { data.Nests.Office, data.CrowbarSpot.Position, data.WireSpot.Position, data.StoreBattery.Position } do
		table.insert(keepOut, p)
	end
	-- (Containers and notes get their prompts later, from Objectives: keep clear of them too.)
	for _, c in areas.Containers do
		table.insert(keepOut, c.part.Position)
	end
	for _, n in areas.Notes do
		table.insert(keepOut, n.part.Position)
	end
	local more, skipped = Hides.build({ L = L, floorAt = floorAt }, hides, root, data.Lockers, keepOut)
	for _, sp in more do
		table.insert(data.Lockers, sp)
	end
	data.HideReport = { total = #data.Lockers, new = #more, skipped = skipped }
	print(string.format("[Night2] %d hiding places (%d new, %d didn't fit)", #data.Lockers, #more, #skipped))
	if RunService:IsStudio() then
		for _, line in skipped do
			print("[Night2] no room for a hide: " .. line)
		end
	end
	-- "Outside" its usual rounds: the front of every hiding place, by the part of the mine it's
	-- in. It prowls past them once it's enraged (Monster: outsidePatrol), and only where it can
	-- get to (Objectives opens each gate's list as the way in opens).
	local outside: { [string]: { Vector3 } } = { Open = {} }
	for _, sp in data.Lockers do
		local at = sp.Exit.Position
		local gate = Map.gateOf(at) or "Open"
		local list = outside[gate] or {}
		outside[gate] = list
		table.insert(list, at)
	end
	data.Patrol.Outside = outside

	return data :: Data
end

-- Is this world position in the Black Pool's water?
function Map.inWater(p: Vector3): boolean
	for _, w in Shared.Layout.Water do
		local d = Vector2.new(p.X - w.Center.X, p.Z - w.Center.Z).Magnitude
		if d < w.Radius and p.Y < w.Top + 2.5 then
			return true
		end
	end
	return false
end

return Map
