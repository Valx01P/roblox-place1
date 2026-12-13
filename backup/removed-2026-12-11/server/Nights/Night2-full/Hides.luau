-- ModuleScript → Server.Nights.Night2.Hides
-- Hiding places spread through the whole mine, the same kind as the school's lockers
-- (Survivors.registerLockers: { Model, Prompt, Inside, Exit, Eye }), on top of the handful Map.luau
-- has always built (overturned skips, crevices, a collapsed drift, powder chests: Props.luau).
-- A hide only keeps you safe if the teacher didn't watch you go in (Survivors and Monster
-- handle that), so every corner of the mine has somewhere to break off a chase:
--   • toolCrate     an upended packing crate stood against the rock; a split board to see out of
--   • brattice      a short heading off the drift that never went anywhere: a sagging timber set,
--                   lagging boards, and the ventilation cloth (brattice) still hanging across it
--   • locker        a tall tin miner's locker with vent slots
--   • confessional  the chapel's wooden booth, a lattice to look through
--   • cleft         a narrow split between leaning slabs against a cave wall (rock-coloured, so
--                   it may sink into the rock): compact enough for the Warrens' passages
-- Builders copy Server.Map.Hides' pattern: `floor` is a CFrame on the ground whose -Z
-- (LookVector) is the way out, and the model names its own HideSound (client UI/Scares).
--
-- Hides.place finds that floor against the rock near a point and checks the whole thing fits:
-- the rock behind and beside it, the ceiling, the floor under every corner, other props, prompts
-- and chalk writing, water, and a clear way out in front. A spot that fails is skipped (and
-- reported), never forced: nothing clips into a wall, blocks a drift or floats.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Shared = require(ReplicatedStorage.Shared.Nights.Night2)
local Props = require(script.Parent.Props)

local Hides = {}

local C = Props.C
local R = Props.rand
local UP = Vector3.yAxis

export type Spot = Props.Locker

-- Builders ----------------------------------------------------------------------------------------

local function part(
	m: Model,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	return Props.part(m, {
		Size = size,
		CFrame = cf,
		Color = color,
		Material = material,
		CanCollide = collide ~= false,
	})
end

local function finish(
	m: Model,
	door: BasePart,
	action: string,
	object: string,
	inside: CFrame,
	exit: CFrame,
	eyeCF: CFrame,
	sound: string
): Spot
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 6
	prompt.RequiresLineOfSight = false
	prompt.Parent = door
	CollectionService:AddTag(m, Config.Tags.Locker)
	m:SetAttribute("Occupied", false)
	m:SetAttribute("HideSound", sound)
	m.PrimaryPart = door
	local eye = Instance.new("Attachment")
	eye.Name = "Eye"
	eye.Parent = door
	eye.WorldCFrame = eyeCF
	return { Model = m, Prompt = prompt, Inside = inside, Exit = exit, Eye = eye }
end

Hides.SIZE = {
	toolCrate = Vector3.new(4.4, 6.6, 3.4),
	brattice = Vector3.new(5.6, 7.8, 3.6),
	locker = Vector3.new(2.8, 7, 2.2),
	confessional = Vector3.new(4.4, 8.6, 3.6),
	cleft = Vector3.new(5, 7.6, 3.6),
}

-- An upended packing crate, 4.4 wide, 3.4 deep and 6.6 tall, its open side boarded over on -Z
-- with one board split at eye height. Stencilled; banded top and bottom.
function Hides.toolCrate(parent: Instance, floor: CFrame): Spot
	local m = Instance.new("Model")
	m.Name = "HideCrate"
	m.Parent = parent
	local s = Hides.SIZE.toolCrate
	local W, H, D = s.X, s.Y, s.Z
	local wood = Color3.fromRGB(92, 70, 46):Lerp(Color3.fromRGB(70, 56, 40), R())
	local dark = C.TimberDark
	local planks = Enum.Material.WoodPlanks
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	part(m, Vector3.new(W, 0.3, D), at(0, 0.15, 0), dark, Enum.Material.Wood) -- the crate's old side, now its floor
	part(m, Vector3.new(W, H - 0.3, 0.25), at(0, H / 2 + 0.15, D / 2 - 0.125), wood, planks) -- back
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(0.25, H - 0.3, D), at(sx * (W / 2 - 0.125), H / 2 + 0.15, 0), wood, planks)
	end
	part(m, Vector3.new(W, 0.25, D), at(0, H + 0.025, 0), wood, planks) -- top
	-- Bands round it (proud of the boards, touching them).
	for _, y in { 0.55, H - 0.4 } do
		part(m, Vector3.new(W + 0.12, 0.32, D + 0.12), at(0, y, 0), dark, Enum.Material.Wood, false)
	end
	-- The front: a lower board (the "door"), a split at eye level, an upper board.
	local door = part(m, Vector3.new(W - 0.5, 3.65, 0.2), at(0, 2.15, -D / 2 + 0.1), wood, planks)
	part(m, Vector3.new(W - 0.5, 1.9, 0.2), at(0, 5.5, -D / 2 + 0.1), wood, planks)
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(1.3, 0.6, 0.2), at(sx * 1.3, 4.25, -D / 2 + 0.1), wood, planks)
	end
	Props.label(door, if R() < 0.5 then "PICKS & SHOVELS" else "No. 9 TOOLS", {
		Font = Enum.Font.Arcade,
		TextColor3 = Color3.fromRGB(150, 40, 30),
		TextTransparency = 0.35,
	}).PixelsPerStud =
		20
	return finish(
		m,
		door,
		"Hide",
		"Tool crate",
		at(0, 3.05, 0.2),
		at(0, 3, -D / 2 - 2.4),
		at(0, 4.25, -D / 2 + 0.45),
		"N2Crate"
	)
end

-- A dead-end heading: a timber set with lagging boards behind and either side (the rock is never
-- flat enough to trust), and the ventilation brattice still nailed to the cap, hanging across the
-- front in two sheets. You stand behind the cloth and look out through the gap.
function Hides.brattice(parent: Instance, floor: CFrame): Spot
	local m = Instance.new("Model")
	m.Name = "HideBrattice"
	m.Parent = parent
	local s = Hides.SIZE.brattice
	local W, H, D = s.X, s.Y, s.Z
	local front = -D / 2 + 0.55
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	-- Lagging: boards behind and either side.
	for i = 0, 4 do
		local y = 0.8 + i * 1.45
		part(
			m,
			Vector3.new(W - 0.5, 1.4, 0.2),
			at(R(-0.1, 0.1), y, D / 2 - 0.1) * CFrame.Angles(0, 0, math.rad(R(-2, 2))),
			C.Timber:Lerp(C.TimberDark, R()),
			Enum.Material.WoodPlanks
		)
	end
	for _, sx in { -1, 1 } do
		part(
			m,
			Vector3.new(0.2, H - 0.8, D - 0.6),
			at(sx * (W / 2 - 0.55), (H - 0.8) / 2, 0.2),
			C.TimberDark:Lerp(C.Timber, R(0, 0.4)),
			Enum.Material.WoodPlanks
		)
	end
	-- The set: two posts, a cap that sags at one end.
	for _, sx in { -1, 1 } do
		part(
			m,
			Vector3.new(0.9, H - 0.9, 0.9),
			at(sx * (W / 2 - 0.45), (H - 0.9) / 2, front),
			C.Timber,
			Enum.Material.Wood
		)
	end
	part(
		m,
		Vector3.new(W + 1, 0.9, 0.9),
		at(0, H - 0.5, front) * CFrame.Angles(0, 0, math.rad(R(-3, 3))),
		C.TimberDark,
		Enum.Material.Wood
	)
	part(m, Vector3.new(W - 0.5, 0.25, D - 0.3), at(0, H - 0.95, 0.25), C.TimberDark, Enum.Material.WoodPlanks) -- roof boards
	-- The brattice: two sheets of tarred canvas from the cap to the floor, a gap between them.
	local cloth = Color3.fromRGB(96, 86, 62):Lerp(Color3.fromRGB(70, 64, 50), R())
	local door: BasePart? = nil
	for _, sx in { -1, 1 } do
		local sheet = part(
			m,
			Vector3.new((W - 1.8) / 2 - 0.05, H - 1.6, 0.08),
			at(sx * ((W - 1.8) / 4 + 0.04), (H - 1.6) / 2 + 0.55, front - 0.5)
				* CFrame.Angles(math.rad(R(-2, 2)), 0, math.rad(sx * R(0, 1.5))),
			cloth,
			Enum.Material.Fabric
		)
		door = door or sheet
	end
	-- Nailed to a batten under the cap.
	part(m, Vector3.new(W - 0.9, 0.3, 0.3), at(0, H - 1.05, front - 0.5), C.TimberWet, Enum.Material.Wood, false)
	return finish(
		m,
		door :: BasePart,
		"Hide",
		"Brattice cloth",
		at(0, 3.05, 0.35),
		at(0, 3, -D / 2 - 2.4),
		at(0, 4.45, front - 0.1),
		"Pickup"
	)
end

-- A tall tin locker, 2.8 wide, 2.2 deep and 7 tall, with vent slots at eye level.
function Hides.locker(parent: Instance, floor: CFrame): Spot
	local m = Instance.new("Model")
	m.Name = "HideLocker"
	m.Parent = parent
	local s = Hides.SIZE.locker
	local W, H, D = s.X, s.Y, s.Z
	local tin = Color3.fromRGB(70, 74, 70):Lerp(Color3.fromRGB(78, 70, 60), R())
	local dark = Color3.fromRGB(26, 26, 26)
	local metal = Enum.Material.CorrodedMetal
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	part(m, Vector3.new(W, H, 0.12), at(0, H / 2, D / 2 - 0.06), tin, metal)
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(0.12, H, D), at(sx * (W / 2 - 0.06), H / 2, 0), tin, metal)
	end
	part(m, Vector3.new(W, 0.12, D), at(0, H - 0.06, 0), tin, metal)
	part(m, Vector3.new(W, 0.3, D), at(0, 0.15, 0), dark, Enum.Material.Metal)
	local door = part(m, Vector3.new(W - 0.1, H - 0.4, 0.1), at(0, H / 2 + 0.05, -D / 2 + 0.05), tin, metal)
	for i = 0, 4 do
		part(
			m,
			Vector3.new(W - 0.9, 0.07, 0.06),
			at(0, 4.45 + i * 0.2, -D / 2 - 0.02),
			dark,
			Enum.Material.SmoothPlastic,
			false
		)
	end
	part(m, Vector3.new(0.12, 0.6, 0.1), at(W / 2 - 0.35, 3.4, -D / 2 - 0.04), C.Iron, Enum.Material.Metal, false)
	local plate = part(
		m,
		Vector3.new(1.1, 0.35, 0.04),
		at(0, 6.1, -D / 2 - 0.02),
		Color3.fromRGB(150, 140, 110),
		Enum.Material.Metal,
		false
	)
	Props.label(plate, "No. " .. math.floor(R(10, 99)), { Font = Enum.Font.Arcade, TextColor3 = dark })
	return finish(
		m,
		door,
		"Hide",
		"Miner's locker",
		at(0, 3.05, 0.05),
		at(0, 3.1, -D / 2 - 2.2),
		at(0, 4.85, -D / 2 + 0.3),
		"Locker"
	)
end

-- The chapel's confessional: a wooden booth with a moulded top, a door with a lattice window.
function Hides.confessional(parent: Instance, floor: CFrame): Spot
	local m = Instance.new("Model")
	m.Name = "HideConfessional"
	m.Parent = parent
	local s = Hides.SIZE.confessional
	local W, H, D = s.X, s.Y, s.Z
	local wood = Color3.fromRGB(70, 50, 34)
	local dark = Color3.fromRGB(44, 32, 24)
	local planks = Enum.Material.WoodPlanks
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	part(m, Vector3.new(W, 0.35, D), at(0, 0.175, 0), dark, Enum.Material.Wood)
	part(m, Vector3.new(W, H - 1.1, 0.3), at(0, (H - 1.1) / 2 + 0.35, D / 2 - 0.15), wood, planks)
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(0.3, H - 1.1, D), at(sx * (W / 2 - 0.15), (H - 1.1) / 2 + 0.35, 0), wood, planks)
	end
	part(m, Vector3.new(W + 0.5, 0.5, D + 0.5), at(0, H - 0.5, 0), dark, Enum.Material.Wood) -- cornice
	part(m, Vector3.new(W - 0.4, 0.5, D - 0.4), at(0, H - 0.0, 0), wood, Enum.Material.Wood)
	part(m, Vector3.new(W - 0.6, 0.9, 0.25), at(0, H - 1.2, -D / 2 + 0.125), wood, planks) -- over the door
	-- The door, its lattice window at eye height (thin slats with gaps).
	local door = part(m, Vector3.new(W - 0.6, 3.85, 0.2), at(0, 2.3, -D / 2 + 0.1), wood, planks)
	part(m, Vector3.new(W - 0.6, 1.25, 0.2), at(0, 6.32, -D / 2 + 0.1), wood, planks)
	for _, sx in { -1, 1 } do
		part(m, Vector3.new(0.6, 1.47, 0.2), at(sx * (W / 2 - 0.6), 4.96, -D / 2 + 0.1), wood, planks)
	end
	for i = 0, 4 do
		local x = -1.0 + i * 0.5
		part(m, Vector3.new(0.08, 1.47, 0.08), at(x, 4.96, -D / 2 + 0.1), dark, Enum.Material.Wood, false)
	end
	for i = 0, 2 do
		part(m, Vector3.new(2.2, 0.08, 0.08), at(0, 4.5 + i * 0.46, -D / 2 + 0.1), dark, Enum.Material.Wood, false)
	end
	part(m, Vector3.new(0.14, 0.35, 0.14), at(W / 2 - 0.75, 3.1, -D / 2 - 0.05), C.Iron, Enum.Material.Metal, false)
	return finish(
		m,
		door,
		"Hide",
		"Confessional",
		at(0, 3.1, 0.2),
		at(0, 3.1, -D / 2 - 2.4),
		at(0, 4.95, -D / 2 + 0.45),
		"DoorCreak"
	)
end

-- A narrow cleft: two slabs leaning in against the cave wall, a slab across their tops and one
-- behind, and a hanging slab half across the mouth (you look out under it). 5 wide, 3.6 deep.
function Hides.cleft(parent: Instance, floor: CFrame): Spot
	local m = Instance.new("Model")
	m.Name = "HideCleft"
	m.Parent = parent
	local s = Hides.SIZE.cleft
	local W, H, D = s.X, s.Y, s.Z
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	local function slab(size: Vector3, cf: CFrame): Part
		return part(m, size, cf, C.StoneDark:Lerp(C.Stone, R(0, 0.45)), Enum.Material.Slate)
	end
	for _, sx in { -1, 1 } do
		slab(
			Vector3.new(1.2, H, D),
			at(sx * (W / 2 - 0.6), H / 2 - 0.2, 0) * CFrame.Angles(0, math.rad(sx * R(2, 6)), math.rad(sx * R(3, 6)))
		)
	end
	slab(Vector3.new(W - 1.4, H, 1), at(0, H / 2 - 0.2, D / 2 - 0.5))
	slab(Vector3.new(W + 0.4, 1.1, D + 0.3), at(0, H - 0.3, 0.1) * CFrame.Angles(math.rad(-4), 0, math.rad(R(-4, 4))))
	local door = slab(Vector3.new(W - 1.2, 2.4, 0.7), at(0, H - 1.9, -D / 2 + 0.35) * CFrame.Angles(math.rad(6), 0, 0))
	-- A few stones fallen at its foot, touching the slabs.
	for _, sx in { -1, 1 } do
		local r = R(0.8, 1.3)
		slab(
			Vector3.new(r * 1.3, r * 0.8, r),
			at(sx * (W / 2 - 0.4), r * 0.3, -D / 2 - 0.2) * CFrame.Angles(0, R(0, 6), 0)
		).CanCollide =
			false
	end
	return finish(
		m,
		door,
		"Hide",
		"Cleft in the rock",
		at(0, 3.05, 0.1),
		at(0, 3, -D / 2 - 2.4),
		at(0, 4.3, -D / 2 + 0.4),
		"Pickup"
	)
end

-- Placement ---------------------------------------------------------------------------------------

export type Helpers = {
	L: (number, number, number) -> Vector3,
	floorAt: (number, number, boolean?) -> Vector3,
}

local COMPASS = {}
for i = 0, 7 do
	local a = i * math.pi / 4
	table.insert(COMPASS, Vector3.new(math.cos(a), 0, math.sin(a)))
end
local SLIDES = { 0, 2, -2, 4, -4, 6, -6, 8, -8, 10, -10 }

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zAxis
end

-- Distance along `dir` from `p` to the rock (math.huge: none within `len`).
local function reach(p: Vector3, dir: Vector3, len: number): number
	local hit = Props.cast(p, dir * len)
	return if hit then (hit.Position - p).Magnitude else math.huge
end

-- Is the 4-stud voxel around p (mostly) air? A sanity check that a point isn't inside the rock
-- (rays that start inside terrain don't see it).
local function airAt(p: Vector3): boolean
	local lo = Vector3.new(math.floor(p.X / 4) * 4, math.floor(p.Y / 4) * 4, math.floor(p.Z / 4) * 4)
	local ok, mats, occ = pcall(function()
		return workspace.Terrain:ReadVoxels(Region3.new(lo, lo + Vector3.new(4, 4, 4)), 4)
	end)
	if not ok or not mats then
		return true
	end
	local m = mats[1][1][1]
	return m == Enum.Material.Air or occ[1][1][1] < 0.4
end

-- Open floor: `p` is on the rock with real room above it. The voxel test alone fails anywhere
-- within a voxel of a wall (the boundary voxels are part rock), which is exactly where a hide
-- goes, so either test passing will do.
local function open(p: Vector3): boolean
	local c = Props.ceiling(p + UP * 0.4, 14)
	return (c ~= nil and c.Y - p.Y > 4.5) or airAt(p + UP * 3)
end

local function wet(p: Vector3): boolean
	for _, w in Shared.Layout.Water do
		if Vector2.new(p.X - w.Center.X, p.Z - w.Center.Z).Magnitude < w.Radius + 2 and p.Y < w.Top + 4 then
			return true
		end
	end
	return false
end

-- What's already built that a hide must keep clear of: prompts (a hide's E must never fight a
-- container's), chalk writing (never covered over) and the other hides.
-- `spots`: where this round's pickups, nests and the like may appear (never inside a hide).
export type Keep = { prompts: { Vector3 }, writing: { BasePart }, hides: { Vector3 }, spots: { Vector3 } }

local function keepClear(root: Instance, spots: { Vector3 }): Keep
	local k: Keep = { prompts = {}, writing = {}, hides = {}, spots = spots }
	for _, d in root:GetDescendants() do
		if d:IsA("ProximityPrompt") then
			local p = d.Parent
			if p and p:IsA("BasePart") then
				table.insert(k.prompts, p.Position)
			end
		elseif d:IsA("BasePart") and d.Name == "Writing" then
			table.insert(k.writing, d)
		end
	end
	return k
end

-- Why the last place() failed (for the build report): the furthest any of its slides got, not
-- just the last one tried (which was usually only "slid off the floor").
Hides.lastReason = ""
local RANK = {
	["no rock nearby"] = 0,
	["slide off the floor"] = 1,
	["no wall right behind it"] = 2,
	["a corner over nothing"] = 3,
	["floor too uneven"] = 4,
	["too low"] = 5,
	["rock in the sides"] = 6,
	["no floor out front"] = 7,
	["no head room out front"] = 8,
	["the way out is blocked"] = 9,
	["the way out is tight or wet"] = 10,
	["a prop in the way"] = 11,
	["a prop at the way out"] = 12,
	["too close to a prompt, a hide, a pickup spot or writing"] = 13,
}

-- Flat timber on the floor (rails, sleepers): a hide may stand over their ends.
local FLOOR_TRIM = { Rail = true, Sleeper = true }
local function blocking(hits: { BasePart }): BasePart?
	for _, b in hits do
		if not FLOOR_TRIM[b.Name] then
			return b
		end
	end
	return nil
end

local lastProp: string? = nil

-- A floor CFrame (LookVector = the way out) for a hide of `size` (X wide, Y tall, Z deep) backed
-- against the rock near local (x, z), or nil. `wall`: which way the rock is (else the nearest).
-- opts.rock: the hide is rock-coloured (it may sink into the rock above and behind it).
function Hides.place(
	h: Helpers,
	keep: Keep,
	x: number,
	z: number,
	size: Vector3,
	wall: Vector3?,
	opts: { [string]: any }?
): CFrame?
	local W, H, D = size.X, size.Y, size.Z
	local rocky = opts and opts.rock
	local reason = "nothing fits"
	local best = -1
	lastProp = nil
	local function fail(why: string)
		local r = RANK[why] or 0
		if r >= best then
			best, reason = r, why
		end
	end
	-- Find the wall. A spot picked too close to it starts inside the rock's rounded edge, where
	-- rays see nothing: step away from the wall (or about, without one) until it's open floor.
	local base0 = h.floorAt(x, z)
	local starts = { base0 }
	local away = if wall then { -flat(wall) } else COMPASS
	for _, k in { 2, 4, 6 } do
		for _, d in away do
			table.insert(starts, base0 + d * k)
		end
	end
	local start, into = base0, nil :: Vector3?
	for _, s0 in starts do
		local f = Props.floor(s0 + UP * 2, 4)
		if f and open(f) then
			local nearest = math.huge
			for _, d in if wall then { flat(wall) } else COMPASS do
				local r = reach(f + UP * 2.5, d, 40)
				if r < nearest then
					nearest, into = r, d
				end
			end
			if into then
				start = f
				break
			end
		end
	end
	if not into then
		Hides.lastReason = "no rock nearby"
		return nil
	end
	local inDir = into :: Vector3
	local out = -inDir
	local along = Vector3.new(-inDir.Z, 0, inDir.X)
	for _, k in SLIDES do
		local g = Props.floor(start + along * k + UP * 2, 4)
		if not g or not open(g) then
			fail("slide off the floor")
			continue
		end
		-- The innermost rock behind the back face, across its width and up its height (the walls
		-- bulge: the shaft's knocked climbers off its ladder). The top row sits right under the
		-- roof, where the rock rounds over into the ceiling: it may come a little closer than the
		-- wall below (the top of the back rides into that curve) without pushing the hide out.
		local dmin, dmax = math.huge, 0
		for _, lx in { -W / 2 + 0.25, 0, W / 2 - 0.25 } do
			for _, hy in { 1, 2.6, H * 0.6 } do
				local d = reach(g + along * lx + UP * hy, inDir, 30)
				dmin = math.min(dmin, d)
				dmax = math.max(dmax, d)
			end
		end
		for _, lx in { -W / 2 + 0.25, 0, W / 2 - 0.25 } do
			local d = reach(g + along * lx + UP * (H - 0.2), inDir, 30)
			dmin = math.min(dmin, d + 1.2)
		end
		-- Rock right across the back (not a passage mouth or a gap it would stand in front of).
		if dmin == math.huge or dmax > dmin + (if rocky then 4 else 2.6) then
			fail("no wall right behind it")
			continue
		end
		local centre = g + inDir * (dmin - 0.15 - D / 2)
		-- The floor under it: the front corners level, the back free to ride the foot of the wall.
		local ys = {}
		local ok = true
		for _, c in
			{
				{ -W / 2 + 0.2, -D / 2 + 0.2 },
				{ W / 2 - 0.2, -D / 2 + 0.2 },
				{ 0, 0 },
				{ -W / 2 + 0.2, D / 2 - 0.2 },
				{ W / 2 - 0.2, D / 2 - 0.2 },
			}
		do
			local f = Props.floor(centre + along * c[1] + out * -c[2] + UP * 3, 4)
			if not f then
				ok = false
				break
			end
			table.insert(ys, f.Y)
		end
		if not ok then
			fail("a corner over nothing")
			continue
		end
		local base = math.min(ys[1], ys[2], ys[3])
		if math.abs(ys[1] - ys[2]) > 1 or ys[3] - base > 1.2 or math.max(ys[4], ys[5]) - base > 2.6 then
			fail("floor too uneven")
			continue
		end
		local floorPt = Vector3.new(centre.X, base - 0.15, centre.Z)
		-- Head room, and the rock either side.
		local ceil = Props.ceiling(floorPt + UP * 1.5, 40)
		if not ceil or ceil.Y - floorPt.Y < (if rocky then H - 2.5 else H + 0.1) then
			fail("too low")
			continue
		end
		local sides = true
		for _, hy in { 1, 3, 5 } do
			for _, sx in { -1, 1 } do
				if reach(floorPt + UP * hy, along * sx, W) < W / 2 - (if rocky then 1.2 else 0.35) then
					sides = false
				end
			end
		end
		if not sides then
			fail("rock in the sides")
			continue
		end
		-- The way out: open floor in front, room to stand, the inside reachable from it, and the
		-- drift still passable past the hide.
		local exitAt = floorPt + out * ((opts and opts.exit) or (D / 2 + 2.4))
		local ef = Props.floor(exitAt + UP * 3, 4)
		if not ef or math.abs(ef.Y - base) > 1.5 or not open(ef) then
			fail("no floor out front")
			continue
		end
		local eceil = Props.ceiling(ef + UP * 1, 30)
		if not eceil or eceil.Y - ef.Y < 6.5 then
			fail("no head room out front")
			continue
		end
		if
			reach(ef + UP * 3, inDir, D / 2 + 2.4) < 2.2
			or reach(floorPt + out * (D / 2) + UP * 3, out, 6) < 5.5
			or reach(floorPt + out * (D / 2) + UP * 1.2, out, 6) < 5.5
		then
			fail("the way out is blocked")
			continue
		end
		local clear = true
		for _, hy in { 1.5, 4.5 } do
			for _, sx in { -1, 1 } do
				if reach(ef + UP * hy, along * sx, 2) < 1.2 then
					clear = false
				end
			end
		end
		if not clear or wet(floorPt) or wet(ef) then
			fail("the way out is tight or wet")
			continue
		end
		-- Other props, prompts, writing, hides.
		local look = CFrame.lookAt(floorPt + UP * (H / 2 + 0.2), floorPt + UP * (H / 2 + 0.2) + out)
		overlap.FilterDescendantsInstances = { workspace.Terrain }
		overlap.RespectCanCollide = false
		local inWay = blocking(workspace:GetPartBoundsInBox(look, Vector3.new(W + 0.6, H - 0.2, D + 0.6), overlap))
		if inWay then
			fail("a prop in the way")
			lastProp = inWay.Name
			continue
		end
		overlap.RespectCanCollide = true
		if blocking(workspace:GetPartBoundsInBox(CFrame.new(ef + UP * 3), Vector3.new(2.6, 5, 2.6), overlap)) then
			fail("a prop at the way out")
			continue
		end
		local mid = floorPt + UP * (H / 2)
		local near = false
		for _, p in keep.prompts do
			if (p - mid).Magnitude < 5.5 then
				near = true
				break
			end
		end
		for _, p in keep.hides do
			if (p - floorPt).Magnitude < 7 then
				near = true
				break
			end
		end
		for _, p in keep.spots do
			local d = p - mid
			if Vector3.new(d.X, 0, d.Z).Magnitude < math.max(W, D) / 2 + 2.5 and math.abs(d.Y) < H then
				near = true
				break
			end
		end
		for _, w in keep.writing do
			local d = w.Position - mid
			if Vector3.new(d.X, 0, d.Z).Magnitude < W / 2 + D + 1 and math.abs(d.Y) < H / 2 + 1 then
				near = true
				break
			end
		end
		if near then
			fail("too close to a prompt, a hide, a pickup spot or writing")
			continue
		end
		Hides.lastReason = ""
		return CFrame.lookAt(floorPt, floorPt + out)
	end
	Hides.lastReason = if reason == "a prop in the way" and lastProp then reason .. " (" .. lastProp .. ")" else reason
	return nil
end

-- The spots ----------------------------------------------------------------------------------------
-- Each entry is one hide: its builder and a few places to try (local x, z, and which way the
-- rock is: nil = the nearest wall), the first that fits wins. Several per area, so that wherever
-- you're caught there's one within a short sprint, and never two side by side. Map.luau's older
-- ones stay where they were (Props.cartHide and friends).
type Try = { x: number, z: number, wall: Vector3? }
type Want = { kind: string, area: string, at: { Try } }
local N, S, E, Wd = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1), Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
local function t(x: number, z: number, wall: Vector3?): Try
	return { x = x, z = z, wall = wall }
end
-- Tries sit a voxel or so in from the carved edge (the rock's rounded surface stands ~2 studs
-- inside it: a try right at the edge starts in the rock), with the wall given where it matters.
local WANT: { Want } = {
	-- Cage Landing (the spawn) and the main drift, west to east
	{ kind = "toolCrate", area = "Landing", at = { t(-240, 10, Wd), t(-238, 14, S), t(-236, -14, N) } },
	{ kind = "locker", area = "Landing", at = { t(-202, -14, N), t(-200, 14, S) } },
	{
		kind = "brattice",
		area = "Main drift",
		at = { t(-188, -2, N), t(-186, 1, S), t(-164, -1, N), t(-160, 1, S) },
	},
	{ kind = "toolCrate", area = "Main drift", at = { t(-76, 6, S), t(-92, 4, N), t(-70, 4, N), t(-104, 6, S) } },
	{ kind = "brattice", area = "Main drift", at = { t(-46, 2.6, N), t(-36, 1, S), t(-52, 3.4, S), t(-30, 0, N) } },
	{ kind = "toolCrate", area = "Main drift", at = { t(8, 0, S), t(18, -2, N), t(24, 0, S) } },
	-- The Warrens: bends, dead ends and the miner's chamber (never in the passages themselves)
	{ kind = "cleft", area = "Warrens", at = { t(-164, -30), t(-138, -46), t(-162, -28), t(-140, -44) } },
	{ kind = "cleft", area = "Warrens", at = { t(-122, -146), t(-84, -142), t(-120, -144), t(-86, -140) } },
	{ kind = "cleft", area = "Warrens", at = { t(-84, -58), t(-112, -72), t(-86, -60), t(-150, -80) } },
	{ kind = "cleft", area = "Warrens", at = { t(-66, -92), t(-92, -112), t(-68, -94), t(-124, -104) } },
	{ kind = "cleft", area = "Warrens", at = { t(-58, -150), t(-50, -162), t(-54, -156) } },
	-- The Teeth, round its walls
	{ kind = "cleft", area = "Teeth", at = { t(-16, 72), t(-24, 64) } },
	{ kind = "collapse", area = "Teeth", at = { t(-60, 152), t(-70, 150) } },
	{ kind = "cleft", area = "Teeth", at = { t(-14, 130), t(-24, 142) } },
	{ kind = "cleft", area = "Teeth", at = { t(-106, 70), t(-100, 84) } },
	-- The Black Pool's dry shore and the passage up to the junction
	{ kind = "cleft", area = "Pool", at = { t(96, 138, S), t(104, 116) } },
	{ kind = "cleft", area = "Pool", at = { t(88, 68, E), t(70, 66) } },
	-- Junction, the foreman's office
	{ kind = "toolCrate", area = "Junction", at = { t(62, 12, S), t(62, -14, N), t(90, -16, N) } },
	{
		kind = "locker",
		area = "Office",
		at = { t(-29, -34, Wd), t(-15, -34, E), t(-29, -42, Wd), t(-15, -38, E) },
	},
	-- The miners' camp
	{ kind = "locker", area = "Camp", at = { t(-160, 94, E), t(-170, 104, S) } },
	-- The chapel
	{
		kind = "confessional",
		area = "Chapel",
		at = { t(164, 117, N), t(158, 117, N), t(166, 135, E), t(154, 135, Wd) },
	},
	-- The grotto's side chambers
	{ kind = "cleft", area = "Grotto", at = { t(138, -52), t(134, -58) } },
	{ kind = "cleft", area = "Grotto", at = { t(108, -82), t(112, -76), t(110, -78), t(114, -80) } },
	-- The shaft drift (either side of the cart and the cave-in), the shaft, the yard
	{ kind = "toolCrate", area = "Shaft drift", at = { t(101, -4.5, N), t(117, 0.5, S), t(99, 0.5, S) } },
	{ kind = "brattice", area = "Shaft drift", at = { t(166, -4.5, N), t(172, 0.5, S), t(158, 0.5, S) } },
	{ kind = "collapse", area = "Shaft chamber", at = { t(186, 10), t(206, 10) } },
	{ kind = "locker", area = "Yard", at = { t(214, 15, S), t(250, -6, E) } },
}

local BUILD: { [string]: (Instance, CFrame) -> Spot } = {
	toolCrate = Hides.toolCrate,
	brattice = Hides.brattice,
	locker = Hides.locker,
	confessional = Hides.confessional,
	cleft = Hides.cleft,
}
local ROCKY = { cleft = true }
-- Props.collapseHide (Map.luau's kind): timbers across a niche, centred on its floor point and
-- opening toward `out`; its footprint runs from about -2.1 (the timbers) to +2.9 behind it.
local COLLAPSE = { size = Vector3.new(7.4, 7.5, 5), shift = 0.4, exit = 4.2 }

-- Build every hide in WANT that fits. `existing` are the hides Map.luau already placed and
-- `spots` where pickups may appear (both kept clear of). Returns the new hides, and a report line
-- for each one that didn't fit anywhere.
function Hides.build(
	h: Helpers,
	parent: Instance,
	root: Instance,
	existing: { Spot },
	spots: { Vector3 }
): ({ Spot }, { string })
	local keep = keepClear(root, spots)
	for _, e in existing do
		table.insert(keep.hides, e.Inside.Position - Vector3.new(0, 3, 0))
	end
	local made: { Spot } = {}
	local skipped: { string } = {}
	for _, w in WANT do
		local ok, err = pcall(function()
			local builder = BUILD[w.kind]
			local size = if builder then Hides.SIZE[w.kind] else COLLAPSE.size
			local opts = {
				rock = ROCKY[w.kind] == true,
				exit = if builder then nil else COLLAPSE.exit + COLLAPSE.shift,
			}
			local floor: CFrame? = nil
			local why = {}
			for _, try in w.at do
				floor = Hides.place(h, keep, try.x, try.z, size, try.wall, opts)
				if floor then
					break
				end
				table.insert(why, string.format("(%d, %d) %s", try.x, try.z, Hides.lastReason))
			end
			if not floor then
				table.insert(skipped, w.area .. " " .. w.kind .. ": " .. table.concat(why, "; "))
				return
			end
			local f = floor :: CFrame
			local spot: Spot
			if builder then
				spot = builder(parent, f)
			else
				-- Its own floor point sits a little toward the way out from the footprint's middle.
				spot = Props.collapseHide(parent, f.Position + f.LookVector * COLLAPSE.shift, f.LookVector)
			end
			spot.Model:SetAttribute("Area", w.area)
			table.insert(made, spot)
			table.insert(keep.hides, f.Position)
			for _, d in spot.Model:GetDescendants() do
				if d:IsA("ProximityPrompt") and d.Parent and d.Parent:IsA("BasePart") then
					table.insert(keep.prompts, (d.Parent :: BasePart).Position)
				end
			end
		end)
		if not ok then
			table.insert(skipped, w.area .. " " .. w.kind .. ": error " .. tostring(err))
		end
	end
	return made, skipped
end

return Hides
