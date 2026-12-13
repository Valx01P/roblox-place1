-- ModuleScript → Server.Nights.Night3.Temple
-- The Choir's temple on Blackwick Isle: a narthex behind the barred, planked main doors, a great
-- columned hall whose roof has fallen in (the storm shows through), a vestry and a scriptorium
-- off the side aisles, and the sanctum with the Choir's idol and the hidden stair down.
--
-- Night-local coordinates; floor top at TF = 16 (the slab under it is the basement's ceiling).
--   main doors z = 40 (facing -Z, the forecourt) · narthex 40..56 · hall 56..124 · sanctum 124..190
--   vestry x -58..-36 / scriptorium x 36..58, z 66..96 · stair hole x -4..4, z 150..180

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Hides = require(script.Parent.Hides)
local Wards = require(script.Parent.Wards)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)

local Temple = {}

local TF = Data.Layout.TF
local C = Kit.C
local W = Kit.W
local Build = Kit.Build
local WALL_H = 26
local rng = Random.new(4242)

local function v2(x: number, z: number): Vector2
	local p = W(x, 0, z)
	return Vector2.new(p.X, p.Z)
end

local function stoneWall(
	parent: Instance,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	h: number,
	openings,
	thick: number?
)
	return Build.wall(parent, v2(x0, z0), v2(x1, z1), {
		baseY = TF,
		height = h,
		thickness = thick or 3,
		material = Enum.Material.Limestone,
		color = C.TempleStone,
		openings = openings or {},
		name = "TempleWall",
	})
end

-- Moss and grime on a wall face: a few flat patches.
local function grime(parent: Instance, cf: CFrame, w: number, h: number)
	for _ = 1, 3 do
		local sz = Vector3.new(rng:NextNumber(2, w * 0.4), rng:NextNumber(1.5, h * 0.4), 0.1)
		Kit.deco(
			parent,
			sz,
			cf * CFrame.new(rng:NextNumber(-w / 2, w / 2), rng:NextNumber(-h / 2, h / 2), 0),
			if rng:NextNumber() < 0.6 then C.Moss else C.TempleDark,
			Enum.Material.Grass
		)
	end
end

-- A hanging vine from `top` (world), swaying slightly as it goes down.
local function vine(parent: Instance, top: Vector3, len: number)
	local p = top
	local segs = math.max(2, math.floor(len / 3))
	for _ = 1, segs do
		local q = p + Vector3.new(rng:NextNumber(-0.5, 0.5), -len / segs, rng:NextNumber(-0.5, 0.5))
		Kit.limb(
			parent,
			p,
			q,
			0.22,
			C.Vine,
			Enum.Material.Grass,
			{ CanCollide = false, CanQuery = false, CastShadow = false }
		)
		if rng:NextNumber() < 0.6 then
			Kit.deco(
				parent,
				Vector3.new(0.9, 0.08, 0.7),
				CFrame.new(q) * CFrame.Angles(rng:NextNumber(-1, 1), rng:NextNumber() * 6, rng:NextNumber(-1, 1)),
				C.Leaf,
				Enum.Material.LeafyGrass
			)
		end
		p = q
	end
end

local function column(parent: Instance, x: number, z: number, h: number, broken: boolean?)
	local d = 4.4
	Kit.block(parent, x - 3, TF, z - 3, x + 3, TF + 1.2, z + 3, C.TempleDark, Enum.Material.Limestone)
	local shaftH = if broken then rng:NextNumber(3.5, 6) else h - 2.4
	local c = Kit.part(
		parent,
		Vector3.new(shaftH, d, d),
		Kit.CF(x, TF + 1.2 + shaftH / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		C.Column,
		Enum.Material.Granite
	)
	c.Shape = Enum.PartType.Cylinder
	if not broken then
		Kit.block(parent, x - 3, TF + h - 1.2, z - 3, x + 3, TF + h, z + 3, C.TempleDark, Enum.Material.Limestone)
		-- Ivy climbing it.
		for k = 0, 5 do
			local a = k * 1.1 + rng:NextNumber()
			Kit.deco(
				parent,
				Vector3.new(0.1, rng:NextNumber(1.5, 3), 1.6),
				Kit.CF(x + math.cos(a) * 2.25, TF + 2 + k * 3.2, z + math.sin(a) * 2.25) * CFrame.Angles(0, -a, 0),
				C.Moss,
				Enum.Material.LeafyGrass
			)
		end
	end
	return c
end

-- A penitent's booth against a side wall: a wooden box with a curtain you can hide behind.
-- `cf` is its floor centre, facing into the hall (-Z).
local function booth(parent: Instance, cf: CFrame, lockers: { any })
	local m = Instance.new("Model")
	m.Name = "PenitentBooth"
	local wood = C.WoodDark
	Kit.part(m, Vector3.new(4.4, 9, 0.4), cf * CFrame.new(0, 4.5, 1.8), wood, Enum.Material.Wood)
	Kit.part(m, Vector3.new(0.4, 9, 4), cf * CFrame.new(-2.2, 4.5, 0), wood, Enum.Material.Wood)
	Kit.part(m, Vector3.new(0.4, 9, 4), cf * CFrame.new(2.2, 4.5, 0), wood, Enum.Material.Wood)
	Kit.part(m, Vector3.new(4.8, 0.6, 4.4), cf * CFrame.new(0, 9.2, 0), wood, Enum.Material.Wood)
	Kit.deco(m, Vector3.new(5.2, 0.5, 0.5), cf * CFrame.new(0, 9.8, -2.1), C.Wood, Enum.Material.Wood)
	-- Lattice window (decorative) and the curtain.
	for i = -1, 1 do
		Kit.deco(m, Vector3.new(0.12, 2, 0.12), cf * CFrame.new(-2.22, 5.5, i * 0.6), C.Wood, Enum.Material.Wood)
	end
	local curtain = Kit.part(
		m,
		Vector3.new(3.8, 5.6, 0.15),
		cf * CFrame.new(0, 3.2, -1.9),
		C.Robe,
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	Kit.part(
		m,
		Vector3.new(3.8, 2.4, 0.15),
		cf * CFrame.new(0, 7.6, -1.9) * CFrame.Angles(math.rad(4), 0, 0),
		C.Robe,
		Enum.Material.Fabric,
		{ CanCollide = false }
	)
	Kit.deco(m, Vector3.new(1.5, 0.6, 1.2), cf * CFrame.new(0, 1.4, 1), C.Wood, Enum.Material.Wood)
	Kit.hideSpot(
		m,
		curtain,
		"Hide",
		"Penitent's Booth",
		cf * CFrame.new(0, 3.1, 0.2),
		cf * CFrame.new(0, 3.1, -3.8),
		cf * CFrame.new(0, 5.6, -1.5),
		lockers
	)
	m.Parent = parent
	return m
end

-- The Choir's idol: a towering robed figure with antlers, holding out an empty bowl. It has no face.
local function idol(parent: Instance, base: CFrame)
	local m = Instance.new("Model")
	m.Name = "Idol"
	local stone = C.Idol
	Kit.part(m, Vector3.new(6, 1.6, 6), base * CFrame.new(0, 0.8, 0), C.TempleDark, Enum.Material.Basalt)
	local y = 1.6
	for i = 0, 5 do
		local d = 4.8 - i * 0.45
		local h = 1.8
		local p = Kit.part(
			m,
			Vector3.new(h, d, d),
			base * CFrame.new(0, y + h / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
			stone,
			Enum.Material.Basalt
		)
		p.Shape = Enum.PartType.Cylinder
		y += h
	end
	-- Shoulders, hood and the blank face with a crack down it.
	Kit.part(m, Vector3.new(4.6, 1.6, 2.6), base * CFrame.new(0, y + 0.4, 0), stone, Enum.Material.Basalt)
	Kit.part(m, Vector3.new(2.6, 3, 2.8), base * CFrame.new(0, y + 2.4, 0.2), stone, Enum.Material.Basalt)
	local face = Kit.part(
		m,
		Vector3.new(1.7, 2.3, 0.4),
		base * CFrame.new(0, y + 2.2, -1.2),
		Color3.fromRGB(150, 146, 136),
		Enum.Material.Marble
	)
	Kit.deco(
		m,
		Vector3.new(0.1, 1.9, 0.1),
		face.CFrame * CFrame.new(0.1, 0, -0.22) * CFrame.Angles(0, 0, math.rad(6)),
		C.Sigil,
		Enum.Material.Neon
	)
	for _, s in { -1, 1 } do
		local a = (base * CFrame.new(s * 0.9, y + 3.6, 0)).Position
		local b = (base * CFrame.new(s * 2.8, y + 6.4, 0.8)).Position
		local c = (base * CFrame.new(s * 3.6, y + 8.2, 1.9)).Position
		Kit.limb(m, a, b, 0.55, stone, Enum.Material.Basalt)
		Kit.limb(m, b, c, 0.4, stone, Enum.Material.Basalt)
		Kit.limb(m, b, (base * CFrame.new(s * 3.4, y + 6.6, -0.6)).Position, 0.3, stone, Enum.Material.Basalt)
		-- Arms reaching forward to hold the bowl.
		local sh = (base * CFrame.new(s * 2.1, y + 0.6, 0)).Position
		local el = (base * CFrame.new(s * 2.2, y - 1.6, -1.4)).Position
		local wr = (base * CFrame.new(s * 1.2, y - 2.2, -2.8)).Position
		Kit.limb(m, sh, el, 0.8, stone, Enum.Material.Basalt)
		Kit.limb(m, el, wr, 0.65, stone, Enum.Material.Basalt)
	end
	local bowl = Kit.part(
		m,
		Vector3.new(0.8, 3, 3),
		base * CFrame.new(0, y - 2.2, -3.2) * CFrame.Angles(0, 0, math.rad(90)),
		C.Iron,
		Enum.Material.CorrodedMetal
	)
	bowl.Shape = Enum.PartType.Cylinder
	-- Red wax spilled over the bowl's lip, hanging under it in long drips.
	for _ = 1, 6 do
		local a, r = rng:NextNumber() * math.pi * 2, rng:NextNumber(0.6, 1.3)
		local len = rng:NextNumber(0.8, 2.6)
		Kit.deco(
			m,
			Vector3.new(0.2, len, 0.15),
			base * CFrame.new(math.cos(a) * r, y - 2.6 - len / 2 + 0.15, -3.2 + math.sin(a) * r),
			C.WaxRed,
			Enum.Material.SmoothPlastic
		)
	end
	m.Parent = parent
	return m
end

local function statue(parent: Instance, cf: CFrame, headless: boolean)
	local stone = C.TempleStone:Lerp(C.Moss, 0.25)
	Kit.part(parent, Vector3.new(4, 2, 4), cf * CFrame.new(0, 1, 0), C.TempleDark, Enum.Material.Limestone)
	-- A kneeling, hooded figure, bowed toward the doors.
	Kit.part(parent, Vector3.new(3, 2.4, 3.6), cf * CFrame.new(0, 3.2, 0.3), stone, Enum.Material.Limestone)
	Kit.part(
		parent,
		Vector3.new(2.6, 3.4, 2),
		cf * CFrame.new(0, 5.6, 0.4) * CFrame.Angles(math.rad(-20), 0, 0),
		stone,
		Enum.Material.Limestone
	)
	if not headless then
		Kit.part(
			parent,
			Vector3.new(1.8, 2, 2),
			cf * CFrame.new(0, 7.5, -0.4) * CFrame.Angles(math.rad(-35), 0, 0),
			stone,
			Enum.Material.Limestone
		)
	else
		Kit.part(
			parent,
			Vector3.new(1.6, 1.4, 1.6),
			cf * CFrame.new(1.8, 2.7, -1.6) * CFrame.Angles(1, 0.4, 0.3),
			stone,
			Enum.Material.Limestone
		)
	end
end

function Temple.build(parent: Instance, out: { [string]: any })
	local f = Instance.new("Folder")
	f.Name = "Temple"
	f.Parent = parent
	local lockers = out.Lockers

	-- Floor slab (the basement's ceiling), with the stair hole, and the plinth's skirt ----------------
	local floor = C.TempleFloor
	Kit.block(f, -40, TF - 3, 36, 40, TF, 150, floor, Enum.Material.Slate)
	Kit.block(f, -40, TF - 3, 180, 40, TF, 196, floor, Enum.Material.Slate)
	Kit.block(f, -40, TF - 3, 150, -4, TF, 180, floor, Enum.Material.Slate)
	Kit.block(f, 4, TF - 3, 150, 40, TF, 180, floor, Enum.Material.Slate)
	Kit.block(f, -64, TF - 3, 60, -40, TF, 100, floor, Enum.Material.Slate)
	Kit.block(f, 40, TF - 3, 60, 64, TF, 100, floor, Enum.Material.Slate)
	-- Floor tiles: a few cracked, lifted slabs and puddles for texture.
	for _ = 1, 22 do
		local x, z = rng:NextNumber(-34, 34), rng:NextNumber(42, 188)
		if not (x > -7 and x < 7 and z > 146 and z < 184) then
			Kit.deco(
				f,
				Vector3.new(rng:NextNumber(2, 4), 0.12, rng:NextNumber(2, 4)),
				Kit.CF(x, TF + 0.05, z) * CFrame.Angles(0, rng:NextNumber() * 1.6, rng:NextNumber(-0.04, 0.04)),
				C.TempleDark,
				Enum.Material.Slate
			)
		end
	end

	-- Outer walls -----------------------------------------------------------------------------------------
	stoneWall(f, -39, 38.5, 39, 38.5, WALL_H, { { at = 39, width = 14, bottom = 0, top = 20 } })
	stoneWall(f, -37.5, 38.5, -37.5, 125, WALL_H, {
		{ at = 37.5, width = 10, bottom = 0, top = 12 },
		{ at = 11.5, width = 2.4, bottom = 17, top = 23 },
		{ at = 71.5, width = 2.4, bottom = 17, top = 23 },
		{ at = 80.5, width = 2.4, bottom = 17, top = 23 },
	})
	stoneWall(f, 37.5, 38.5, 37.5, 125, WALL_H, {
		{ at = 37.5, width = 10, bottom = 0, top = 12 },
		{ at = 11.5, width = 2.4, bottom = 17, top = 23 },
		{ at = 71.5, width = 2.4, bottom = 17, top = 23 },
		{ at = 80.5, width = 2.4, bottom = 17, top = 23 },
	})
	-- Narthex screen: a wide arch and two aisle doors.
	stoneWall(f, -36, 56, 36, 56, WALL_H, {
		{ at = 36, width = 22, bottom = 0, top = 19 },
		{ at = 10, width = 8, bottom = 0, top = 12 },
		{ at = 62, width = 8, bottom = 0, top = 12 },
	}, 2)
	-- Hall → sanctum: a great arch.
	stoneWall(f, -39, 124.5, 39, 124.5, WALL_H, { { at = 39, width = 32, bottom = 0, top = 22 } })
	-- Sanctum walls (lower, narrower).
	stoneWall(f, -29.5, 124.5, -29.5, 191.5, WALL_H - 2, { { at = 30, width = 2.4, bottom = 15, top = 21 } })
	stoneWall(f, 29.5, 124.5, 29.5, 191.5, WALL_H - 2, { { at = 30, width = 2.4, bottom = 15, top = 21 } })
	stoneWall(f, -31, 191.5, 31, 191.5, WALL_H - 2, {})
	-- Vestry and scriptorium.
	for _, s in { -1, 1 } do
		stoneWall(f, s * 59.5, 63, s * 59.5, 99, 18, { { at = 18, width = 2, bottom = 11, top = 15 } })
		stoneWall(f, s * 37.5, 64.5, s * 59.5, 64.5, 18, {})
		stoneWall(f, s * 37.5, 97.5, s * 59.5, 97.5, 18, {})
	end

	-- Roofs -----------------------------------------------------------------------------------------------------
	local roofY = TF + WALL_H
	local roof = C.TempleDark
	-- Hall roof with the collapsed hole (x -14..14, z 78..104).
	Kit.block(f, -39, roofY, 37, 39, roofY + 2, 78, roof, Enum.Material.Slate)
	Kit.block(f, -39, roofY, 104, 39, roofY + 2, 126, roof, Enum.Material.Slate)
	Kit.block(f, -39, roofY, 78, -14, roofY + 2, 104, roof, Enum.Material.Slate)
	Kit.block(f, 14, roofY, 78, 39, roofY + 2, 104, roof, Enum.Material.Slate)
	Kit.block(f, -31, roofY - 2, 124, 31, roofY, 193, roof, Enum.Material.Slate)
	for _, s in { -1, 1 } do
		Kit.block(f, s * 36, TF + 18, 63, s * 61, TF + 19.5, 99, roof, Enum.Material.Slate)
	end
	-- Slabs hanging off the broken edge of the hole.
	for _, d in { { -14, 82, 1 }, { 14, 96, -1 }, { -6, 104, 0 } } do
		local cf = Kit.CF(d[1] + d[3] * 2, roofY - 1.5, d[2])
			* CFrame.Angles(math.rad(if d[3] == 0 then 25 else 0), 0, math.rad(d[3] * 35))
		Kit.part(f, Vector3.new(7, 1.6, 6), cf, roof, Enum.Material.Slate, { CanCollide = false })
	end
	-- Rubble from the collapse, heaped under the hole.
	for _ = 1, 9 do
		local x, z = rng:NextNumber(-7, 7), rng:NextNumber(85, 97)
		local s = rng:NextNumber(2.5, 5)
		Kit.part(
			f,
			Vector3.new(s * 1.3, s * 0.6, s),
			Kit.CF(x, TF + s * 0.2, z)
				* CFrame.Angles(rng:NextNumber(-0.4, 0.4), rng:NextNumber() * 6, rng:NextNumber(-0.4, 0.4)),
			C.TempleDark:Lerp(C.TempleStone, rng:NextNumber()),
			Enum.Material.Slate
		)
	end
	-- Rain pooling under the hole.
	Kit.deco(
		f,
		Vector3.new(20, 0.06, 20),
		Kit.CF(0, TF + 0.04, 91),
		Color3.fromRGB(14, 18, 20),
		Enum.Material.Glass,
		{ Reflectance = 0.3, Transparency = 0.05 }
	)
	-- Vines pouring through the hole and off the roof beams.
	for _ = 1, 14 do
		local onX = rng:NextNumber() < 0.5
		local x = if onX then rng:NextNumber(-14, 14) else (if rng:NextNumber() < 0.5 then -14 else 14)
		local z = if onX then (if rng:NextNumber() < 0.5 then 78 else 104) else rng:NextNumber(78, 104)
		vine(f, W(x, roofY, z), rng:NextNumber(8, 20))
	end
	for _ = 1, 12 do
		vine(f, W(rng:NextNumber(-36, 36), roofY, rng:NextNumber(42, 122)), rng:NextNumber(4, 11))
	end

	-- Hall --------------------------------------------------------------------------------------------------------
	for _, z in { 64, 76, 88, 100, 112 } do
		for _, x in { -18, 18 } do
			column(f, x, z, WALL_H, x == 18 and z == 88)
		end
	end
	-- The broken column lies across the hall.
	for k = 0, 2 do
		local p = Kit.part(
			f,
			Vector3.new(5.2, 4.2, 4.2),
			Kit.CF(12 - k * 5.6, TF + 2.1, 90 + k * 0.8) * CFrame.Angles(0, math.rad(8 + k * 5), 0),
			C.Column,
			Enum.Material.Granite
		)
		p.Shape = Enum.PartType.Cylinder
	end
	-- Stone benches, cracked and askew.
	for _, z in { 62, 68, 74, 106, 112 } do
		for _, s in { -1, 1 } do
			if rng:NextNumber() < 0.85 then
				Kit.part(
					f,
					Vector3.new(9, 1.6, 2),
					Kit.CF(s * 9, TF + 0.8, z) * CFrame.Angles(0, rng:NextNumber(-0.08, 0.08), 0),
					C.TempleDark,
					Enum.Material.Limestone
				)
				if rng:NextNumber() < 0.35 then
					Kit.robeHeap(f, Kit.CF(s * 9 + rng:NextNumber(-3, 3), TF + 1.6, z), rng)
				end
			end
		end
	end
	-- Braziers in the aisles (candle circles), booths along the walls.
	for _, p in { { -27, 68 }, { 27, 68 }, { -27, 110 }, { 27, 110 } } do
		Wards.add(f, { pos = W(p[1], TF, p[2]), radius = 6, kind = "Brazier", zone = "Temple", shadows = p[2] == 68 })
	end
	for _, z in { 96, 118 } do
		booth(f, Kit.CF(-33.4, TF, z) * CFrame.Angles(0, math.rad(-90), 0), lockers)
		booth(f, Kit.CF(33.4, TF, z) * CFrame.Angles(0, math.rad(90), 0), lockers)
	end
	Kit.robeHide(f, Kit.CF(-27, TF, 47), rng, lockers)
	Kit.robeHide(f, Kit.CF(23, TF, 168), rng, lockers)
	-- Old writing on the hall walls.
	Kit.scrawl(
		f,
		Kit.CF(-35.9, TF + 7, 104) * CFrame.Angles(0, math.rad(-90), 0),
		Vector2.new(14, 2),
		"SALT FROM THE VESTRY. THE SALT HOLDS.",
		C.BloodWet
	)
	Kit.scrawl(
		f,
		Kit.CF(35.9, TF + 7, 76) * CFrame.Angles(0, math.rad(90), 0),
		Vector2.new(14, 2),
		"WE BARRED THE DOORS SO IT COULD NOT LEAVE",
		C.BloodWet
	)
	Kit.scrawl(
		f,
		Kit.CF(-35.9, TF + 6, 66) * CFrame.Angles(0, math.rad(-90), 0),
		Vector2.new(12, 2),
		"IT LEFT. WE DID NOT.",
		C.Blood
	)
	for _, x in { -30, 30 } do
		grime(f, Kit.CF(x, TF + 13, 40.06) * CFrame.Angles(0, math.pi, 0), 12, 20)
	end

	-- Narthex: the planked main doors ------------------------------------------------------------------------------
	local doors = {}
	for _, s in { -1, 1 } do
		local m = Instance.new("Model")
		m.Name = if s < 0 then "DoorLeft" else "DoorRight"
		local hinge = Kit.part(
			m,
			Vector3.new(0.6, 20, 0.6),
			Kit.CF(s * 7, TF + 10, 38.5),
			C.Iron,
			Enum.Material.Metal,
			{ Name = "Hinge" }
		)
		Kit.part(m, Vector3.new(7, 20, 1.2), Kit.CF(s * 3.5, TF + 10, 38.5), C.WoodDark, Enum.Material.Wood)
		for _, y in { 3, 10, 17 } do
			Kit.part(m, Vector3.new(7, 0.6, 1.4), Kit.CF(s * 3.5, TF + y, 38.5), C.Iron, Enum.Material.CorrodedMetal)
		end
		Kit.ball(m, W(s * 1.2, TF + 9, 37.7), 0.7, C.Iron, Enum.Material.CorrodedMetal, { CanCollide = false })
		m.PrimaryPart = hinge
		m.Parent = f
		table.insert(doors, { Model = m, Closed = hinge.CFrame, Side = s })
	end
	local bar =
		Kit.part(f, Vector3.new(17, 1.4, 1.4), Kit.CF(0, TF + 12.5, 40.5), C.Wood, Enum.Material.Wood, { Name = "Bar" })
	for _, x in { -8, 8 } do
		Kit.part(
			f,
			Vector3.new(0.6, 2.4, 1.6),
			Kit.CF(x, TF + 12.5, 40.6),
			C.Iron,
			Enum.Material.CorrodedMetal,
			{ CanCollide = false }
		)
	end
	local planks = {}
	for i = 0, 5 do
		local y = TF + 2.4 + i * 1.75
		local tilt = math.rad(rng:NextNumber(-11, 11))
		local plank = Kit.part(
			f,
			Vector3.new(16.5, 1.1, 0.45),
			Kit.CF(0, y, 40.3) * CFrame.Angles(0, 0, tilt),
			Color3.fromRGB(96, 74, 52):Lerp(C.Wood, rng:NextNumber()),
			Enum.Material.WoodPlanks,
			{ Name = "Plank" }
		)
		for _, x in { -7.4, 7.4 } do
			local nail = Kit.part(
				plank,
				Vector3.new(0.2, 0.2, 0.3),
				plank.CFrame * CFrame.new(x, 0, 0.3),
				C.Iron,
				Enum.Material.Metal,
				{ CanCollide = false, CanQuery = false, Anchored = false, Massless = true }
			)
			local w = Instance.new("WeldConstraint")
			w.Part0 = plank
			w.Part1 = nail
			w.Parent = nail
		end
		local prompt = Kit.prompt(plank, "Pry off", "Plank", 2, 11)
		prompt.Enabled = false
		table.insert(planks, { Part = plank, Home = plank.CFrame, Prompt = prompt })
	end
	-- An invisible wall in the doorway until the doors are open (the leaves alone leave gaps).
	local block = Kit.part(
		f,
		Vector3.new(14, 20, 1),
		Kit.CF(0, TF + 10, 39.4),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CastShadow = false, Name = "DoorBlock" }
	)
	out.Doors =
		{ Leaves = doors, Bar = bar, BarHome = bar.CFrame, Planks = planks, Block = block, Position = W(0, TF + 5, 41) }
	Kit.scrawl(f, Kit.CF(0, TF + 22, 40.1) * CFrame.Angles(0, math.pi, 0), Vector2.new(16, 2), "NONE LEAVE", C.BloodWet)
	-- Robes dropped by the doors, as if someone tried to get out.
	for _ = 1, 3 do
		Kit.robeHeap(f, Kit.CF(rng:NextNumber(-10, 10), TF, rng:NextNumber(43, 52)), rng)
	end
	Kit.stain(f, W(-3, TF, 43), 2.4, rng, false)

	-- Vestry ------------------------------------------------------------------------------------------------------
	Kit.block(f, -52, TF, 78, -42, TF + 3, 84, C.WoodDark, Enum.Material.Wood)
	for z = 68, 95, 3.4 do
		Kit.deco(
			f,
			Vector3.new(0.3, 5.2, 2.4),
			Kit.CF(-58.3, TF + 4.6, z) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-5, 5))),
			if rng:NextNumber() < 0.5 then C.Robe else C.RobeDark,
			Enum.Material.Fabric
		)
	end
	booth(f, Kit.CF(-54, TF, 94), lockers)
	Wards.add(f, { pos = W(-47, TF, 89.5), radius = 4.6, kind = "Circle", zone = "Temple" })
	for _ = 1, 5 do
		Kit.candle(f, Kit.CF(rng:NextNumber(-51, -43), TF + 3, rng:NextNumber(79, 83)), rng:NextNumber(0.4, 1.2), false)
	end
	-- Its door: heavy planks on iron straps, locked (the key is somewhere in the temple; see Loot).
	local vdoor = Instance.new("Model")
	vdoor.Name = "VestryDoor"
	local leaf =
		Kit.part(vdoor, Vector3.new(0.6, 11.9, 9.9), Kit.CF(-37.5, TF + 5.95, 76), C.WoodDark, Enum.Material.WoodPlanks)
	leaf.Name = "Leaf"
	for _, y in { 2, 6, 10 } do
		Kit.part(vdoor, Vector3.new(0.75, 0.4, 9.5), Kit.CF(-37.5, TF + y, 76), C.Iron, Enum.Material.Metal)
	end
	Kit.part(vdoor, Vector3.new(0.95, 0.9, 0.6), Kit.CF(-37.5, TF + 5, 79.8), C.Rust, Enum.Material.CorrodedMetal)
	vdoor.PrimaryPart = leaf
	vdoor.Parent = f
	out.VestryDoor = { Model = vdoor, Hinge = CFrame.new(W(-37.5, TF + 6, 71.05)) }
	Kit.scrawl(
		f,
		Kit.CF(-35.95, TF + 13.4, 76) * CFrame.Angles(0, math.rad(-90), 0),
		Vector2.new(8, 1.2),
		"VESTRY",
		Color3.fromRGB(150, 146, 130),
		Enum.Font.Garamond
	)

	-- Scriptorium: rows of shelves of rotten books ---------------------------------------------------------------
	for _, z in { 85, 91 } do
		Kit.block(f, 42, TF, z - 0.6, 57, TF + 9, z + 0.6, C.WoodDark, Enum.Material.Wood)
		for k = 0, 3 do
			for _ = 1, 7 do
				Kit.deco(
					f,
					Vector3.new(rng:NextNumber(0.3, 0.7), rng:NextNumber(0.9, 1.6), 1.4),
					Kit.CF(
						rng:NextNumber(42.5, 56.5),
						TF + 1.2 + k * 2.1,
						z + (if rng:NextNumber() < 0.5 then -0.9 else 0.9)
					) * CFrame.Angles(0, 0, rng:NextNumber(-0.3, 0.3)),
					Color3.fromRGB(70, 40, 30):Lerp(Color3.fromRGB(40, 50, 40), rng:NextNumber()),
					Enum.Material.Fabric
				)
			end
		end
	end
	out.TempleDesk = Kit.block(f, 41, TF, 68, 47, TF + 3, 72, C.WoodDark, Enum.Material.Wood)
	for _ = 1, 8 do
		Kit.deco(
			f,
			Vector3.new(1.4, 0.05, 1.9),
			Kit.CF(rng:NextNumber(40, 56), TF + 0.03, rng:NextNumber(67, 82))
				* CFrame.Angles(0, rng:NextNumber() * 6, 0),
			Color3.fromRGB(176, 164, 130),
			Enum.Material.SmoothPlastic
		)
	end
	Wards.add(f, { pos = W(52, TF, 74), radius = 4.4, kind = "Circle", zone = "Temple" })
	Kit.scrawl(
		f,
		Kit.CF(57.9, TF + 6, 78) * CFrame.Angles(0, math.rad(90), 0),
		Vector2.new(10, 1.8),
		"IT IS FASTER IN THE DARK",
		C.BloodWet
	)

	-- Sanctum ----------------------------------------------------------------------------------------------------
	Kit.block(f, -14, TF, 130, 14, TF + 2.4, 146, C.TempleDark, Enum.Material.Basalt)
	Kit.block(f, -14, TF, 127.5, 14, TF + 1.2, 130, C.TempleDark, Enum.Material.Basalt)
	idol(f, Kit.CF(0, TF + 2.4, 140))
	Wards.add(f, { pos = W(0, TF, 121), radius = 6.5, kind = "Brazier", zone = "Temple", shadows = true })
	for _ = 1, 4 do
		Kit.candleCluster(f, W(rng:NextNumber(-12, 12), TF + 2.4, rng:NextNumber(131, 135)), rng, 4, 0.8, true)
	end
	local dais = Kit.part(
		f,
		Vector3.new(0.5, 0.5, 0.5),
		Kit.CF(0, TF + 4, 132),
		Color3.new(),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false }
	)
	Kit.flameLight(dais, nil, 16, 0.9, false, 0.12)
	-- The stair hole: a low parapet on three sides, open to the north where the ramp comes up.
	Kit.block(f, -6, TF, 148, -4, TF + 3, 180, C.TempleDark, Enum.Material.Limestone)
	Kit.block(f, 4, TF, 148, 6, TF + 3, 180, C.TempleDark, Enum.Material.Limestone)
	Kit.block(f, -6, TF, 148, 6, TF + 3, 150, C.TempleDark, Enum.Material.Limestone)
	-- The slab that used to hide it, shoved aside.
	Kit.part(
		f,
		Vector3.new(9, 1, 12),
		Kit.CF(12, TF + 0.5, 166) * CFrame.Angles(0, math.rad(12), math.rad(4)),
		C.TempleStone,
		Enum.Material.Limestone
	)
	Wards.add(f, { pos = W(-14, TF, 184), radius = 4.5, kind = "Circle", zone = "Temple" })
	for _, x in { -18, 18 } do
		for _, z in { 160, 176 } do
			column(f, x, z, WALL_H - 2)
		end
	end
	Kit.scrawl(f, Kit.CF(0, TF + 12, 189.9), Vector2.new(20, 2.6), "WE CALLED. IT ANSWERED. FORGIVE US.", C.BloodWet)
	for _ = 1, 4 do
		Kit.robeHeap(f, Kit.CF(rng:NextNumber(-24, 24), TF, rng:NextNumber(150, 188)), rng)
	end

	-- Outside: forecourt, steps and statues ----------------------------------------------------------------------------
	local COURT = 15.8
	Kit.block(f, -32, 11.5, 8, 32, COURT, 36, C.TempleDark, Enum.Material.Cobblestone)
	-- A ramp from the forecourt up to the door sill.
	local a, b = W(0, COURT, 28), W(0, TF, 36.2)
	Kit.part(
		f,
		Vector3.new(20, 1, (b - a).Magnitude + 0.4),
		CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -0.5, 0),
		C.TempleDark,
		Enum.Material.Limestone
	)
	for k = 1, 4 do
		Kit.deco(
			f,
			Vector3.new(19.8, 0.3, 0.5),
			CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, 0.12, -((b - a).Magnitude / 2) + k * 1.7),
			C.TempleStone,
			Enum.Material.Limestone
		)
	end
	statue(f, Kit.CF(-22, COURT, 30) * CFrame.Angles(0, math.rad(20), 0), false)
	statue(f, Kit.CF(22, COURT, 30) * CFrame.Angles(0, math.rad(-20), 0), true)
	for _, x in { -16, 16 } do
		Wards.add(f, { pos = W(x, COURT, 20), radius = 5, kind = "Brazier", zone = "Island" })
	end
	-- A carved lintel over the doors: a horned skull with ember eyes.
	local lintel = Kit.part(f, Vector3.new(20, 3, 1), Kit.CF(0, TF + 21.5, 36.6), C.TempleDark, Enum.Material.Limestone)
	Kit.part(
		f,
		Vector3.new(3, 3.4, 1.2),
		lintel.CFrame * CFrame.new(0, 0, -0.4),
		C.Bone:Lerp(C.TempleStone, 0.5),
		Enum.Material.Limestone
	)
	for _, s in { -1, 1 } do
		Kit.deco(
			f,
			Vector3.new(0.5, 0.5, 0.2),
			lintel.CFrame * CFrame.new(s * 0.6, 0.4, -1.05),
			C.Sigil,
			Enum.Material.Neon
		)
		Kit.limb(
			f,
			(lintel.CFrame * CFrame.new(s * 1.2, 1.4, -0.6)).Position,
			(lintel.CFrame * CFrame.new(s * 4.5, 3.4, -0.6)).Position,
			0.6,
			C.TempleDark,
			Enum.Material.Limestone
		)
	end
	for _ = 1, 10 do
		vine(f, W(rng:NextNumber(-36, 36), roofY + 1, 37), rng:NextNumber(5, 16))
	end

	-- Silhouette: a bell tower over the sanctum, pylons by the doors, battlements, buttresses ------
	local dark = C.TempleDark
	Kit.block(f, -10, roofY, 156, 10, roofY + 24, 176, dark, Enum.Material.Limestone)
	Kit.block(f, -8, roofY + 24, 158, 8, roofY + 28, 174, C.TempleStone, Enum.Material.Limestone)
	Kit.block(f, -5, roofY + 28, 161, 5, roofY + 32, 171, dark, Enum.Material.Limestone)
	-- Slit windows with a dim red glow inside: you can see the tower from anywhere on the island.
	for _, face in { { 0, -10.05, 0 }, { 0, 10.05, math.pi }, { -10.05, 0, math.pi / 2 }, { 10.05, 0, -math.pi / 2 } } do
		for _, dx in { -4, 4 } do
			local cf = Kit.CF(face[1], roofY + 16, 166 + face[2]) * CFrame.Angles(0, face[3], 0) * CFrame.new(dx, 0, 0)
			Kit.deco(
				f,
				Vector3.new(1, 6, 0.2),
				cf,
				Color3.fromRGB(120, 24, 16),
				Enum.Material.Neon,
				{ Transparency = 0.35 }
			)
		end
	end
	local spireBase = W(0, roofY + 32, 166)
	Kit.limb(f, spireBase, spireBase + Vector3.new(0, 9, 0), 1.2, dark, Enum.Material.Basalt)
	for _, sgn in { -1, 1 } do
		local a1 = spireBase + Vector3.new(0, 5, 0)
		local b1 = a1 + Vector3.new(sgn * 4, 5, 0)
		local c1 = b1 + Vector3.new(sgn * 1.5, 4, 0)
		Kit.limb(f, a1, b1, 0.6, dark, Enum.Material.Basalt)
		Kit.limb(f, b1, c1, 0.45, dark, Enum.Material.Basalt)
		Kit.limb(f, b1, b1 + Vector3.new(sgn * 2.5, 1.5, 0), 0.35, dark, Enum.Material.Basalt)
	end
	for _, sgn in { -1, 1 } do
		-- Ends 0.2 inside the front wall (z 37..40): flush with its inner face, the two
		-- faces z-fought on the nave side.
		Kit.block(f, sgn * 12, TF - 1, 33, sgn * 18, TF + 32, 39.8, dark, Enum.Material.Limestone)
		Kit.block(f, sgn * 12.5, TF + 32, 33.5, sgn * 17.5, TF + 35, 39.5, C.TempleStone, Enum.Material.Limestone)
		local top = W(sgn * 15, TF + 35, 36.5)
		Kit.limb(f, top, top + Vector3.new(sgn * 2.5, 4, 0), 0.6, dark, Enum.Material.Basalt)
		Kit.limb(f, top, top + Vector3.new(-sgn * 1, 4.5, 0), 0.5, dark, Enum.Material.Basalt)
	end
	-- Battlements along the hall's roof edge, some fallen.
	local function merlons(x0: number, z0: number, x1: number, z1: number)
		local len = math.max(math.abs(x1 - x0), math.abs(z1 - z0))
		for d = 2, len - 2, 6 do
			if rng:NextNumber() < 0.78 then
				local t = d / len
				local x, z = x0 + (x1 - x0) * t, z0 + (z1 - z0) * t
				Kit.block(
					f,
					x - 1.5,
					roofY + 2,
					z - 1.5,
					x + 1.5,
					roofY + 2 + rng:NextNumber(2, 3.2),
					z + 1.5,
					dark,
					Enum.Material.Limestone
				)
			end
		end
	end
	merlons(-38, 38, 38, 38)
	merlons(-38, 38, -38, 124)
	merlons(38, 38, 38, 124)
	-- Buttresses down the outside walls.
	for _, z in { 48, 112, 121 } do
		for _, sgn in { -1, 1 } do
			Kit.block(f, sgn * 39, TF - 3, z - 1.5, sgn * 42, TF + 20, z + 1.5, dark, Enum.Material.Limestone)
		end
	end
	for _, z in { 138, 154, 170, 186 } do
		for _, sgn in { -1, 1 } do
			Kit.block(f, sgn * 31, TF, z - 1.5, sgn * 34, TF + 17, z + 1.5, dark, Enum.Material.Limestone)
		end
	end

	-- More places to hide (Hides): robe presses in the scriptorium, the vestry and the narthex,
	-- shrouded alcoves on both sanctum walls. (+Z is toward the sanctum; +X east.)
	local FACE_N, FACE_E, FACE_W = math.pi, -math.pi / 2, math.pi / 2
	local stone = C.TempleStone
	Hides.wardrobe(f, Kit.CF(56.7, TF, 68.5) * CFrame.Angles(0, FACE_W, 0), lockers, "Scriptorium")
	Hides.wardrobe(f, Kit.CF(-54, TF, 67.3) * CFrame.Angles(0, FACE_N, 0), lockers, "Vestry")
	Hides.wardrobe(f, Kit.CF(34.7, TF, 50) * CFrame.Angles(0, FACE_W, 0), lockers, "Narthex")
	Hides.alcove(f, Kit.CF(-26.5, TF, 156) * CFrame.Angles(0, FACE_E, 0), lockers, "Sanctum", stone)
	Hides.alcove(f, Kit.CF(26.5, TF, 140) * CFrame.Angles(0, FACE_W, 0), lockers, "Sanctum", stone)

	-- Spots and nodes -------------------------------------------------------------------------------------------------------
	out.HammerSpots = {
		Kit.CF(-47, TF + 3.05, 81) * CFrame.Angles(0, 0.6, 0),
		Kit.CF(50, TF, 88) * CFrame.Angles(0, -0.4, 0),
		Kit.CF(9, TF + 2.45, 133.5) * CFrame.Angles(0, 1.2, 0),
		Kit.CF(-20, TF, 50) * CFrame.Angles(0, 2, 0),
	}
	out.TempleSaltSpots = { Kit.CF(-56, TF, 90) }
	out.TempleTinderSpots = { Kit.CF(44, TF + 3.05, 70) }
	out.TempleCoinSpots = { W(-9, TF + 2.8, 134), W(9.5, TF + 2.8, 136), W(-50, TF + 3.6, 82), W(30, TF + 0.8, 58) }
	out.Nodes.Temple = {
		W(-22, TF + 2, 47),
		W(22, TF + 2, 47),
		W(0, TF + 2, 62),
		W(-27, TF + 2, 88),
		W(27, TF + 2, 88),
		W(-27, TF + 2, 120),
		W(0, TF + 2, 104),
		W(48, TF + 2, 79),
		W(-20, TF + 2, 150),
		W(20, TF + 2, 150),
		W(18, TF + 2, 184),
		W(0, TF + 2, 186),
	}
end

return Temple
