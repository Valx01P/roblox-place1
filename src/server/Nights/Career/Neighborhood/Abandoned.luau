-- ModuleScript → Server.Nights.Career.Neighborhood.Abandoned
-- The abandoned house (kind "Abandoned", tier 4): a big two-storey decrepit house at the end of
-- a dead-end lane, with a cellar and an attic. Old valuables, no people, no cameras, no guards;
-- creatures wait inside (M, at `house.monsterSpots`, inside `house.leash`).
--   • Boarded up: every door and ground-floor window gap has a set of boards (a model tagged
--     "CareerBoards", attrs HouseId, Kind "Door" | "Window", Floor, Inward), solid until the
--     crowbar or the axe takes them off (C). The upper windows are boarded or broken (open, a
--     few shards left); the front ones, over the porch roof, are all boarded. A crowbar lies on
--     the hall floor inside the front door (house.spareTools, Loot.spawnHeist), so nobody who got
--     in another way is boarded in.
--   • The yard: gone to weeds, dead trees, a sagging split-rail fence with its gate hanging open,
--     broken flagstones up to a porch whose corner has collapsed.
--   • Ground floor (46 × 32): the hall with the main stair (three treads gone: you climb round on
--     the fallen debris beside it); the parlor (a fireplace, sheeted furniture), the dining room,
--     the study, and the kitchen, where a stair goes down to the cellar.
--   • Upstairs: two bedrooms, the nursery and the stair room, whose steep stair climbs into the
--     attic under the roof (a hole in it lets the moon in).
--   • The cellar: shelves, a workbench, the boiler, an old safe, and an iron-barred cell (phase
--     2c, `house.cell`: the barred door tagged "CareerCell") with its key on a little table a
--     few studs outside the bars, by a lantern: the only light inside.
--   • Inside it's unlit but for moonlight through the boards' gaps (shadowed spots outside, so
--     the planks stripe it) and dust drifting in it.
-- Plot frame (LandmarkKit): local -Z faces the street. Layout for the 90 × 70 plot.

local CollectionService = game:GetService("CollectionService")

local Parts = require(script.Parent.Parts)
local Kit = require(script.Parent.LandmarkKit)
local Furniture = require(script.Parent.Furniture)
local LandmarkLooks = require(script.Parent.LandmarkLooks)
local OutLooks = require(script.Parent.OutLooks)
local RoomLooks = require(script.Parent.RoomLooks)
local Nature = require(script.Parent.Parent.Parent.Parent.Map.Nature)

local Abandoned = {}

local M = Parts.M
local C = Parts.C

local FLOOR = 1.6 -- the ground floor above the ground (a stone foundation)
local WALL_H = 10.4
local SLAB = 0.6
local F2 = FLOOR + WALL_H + SLAB -- 12.6
local EAVE = F2 + WALL_H -- 23.0: the upstairs ceiling, the roof's foot
local ATTIC = EAVE + 0.4 -- the attic floor
local RISE = 11 -- the ridge above the eaves
local CELLAR = FLOOR - WALL_H - SLAB -- -9.4
local CEIL0 = FLOOR - SLAB -- 1.0: the cellar's ceiling
local HX0, HX1, HZ0, HZ1 = -23, 23, -16, 16 -- the outside walls' centre lines
local HALL = 5 -- the hall's walls at x = ±5
local IN = 0.4 -- an outside wall's inner face, from its line
local IW = 0.25 -- half an inside wall
local CX0, CX1, CZ0, CZ1 = 5, 22, -12, 15 -- the cellar (under the east wing)
-- The cellar's hole (2026-12-14). Dug exactly to the cellar's walls (Kit.carve), the earth rounded
-- back in: it lay over most of the floor and stood up to 8 studs high along the walls, the cell's
-- cot and bucket under it. With CELLAR_DRY the hole is CELLAR_PACK wider and deeper and the gap is
-- packed with the foundation's stone (Kit.pit): outside the east and the back wall the packing's
-- top shows as a stone footing at the ground. false: the hole as it was.
local CELLAR_DRY = true
local CELLAR_PACK = 4.4
local MS = { x0 = -HALL + IW, x1 = -0.75, z0 = -5, z1 = 13 } -- the main stair, rising +Z
local MS_STEPS = 13
local MS_GONE = { [6] = true, [7] = true, [8] = true }
local MS_HOLE = { x0 = -HALL + IW, x1 = 2, z0 = -5, z1 = 13 } -- its well (wide: the debris climbs in it)
local CS = { x0 = 17.5, x1 = 21.6, z0 = 1, z1 = 13 } -- the cellar stair, rising +Z to the kitchen
local AS = { x0 = 8, x1 = 20, z0 = 2 + IW, z1 = 6 } -- the attic stair, rising +X
local CELL = { x0 = CX0 + IN, x1 = 13.6, z0 = CZ0 + IN, z1 = -3.4 } -- the cell, in the cellar's corner
local CELL_A0, CELL_A1 = 8.2, 11.4 -- its door, on the +Z side; hinged at the +X end
local KEY_AT = Vector3.new(17, 0, -8.1) -- the key's table (x, z), 3.4 off the cell's bars

local SIDING = Color3.fromRGB(84, 80, 74)
local TRIM = Color3.fromRGB(122, 116, 104)
local BOARD = Color3.fromRGB(112, 96, 76)
local FLOORING = Color3.fromRGB(92, 78, 62)
local OLD_WOOD = Color3.fromRGB(78, 58, 44)
local SHEET = Color3.fromRGB(190, 186, 174)
local STONE = Color3.fromRGB(96, 94, 90)
local ROOF = Color3.fromRGB(50, 48, 50)
local IRON = Color3.fromRGB(44, 42, 40)
local BRASS = Color3.fromRGB(186, 150, 82)
local MOON = Color3.fromRGB(150, 172, 214)
local HAY = Color3.fromRGB(170, 146, 92)
local PAPER = { -- faded wallpaper, one per floor's rooms
	Color3.fromRGB(104, 106, 90),
	Color3.fromRGB(116, 98, 92),
	Color3.fromRGB(120, 110, 94),
	Color3.fromRGB(94, 100, 102),
}

local function V(x: number, z: number): Vector2
	return Vector2.new(x, z)
end

-- A sheet thrown over a piece of furniture: the draped body, its skirt and (unless loot goes on
-- top) a lump. Returns the CFrame at the middle of its top (world), for a loot spot.
-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "dustsheet": Neighborhood/RoomLooks' draped cloth, over a
-- seat that faces `face` where there was a lump, round the same flat-topped box where loot goes
-- on top; `off` keeps the cloth out of a wall. The dice are drawn as they were either way.)
local function sheeted(
	b: Kit.B,
	parent: Instance,
	x: number,
	y: number,
	z: number,
	sx: number,
	sz: number,
	h: number,
	lump: boolean?,
	face: number?,
	off: Vector3?
): CFrame
	local cf = Kit.cf(b, x, y, z)
	local col = Parts.jitter(b.rng, SHEET, 0.05)
	local shift, turn = 0, 0
	if lump then
		shift = b.rng:NextNumber(-0.2, 0.2)
		turn = b.rng:NextNumber(-0.1, 0.1)
	end
	if RoomLooks.sheet(parent, cf, sx, sz, h, col, if lump then { shift, turn } else nil, face, off) then
		return cf * CFrame.new(0, h, 0)
	end
	Parts.part(parent, Vector3.new(sx, h, sz), cf * CFrame.new(0, h / 2, 0), col, M.Fabric, { Name = "Sheet" })
	Parts.deco(
		parent,
		Vector3.new(sx + 0.3, 0.9, sz + 0.3),
		cf * CFrame.new(0, 0.45, 0),
		col:Lerp(Color3.new(), 0.08),
		M.Fabric
	)
	if lump then
		Parts.deco(
			parent,
			Vector3.new(sx * 0.7, 0.45, sz * 0.75),
			cf * CFrame.new(shift, h + 0.1, 0) * CFrame.Angles(0, turn, 0),
			col,
			M.Fabric
		)
	end
	return cf * CFrame.new(0, h, 0)
end

-- An old chest on the floor at local (x, y, z), w along X: one loot spot on its lid.
local function chest(b: Kit.B, parent: Instance, x: number, y: number, z: number, w: number, loot: { CFrame })
	local d, h = 1.7, 2.0
	local col = Parts.jitter(b.rng, OLD_WOOD, 0.15)
	-- ("trunk": RoomLooks' travelling trunk on the same box, its lock to -Z)
	if not RoomLooks.trunk(parent, Kit.cf(b, x, y, z), w, d, h, col) then
		Kit.box(b, parent, x - w / 2, x + w / 2, y, y + h, z - d / 2, z + d / 2, col, M.Wood, { Name = "Chest" })
		for _, sx in { -1, 1 } do
			Kit.dbox(
				b,
				parent,
				x + sx * w * 0.3 - 0.12,
				x + sx * w * 0.3 + 0.12,
				y,
				y + h + 0.03,
				z - d / 2 - 0.03,
				z + d / 2 + 0.03,
				IRON,
				M.CorrodedMetal
			)
		end
	end
	table.insert(loot, Kit.cf(b, x, y + h + 0.03, z, b.rng:NextNumber(-0.3, 0.3)))
end

-- A plain wooden chair at local (x, y, z) facing `yaw`; knocked over onto its back if `fallen`.
local function chair(b: Kit.B, parent: Instance, x: number, y: number, z: number, yaw: number, fallen: boolean?)
	local cf = Kit.cf(b, x, y, z, yaw)
	if fallen then
		cf = cf * CFrame.new(0, 0, 0.8) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, 0, -0.8)
	end
	local col = Parts.jitter(b.rng, OLD_WOOD, 0.15)
	-- ("ruinchair": RoomLooks' ladder-back chair gone dark, in the same place)
	if RoomLooks.chair(parent, cf, col, OLD_WOOD) then
		return
	end
	Parts.part(parent, Vector3.new(1.6, 0.25, 1.6), cf * CFrame.new(0, 1.55, 0), col, M.Wood, { Name = "Chair" })
	Parts.part(parent, Vector3.new(1.6, 1.8, 0.2), cf * CFrame.new(0, 2.55, 0.7), col, M.Wood, { Name = "Chair" })
	for _, sx in { -0.7, 0.7 } do
		Parts.part(parent, Vector3.new(0.18, 1.45, 1.5), cf * CFrame.new(sx, 0.72, 0), col, M.Wood, { Name = "Chair" })
	end
end

-- A cobweb strung across the corner at local (cx, cz) under a ceiling at yTop; (sx, sz) point
-- into the room.
local function web(b: Kit.B, parent: Instance, cx: number, cz: number, sx: number, sz: number, yTop: number, s: number)
	local pa = Kit.pos(b, cx + sx * s, yTop, cz)
	local pb = Kit.pos(b, cx, yTop, cz + sz * s * 0.8)
	local zv = (pb - pa).Unit
	local yv = -Vector3.yAxis
	local h = s * 0.7
	-- ("cobweb": RoomLooks' thinner veil with the web's threads on it)
	if RoomLooks.web(parent, pa, pb, h) then
		return
	end
	Parts.wedge(
		parent,
		Vector3.new(0.05, h, (pb - pa).Magnitude),
		CFrame.fromMatrix((pa + pb) / 2 - Vector3.new(0, h / 2, 0), yv:Cross(zv), yv, zv),
		Color3.fromRGB(220, 220, 214),
		M.Fabric,
		{
			Name = "Cobweb",
			Transparency = 0.72,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
		}
	)
end

-- Moonlight: an unseen shadowed spot at local `at` aimed at local `aim` (outside, through a gap).
local function moonbeam(
	b: Kit.B,
	parent: Instance,
	at: Vector3,
	aim: Vector3,
	range: number,
	angle: number,
	brightness: number
)
	local p, t = Kit.pos(b, at.X, at.Y, at.Z), Kit.pos(b, aim.X, aim.Y, aim.Z)
	local src = Parts.deco(parent, Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(p, t), MOON, M.SmoothPlastic, {
		Name = "Moonlight",
		Transparency = 1,
	})
	b.lights += 1
	Parts.spotLight(src, Enum.NormalId.Front, range, angle, brightness, MOON, true)
end

-- Dust hanging in a room's air (only seen where light falls: LightInfluence 1).
local function dust(b: Kit.B, parent: Instance, x: number, y: number, z: number, size: Vector3)
	pcall(function()
		local p = Parts.deco(parent, size, Kit.cf(b, x, y, z), Color3.new(1, 1, 1), M.SmoothPlastic, {
			Name = "Dust",
			Transparency = 1,
		})
		local e = Instance.new("ParticleEmitter")
		e.Name = "Motes"
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Rate = 5
		e.Lifetime = NumberRange.new(8, 12)
		e.Speed = NumberRange.new(0.05, 0.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Size = NumberSequence.new(0.07)
		e.Transparency = NumberSequence.new(0.35)
		e.Color = ColorSequence.new(Color3.fromRGB(230, 228, 220))
		e.LightInfluence = 1
		e.Drag = 1
		e.Parent = p
	end)
end

-- Boards nailed over an opening's outside (Kit.wall's onOpening info).
local function boards(b: Kit.B, folder: Instance, info: Kit.OpeningInfo, kind: string, list: { Model })
	local rng = b.rng
	local up = Vector3.yAxis
	local out = info.outward
	local base = CFrame.fromMatrix(info.cf.Position + out * (Kit.EXT_T / 2 + 0.1), up:Cross(out), up)
	local w, h = info.w, info.h
	local m = Parts.model(if kind == "Door" then "BoardedDoor" else "BoardedWindow", folder)
	-- Planks across, 0.85 wide with gaps under half a stud: nothing gets through, light does.
	local n = math.max(3, math.floor((h - 0.3) / 1.25) + 1)
	local mid = math.ceil(n / 2)
	for i = 1, n do
		local y = -h / 2 + 0.55 + (h - 1.1) * (i - 1) / (n - 1)
		local len = w + 1 + rng:NextNumber(-0.15, 0.35)
		local board = Parts.part(
			m,
			Vector3.new(len, 0.85, 0.2),
			base
				* CFrame.new(rng:NextNumber(-0.25, 0.25), y + rng:NextNumber(-0.06, 0.06), (i % 2) * 0.05)
				* CFrame.Angles(0, 0, rng:NextNumber(-0.08, 0.08)),
			Parts.jitter(rng, BOARD, 0.14),
			M.WoodPlanks,
			{ Name = "Board" }
		)
		if i == mid then
			m.PrimaryPart = board
		end
	end
	if kind == "Door" then
		-- A brace across the doorway.
		local diag = math.sqrt(w * w + h * h) - 0.8
		local a = math.atan2(h - 0.6, w) * (if rng:NextNumber() < 0.5 then 1 else -1)
		Parts.part(
			m,
			Vector3.new(diag, 0.8, 0.2),
			base * CFrame.new(0, 0, 0.22) * CFrame.Angles(0, 0, a),
			BOARD,
			M.WoodPlanks,
			{
				Name = "Board",
			}
		)
	end
	m:SetAttribute("HouseId", b.id)
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Floor", info.floor)
	m:SetAttribute("Inward", -out)
	CollectionService:AddTag(m, "CareerBoards")
	table.insert(list, m)
end

-- A broken upper window: the gap, a couple of shards in its corners, a torn curtain inside.
local function brokenWindow(parent: Instance, info: Kit.OpeningInfo)
	local up = Vector3.yAxis
	local out = info.outward
	local along = up:Cross(out)
	local c = info.cf.Position
	local w, h = info.w, info.h
	local function shard(corner: Vector3, alongSign: number, upSign: number, s: number)
		-- (A wedge's right angle sits at its local (-Y, +Z): there, at the frame's corner.)
		local yv, zv = up * upSign, along * alongSign
		Parts.wedge(
			parent,
			Vector3.new(0.06, s * 1.3, s),
			CFrame.fromMatrix(corner - zv * (s / 2) + yv * (s * 0.65), yv:Cross(zv), yv, zv),
			Color3.fromRGB(120, 132, 136),
			M.Glass,
			{
				Name = "Shard",
				Transparency = 0.45,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				CastShadow = false,
			}
		)
	end
	shard(c + along * (w / 2) - up * (h / 2), 1, 1, 1.4)
	shard(c - along * (w / 2) + up * (h / 2), -1, -1, 1.1)
	local inside = c - out * (Kit.EXT_T / 2 + 0.08)
	-- ("tatters": RoomLooks' round rod on its brackets and the curtain in strips)
	local rodAt = CFrame.fromMatrix(inside + up * (h / 2 + 0.35), along, up)
	if RoomLooks.tatters(parent, rodAt, w, h, Color3.fromRGB(120, 104, 96)) then
		return
	end
	Parts.deco(
		parent,
		Vector3.new(w + 0.8, 0.12, 0.12),
		CFrame.fromMatrix(inside + up * (h / 2 + 0.35), along, up),
		IRON,
		M.Metal
	)
	Parts.deco(
		parent,
		Vector3.new(1.3, h * 0.75, 0.06),
		CFrame.fromMatrix(inside + up * (h / 2 + 0.3 - h * 0.375) + along * (w / 2 - 0.4), along, up)
			* CFrame.Angles(0, 0, 0.06),
		Color3.fromRGB(120, 104, 96),
		M.Fabric,
		{ Name = "Curtain", Transparency = 0.15 }
	)
end

-- A sagging split-rail fence from local (ax, az) to (bx, bz) (along X or Z), left open over
-- `gaps` ({ s0, s1 } along it).
local function fence(b: Kit.B, parent: Instance, ax: number, az: number, bx: number, bz: number, gaps: { { number } }?)
	local rng = b.rng
	local alongX = math.abs(az - bz) < 1e-3
	local s0 = if alongX then math.min(ax, bx) else math.min(az, bz)
	local s1 = if alongX then math.max(ax, bx) else math.max(az, bz)
	local line = if alongX then az else ax
	local function open(sa: number, sb: number): boolean
		for _, g in gaps or {} do
			if sb > g[1] + 0.01 and sa < g[2] - 0.01 then
				return true
			end
		end
		return false
	end
	local stations: { number } = {}
	local n = math.max(1, math.floor((s1 - s0) / 5.5 + 0.5))
	for i = 0, n do
		table.insert(stations, s0 + (s1 - s0) * i / n)
	end
	for _, g in gaps or {} do
		table.insert(stations, g[1])
		table.insert(stations, g[2])
	end
	table.sort(stations)
	local col = C.Fence:Lerp(Color3.fromRGB(70, 66, 60), 0.45)
	-- Each post's frame (leaning a little), for the rails to hang off.
	local frames: { CFrame } = {}
	for i, s in stations do
		local x, z = if alongX then s else line, if alongX then line else s
		local lean = CFrame.Angles(rng:NextNumber(-0.1, 0.1), 0, rng:NextNumber(-0.1, 0.1))
		frames[i] = Kit.cf(b, x, 0, z) * lean
		Parts.part(
			parent,
			Vector3.new(0.55, 4.6, 0.55),
			frames[i] * CFrame.new(0, 1.7, 0),
			Parts.jitter(rng, col, 0.12),
			M.Wood,
			{
				Name = "FencePost",
			}
		)
	end
	for i = 1, #stations - 1 do
		local sa, sb = stations[i], stations[i + 1]
		if sb - sa > 0.5 and not open(sa, sb) then
			local r = rng:NextNumber()
			local fa, fb = frames[i], frames[i + 1]
			for k, y in { 1.5, 3.1 } do
				local pa, pb = fa * Vector3.new(0, y, 0), fb * Vector3.new(0, y, 0)
				local rc = Parts.jitter(rng, col, 0.12)
				if r < 0.12 then
					-- Down: the rail lies in the weeds under its span.
					local ga, gb = fa * Vector3.new(0, 0, 0), fb * Vector3.new(0, 0, 0)
					local side = b.frame:VectorToWorldSpace(
						if alongX then Vector3.new(0, 0, k * 0.5) else Vector3.new(k * 0.5, 0, 0)
					)
					Parts.beam(
						parent,
						ga + side + Vector3.new(0, 0.15, 0),
						gb + side + Vector3.new(0, 0.15, 0),
						0.3,
						0.3,
						rc,
						M.Wood
					)
				elseif r < 0.3 and k == 2 then
					-- Sagging in the middle.
					local m = (pa + pb) / 2 - Vector3.new(0, 0.8, 0)
					Parts.beam(parent, pa, m, 0.3, 0.3, rc, M.Wood)
					Parts.beam(parent, m, pb, 0.3, 0.3, rc, M.Wood)
				elseif r < 0.42 and k == 2 then
					-- Torn off one post: its far end in the grass.
					Parts.beam(parent, pa, fb * Vector3.new(0, 0.15, 0) + (pa - pb).Unit * 0.6, 0.3, 0.3, rc, M.Wood)
				else
					Parts.beam(parent, pa, pb, 0.3, 0.3, rc, M.Wood)
				end
			end
		end
	end
end

function Abandoned.build(parent: Instance, plot: Kit.Plot): { [string]: any }
	local W, D = plot.size.X, plot.size.Y
	local b = Kit.new(parent, plot, {
		id = "Abandoned",
		name = "the old house",
		kind = "Abandoned",
		tier = 4,
		floors = 2,
		basement = true,
		seed = 6113,
		trim = TRIM,
	})
	-- The house sits a little back from the plot's middle (a deeper front yard).
	local oz = 2
	b.frame = plot.cf * CFrame.new(0, 0, oz)
	local FE = -D / 2 - oz -- the plot's front edge (local)
	local BE = D / 2 - oz -- its back edge
	local SX = W / 2 -- its sides
	local house = b.house
	local rng = b.rng
	local shell, inner, grounds = b.shell, b.interior, b.grounds
	local cellar = Parts.folder("Cellar", b.model)
	local boardsFolder = Parts.folder("Boards", b.model)
	local lightsFolder = Parts.folder("Moonlight", b.model)
	local boardList: { Model } = {}
	house.boards = boardList
	local paperG = Parts.jitter(rng, PAPER[1], 0.05)
	local paperU = Parts.jitter(rng, PAPER[2], 0.05)
	local paperHall = Parts.jitter(rng, PAPER[3], 0.05)

	-- Terrain: bare dirt round the house; the cellar dug out. ---------------------------------------
	Kit.paint(b, HX0 - 2, HZ0 - 8, HX1 + 2, HZ1 + 4, M.Ground)
	if CELLAR_DRY then
		-- (In front the packing stops 0.1 short of the foundation's face: nothing of it shows there.)
		Kit.pit(b, cellar, CX0 - IN, CX1 + IN, CELLAR - 0.6, 2.4, CZ0 - IN, CZ1 + IN, {
			x0 = CELLAR_PACK,
			x1 = CELLAR_PACK,
			z0 = math.min(CELLAR_PACK, (CZ0 - IN) - (HZ0 - 0.4)),
			z1 = CELLAR_PACK,
			y = CELLAR_PACK,
		}, STONE, M.Cobblestone)
	else
		Kit.carve(b, CX0 - IN, CX1 + IN, CELLAR - 1.2, 2.4, CZ0 - IN, CZ1 + IN)
	end

	-- The shell. ------------------------------------------------------------------------------------
	-- Openings: every one a gap. The ground floor's and the front's get boards; the rest of the
	-- upstairs windows are broken.
	local broken: { [Kit.Op]: boolean } = {}
	local function onOpening(op: Kit.Op, info: Kit.OpeningInfo)
		if op.kind ~= "gap" then
			return
		end
		if broken[op] then
			brokenWindow(shell, info)
		else
			boards(b, boardsFolder, info, if (op.bottom or 2.6) < 0.5 then "Door" else "Window", boardList)
		end
	end
	local function gap(c: number, w: number, bottom: number?, top: number?): Kit.Op
		return { c = c, w = w, kind = "gap", bottom = bottom, top = top }
	end
	local function brokenGap(c: number, w: number): Kit.Op
		local op = gap(c, w)
		broken[op] = true
		return op
	end
	local function ext(
		a: Vector2,
		bb: Vector2,
		out: number,
		y0: number,
		h: number,
		floor: number,
		inColor: Color3,
		ops: { Kit.Op }
	)
		Kit.wall(b, {
			a = a,
			b = bb,
			y0 = y0,
			h = h,
			floor = floor,
			ext = true,
			out = out,
			color = SIDING,
			mat = M.WoodPlanks,
			inColor = inColor,
			inMat = M.Plaster,
			ops = ops,
			onOpening = onOpening,
		})
	end
	-- Ground floor (its walls run up past the upstairs floor's edge).
	local GH = WALL_H + SLAB
	ext(V(HX0, HZ0), V(HX1, HZ0), -1, FLOOR, GH, 0, paperG, {
		gap(-14, 5),
		gap(0, 4.4, 0, 8.4),
		gap(14, 5),
	})
	ext(V(HX0, HZ1), V(HX1, HZ1), 1, FLOOR, GH, 0, paperG, {
		gap(-18, 4.6),
		gap(-10, 4.6),
		gap(10, 4.2, 0, 8.2),
		gap(18.5, 3.6, 3.6, 7.2),
	})
	ext(V(HX0, HZ0), V(HX0, HZ1), -1, FLOOR, GH, 0, paperG, { gap(-8, 5), gap(9, 5) })
	ext(V(HX1, HZ0), V(HX1, HZ1), 1, FLOOR, GH, 0, paperG, { gap(-8, 5), gap(6, 4) })
	-- Upstairs.
	ext(V(HX0, HZ0), V(HX1, HZ0), -1, F2, WALL_H, 1, paperU, { gap(-14, 5), gap(0, 4), gap(14, 5) })
	ext(V(HX0, HZ1), V(HX1, HZ1), 1, F2, WALL_H, 1, paperU, { brokenGap(-14, 5), brokenGap(14, 5) })
	ext(V(HX0, HZ0), V(HX0, HZ1), -1, F2, WALL_H, 1, paperU, { brokenGap(-8, 5), gap(9, 5) })
	ext(V(HX1, HZ0), V(HX1, HZ1), 1, F2, WALL_H, 1, paperU, { gap(-8, 5), brokenGap(9, 5) })

	-- The foundation (a stone ring under the walls), floors, ceilings.
	Kit.slab(b, shell, HX0 - 0.5, HX1 + 0.5, HZ0 - 0.5, HZ1 + 0.5, FLOOR, FLOOR + 0.8, STONE, M.Cobblestone, {
		{ x0 = HX0 + IN, x1 = HX1 - IN, z0 = HZ0 + IN, z1 = HZ1 - IN },
	}, { Name = "Foundation" })
	Kit.slab(b, shell, HX0 + IN, HX1 - IN, HZ0 + IN, HZ1 - IN, FLOOR, SLAB, FLOORING, M.WoodPlanks, { CS })
	Kit.slab(b, shell, HX0 + IN, HX1 - IN, HZ0 + IN, HZ1 - IN, F2, SLAB, FLOORING, M.WoodPlanks, { MS_HOLE })
	Kit.slab(b, shell, HX0 - IN, HX1 + IN, HZ0 - IN, HZ1 + IN, ATTIC, ATTIC - EAVE, OLD_WOOD, M.WoodPlanks, { AS })
	-- Trim: corner boards, the band between the storeys, a sagging gutter.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (HX1 + IN), sz * (HZ1 + IN)
			Kit.dbox(b, shell, x - 0.45, x + 0.45, FLOOR - 0.2, EAVE, z - 0.45, z + 0.45, TRIM, M.Wood)
		end
	end
	Kit.dbox(b, shell, HX0 - 0.55, HX1 + 0.55, F2 - SLAB, F2, HZ0 - 0.55, HZ0 - 0.4, TRIM, M.Wood)
	Kit.dbox(b, shell, HX0 - 0.55, HX1 + 0.55, F2 - SLAB, F2, HZ1 + 0.4, HZ1 + 0.55, TRIM, M.Wood)
	Kit.dbox(b, shell, HX0 - 0.55, HX0 - 0.4, F2 - SLAB, F2, HZ0 - 0.4, HZ1 + 0.4, TRIM, M.Wood)
	Kit.dbox(b, shell, HX1 + 0.4, HX1 + 0.55, F2 - SLAB, F2, HZ0 - 0.4, HZ1 + 0.4, TRIM, M.Wood)
	Parts.beam(
		shell,
		Kit.pos(b, HX0 - 1.2, EAVE - 1.0, HZ0 - 1.7),
		Kit.pos(b, 6, EAVE - 1.15, HZ0 - 1.7),
		0.4,
		0.35,
		IRON,
		M.CorrodedMetal,
		{
			CanCollide = false,
			CastShadow = false,
		}
	)
	Parts.beam(
		shell,
		Kit.pos(b, 6, EAVE - 1.15, HZ0 - 1.7),
		Kit.pos(b, HX1 + 0.8, EAVE - 3.2, HZ0 - 1.5),
		0.4,
		0.35,
		IRON,
		M.CorrodedMetal,
		{
			CanCollide = false,
			CastShadow = false,
		}
	)
	-- Shutters, some hanging off a hinge.
	for _, s in
		{ { -17.2, FLOOR + 5.1, 0 }, { 11.2, FLOOR + 5.1, 0.32 }, { -10.8, F2 + 5.1, -0.25 }, { 16.8, F2 + 5.1, 0 } }
	do
		local cf = Kit.cf(b, s[1], s[2], HZ0 - IN - 0.12) * CFrame.Angles(0, 0, s[3])
		Parts.deco(shell, Vector3.new(1.3, 5.2, 0.14), cf, Color3.fromRGB(58, 64, 60), M.WoodPlanks)
	end
	-- Siding torn off in patches.
	for _, p in { { -6, 6, -1 }, { 19, 17, -1 }, { -20, 18, 1 }, { 8, 4.5, 1 } } do
		local z = if p[3] < 0 then HZ0 - IN - 0.03 else HZ1 + IN + 0.03
		Kit.dbox(
			b,
			shell,
			p[1] - 1.4,
			p[1] + 1.4,
			p[2] - 1.1,
			p[2] + 1.1,
			z - 0.02,
			z + 0.02,
			Color3.fromRGB(46, 42, 38),
			M.Wood
		)
	end

	-- The roof: a gable along X, a hole in its back slope over the attic; a crooked chimney. --------
	do
		local w, d = (HX1 - HX0) + Kit.EXT_T, (HZ1 - HZ0) + Kit.EXT_T
		local over = 1.2
		local theta = math.atan(RISE / (d / 2))
		local dz = d / 2 + over
		local dy = RISE * dz / (d / 2)
		local len = dz / math.cos(theta)
		local t = 0.5
		local wx = w / 2 + over
		local HX_A, HX_B, HS_A, HS_B = 10, 13.2, -1.2, 1.6 -- the hole: x, and along the slope
		for _, side in { -1, 1 } do
			local normal = Vector3.new(0, math.cos(theta), side * math.sin(theta))
			local c = Vector3.new(0, EAVE + RISE - dy / 2, side * dz / 2) + normal * (t / 2)
			local plane = b.frame * CFrame.new(c) * CFrame.Angles(side * theta, 0, 0)
			local function piece(x0: number, x1: number, s0: number, s1: number)
				Parts.part(
					shell,
					Vector3.new(x1 - x0, t, s1 - s0),
					plane * CFrame.new((x0 + x1) / 2, 0, (s0 + s1) / 2),
					ROOF,
					M.Slate,
					{
						Name = "Roof",
					}
				)
			end
			if side == 1 then
				piece(-wx, HX_A, -len / 2, len / 2)
				piece(HX_B, wx, -len / 2, len / 2)
				piece(HX_A, HX_B, -len / 2, HS_A)
				piece(HX_A, HX_B, HS_B, len / 2)
				-- Splintered battens across the hole.
				Parts.deco(
					shell,
					Vector3.new(HX_B - HX_A + 0.6, 0.2, 0.35),
					plane * CFrame.new((HX_A + HX_B) / 2 + 0.3, -0.2, 0.1) * CFrame.Angles(0, 0.2, 0),
					OLD_WOOD,
					M.Wood
				)
				-- The moon through it, onto the attic floor by the stair.
				local l = b.frame:PointToObjectSpace(plane * Vector3.new((HX_A + HX_B) / 2, 0, (HS_A + HS_B) / 2))
				local aim = Vector3.new(l.X, ATTIC, 1)
				moonbeam(b, lightsFolder, l + (l - aim).Unit * 14, aim, 40, 24, 1.6)
			else
				piece(-wx, wx, -len / 2, len / 2)
			end
			-- Slipped slates: darker patches on the slope.
			for _ = 1, 3 do
				local px, ps = rng:NextNumber(-wx + 3, wx - 3), rng:NextNumber(-len / 2 + 2, len / 2 - 2)
				if side == -1 or px < HX_A - 2 or px > HX_B + 2 then
					Parts.deco(
						shell,
						Vector3.new(rng:NextNumber(2, 4), 0.06, rng:NextNumber(1.5, 3)),
						plane * CFrame.new(px, t / 2 + 0.02, ps),
						Color3.fromRGB(34, 32, 34),
						M.Slate
					)
				end
			end
		end
		Parts.deco(
			shell,
			Vector3.new(w + over * 2, 0.4, 0.9),
			b.frame * CFrame.new(0, EAVE + RISE + 0.3, 0),
			ROOF:Lerp(Color3.new(), 0.2),
			M.Slate
		)
		-- Gable ends: two wedges each, on the end walls' lines.
		for _, x in { HX0, HX1 } do
			local size = Vector3.new(Kit.EXT_T, RISE, d / 2)
			Parts.wedge(shell, size, b.frame * CFrame.new(x, EAVE + RISE / 2, -d / 4), SIDING, M.WoodPlanks)
			Parts.wedge(
				shell,
				size,
				b.frame * CFrame.new(x, EAVE + RISE / 2, d / 4) * CFrame.Angles(0, math.pi, 0),
				SIDING,
				M.WoodPlanks
			)
		end
		-- The chimney, from the attic floor up through the back slope, leaning a little.
		Parts.part(
			shell,
			Vector3.new(2.6, EAVE + RISE + 3.5 - ATTIC, 2.6),
			b.frame * CFrame.new(-16, (ATTIC + EAVE + RISE + 3.5) / 2, 4.2) * CFrame.Angles(0.02, 0, 0.025),
			Color3.fromRGB(88, 60, 52),
			M.Brick,
			{
				Name = "Chimney",
			}
		)
	end

	-- The porch: its east corner has given way (no post, the boards sloping into the weeds). -----
	do
		local deck = Color3.fromRGB(96, 84, 70)
		local top = FLOOR - 0.15
		Kit.box(
			b,
			grounds,
			-9,
			4,
			-0.3,
			top - 0.3,
			-22,
			HZ0 - IN,
			Color3.fromRGB(58, 52, 46),
			M.WoodPlanks,
			{ Name = "Skirt" }
		)
		Kit.box(b, grounds, -9, 4, top - 0.3, top, -22, HZ0 - IN, deck, M.WoodPlanks, { Name = "Porch" })
		Parts.part(
			grounds,
			Vector3.new(5.2, 0.3, 5.6),
			b.frame * CFrame.new(4, top, -19.2) * CFrame.Angles(0, 0, -0.27) * CFrame.new(2.6, -0.15, 0),
			deck:Lerp(Color3.new(), 0.1),
			M.WoodPlanks,
			{
				Name = "Porch",
			}
		)
		Kit.box(b, grounds, -2.6, 2.6, -0.3, 0.5, -24.2, -23.1, STONE, M.Concrete, { Name = "Step" })
		Kit.box(b, grounds, -2.6, 2.6, -0.3, 1.0, -23.1, -22, STONE, M.Concrete, { Name = "Step" })
		for _, x in { -8.6, -2.9, 2.9 } do
			Kit.column(b, grounds, x, top, -21.6, 9.0, 0.7, TRIM, M.Wood)
		end
		-- The fourth post, down in the grass; broken boards round it.
		Parts.beam(
			grounds,
			Kit.pos(b, 9.8, 0.35, -21.2),
			Kit.pos(b, 13.9, 0.35, -24.8),
			0.7,
			0.7,
			TRIM:Lerp(Color3.new(), 0.25),
			M.Wood
		)
		Parts.part(grounds, Vector3.new(3.4, 0.2, 0.9), Kit.cf(b, 10.4, 0.1, -23.4, 0.5), deck, M.WoodPlanks)
		Parts.part(grounds, Vector3.new(2.8, 0.2, 0.9), Kit.cf(b, 7.6, 0.1, -25.2, -0.3), deck, M.WoodPlanks)
		-- Its roof: a header on the posts, the slope; the corner beyond the last post hangs down.
		Kit.box(b, grounds, -9.2, 4.2, 10.45, 10.75, -21.95, -21.25, TRIM, M.Wood, { Name = "Header" })
		local slope = -0.144
		Parts.part(
			grounds,
			Vector3.new(13.6, 0.35, 6.3),
			b.frame * CFrame.new(-2.8, 11.18, -19.5) * CFrame.Angles(slope, 0, 0),
			ROOF,
			M.Slate,
			{
				Name = "PorchRoof",
			}
		)
		Parts.part(
			grounds,
			Vector3.new(5.6, 0.35, 6.3),
			b.frame
				* CFrame.new(4, 11.35, -19.5)
				* CFrame.Angles(slope, 0, 0)
				* CFrame.Angles(0, 0, -0.32)
				* CFrame.new(2.8, -0.175, 0),
			ROOF,
			M.Slate,
			{
				Name = "PorchRoof",
			}
		)
		-- The back stoop.
		Kit.box(b, grounds, 7, 13, -0.3, 1.3, HZ1 + IN, 19, deck, M.WoodPlanks, { Name = "Stoop" })
		Kit.box(b, grounds, 8, 12, -0.3, 0.65, 19, 20, STONE, M.Concrete, { Name = "Step" })
	end

	-- The yard. ----------------------------------------------------------------------------------------
	local FZ = FE + 1.2 -- the front fence's line
	fence(b, grounds, -SX + 1, FZ, SX - 1, FZ, { { -3, 3 } })
	fence(b, grounds, -SX + 1, FZ, -SX + 1, BE - 1.5)
	fence(b, grounds, SX - 1, FZ, SX - 1, BE - 1.5)
	-- The gate hangs open into the yard, its far end in the grass.
	do
		local leaf = Kit.cf(b, -2.9, 0.2, FZ) * CFrame.Angles(0, -1.75, 0) * CFrame.Angles(0, 0, -0.2)
		local col = C.Fence:Lerp(Color3.fromRGB(70, 66, 60), 0.4)
		for _, y in { 0.8, 2.6 } do
			Parts.part(
				grounds,
				Vector3.new(5.2, 0.3, 0.2),
				leaf * CFrame.new(2.6, y, 0),
				col,
				M.Wood,
				{ Name = "Gate" }
			)
		end
		Parts.part(grounds, Vector3.new(0.3, 2.4, 0.2), leaf * CFrame.new(5.05, 1.7, 0), col, M.Wood, { Name = "Gate" })
		Parts.part(
			grounds,
			Vector3.new(5.6, 0.3, 0.2),
			leaf * CFrame.new(2.6, 1.7, 0.05) * CFrame.Angles(0, 0, 0.36),
			col,
			M.Wood,
			{
				Name = "Gate",
			}
		)
	end
	-- A mailbox on a leaning post outside the fence. (One Model: a car knocks it flying,
	-- Career/Ram.)
	do
		local cf = Kit.cf(b, 5, 0, FZ - 0.9) * CFrame.Angles(0.12, 0, -0.08)
		local mail = Parts.model("Mailbox", grounds)
		Parts.part(
			mail,
			Vector3.new(0.4, 4.4, 0.4),
			cf * CFrame.new(0, 1.8, 0),
			OLD_WOOD,
			M.Wood,
			{ Name = "MailboxPost" }
		)
		Parts.part(
			mail,
			Vector3.new(1.1, 1.1, 1.9),
			cf * CFrame.new(0, 4.4, 0),
			Color3.fromRGB(70, 60, 54),
			M.CorrodedMetal,
			{
				Name = "Mailbox",
			}
		)
		-- (OutLooks' "mailbox": a rounded top, a door, a plate, a brace, in rust: into the same Model)
		OutLooks.mailbox(
			mail,
			cf * CFrame.new(0, 4.4, 0),
			1.1,
			1.1,
			1.9,
			Color3.fromRGB(70, 60, 54),
			cf * Vector3.new(0, 2.9, -0.16),
			{ material = M.CorrodedMetal, wood = OLD_WOOD }
		)
		Parts.breakable(mail, "Mailbox")
	end
	-- Flagstones to the porch, cracked and sunk.
	do
		local z = FZ + 1.6
		while z < -24.8 do
			if rng:NextNumber() > 0.15 then
				Parts.part(
					grounds,
					Vector3.new(rng:NextNumber(2.2, 3), 0.25, rng:NextNumber(1.3, 1.7)),
					Kit.cf(b, rng:NextNumber(-0.4, 0.4), 0.06, z, rng:NextNumber(-0.25, 0.25))
						* CFrame.Angles(rng:NextNumber(-0.04, 0.04), 0, rng:NextNumber(-0.05, 0.05)),
					Parts.jitter(rng, STONE, 0.12),
					M.Slate,
					{ Name = "Flagstone" }
				)
			end
			z += rng:NextNumber(1.8, 2.2)
		end
	end
	-- Dead trees, weeds, overgrown bushes.
	pcall(Nature.deadTree, grounds, Kit.pos(b, -33, 0, -24), rng, 1.1)
	pcall(Nature.gnarled, grounds, Kit.pos(b, 35, 0, -26), rng, 0.9)
	pcall(Nature.snag, grounds, Kit.pos(b, 35, 0, 25), rng, 1.0)
	pcall(Nature.stump, grounds, Kit.pos(b, -31, 0, 22), rng)
	-- (Each bush and weed is planted, then stood clear of the walls and their boards, the porch
	-- with its fallen corner, its steps, and the back stoop: Parts.standClear.)
	local keep: { Parts.Solid } = {
		{ x0 = HX0 - IN - 0.5, x1 = HX1 + IN + 0.5, z0 = HZ0 - IN - 0.5, z1 = HZ1 + IN + 0.5 },
		{ x0 = -9, x1 = 9.2, z0 = -22, z1 = HZ0 },
		{ x0 = -2.6, x1 = 2.6, z0 = -24.2, z1 = -22 },
		{ x0 = 7, x1 = 13, z0 = HZ1, z1 = 20 },
	}
	for _, p in { { -21.5, -18.6 }, { 21.5, -18.6 }, { -25.6, 4 }, { 25.6, -3 }, { -14, HZ1 + 2.4 } } do
		local ok, bush = pcall(Nature.bush, grounds, Kit.pos(b, p[1], 0, p[2]), rng, true)
		if ok then
			Parts.standClear(bush, b.frame, keep)
		end
	end
	do
		local placed = 0
		local tries = 0
		while placed < 26 and tries < 200 do
			tries += 1
			local x, z = rng:NextNumber(-SX + 3, SX - 3), rng:NextNumber(FZ + 2, BE - 3)
			local inHouse = x > HX0 - 2.5 and x < HX1 + 2.5 and z > -25 and z < HZ1 + 4.5
			local onPath = math.abs(x) < 3.5 and z < -22
			local nearTree = (Vector2.new(x, z) - Vector2.new(-33, -24)).Magnitude < 4
			if not inHouse and not onPath and not nearTree then
				local ok, brush = pcall(Nature.undergrowth, grounds, Kit.pos(b, x, 0, z), rng)
				if ok then
					Parts.standClear(brush, b.frame, keep)
				end
				placed += 1
			end
		end
	end

	-- Inside walls. ----------------------------------------------------------------------------------
	local function inWall(a: Vector2, bb: Vector2, y0: number, floor: number, color: Color3, ops: { Kit.Op }?)
		Kit.wall(b, { a = a, b = bb, y0 = y0, h = WALL_H, floor = floor, color = color, mat = M.Plaster, ops = ops })
	end
	local function oldDoor(c: number, swing: number): Kit.Op
		return {
			c = c,
			w = 4.2,
			kind = "door",
			doorKind = "Inner",
			label = "Door",
			startOpen = true,
			angle = 70,
			swing = swing,
			leaf = Parts.jitter(rng, OLD_WOOD, 0.1),
		}
	end
	local zIn0, zIn1 = HZ0 + IN, HZ1 - IN
	inWall(V(-HALL, zIn0), V(-HALL, zIn1), FLOOR, 0, paperHall, { { c = -8, w = 4, kind = "arch" }, oldDoor(9, -1) })
	inWall(V(HALL, zIn0), V(HALL, zIn1), FLOOR, 0, paperHall, { oldDoor(-8, 1), { c = 8, w = 4, kind = "arch" } })
	inWall(V(HX0 + IN, 2), V(-HALL - IW, 2), FLOOR, 0, paperG, { { c = -14, w = 4, kind = "arch" } })
	inWall(V(HALL + IW, 0), V(HX1 - IN, 0), FLOOR, 0, paperG)
	inWall(V(-HALL, zIn0), V(-HALL, zIn1), F2, 1, paperHall, { { c = -8, w = 4, kind = "arch" }, oldDoor(9, -1) })
	inWall(V(HALL, zIn0), V(HALL, zIn1), F2, 1, paperHall, { { c = -8, w = 4, kind = "arch" }, oldDoor(9, 1) })
	inWall(V(HX0 + IN, 2), V(-HALL - IW, 2), F2, 1, paperU)
	inWall(V(HALL + IW, 2), V(HX1 - IN, 2), F2, 1, paperU)

	-- Stairs. ----------------------------------------------------------------------------------------
	local stairWood = Color3.fromRGB(86, 66, 50)
	-- The main stair, three treads fallen out of its middle...
	Kit.stairs(b, inner, MS, FLOOR, F2, "+z", MS_STEPS, stairWood, M.WoodPlanks, false, MS_GONE)
	do
		local rise, run = (F2 - FLOOR) / MS_STEPS, (MS.z1 - MS.z0) / MS_STEPS
		-- (stubs of the lost treads on the wall side)
		for _, i in { 6, 8 } do
			local top = FLOOR + rise * i
			local z0 = MS.z0 + (i - 1) * run
			Kit.box(
				b,
				inner,
				MS.x0,
				MS.x0 + 0.9,
				top - rise,
				top - 0.15,
				z0 + 0.1,
				z0 + run - 0.2,
				stairWood,
				M.WoodPlanks,
				{ Name = "Step" }
			)
		end
		-- ...and the wreck you climb round them on: a heap of boards up to the first sound tread.
		local top9 = FLOOR + rise * 9
		local z9 = MS.z0 + 8 * run
		local zFoot = z9 - (top9 - FLOOR) * 1.26
		Parts.wedge(
			inner,
			Vector3.new(2.5, top9 - FLOOR, z9 - zFoot),
			b.frame * CFrame.new(MS.x1 + 1.25, (FLOOR + top9) / 2, (zFoot + z9) / 2),
			Color3.fromRGB(74, 60, 48),
			M.WoodPlanks,
			{
				Name = "Debris",
			}
		)
		for k = 1, 3 do
			local zz = zFoot + (z9 - zFoot) * (k / 4)
			local yy = FLOOR + (top9 - FLOOR) * (k / 4)
			Parts.deco(
				inner,
				Vector3.new(0.9, 0.2, 3.4),
				b.frame
					* CFrame.new(MS.x1 + 1.25 + rng:NextNumber(-0.5, 0.5), yy + 0.1, zz)
					* CFrame.Angles(-math.atan((top9 - FLOOR) / (z9 - zFoot)), rng:NextNumber(-0.5, 0.5), 0),
				stairWood,
				M.WoodPlanks
			)
		end
		-- The fallen treads, on the floor under the gap.
		Parts.part(
			inner,
			Vector3.new(3.6, 0.2, 1.2),
			Kit.cf(b, -2.8, FLOOR + 0.1, 3.2, 0.3),
			stairWood,
			M.WoodPlanks,
			{ Name = "Board" }
		)
		Parts.part(
			inner,
			Vector3.new(3.4, 0.2, 1.2),
			Kit.cf(b, -2.4, FLOOR + 0.35, 4.6, -0.2) * CFrame.Angles(0, 0, 0.18),
			stairWood,
			M.WoodPlanks,
			{
				Name = "Board",
			}
		)
	end
	-- Its well upstairs: rails, one stretch broken away.
	local railWood = Color3.fromRGB(96, 74, 56)
	Kit.rail(b, inner, MS_HOLE.x1 + 0.15, MS_HOLE.z0 - 0.15, MS_HOLE.x1 + 0.15, 3, F2, railWood, "worn")
	Kit.rail(b, inner, MS_HOLE.x1 + 0.15, 6.4, MS_HOLE.x1 + 0.15, MS_HOLE.z1 + 0.15, F2, railWood, "worn")
	Kit.rail(b, inner, MS_HOLE.x0, MS_HOLE.z0 - 0.15, MS_HOLE.x1 + 0.15, MS_HOLE.z0 - 0.15, F2, railWood, "worn")
	Kit.rail(b, inner, MS.x1, MS_HOLE.z1 + 0.15, MS_HOLE.x1 + 0.15, MS_HOLE.z1 + 0.15, F2, railWood, "worn")
	Parts.part(
		inner,
		Vector3.new(0.3, 0.3, 3.4),
		Kit.cf(b, 3.4, F2 + 0.15, 4.4, 0.4),
		railWood,
		M.Wood,
		{ Name = "Rail" }
	)
	-- The cellar stair, down from the back of the kitchen (rails round its hole).
	Kit.stairs(b, inner, CS, CELLAR, FLOOR, "+z", 13, stairWood, M.WoodPlanks)
	Kit.rail(b, inner, CS.x0 - 0.15, CS.z0 - 0.15, CS.x0 - 0.15, CS.z1, FLOOR, railWood, "worn")
	Kit.rail(b, inner, CS.x1 + 0.15, CS.z0 - 0.15, CS.x1 + 0.15, CS.z1, FLOOR, railWood, "worn")
	Kit.rail(b, inner, CS.x0 - 0.15, CS.z0 - 0.15, CS.x1 + 0.15, CS.z0 - 0.15, FLOOR, railWood, "worn")
	Parts.beam(
		cellar,
		Kit.pos(b, CS.x0 - 0.2, CELLAR + 3, CS.z0 + 0.6),
		Kit.pos(b, CS.x0 - 0.2, FLOOR + 2.6, CS.z1 - 0.8),
		0.25,
		0.25,
		railWood,
		M.Wood,
		{
			Name = "Handrail",
		}
	)
	-- The attic stair: steep, up the stair room's north wall.
	Kit.stairs(b, inner, AS, F2, ATTIC, "+x", 12, stairWood, M.WoodPlanks)
	Kit.rail(b, inner, 13, AS.z1 + 0.15, AS.x1, AS.z1 + 0.15, F2, railWood, "worn")
	Kit.rail(b, inner, AS.x0 - 0.15, AS.z1 + 0.15, AS.x1 - 1, AS.z1 + 0.15, ATTIC, railWood, "worn")
	Kit.rail(b, inner, AS.x0 - 0.15, AS.z0 - 0.15, AS.x1 - 1, AS.z0 - 0.15, ATTIC, railWood, "worn")
	Kit.rail(b, inner, AS.x0 - 0.15, AS.z0 - 0.15, AS.x0 - 0.15, AS.z1 + 0.15, ATTIC, railWood, "worn")

	-- Rooms. -------------------------------------------------------------------------------------------
	local spots: { CFrame } = {} -- the creatures' (M)
	local function monster(x: number, y: number, z: number)
		table.insert(spots, Kit.cf(b, x, y, z, rng:NextNumber(-math.pi, math.pi)))
	end

	-- The parlor: a fireplace, sheeted sofa and chairs, a clock, an old chest.
	do
		local loot: { CFrame } = {}
		-- ("hearth": RoomLooks' fireplace with an open firebox, on the same four boxes: the piece
		-- stands on the floor at the middle of the wall behind it, facing the room)
		local hearthAt = Kit.cf(b, HX0 + IN, FLOOR, -2.5, -math.pi / 2)
		if not RoomLooks.hearth(inner, hearthAt, STONE, OLD_WOOD, F2 - SLAB - FLOOR) then
			Kit.box(b, inner, HX0 + IN, -21.4, FLOOR, FLOOR + 4.4, -5, 0, STONE, M.Brick, { Name = "Fireplace" })
			Kit.dbox(b, inner, -21.42, -21.36, FLOOR, FLOOR + 2.6, -3.6, -1.4, Color3.fromRGB(20, 18, 18), M.Slate)
			Kit.box(b, inner, -21.4, -20.4, FLOOR, FLOOR + 0.2, -4.2, -0.8, STONE, M.Slate, { Name = "Hearth" })
			Kit.box(
				b,
				inner,
				HX0 + IN,
				-20.9,
				FLOOR + 4.4,
				FLOOR + 4.7,
				-5.4,
				0.4,
				OLD_WOOD,
				M.Wood,
				{ Name = "Mantel" }
			)
			Kit.box(b, inner, HX0 + IN, -21.6, FLOOR + 4.7, F2 - SLAB, -4.4, -0.6, STONE, M.Brick, { Name = "Chimney" })
		end
		table.insert(loot, Kit.cf(b, -21.5, FLOOR + 4.7, -4.9, -math.pi / 2))
		table.insert(loot, Kit.cf(b, -21.5, FLOOR + 4.7, -0.1, -math.pi / 2))
		-- (the sofa and the far chair face the fire, the corner chair the room)
		sheeted(b, inner, -15.5, FLOOR, -5, 3.4, 7, 3.0, true, math.pi / 2)
		sheeted(b, inner, -19.5, FLOOR, -12, 3, 3, 3.6, true, -math.pi * 0.75)
		sheeted(b, inner, -11, FLOOR, -6, 3, 3, 3.6, true, math.pi / 2 + 0.3)
		table.insert(loot, sheeted(b, inner, -7.2, FLOOR, -13.8, 2.2, 2.2, 2.6))
		chest(b, inner, -20, FLOOR, 0.9, 3, loot)
		-- ("longcaseclock": RoomLooks' clock in the same box, its face to the room)
		if
			not RoomLooks.clock(inner, Kit.cf(b, -21.1, FLOOR, (HZ0 + IN - 14.4) / 2, math.pi), 1.8, 1.2, 7.2, OLD_WOOD)
		then
			Kit.box(b, inner, -22, -20.2, FLOOR, FLOOR + 7.2, HZ0 + IN, -14.4, OLD_WOOD, M.Wood, { Name = "Clock" })
			Kit.dbox(
				b,
				inner,
				-21.7,
				-20.5,
				FLOOR + 5.1,
				FLOOR + 6.3,
				-14.42,
				-14.36,
				Color3.fromRGB(196, 188, 164),
				M.SmoothPlastic
			)
		end
		Kit.dbox(b, inner, -19, -10, FLOOR, FLOOR + 0.04, -10, -1, Color3.fromRGB(96, 56, 52), M.Fabric)
		web(b, inner, HX0 + IN, HZ0 + IN, 1, 1, F2 - SLAB, 2.4)
		web(b, inner, -HALL - IW, 2 - IW, -1, -1, F2 - SLAB, 2)
		dust(b, inner, -14, FLOOR + 4, -10, Vector3.new(10, 6, 10))
		monster(-15, FLOOR, -12.5)
		Kit.room(b, "parlor", 0, loot)
	end

	-- The dining room: the long table still laid, its chandelier down on the floor.
	do
		local loot: { CFrame } = {}
		local x, z, w, d = -14, 9, 9, 4
		-- ("ruintable": RoomLooks' plank table on turned legs, as long, as wide and as high)
		if not RoomLooks.table(inner, Kit.cf(b, x, FLOOR, z), w, d, 3, OLD_WOOD, OLD_WOOD) then
			Kit.box(
				b,
				inner,
				x - w / 2,
				x + w / 2,
				FLOOR + 2.75,
				FLOOR + 3,
				z - d / 2,
				z + d / 2,
				OLD_WOOD,
				M.Wood,
				{ Name = "Table" }
			)
			for _, sx in { -1, 1 } do
				Kit.box(
					b,
					inner,
					x + sx * (w / 2 - 0.6) - 0.25,
					x + sx * (w / 2 - 0.6) + 0.25,
					FLOOR,
					FLOOR + 2.75,
					z - d / 2 + 0.4,
					z + d / 2 - 0.4,
					OLD_WOOD,
					M.Wood,
					{
						Name = "TableLeg",
					}
				)
			end
		end
		Kit.grid(Kit.cf(b, x, FLOOR + 3, z), w - 1.6, d - 1, 2, 2, loot, rng)
		chair(b, inner, -16, FLOOR, 5.9, math.pi)
		chair(b, inner, -12, FLOOR, 5.9, math.pi)
		chair(b, inner, -16, FLOOR, 12.1, 0)
		chair(b, inner, -12, FLOOR, 12.1, 0.2)
		chair(b, inner, -8.6, FLOOR, 14.6, -math.pi / 2, true)
		-- ("ruinsideboard": RoomLooks' sideboard on the same box, its doors to the room)
		local boardAt = Kit.cf(b, -9, FLOOR, (2 + IW + 4.05) / 2, math.pi)
		if not RoomLooks.sideboard(inner, boardAt, 5, 4.05 - 2 - IW, 3, OLD_WOOD) then
			Kit.box(b, inner, -11.5, -6.5, FLOOR, FLOOR + 3, 2 + IW, 4.05, OLD_WOOD, M.Wood, { Name = "Sideboard" })
		end
		table.insert(loot, Kit.cf(b, -10.2, FLOOR + 3, 3.15, math.pi))
		table.insert(loot, Kit.cf(b, -7.8, FLOOR + 3, 3.15, math.pi))
		-- The chandelier: a ring on the floor, its chain still hanging from the ceiling hook.
		-- ("fallenchandelier": RoomLooks' hoop on spokes with its candle cups, and a chain of
		-- links under a ceiling rose)
		local brass = Color3.fromRGB(120, 104, 70)
		if not RoomLooks.chandelier(inner, Kit.cf(b, -19.6, FLOOR, 3.9, 0.4), brass) then
			Parts.disc(
				inner,
				Kit.pos(b, -19.6, FLOOR + 0.1, 3.9),
				2.8,
				0.2,
				Color3.fromRGB(120, 104, 70),
				M.CorrodedMetal,
				{ Name = "Chandelier" }
			)
			for k = 0, 3 do
				local a = k * math.pi / 2 + 0.4
				Parts.deco(
					inner,
					Vector3.new(0.15, 0.6, 1.4),
					Kit.cf(b, -19.6 + math.cos(a) * 0.9, FLOOR + 0.35, 3.9 + math.sin(a) * 0.9, a),
					Color3.fromRGB(120, 104, 70),
					M.CorrodedMetal
				)
			end
		end
		if not RoomLooks.hook(inner, Kit.cf(b, x, F2 - SLAB, z), 2.2, brass) then
			Kit.dbox(b, inner, x - 0.06, x + 0.06, F2 - SLAB - 2.2, F2 - SLAB, z - 0.06, z + 0.06, IRON, M.Metal)
		end
		web(b, inner, HX0 + IN, HZ1 - IN, 1, -1, F2 - SLAB, 2.6)
		dust(b, inner, -15, FLOOR + 4, 9, Vector3.new(10, 6, 9))
		monster(-20.8, FLOOR, 13.5)
		Kit.room(b, "dining room", 0, loot)
	end

	-- The front hall: the broken stair, a sheeted console, a coat stand.
	do
		local loot: { CFrame } = {}
		table.insert(loot, sheeted(b, inner, 3.6, FLOOR, -13, 2, 4, 2.8, nil, nil, Vector3.new(-0.5, 0, 0)))
		-- ("coatstand": RoomLooks' turned stand with its hooks, on the same pole and foot)
		if not RoomLooks.coatStand(inner, Kit.cf(b, -3.8, FLOOR, -14.4), 6, OLD_WOOD) then
			Kit.column(b, inner, -3.8, FLOOR, -14.4, 6, 0.3, OLD_WOOD, M.Wood)
			Parts.disc(inner, Kit.pos(b, -3.8, FLOOR + 0.06, -14.4), 1.4, 0.12, OLD_WOOD, M.Wood)
		end
		web(b, inner, HALL - IW, HZ1 - IN, -1, -1, F2 - SLAB, 2.2)
		Kit.room(b, "front hall", 0, loot)
		-- A crowbar on the floor just inside the door, nobody's (Loot.spawnHeist lays it down each
		-- heist): whoever got in without one isn't boarded in.
		house.spareTools = { { gear = "Crowbar", cf = Kit.cf(b, -2.2, FLOOR + 0.03, -10.5, 0.5) } }
	end

	-- The study: a desk under the window, bookshelves (one fallen), an armchair.
	do
		local loot: { CFrame } = {}
		Kit.add(loot, Kit.piece(b, inner, "desk", 14, FLOOR, -13.65, math.pi).loot)
		for _, x in { 9.5, 14 } do
			Kit.add(loot, Kit.piece(b, inner, "bookshelf", x, FLOOR, -1.0, 0).loot, 2)
		end
		-- ("fallenbookcase": RoomLooks' bookcase pulled down on its back where the slab lay,
		-- and its books in heaps where the two blocks were; the dice as they were)
		local caseAt = Kit.cf(b, 18.5, FLOOR + 0.7, -4.9, 0.08)
		local caseColor = Parts.jitter(rng, C.Wood, 0.2)
		if not RoomLooks.bookcase(inner, caseAt, Vector3.new(4, 1.4, 7), caseColor) then
			Parts.part(inner, Vector3.new(4, 1.4, 7), caseAt, caseColor, M.Wood, {
				Name = "Bookshelf",
			})
		end
		for _, p in { { 16, -2.4 }, { 21, -6.5 } } do
			local yaw = rng:NextNumber(-1, 1)
			if not RoomLooks.books(inner, Kit.cf(b, p[1], FLOOR, p[2], yaw)) then
				Parts.deco(
					inner,
					Vector3.new(1.4, 0.5, 1),
					Kit.cf(b, p[1], FLOOR + 0.25, p[2], yaw),
					Color3.fromRGB(110, 62, 52),
					M.SmoothPlastic
				)
			end
		end
		sheeted(b, inner, 9.5, FLOOR, -13, 3, 3, 3.6, true, math.pi - 0.4)
		web(b, inner, HX1 - IN, HZ0 + IN, -1, 1, F2 - SLAB, 2.4)
		dust(b, inner, 15, FLOOR + 4, -8, Vector3.new(10, 6, 10))
		monster(13, FLOOR, -7.5)
		Kit.room(b, "study", 0, loot)
	end

	-- The kitchen: the old stove and counter, a table, the fridge; the cellar stair at the back.
	do
		local loot: { CFrame } = {}
		Kit.piece(b, inner, "stove", 7.2, FLOOR, 1.5, math.pi)
		Kit.add(
			loot,
			Kit.piece(
				b,
				inner,
				"counter",
				12.7,
				FLOOR,
				1.45,
				math.pi,
				-- (old = true: Furniture's detailed sink gone dull; the old build doesn't read it)
				{ w = 7.5, cabinet = Color3.fromRGB(150, 144, 126), old = true }
			).loot,
			1
		)
		table.insert(loot, Kit.cf(b, 12.3, FLOOR + 3.1, 1.5, math.pi))
		Kit.piece(b, inner, "fridge", 6.7, FLOOR, 12.6, -math.pi / 2)
		if not RoomLooks.table(inner, Kit.cf(b, 13, FLOOR, 8), 3.6, 2.6, 2.7, OLD_WOOD, OLD_WOOD) then
			Kit.box(b, inner, 11.2, 14.8, FLOOR + 2.5, FLOOR + 2.7, 6.7, 9.3, OLD_WOOD, M.Wood, { Name = "Table" })
			for _, p in { { 11.5, 7 }, { 14.5, 7 }, { 11.5, 9 }, { 14.5, 9 } } do
				Kit.box(
					b,
					inner,
					p[1] - 0.15,
					p[1] + 0.15,
					FLOOR,
					FLOOR + 2.5,
					p[2] - 0.15,
					p[2] + 0.15,
					OLD_WOOD,
					M.Wood,
					{ Name = "TableLeg" }
				)
			end
		end
		table.insert(loot, Kit.cf(b, 13, FLOOR + 2.7, 8, 0.3))
		chair(b, inner, 13, FLOOR, 10.4, 0)
		chair(b, inner, 16, FLOOR, 11, math.pi, true)
		web(b, inner, HX1 - IN, 0 + IW, -1, 1, F2 - SLAB, 2.2)
		dust(b, inner, 12, FLOOR + 4, 9, Vector3.new(8, 6, 8))
		monster(15, FLOOR, 12.5)
		Kit.room(b, "kitchen", 0, loot)
	end

	-- Upstairs: the bedroom over the parlor.
	do
		local loot: { CFrame } = {}
		Kit.add(loot, Kit.piece(b, inner, "bed", -17, F2, -1.8, 0, { w = 5 }).loot)
		Kit.add(loot, Kit.piece(b, inner, "nightstand", -13.3, F2, 0.8, 0).loot)
		Kit.add(loot, Kit.piece(b, inner, "dresser", -6.2, F2, -13, math.pi / 2, { w = 4 }).loot)
		Kit.piece(b, inner, "wardrobe", HX0 + IN + 1.05, F2, -13, -math.pi / 2)
		web(b, inner, HX0 + IN, 2 - IW, 1, -1, EAVE, 2.4)
		dust(b, inner, -14, F2 + 4, -8, Vector3.new(10, 6, 9))
		monster(-12, F2, -9)
		Kit.room(b, "bedroom", 1, loot)
	end

	-- The nursery: a crib, a rocking chair turned to the window, a toy chest.
	do
		local loot: { CFrame } = {}
		local pale = Color3.fromRGB(176, 168, 150)
		local cx0, cx1, cz0, cz1 = HX0 + IN + 0.2, -19.4, 11.8, HZ1 - IN - 0.2
		-- ("crib": RoomLooks' cot against the same wall, as long, with its mattress; the mobile
		-- hangs lower, over the cot)
		local cribAt = Kit.cf(b, (cx0 + cx1) / 2, F2, (cz0 + cz1) / 2)
		if not RoomLooks.crib(inner, cribAt, cz1 - cz0, 2.6, 2.9, 5.2, EAVE - F2) then
			Kit.box(b, inner, cx0, cx1, F2 + 1.2, F2 + 1.5, cz0, cz1, pale, M.Wood, { Name = "Crib" })
			for _, px in { cx0 + 0.12, cx1 - 0.12 } do
				for _, pz in { cz0 + 0.12, cz1 - 0.12 } do
					Kit.box(
						b,
						inner,
						px - 0.12,
						px + 0.12,
						F2,
						F2 + 3.6,
						pz - 0.12,
						pz + 0.12,
						pale,
						M.Wood,
						{ Name = "Crib" }
					)
				end
				Kit.box(b, inner, px - 0.08, px + 0.08, F2 + 3.3, F2 + 3.5, cz0, cz1, pale, M.Wood, { Name = "Crib" })
			end
			for _, pz in { cz0 + 0.12, cz1 - 0.12 } do
				Kit.box(b, inner, cx0, cx1, F2 + 3.3, F2 + 3.5, pz - 0.08, pz + 0.08, pale, M.Wood, { Name = "Crib" })
			end
			for k = 1, 5 do
				local zz = cz0 + (cz1 - cz0) * k / 6
				Kit.dbox(b, inner, cx1 - 0.18, cx1 - 0.06, F2 + 1.5, F2 + 3.3, zz - 0.06, zz + 0.06, pale, M.Wood)
			end
			Kit.dbox(
				b,
				inner,
				(cx0 + cx1) / 2 - 0.03,
				(cx0 + cx1) / 2 + 0.03,
				F2 + 7.2,
				EAVE,
				(cz0 + cz1) / 2 - 0.03,
				(cz0 + cz1) / 2 + 0.03,
				IRON,
				M.Metal
			)
			Kit.dbox(
				b,
				inner,
				(cx0 + cx1) / 2 - 0.7,
				(cx0 + cx1) / 2 + 0.7,
				F2 + 7.1,
				F2 + 7.2,
				(cz0 + cz1) / 2 - 0.05,
				(cz0 + cz1) / 2 + 0.05,
				IRON,
				M.Metal
			)
		end
		do
			local cf = Kit.cf(b, -15, F2, 6.6, math.pi / 3)
			local col = Parts.jitter(rng, OLD_WOOD, 0.1)
			-- ("rockingchair": RoomLooks' ladder-back chair on the same two rockers)
			if not RoomLooks.rockingChair(inner, cf, col, OLD_WOOD) then
				Parts.part(
					inner,
					Vector3.new(1.8, 0.25, 1.8),
					cf * CFrame.new(0, 1.55, 0),
					col,
					M.Wood,
					{ Name = "RockingChair" }
				)
				Parts.part(
					inner,
					Vector3.new(1.8, 2.6, 0.2),
					cf * CFrame.new(0, 2.9, 0.85) * CFrame.Angles(-0.15, 0, 0),
					col,
					M.Wood,
					{ Name = "RockingChair" }
				)
				for _, sx in { -0.75, 0.75 } do
					Parts.part(
						inner,
						Vector3.new(0.2, 1.35, 0.2),
						cf * CFrame.new(sx, 0.8, 0),
						col,
						M.Wood,
						{ Name = "RockingChair" }
					)
					Parts.part(
						inner,
						Vector3.new(0.2, 0.2, 2.6),
						cf * CFrame.new(sx, 0.1, 0) * CFrame.Angles(0.08, 0, 0),
						col,
						M.Wood,
						{ Name = "RockingChair" }
					)
				end
			end
		end
		chest(b, inner, -9, F2, HZ1 - IN - 0.9, 3, loot)
		Kit.add(loot, Kit.piece(b, inner, "dresser", -15, F2, 2 + IW + 0.95, math.pi, { w = 3.6 }).loot)
		web(b, inner, -HALL - IW, HZ1 - IN, -1, -1, EAVE, 2)
		dust(b, inner, -14, F2 + 4, 9, Vector3.new(10, 6, 9))
		monster(-12.5, F2, 10)
		Kit.room(b, "nursery", 1, loot)
	end

	-- The big bedroom over the study.
	do
		local loot: { CFrame } = {}
		Kit.add(loot, Kit.piece(b, inner, "bed", 16, F2, -1.8, 0, { w = 6 }).loot)
		Kit.add(loot, Kit.piece(b, inner, "nightstand", 11.7, F2, 0.8, 0).loot)
		Kit.add(loot, Kit.piece(b, inner, "nightstand", 20.3, F2, 0.8, 0).loot)
		Kit.add(loot, Kit.piece(b, inner, "dresser", 8.5, F2, HZ0 + IN + 0.95, math.pi, { w = 5 }).loot)
		chest(b, inner, 16, F2, -6.6, 3.4, loot)
		-- (its back to the east wall, the cloth kept out of the two walls of the corner)
		sheeted(b, inner, 21.5, F2, -13.5, 2, 3.6, 4.6, true, math.pi / 2, Vector3.new(-0.65, 0, 0.45))
		web(b, inner, HX1 - IN, HZ0 + IN, -1, 1, EAVE, 2.4)
		monster(10, F2, -7)
		Kit.room(b, "master bedroom", 1, loot)
	end

	-- The stair room: boxes, a sewing table and its dress form; the attic stair.
	do
		local loot: { CFrame } = {}
		Kit.add(loot, Kit.piece(b, inner, "boxes", 19.5, F2, 13.6, 0.2).loot)
		Kit.add(loot, Kit.piece(b, inner, "boxes", 15.5, F2, 14, -0.3).loot)
		-- ("ruintable": the same table, with the treadle and the flywheel that make it a sewing
		-- table)
		local sewAt = Kit.cf(b, 9.5, F2, 13.65)
		local sew = RoomLooks.table(inner, sewAt, 3, 2.5, 2.6, OLD_WOOD, OLD_WOOD, "SewingTable")
		if sew then
			RoomLooks.treadle(sew, sewAt, 3, 2.5, 2.6, OLD_WOOD)
		else
			Kit.box(b, inner, 8, 11, F2 + 2.4, F2 + 2.6, 12.4, 14.9, OLD_WOOD, M.Wood, { Name = "SewingTable" })
			for _, p in { { 8.2, 12.6 }, { 10.8, 12.6 }, { 8.2, 14.7 }, { 10.8, 14.7 } } do
				Kit.box(
					b,
					inner,
					p[1] - 0.12,
					p[1] + 0.12,
					F2,
					F2 + 2.4,
					p[2] - 0.12,
					p[2] + 0.12,
					OLD_WOOD,
					M.Wood,
					{ Name = "TableLeg" }
				)
			end
		end
		table.insert(loot, Kit.cf(b, 9.5, F2 + 2.6, 13.6, 0.2))
		-- ("dressform": RoomLooks' waisted form on the same pole and foot)
		local linen = Color3.fromRGB(150, 138, 120)
		if not RoomLooks.dressForm(inner, Kit.cf(b, 12.4, F2, 14.2), linen) then
			Kit.column(b, inner, 12.4, F2, 14.2, 3.6, 0.2, IRON, M.Metal)
			Kit.column(b, inner, 12.4, F2 + 3.6, 14.2, 2.4, 1.3, linen, M.Fabric)
			Parts.disc(inner, Kit.pos(b, 12.4, F2 + 0.06, 14.2), 1.4, 0.12, IRON, M.Metal)
		end
		monster(14, F2, 10)
		Kit.room(b, "stair room", 1, loot)
	end

	-- The upstairs hall.
	do
		local loot: { CFrame } = {}
		table.insert(loot, sheeted(b, inner, -2.6, F2, -13.6, 3.2, 1.8, 2.8))
		web(b, inner, -HALL + IW, HZ0 + IN, 1, 1, EAVE, 2)
		Kit.room(b, "upstairs hall", 1, loot)
	end

	-- The attic: trunks, boxes, a rocking horse, a mirror leaning on the chimney; collar beams.
	do
		local loot: { CFrame } = {}
		chest(b, inner, -14, ATTIC, -2, 3.4, loot)
		chest(b, inner, -5, ATTIC, 3.5, 3.2, loot)
		Kit.add(loot, Kit.piece(b, inner, "boxes", -19, ATTIC, 2.5, 0.4).loot)
		do
			local cf = Kit.cf(b, 3, ATTIC, -3, 0.6)
			local col = Color3.fromRGB(150, 120, 92)
			-- ("rockinghorse": RoomLooks' wooden horse on its rockers, its head the same way)
			if not RoomLooks.rockingHorse(inner, cf, col) then
				Parts.part(
					inner,
					Vector3.new(0.9, 1.4, 3),
					cf * CFrame.new(0, 2.2, 0),
					col,
					M.Wood,
					{ Name = "RockingHorse" }
				)
				Parts.part(
					inner,
					Vector3.new(0.7, 1.4, 0.9),
					cf * CFrame.new(0, 3.2, -1.6) * CFrame.Angles(0.5, 0, 0),
					col,
					M.Wood,
					{ Name = "RockingHorse" }
				)
				for _, sx in { -0.5, 0.5 } do
					Parts.part(
						inner,
						Vector3.new(0.2, 1.5, 0.2),
						cf * CFrame.new(sx, 0.9, 0),
						col,
						M.Wood,
						{ Name = "RockingHorse" }
					)
					Parts.part(
						inner,
						Vector3.new(0.2, 0.2, 3.4),
						cf * CFrame.new(sx, 0.1, 0),
						col:Lerp(Color3.new(), 0.3),
						M.Wood,
						{ Name = "RockingHorse" }
					)
				end
			end
		end
		local glass = Parts.part(
			inner,
			Vector3.new(2.4, 4.2, 0.2),
			Kit.cf(b, -16, ATTIC + 2.05, 2.6, 0) * CFrame.Angles(0.12, 0, 0),
			Color3.fromRGB(150, 160, 164),
			M.Glass,
			{
				Name = "Mirror",
				Reflectance = 0.15,
			}
		)
		-- ("leaningmirror": RoomLooks' frame round the same pane, and the crack across it)
		RoomLooks.mirror(inner, glass, OLD_WOOD)
		for x = -20, 20, 6 do
			Kit.dbox(
				b,
				inner,
				x - 0.2,
				x + 0.2,
				EAVE + RISE * 0.55,
				EAVE + RISE * 0.55 + 0.5,
				-7.2,
				7.2,
				OLD_WOOD,
				M.Wood
			)
		end
		web(b, inner, HX0 + IN, -6, 1, 1, EAVE + RISE * 0.55, 2.6)
		dust(b, inner, 11.6, ATTIC + 3, 0, Vector3.new(6, 5, 6))
		monster(-10, ATTIC, 0.5)
		monster(12, ATTIC, -3)
		Kit.room(b, "attic", 2, loot)
	end

	-- The cellar. -----------------------------------------------------------------------------------
	do
		local loot: { CFrame } = {}
		local wallC = Color3.fromRGB(86, 82, 76)
		Kit.box(
			b,
			cellar,
			CX0 - IN,
			CX1 + IN,
			CELLAR - 0.6,
			CELLAR,
			CZ0 - IN,
			CZ1 + IN,
			Color3.fromRGB(80, 78, 74),
			M.Concrete,
			{ Name = "Floor" }
		)
		Kit.box(
			b,
			cellar,
			CX0 - IN,
			CX0 + IN,
			CELLAR,
			CEIL0,
			CZ0 - IN,
			CZ1 + IN,
			wallC,
			M.Cobblestone,
			{ Name = "Wall" }
		)
		Kit.box(
			b,
			cellar,
			CX1 - IN,
			CX1 + IN,
			CELLAR,
			CEIL0,
			CZ0 - IN,
			CZ1 + IN,
			wallC,
			M.Cobblestone,
			{ Name = "Wall" }
		)
		Kit.box(
			b,
			cellar,
			CX0 + IN,
			CX1 - IN,
			CELLAR,
			CEIL0,
			CZ0 - IN,
			CZ0 + IN,
			wallC,
			M.Cobblestone,
			{ Name = "Wall" }
		)
		Kit.box(
			b,
			cellar,
			CX0 + IN,
			CX1 - IN,
			CELLAR,
			CEIL0,
			CZ1 - IN,
			CZ1 + IN,
			wallC,
			M.Cobblestone,
			{ Name = "Wall" }
		)
		-- Joists and a pipe under the ceiling. (The joist over the cellar stair stops at the stair's
		-- opening, on a header across to the wall: it used to run on through the stairwell, a beam
		-- at head height down the middle of the climb. The owner: "there's a wooden beam above
		-- where the basement stairs lead up to, which looks odd". 2026-12-13)
		local headerZ = CS.z0 - 0.6
		for x = CX0 + 2.5, CX1 - 1, 4 do
			local overStair = x + 0.3 > CS.x0 and x - 0.3 < CS.x1
			local z1 = if overStair then headerZ else CZ1 - IN
			Kit.dbox(b, cellar, x - 0.3, x + 0.3, CEIL0 - 0.7, CEIL0, CZ0 + IN, z1, OLD_WOOD, M.Wood)
		end
		Kit.dbox(b, cellar, CS.x0 - 1.7, CX1 - IN, CEIL0 - 0.7, CEIL0, headerZ, CS.z0, OLD_WOOD, M.Wood)
		-- ("cellarpipe": RoomLooks' round pipe in lengths, hung on straps, with its valve)
		local pipeAt = Kit.cf(b, (CX0 + CX1) / 2, CEIL0 - 1.2, CZ1 - IN - 0.5)
		if not RoomLooks.pipe(cellar, pipeAt, CX1 - CX0 - 2 * IN, 0.4, 1.2, IRON) then
			Kit.dbox(
				b,
				cellar,
				CX0 + IN,
				CX1 - IN,
				CEIL0 - 1.4,
				CEIL0 - 1.0,
				CZ1 - IN - 0.7,
				CZ1 - IN - 0.3,
				IRON,
				M.CorrodedMetal
			)
		end
		Kit.add(loot, Kit.piece(b, cellar, "shelfrack", CX0 + IN + 1.05, CELLAR, 4.5, -math.pi / 2, { w = 5 }).loot)
		Kit.add(loot, Kit.piece(b, cellar, "shelfrack", CX0 + IN + 1.05, CELLAR, 11, -math.pi / 2, { w = 5 }).loot, 1)
		Kit.add(loot, Kit.piece(b, cellar, "workbench", 11.5, CELLAR, CZ1 - IN - 1.3, 0, { w = 6 }).loot, 2)
		Kit.add(loot, Kit.piece(b, cellar, "boxes", 15, CELLAR, 2.6, 0.3).loot)
		-- The boiler, cold for years; the safe against the east wall.
		-- (Furniture's detailed boiler: a base, a dome, bands, a firebox door, a gauge; the flue is
		-- the same either way)
		if Furniture.detailed then
			Kit.piece(b, cellar, "boiler", 20, CELLAR, -9.5, math.pi * 0.75) -- (its door turned to the room)
		else
			Kit.column(b, cellar, 20, CELLAR, -9.5, 6.2, 3.2, Color3.fromRGB(70, 66, 60), M.CorrodedMetal)
		end
		-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "boilerflue": the generated boiler's stack turns
		-- back toward the corner with an elbow; its flue takes that up to the ceiling. The square
		-- flue hangs over the boiler's middle, where the old column's top was. LandmarkLooks'.)
		local boilerAt = Kit.cf(b, 20, CELLAR, -9.5, math.pi * 0.75)
		if not (Furniture.detailed and LandmarkLooks.flue(cellar, boilerAt, CEIL0 - CELLAR, IRON)) then
			Parts.beam(
				cellar,
				Kit.pos(b, 20, CELLAR + 6.2, -9.5),
				Kit.pos(b, 20, CEIL0, -9.5),
				0.6,
				0.6,
				IRON,
				M.CorrodedMetal
			)
		end
		Kit.safe(b, cellar, CX1 - IN - 1.45, CELLAR, -4.5, math.pi / 2)
		web(b, cellar, CX1 - IN, CZ1 - IN, -1, -1, CEIL0 - 0.7, 2.4)
		monster(10.5, CELLAR, 9.5)
		monster(15.5, CELLAR, 9.5)
		Kit.room(b, "basement cellar", -1, loot)
	end

	-- The cell (phase 2c): iron bars, floor to ceiling, on its two open sides; a barred door. ------
	do
		-- (Shared.CareerLooks' NEW_HOUSE_PROPS, "cellbars": each run of bars is a piece of its own
		-- (Neighborhood/RoomLooks), its upright bars round where they were square sticks, its
		-- rails the flats they were, with a flat under and over them and bolts through the
		-- rails; the corner post has a foot and a cap. Kept old: square sticks, every one loose.)
		local round = RoomLooks.bars()
		local function bar(into: Instance, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number): Part
			return Kit.box(b, into, x0, x1, y0, y1, z0, z1, IRON, M.Metal, { Name = "Bar" })
		end
		local function upright(into: Instance, x: number, z: number, y0: number, y1: number)
			if round then
				RoomLooks.roundBar(into, Kit.cf(b, x, (y0 + y1) / 2, z), 0.18, y1 - y0, IRON)
			else
				bar(into, x - 0.09, x + 0.09, y0, y1, z - 0.09, z + 0.09)
			end
		end
		local function barRun(alongX: boolean, line: number, s0: number, s1: number, y0: number, y1: number)
			local run: Model? = if round then RoomLooks.barRun(cellar) else nil
			local into: Instance = run or cellar
			local n = math.max(1, math.floor((s1 - s0) / 0.5 + 0.5))
			for i = 0, n do
				local s = s0 + 0.09 + (s1 - s0 - 0.18) * i / n
				if alongX then
					upright(into, s, line, y0, y1)
				else
					upright(into, line, s, y0, y1)
				end
			end
			local rails: { number } = {}
			for _, y in { y0 + 0.15, CELLAR + 3.4, CELLAR + 7.75 } do
				if y > y0 and y < y1 then
					local rail = if alongX
						then bar(into, s0, s1, y - 0.12, y + 0.12, line - 0.14, line + 0.14)
						else bar(into, line - 0.14, line + 0.14, y - 0.12, y + 0.12, s0, s1)
					table.insert(rails, y - y0)
					if run and #rails <= 2 then
						run.PrimaryPart = rail
					end
				end
			end
			if run then
				local mid = (s0 + s1) / 2
				local at = if alongX then Kit.cf(b, mid, y0, line) else Kit.cf(b, line, y0, mid, math.pi / 2)
				RoomLooks.barTrim(run, at, s1 - s0, y1 - y0, rails, y0 < CELLAR + 0.01)
			end
		end
		local x1, z1 = CELL.x1, CELL.z1
		barRun(false, x1, CELL.z0, z1, CELLAR, CEIL0)
		barRun(true, z1, CELL.x0, CELL_A0, CELLAR, CEIL0)
		barRun(true, z1, CELL_A1, x1, CELLAR, CEIL0)
		barRun(true, z1, CELL_A0, CELL_A1, CELLAR + 7.75, CEIL0)
		if not RoomLooks.barPost(cellar, Kit.cf(b, x1, CELLAR, z1), 0.32, CEIL0 - CELLAR, IRON) then
			bar(cellar, x1 - 0.16, x1 + 0.16, CELLAR, CEIL0, z1 - 0.16, z1 + 0.16)
		end
		-- The door: hinged on its +X jamb; a positive turn about its pivot's Y swings it out (+Z).
		local door = Parts.model("CellDoor", cellar)
		local lw, lh = CELL_A1 - CELL_A0 - 0.1, 7.6
		local hingeX = CELL_A1 - 0.05
		local function leaf(x0: number, x1_: number, y0: number, y1: number, name: string?): Part
			return Kit.box(
				b,
				door,
				x0,
				x1_,
				CELLAR + y0,
				CELLAR + y1,
				z1 - 0.08,
				z1 + 0.08,
				IRON,
				M.Metal,
				{ Name = name or "Bar" }
			)
		end
		leaf(hingeX - lw, hingeX - lw + 0.22, 0.05, lh)
		leaf(hingeX - 0.22, hingeX, 0.05, lh)
		for _, y in { 0.3, 3.6, lh - 0.3 } do
			leaf(hingeX - lw, hingeX, y - 0.12, y + 0.12)
		end
		local n = math.floor((lw - 0.44) / 0.45)
		for i = 1, n do
			local x = hingeX - lw + 0.22 + (lw - 0.44) * i / (n + 1)
			if round then
				-- (the leaf's bars are round too: parts of the door's own Model, named as they were)
				RoomLooks.roundBar(door, Kit.cf(b, x, CELLAR + (0.05 + lh) / 2, z1), 0.16, lh - 0.05, IRON)
			else
				leaf(x - 0.08, x + 0.08, 0.05, lh)
			end
		end
		local lock = Kit.box(
			b,
			door,
			hingeX - lw + 0.25,
			hingeX - lw + 0.85,
			CELLAR + 3.2,
			CELLAR + 4.1,
			z1 - 0.24,
			z1 + 0.24,
			Color3.fromRGB(58, 54, 50),
			M.CorrodedMetal,
			{
				Name = "Lock",
			}
		)
		if Furniture.detailed then
			-- Its ironwork (2026-12-14, details that go with the door: they are in its Model, and
			-- nothing of them collides): two hinge barrels on the jamb side, a plate and a keyway
			-- on each face of the lock, a pull on the outside.
			local plate = Color3.fromRGB(96, 90, 80)
			local lockX = hingeX - lw + 0.55
			for _, y in { 1.3, 6.3 } do
				Parts.deco(
					door,
					Vector3.new(0.7, 0.3, 0.3),
					Kit.cf(b, hingeX + 0.02, CELLAR + y, z1) * CFrame.Angles(0, 0, math.rad(90)),
					Color3.fromRGB(58, 54, 50),
					M.CorrodedMetal,
					{ Name = "Hinge", Shape = Enum.PartType.Cylinder }
				)
			end
			for _, s in { -1, 1 } do
				Parts.deco(
					door,
					Vector3.new(0.36, 0.56, 0.03),
					Kit.cf(b, lockX, CELLAR + 3.65, z1 + s * 0.255),
					plate,
					M.Metal,
					{ Name = "KeyPlate" }
				)
				Parts.deco(
					door,
					Vector3.new(0.08, 0.22, 0.03),
					Kit.cf(b, lockX, CELLAR + 3.6, z1 + s * 0.262),
					Color3.fromRGB(20, 18, 16),
					M.SmoothPlastic,
					{ Name = "Keyway" }
				)
			end
			Parts.deco(
				door,
				Vector3.new(0.1, 0.9, 0.1),
				Kit.cf(b, lockX, CELLAR + 4.85, z1 + 0.3),
				plate,
				M.Metal,
				{ Name = "Pull" }
			)
			for _, y in { 4.45, 5.25 } do
				Parts.deco(
					door,
					Vector3.new(0.1, 0.1, 0.3),
					Kit.cf(b, lockX, CELLAR + y, z1 + 0.2),
					plate,
					M.Metal,
					{ Name = "Pull" }
				)
			end
		end
		door.PrimaryPart = lock
		door.WorldPivot = Kit.cf(b, hingeX, CELLAR, z1)
		door:SetAttribute("HouseId", b.id)
		CollectionService:AddTag(door, "CareerCell")
		-- A cot, a bucket, straw. (Furniture's detailed ones: the cot with rails at its head and
		-- foot, a striped mattress, a pillow and a blanket; the bucket with a rim and a handle; a
		-- shackle on the wall between them. With the switch off, the plain ones they were.)
		if Furniture.detailed then
			Kit.piece(b, cellar, "cot", CELL.x0 + 1.55, CELLAR, CELL.z0 + 3.45, 0)
			Kit.piece(b, cellar, "bucket", x1 - 1.1, CELLAR, CELL.z0 + 1, 0)
			Kit.piece(b, cellar, "shackle", CELL.x0 + 4.6, CELLAR, CELL.z0, math.pi)
		else
			for _, px in { CELL.x0 + 0.5, CELL.x0 + 2.6 } do
				for _, pz in { CELL.z0 + 0.5, CELL.z0 + 6.4 } do
					Kit.box(
						b,
						cellar,
						px - 0.12,
						px + 0.12,
						CELLAR,
						CELLAR + 1.2,
						pz - 0.12,
						pz + 0.12,
						IRON,
						M.Metal,
						{ Name = "Cot" }
					)
				end
			end
			Kit.box(
				b,
				cellar,
				CELL.x0 + 0.35,
				CELL.x0 + 2.75,
				CELLAR + 1.2,
				CELLAR + 1.45,
				CELL.z0 + 0.35,
				CELL.z0 + 6.55,
				IRON,
				M.Metal,
				{ Name = "Cot" }
			)
			Kit.dbox(
				b,
				cellar,
				CELL.x0 + 0.45,
				CELL.x0 + 2.65,
				CELLAR + 1.45,
				CELLAR + 1.6,
				CELL.z0 + 0.45,
				CELL.z0 + 6.45,
				Color3.fromRGB(110, 102, 86),
				M.Fabric
			)
			Kit.dbox(
				b,
				cellar,
				CELL.x0 + 0.6,
				CELL.x0 + 2.5,
				CELLAR + 1.6,
				CELLAR + 1.85,
				CELL.z0 + 4.6,
				CELL.z0 + 6.2,
				Color3.fromRGB(80, 74, 66),
				M.Fabric
			)
			Kit.column(b, cellar, x1 - 1.1, CELLAR, CELL.z0 + 1, 1.3, 1.1, Color3.fromRGB(78, 74, 68), M.CorrodedMetal)
		end
		for _ = 1, 6 do
			local sx, sz = rng:NextNumber(CELL.x0 + 3, x1 - 0.8), rng:NextNumber(CELL.z0 + 0.8, z1 - 0.8)
			Parts.deco(
				cellar,
				Vector3.new(rng:NextNumber(1.2, 2.4), 0.06, rng:NextNumber(0.8, 1.6)),
				Kit.cf(b, sx, CELLAR + 0.03, sz, rng:NextNumber(-math.pi, math.pi)),
				Parts.jitter(rng, HAY, 0.12),
				M.Grass
			)
		end
		Kit.dbox(
			b,
			cellar,
			CELL.x0 + 0.2,
			CELL.x0 + 2.9,
			CELLAR,
			CELLAR + 0.25,
			CELL.z0 + 6.8,
			z1 - 0.3,
			Parts.jitter(rng, HAY, 0.1),
			M.Grass
		)
		-- The key's table outside the bars, and the lantern on it.
		local kx, kz = KEY_AT.X, KEY_AT.Z
		local tx, tz = kx + 0.4, kz + 0.2
		local tableTop = CELLAR + 2.8
		if not RoomLooks.table(cellar, Kit.cf(b, tx, CELLAR, tz), 1.8, 1.8, tableTop - CELLAR, OLD_WOOD, OLD_WOOD) then
			Kit.box(
				b,
				cellar,
				tx - 0.9,
				tx + 0.9,
				tableTop - 0.15,
				tableTop,
				tz - 0.9,
				tz + 0.9,
				OLD_WOOD,
				M.Wood,
				{ Name = "Table" }
			)
			for _, p in { { -0.72, -0.72 }, { 0.72, -0.72 }, { -0.72, 0.72 }, { 0.72, 0.72 } } do
				Kit.box(
					b,
					cellar,
					tx + p[1] - 0.1,
					tx + p[1] + 0.1,
					CELLAR,
					tableTop - 0.15,
					tz + p[2] - 0.1,
					tz + p[2] + 0.1,
					OLD_WOOD,
					M.Wood,
					{
						Name = "TableLeg",
					}
				)
			end
		end
		local keyCf = Kit.cf(b, kx, tableTop + 0.05, kz, math.pi / 2 + 0.25)
		local key: BasePart? = nil
		local fitted =
			Kit.store("Key", cellar, Kit.cf(b, kx, tableTop, kz, math.pi / 2 + 0.25), Vector3.new(0.6, 0.4, 1.4))
		if fitted then
			local best: BasePart? = nil
			for _, d in fitted:GetDescendants() do
				if d:IsA("BasePart") and (not best or d.Size.Magnitude > best.Size.Magnitude) then
					best = d
				end
			end
			if best then
				for _, d in fitted:GetDescendants() do
					if d:IsA("BasePart") and d ~= best then
						d.Anchored = false
						d.Massless = true
						d.CanCollide = false
						d.CanQuery = false
						local weld = Instance.new("WeldConstraint")
						weld.Part0 = best
						weld.Part1 = d
						weld.Parent = d
					end
				end
				fitted.PrimaryPart = best
				key = best
			else
				fitted:Destroy()
			end
		end
		if not key then
			local k = Parts.part(cellar, Vector3.new(0.22, 0.1, 1.0), keyCf, BRASS, M.Metal, { Name = "CellKey" })
			local function fitting(size: Vector3, offset: CFrame, shape: Enum.PartType?)
				local q = Parts.part(k, size, keyCf * offset, BRASS, M.Metal, {
					Name = "Fitting",
					Anchored = false,
					Massless = true,
					CanCollide = false,
					CanQuery = false,
					CanTouch = false,
					CastShadow = false,
				})
				if shape then
					q.Shape = shape
				end
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = k
				weld.Part1 = q
				weld.Parent = q
			end
			fitting(
				Vector3.new(0.08, 0.55, 0.55),
				CFrame.new(0, 0, 0.72) * CFrame.Angles(0, 0, math.pi / 2),
				Enum.PartType.Cylinder
			)
			fitting(Vector3.new(0.3, 0.08, 0.14), CFrame.new(0.2, 0, -0.38))
			fitting(Vector3.new(0.22, 0.08, 0.1), CFrame.new(0.16, 0, -0.18))
			key = k
		end
		local keyPart = key :: BasePart
		keyPart.Name = "CellKey"
		keyPart.Anchored = true
		keyPart.CanCollide = false
		keyPart:SetAttribute("HouseId", b.id)
		keyPart:SetAttribute("Home", keyPart.CFrame)
		-- (Furniture's detailed oil lantern, or the map's plain one: the same place, the same
		-- flame and light under the same names, either way)
		local flame = Color3.fromRGB(255, 176, 96)
		if Furniture.detailed then
			Kit.piece(b, cellar, "lantern", tx + 0.45, tableTop, tz + 0.45, 0, {
				color = flame,
				range = 22,
				brightness = 0.8,
				flicker = 0.12,
			})
		else
			pcall(Nature.lantern, cellar, Kit.cf(b, tx + 0.45, tableTop, tz + 0.45), flame, 22, {
				brightness = 0.8,
				flicker = 0.12,
				halo = false,
			})
		end
		b.lights += 1
		house.cell = {
			inside = {
				Kit.facing(b, 10.6, CELLAR, -9.2, kx, kz),
				Kit.facing(b, 11.6, CELLAR, -5.6, kx, kz),
			},
			door = door,
			key = keyPart,
		}
	end

	-- Moonlight through the gaps (and onto the boards outside); a cold wash on the front. -------
	moonbeam(b, lightsFolder, Vector3.new(-14, 14, -27), Vector3.new(-14, FLOOR, -9), 30, 40, 1.3)
	moonbeam(b, lightsFolder, Vector3.new(-33, 14, 9), Vector3.new(-14, FLOOR, 10), 30, 40, 1.3)
	moonbeam(b, lightsFolder, Vector3.new(33, 14, -8), Vector3.new(14, FLOOR, -7), 30, 40, 1.3)
	moonbeam(b, lightsFolder, Vector3.new(10, 12, 27), Vector3.new(11, FLOOR, 6), 30, 40, 1.2)
	moonbeam(b, lightsFolder, Vector3.new(-33, 26, -8), Vector3.new(-14, F2, -8), 30, 40, 1.3)
	moonbeam(b, lightsFolder, Vector3.new(-14, 26, 26), Vector3.new(-14, F2, 8), 30, 40, 1.3)
	moonbeam(b, lightsFolder, Vector3.new(0, 40, -55), Vector3.new(0, 10, HZ0), 60, 40, 0.4)

	-- The record. --------------------------------------------------------------------------------------
	Kit.inside(b, HX0 + IN, HX1 - IN, FLOOR, F2 - SLAB, HZ0 + IN, HZ1 - IN, 0)
	Kit.inside(b, HX0 + IN, HX1 - IN, F2, EAVE, HZ0 + IN, HZ1 - IN, 1)
	Kit.inside(b, HX0 + IN, HX1 - IN, ATTIC, EAVE + RISE, -14, 14, 2)
	Kit.inside(b, CX0 + IN, CX1 - IN, CELLAR, CEIL0, CZ0 + IN, CZ1 - IN, -1)
	house.monsterSpots = spots
	house.front = Kit.facing(b, 0, 0, -26, 0, HZ0)
	house.leash = { center = Kit.pos(b, 0, 8, 0), radius = 32 }
	return Kit.finish(b)
end

return Abandoned
