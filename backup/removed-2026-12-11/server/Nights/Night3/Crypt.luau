-- ModuleScript → Server.Nights.Night3.Crypt
-- The Choir's basement under the temple: the ritual chamber (summoning pit, sacrificial posts,
-- the great altar and the sealed stair behind it) and the catacombs around it, two loops of
-- niche-lined passages through a crypt, a flooded cistern, the refectory, the robing room and an
-- ossuary. All interior surfaces are parts (flashlights barely light nearby terrain).
--
-- Night-local coordinates (Kit.W adds the origin). Floor top at BF = -8.
--
--            [crypt]──W passage──[ RITUAL CHAMBER ]──E passage──[ossuary]
--               │                 seal/stair ↑  │                  │
--            SW corridor              S passage                SE corridor
--               │                         │                        │
--           [cistern]────────────[ south hall ]────────────[robing room]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Wards = require(script.Parent.Wards)
local Hides = require(script.Parent.Hides)
local Data = require(ReplicatedStorage.Shared.Nights.Night3)

local Crypt = {}

local BF = Data.Layout.BF
local TF = Data.Layout.TF
local C = Kit.C
local W = Kit.W
local PASSAGE_CEIL = BF + 13
local ROOM_CEIL = BF + 15
local DOOR_H = 11

local PIT = Vector3.new(0, BF, 98)

type Rect = { x0: number, z0: number, x1: number, z1: number }
type Opening = { number } -- { from, to, height? } along the side (night-local x or z)

-- A side's frame: origin at the wall's start on its interior face, +X along the wall, +Z into
-- the room, +Y up from the floor.
local function sideFrame(side: string, r: Rect, floor: number): (CFrame, number)
	if side == "S" then
		return CFrame.fromMatrix(W(r.x0, floor, r.z0), Vector3.xAxis, Vector3.yAxis), r.x1 - r.x0
	elseif side == "N" then
		return CFrame.fromMatrix(W(r.x1, floor, r.z1), -Vector3.xAxis, Vector3.yAxis), r.x1 - r.x0
	elseif side == "W" then
		return CFrame.fromMatrix(W(r.x0, floor, r.z1), -Vector3.zAxis, Vector3.yAxis), r.z1 - r.z0
	end
	return CFrame.fromMatrix(W(r.x1, floor, r.z0), Vector3.zAxis, Vector3.yAxis), r.z1 - r.z0
end

-- Night-local coordinate along a side → the side frame's local x.
local function alongOf(side: string, r: Rect, v: number): number
	if side == "S" then
		return v - r.x0
	elseif side == "N" then
		return r.x1 - v
	elseif side == "W" then
		return r.z1 - v
	end
	return v - r.z0
end

-- Gaps (local x) → solid intervals over [lo, hi].
local function solids(lo: number, hi: number, gaps: { { number } }): { { number } }
	table.sort(gaps, function(a, b)
		return a[1] < b[1]
	end)
	local out, cur = {}, lo
	for _, g in gaps do
		if g[1] > cur then
			table.insert(out, { cur, g[1] })
		end
		cur = math.max(cur, g[2])
	end
	if hi > cur then
		table.insert(out, { cur, hi })
	end
	return out
end

local rng = Random.new(31337)
local bundleRng = Random.new(5150) -- (its own: the rest of the basement's dressing stays as it was)
local built: { [string]: any }? = nil -- Crypt.build's `out`, while it runs

-- Bones wrapped in a stained cloth and tied, pushed into an empty recess: searchable.
local function bundle(parent: Instance, at: CFrame)
	local cloth = Color3.fromRGB(128, 112, 86):Lerp(Color3.fromRGB(92, 78, 60), bundleRng:NextNumber())
	local body = Kit.part(
		parent,
		Vector3.new(2.3, 0.62, 0.8),
		at
			* CFrame.new(bundleRng:NextNumber(-0.15, 0.15), 0.31, 0)
			* CFrame.Angles(0, bundleRng:NextNumber(-0.08, 0.08), 0),
		cloth,
		Enum.Material.Fabric,
		{ Name = "Bundle" }
	)
	for _, x in { -0.6, 0.55 } do
		Kit.deco(parent, Vector3.new(0.12, 0.66, 0.84), body.CFrame * CFrame.new(x, 0, 0), C.Rope, Enum.Material.Fabric)
	end
	-- A knuckle of bone poking out of one end.
	Kit.deco(
		parent,
		Vector3.new(0.4, 0.22, 0.22),
		body.CFrame * CFrame.new(1.1, -0.05, 0.1) * CFrame.Angles(0, 0.4, 0),
		C.BoneDark,
		Enum.Material.SmoothPlastic
	).Shape =
		Enum.PartType.Cylinder
	if built then
		Kit.searchable(built, body, {
			label = "Wrapped bones",
			time = 1.6,
			noise = 8,
			sound = "N3Bones",
			area = "Basement",
			place = "Niches",
		})
	end
end

local function niche(parent: Instance, fr: CFrame, x: number, y: number)
	-- Contents of one recess: x is its centre along the wall, y its floor.
	local roll = rng:NextNumber()
	local at = fr * CFrame.new(x, y, -0.75)
	if roll < 0.55 then
		Kit.skull(
			parent,
			at
				* CFrame.new(rng:NextNumber(-0.5, 0.5), 0.42, 0)
				* CFrame.Angles(0, math.pi + rng:NextNumber(-0.5, 0.5), 0),
			1
		)
		Kit.bones(parent, at, rng, 2)
	elseif roll < 0.7 then
		Kit.bones(parent, at, rng, 4)
	elseif roll < 0.8 then
		Kit.candle(parent, at * CFrame.new(rng:NextNumber(-0.6, 0.6), 0, 0), 0.4 + rng:NextNumber() * 0.5, false)
		Kit.skull(parent, at * CFrame.new(0.6, 0.42, 0) * CFrame.Angles(0, math.pi, 0), 0.9)
	elseif y < 2 and bundleRng:NextNumber() < 0.25 then
		-- (Empty, and low enough to reach into.)
		bundle(parent, at)
	end
end

-- One wall of a room. kind: "plain" | "niche".
local function wall(
	parent: Instance,
	side: string,
	r: Rect,
	floor: number,
	ceil: number,
	gaps: { Opening },
	kind: string,
	extLo: number,
	extHi: number
)
	local fr, len = sideFrame(side, r, floor)
	local h = ceil - floor
	local local_gaps = {}
	for _, g in gaps do
		local a, b = alongOf(side, r, g[1]), alongOf(side, r, g[2])
		table.insert(local_gaps, { math.min(a, b), math.max(a, b), g[3] or DOOR_H })
	end
	local stone, dark = C.CryptStone, C.CryptDark
	-- Lintels over openings + rough pilasters framing them.
	for _, g in local_gaps do
		local oh = g[3]
		if oh < h then
			Kit.part(
				parent,
				Vector3.new(g[2] - g[1], h - oh, 2),
				fr * CFrame.new((g[1] + g[2]) / 2, (oh + h) / 2, -1),
				stone,
				Enum.Material.Slate
			)
			Kit.deco(
				parent,
				Vector3.new(g[2] - g[1] + 1.6, 1, 0.5),
				-- Hangs 0.04 below the lintel: sharing its underside, the two z-fought overhead.
				fr * CFrame.new((g[1] + g[2]) / 2, oh + 0.46, 0.2),
				dark,
				Enum.Material.Slate
			)
		end
		for _, x in { g[1] - 0.4, g[2] + 0.4 } do
			Kit.deco(
				parent,
				Vector3.new(0.8, math.min(oh, h), 0.5),
				fr * CFrame.new(x, math.min(oh, h) / 2, 0.2),
				dark,
				Enum.Material.Slate
			)
		end
	end
	for _, s in solids(-extLo, len + extHi, local_gaps) do
		local a, b = s[1], s[2]
		if kind == "niche" and b - a > 6 then
			-- Solid back behind the recesses, bands and piers in front.
			Kit.part(
				parent,
				Vector3.new(b - a, h, 2),
				fr * CFrame.new((a + b) / 2, h / 2, -2.4),
				stone,
				Enum.Material.Slate
			)
			Kit.deco(
				parent,
				Vector3.new(b - a, 7, 0.1),
				fr * CFrame.new((a + b) / 2, 4.9, -1.38),
				C.Niche,
				Enum.Material.SmoothPlastic
			)
			for _, band in { { 0, 1.4 }, { 4.4, 5.4 }, { 8.4, h } } do
				Kit.part(
					parent,
					Vector3.new(b - a, band[2] - band[1], 1.4),
					fr * CFrame.new((a + b) / 2, (band[1] + band[2]) / 2, -0.7),
					stone,
					Enum.Material.Slate
				)
			end
			local n = math.floor((b - a - 1.4) / 4.4)
			local start = a + ((b - a) - (n * 4.4 + 1.4)) / 2
			for i = 0, n do
				local px = start + i * 4.4 + 0.7
				Kit.part(parent, Vector3.new(1.4, 7, 1.4), fr * CFrame.new(px, 4.9, -0.7), dark, Enum.Material.Slate)
				if i < n then
					local cx = px + 2.2
					niche(parent, fr, cx, 1.4)
					niche(parent, fr, cx, 5.4)
				end
			end
		else
			Kit.part(
				parent,
				Vector3.new(b - a, h, 2),
				fr * CFrame.new((a + b) / 2, h / 2, -1),
				stone,
				Enum.Material.Slate
			)
		end
	end
end

-- A room: floor, ceiling and walls. `open` sides get no wall (corridor ends).
local function room(parent: Instance, r: Rect, ceil: number, gaps: { [string]: { Opening } }, opts: { [string]: any }?)
	local o = opts or {}
	Kit.block(
		parent,
		r.x0,
		BF - 1,
		r.z0,
		r.x1,
		BF,
		r.z1,
		o.floor or C.CryptFloor,
		o.floorMat or Enum.Material.Cobblestone
	)
	if not o.noCeiling then
		Kit.block(parent, r.x0 - 2, ceil, r.z0 - 2, r.x1 + 2, ceil + 1, r.z1 + 2, C.CryptDark, Enum.Material.Slate)
	end
	-- S/N walls run past the corners (covering them) unless that end opens into a corridor.
	local openW, openE = (gaps.W :: any) == "open", (gaps.E :: any) == "open"
	for _, side in { "S", "N", "W", "E" } do
		local g = gaps[side]
		if (g :: any) ~= "open" then
			local lo, hi = 0, 0
			if side == "S" then
				lo, hi = if openW then 0 else 2, if openE then 0 else 2
			elseif side == "N" then
				lo, hi = if openE then 0 else 2, if openW then 0 else 2
			end
			local kind = if o.niches and (side == o.niches[1] or side == o.niches[2]) then "niche" else "plain"
			wall(parent, side, r, BF, ceil, (g or {}) :: any, kind, lo, hi)
		end
	end
	-- Vault ribs across the ceiling.
	if o.ribs then
		local alongX = (r.x1 - r.x0) > (r.z1 - r.z0)
		local len = if alongX then r.x1 - r.x0 else r.z1 - r.z0
		for d = 4, len - 4, 8 do
			if alongX then
				Kit.deco(
					parent,
					Vector3.new(1.2, 1, r.z1 - r.z0),
					Kit.CF(r.x0 + d, ceil - 0.5, (r.z0 + r.z1) / 2),
					C.CryptDark,
					Enum.Material.Slate
				)
			else
				Kit.deco(
					parent,
					Vector3.new(r.x1 - r.x0, 1, 1.2),
					Kit.CF((r.x0 + r.x1) / 2, ceil - 0.5, r.z0 + d),
					C.CryptDark,
					Enum.Material.Slate
				)
			end
		end
	end
end

local function column(parent: Instance, x: number, z: number, h: number, d: number?)
	local dd = d or 3.4
	Kit.block(
		parent,
		x - dd / 2 - 0.5,
		BF,
		z - dd / 2 - 0.5,
		x + dd / 2 + 0.5,
		BF + 1.2,
		z + dd / 2 + 0.5,
		C.CryptDark,
		Enum.Material.Slate
	)
	local c = Kit.part(
		parent,
		Vector3.new(h, dd, dd),
		Kit.CF(x, BF + h / 2, z) * CFrame.Angles(0, 0, math.rad(90)),
		C.CryptStone,
		Enum.Material.Slate
	)
	c.Shape = Enum.PartType.Cylinder
	Kit.block(
		parent,
		x - dd / 2 - 0.5,
		BF + h - 1.2,
		z - dd / 2 - 0.5,
		x + dd / 2 + 0.5,
		BF + h,
		z + dd / 2 + 0.5,
		C.CryptDark,
		Enum.Material.Slate
	)
end

-- A lying stone coffin with a worn effigy on its lid (collidable, 3.4 tall). Its lid can be
-- shoved aside (searchable, see Loot): the effigy moves with it.
local function sarcophagus(parent: Instance, cf: CFrame, out)
	local stone = C.CryptStone:Lerp(C.Bone, 0.1)
	Kit.part(parent, Vector3.new(3.4, 2.6, 7.6), cf * CFrame.new(0, 1.3, 0), stone, Enum.Material.Limestone)
	local lid = Kit.part(
		parent,
		Vector3.new(3.8, 0.6, 8),
		cf * CFrame.new(0, 2.9, 0),
		stone:Lerp(Color3.new(0, 0, 0), 0.1),
		Enum.Material.Limestone
	)
	lid.Name = "Lid"
	local body = Kit.deco(
		parent,
		Vector3.new(1.4, 0.6, 4.6),
		cf * CFrame.new(0, 3.4, 0.6),
		stone:Lerp(C.Bone, 0.2),
		Enum.Material.Limestone
	)
	local head = Kit.deco(
		parent,
		Vector3.new(1.2, 0.8, 1.1),
		cf * CFrame.new(0, 3.5, -2.4),
		stone:Lerp(C.Bone, 0.2),
		Enum.Material.Limestone
	)
	head.Shape = Enum.PartType.Ball
	-- Shoved half off toward the aisle, still resting on the box.
	local side = if (cf.X - Kit.O.X) < -107 then 1 else -1
	Kit.searchable(out, lid, {
		label = "Sarcophagus",
		time = 2.4,
		noise = 24,
		sound = "N3StoneScrape",
		lid = lid,
		lidOpen = lid.CFrame * CFrame.new(side * 1.5, 0.08, 0.9) * CFrame.Angles(0, side * 0.2, side * -0.05),
		extras = { body, head },
		area = "Basement",
		place = "Crypt",
	})
end

function Crypt.build(parent: Instance, out: { [string]: any })
	local f = Instance.new("Folder")
	f.Name = "Basement"
	f.Parent = parent
	built = out
	local lockers = out.Lockers
	-- One slab under everything, so no seam ever drops a player into the terrain.
	Kit.block(f, -128, BF - 3, -6, 128, BF - 1, 184, C.CryptDark, Enum.Material.Slate)

	-- Rooms ------------------------------------------------------------------------------------
	local chamber = { x0 = -32, z0 = 70, x1 = 32, z1 = 130 }
	room(f, chamber, TF - 3, {
		S = { { -4, 4 } },
		N = { { -4, 4, 12 } },
		W = { { 94, 102 } },
		E = { { 94, 102 } },
	}, { noCeiling = true, floorMat = Enum.Material.Slate, floor = C.CryptDark })
	-- Chamfered corners.
	for _, c in { { -32, 70, 1, 1 }, { 32, 70, -1, 1 }, { -32, 130, 1, -1 }, { 32, 130, -1, -1 } } do
		local x, z = c[1] + c[3] * 4, c[2] + c[4] * 4
		Kit.part(
			f,
			Vector3.new(12, TF - 3 - BF, 2),
			Kit.CF(x, (BF + TF - 3) / 2, z) * CFrame.Angles(0, math.rad(45 * c[3] * c[4]), 0),
			C.CryptStone,
			Enum.Material.Slate
		)
	end
	room(
		f,
		{ x0 = -90, z0 = 94, x1 = -32, z1 = 102 },
		PASSAGE_CEIL,
		{ W = "open" :: any, E = "open" :: any },
		{ niches = { "S", "N" }, ribs = true }
	)
	room(
		f,
		{ x0 = 32, z0 = 94, x1 = 90, z1 = 102 },
		PASSAGE_CEIL,
		{ W = "open" :: any, E = "open" :: any },
		{ niches = { "S", "N" }, ribs = true }
	)
	room(
		f,
		{ x0 = -4, z0 = 36, x1 = 4, z1 = 70 },
		PASSAGE_CEIL,
		{ S = "open" :: any, N = "open" :: any },
		{ niches = { "W", "E" }, ribs = true }
	)
	room(
		f,
		{ x0 = -124, z0 = 76, x1 = -90, z1 = 122 },
		ROOM_CEIL,
		{ E = { { 94, 102 } }, S = { { -110, -102 } } },
		{ floorMat = Enum.Material.Slate }
	)
	room(
		f,
		{ x0 = 90, z0 = 76, x1 = 124, z1 = 122 },
		ROOM_CEIL,
		{ W = { { 94, 102 } }, S = { { 102, 110 } } },
		{ floorMat = Enum.Material.Slate }
	)
	room(
		f,
		{ x0 = -110, z0 = 22, x1 = -102, z1 = 76 },
		PASSAGE_CEIL,
		{ N = "open" :: any, E = { { 22, 30 } } },
		{ niches = { "W", "E" }, ribs = true }
	)
	room(
		f,
		{ x0 = -102, z0 = 22, x1 = -80, z1 = 30 },
		PASSAGE_CEIL,
		{ W = "open" :: any, E = "open" :: any },
		{ niches = { "S", "N" }, ribs = true }
	)
	room(
		f,
		{ x0 = 102, z0 = 22, x1 = 110, z1 = 76 },
		PASSAGE_CEIL,
		{ N = "open" :: any, W = { { 22, 30 } } },
		{ niches = { "W", "E" }, ribs = true }
	)
	room(
		f,
		{ x0 = 80, z0 = 22, x1 = 102, z1 = 30 },
		PASSAGE_CEIL,
		{ W = "open" :: any, E = "open" :: any },
		{ niches = { "S", "N" }, ribs = true }
	)
	room(
		f,
		{ x0 = -80, z0 = 0, x1 = -30, z1 = 36 },
		ROOM_CEIL,
		{ W = { { 22, 30 } }, E = { { 12, 20 } } },
		{ floorMat = Enum.Material.Slate }
	)
	room(
		f,
		{ x0 = -30, z0 = 0, x1 = 30, z1 = 36 },
		ROOM_CEIL,
		{ W = "open" :: any, E = "open" :: any, N = { { -4, 4 } } },
		{ ribs = true }
	)
	-- (The hall's side walls are the cistern's and the robing room's.)
	room(
		f,
		{ x0 = 30, z0 = 0, x1 = 80, z1 = 36 },
		PASSAGE_CEIL + 1,
		{ W = { { 12, 20 } }, E = { { 22, 30 } } },
		{ floorMat = Enum.Material.WoodPlanks, floor = C.WoodDark }
	)

	-- Ritual chamber --------------------------------------------------------------------------------
	-- The summoning pit: a scorched disc ringed with smouldering sigils.
	Kit.disc(
		f,
		W(PIT.X, BF + 0.03, PIT.Z),
		20,
		0.06,
		Color3.fromRGB(18, 14, 12),
		Enum.Material.Slate,
		{ CanCollide = false, CanQuery = false }
	)
	for _, ring in { { 9.5, 0.45 }, { 7.2, 0.3 }, { 3.4, 0.25 } } do
		Kit.ring(f, W(PIT.X, BF + 0.02, PIT.Z), ring[1], 28, ring[2], C.Sigil, Enum.Material.Neon)
	end
	for i = 0, 6 do
		local a = i / 7 * math.pi * 2
		local p = W(PIT.X, BF, PIT.Z) + Vector3.new(math.cos(a), 0, math.sin(a)) * 5.3
		Kit.deco(
			f,
			Vector3.new(4.2, 0.08, 0.3),
			CFrame.new(p + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, -a, 0),
			C.Sigil,
			Enum.Material.Neon
		)
		local q = W(PIT.X, BF, PIT.Z) + Vector3.new(math.cos(a + 0.45), 0, math.sin(a + 0.45)) * 8.35
		Kit.deco(
			f,
			Vector3.new(1.1, 0.08, 1.1),
			CFrame.new(q + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, a, 0),
			C.Sigil,
			Enum.Material.Neon
		)
	end
	local pitGlow = Kit.part(
		f,
		Vector3.new(0.4, 0.4, 0.4),
		Kit.CF(PIT.X, BF + 0.5, PIT.Z),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Name = "PitGlow" }
	)
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(200, 30, 14)
	glow.Range = 16
	glow.Brightness = 0.5
	glow.Shadows = false
	glow.Parent = pitGlow
	out.PitGlow = glow
	-- Bones and ash in the pit; a ring of empty robes around it where the Choir knelt.
	for _ = 1, 10 do
		local a, d = rng:NextNumber() * 6.28, rng:NextNumber() * 8
		Kit.bones(f, Kit.CF(PIT.X + math.cos(a) * d, BF, PIT.Z + math.sin(a) * d), rng, 2)
	end
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.12
		local p = Kit.CF(PIT.X + math.cos(a) * 12.5, BF, PIT.Z + math.sin(a) * 12.5) * CFrame.Angles(0, -a, 0)
		if i == 2 or i == 7 then
			Kit.robeHide(f, p, rng, lockers)
		else
			Kit.robeHeap(f, p, rng)
		end
	end

	-- Sacrificial posts where you wake up.
	out.Posts = {}
	for _, deg in { 0, 35, 145, 180, 215, 250, 290, 325 } do
		local a = math.rad(deg)
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local postPos = W(PIT.X, BF, PIT.Z) + dir * 18
		local post = Kit.part(
			f,
			Vector3.new(1.6, 8, 1.6),
			CFrame.lookAt(postPos + Vector3.new(0, 4, 0), W(PIT.X, BF + 4, PIT.Z)),
			C.CryptDark:Lerp(C.Wood, 0.3),
			Enum.Material.Wood
		)
		Kit.deco(f, Vector3.new(2.2, 0.6, 2.2), post.CFrame * CFrame.new(0, 3.7, 0), C.Iron, Enum.Material.Metal)
		local standAt = postPos - dir * 1.55 + Vector3.new(0, 3.1, 0)
		local cf = CFrame.lookAt(standAt, Vector3.new(PIT.X + Kit.O.X, standAt.Y, PIT.Z + Kit.O.Z))
		local ropes = {}
		for _, y in { -1.6, -0.2, 1.1 } do
			local rope = Kit.part(
				f,
				Vector3.new(2.8, 0.32, 2.6),
				cf * CFrame.new(0, y, 0.45),
				C.Rope,
				Enum.Material.Fabric,
				{ CanCollide = false, CanQuery = false, CastShadow = false }
			)
			table.insert(ropes, rope)
		end
		Kit.stain(f, (cf * CFrame.new(0, -3.05, -1.5)).Position, 1.6, rng, false)
		local prompt = Kit.prompt(ropes[2], "Struggle free", "Bonds", 2.2, 6)
		prompt.Name = "Bonds"
		prompt.Enabled = false
		local home = {}
		for i, rp in ropes do
			home[i] = rp.CFrame
		end
		table.insert(out.Posts, { Post = post, Stand = cf, Ropes = ropes, RopeHome = home, Prompt = prompt })
	end

	-- The great altar, and the seal behind it.
	local altarCF = Kit.CF(0, BF, 118)
	Kit.part(f, Vector3.new(15, 1, 7), altarCF * CFrame.new(0, 0.5, 0), C.CryptDark, Enum.Material.Slate)
	Kit.part(f, Vector3.new(13.5, 2.6, 5.6), altarCF * CFrame.new(0, 2.3, 0), C.CryptStone, Enum.Material.Basalt)
	Kit.part(f, Vector3.new(14.2, 0.5, 6.2), altarCF * CFrame.new(0, 3.85, 0), C.CryptDark, Enum.Material.Basalt)
	-- Dried blood running off the front edge, and the offerings.
	for x = -5, 5, 2.5 do
		Kit.deco(
			f,
			Vector3.new(0.5, rng:NextNumber(1, 2.6), 0.06),
			altarCF * CFrame.new(x + rng:NextNumber(-0.6, 0.6), 2.6, -2.83),
			C.Blood,
			Enum.Material.SmoothPlastic
		)
	end
	Kit.stain(f, (altarCF * CFrame.new(0, 4.1, 0)).Position, 3, rng, true)
	Kit.stain(f, (altarCF * CFrame.new(-2, 0.02, -5)).Position, 2.2, rng, false)
	Kit.skull(f, altarCF * CFrame.new(-4.6, 4.6, 0.8) * CFrame.Angles(0, math.pi + 0.3, 0), 1.6)
	for i, x in { -2.2, 2.6, 5.2 } do
		local bowl = Kit.part(
			f,
			Vector3.new(0.5, 1.4, 1.4),
			altarCF * CFrame.new(x, 4.35, 1.2) * CFrame.Angles(0, 0, math.rad(90)),
			C.Iron,
			Enum.Material.CorrodedMetal,
			{ CanCollide = false }
		)
		bowl.Shape = Enum.PartType.Cylinder
		if i == 1 then
			Kit.deco(
				f,
				Vector3.new(0.1, 1.15, 1.15),
				bowl.CFrame * CFrame.new(0.22, 0, 0),
				C.BloodWet,
				Enum.Material.SmoothPlastic,
				{ Reflectance = 0.15 }
			).Shape =
				Enum.PartType.Cylinder
		else
			for _ = 1, 3 do
				Kit.ball(
					f,
					(bowl.CFrame * CFrame.new(0.4, rng:NextNumber(-0.3, 0.3), rng:NextNumber(-0.3, 0.3))).Position,
					0.45,
					Color3.fromRGB(56, 40, 30),
					Enum.Material.SmoothPlastic,
					{ CanCollide = false, CanQuery = false }
				)
			end
		end
	end
	-- A ceremonial knife left where it fell.
	Kit.deco(
		f,
		Vector3.new(0.12, 0.08, 1.4),
		altarCF * CFrame.new(1, 4.15, -1.6) * CFrame.Angles(0, 0.6, 0),
		Color3.fromRGB(150, 150, 156),
		Enum.Material.Metal
	)
	Kit.deco(
		f,
		Vector3.new(0.2, 0.16, 0.7),
		altarCF * CFrame.new(0.45, 4.18, -2.3) * CFrame.Angles(0, 0.6, 0),
		C.WoodDark,
		Enum.Material.Wood
	)
	out.AltarTop = (altarCF * CFrame.new(3.5, 4.1, -1)).Position
	out.TinderAltar = altarCF * CFrame.new(-1.8, 4.15, -1.8)
	Wards.add(f, { pos = W(0, BF, 124), radius = 8, kind = "Altar", zone = "Basement", shadows = true, range = 22 })

	-- The seal: a stone slab across the hidden stair, three sockets for the sigil stones.
	local seal = Kit.part(
		f,
		Vector3.new(8.2, 12, 1.8),
		Kit.CF(0, BF + 6, 130),
		C.CryptStone:Lerp(C.Bone, 0.06),
		Enum.Material.Basalt,
		{ Name = "Seal" }
	)
	local sockets = {}
	for i, pos in { Vector3.new(0, 3.4, 0), Vector3.new(-2.2, -0.4, 0), Vector3.new(2.2, -0.4, 0) } do
		local s = Kit.part(
			f,
			Vector3.new(0.3, 1.5, 1.5),
			seal.CFrame * CFrame.new(pos.X, pos.Y, -0.88) * CFrame.Angles(0, math.rad(90), 0),
			C.Niche,
			Enum.Material.SmoothPlastic,
			{ CanCollide = false, CanQuery = false, CastShadow = false, Name = "Socket" .. i }
		)
		s.Shape = Enum.PartType.Cylinder
		table.insert(sockets, s)
	end
	-- The sigil carved between them, faintly smouldering.
	local carve = {}
	for _, seg in { { 0, 3.4, -2.2, -0.4 }, { -2.2, -0.4, 2.2, -0.4 }, { 2.2, -0.4, 0, 3.4 }, { 0, -2.6, 0, 4.6 } } do
		local a, b = Vector3.new(seg[1], seg[2], -0.92), Vector3.new(seg[3], seg[4], -0.92)
		local len = (b - a).Magnitude
		local p = Kit.deco(
			f,
			Vector3.new(0.16, len, 0.05),
			seal.CFrame * CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, math.atan2(b.X - a.X, -(b.Y - a.Y)) + math.pi),
			C.Sigil,
			Enum.Material.Neon
		)
		table.insert(carve, p)
	end
	Kit.scrawl(
		f,
		Kit.CF(0, BF + 13.4, 129.85),
		Vector2.new(14, 1.6),
		"THREE STONES OPEN THE WAY",
		Kit.C.Bone,
		Enum.Font.Fondamento
	)
	local sealPrompt = Kit.prompt(seal, "Set sigil stones", "The Seal", 1, 8)
	out.Seal = { Part = seal, Home = seal.CFrame, Sockets = sockets, Carving = carve, Prompt = sealPrompt }

	-- Corners: candle circles. Columns frame the side doors.
	for _, p in { { -23, 79 }, { 23, 79 }, { -23, 121 }, { 23, 121 } } do
		Wards.add(f, { pos = W(p[1], BF, p[2]), radius = 5.5, kind = "Circle", zone = "Basement" })
	end
	for _, p in { { -27.5, 88 }, { 27.5, 88 }, { -27.5, 108 }, { 27.5, 108 } } do
		column(f, p[1], p[2], TF - 3 - BF, 3.6)
	end
	-- Chains hanging out of the dark.
	for _ = 1, 7 do
		local x, z = rng:NextNumber(-24, 24), rng:NextNumber(76, 124)
		if (Vector2.new(x, z) - Vector2.new(PIT.X, PIT.Z)).Magnitude > 4 then
			local len = rng:NextNumber(5, 12)
			for k = 0, math.floor(len / 0.9) do
				Kit.deco(
					f,
					Vector3.new(0.18, 0.8, 0.4),
					Kit.CF(x, TF - 3 - k * 0.9 - 0.45, z) * CFrame.Angles(0, k * math.pi / 2, 0),
					C.Iron,
					Enum.Material.Metal
				)
			end
		end
	end
	-- What's written on the walls (also how the survivors learn the rules).
	Kit.scrawl(
		f,
		Kit.CF(-31.9, BF + 7, 84) * CFrame.Angles(0, math.rad(-90), 0),
		Vector2.new(14, 2.2),
		"KEEP THE CIRCLES LIT",
		C.BloodWet
	)
	Kit.scrawl(
		f,
		Kit.CF(31.9, BF + 7, 84) * CFrame.Angles(0, math.rad(90), 0),
		Vector2.new(14, 2.2),
		"IT CANNOT CROSS THE SALT",
		C.BloodWet
	)
	Kit.scrawl(
		f,
		Kit.CF(31.9, BF + 7, 114) * CFrame.Angles(0, math.rad(90), 0),
		Vector2.new(12, 2),
		"WE GAVE IT OUR NAMES",
		C.Blood
	)
	Kit.scrawl(
		f,
		Kit.CF(-31.9, BF + 7, 114) * CFrame.Angles(0, math.rad(-90), 0),
		Vector2.new(12, 2),
		"DON'T LOOK AWAY FROM IT",
		C.Blood
	)
	Kit.scrawl(
		f,
		Kit.CF(-12, BF + 6, 70.1) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(10, 2),
		"IT WALKS IN THE DARK",
		C.Blood
	)
	-- Blood trails dragged from the posts to the pit.
	for _ = 1, 6 do
		local a = rng:NextNumber() * 6.28
		for k = 0, 4 do
			local d = 16 - k * 2.2
			Kit.stain(f, W(PIT.X + math.cos(a) * d, BF, PIT.Z + math.sin(a) * d), 0.9, rng, false)
		end
	end
	-- Loose candles everywhere, most still burning.
	out.LooseFlames = {}
	for _ = 1, 16 do
		local a, d = rng:NextNumber() * 6.28, rng:NextNumber(21, 27)
		local p = W(PIT.X + math.cos(a) * d * 1.05, BF, PIT.Z + math.sin(a) * d)
		if p.Z - Kit.O.Z < 128 and p.Z - Kit.O.Z > 72 and math.abs(p.X - Kit.O.X) < 30 then
			for _, fl in Kit.candleCluster(f, p, rng, rng:NextInteger(2, 4), 0.7, true) do
				table.insert(out.LooseFlames, fl)
			end
		end
	end

	-- Stair tunnel up to the temple -------------------------------------------------------------------
	local z0, z1 = 132, 180
	local rise = TF - BF
	local len = math.sqrt((z1 - z0) ^ 2 + rise ^ 2)
	local a = Kit.W(0, BF, z0)
	local b = Kit.W(0, TF, z1)
	local ramp = Kit.part(
		f,
		Vector3.new(8, 2, len + 0.6),
		CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, -1, 0),
		C.CryptFloor,
		Enum.Material.Cobblestone,
		{ Name = "StairRamp" }
	)
	-- Steps drawn on top (walk on the smooth ramp underneath).
	for k = 1, math.floor(len / 1.4) - 1 do
		Kit.deco(
			f,
			Vector3.new(7.8, 0.35, 0.5),
			ramp.CFrame * CFrame.new(0, 1.12, -len / 2 + k * 1.4),
			C.CryptDark,
			Enum.Material.Slate
		)
	end
	Kit.block(f, -4, BF - 1, 130, 4, BF, 132, C.CryptFloor, Enum.Material.Cobblestone)
	-- Side walls up to the temple floor, sloped ceiling where it's under the sanctum floor.
	for _, s in { -1, 1 } do
		Kit.block(f, s * 4, BF - 1, 130, s * 6, TF - 3, z1 + 2, C.CryptStone, Enum.Material.Slate)
	end
	local cz0, cz1 = 132, 150
	local ca = Kit.W(0, BF + 11.5, cz0)
	local cb = Kit.W(0, BF + 11.5 + (cz1 - cz0) * rise / (z1 - z0), cz1)
	Kit.part(
		f,
		Vector3.new(12, 1.5, (cb - ca).Magnitude + 1),
		CFrame.lookAt((ca + cb) / 2, cb) * CFrame.new(0, 0.75, 0),
		C.CryptDark,
		Enum.Material.Slate
	)
	Kit.block(f, -6, BF + 12, 129, 6, TF - 3, 132.5, C.CryptStone, Enum.Material.Slate)
	Kit.block(f, -6, BF - 1, z1, 6, TF - 3, z1 + 2, C.CryptStone, Enum.Material.Slate)
	out.StairBottom = W(0, BF + 2, 136)
	out.StairTop = W(0, TF + 2, 184)

	-- The iron grate just behind the seal, its winch on the chamber wall, and a loose beam on the
	-- far side to jam it open with. (Two-person: one holds the winch, the others go through.)
	local GZ = 137.5
	local gFloor = BF + (GZ - z0) * rise / (z1 - z0)
	local gCeil = BF + 11.5 + (GZ - cz0) * rise / (z1 - z0)
	local gH = gCeil - gFloor + 0.8
	local grate = Instance.new("Model")
	grate.Name = "Grate"
	local gc = Kit.CF(0, gFloor + gH / 2, GZ)
	local frame = Kit.part(
		grate,
		Vector3.new(8, gH, 0.4),
		gc,
		C.Iron,
		Enum.Material.Metal,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false, Name = "Frame" }
	)
	for i = 0, 8 do
		local x = -3.6 + i * 0.9
		Kit.deco(
			grate,
			Vector3.new(0.3, gH, 0.3),
			gc * CFrame.new(x, 0, 0),
			C.Iron:Lerp(C.Rust, rng:NextNumber(0, 0.5)),
			Enum.Material.CorrodedMetal,
			{ CastShadow = true }
		)
		Kit.deco(
			grate,
			Vector3.new(0.18, 0.7, 0.18),
			gc * CFrame.new(x, -gH / 2 - 0.2, 0),
			C.Iron,
			Enum.Material.CorrodedMetal
		)
	end
	for _, y in { -gH / 2 + 1.2, -gH / 2 + 5.4, gH / 2 - 2.2 } do
		Kit.deco(
			grate,
			Vector3.new(8, 0.4, 0.36),
			gc * CFrame.new(0, y, 0.2),
			C.Rust,
			Enum.Material.CorrodedMetal,
			{ CastShadow = true }
		)
	end
	grate.PrimaryPart = frame
	grate.Parent = f
	for _, s in { -1, 1 } do
		Kit.deco(f, Vector3.new(0.35, gH, 0.7), gc * CFrame.new(s * 3.95, 0, 0), C.Iron, Enum.Material.CorrodedMetal)
	end
	local block = Kit.part(
		f,
		Vector3.new(8, gH, 1.2),
		gc,
		C.Iron,
		Enum.Material.Metal,
		{ Transparency = 1, CastShadow = false, Name = "GrateBlock" }
	)
	-- The winch: a drum between two posts, a spoked wheel to crank, the chain up into the wall.
	local wx, wz = -9, 128.7
	for _, x in { wx - 1.7, wx + 1.7 } do
		Kit.part(f, Vector3.new(0.8, 6, 0.8), Kit.CF(x, BF + 3, wz), C.WoodDark, Enum.Material.Wood)
	end
	Kit.part(f, Vector3.new(4.2, 0.6, 1), Kit.CF(wx, BF + 6.1, wz), C.WoodDark, Enum.Material.Wood)
	local drum = Kit.part(
		f,
		Vector3.new(2.6, 1.6, 1.6),
		Kit.CF(wx, BF + 3.6, wz),
		C.Iron,
		Enum.Material.CorrodedMetal,
		{ Shape = Enum.PartType.Cylinder, Name = "WinchDrum" }
	)
	local wheel = Instance.new("Model")
	wheel.Name = "WinchWheel"
	local hub = Kit.part(
		wheel,
		Vector3.new(0.4, 0.7, 0.7),
		Kit.CF(wx + 2.25, BF + 3.6, wz),
		C.Iron,
		Enum.Material.Metal,
		{ Shape = Enum.PartType.Cylinder, CanCollide = false }
	)
	for k = 0, 3 do
		Kit.deco(
			wheel,
			Vector3.new(0.25, 3.6, 0.3),
			hub.CFrame * CFrame.Angles(k * math.pi / 4, 0, 0),
			C.WoodDark,
			Enum.Material.Wood
		)
	end
	local rim = Kit.deco(
		wheel,
		Vector3.new(0.3, 3.8, 3.8),
		hub.CFrame,
		C.Iron,
		Enum.Material.CorrodedMetal,
		{ Shape = Enum.PartType.Cylinder, Transparency = 0 }
	)
	rim.Size = Vector3.new(0.22, 3.9, 3.9)
	Kit.deco(wheel, Vector3.new(0.9, 0.3, 0.3), hub.CFrame * CFrame.new(0.5, 1.8, 0), C.WoodDark, Enum.Material.Wood)
	wheel.PrimaryPart = hub
	wheel.Parent = f
	local chainTop = W(wx + 1, BF + 11, wz + 0.1)
	Kit.limb(f, W(wx + 0.6, BF + 4.3, wz - 0.2), chainTop, 0.22, C.Iron, Enum.Material.DiamondPlate, {
		CanCollide = false,
		CanQuery = false,
	})
	Kit.limb(f, chainTop, W(-4.6, BF + 11, wz + 0.2), 0.22, C.Iron, Enum.Material.DiamondPlate, {
		CanCollide = false,
		CanQuery = false,
	})
	Kit.ball(f, chainTop, 0.9, C.Iron, Enum.Material.CorrodedMetal, { CanCollide = false })
	Kit.deco(f, Vector3.new(0.9, 0.9, 0.2), Kit.CF(-4.6, BF + 11, wz + 1.2), Color3.new(0, 0, 0))
	local att = Instance.new("Attachment")
	att.Name = "WinchGrip"
	att.Parent = drum
	att.WorldPosition = W(wx + 1.2, BF + 4, wz - 1)
	-- The beam, leaning on the tunnel wall past the grate.
	local bz = 146
	local bFloor = BF + (bz - z0) * rise / (z1 - z0)
	local beamHome = Kit.CF(3.1, bFloor + 3.5, bz) * CFrame.Angles(0.22, 0, -0.14)
	local beam =
		Kit.part(f, Vector3.new(0.8, 7.2, 0.8), beamHome, C.WoodDark, Enum.Material.Wood, { Name = "PropBeam" })
	local pz = GZ + 0.8
	local pFloor = BF + (pz - z0) * rise / (z1 - z0)
	local LIFT = 7.5
	local top = gFloor + LIFT
	out.Grate = {
		Model = grate,
		Home = grate:GetPivot(),
		Lift = LIFT,
		Block = block,
		Drum = drum,
		Grip = att,
		Wheel = wheel,
		WheelHome = wheel:GetPivot(),
		Beam = beam,
		BeamHome = beamHome,
		BeamProp = Kit.CF(3.1, (pFloor + top) / 2, pz),
		BeamPropSize = Vector3.new(0.8, top - pFloor + 0.2, 0.8),
		BeamSize = beam.Size,
		Z = GZ,
		Position = W(0, gFloor + 2, GZ),
	}

	-- West crypt ---------------------------------------------------------------------------------------
	for _, p in { { -114, 86 }, { -114, 112 }, { -100, 86 }, { -100, 112 } } do
		sarcophagus(f, Kit.CF(p[1], BF, p[2]), out)
	end
	for _, z in { 84, 99, 114 } do
		Kit.uprightCoffin(f, Kit.CF(-122.6, BF, z) * CFrame.Angles(0, math.rad(-90), 0), lockers, rng)
	end
	Wards.add(f, { pos = W(-107, BF, 99), radius = 6.5, kind = "Circle", zone = "Basement" })
	Kit.scrawl(
		f,
		Kit.CF(-107, BF + 9, 121.9),
		Vector2.new(16, 2.2),
		"THE LIGHT HOLDS IT. THE DARK FEEDS IT.",
		C.BloodWet
	)

	-- Ossuary -------------------------------------------------------------------------------------------
	-- Walls of skulls.
	for _, wallDef in { { 123.9, 1 }, { -1, 121.9 } } do
		for row = 0, 4 do
			for k = 0, 13 do
				local y = BF + 1.2 + row * 1.15
				local cf
				if wallDef[1] ~= -1 then
					cf = Kit.CF(wallDef[1] - 0.5, y, 79.5 + k * 3) * CFrame.Angles(0, math.rad(-90), 0)
				else
					cf = Kit.CF(92.5 + k * 2.3, y, wallDef[2] - 0.5) * CFrame.Angles(0, math.pi, 0)
				end
				if rng:NextNumber() < 0.9 then
					Kit.skull(f, cf * CFrame.Angles(0, math.pi + rng:NextNumber(-0.3, 0.3), 0), 1.05, row > 0)
				end
			end
		end
	end
	for _ = 1, 6 do
		local p = Kit.CF(rng:NextNumber(94, 120), BF, rng:NextNumber(80, 118))
		for k = 0, 2 do
			Kit.bones(f, p * CFrame.new(rng:NextNumber(-0.3, 0.3), k * 0.16, rng:NextNumber(-0.3, 0.3)), rng, 4)
		end
	end
	for _, z in { 106, 116 } do
		Kit.uprightCoffin(f, Kit.CF(91.4, BF, z) * CFrame.Angles(0, math.rad(-90), 0), lockers, rng)
	end
	Wards.add(f, { pos = W(107, BF, 99), radius = 6, kind = "Circle", zone = "Basement" })
	Kit.scrawl(
		f,
		Kit.CF(116, BF + 9.5, 76.1) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(14, 2),
		"IT MOVES WHEN YOU DON'T WATCH",
		C.BloodWet
	)

	-- Cistern ---------------------------------------------------------------------------------------------
	local pool = { x0 = -68, z0 = 8, x1 = -42, z1 = 28 }
	for _, e in
		{
			{ pool.x0 - 1, pool.z0 - 1, pool.x1 + 1, pool.z0 },
			{ pool.x0 - 1, pool.z1, pool.x1 + 1, pool.z1 + 1 },
			{ pool.x0 - 1, pool.z0, pool.x0, pool.z1 },
			{ pool.x1, pool.z0, pool.x1 + 1, pool.z1 },
		}
	do
		Kit.block(f, e[1], BF, e[2], e[3], BF + 1.6, e[4], C.CryptStone, Enum.Material.Slate)
	end
	Kit.block(
		f,
		pool.x0,
		BF + 0.6,
		pool.z0,
		pool.x1,
		BF + 1.1,
		pool.z1,
		Color3.fromRGB(10, 16, 16),
		Enum.Material.Glass,
		{ Reflectance = 0.25, Transparency = 0.1, CanCollide = false }
	)
	for _ = 1, 8 do
		Kit.skull(
			f,
			Kit.CF(rng:NextNumber(pool.x0 + 2, pool.x1 - 2), BF + 0.4, rng:NextNumber(pool.z0 + 2, pool.z1 - 2)),
			1
		)
	end
	-- Invisible fence so nobody (or nothing) wades in.
	Kit.block(
		f,
		pool.x0 - 1,
		BF + 1.6,
		pool.z0 - 1,
		pool.x1 + 1,
		BF + 10,
		pool.z1 + 1,
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CastShadow = false, Name = "Fence" }
	)
	for _, p in { { -77, 3 }, { -77, 33 } } do
		column(f, p[1], p[2], ROOM_CEIL - BF, 2.4)
	end
	for _ = 1, 4 do
		local x, z = rng:NextNumber(pool.x0 + 3, pool.x1 - 3), rng:NextNumber(pool.z0 + 3, pool.z1 - 3)
		for k = 0, 9 do
			Kit.deco(
				f,
				Vector3.new(0.16, 0.75, 0.36),
				Kit.CF(x, ROOM_CEIL - k * 0.8 - 0.4, z) * CFrame.Angles(0, k * math.pi / 2, 0),
				C.Rust,
				Enum.Material.CorrodedMetal
			)
		end
	end
	Wards.add(f, { pos = W(-36, BF, 6), radius = 5, kind = "Circle", zone = "Basement" })

	-- South hall (refectory): a meal nobody finished --------------------------------------------------------
	Kit.block(f, -18, BF, 16, 18, BF + 3, 20, C.WoodDark, Enum.Material.Wood)
	for _, z in { 13.6, 22.4 } do
		Kit.block(f, -17, BF, z - 0.7, 17, BF + 1.6, z + 0.7, C.Wood, Enum.Material.Wood)
	end
	for x = -15, 15, 3.2 do
		for _, z in { 17, 19 } do
			Kit.disc(
				f,
				W(x + rng:NextNumber(-0.3, 0.3), BF + 3.05, z),
				1,
				0.08,
				Color3.fromRGB(120, 112, 100),
				Enum.Material.SmoothPlastic,
				{ CanCollide = false, CanQuery = false }
			)
			if rng:NextNumber() < 0.6 then
				Kit.ball(
					f,
					W(x, BF + 3.25, z),
					0.5,
					Color3.fromRGB(50, 44, 30),
					Enum.Material.SmoothPlastic,
					{ CanCollide = false, CanQuery = false }
				)
			end
		end
		if rng:NextNumber() < 0.55 then
			Kit.robeHeap(f, Kit.CF(x, BF + 1.6, if rng:NextNumber() < 0.5 then 13.6 else 22.4), rng)
		end
	end
	for _, p in { { -24, 4 }, { 24, 4 }, { -24, 32 }, { 24, 32 } } do
		column(f, p[1], p[2], ROOM_CEIL - BF, 2.6)
	end
	Wards.add(f, { pos = W(0, BF, 18), radius = 7, kind = "Circle", zone = "Basement", noRing = false })
	Kit.scrawl(
		f,
		Kit.CF(0, BF + 9, 0.1) * CFrame.Angles(0, math.pi, 0),
		Vector2.new(18, 2.4),
		"THE OFFERING MUST NOT LEAVE THE ISLAND",
		C.BloodWet
	)

	-- Robing room: where they slept ---------------------------------------------------------------------------
	for i = 0, 4 do
		local x = 36 + i * 9
		for _, z in { 4, 31 } do
			Kit.block(f, x - 1.5, BF, z - 3, x + 1.5, BF + 1.4, z + 3, C.WoodDark, Enum.Material.Wood)
			Kit.part(
				f,
				Vector3.new(2.8, 0.4, 5.6),
				Kit.CF(x, BF + 1.6, z) * CFrame.Angles(0, rng:NextNumber(-0.1, 0.1), 0),
				Color3.fromRGB(70, 62, 50),
				Enum.Material.Fabric,
				{ CanCollide = false }
			)
		end
	end
	-- Robes on pegs.
	for z = 6, 18, 4 do -- (z 22..30 is the doorway to the east passage)
		Kit.deco(
			f,
			Vector3.new(0.3, 4.6, 2.2),
			Kit.CF(79.7, BF + 4.4, z) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))),
			if rng:NextNumber() < 0.6 then C.Robe else C.RobeDark,
			Enum.Material.Fabric
		)
	end
	for _, p in { { 52, 18 }, { 64, 12 } } do
		Kit.robeHide(f, Kit.CF(p[1], BF, p[2]) * CFrame.Angles(0, rng:NextNumber() * 6, 0), rng, lockers)
	end
	-- Wardrobes (hide).
	for _, z in { 10, 26 } do
		local m = Instance.new("Model")
		m.Name = "Wardrobe"
		local cf = Kit.CF(31.6, BF, z) * CFrame.Angles(0, math.rad(-90), 0)
		Kit.part(m, Vector3.new(4, 8, 0.3), cf * CFrame.new(0, 4, 1.4), C.WoodDark, Enum.Material.Wood)
		Kit.part(m, Vector3.new(0.3, 8, 3), cf * CFrame.new(-1.85, 4, 0), C.WoodDark, Enum.Material.Wood)
		Kit.part(m, Vector3.new(0.3, 8, 3), cf * CFrame.new(1.85, 4, 0), C.WoodDark, Enum.Material.Wood)
		Kit.part(m, Vector3.new(4, 0.3, 3), cf * CFrame.new(0, 7.85, 0), C.WoodDark, Enum.Material.Wood)
		local door = Kit.part(m, Vector3.new(3.6, 4.9, 0.2), cf * CFrame.new(0, 2.6, -1.45), C.Wood, Enum.Material.Wood)
		Kit.part(m, Vector3.new(3.6, 2.3, 0.2), cf * CFrame.new(0, 6.6, -1.45), C.Wood, Enum.Material.Wood)
		Kit.hideSpot(
			m,
			door,
			"Hide",
			"Wardrobe",
			cf * CFrame.new(0, 3.1, 0.1),
			cf * CFrame.new(0, 3.1, -3.8),
			cf * CFrame.new(0, 5.2, -1.1),
			lockers,
			"DoorCreak"
		)
		m.Parent = f
	end
	Kit.block(f, 77, BF, 12, 79.8, BF + 2.2, 17, C.WoodDark, Enum.Material.Wood)
	Wards.add(f, { pos = W(60, BF, 22), radius = 5.5, kind = "Circle", zone = "Basement" })
	Wards.add(f, { pos = W(-50, BF, 98), radius = 4.6, kind = "Circle", zone = "Basement" })

	-- More places to hide, so a chase can end anywhere down here (Hides): shrouded alcoves on the
	-- chamber's south wall, in the refectory, the cistern and the far corners of both deep
	-- passages; an open sarcophagus in the ossuary; a robe press in the refectory.
	-- (Which way the way out faces: +Z is north, toward the chamber; +X east.)
	local FACE_N, FACE_S, FACE_E, FACE_W = math.pi, 0, -math.pi / 2, math.pi / 2
	Hides.alcove(f, Kit.CF(14, BF, 71.5) * CFrame.Angles(0, FACE_N, 0), lockers, "Chamber")
	Hides.alcove(f, Kit.CF(-14, BF, 34.5) * CFrame.Angles(0, FACE_S, 0), lockers, "Hall")
	Hides.wardrobe(f, Kit.CF(12, BF, 1.3) * CFrame.Angles(0, FACE_N, 0), lockers, "Hall", "Pantry Press")
	Hides.alcove(f, Kit.CF(-78.5, BF, 8) * CFrame.Angles(0, FACE_E, 0), lockers, "Cistern")
	Hides.alcove(f, Kit.CF(-107.4, BF, 23.5) * CFrame.Angles(0, FACE_N, 0), lockers, "WestDeep")
	Hides.alcove(f, Kit.CF(107.4, BF, 23.5) * CFrame.Angles(0, FACE_N, 0), lockers, "EastDeep")
	Hides.coffin(f, Kit.CF(118.5, BF, 100) * CFrame.Angles(0, FACE_W, 0), lockers, "Ossuary")

	-- Spots ------------------------------------------------------------------------------------------------------
	local function spot(x: number, y: number, z: number, room_: string)
		return { CFrame = Kit.CF(x, y, z), Room = room_ }
	end
	out.SigilSpots = {
		spot(-114, BF + 3.25, 86, "Crypt"),
		spot(-120, BF, 119, "Crypt"),
		spot(114, BF, 112, "Ossuary"),
		spot(118, BF, 80, "Ossuary"),
		spot(-72, BF, 34.5, "Cistern"),
		spot(-72, BF, 1.5, "Cistern"),
		spot(12, BF + 3.05, 17.5, "Hall"),
		spot(-27, BF, 33, "Hall"),
		spot(60, BF, 8, "Robing"),
		spot(63, BF + 1.85, 31, "Robing"),
		spot(-106, BF, 52, "WestDeep"),
		spot(-95, BF, 26, "WestDeep"),
		spot(106, BF, 52, "EastDeep"),
		spot(95, BF, 26, "EastDeep"),
		spot(-80, BF, 100, "WestPassage"),
		spot(78, BF, 96, "EastPassage"),
	}
	out.TinderSpots = { out.TinderAltar, Kit.CF(-12, BF + 3.05, 18.6) }
	out.SaltSpots = { Kit.CF(78.4, BF + 2.25, 14.5), Kit.CF(-121, BF, 78) }
	out.CoinSpots = {
		W(-3, BF + 4.4, 116.6),
		W(4.5, BF + 4.4, 117.2),
		W(116, BF + 0.8, 118),
		W(-118, BF + 0.8, 104),
		W(-40, BF + 0.8, 34),
		W(46, BF + 0.8, 18),
		W(0, BF + 0.8, 60),
	}
	out.Nodes.Basement = {
		W(0, BF + 2, 78),
		W(-12, BF + 2, 106),
		W(12, BF + 2, 106),
		W(-75, BF + 2, 98),
		W(-36, BF + 2, 98),
		W(70, BF + 2, 98),
		W(38, BF + 2, 98),
		W(-107, BF + 2, 86),
		W(-107, BF + 2, 113),
		W(-106, BF + 2, 52),
		W(-92, BF + 2, 26),
		W(-72, BF + 2, 33),
		W(-50, BF + 2, 3),
		W(-16, BF + 2, 30),
		W(16, BF + 2, 7),
		W(0, BF + 2, 52),
		W(42, BF + 2, 18),
		W(74, BF + 2, 9),
		W(94, BF + 2, 26),
		W(106, BF + 2, 52),
		W(107, BF + 2, 86),
		W(107, BF + 2, 113),
	}
	out.PitCenter = W(PIT.X, BF, PIT.Z)
end

return Crypt
