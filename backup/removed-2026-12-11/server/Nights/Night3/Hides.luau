-- ModuleScript → Server.Nights.Night3.Hides
-- More places to hide on Blackwick Isle, the same kind as the school's lockers
-- (Survivors.registerLockers: { Model, Prompt, Inside, Exit, Eye }), on top of the robe heaps,
-- upright coffins, penitent's booths, wardrobes and cupboards the map pieces always built. A hide
-- only keeps you safe if the Unlit didn't watch you go in (Survivors and Monster handle that), so
-- every part of the night has somewhere within a short sprint to break off a chase:
--   • alcove     a shrouded burial alcove built out from a wall, a slit between its curtains
--   • coffin     a lying sarcophagus, its lid shoved half off: you climb in under it
--   • wardrobe   the Choir's robe press, one door hanging a finger's width open
--   • reeds      a reed bed on the beach (or, inland, a thicket of ferns and elephant ears)
--   • skiff      an upturned rowboat under a tarp, propped on two stones
--   • hollow     a dead tree, hollow to the roots, split open at the foot
--   • outhouse   Server.Map.Hides' plank privy (built there; this only registers it): you bolt it
--   • shed       Server.Map.Hides' tool shed (the same): you bar its doors behind you
-- Builders copy Server.Map.Hides' pattern: `floor` is a CFrame on the ground whose -Z
-- (LookVector) is the way out, and the model names its own HideSound (client UI/Scares).
--
-- The basement's and the temple's hides go where Crypt and Temple put them (known walls). Out on
-- the island, Hides.island looks for a free patch near each landmark after the jungle has grown:
-- open ground (no trunk, rock, bush, building or totem in the footprint, no candle circle, off the
-- paths), level enough, and a clear way out toward the landmark. A want that finds nothing is
-- skipped and reported, never forced (nothing floats, nothing clips). Its own Random: the jungle's
-- layout (Island's seeded rng) is untouched.

local CollectionService = game:GetService("CollectionService")

local MapHides = require(script.Parent.Parent.Parent.Map.Hides)
local Kit = require(script.Parent.Kit)
local Wards = require(script.Parent.Wards)

local Hides = {}

local C = Kit.C
local M = Enum.Material
local rng = Random.new(5150)

export type Spot = { Model: Model, Prompt: ProximityPrompt, Inside: CFrame, Exit: CFrame, Eye: Attachment }

-- Every hide built here (debug "hides"): { kind, area, floor }.
Hides.list = {} :: { { kind: string, area: string, floor: CFrame } }
-- Island wants that found nowhere to stand (build report).
Hides.skipped = {} :: { string }

local function record(kind: string, area: string, floor: CFrame, list: { any }): Spot
	table.insert(Hides.list, { kind = kind, area = area, floor = floor })
	return list[#list]
end

local function anchorPart(m: Model, cf: CFrame): Part
	return Kit.part(m, Vector3.new(0.6, 0.6, 0.6), cf, Color3.new(), M.SmoothPlastic, {
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Name = "HidePrompt",
	})
end

-- A plate from local point a to local point b (its depth runs along a→b), `w` wide along X.
local function plate(
	m: Model,
	floor: CFrame,
	a: Vector3,
	b: Vector3,
	w: number,
	thick: number,
	color: Color3,
	mat: Enum.Material,
	props: { [string]: any }?
): Part
	local mid = (a + b) / 2
	local cf = floor * CFrame.lookAt(mid, b)
	return Kit.part(m, Vector3.new(w, thick, (b - a).Magnitude + 0.15), cf, color, mat, props)
end

-- Builders ----------------------------------------------------------------------------------------

-- A burial alcove built out from a wall (its back flush on the wall at local z = +1.5): stone
-- piers, a lintel with a skull, a step with dead candles, and a shroud hung across in two
-- pieces with a slit between them at eye height.
function Hides.alcove(parent: Instance, floor: CFrame, list: { any }, area: string, stone: Color3?): Spot
	local m = Instance.new("Model")
	m.Name = "ShroudedAlcove"
	local s = stone or C.CryptStone
	local dark = s:Lerp(Color3.new(), 0.3)
	local W, D, H = 5.2, 3, 8
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	Kit.part(m, Vector3.new(W, H, 0.6), at(0, H / 2, D / 2 - 0.3), dark, M.Slate)
	for _, sx in { -1, 1 } do
		Kit.part(m, Vector3.new(0.8, H, D), at(sx * (W / 2 - 0.4), H / 2, 0), s, M.Slate)
	end
	Kit.part(m, Vector3.new(W + 0.4, 1, D + 0.2), at(0, H - 0.5, -0.1), s, M.Slate)
	Kit.part(m, Vector3.new(W - 1.6, 0.3, D - 0.6), at(0, 0.15, 0.3), dark, M.Slate)
	-- A skull set into the lintel, staring out.
	Kit.skull(m, at(0, H - 0.5, -D / 2 - 0.2), 0.85)
	-- The shroud: the lower piece is the "door"; the slit is what you see out of.
	local cw = W - 1.6
	local cloth = Color3.fromRGB(128, 116, 92)
	local lower = Kit.part(
		m,
		Vector3.new(cw, 4.6, 0.12),
		at(0, 2.75, -D / 2 + 0.2),
		cloth,
		M.Fabric,
		{ CanCollide = false, Name = "Shroud" }
	)
	Kit.part(
		m,
		Vector3.new(cw, 1.55, 0.12),
		at(0, 6.225, -D / 2 + 0.2),
		cloth:Lerp(Color3.new(), 0.12),
		M.Fabric,
		{ CanCollide = false }
	)
	Kit.limb(
		m,
		at(-cw / 2, 5.25, -D / 2 + 0.32).Position,
		at(cw / 2, 5.25, -D / 2 + 0.32).Position,
		0.1,
		C.Iron,
		M.Metal,
		{ CanCollide = false, CanQuery = false, CastShadow = false }
	)
	-- Old stains down the cloth, and two dead candles on the step.
	Kit.deco(m, Vector3.new(1.1, 1.8, 0.04), at(0.6, 2.2, -D / 2 + 0.13), C.Blood, M.SmoothPlastic)
	Kit.deco(m, Vector3.new(0.5, 1.1, 0.04), at(-0.9, 1.4, -D / 2 + 0.13), C.Blood, M.SmoothPlastic)
	for _, x in { -1.25, 1.2 } do
		Kit.candle(m, at(x, 0.3, 1.0), 0.35 + rng:NextNumber() * 0.4, false)
	end
	Kit.hideSpot(
		m,
		lower,
		"Hide",
		"Shrouded Alcove",
		at(0, 3.1, 0.25),
		at(0, 3.1, -D / 2 - 2.3),
		at(0, 5.25, -D / 2 + 0.45),
		list,
		"Pickup"
	)
	m.PrimaryPart = lower
	m.Parent = parent
	return record("alcove", area, floor, list)
end

-- A lying stone coffin (long axis along local X), its lid shoved over toward +Z so there's a
-- gap along the -Z side: you climb in, and look out over the rim.
function Hides.coffin(parent: Instance, floor: CFrame, list: { any }, area: string): Spot
	local m = Instance.new("Model")
	m.Name = "OpenSarcophagus"
	local stone = C.CryptStone:Lerp(C.Bone, 0.12)
	local L, Wd, Hh = 7.4, 3, 2.8
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	Kit.part(m, Vector3.new(L + 0.5, 0.4, Wd + 0.5), at(0, 0.2, 0), stone:Lerp(Color3.new(), 0.15), M.Limestone)
	local front
	for _, sz in { -1, 1 } do
		local p = Kit.part(
			m,
			Vector3.new(L, Hh - 0.4, 0.4),
			at(0, 0.4 + (Hh - 0.4) / 2, sz * (Wd / 2 - 0.2)),
			stone,
			M.Limestone
		)
		if sz < 0 then
			front = p
		end
	end
	for _, sx in { -1, 1 } do
		Kit.part(
			m,
			Vector3.new(0.4, Hh - 0.4, Wd - 0.8),
			at(sx * (L / 2 - 0.2), 0.4 + (Hh - 0.4) / 2, 0),
			stone,
			M.Limestone
		)
	end
	-- The lid, resting on the rims, shoved over the far side; a worn effigy on it.
	local lid = Kit.part(
		m,
		Vector3.new(L + 0.1, 0.5, Wd + 0.1),
		at(0.25, Hh + 0.25, 0.95) * CFrame.Angles(0, 0.05, 0),
		stone:Lerp(Color3.new(), 0.08),
		M.Limestone
	)
	lid.Name = "Lid"
	Kit.deco(
		m,
		Vector3.new(4.2, 0.45, 1.2),
		lid.CFrame * CFrame.new(0.4, 0.45, 0),
		stone:Lerp(C.Bone, 0.2),
		M.Limestone
	)
	Kit.deco(
		m,
		Vector3.new(0.9, 0.7, 0.9),
		lid.CFrame * CFrame.new(-2.3, 0.55, 0),
		stone:Lerp(C.Bone, 0.2),
		M.Limestone
	).Shape =
		Enum.PartType.Ball
	-- A dark streak where something leaked out under the lid, long ago.
	Kit.deco(m, Vector3.new(0.6, 1.4, 0.04), at(-1.4, 1.5, -Wd / 2 - 0.02), C.Blood, M.SmoothPlastic)
	Kit.hideSpot(
		m,
		front :: BasePart,
		"Hide",
		"Sarcophagus",
		at(0, -3.2, 0),
		at(0, 3.1, -Wd / 2 - 2.4),
		at(0.3, Hh + 0.12, -Wd / 2 + 0.25),
		list,
		"N3StoneScrape"
	)
	m.PrimaryPart = lid
	m.Parent = parent
	return record("coffin", area, floor, list)
end

-- The Choir's robe press: a tall dark wardrobe, robes on a rail, the right door hanging a
-- finger's width open (that slit is what you see out of).
function Hides.wardrobe(parent: Instance, floor: CFrame, list: { any }, area: string, object: string?): Spot
	local m = Instance.new("Model")
	m.Name = "RobePress"
	local wood, face = C.WoodDark, C.Wood
	local W, D, H = 4.2, 2.6, 8.2
	local function at(x: number, y: number, z: number): CFrame
		return floor * CFrame.new(x, y, z)
	end
	Kit.part(m, Vector3.new(W, H, 0.3), at(0, H / 2, D / 2 - 0.15), wood, M.Wood)
	for _, sx in { -1, 1 } do
		Kit.part(m, Vector3.new(0.3, H, D), at(sx * (W / 2 - 0.15), H / 2, 0), wood, M.Wood)
	end
	Kit.part(m, Vector3.new(W + 0.2, 0.4, D + 0.2), at(0, 0.2, 0), wood:Lerp(Color3.new(), 0.2), M.Wood)
	Kit.part(m, Vector3.new(W + 0.5, 0.45, D + 0.4), at(0, H + 0.2, -0.05), wood, M.Wood)
	Kit.limb(
		m,
		at(-W / 2 + 0.3, H - 1.3, 0.25).Position,
		at(W / 2 - 0.3, H - 1.3, 0.25).Position,
		0.14,
		C.Iron,
		M.Metal,
		{ CanCollide = false, CanQuery = false }
	)
	for _, x in { 0.35, 0.9, 1.45 } do
		Kit.deco(
			m,
			Vector3.new(0.3, 5.2, 1.7),
			at(x, H - 1.3 - 2.55, 0.25) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0),
			if rng:NextNumber() < 0.6 then C.Robe else C.RobeDark,
			M.Fabric
		)
	end
	local doorH = H - 0.9
	local door = Kit.part(
		m,
		Vector3.new(W / 2 - 0.2, doorH, 0.16),
		at(-W / 4 + 0.05, 0.4 + doorH / 2, -D / 2 + 0.08),
		face,
		M.Wood,
		{ Name = "Door" }
	)
	-- The other door, ajar on its hinge (the right side's inner face).
	local ajar = at(W / 2 - 0.3, 0.4 + doorH / 2, -D / 2 + 0.08)
		* CFrame.Angles(0, math.rad(-14), 0)
		* CFrame.new(-(W / 2 - 0.2) / 2, 0, 0)
	Kit.part(m, Vector3.new(W / 2 - 0.2, doorH, 0.16), ajar, face, M.Wood)
	for _, cf in { door.CFrame * CFrame.new(0.75, 0, -0.12), ajar * CFrame.new(-0.75, 0, -0.12) } do
		Kit.deco(m, Vector3.new(0.12, 0.6, 0.12), cf, C.Iron, M.Metal)
	end
	Kit.part(m, Vector3.new(W, 0.55, 0.2), at(0, H - 0.22, -D / 2 + 0.1), wood, M.Wood) -- header over the doors
	-- A carved candle over the doors, the Choir's mark.
	Kit.deco(m, Vector3.new(0.4, 0.45, 0.06), at(0, H - 0.22, -D / 2 - 0.03), C.WaxRed, M.SmoothPlastic)
	Kit.hideSpot(
		m,
		door,
		"Hide",
		object or "Robe Press",
		at(-0.55, 3.1, 0.15),
		at(0, 3.1, -D / 2 - 2.4),
		-- (In the slit between the closed door's edge and the ajar one's: nothing in front of it.)
		at(-0.03, 5.4, -D / 2 - 0.15),
		list,
		"DoorCreak"
	)
	m.PrimaryPart = door
	m.Parent = parent
	return record("wardrobe", area, floor, list)
end

-- A reed bed on the beach (`jungle`: a thicket of ferns and elephant ears instead), on a low
-- mound sunk well into the ground. A parting in front is the way in; you lie in the mud under
-- it (the camera peeks out between the stems).
function Hides.reeds(parent: Instance, floor: CFrame, list: { any }, area: string, jungle: boolean?): Spot
	local m = Instance.new("Model")
	m.Name = if jungle then "Thicket" else "ReedBed"
	local mud = if jungle then Color3.fromRGB(46, 40, 30) else Color3.fromRGB(72, 64, 48)
	Kit.disc(
		m,
		(floor * CFrame.new(0, -0.75, 0)).Position,
		6.6,
		1.8,
		mud,
		M.Mud,
		{ CanCollide = false, CanQuery = false, CastShadow = false }
	)
	local FRONT = -math.pi / 2 -- local -Z
	local function frontness(a: number): number
		return math.abs((a - FRONT + math.pi) % (2 * math.pi) - math.pi)
	end
	if jungle then
		local leaves = {
			Color3.fromRGB(26, 44, 28),
			Color3.fromRGB(20, 36, 24),
			Color3.fromRGB(32, 46, 26),
			Color3.fromRGB(24, 40, 32),
		}
		for i = 1, 22 do
			local a = rng:NextNumber() * math.pi * 2
			if frontness(a) < 0.6 then
				a += if rng:NextNumber() < 0.5 then 1 else -1
			end
			local r = 0.6 + rng:NextNumber() * 2.2
			local broad = i % 3 == 0
			local len = if broad then 4.5 + rng:NextNumber() * 2 else 4 + rng:NextNumber() * 3
			local base = floor * CFrame.new(math.cos(a) * r, 0.05, math.sin(a) * r)
			-- Rising steeply and leaning outward (a frond's base sits on the mound).
			local cf = base
				* CFrame.Angles(0, -a - math.pi / 2, 0)
				* CFrame.Angles(math.rad(58 + rng:NextNumber() * 22), 0, 0)
				* CFrame.new(0, 0, -len / 2)
			Kit.deco(
				m,
				Vector3.new(if broad then 2.4 else 0.9, 0.08, len),
				cf,
				leaves[rng:NextInteger(1, #leaves)],
				if broad then M.Grass else M.LeafyGrass
			)
		end
	else
		local stem = Color3.fromRGB(118, 110, 76)
		local head = Color3.fromRGB(70, 50, 34)
		for _ = 1, 34 do
			local a = rng:NextNumber() * math.pi * 2
			local r = 0.7 + rng:NextNumber() * 2.3
			if frontness(a) < 0.55 then
				r = 2.6 + rng:NextNumber() * 0.4 -- the parting: only the outer stems in front
			end
			local h = 4.8 + rng:NextNumber() * 3
			local base = floor
				* CFrame.new(math.cos(a) * r, -0.4, math.sin(a) * r)
				* CFrame.Angles(rng:NextNumber(-0.16, 0.16), 0, rng:NextNumber(-0.16, 0.16))
			Kit.deco(
				m,
				Vector3.new(0.16, h, 0.16),
				base * CFrame.new(0, h / 2, 0),
				stem:Lerp(C.Sand, rng:NextNumber() * 0.4),
				M.Grass
			)
			if rng:NextNumber() < 0.55 then
				Kit.deco(m, Vector3.new(0.34, 0.9, 0.34), base * CFrame.new(0, h - 0.35, 0), head, M.Fabric)
			end
		end
	end
	local hollow = anchorPart(m, floor * CFrame.new(0, 2.2, -1.2))
	Kit.hideSpot(
		m,
		hollow,
		"Hide",
		if jungle then "Undergrowth" else "Reeds",
		floor * CFrame.new(0, -3.2, 0),
		floor * CFrame.new(0, 3, -4.4),
		floor * CFrame.new(0, 1.8, -0.7),
		list,
		"Pickup"
	)
	m.PrimaryPart = hollow
	-- (Minions lose sight of you in it, as in any bush.)
	CollectionService:AddTag(m, "Concealment")
	m:SetAttribute("Radius", 3.4)
	m.Parent = parent
	return record(if jungle then "thicket" else "reeds", area, floor, list)
end

-- An upturned rowboat (long axis along local X) with a tarp over it, its -Z gunwale propped on
-- two stones: you crawl under, and look out through the gap.
function Hides.skiff(parent: Instance, floor: CFrame, list: { any }, area: string): Spot
	local m = Instance.new("Model")
	m.Name = "UpturnedSkiff"
	local paint = Color3.fromRGB(54, 70, 68):Lerp(Color3.fromRGB(80, 60, 50), rng:NextNumber() * 0.5)
	local wood = Color3.fromRGB(86, 70, 52)
	local L = 8.4
	local keelTop = Vector3.new(0, 2.4, 0)
	local backEdge = Vector3.new(0, -0.05, 1.95)
	local frontEdge = Vector3.new(0, 1.0, -1.95)
	plate(m, floor, keelTop, backEdge, L, 0.25, paint, M.WoodPlanks)
	local front = plate(m, floor, keelTop, frontEdge, L, 0.25, paint, M.WoodPlanks)
	Kit.part(m, Vector3.new(L + 0.4, 0.3, 0.5), floor * CFrame.new(0, 2.5, 0), wood, M.Wood)
	Kit.part(m, Vector3.new(L, 0.3, 0.35), floor * CFrame.new(0, 0.12, 1.95), wood, M.Wood)
	Kit.part(m, Vector3.new(L, 0.3, 0.35), floor * CFrame.new(0, 1.0, -1.95), wood, M.Wood)
	-- The stones it's propped on.
	for _, sx in { -1, 1 } do
		Kit.part(
			m,
			Vector3.new(1.3, 1.25, 1.1),
			floor * CFrame.new(sx * (L / 2 - 0.8), 0.25, -1.95) * CFrame.Angles(0.15, rng:NextNumber() * 6, 0.1),
			Color3.fromRGB(78, 76, 72),
			M.Slate
		)
	end
	-- A tarp over the back half and down the +X end, weighted at the bottom with a rock.
	local tarp = Color3.fromRGB(64, 72, 58)
	plate(
		m,
		floor,
		keelTop + Vector3.new(1.2, 0.18, 0),
		backEdge + Vector3.new(1.2, 0.12, 0),
		L * 0.72,
		0.08,
		tarp,
		M.Fabric,
		{ CanCollide = false }
	)
	Kit.part(m, Vector3.new(0.08, 2.35, 3.6), floor * CFrame.new(L / 2 + 0.12, 1.15, 0.1), tarp, M.Fabric, {
		CanCollide = false,
	})
	Kit.part(
		m,
		Vector3.new(0.9, 0.7, 0.9),
		floor * CFrame.new(L / 2 + 0.6, 0.2, 1.3),
		Color3.fromRGB(70, 68, 64),
		M.Slate
	)
	-- An oar leaning on the far end.
	Kit.limb(
		m,
		(floor * CFrame.new(-L / 2 - 1.4, -0.2, 1.2)).Position,
		(floor * CFrame.new(-L / 2 + 0.6, 2.05, 0.5)).Position,
		0.22,
		wood,
		M.Wood,
		{ CanCollide = false }
	)
	Kit.hideSpot(
		m,
		front,
		"Hide",
		"Upturned Boat",
		floor * CFrame.new(0, -3.2, 0),
		floor * CFrame.new(0, 3, -4.6),
		floor * CFrame.new(0, 0.6, -1.3),
		list,
		"Pickup"
	)
	m.PrimaryPart = front
	m.Parent = parent
	return record("skiff", area, floor, list)
end

-- A dead tree, hollow down to its roots and split open at the foot (the split faces -Z).
function Hides.hollow(parent: Instance, floor: CFrame, list: { any }, area: string): Spot
	local m = Instance.new("Model")
	m.Name = "HollowTree"
	local bark = Color3.fromRGB(58, 52, 44):Lerp(Color3.fromRGB(74, 66, 56), rng:NextNumber())
	local R = 2.35
	local tops = {}
	for i = 1, 7 do
		local a = -math.pi / 2 + i * math.pi / 4
		local h = if i == 1 or i == 7 then 8.6 + rng:NextNumber() else 6.8 + rng:NextNumber() * 3.4
		tops[i] = h
		local pos = Vector3.new(math.cos(a) * R, h / 2 - 0.8, math.sin(a) * R)
		Kit.part(
			m,
			Vector3.new(1.95, h, 0.7),
			floor * CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)) * CFrame.Angles(rng:NextNumber(-0.04, 0.04), 0, 0),
			bark:Lerp(Color3.new(), rng:NextNumber() * 0.15),
			M.Wood
		)
	end
	-- Over the split: the trunk closes again above head height.
	local lintel = Vector3.new(0, 6.8, -R)
	Kit.part(m, Vector3.new(2.1, 2.8, 0.7), floor * CFrame.lookAt(lintel, Vector3.new(0, 6.8, 0)), bark, M.Wood)
	-- Roots flaring into the ground (never across the split), a dead limb, moss.
	for _, a in { -math.pi / 2 - 1.0, -math.pi / 2 + 1.0, math.pi / 2 - 0.7, math.pi / 2 + 0.7, math.pi / 2 } do
		Kit.limb(
			m,
			(floor * CFrame.new(math.cos(a) * (R - 0.2), 0.9, math.sin(a) * (R - 0.2))).Position,
			(floor * CFrame.new(math.cos(a) * (R + 2.2), -0.5, math.sin(a) * (R + 2.2))).Position,
			0.75,
			bark,
			M.Wood,
			{ CanCollide = false }
		)
	end
	local ba = math.pi / 2 + 0.35
	Kit.limb(
		m,
		(floor * CFrame.new(math.cos(ba) * R, tops[4] - 1.2, math.sin(ba) * R)).Position,
		(floor * CFrame.new(math.cos(ba) * (R + 2.4), tops[4] + 2.6, math.sin(ba) * (R + 2.4))).Position,
		0.45,
		bark,
		M.Wood,
		{ CanCollide = false }
	)
	for i = 1, 3 do
		local a = -math.pi / 2 + (i * 2) * math.pi / 4
		Kit.deco(
			m,
			Vector3.new(1.4, 1.8, 0.1),
			floor
				* CFrame.lookAt(
					Vector3.new(math.cos(a) * (R + 0.37), 1.4 + i * 0.6, math.sin(a) * (R + 0.37)),
					Vector3.new(0, 1.4 + i * 0.6, 0)
				),
			C.Moss,
			M.Grass
		)
	end
	local hollow = anchorPart(m, floor * CFrame.new(0, 2.5, -1.9))
	Kit.hideSpot(
		m,
		hollow,
		"Hide",
		"Hollow Tree",
		floor * CFrame.new(0, -3.2, 0),
		floor * CFrame.new(0, 3, -4.6),
		floor * CFrame.new(0, 4.7, -0.9),
		list,
		"Pickup"
	)
	m.PrimaryPart = hollow
	m.Parent = parent
	return record("hollow", area, floor, list)
end

function Hides.outhouse(parent: Instance, floor: CFrame, list: { any }, area: string): Spot
	local spot = MapHides.outhouse(parent, floor)
	table.insert(list, spot)
	return record("outhouse", area, floor, list)
end

-- A plank tool shed you bar yourself into (Server.Map.Hides; lockable, as the outhouse is).
function Hides.shed(parent: Instance, floor: CFrame, list: { any }, area: string): Spot
	local spot = MapHides.shed(parent, floor)
	table.insert(list, spot)
	return record("shed", area, floor, list)
end

local BUILD: { [string]: (Instance, CFrame, { any }, string) -> Spot } = {
	skiff = Hides.skiff,
	reeds = function(parent, floor, list, area)
		return Hides.reeds(parent, floor, list, area, false)
	end,
	thicket = function(parent, floor, list, area)
		return Hides.reeds(parent, floor, list, area, true)
	end,
	hollow = Hides.hollow,
	outhouse = Hides.outhouse,
	shed = Hides.shed,
}

-- Footprint radius, height, the most the ground may fall across it, and how far below the
-- centre the floor goes (sunk so no edge hangs over a dip).
local FIT = {
	skiff = { r = 5, tall = 3.4, slope = 1.2, sink = 0.15 },
	reeds = { r = 3.4, tall = 7, slope = 1.8, sink = 0.05 },
	thicket = { r = 3.4, tall = 7, slope = 1.8, sink = 0.05 },
	hollow = { r = 3.6, tall = 9, slope = 1.6, sink = 0.1 },
	outhouse = { r = 3.3, tall = 8.4, slope = 0.8, sink = 0 },
	shed = { r = 8.6, tall = 9.8, slope = 0.9, sink = 0.12 }, -- (10 by 14.6: Map/Hides' shed)
	crate = { r = 2, tall = 3, slope = 0.8, sink = 0 },
	chest = { r = 2, tall = 2.6, slope = 0.8, sink = 0 },
	urn = { r = 1.6, tall = 3, slope = 0.8, sink = 0 },
	post = { r = 1.2, tall = 5.5, slope = 1.2, sink = 0 },
	drum = { r = 1.4, tall = 3.1, slope = 0.6, sink = 0.06 },
	barrel = { r = 1.8, tall = 3.4, slope = 0.6, sink = 0.06 },
	cargo = { r = 1.9, tall = 2.8, slope = 0.6, sink = 0.06 },
	nets = { r = 2, tall = 1.6, slope = 0.9, sink = 0.1 },
	locker = { r = 1.8, tall = 2.4, slope = 0.8, sink = 0 },
}

-- Island placement --------------------------------------------------------------------------------

-- `env` (from Island): ground(x, z) -> Vector3 (world), field(x, z) -> (h, e, cw, pd),
-- pathDist(x, z), rectDist(x, z, x0, z0, x1, z1), SPOT, IC (island-local Vector2s), O (origin),
-- veg (the jungle folder), keep { { p: Vector3, r: number } } (fuel spots, coins: kept clear).
type Want = {
	kind: string,
	area: string,
	at: Vector2,
	r: number?,
	face: Vector2?,
	beach: boolean?,
	maxPath: number?,
	label: string?,
	place: string?,
	alts: { Vector2 }?, -- other centres to try (in order) if nothing fits around `at`
	time: number?, -- (containers: how long a search takes, how loud it is)
	noise: number?,
}

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.RespectCanCollide = false

local function flatDist(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function clearAt(cf: CFrame, size: Vector3): boolean
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	return #workspace:GetPartBoundsInBox(cf, size, overlap) == 0
end

-- A floor CFrame (LookVector = the way out) for `w` within w.r of w.at, or nil and why not.
local function fit(env, w: Want, seed: number): (CFrame?, string)
	local spec = FIT[w.kind]
	local fr = spec.r
	local roll = Random.new(seed)
	local O = env.O
	local reason = "nothing fits"
	for attempt = 0, 48 do
		local c = w.at
		if attempt > 0 then
			local d = (w.r or 10) * math.sqrt(roll:NextNumber())
			local a = roll:NextNumber() * math.pi * 2
			c = w.at + Vector2.new(math.cos(a), math.sin(a)) * d
		end
		local x, z = c.X, c.Y
		local h, e, cw = env.field(x, z)
		if e > 0.965 or (cw > 0.4 and e > 0.86) then
			reason = "shore or cliff"
			continue
		end
		if h < (if w.beach then 1.2 else 2.2) or (not w.beach and e > 0.9) then
			reason = "too low"
			continue
		end
		local pd = env.pathDist(x, z)
		if pd < fr + 2.5 then
			reason = "on the path"
			continue
		end
		if pd > (w.maxPath or 34) then
			reason = "too far from a path"
			continue
		end
		if env.rectDist(x, z, -42, 0, 42, 200) < fr + 3 or env.rectDist(x, z, -66, 54, 66, 106) < fr + 3 then
			reason = "the temple"
			continue
		end
		local dock = env.SPOT.Dock
		if math.abs(x - dock.X) < 6 + fr and z < dock.Y + 12 then
			reason = "the dock"
			continue
		end
		local g = env.ground(x, z)
		local lo, hi = g.Y, g.Y
		for i = 0, 5 do
			local a = i / 6 * math.pi * 2
			local q = env.ground(x + math.cos(a) * fr, z + math.sin(a) * fr)
			lo, hi = math.min(lo, q.Y), math.max(hi, q.Y)
		end
		if hi - lo > spec.slope then
			reason = "too steep"
			continue
		end
		local near = false
		for _, ward in Wards.list do
			if flatDist(ward.pos, g) < ward.radius + fr + 2.5 then
				near = true
			end
		end
		for _, k in env.keep do
			if flatDist(k.p, g) < k.r + fr + 1.5 then
				near = true
			end
		end
		if near then
			reason = "too close to a circle, a pickup or another hide"
			continue
		end
		if
			not clearAt(CFrame.new(g + Vector3.new(0, 0.7 + spec.tall / 2, 0)), Vector3.new(fr * 2, spec.tall, fr * 2))
		then
			reason = "something stands there"
			continue
		end
		-- The way out: toward the landmark (or the island's middle), open and about level.
		local target = w.face or env.IC
		local to = Vector3.new(target.X + O.X, 0, target.Y + O.Z) - Vector3.new(g.X, 0, g.Z)
		if to.Magnitude < 1 then
			to = Vector3.new(env.IC.X + O.X, 0, env.IC.Y + O.Z) - Vector3.new(g.X, 0, g.Z)
		end
		local out = to.Unit
		local ex = g + out * (fr + 2.4)
		local eg = env.ground(ex.X - O.X, ex.Z - O.Z)
		if
			math.abs(eg.Y - g.Y) > 1.6 or not clearAt(CFrame.new(eg + Vector3.new(0, 3.2, 0)), Vector3.new(2.6, 5, 2.6))
		then
			reason = "the way out is blocked"
			continue
		end
		local floorY = math.min(g.Y, lo + 0.4) - spec.sink
		local at = Vector3.new(g.X, floorY, g.Z)
		return CFrame.lookAt(at, at + out), ""
	end
	return nil, reason
end

-- `fit`, then (if nothing fits there) the same want at each of its alternative centres in turn,
-- tighter around each (they were picked as clear ground near the same landmark).
local function fitAny(env, w: Want, seed: number): (CFrame?, string)
	local cf, why = fit(env, w, seed)
	if cf or not w.alts then
		return cf, why
	end
	for k, alt in w.alts do
		local other = table.clone(w)
		other.at = alt
		other.r = 4
		local acf = fit(env, other, seed + k * 17)
		if acf then
			return acf, ""
		end
	end
	return nil, why
end

-- Ferns and elephant ears (loose leaves in the jungle folder) where something now stands.
local function clearUndergrowth(env, at: Vector3, fr: number)
	for _, p in env.veg:GetChildren() do
		if p:IsA("BasePart") and (p.Material == M.LeafyGrass or p.Material == M.Grass) then
			if flatDist(p.Position, at) < fr + 1 and math.abs(p.Position.Y - at.Y) < 6 then
				p:Destroy()
			end
		end
	end
end

local function keep(env, floor: CFrame, r: number)
	table.insert(env.keep, { p = floor.Position, r = r })
end

local function toward(from: Vector2, to: Vector2, d: number): Vector2
	return from + (to - from).Unit * d
end

local function across(from: Vector2, to: Vector2, d: number): Vector2
	local dir = (to - from).Unit
	return Vector2.new(-dir.Y, dir.X) * d
end

local function islandWants(S, IC: Vector2): { Want }
	return {
		-- The beach by the dock
		{
			kind = "skiff",
			area = "Dock",
			at = S.Dock + Vector2.new(-18, 4),
			face = S.Dock + Vector2.new(0, 14),
			beach = true,
		},
		{
			kind = "reeds",
			area = "Dock",
			at = S.Dock + Vector2.new(24, 6),
			face = S.Dock + Vector2.new(4, 16),
			beach = true,
		},
		-- The wreck and the west beach
		{ kind = "skiff", area = "Wreck", at = toward(S.Wreck, IC, 18), r = 12, face = S.Wreck, beach = true },
		{
			kind = "reeds",
			area = "Wreck",
			at = toward(S.Wreck, S.Dock, 34),
			r = 12,
			face = IC,
			beach = true,
			maxPath = 40,
		},
		-- The fisherman's shack
		{
			kind = "outhouse",
			area = "Shack",
			at = toward(S.Shack, IC, 18) + across(S.Shack, IC, 8),
			r = 9,
			face = S.Shack,
		},
		{
			kind = "skiff",
			area = "Shack",
			at = S.Shack + across(S.Shack, IC, -18),
			r = 10,
			face = S.Shack,
			beach = true,
			-- (Dragged up by the shack, where the beach is too steep.)
			alts = { S.Shack + Vector2.new(24, -6), S.Shack + Vector2.new(18, -18), S.Shack + Vector2.new(24, -12) },
		},
		-- Landmarks inland
		{ kind = "hollow", area = "Bell stones", at = toward(S.Bell, IC, 27), face = S.Bell },
		{
			kind = "hollow",
			area = "Watchtower",
			at = toward(S.Tower, IC, 20),
			face = S.Tower,
			alts = { S.Tower + Vector2.new(-18, 12), S.Tower + Vector2.new(-30, -12), S.Tower + Vector2.new(12, -18) },
		},
		{ kind = "thicket", area = "Shrine", at = S.Shrine + Vector2.new(12, 6), face = S.Shrine },
		{ kind = "thicket", area = "Crossroads", at = S.Cross + Vector2.new(16, -12), face = S.Cross },
		{
			kind = "outhouse",
			area = "Village",
			at = toward(S.Village, IC, 28) + across(S.Village, IC, 10),
			face = S.Village,
		},
		-- Tool sheds you can bar yourself into (out on the island the Choir walks: one by their
		-- village, one under the watchtower).
		{
			kind = "shed",
			area = "Village",
			at = toward(S.Village, IC, 40) + across(S.Village, IC, -16),
			r = 14,
			face = S.Village,
			maxPath = 44,
			alts = { toward(S.Village, IC, 34) + across(S.Village, IC, 22), toward(S.Village, IC, 52) },
		},
		{
			kind = "shed",
			area = "Watchtower",
			at = toward(S.Tower, IC, 32) + across(S.Tower, IC, 14),
			r = 14,
			face = S.Tower,
			maxPath = 44,
			alts = { toward(S.Tower, IC, 30) + across(S.Tower, IC, -16), toward(S.Tower, IC, 44) },
		},
		{
			kind = "hollow",
			area = "Graveyard",
			at = toward(S.Grave, IC, 27),
			face = S.Grave,
			alts = { S.Grave + Vector2.new(30, -6), S.Grave + Vector2.new(-24, -24), S.Grave + Vector2.new(36, 12) },
		},
		-- The jungle clearings and along the paths between
		{ kind = "hollow", area = "Jungle", at = Vector2.new(-84, -112), face = Vector2.new(-96, -118), maxPath = 70 },
		{ kind = "thicket", area = "Jungle", at = Vector2.new(94, 68), face = Vector2.new(104, 58), maxPath = 70 },
		{ kind = "hollow", area = "Jungle", at = Vector2.new(-108, 42), face = Vector2.new(-118, 52), maxPath = 70 },
		{ kind = "thicket", area = "Path", at = Vector2.new(12, -150), face = Vector2.new(-3, -150) },
		{ kind = "hollow", area = "Path", at = Vector2.new(-140, 14), face = Vector2.new(-152, 4) },
		{ kind = "thicket", area = "Path", at = Vector2.new(40, -10), face = Vector2.new(60, -26) },
		-- Filling the gaps along the paths (no stretch of path much more than ~45 studs from a hide);
		-- each faces the nearest bit of path.
		{ kind = "thicket", area = "Path", at = Vector2.new(52, 206), r = 8, face = Vector2.new(57, 219) },
		{ kind = "hollow", area = "Path", at = Vector2.new(-90, 150), r = 8, face = Vector2.new(-104, 150) },
		{ kind = "thicket", area = "Path", at = Vector2.new(-52, 6), r = 8, face = Vector2.new(-48, 21) },
		{ kind = "hollow", area = "Path", at = Vector2.new(-118, 104), r = 8, face = Vector2.new(-106, 104) },
		{ kind = "thicket", area = "Path", at = Vector2.new(118, 150), r = 8, face = Vector2.new(126, 145) },
		{ kind = "hollow", area = "Path", at = Vector2.new(-128, -70), r = 8, face = Vector2.new(-129, -56) },
		{ kind = "thicket", area = "Path", at = Vector2.new(-92, -199), r = 8, face = Vector2.new(-96, -190) },
		{ kind = "hollow", area = "Path", at = Vector2.new(14, -214), r = 8, face = Vector2.new(-2, -214) },
		{ kind = "thicket", area = "Path", at = Vector2.new(-72, -64), r = 8, face = Vector2.new(-73, -50) },
		{ kind = "hollow", area = "Path", at = Vector2.new(92, -40), r = 8, face = Vector2.new(93, -30) },
	}
end

local function containerWants(S, IC: Vector2): { Want }
	return {
		{
			kind = "crate",
			label = "Net crate",
			place = "the dock",
			at = S.Dock + Vector2.new(-10, 16),
			r = 7,
			face = S.Dock + Vector2.new(0, 16),
			beach = true,
		},
		{
			kind = "urn",
			label = "Bait tub",
			place = "the dock",
			at = S.Dock + Vector2.new(11, 22),
			r = 7,
			face = S.Dock + Vector2.new(0, 16),
			beach = true,
		},
		{
			kind = "chest",
			label = "Sea chest",
			place = "the wreck",
			at = toward(S.Wreck, IC, 9),
			r = 8,
			face = S.Wreck,
			beach = true,
			alts = { S.Wreck + Vector2.new(-6, 12), S.Wreck + Vector2.new(-6, 18), S.Wreck + Vector2.new(18, -6) },
		},
		{
			kind = "crate",
			label = "Driftwood crate",
			place = "the beach",
			at = toward(S.Wreck, S.Dock, 70),
			r = 14,
			face = IC,
			beach = true,
			maxPath = 44,
		},
		{
			kind = "crate",
			label = "Fish crate",
			place = "the fisherman's shack",
			at = toward(S.Shack, IC, 16),
			r = 6,
			face = S.Shack,
			alts = { S.Shack + Vector2.new(6, -12), S.Shack + Vector2.new(-6, 12), S.Shack + Vector2.new(-12, -6) },
		},
		{
			kind = "chest",
			label = "Offering box",
			place = "the bell stones",
			at = toward(S.Bell, IC, 22),
			r = 6,
			face = S.Bell,
		},
		{
			kind = "crate",
			label = "Lamp-oil crate",
			place = "the watchtower",
			at = toward(S.Tower, IC, 13),
			r = 6,
			face = S.Tower,
			alts = { S.Tower + Vector2.new(12, -12), S.Tower + Vector2.new(18, -12), S.Tower + Vector2.new(-24, -12) },
		},
		{
			kind = "chest",
			label = "Gravedigger's box",
			place = "the graveyard",
			at = toward(S.Grave, IC, 18),
			r = 7,
			face = S.Grave,
			alts = { S.Grave + Vector2.new(12, 12), S.Grave + Vector2.new(-12, -24), S.Grave + Vector2.new(-18, -24) },
		},
		{
			kind = "urn",
			label = "Pilgrim's jar",
			place = "the crossroads",
			at = S.Cross + Vector2.new(-11, 10),
			r = 6,
			face = S.Cross,
			alts = { S.Cross + Vector2.new(6, 6), S.Cross + Vector2.new(6, -6), S.Cross + Vector2.new(6, 12) },
		},
		{
			kind = "urn",
			label = "Rain jar",
			place = "the village",
			at = toward(S.Village, IC, 20),
			r = 6,
			face = S.Village,
		},
		{
			kind = "chest",
			label = "Pilgrim's chest",
			place = "the shrine",
			at = S.Shrine + Vector2.new(-11, -8),
			r = 6,
			face = S.Shrine,
			alts = { S.Shrine + Vector2.new(-12, 0), S.Shrine + Vector2.new(-12, 6), S.Shrine + Vector2.new(0, 12) },
		},
	}
end

-- Creator Store props (sanitized, ServerStorage.CreatorStore), part-built if the asset's missing.
local function store(name: string, label: string, parent: Instance, cf: CFrame, scale: number?): BasePart?
	local m, part = Kit.store(name, parent, cf * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0), scale)
	if m and part then
		m.Name = label
		return part
	end
	return nil
end

-- More to rummage through at the landmarks (after the notice has its spot): the fishermen's
-- drums, barrels and nets, the wreck's cargo and lockers. Each one's another few seconds stood
-- still, head down, in the open.
local function moreWants(S, IC: Vector2): { Want }
	return {
		{
			kind = "nets",
			label = "Tangle of nets",
			place = "the dock",
			at = S.Dock + Vector2.new(-16, 26),
			r = 8,
			face = S.Dock + Vector2.new(0, 20),
			beach = true,
			time = 1.4,
			noise = 8,
		},
		{
			kind = "drum",
			label = "Oil drum",
			place = "the dock",
			at = S.Dock + Vector2.new(16, 30),
			r = 8,
			face = S.Dock + Vector2.new(0, 20),
			beach = true,
			noise = 16,
		},
		{
			kind = "nets",
			label = "Tangle of nets",
			place = "the fisherman's shack",
			at = toward(S.Shack, IC, 10) + across(S.Shack, IC, 10),
			r = 8,
			face = S.Shack,
			time = 1.4,
			noise = 8,
		},
		{
			kind = "barrel",
			label = "Fish barrel",
			place = "the fisherman's shack",
			at = S.Shack + Vector2.new(0, 24),
			r = 8,
			face = S.Shack,
		},
		{
			kind = "cargo",
			label = "Cargo crate",
			place = "the wreck",
			at = S.Wreck + Vector2.new(-14, 16),
			r = 9,
			face = S.Wreck,
			beach = true,
		},
		{
			kind = "locker",
			label = "Ship's locker",
			place = "the wreck",
			at = S.Wreck + Vector2.new(16, -4),
			r = 9,
			face = S.Wreck,
			beach = true,
		},
		{
			kind = "drum",
			label = "Lamp-oil drum",
			place = "the watchtower",
			at = S.Tower + Vector2.new(20, -16),
			r = 9,
			face = S.Tower,
			noise = 16,
		},
		{
			kind = "barrel",
			label = "Rain barrel",
			place = "the village",
			at = toward(S.Village, IC, 14) + across(S.Village, IC, -12),
			r = 9,
			face = S.Village,
		},
	}
end

local CONTAINER = {
	crate = function(parent, cf)
		return Kit.crate(parent, cf, 1, Color3.fromRGB(84, 70, 52))
	end,
	drum = function(parent, cf, w)
		local part = store("RustyDrum", w.label, parent, cf)
		if part then
			return part
		end
		return Kit.urn(parent, cf, 1.05, C.Rust)
	end,
	barrel = function(parent, cf, w)
		local part = store("WoodBarrel", w.label, parent, cf)
		if part then
			return part
		end
		return Kit.crate(parent, cf, 0.95, Color3.fromRGB(78, 62, 46))
	end,
	cargo = function(parent, cf, w)
		local part = store("Crate", w.label, parent, cf, 0.85)
		if part then
			return part
		end
		return Kit.crate(parent, cf, 1.05, Color3.fromRGB(96, 74, 50))
	end,
	nets = function(parent, cf)
		return Kit.nets(parent, cf, rng)
	end,
	locker = function(parent, cf)
		-- Ship's paint, flaking off the planks.
		return Kit.chest(parent, cf, 2.6, 1.5, 1.6, Color3.fromRGB(50, 64, 68))
	end,
	chest = function(parent, cf)
		return Kit.chest(parent, cf, 2.8, 1.5, 1.8, C.WoodDark)
	end,
	urn = function(parent, cf)
		return Kit.urn(parent, cf, 1.05)
	end,
}

-- The island's extra hides (after the jungle is built), and more things to search near the
-- landmarks. Fills out.Lockers / out.Containers / out.Notes; returns island patrol nodes (one in
-- front of every other hide) for the caller to add.
local lastEnv = nil

-- Studio/offline checks: would `w` fit anywhere now (after the island is built)?
function Hides.env()
	return lastEnv
end

function Hides.tryFit(w: Want, seed: number?): (CFrame?, string)
	if not lastEnv then
		return nil, "not built"
	end
	return fit(lastEnv, w, seed or 1)
end

function Hides.island(parent: Instance, out: { [string]: any }, env): { Vector3 }
	lastEnv = env
	local f = Instance.new("Folder")
	f.Name = "Hides"
	f.Parent = parent
	local S, IC = env.SPOT, env.IC
	local nodes = {}
	local made = 0
	for i, w in islandWants(S, IC) do
		local floor, why = fitAny(env, w, 9100 + i)
		if not floor then
			table.insert(Hides.skipped, string.format("%s at %s: %s", w.kind, w.area, why))
			continue
		end
		clearUndergrowth(env, floor.Position, FIT[w.kind].r)
		local spot = BUILD[w.kind](f, floor, out.Lockers, w.area)
		-- Step out onto the ground as it really lies there (it may rise or fall a little).
		local ex = spot.Exit.Position
		local eg = env.ground(ex.X - env.O.X, ex.Z - env.O.Z)
		spot.Exit = spot.Exit + Vector3.new(0, eg.Y + 3 - ex.Y, 0)
		keep(env, floor, FIT[w.kind].r + 3)
		made += 1
		if made % 2 == 0 then
			-- A patrol node out in front (on open ground), so its rounds pass close by.
			local n = floor.Position + floor.LookVector * (FIT[w.kind].r + 6)
			local ng = env.ground(n.X - env.O.X, n.Z - env.O.Z)
			if clearAt(CFrame.new(ng + Vector3.new(0, 3.2, 0)), Vector3.new(3, 5, 3)) then
				table.insert(nodes, ng + Vector3.new(0, 2, 0))
			end
		end
	end
	local stash = Instance.new("Folder")
	stash.Name = "Stash"
	stash.Parent = parent
	local function stashAll(wants: { Want }, seed: number)
		for i, w in wants do
			local floor, why = fitAny(env, w, seed + i)
			if not floor then
				table.insert(Hides.skipped, string.format("%s at %s: %s", w.label or w.kind, w.place or "?", why))
				continue
			end
			clearUndergrowth(env, floor.Position, FIT[w.kind].r)
			local body, lid, open = CONTAINER[w.kind](stash, floor, w)
			Kit.searchable(out, body, {
				label = w.label,
				lid = lid,
				lidOpen = open,
				area = "Island",
				place = w.place,
				time = w.time,
				noise = w.noise,
			})
			keep(env, floor, FIT[w.kind].r + 1)
		end
	end
	stashAll(containerWants(S, IC), 9300)
	-- A notice on a post at the head of the dock: why the boat is going nowhere.
	local dock = S.Dock
	-- (Else on the path down to it: the clue about the spark plug mustn't go missing.)
	local post = fitAny(env, {
		kind = "post",
		area = "Dock",
		at = dock + Vector2.new(-7, 13),
		r = 5,
		face = dock + Vector2.new(0, 20),
		beach = true,
		alts = { dock + Vector2.new(6, 26), dock + Vector2.new(-6, 32), dock + Vector2.new(-12, 26) },
	}, 9500)
	if post then
		local wood = Color3.fromRGB(70, 56, 42)
		Kit.part(stash, Vector3.new(0.5, 6.4, 0.5), post * CFrame.new(0, 2.6, 0), wood, M.Wood)
		local board = Kit.part(
			stash,
			Vector3.new(2.6, 1.8, 0.16),
			post * CFrame.new(0, 4.4, -0.33),
			Color3.fromRGB(150, 136, 108),
			M.WoodPlanks,
			{ CanCollide = false, Name = "Notice" }
		)
		Kit.readable(
			out,
			board,
			"Notice",
			'Nailed up: "BY ORDER OF THE CHOIR, NO BOAT LEAVES BLACKWICK." Scratched below: "they hid her fuel cans all over the island. the spark plug\'s buried with old Marrow, up at the graveyard."'
		)
	else
		table.insert(Hides.skipped, "dock notice: nowhere to stand")
	end
	stashAll(moreWants(S, IC), 9600)
	return nodes
end

return Hides
