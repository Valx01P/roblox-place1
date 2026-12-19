-- ModuleScript → Server.Nights.Career.Neighborhood.Casino
-- The casino (kind "Casino", tier 6; the owner, 2026-12-18: "a huge casino somewhere, like really
-- big inside and spacious ... there will be vaults somewhere, a cage for the cashier that's needs
-- to be unlocked, some vaults, like you can do a casino heist, maybe a glass roof, the casino will
-- be two stories high, huge building"). An invented house, the Starfall: no real one's name or look.
--
-- IT IS A PLACE TO WALK ROUND AND TO ROB, NOT TO PLAY IN. Roblox forbids a playable game of
-- chance, with the game's money as with any other, so its tables, wheels and machines are
-- furniture (Neighborhood/CasinoLooks): none has a prompt, none takes a stake, none pays. Its
-- bar pours soft drinks. Don't add a way to bet here.
--
--   • Outside: a paved forecourt off the road with a drop-off loop round a fountain and palms,
--     parking bays either side, the porte-cochère (a canopy on four pillars, lit underneath, the
--     house's sign on its front), steps up to three glass doors standing open; a second sign on
--     the roof; at the back a loading dock, a roller shutter and the locked service door.
--   • The hall (88 × 70, two storeys): the gaming floor under an atrium 60 × 40 with a pitched
--     glass roof (24 panes that break: CareerWindow); half-round card tables, wheel tables, long
--     tables and oval ones with their seats, the bar island in the middle, banks of machines
--     under the galleries; twelve pillars; two stairs up to the mezzanine that rings the atrium
--     behind a balustrade.
--   • West wing: the restrooms and the machine hall; upstairs the lounge.
--   • East wing: the security office (locked), the cashier's cage (three barred teller windows
--     and a barred, locked door), the count room behind it (steel door), the vault lobby;
--     upstairs the high-limit room and the manager's office (locked; a safe).
--   • The back strip (one storey): the service bay, and the vault corridor with three vaults
--     behind vault doors (Key_CareerVault: no pick, a long burn), two safes in each.
--   • It is open all night (Career/Residents' OPEN): dealers, a cashier, a barman and guests
--     (house.crowd), and nobody minds a visitor until there is trouble or they are seen in a
--     staff-only room (its inside boxes' `Staff`). 9 cameras, 7 guard routes.
-- Plot frame (LandmarkKit): local -Z faces the street. Layout is for the minimum plot, 220 × 200.
-- Everything upstairs and overhead is laid in tiles and panels of 24 studs or less, each on a
-- wall or a pillar, so Career/Demolish can bring any of it down.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Looks = require(script.Parent.CasinoLooks)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local ShopLooks = require(script.Parent.ShopLooks)

local Casino = {}

-- The casino itself. false: Casino.build builds nothing and returns nil (no building, no people,
-- no loot; `night career casino stand` says it's off).
Casino.ON = true
Casino.SIZE = Vector2.new(220, 200) -- the smallest plot it fits
Casino.NAME = "STARFALL"

local M = Parts.M
local C = Parts.C
local K = Kit.C
local LC = Looks.C
local rgb = Color3.fromRGB

local FLOOR = 1.4 -- the ground floor above the ground
local H1 = 13 -- the ground storey's walls
local SLAB = 1.0
local F2 = FLOOR + H1 + SLAB -- 15.4, the mezzanine
local H2 = 12
local ROOF = F2 + H2 -- 27.4, the roof's underside
local RT = 0.8 -- the roof's thickness
local BX = 70 -- outside walls at x = ±70
local FZ, MZ, BZ = -30, 40, 70 -- the front wall, the two-storey block's back, the back strip's back
local HALL = 44 -- the hall's side walls at x = ±44
local VX, VZ0, VZ1 = 30, -12, 28 -- the atrium's void
local RIDGE_Z, RIDGE_H = 8, 6 -- the glass roof's ridge, and its rise over its kerb
local CORR = 48 -- the vault corridor: z MZ..CORR; the vaults behind it
local SVC = -10 -- the service bay is west of this, the vaults east
local IN = 0.4
local STAIRS = {
	{ r = { x0 = 10, x1 = 30, z0 = 22, z1 = 28 }, dir = "+x" },
	{ r = { x0 = -30, x1 = -10, z0 = 22, z1 = 28 }, dir = "-x" },
}
local STEPS = 16

local SAND = rgb(204, 188, 158) -- the outside
local CREAM = rgb(132, 96, 72) -- the hall's walls: a warm panelling (pale ones glared under its lamps)
local WINE = rgb(112, 34, 44)
local NAVY = rgb(30, 44, 78)
local GOLD = rgb(214, 172, 84)
local GREY = rgb(120, 118, 112) -- the staff rooms' walls
local VAULT = rgb(104, 106, 110)
local WARM = rgb(255, 196, 138)
local STONE = rgb(186, 166, 136) -- the pillars' marble
local STAR = rgb(214, 160, 96) -- a sign's star (neon is as bright as its colour)
local DARK = rgb(62, 52, 48) -- the floors' and ceilings' marble
local POT = { pot = rgb(60, 56, 58), leaf = rgb(52, 104, 56) }

type S = {
	b: Kit.B,
	house: { [string]: any },
	shell: Folder,
	inner: Folder,
	grounds: Folder,
	crowd: { { [string]: any } },
	floorLoot: { CFrame },
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A floor or a roof in tiles, nx by nz of them over the rectangle.
local function tiles(
	s: S,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	yTop: number,
	th: number,
	nx: number,
	nz: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	for i = 1, nx do
		for j = 1, nz do
			Kit.box(
				s.b,
				s.shell,
				x0 + (x1 - x0) * (i - 1) / nx,
				x0 + (x1 - x0) * i / nx,
				yTop - th,
				yTop,
				z0 + (z1 - z0) * (j - 1) / nz,
				z0 + (z1 - z0) * j / nz,
				color,
				material,
				{ Name = name }
			)
		end
	end
end

-- The storey over the hall and its wings with the atrium left open: the mezzanine, and the roof.
local function ring(s: S, yTop: number, th: number, color: Color3, material: Enum.Material, name: string)
	local e = 0.25 -- (over the hall's walls)
	tiles(s, -HALL - e, HALL + e, FZ - IN, VZ0, yTop, th, 6, 1, color, material, name)
	tiles(s, -HALL - e, HALL + e, VZ1, MZ + IN, yTop, th, 6, 1, color, material, name)
	for _, sx in { -1, 1 } do
		tiles(s, sx * VX, sx * (HALL + e), VZ0, VZ1, yTop, th, 1, 3, color, material, name)
		tiles(s, sx * (HALL + e), sx * (BX + IN), FZ - IN, MZ + IN, yTop, th, 2, 5, color, material, name)
	end
end

-- A steel work table (LandmarkLooks') with nx by nz loot spots on it.
-- A strongroom rack (CasinoLooks.rack) at local (x, y, z) turned to `yaw`: two spots on its
-- middle shelf and two on the upper into `loot`, the bottom shelf's (marked "shelfrack/big")
-- into `big`.
local function cashRack(s: S, x: number, y: number, z: number, yaw: number, loot: { CFrame }, big: { CFrame })
	local cf = Kit.cf(s.b, x, y, z, yaw)
	Looks.rack(s.inner, cf, 6)
	for _, h in { Looks.RACK[2], Looks.RACK[3] } do
		for _, dx in { -1.5, 1.5 } do
			table.insert(loot, cf * CFrame.new(dx, h, 0))
		end
	end
	table.insert(big, cf * CFrame.new(0, Looks.RACK[1], 0))
	Kit.mark(big, "shelfrack/big")
end

local function worktable(
	s: S,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	nx: number,
	nz: number,
	loot: { CFrame }
)
	local b = s.b
	if not LandmarkLooks.table(s.inner, Kit.cf(b, x, y, z), w, d, { color = rgb(60, 62, 66), metal = true }) then
		Kit.box(b, s.inner, x - w / 2, x + w / 2, y + 2.75, y + 3, z - d / 2, z + d / 2, K.Steel, M.Metal, {
			Name = "Table",
		})
		Kit.box(b, s.inner, x - w / 2 + 0.3, x + w / 2 - 0.3, y, y + 2.75, z - 0.3, z + 0.3, K.Steel, M.Metal, {
			Name = "TableLeg",
		})
	end
	Kit.grid(Kit.cf(b, x, y + 3, z), w - 1.2, d - 0.8, nx, nz, loot, b.rng)
	Kit.mark(loot, "table", nx * nz)
end

-- A table of `kind` (CasinoLooks') at local (x, z) turned `yaw`, its seats round it (`seats`:
-- how many of its places, default all; `chair`: club chairs, else stools) and its dealer's
-- place noted for the crowd.
local function gameTable(
	s: S,
	kind: string,
	x: number,
	y: number,
	z: number,
	yaw: number,
	felt: Color3?,
	seats: number?,
	chair: boolean?
)
	local cf = Kit.cf(s.b, x, y, z, yaw)
	Looks.stamp(kind, s.inner, cf, felt)
	for i, p in Looks.SEATS[kind] do
		if seats and i > seats then
			break
		end
		local at = cf * Vector3.new(p[1], 0, p[2])
		Looks.stamp(if chair then "chair" else "stool", s.inner, CFrame.lookAt(at, cf.Position))
	end
	local d = Looks.DEALER[kind]
	local at = cf * Vector3.new(d[1], 0, d[2])
	table.insert(s.crowd, { cf = CFrame.lookAt(at, cf.Position), role = "guest", name = "a dealer" })
end

-- A bank of machines along z from z0, `n` a row at 2.7 studs, two rows back to back about the
-- line x. A stool at every other one.
local ACCENTS = { rgb(214, 60, 70), rgb(70, 130, 220), rgb(232, 180, 60), rgb(140, 80, 200) }
local function machines(s: S, x: number, y: number, z0: number, n: number)
	for _, f in { -1, 1 } do
		for i = 1, n do
			local z = z0 + (i - 1) * 2.7
			local cf = Kit.cf(s.b, x + f * 0.98, y, z, -f * math.pi / 2)
			Looks.stamp("machine", s.inner, cf, ACCENTS[(i + (if f > 0 then 1 else 0)) % #ACCENTS + 1])
			if (i + (if f > 0 then 0 else 1)) % 2 == 0 then
				Looks.stamp("stool", s.inner, cf * CFrame.new(0, 0, -2.1) * CFrame.Angles(0, math.pi, 0), LC.FeltRed)
			end
		end
	end
end

local function guest(s: S, x: number, y: number, z: number, tx: number, tz: number, name: string?)
	table.insert(s.crowd, { cf = Kit.facing(s.b, x, y, z, tx, tz), role = "guest", name = name or "a guest" })
end

-- A hanging light: CasinoLooks' chandelier from the ceiling at local (x, y, z), lit.
local function chandelier(
	s: S,
	x: number,
	y: number,
	z: number,
	dia: number,
	drop: number,
	range: number,
	bright: number
)
	local m = Looks.chandelier(s.inner, Kit.cf(s.b, x, y, z), dia, drop)
	local bulb = m.PrimaryPart
	if bulb then
		s.b.lights += 1
		Parts.pointLight(bulb, range, bright, WARM, false)
	end
end

-- Outside -------------------------------------------------------------------------------------------------

local function outside(s: S)
	local b, grounds = s.b, s.grounds
	local W, D = b.size.X, b.size.Y
	local curbL = b.frame:PointToObjectSpace(s.house.curb.Position)
	local roadEdge = math.clamp(curbL.Z + 5.5, -D / 2 - 30, -D / 2)
	local LX = W / 2 - 4 -- the forecourt's half width
	local LZ0, LZ1 = -D / 2 + 2, -40 -- its depth

	-- The forecourt: asphalt, with a paved walk along the front of the building.
	for _, sx in { -1, 1 } do
		Kit.slab(b, grounds, sx * LX, 0, LZ0, LZ1, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Forecourt" })
		Kit.slab(b, grounds, sx * (BX + 2), 0, LZ1, FZ - IN, 0.2, 1.2, K.Paving, M.Concrete, nil, { Name = "Walk" })
	end
	if roadEdge < LZ0 - 0.5 then
		for _, x in { -52, 52 } do
			Kit.slab(b, grounds, x - 10, x + 10, roadEdge, LZ0, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, {
				Name = "Apron",
			})
		end
	end
	-- The drop-off loop's island: a kerbed bed with the fountain and four palms.
	local IZ = -76
	Kit.box(b, grounds, -22, 22, 0.2, 0.7, IZ - 9, IZ + 9, K.PaleStone, M.Concrete, { Name = "Island" })
	Kit.dbox(b, grounds, -21.4, 21.4, 0.7, 0.76, IZ - 8.4, IZ + 8.4, rgb(86, 120, 70), M.Grass)
	Parts.disc(grounds, Kit.pos(b, 0, 1.3, IZ), 10, 1.2, K.PaleStone, M.Concrete).Name = "Fountain"
	local water = Parts.disc(grounds, Kit.pos(b, 0, 1.93, IZ), 9, 0.06, K.Water, M.Glass)
	water.Transparency = 0.3
	water.CanCollide = false
	water.CastShadow = false
	Kit.column(b, grounds, 0, 1.9, IZ, 3.6, 1.0, K.PaleStone, M.Concrete)
	Parts.disc(grounds, Kit.pos(b, 0, 5.6, IZ), 3.2, 0.4, K.PaleStone, M.Concrete)
	OutLooks.fountain(grounds, Kit.cf(b, 0, 0.7, IZ), 10, K.PaleStone)
	for _, p in { { -16, IZ - 4 }, { 16, IZ - 4 }, { -16, IZ + 4 }, { 16, IZ + 4 } } do
		Looks.stamp("palm", grounds, Kit.cf(b, p[1], 0.7, p[2], p[1] * 0.3 + p[2]), K.PaleStone)
	end
	-- Palms along the front walk.
	for _, x in { -62, -46, -30, 30, 46, 62 } do
		Looks.stamp("palm", grounds, Kit.cf(b, x, 0.2, FZ - 5.4, x), K.PaleStone)
	end
	-- Parking: bays either side of the loop in two rows, with wheel stops; a lamp post a side.
	for _, sx in { -1, 1 } do
		for row, z in { -90, -52 } do
			local nose = if row == 1 then -1 else 1 -- (the front row noses to the road, the back to the walk)
			for i = 0, 6 do
				local x = sx * (40 + i * 10)
				if math.abs(x) < LX - 2 then
					Kit.stripe(b, grounds, x - 0.2, x + 0.2, z - 6, z + 6, 0.2)
					if math.abs(x) + 10 < LX - 2 then
						OutLooks.wheelStop(grounds, Kit.cf(b, x + sx * 5, 0.2, z + nose * 5.2), 4.4)
					end
				end
			end
		end
		Kit.lampPost(b, grounds, sx * 66, -71, 16, Vector3.new(-sx, 0, 0), 60, 1.4, { glow = C.Bulb, color = C.Warm })
	end

	-- The steps and the landing.
	Kit.box(b, s.shell, -18, 18, -0.6, FLOOR, -38, FZ - IN, K.PaleStone, M.Marble, { Name = "Landing" })
	Kit.box(b, s.shell, -18, 18, -0.6, 0.93, -39.5, -38, K.PaleStone, M.Marble, { Name = "Step" })
	Kit.box(b, s.shell, -18, 18, -0.6, 0.47, -41, -39.5, K.PaleStone, M.Marble, { Name = "Step" })
	Looks.carpet(s.shell, Kit.cf(b, 0, FLOOR, -34.2), 20, 7, WINE, GOLD)
	-- The porte-cochère: four pillars, a canopy in four tiles, lit strips and a lamp under it.
	local CY, CT = 14, 1.4 -- its underside, its thickness
	local CZ0, CZ1 = -64, FZ - IN - 0.4
	local half = (CZ1 - CZ0) / 2
	for _, sx in { -1, 1 } do
		for _, z in { -61, -45 } do
			Looks.pillar(s.shell, Kit.cf(b, sx * 21, 0.2, z), 2.4, CY - 0.2, K.Marble)
		end
		for _, z in { CZ0, CZ0 + half } do
			Kit.box(b, s.shell, sx * 24, 0, CY, CY + CT, z, z + half, rgb(238, 232, 220), M.SmoothPlastic, {
				Name = "Canopy",
			})
			for _, dz in { 3, 12 } do
				Kit.dbox(b, s.shell, sx * 20, sx * 2, CY - 0.08, CY, z + dz, z + dz + 0.5, rgb(200, 150, 96), M.Neon, {
					Name = "LightBox",
				})
			end
			Kit.dbox(b, s.shell, sx * 24.2, sx * 23.8, CY - 0.3, CY + CT + 0.3, z, z + half, GOLD, M.Metal)
		end
	end
	Kit.bulb(b, s.shell, 0, CY - 0.4, -47, 46, 1.1, { size = Vector3.new(2.4, 0.3, 2.4), name = "CanopyLamp" })
	-- The sign on the canopy's front: a dark board with lit lettering between two lit rules and a
	-- star at each end.
	local ink = rgb(24, 22, 30)
	local board = Kit.box(b, s.shell, -19, 19, CY + CT, CY + CT + 5.4, CZ0 - 0.1, CZ0 + 0.5, ink, M.SmoothPlastic, {
		Name = "Sign",
	})
	Looks.lettering(board, Enum.NormalId.Front, Casino.NAME .. "  CASINO", GOLD, true)
	for _, y in { CY + CT + 0.2, CY + CT + 5.2 } do
		Kit.dbox(b, s.shell, -19, 19, y - 0.12, y + 0.12, CZ0 - 0.2, CZ0 - 0.08, GOLD, M.Neon, { Name = "LightBox" })
	end
	for _, sx in { -1, 1 } do
		Looks.star(s.shell, Kit.cf(b, sx * 21.6, CY + CT + 2.7, CZ0 - 0.1), 2.2, STAR)
	end
	-- The front's dressing: stone pilasters between the windows, and a lit gold line on a stone
	-- band along the top of the ground storey.
	local PZ0 = FZ - IN
	for _, sx in { -1, 1 } do
		for _, x in { 31.5, 42.5, 51, 60, 69 } do
			local px = sx * x
			Kit.box(b, s.shell, px - 1.1, px + 1.1, 0.2, FLOOR + 1.0, PZ0 - 0.9, PZ0, K.PaleStone, M.Concrete, {
				Name = "PilasterBase",
			})
			Kit.box(b, s.shell, px - 0.8, px + 0.8, FLOOR + 1.0, FLOOR + H1 - 0.6, PZ0 - 0.6, PZ0, STONE, M.Marble, {
				Name = "Pilaster",
			})
			Kit.box(b, s.shell, px - 1.1, px + 1.1, FLOOR + H1 - 0.6, FLOOR + H1, PZ0 - 0.9, PZ0, GOLD, M.Metal, {
				Name = "PilasterCap",
			})
		end
		for _, x0 in { 24.4, 47.5 } do
			local x1 = if x0 < 30 then 47.5 else BX + IN
			Kit.box(
				b,
				s.shell,
				sx * x0,
				sx * x1,
				FLOOR + H1,
				FLOOR + H1 + 0.9,
				PZ0 - 0.7,
				PZ0,
				K.PaleStone,
				M.Concrete,
				{
					Name = "Band",
				}
			)
			Kit.dbox(
				b,
				s.shell,
				sx * x0,
				sx * x1,
				FLOOR + H1 + 0.3,
				FLOOR + H1 + 0.6,
				PZ0 - 0.8,
				PZ0 - 0.7,
				STAR,
				M.Neon,
				{
					Name = "LightBox",
				}
			)
		end
	end
	-- The roof sign: the name again, larger, on posts over the front parapet.
	local RY = ROOF + RT
	local big = Kit.box(b, s.shell, -24, 24, RY + 2.4, RY + 10.4, FZ + 1.6, FZ + 2.2, ink, M.SmoothPlastic, {
		Name = "Sign",
	})
	Looks.lettering(big, Enum.NormalId.Front, Casino.NAME, rgb(255, 214, 120), true)
	for _, y in { RY + 2.6, RY + 10.2 } do
		Kit.dbox(b, s.shell, -24, 24, y - 0.15, y + 0.15, FZ + 1.46, FZ + 1.6, rgb(255, 120, 150), M.Neon, {
			Name = "LightBox",
		})
	end
	for _, x in { -20, -7, 7, 20 } do
		Kit.box(
			b,
			s.shell,
			x - 0.3,
			x + 0.3,
			RY,
			RY + 2.4,
			FZ + 1.6,
			FZ + 2.2,
			K.DarkAlu,
			M.Metal,
			{ Name = "SignPost" }
		)
		Parts.beam(s.shell, Kit.pos(b, x, RY + 8, FZ + 2.2), Kit.pos(b, x, RY, FZ + 7), 0.3, 0.3, K.DarkAlu, M.Metal, {
			Name = "SignStay",
			CanCollide = false,
		})
	end
	for _, sx in { -1, 1 } do
		Looks.star(s.shell, Kit.cf(b, sx * 28, RY + 6.4, FZ + 1.7), 3.2, STAR)
	end

	-- The roadside sign: a pylon at the forecourt's front edge, taller than the trees, the name lit
	-- on both its faces under a star (the owner, 2026-12-18: "i couldnt find the casino").
	local PZ, PY = LZ0 + 3, 34
	for _, x in { -6, 6 } do
		Kit.box(b, grounds, x - 0.7, x + 0.7, -0.6, PY, PZ - 0.7, PZ + 0.7, K.DarkAlu, M.Metal, { Name = "Pylon" })
	end
	local face = Kit.box(b, grounds, -9, 9, PY, PY + 10, PZ - 0.5, PZ + 0.5, ink, M.SmoothPlastic, { Name = "Sign" })
	Looks.lettering(face, Enum.NormalId.Front, Casino.NAME .. "\nCASINO", rgb(255, 214, 120), true)
	Looks.lettering(face, Enum.NormalId.Back, Casino.NAME .. "\nCASINO", rgb(255, 214, 120), true)
	for _, y in { PY - 0.3, PY + 10.3 } do
		Kit.dbox(b, grounds, -9.3, 9.3, y - 0.3, y + 0.3, PZ - 0.6, PZ + 0.6, rgb(255, 120, 150), M.Neon, {
			Name = "LightBox",
		})
	end
	for _, sz in { -1, 1 } do
		Looks.star(grounds, Kit.cf(b, 0, PY + 13.6, PZ + sz * 0.1), 3, STAR)
	end

	-- The back: a yard, the loading dock with its steps, a roller shutter, bins, a wall pack.
	Kit.slab(b, grounds, -BX - 2, BX + 2, BZ + IN, BZ + 26, 0.2, 1.2, K.Asphalt, M.Asphalt, nil, { Name = "Yard" })
	Kit.box(b, s.shell, -66, -30, -0.6, FLOOR, BZ + IN, BZ + 7, K.Concrete, M.Concrete, { Name = "Dock" })
	for i = 1, 2 do
		Kit.box(b, s.shell, -30, -30 + i * 1.4, -0.6, FLOOR - i * 0.47, BZ + IN, BZ + 5, K.Concrete, M.Concrete, {
			Name = "Step",
		})
	end
	Kit.dbox(b, s.shell, -62, -48, FLOOR, FLOOR + 10, BZ + IN, BZ + IN + 0.2, rgb(120, 124, 128), M.DiamondPlate, {
		Name = "Shutter",
	})
	Kit.dbox(b, s.shell, -62.4, -47.6, FLOOR + 10, FLOOR + 10.8, BZ + IN, BZ + IN + 0.5, K.DarkAlu, M.Metal)
	for _, x in { -66, -30 } do
		if not OutLooks.bollard(grounds, Kit.cf(b, x, 0.2, BZ + 9), 3.4, 0.6, C.Yellow) then
			Kit.column(b, grounds, x, 0.2, BZ + 9, 3.4, 0.6, C.Yellow, M.Metal)
		end
	end
	local green = rgb(52, 84, 62)
	for _, x in { -18, -8 } do
		if not OutLooks.dumpster(grounds, Kit.cf(b, x, 0.2, BZ + IN + 1.8), 6, 2.8, 4.2, green, true) then
			Kit.box(b, grounds, x - 3, x + 3, 0.2, 4.4, BZ + IN + 0.4, BZ + IN + 3.2, green, M.Metal, {
				Name = "Dumpster",
			})
		end
	end
	Kit.wallPack(b, s.shell, Vector3.new(-36, FLOOR + 10.6, BZ + IN + 0.4), Vector3.new(0, 0, 1), 46, 1.2)
end

-- The building: floors, walls, the mezzanine, the stairs, the roofs -----------------------------------------

local function win(c: number, w: number, bottom: number, top: number): Kit.Op
	return { c = c, w = w, kind = "window", bottom = bottom, top = top }
end

local function door(c: number, label: string, o: { [string]: any }): Kit.Op
	local op: { [string]: any } = { c = c, w = 4.4, kind = "door", label = label }
	for k, v in o do
		op[k] = v
	end
	return op :: any
end

local STEEL = rgb(118, 122, 128)

local function walls(s: S)
	local b, shell = s.b, s.shell
	-- The ground storey: one box over the hall, its wings and the back strip.
	local front: { Kit.Op } = {}
	for _, x in { -36, -27, -18, 18, 27, 36 } do
		table.insert(front, win(x, 6, 1.4, 11))
	end
	for _, x in { -7, 0, 7 } do
		table.insert(
			front,
			door(x, "Casino door", { w = 5.4, style = "glass", doorKind = "Front", top = 10, startOpen = true })
		)
	end
	Kit.shell(b, 0, (FZ + BZ) / 2, 2 * BX, BZ - FZ, FLOOR, H1, 0, SAND, M.Concrete, CREAM, {
		front = front,
		back = {
			door(-40, "Service door", { style = "steel", doorKind = "Back", key = Kit.KEY, leaf = STEEL, top = 8 }),
		},
		left = { win(8, 6, 4, 10.6), win(20, 6, 4, 10.6), win(32, 6, 4, 10.6) },
		right = {},
	})
	-- The hall's side walls. West: the restrooms' doors and three arches to the machine hall.
	Kit.wall(b, {
		a = V(-HALL, FZ),
		b = V(-HALL, MZ),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		inset = IN,
		color = CREAM,
		ops = {
			door(-23.5, "Restroom", { w = 4, swing = -1, leaf = LC.Wood }),
			door(-10.5, "Restroom", { w = 4, swing = -1, leaf = LC.Wood }),
			{ c = 6, w = 9, kind = "arch", top = 10.5 },
			{ c = 18, w = 9, kind = "arch", top = 10.5 },
			{ c = 30, w = 9, kind = "arch", top = 10.5 },
		},
	})
	-- East: the security office, the cage's three teller windows (barred, a ledge under each) and
	-- its barred door.
	local brass = LC.Brass
	Kit.wall(b, {
		a = V(HALL, FZ),
		b = V(HALL, MZ),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		inset = IN,
		t = 0.8,
		color = CREAM,
		ops = {
			door(-20, "Security office", { style = "steel", key = Kit.KEY, leaf = STEEL, swing = 1, inside = 1 }),
			{ c = -4, w = 5, kind = "gap", bottom = 3.6, top = 8.6 },
			{ c = 4, w = 5, kind = "gap", bottom = 3.6, top = 8.6 },
			{ c = 12, w = 5, kind = "gap", bottom = 3.6, top = 8.6 },
			door(20, "Cage door", { style = "bars", key = Kit.KEY, swing = 1, inside = 1, top = 8.6 }),
		},
		onOpening = function(op: Kit.Op, info: Kit.OpeningInfo)
			if op.kind ~= "gap" then
				return
			end
			local m = Parts.model("TellerWindow", shell)
			m:SetAttribute("PropLook", "build")
			-- (the bars stop short of the ledge: a slot to pass a bag under, too low to climb through)
			for i = 0, 8 do
				local x = -info.w / 2 + 0.25 + i * (info.w - 0.5) / 8
				Parts.part(m, Vector3.new(0.16, info.h - 0.7, 0.16), info.cf * CFrame.new(x, 0.35, 0), brass, M.Metal, {
					Name = "Bars",
					CastShadow = false,
				})
			end
			m.PrimaryPart = Parts.part(
				m,
				Vector3.new(info.w, 0.2, 0.3),
				info.cf * CFrame.new(0, -info.h / 2 + 0.7, 0),
				brass,
				M.Metal,
				{ Name = "Bars" }
			)
			Parts.deco(
				m,
				Vector3.new(info.w + 0.6, 0.3, 2.0),
				info.cf * CFrame.new(0, -info.h / 2 - 0.15, 0),
				rgb(36, 34, 36),
				M.Marble,
				{ Name = "Ledge" }
			)
		end,
	})
	-- The west wing's rooms.
	for _, z in { -17, -4 } do
		Kit.wall(b, { a = V(-BX + IN, z), b = V(-HALL - 0.25, z), y0 = FLOOR, h = H1, floor = 0, color = CREAM })
	end
	-- The east wing's: the security office | the cage and the count room | the vault lobby.
	Kit.wall(b, { a = V(HALL + 0.4, -10), b = V(BX - IN, -10), y0 = FLOOR, h = H1, floor = 0, t = 0.8, color = GREY })
	Kit.wall(b, {
		a = V(HALL + 0.4, 24),
		b = V(BX - IN, 24),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		t = 0.8,
		color = GREY,
		ops = { door(51, "Vault lobby", { style = "steel", key = Kit.KEY, leaf = STEEL, swing = 1, inside = 1 }) },
	})
	Kit.wall(b, {
		a = V(58, -9.6),
		b = V(58, 23.6),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		t = 0.8,
		color = GREY,
		ops = { door(7, "Count room", { style = "steel", key = Kit.KEY, leaf = STEEL, swing = 1, inside = 1 }) },
	})
	-- The back of the hall: the staff door to the service bay, the way from the vault lobby to
	-- the vault corridor.
	Kit.wall(b, {
		a = V(-BX + IN, MZ),
		b = V(BX - IN, MZ),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		t = 1.0,
		color = CREAM,
		mat = M.Concrete,
		ops = {
			door(-27, "Staff door", { key = Kit.KEY, leaf = STEEL, swing = 1, inside = 1 }),
			{ c = 57, w = 6, kind = "arch", top = 9 },
		},
	})
	-- The back strip: the service bay | the vault corridor, and the three vaults off it.
	Kit.wall(b, {
		a = V(SVC, MZ + 0.5),
		b = V(SVC, BZ - IN),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		t = 1.2,
		color = VAULT,
		mat = M.Concrete,
		ops = { door(44, "Vault corridor", { style = "steel", key = Kit.KEY, leaf = STEEL, swing = 1, inside = 1 }) },
	})
	local vaultDoors: { Kit.Op } = {}
	for _, x in { 5, 32.5, 57.5 } do
		table.insert(
			vaultDoors,
			door(x, "Vault door", {
				w = 5,
				style = "steel",
				doorKind = "Vault",
				key = Kit.KEY_VAULT,
				swing = 1,
				inside = 1,
				top = 8,
			})
		)
	end
	Kit.wall(b, {
		a = V(SVC + 0.6, CORR),
		b = V(BX - IN, CORR),
		y0 = FLOOR,
		h = H1,
		floor = 0,
		t = 1.6,
		color = VAULT,
		mat = M.Concrete,
		ops = vaultDoors,
	})
	for _, x in { 20, 45 } do
		Kit.wall(b, {
			a = V(x, CORR + 0.8),
			b = V(x, BZ - IN),
			y0 = FLOOR,
			h = H1,
			floor = 0,
			t = 1.2,
			color = VAULT,
			mat = M.Concrete,
		})
	end

	-- The upper storey: over the hall and its wings only.
	local upFront: { Kit.Op } = {}
	for _, x in { -57, -30, -15, 15, 30, 57 } do
		table.insert(upFront, win(x, 6, 2.4, 9.6))
	end
	local upBack: { Kit.Op } = {}
	for _, x in { -57, -20, 20, 57 } do
		table.insert(upBack, win(x, 6, 2.4, 9.6))
	end
	Kit.shell(b, 0, (FZ + MZ) / 2, 2 * BX, MZ - FZ, F2, H2, 1, SAND, M.Concrete, CREAM, {
		front = upFront,
		back = upBack,
		left = { win(-18, 6, 2.4, 9.6), win(5, 6, 2.4, 9.6), win(28, 6, 2.4, 9.6) },
		right = { win(-13, 6, 2.4, 9.6), win(27, 6, 2.4, 9.6) },
	})
	Kit.wall(b, {
		a = V(-HALL, FZ),
		b = V(-HALL, MZ),
		y0 = F2,
		h = H2,
		floor = 1,
		inset = IN,
		color = CREAM,
		ops = {
			{ c = -18, w = 9, kind = "arch", top = 9.6 },
			{ c = 5, w = 9, kind = "arch", top = 9.6 },
			{ c = 28, w = 9, kind = "arch", top = 9.6 },
		},
	})
	Kit.wall(b, {
		a = V(HALL, FZ),
		b = V(HALL, MZ),
		y0 = F2,
		h = H2,
		floor = 1,
		inset = IN,
		color = CREAM,
		ops = {
			{ c = -18, w = 7, kind = "arch", top = 9.6 },
			{ c = 2, w = 7, kind = "arch", top = 9.6 },
			door(27, "Manager's office", { key = Kit.KEY, leaf = LC.Wood, swing = 1, inside = 1 }),
		},
	})
	Kit.wall(b, { a = V(HALL + 0.25, 14), b = V(BX - IN, 14), y0 = F2, h = H2, floor = 1, color = CREAM })
end

local function structure(s: S)
	local b, shell = s.b, s.shell
	Kit.slab(b, shell, -BX - IN, BX + IN, FZ - IN, BZ + IN, FLOOR - SLAB, 1.2, K.Stone, M.Concrete, nil, {
		Name = "Foundation",
	})
	b.model.PrimaryPart = shell:FindFirstChild("Foundation") :: BasePart
	Kit.slab(b, shell, -BX - IN, BX + IN, FZ - IN, BZ + IN, FLOOR, SLAB, rgb(78, 66, 60), M.Marble)
	walls(s)

	-- The mezzanine and the roof, in tiles; the back strip's roof.
	ring(s, F2, SLAB, DARK, M.Marble, "Floor2")
	ring(s, ROOF + RT, RT, DARK, M.SmoothPlastic, "Roof")
	tiles(s, -BX - IN, BX + IN, MZ + IN, BZ + IN, F2, SLAB, 10, 2, rgb(96, 94, 90), M.Concrete, "Roof")
	-- Parapets round both.
	local RY = ROOF + RT
	local function parapet(x0: number, x1: number, z0: number, z1: number, y: number, h: number)
		Kit.box(b, shell, x0, x1, y, y + h, z0, z1, K.PaleStone, M.Concrete, { Name = "Parapet" })
	end
	for _, sx in { -1, 1 } do
		local x0, x1 = sx * (BX + IN) - 0.4, sx * (BX + IN) + 0.4
		for i = 1, 4 do
			local z0 = FZ + (MZ - FZ) * (i - 1) / 4
			parapet(x0, x1, z0, z0 + (MZ - FZ) / 4, RY, 1.8)
		end
		for i = 1, 2 do
			local z0 = MZ + 0.8 + (BZ - MZ - 0.8) * (i - 1) / 2
			parapet(x0, x1, z0, z0 + (BZ - MZ - 0.8) / 2, F2, 1.4)
		end
	end
	for i = 1, 8 do
		local x0 = -BX - 0.8 + (2 * BX + 1.6) * (i - 1) / 8
		local x1 = x0 + (2 * BX + 1.6) / 8
		parapet(x0, x1, FZ - IN - 0.4, FZ - IN + 0.4, RY, 1.8)
		parapet(x0, x1, MZ + IN - 0.4, MZ + IN + 0.4, RY, 1.8)
		parapet(x0, x1, BZ + IN - 0.4, BZ + IN + 0.4, F2, 1.4)
	end

	-- The pillars round the atrium, floor to roof: they carry the mezzanine's edge and the roof's.
	local pillars =
		{ { -VX, VZ0 }, { -10, VZ0 }, { 10, VZ0 }, { VX, VZ0 }, { -VX, VZ1 }, { -8, VZ1 }, { 8, VZ1 }, { VX, VZ1 } }
	for _, z in { 1.3, 14.7 } do
		table.insert(pillars, { -VX, z })
		table.insert(pillars, { VX, z })
	end
	for _, p in pillars do
		Looks.pillar(shell, Kit.cf(b, p[1], FLOOR, p[2]), 2.2, ROOF - FLOOR, STONE)
	end

	-- The two stairs, floor to mezzanine, along the atrium's back edge; a wall under that edge
	-- beside each (the stair's far side), a banister on the near one.
	local wood = LC.Wood
	for _, st in STAIRS do
		local r = st.r
		Kit.stairs(b, shell, r, FLOOR, F2, st.dir, STEPS, STONE, M.Marble, true, nil, { kerb = 0.5 })
		Kit.banister(b, shell, r, r.z0 - 0.2, FLOOR, F2, st.dir, STEPS, 3.2, wood)
		local foot, top = if st.dir == "+x" then r.x0 else r.x1, if st.dir == "+x" then r.x1 else r.x0
		Parts.beam(
			shell,
			Kit.pos(b, foot, FLOOR + 3.2, r.z0 - 0.2),
			Kit.pos(b, top, F2 + 3.2, r.z0 - 0.2),
			0.35,
			0.35,
			wood,
			M.Wood,
			{ Name = "Banister", CanCollide = false, CastShadow = false }
		)
		local mid = (r.x0 + r.x1) / 2
		local lo, hi = math.min(foot, top), math.max(foot, top)
		for _, x in { { lo + 1.2, mid }, { mid, hi - 1.2 } } do
			Kit.box(b, shell, x[1], x[2], FLOOR, F2 - SLAB, VZ1 + 0.1, VZ1 + 0.7, CREAM, M.SmoothPlastic, {
				Name = "Wall",
			})
		end
	end
	-- The balustrade round the atrium, in bays, open at the heads of the stairs.
	local function bays(ax: number, az: number, bx: number, bz: number, n: number)
		for i = 1, n do
			local p = Kit.pos(b, ax + (bx - ax) * (i - 1) / n, F2, az + (bz - az) * (i - 1) / n)
			local q = Kit.pos(b, ax + (bx - ax) * i / n, F2, az + (bz - az) * i / n)
			Looks.balustrade(shell, p, q, i == n)
		end
	end
	bays(-VX + 1.2, VZ0 + 0.3, VX - 1.2, VZ0 + 0.3, 5)
	bays(-VX + 1.2, VZ1 - 0.3, VX - 1.2, VZ1 - 0.3, 5)
	for _, sx in { -1, 1 } do
		bays(sx * (VX - 0.3), VZ0 + 1.2, sx * (VX - 0.3), 21.6, 3)
	end
end

-- The atrium's glass roof: a kerb round the opening, a ridge, rafters and purlins, and on each
-- slope twelve panes that break (CareerWindow). The gable ends are glass too (they don't).
local function glassRoof(s: S)
	local b, shell = s.b, s.shell
	local alu = K.DarkAlu
	local RY = ROOF + RT
	local CURB = RY + 1.0
	for _, z in { VZ0, VZ1 } do
		for i = -1, 1 do
			Kit.box(b, shell, i * 20.6 - 10.3, i * 20.6 + 10.3, RY, CURB, z - 0.5, z + 0.5, K.PaleStone, M.Concrete, {
				Name = "Kerb",
			})
		end
	end
	local glass = { Name = "Gable", Transparency = 0.5, CastShadow = false }
	for _, sx in { -1, 1 } do
		for i = 0, 1 do
			local z0 = VZ0 + 0.5 + i * 19.5
			Kit.box(b, shell, sx * VX - 0.5, sx * VX + 0.5, RY, CURB, z0, z0 + 19.5, K.PaleStone, M.Concrete, {
				Name = "Kerb",
			})
		end
		Parts.wedge(
			shell,
			Vector3.new(0.3, RIDGE_H, RIDGE_Z - VZ0),
			Kit.cf(b, sx * VX, CURB + RIDGE_H / 2, (VZ0 + RIDGE_Z) / 2),
			C.Glass,
			M.Glass,
			table.clone(glass)
		)
		Parts.wedge(
			shell,
			Vector3.new(0.3, RIDGE_H, VZ1 - RIDGE_Z),
			Kit.cf(b, sx * VX, CURB + RIDGE_H / 2, (VZ1 + RIDGE_Z) / 2, math.pi),
			C.Glass,
			M.Glass,
			table.clone(glass)
		)
	end
	local top = CURB + RIDGE_H
	for i = -1, 1 do
		Kit.box(b, shell, i * 20 - 10, i * 20 + 10, top - 0.3, top + 0.3, RIDGE_Z - 0.3, RIDGE_Z + 0.3, alu, M.Metal, {
			Name = "Ridge",
		})
	end
	for _, eave in { VZ0, VZ1 } do
		local e = Vector3.new(0, CURB, eave)
		local r = Vector3.new(0, top, RIDGE_Z)
		local dir = (r - e).Unit
		local len = (r - e).Magnitude
		for i = 0, 6 do
			local x = -VX + i * 10
			Parts.beam(shell, Kit.pos(b, x, e.Y, e.Z), Kit.pos(b, x, r.Y, r.Z), 0.5, 0.5, alu, M.Metal, {
				Name = "Rafter",
			})
		end
		local mid = e + dir * (len / 2)
		for i = -1, 1 do
			Kit.box(
				b,
				shell,
				i * 20 - 10,
				i * 20 + 10,
				mid.Y - 0.2,
				mid.Y + 0.2,
				mid.Z - 0.2,
				mid.Z + 0.2,
				alu,
				M.Metal,
				{
					Name = "Purlin",
				}
			)
		end
		for row = 0, 1 do
			local c = e + dir * (len * (row + 0.5) / 2)
			for i = 0, 5 do
				local p = Kit.pos(b, -VX + 5 + i * 10, c.Y, c.Z)
				local cf = CFrame.lookAt(p, p + b.frame:VectorToWorldSpace(dir)) * CFrame.new(0, 0.32, 0)
				local pane = Parts.part(b.windowsFolder, Vector3.new(9.6, 0.2, len / 2 - 0.3), cf, C.Glass, M.Glass, {
					Name = "Skylight",
					Transparency = 0.6,
					CastShadow = false,
				})
				CollectionService:AddTag(pane, "CareerWindow")
				pane:SetAttribute("HouseId", b.id)
				pane:SetAttribute("Floor", 1)
				pane:SetAttribute("Inward", -cf.UpVector)
				table.insert(s.house.windows, pane)
			end
		end
	end
end

-- The gaming floor ---------------------------------------------------------------------------------------------

local function gamingFloor(s: S)
	local b, inner = s.b, s.inner
	local Y = FLOOR
	-- Carpets: the atrium's, the lobby's, one under each gallery.
	Looks.carpet(inner, Kit.cf(b, 0, Y, 5), 56, 30, WINE, GOLD)
	Looks.carpet(inner, Kit.cf(b, 0, Y, -21), 80, 13, NAVY, GOLD)
	for _, sx in { -1, 1 } do
		Looks.carpet(inner, Kit.cf(b, sx * 36.5, Y, 8), 10, 36, NAVY, GOLD)
	end
	Looks.carpet(inner, Kit.cf(b, 0, Y, 34), 80, 8, NAVY, GOLD)

	-- Half-round card tables in a row across the front of the atrium, their players' side to the doors.
	for _, x in { -22, -11, 11, 22 } do
		gameTable(s, "half", x, Y, -6, 0, LC.Felt)
	end
	-- A wheel table either side, its players' side to the middle.
	gameTable(s, "wheel", -21, Y, 5, -math.pi / 2, nil, 3)
	gameTable(s, "wheel", 21, Y, 5, math.pi / 2, nil, 3)
	-- Two long tables and an oval one across the back; two more ovals under the back gallery.
	gameTable(s, "long", -19, Y, 16.2, 0, LC.FeltRed, 4, true)
	gameTable(s, "long", 19, Y, 16.2, 0, LC.FeltRed, 4, true)
	gameTable(s, "oval", 0, Y, 18, 0, LC.FeltBlue, nil, true)
	gameTable(s, "oval", -16, Y, 34.2, 0, LC.Felt, nil, true)
	gameTable(s, "oval", 16, Y, 34.2, 0, LC.Felt, nil, true)

	-- The bar: an island of counters round the back shelf, open at its east end; stools along
	-- its front. Soft drinks only.
	local BC = 6.5
	local counterLook =
		{ color = LC.Wood, material = M.Wood, top = rgb(36, 34, 36), topMaterial = M.Marble, inlay = LC.Brass }
	local function counter(x: number, z: number, yaw: number, w: number)
		if not ShopLooks.counter(inner, Kit.cf(b, x, Y, z, yaw), w, 1.6, 3.6, counterLook) then
			local alongX = math.abs(math.sin(yaw)) < 0.5
			local hx, hz = if alongX then w / 2 else 0.8, if alongX then 0.8 else w / 2
			Kit.box(b, inner, x - hx, x + hx, Y, Y + 3.6, z - hz, z + hz, LC.Wood, M.Wood, { Name = "Counter" })
		end
	end
	counter(-4, BC - 3.9, 0, 8)
	counter(4, BC - 3.9, 0, 8)
	counter(-4, BC + 3.9, math.pi, 8)
	counter(4, BC + 3.9, math.pi, 8)
	counter(-7.2, BC, math.pi / 2, 6.2)
	counter(7.2, BC + 1.6, -math.pi / 2, 3)
	Looks.backBar(inner, Kit.cf(b, -0.6, Y, BC), 10, ShopLooks.goods)
	for i = -2, 2 do
		Looks.stamp("stool", inner, Kit.cf(b, i * 2.8, Y, BC - 5.6, math.pi), LC.Wood)
	end
	for _, x in { -5, 5 } do
		table.insert(s.floorLoot, Kit.cf(b, x, Y + 3.6, BC - 3.9))
		Kit.mark(s.floorLoot, "counter")
	end
	table.insert(s.crowd, { cf = Kit.facing(b, 2, Y, BC - 2.2, 2, BC - 6), role = "guest", name = "the barman" })
	-- A lit frame over the bar on four brass posts.
	for _, sz in { -1, 1 } do
		Kit.dbox(
			b,
			inner,
			-8,
			8,
			Y + 9.6,
			Y + 9.9,
			BC + sz * 4.45 - 0.15,
			BC + sz * 4.45 + 0.15,
			rgb(200, 150, 96),
			M.Neon,
			{
				Name = "Glow",
			}
		)
		for _, sx in { -1, 1 } do
			Kit.dbox(
				b,
				inner,
				sx * 7.9 - 0.1,
				sx * 7.9 + 0.1,
				Y + 3.6,
				Y + 9.6,
				BC + sz * 4.45 - 0.1,
				BC + sz * 4.45 + 0.1,
				LC.Brass,
				M.Metal
			)
		end
	end

	-- Machines: banks under the side galleries, and the west wing's machine hall (two double
	-- rows on a carpet).
	machines(s, -36, Y, -8, 4)
	machines(s, -36, Y, 8, 4)
	machines(s, 35, Y, -8, 3)
	machines(s, 35, Y, 7, 3)
	Looks.carpet(inner, Kit.cf(b, -57, Y, 18), 22, 40, WINE, GOLD)
	machines(s, -61.5, Y, 7, 8)
	machines(s, -52, Y, 7, 8)

	-- The lobby: a rope line to the doors, plants, a pair of seats either side.
	for _, sx in { -1, 1 } do
		local last: Vector3? = nil
		for _, z in { -27, -22.5, -18 } do
			local cf = Kit.cf(b, sx * 11.5, Y, z)
			Looks.stamp("stanchion", inner, cf)
			local top = cf.Position + Vector3.new(0, 3.1, 0)
			if last then
				Looks.rope(inner, last, top)
			end
			last = top
		end
		LandmarkLooks.planter(inner, Kit.cf(b, sx * 13.6, Y, -28.4), POT)
		LandmarkLooks.planter(inner, Kit.cf(b, sx * 42, Y, -28.4), POT)
		Looks.stamp("chair", inner, Kit.cf(b, sx * 22, Y, -27.6, math.pi), WINE)
		Looks.stamp("chair", inner, Kit.cf(b, sx * 25.2, Y, -27.6, math.pi), WINE)
	end
	-- The queue at the teller windows.
	for _, z in { -8, 0, 8, 16 } do
		Looks.stamp("stanchion", inner, Kit.cf(b, 40.6, Y, z))
	end
	for _, z in { -8, 8 } do
		Looks.rope(inner, Kit.pos(b, 40.6, Y + 3.1, z), Kit.pos(b, 40.6, Y + 3.1, z + 8))
	end

	-- The restrooms: three stalls and two basins each, tiled.
	for i, z0 in { FZ, -17 } do
		local z1 = if i == 1 then -17 else -4
		Kit.dbox(b, inner, -BX + IN, -HALL - 0.25, Y, Y + 0.04, z0 + IN, z1 - 0.25, K.Lino, M.SmoothPlastic, {
			Name = "Tiles",
		})
		for k = 0, 2 do
			local x = -BX + IN + 2.2 + k * 4.2
			Kit.piece(b, inner, "toilet", x, Y, z0 + IN + 1.4, math.pi)
			Kit.box(b, inner, x + 2.0, x + 2.2, Y + 0.6, Y + 7, z0 + IN, z0 + IN + 5, STEEL, M.SmoothPlastic, {
				Name = "Partition",
			})
		end
		for k = 0, 1 do
			Kit.piece(b, inner, "vanity", -HALL - 4 - k * 5, Y, z1 - 0.25 - 1.0, 0)
		end
	end

	-- Who's about (they stand: the tables are furniture).
	guest(s, -22, Y, -11.4, -22, -6)
	guest(s, 11, Y, -11.4, 11, -6)
	guest(s, 17, Y, 6, 21, 6)
	guest(s, -2.8, Y, -0.6, -2.8, 3)
	guest(s, 5.6, Y, -0.6, 5.6, 3)
	guest(s, -19, Y, 11, -19, 16)
	guest(s, 3, Y, 13, 3, 18)
	guest(s, -32.6, Y, -3.6, -36, -3.6)
	guest(s, -56, Y, 14.1, -52, 14.1)
	guest(s, 38.6, Y, 4, 44, 4)
	guest(s, -6, Y, -20, 0, -10)
	guest(s, 25.5, Y, 36, 16, 34.2)

	Kit.room(b, "gaming floor", 0, s.floorLoot)
	Kit.corner(b, -HALL + 1.6, Y, MZ - 1.6)
	Kit.corner(b, HALL - 1.6, Y, FZ + 1.6)
	Kit.corner(b, -BX + 1.6, Y, MZ - 1.6)
end

-- The staff side: the security office, the cage, the count room, the vaults, the service bay -----------------

local function staffRooms(s: S)
	local b, inner = s.b, s.inner
	local Y = FLOOR
	-- The security office: the monitors, a desk, a rack.
	local secLoot: { CFrame } = {}
	if
		not ShopLooks.cctv(inner, Kit.cf(b, BX - IN - 1.2, Y, -20, math.pi / 2), 8, { -3, -1.2, 0.6, 2.4 }, C.DarkWood)
	then
		Kit.box(b, inner, BX - IN - 2.3, BX - IN, Y + 2.5, Y + 2.7, -24, -16, C.DarkWood, M.Wood, {
			Name = "MonitorDesk",
		})
	end
	table.insert(secLoot, Kit.cf(b, BX - IN - 1.4, Y + 2.7, -15.4, math.pi / 2))
	local desk = Kit.piece(b, inner, "desk", 52, Y, -12.2, 0)
	Kit.add(secLoot, desk.loot)
	local rack = Kit.piece(b, inner, "shelfrack", 56, Y, FZ + IN + 1.0, math.pi, { w = 6 })
	Kit.add(secLoot, rack.loot, 2)
	Kit.room(b, "security office", 0, secLoot)
	Kit.corner(b, HALL + 2, Y, FZ + 2)

	-- The cage: a counter behind the teller windows with a till at each, a cash cabinet along the
	-- back wall, a safe.
	local cageLoot: { CFrame } = {}
	local counterLook =
		{ color = LC.Wood, material = M.Wood, top = rgb(36, 34, 36), topMaterial = M.Marble, inlay = LC.Brass }
	for _, z in { -4, 4, 12 } do
		if not ShopLooks.counter(inner, Kit.cf(b, HALL + 2.2, Y, z, math.pi / 2), 7.6, 1.8, 3.4, counterLook) then
			Kit.box(b, inner, HALL + 1.3, HALL + 3.1, Y, Y + 3.4, z - 3.8, z + 3.8, LC.Wood, M.Wood, {
				Name = "Counter",
			})
		end
		-- (a till: a drawer unit with a lit display)
		Kit.box(
			b,
			inner,
			HALL + 1.7,
			HALL + 2.9,
			Y + 3.4,
			Y + 3.9,
			z + 1.2,
			z + 2.6,
			rgb(40, 40, 44),
			M.SmoothPlastic,
			{
				Name = "Till",
			}
		)
		Kit.dbox(b, inner, HALL + 2.6, HALL + 2.7, Y + 3.9, Y + 4.5, z + 1.5, z + 2.3, rgb(90, 200, 150), M.Neon, {
			Name = "Screen",
		})
		table.insert(cageLoot, Kit.cf(b, HALL + 2.3, Y + 3.9, z + 1.9, -math.pi / 2))
		Kit.mark(cageLoot, "register")
		table.insert(cageLoot, Kit.cf(b, HALL + 2.3, Y + 3.4, z - 1.4, -math.pi / 2))
		Kit.mark(cageLoot, "counter")
	end
	if not LandmarkLooks.cabinet(inner, Kit.cf(b, 56.6, Y, -2, math.pi / 2), 12, 2, 3.4, LC.Wood, {}) then
		Kit.box(b, inner, 55.6, 57.6, Y, Y + 3.4, -8, 4, LC.Wood, M.Wood, { Name = "Cabinet" })
	end
	for i = 0, 4 do
		table.insert(cageLoot, Kit.cf(b, 56.6, Y + 3.4, -7 + i * 2.5, math.pi / 2))
		Kit.mark(cageLoot, "cabinet")
	end
	Kit.safe(b, inner, 55.6, Y, 21, math.pi / 2)
	table.insert(s.crowd, { cf = Kit.facing(b, HALL + 4.6, Y, 4, HALL, 4), role = "guest", name = "the cashier" })
	Kit.room(b, "cashier cage", 0, cageLoot)
	Kit.corner(b, 56, Y, -8.6)

	-- The count room: two counting tables, racks of trays, a safe.
	local countLoot: { CFrame } = {}
	local countBig: { CFrame } = {}
	worktable(s, 63.5, Y, -3, 5, 3, 3, 2, countLoot)
	worktable(s, 63.5, Y, 13, 5, 3, 3, 2, countLoot)
	for _, z in { -5, 15 } do
		cashRack(s, BX - IN - 1.0, Y, z, math.pi / 2, countLoot, countBig)
	end
	Kit.safe(b, inner, 61, Y, 21.6, 0)
	Kit.room(b, "count room", 0, countLoot, {}, countBig)
	Kit.corner(b, 60, Y, -8.6)

	-- The vault lobby: bare, a bench.
	Kit.piece(b, inner, "bench", 64, Y, 26.2, 0, { w = 6 })
	Kit.room(b, "vault lobby", 0, {})

	-- The vaults: a rack on each side wall, two steel tables, two plinths, two safes at the back.
	local bounds = { { SVC + 0.6, 19.4, "vault one" }, { 20.6, 44.4, "vault two" }, { 45.6, BX - IN, "vault three" } }
	for _, v in bounds do
		local x0, x1 = v[1] :: number, v[2] :: number
		local mid = (x0 + x1) / 2
		local loot: { CFrame } = {}
		for _, z in { 58 } do
			for _, sx in { -1, 1 } do
				local x = if sx < 0 then x0 + 1.0 else x1 - 1.0
				cashRack(s, x, Y, z, sx * math.pi / 2, loot, loot)
			end
		end
		worktable(s, mid, Y, 55, 6, 3, 3, 2, loot)
		worktable(s, mid, Y, 62, 6, 3, 3, 2, loot)
		-- (and a low steel plinth in each back corner, stacked)
		for _, x in { x0 + 3.4, x1 - 3.4 } do
			Kit.box(b, inner, x - 2, x + 2, Y, Y + 1.2, 64.4, 67.4, rgb(70, 72, 76), M.Metal, { Name = "Plinth" })
			Kit.grid(Kit.cf(b, x, Y + 1.2, 65.9), 3.2, 2.2, 2, 2, loot, b.rng)
			Kit.mark(loot, "table", 4)
		end
		for _, sx in { -1, 1 } do
			Kit.safe(b, inner, mid + sx * 3.4, Y, BZ - IN - 1.9, 0, 1.15)
		end
		Kit.dbox(b, inner, x0, x1, Y, Y + 0.04, CORR + 0.8, BZ - IN, rgb(92, 94, 98), M.DiamondPlate, {
			Name = "VaultFloor",
		})
		Kit.room(b, v[3] :: string, 0, loot)
		Kit.corner(b, x0 + 1.6, Y, BZ - 2)
	end

	-- The service bay: stock on racks, a workbench, boxes, a pallet.
	local svcLoot: { CFrame } = {}
	local svcBig: { CFrame } = {}
	for _, x in { -62, -18 } do
		local r = Kit.piece(b, inner, "shelfrack", x, Y, MZ + 1.6, math.pi, { w = 6 })
		Kit.add(svcLoot, r.loot, 2)
		Kit.add(svcBig, r.big, 1)
	end
	local wb = Kit.piece(b, inner, "workbench", SVC - 1.8, Y, 60, math.pi / 2, { w = 6 })
	Kit.add(svcLoot, wb.loot, 1)
	local card = rgb(170, 140, 98)
	if not LandmarkLooks.storedBoxes(inner, Kit.cf(b, -66, Y, 62, -math.pi / 2), 3, 3, 2.4, card) then
		Kit.box(b, inner, -68, -65, Y, Y + 2.4, 60.5, 63.5, card, M.Cardboard, { Name = "Boxes" })
	end
	ShopLooks.pallet(inner, Kit.cf(b, -50, Y, 62))
	Kit.room(b, "service bay", 0, svcLoot, {}, svcBig)
	Kit.corner(b, -BX + 2, Y, BZ - 2)
end

-- Upstairs: the mezzanine, the lounge, the high-limit room, the manager's office -----------------------------

local function upstairs(s: S)
	local b, inner = s.b, s.inner
	local Y = F2
	-- The mezzanine: runners, seats looking over the rail.
	for _, x in { -30, -10, 10, 30 } do
		Looks.carpet(inner, Kit.cf(b, x, Y, -21), 19, 12, WINE, GOLD)
	end
	for _, sx in { -1, 1 } do
		for _, z in { -2, 16 } do
			Looks.carpet(inner, Kit.cf(b, sx * 37, Y, z), 9, 17, WINE, GOLD)
		end
		Looks.stamp("chair", inner, Kit.cf(b, sx * 20, Y, -15, math.pi), NAVY)
		Looks.stamp("chair", inner, Kit.cf(b, sx * 16.6, Y, -15, math.pi), NAVY)
		LandmarkLooks.planter(inner, Kit.cf(b, sx * 42, Y, FZ + 2), POT)
	end
	Kit.room(b, "mezzanine", 1, {})
	Kit.corner(b, -HALL + 1.6, Y, MZ - 1.6)
	Kit.corner(b, HALL - 1.6, Y, MZ - 1.6)

	-- The lounge (west): three groups of sofas round low tables, a carpet under each.
	local loungeLoot: { CFrame } = {}
	for _, z in { -18, 5, 28 } do
		Looks.carpet(inner, Kit.cf(b, -57, Y, z), 20, 16, NAVY, GOLD)
		Kit.piece(b, inner, "sofa", -57, Y, z + 5, 0, { w = 7 })
		Kit.piece(b, inner, "sofa", -57, Y, z - 5, math.pi, { w = 7 })
		local t = Kit.piece(b, inner, "coffeetable", -57, Y, z, 0)
		Kit.add(loungeLoot, t.loot, 1)
		Kit.mark(loungeLoot, "table")
		Looks.stamp("chair", inner, Kit.cf(b, -64, Y, z, -math.pi / 2), WINE)
	end
	Kit.room(b, "lounge", 1, loungeLoot)
	Kit.corner(b, -BX + 1.6, Y, FZ + 1.6)

	-- The high-limit room (east, front): two long tables, a sideboard.
	local highLoot: { CFrame } = {}
	Looks.carpet(inner, Kit.cf(b, 57, Y, -8.5), 22, 23, WINE, GOLD)
	gameTable(s, "long", 57, Y, -19, 0, LC.Felt, nil, true)
	gameTable(s, "long", 57, Y, 2, 0, LC.Felt, nil, true)
	for _, z in { -19, 2 } do
		table.insert(highLoot, Kit.cf(b, 60, Y + 3.1, z - 0.6))
		Kit.mark(highLoot, "table")
	end
	if not LandmarkLooks.cabinet(inner, Kit.cf(b, 57, Y, 12.75, math.pi), 10, 2, 3.2, LC.Wood, {}) then
		Kit.box(b, inner, 52, 62, Y, Y + 3.2, 11.75, 13.75, LC.Wood, M.Wood, { Name = "Cabinet" })
	end
	for _, x in { 54, 60 } do
		table.insert(highLoot, Kit.cf(b, x, Y + 3.2, 12.75, math.pi))
		Kit.mark(highLoot, "cabinet")
	end
	guest(s, 57, Y, -24.6, 57, -19)
	Kit.room(b, "high-limit room", 1, highLoot)
	Kit.corner(b, BX - 1.6, Y, FZ + 1.6)

	-- The manager's office (east, back; locked): a desk, shelves, the safe.
	local office = Kit.furnish(b, inner, "office", HALL, BX, 14, MZ, Y, 1, {
		{ x0 = BX - IN - 4, x1 = BX - IN, z0 = MZ - IN - 4.4, z1 = MZ - IN },
	})
	Kit.safe(b, inner, BX - IN - 1.7, Y, MZ - IN - 2.2, math.pi / 2)
	Kit.room(b, "manager's office", 1, office.loot, {}, office.big)
	Kit.corner(b, HALL + 1.6, Y, 15.6)
end

-- Lights, inside boxes, cameras, guards' routes -------------------------------------------------------------

local function lights(s: S)
	local b, inner = s.b, s.inner
	local c1, c2 = FLOOR + H1, ROOF
	-- (Few and low: a hall of pale stone under fifty bright lamps was a white glare. The rooms are
	-- dark-floored and warm-walled, and each lamp is dim enough for the felt and the carpet to read.)
	local function lamp(x: number, y: number, z: number, range: number, cold: boolean?, shadows: boolean?)
		Kit.ceiling(b, inner, x, y, z, range, {
			color = if cold then rgb(224, 226, 232) else WARM,
			brightness = if cold then 0.55 else 0.7,
			shadows = shadows == true,
		})
	end
	-- The atrium: three chandeliers from the glass roof's ridge.
	local ridge = ROOF + RT + 1.0 + RIDGE_H - 0.3
	chandelier(s, 0, ridge, RIDGE_Z, 9, 11, 46, 0.9)
	chandelier(s, -19, ridge, RIDGE_Z, 6, 9, 40, 0.75)
	chandelier(s, 19, ridge, RIDGE_Z, 6, 9, 40, 0.75)
	-- Under the galleries.
	for _, x in { -27, 0, 27 } do
		lamp(x, c1, -21, 30)
	end
	for _, sx in { -1, 1 } do
		lamp(sx * 37, c1, 8, 30)
	end
	for _, x in { -22, 22 } do
		lamp(x, c1, 34, 28)
	end
	-- The west wing.
	lamp(-57, c1, 9, 30)
	lamp(-57, c1, 29, 30)
	lamp(-57, c1, -23.5, 20, true, true)
	lamp(-57, c1, -10.5, 20, true, true)
	-- The staff side.
	lamp(57, c1, -20, 26, true, true)
	lamp(51, c1, 6, 28, false, true)
	lamp(64, c1, 6, 26, true, true)
	lamp(57, c1, 32, 24, true)
	lamp(30, c1, 44, 36, true)
	lamp(5, c1, 59, 28, true, true)
	lamp(32.5, c1, 59, 28, true, true)
	lamp(57.5, c1, 59, 28, true, true)
	lamp(-40, c1, 55, 40, true)
	-- Upstairs.
	lamp(-24, c2, -21, 34)
	lamp(24, c2, -21, 34)
	lamp(0, c2, 34, 34)
	chandelier(s, -57, c2, -18, 4, 2, 32, 0.8)
	chandelier(s, -57, c2, 16.5, 4, 2, 34, 0.8)
	chandelier(s, 57, c2, -8.5, 5, 3, 34, 0.8)
	lamp(57, c2, 27, 26, false, true)
end

local function services(s: S)
	local b = s.b
	local c1, c2 = FLOOR + H1, ROOF
	-- Inside boxes: the public floor, and the staff's rooms (`Staff`: Career/Residents' open
	-- house stops at their doors).
	local staff = { Staff = true }
	local g1 = F2 - SLAB
	Kit.inside(b, -HALL, HALL, FLOOR, g1, FZ + IN, MZ, 0)
	Kit.inside(b, -VX, VX, g1, ROOF + RT + RIDGE_H, VZ0, VZ1, 0) -- (the atrium's air, and the stairs' upper halves)
	Kit.inside(b, -BX + IN, -HALL, FLOOR, g1, FZ + IN, MZ, 0)
	Kit.inside(b, HALL, BX - IN, FLOOR, g1, FZ + IN, MZ, 0, staff)
	Kit.inside(b, -BX + IN, BX - IN, FLOOR, g1, MZ, BZ - IN, 0, staff)
	Kit.inside(b, -HALL, HALL, F2, ROOF, FZ + IN, VZ0, 1)
	Kit.inside(b, -HALL, HALL, F2, ROOF, VZ1, MZ - IN, 1)
	for _, sx in { -1, 1 } do
		Kit.inside(b, sx * VX, sx * HALL, F2, ROOF, VZ0, VZ1, 1)
	end
	Kit.inside(b, -BX + IN, -HALL, F2, ROOF, FZ + IN, MZ - IN, 1)
	Kit.inside(b, HALL, BX - IN, F2, ROOF, FZ + IN, 14, 1)
	Kit.inside(b, HALL, BX - IN, F2, ROOF, 14, MZ - IN, 1, staff)
	-- Its rooms, for their lights (Career/RoomLights).
	for _, rm in
		{
			{ "gaming floor", 0, -HALL, HALL, FZ, MZ },
			{ "restroom", 0, -BX, -HALL, FZ, -17 },
			{ "restroom two", 0, -BX, -HALL, -17, -4 },
			{ "machine hall", 0, -BX, -HALL, -4, MZ },
			{ "security office", 0, HALL, BX, FZ, -10 },
			{ "cashier cage", 0, HALL, 58, -10, 24 },
			{ "count room", 0, 58, BX, -10, 24 },
			{ "vault lobby", 0, HALL, BX, 24, MZ },
			{ "vault corridor", 0, SVC, BX, MZ, CORR },
			{ "vault one", 0, SVC, 20, CORR, BZ },
			{ "vault two", 0, 20, 45, CORR, BZ },
			{ "vault three", 0, 45, BX, CORR, BZ },
			{ "service bay", 0, -BX, SVC, MZ, BZ },
			{ "mezzanine", 1, -HALL, HALL, FZ, MZ },
			{ "lounge", 1, -BX, -HALL, FZ, MZ },
			{ "high-limit room", 1, HALL, BX, FZ, 14 },
			{ "manager's office", 1, HALL, BX, 14, MZ },
		} :: { { any } }
	do
		local y0 = if rm[2] == 0 then FLOOR else F2
		Kit.lightRoom(b, {
			name = rm[1],
			floor = rm[2],
			x0 = rm[3],
			x1 = rm[4],
			z0 = rm[5],
			z1 = rm[6],
			y0 = y0,
			y1 = if rm[2] == 0 then c1 else c2,
		})
	end

	-- Cameras.
	local cy = FLOOR + 11.4
	Kit.camera(b, Vector3.new(-12, 12.4, FZ - 1.4), Vector3.new(0, 0, -62), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(-HALL + 1.5, cy, FZ + 1.6), Vector3.new(-6, FLOOR, -6), Vector3.new(1, 0, 0))
	Kit.camera(b, Vector3.new(HALL - 1.6, cy, MZ - 1.8), Vector3.new(10, FLOOR, 10), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(57, cy, -8.4), Vector3.new(48, FLOOR, 12), Vector3.new(0, 0, 1))
	Kit.camera(b, Vector3.new(BX - 1.6, cy, 22.4), Vector3.new(62, FLOOR, 4), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(BX - 1.6, cy, 44), Vector3.new(20, FLOOR, 44), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(32.5, cy, BZ - 1.6), Vector3.new(32.5, FLOOR, 52), Vector3.new(0, 0, -1))
	Kit.camera(b, Vector3.new(HALL - 1.6, F2 + 10.4, FZ + 1.8), Vector3.new(0, F2, 0), Vector3.new(-1, 0, 0))
	Kit.camera(b, Vector3.new(-40, 12.4, BZ + 1.4), Vector3.new(-40, 0, BZ + 24), Vector3.new(0, 0, 1))

	-- Guard routes: the lobby, round the bar, the mezzanine, the cage, the vault corridor, the
	-- forecourt, the back yard. (Career/Guards gives each a guard; more walk the last ones again.)
	Kit.route(b, FLOOR, { { -30, -24 }, { 30, -24 }, { 30, -15 }, { -30, -15 } })
	Kit.route(b, FLOOR, { { -12.5, -1.4 }, { 12.5, -1.4 }, { 12.5, 12.6 }, { -12.5, 12.6 } })
	Kit.route(b, F2, { { -37, -21 }, { 37, -21 }, { 37, 34 }, { -37, 34 } })
	Kit.route(b, FLOOR, { { 50, -7 }, { 53.5, -7 }, { 53.5, 20 }, { 50, 20 } })
	Kit.route(b, FLOOR, { { -6, 43.2 }, { 66, 43.2 }, { 66, 45.6 }, { -6, 45.6 } })
	Kit.route(b, 0.2, { { -32, -46 }, { 32, -46 }, { 32, -66 }, { -32, -66 } })
	Kit.route(b, 0.2, { { -64, BZ + 12 }, { 64, BZ + 12 }, { 64, BZ + 20 }, { -64, BZ + 20 } })
end

-- A wall in one piece longer than this is cut into equal panels no longer than it (Career/Demolish
-- moves no piece over 60 studs and takes one over 24 only from close in).
local PANEL = 16
local function panels(shell: Instance)
	for _, p in shell:GetChildren() do
		if p:IsA("Part") and p.Name == "Wall" then
			local alongX = p.Size.X >= p.Size.Z
			local len = if alongX then p.Size.X else p.Size.Z
			if len > PANEL + 2 then
				local n = math.ceil(len / PANEL)
				local step = len / n
				for i = 1, n do
					local q = p:Clone()
					local off = -len / 2 + (i - 0.5) * step
					q.Size = if alongX
						then Vector3.new(step, p.Size.Y, p.Size.Z)
						else Vector3.new(p.Size.X, p.Size.Y, step)
					q.CFrame = p.CFrame * (if alongX then CFrame.new(off, 0, 0) else CFrame.new(0, 0, off))
					q.Parent = shell
				end
				p:Destroy()
			end
		end
	end
end

-- The casino on `plot` (LandmarkKit's: its -Z the street), under `parent`: its house record, as
-- Neighborhood/Landmarks' builders return. Nil with Casino.ON off.
function Casino.build(parent: Instance, plot: Kit.Plot): { [string]: any }?
	if not Casino.ON then
		return nil
	end
	local b = Kit.new(parent, plot, {
		id = "Casino",
		name = "the casino",
		kind = "Casino",
		tier = 6,
		floors = 2,
		seed = 7711,
		trim = K.PaleStone,
	})
	local s: S = {
		b = b,
		house = b.house,
		shell = b.shell,
		inner = b.interior,
		grounds = b.grounds,
		crowd = {},
		floorLoot = {},
	}
	outside(s)
	structure(s)
	glassRoof(s)
	gamingFloor(s)
	staffRooms(s)
	upstairs(s)
	lights(s)
	services(s)
	panels(b.shell)

	local house = b.house
	house.crowd = s.crowd -- (Career/Residents: who is here, where they stand, and as what)
	house.front = Kit.facing(b, 0, 0.2, -46, 0, FZ)
	return Kit.finish(b)
end

return Casino
