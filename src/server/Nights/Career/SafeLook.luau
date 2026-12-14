-- ModuleScript → Server.Nights.Career.SafeLook
-- What a safe looks like (docs/LOOT-MODELS.md): the new build of the safes that stand in buildings
-- and open (Neighborhood/Furniture's B.safe, Neighborhood/LandmarkKit's Kit.safe, Tools' test
-- safe), and of the small safe you carry (the loot kind "Safe": Career/LootLooks). Built from
-- parts, not a mesh: its door has to swing, be torched and be blown off (Career/Tools).
--
--   • SafeLook.build(parent, base, size, floor, tone?, dig?) → Model?   a safe standing on `base`
--     (its base centre, front -Z), `size` wide / tall / deep, its cavity floor `floor` studs up.
--     Nil while the switch says the old look (Shared.CareerLooks: NEW_LOOT_MODELS off, or
--     OLD.TownSafe): the caller then builds its own, as before.
--   • dig: a safe that may stand in a cellar digs the earth out of itself (see `unearth`).
--   • It keeps Tools' contract, as the old builds did: Model "Safe", PrimaryPart "Body" (the
--     plinth: its top is the cavity floor; the torch's prompt hangs on it), "Shell" walls, and a
--     BasePart "Door" facing -Z that closes the front. The door is hinged on its -X edge (attr
--     Hinge on it, the world CFrame of that edge), and everything that rides on it (the dial,
--     the wheel, the hinges, the bolts behind) is its child, unanchored and welded to it: so it
--     swings with the door, is hidden with it and flies off with it. Model attr Inside = the
--     cavity floor's world CFrame, facing out (where the loot spills).
--   • The door lies over the front rather than inside a frame, and the block of bolts on its
--     back is set in from both edges, so nothing passes through the walls as it swings (the hinge
--     is the door's own edge: Kit.safe marks it there itself).
--   • SafeLook.loot() → Model, BasePart   the small safe you carry: the same face on a solid
--     block (it never opens), for Career/Loot to finish as it does any build.
--   • tone: "home" (bottle green, a house's), "black" (the mansion's big one), else steel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)

local SafeLook = {}

local M = Enum.Material
local rgb = Color3.fromRGB

type Tone = { body: Color3, door: Color3, panel: Color3, line: Color3 }
local TONES: { [string]: Tone } = {
	steel = { body = rgb(78, 86, 96), door = rgb(98, 108, 120), panel = rgb(84, 93, 104), line = rgb(214, 180, 100) },
	home = { body = rgb(40, 70, 58), door = rgb(52, 88, 72), panel = rgb(44, 76, 62), line = rgb(220, 186, 104) },
	black = { body = rgb(38, 38, 44), door = rgb(52, 52, 60), panel = rgb(42, 42, 50), line = rgb(226, 190, 100) },
}
local BRASS = rgb(198, 162, 90)
local CHROME = rgb(196, 198, 204)
local DARK = rgb(34, 34, 38)
local INNER = rgb(120, 124, 130)
local FELT = rgb(40, 84, 60)

-- Puts one part of the face on: size, where on the door (in the door's space), colour, material,
-- and { shape, rf (reflectance) }.
type Mount = (Vector3, CFrame, Color3, Enum.Material, { [string]: any }?) -> ()

local function along(z: boolean): CFrame
	-- (a cylinder's axis is its X: turned to lie along Z, or to stand along Y)
	return if z then CFrame.Angles(0, math.pi / 2, 0) else CFrame.Angles(0, 0, math.pi / 2)
end

-- The door's face: a raised panel with a gold line round it, the combination dial with its ticks
-- and knob, a three-spoke wheel, a brass plate, bolt heads, and two hinge barrels on the -X edge.
-- `dw`, `dh`, `dt`: the door's width, height and thickness; `u`: the safe's scale (1 = 3.8 tall).
local function face(mount: Mount, dw: number, dh: number, dt: number, u: number, tone: Tone)
	local front = -dt / 2
	local pw, ph = dw - 0.44 * u, dh - 0.44 * u
	mount(Vector3.new(pw, ph, 0.05 * u), CFrame.new(0, 0, front - 0.025 * u), tone.panel, M.Metal)
	-- The gold line.
	local lz = front - 0.05 * u - 0.006
	local lw, lh, lt = pw - 0.3 * u, ph - 0.3 * u, 0.035 * u
	for _, sy in { -1, 1 } do
		mount(Vector3.new(lw, lt, 0.012), CFrame.new(0, sy * lh / 2, lz), tone.line, M.Metal, { rf = 0.2 })
		mount(Vector3.new(lt, lh, 0.012), CFrame.new(sy * lw / 2, 0, lz), tone.line, M.Metal, { rf = 0.2 })
	end
	-- The dial: a dark collar, the brass dial with twelve ticks, a knurled knob, a red mark over it.
	local dy = dh * 0.17
	local pz = front - 0.05 * u
	local cyl = { shape = Enum.PartType.Cylinder }
	mount(
		Vector3.new(0.05 * u, 0.92 * u, 0.92 * u),
		CFrame.new(0, dy, pz - 0.025 * u) * along(true),
		DARK,
		M.Metal,
		cyl
	)
	mount(
		Vector3.new(0.1 * u, 0.76 * u, 0.76 * u),
		CFrame.new(0, dy, pz - 0.09 * u) * along(true),
		BRASS,
		M.Metal,
		{ shape = Enum.PartType.Cylinder, rf = 0.25 }
	)
	for i = 0, 11 do
		local a = i * math.pi / 6
		local long = i % 3 == 0
		mount(
			Vector3.new(0.022 * u, (if long then 0.11 else 0.07) * u, 0.01),
			CFrame.new(0, dy, pz - 0.14 * u - 0.004)
				* CFrame.Angles(0, 0, a)
				* CFrame.new(0, (if long then 0.305 else 0.325) * u, 0),
			DARK,
			M.SmoothPlastic
		)
	end
	mount(
		Vector3.new(0.2 * u, 0.36 * u, 0.36 * u),
		CFrame.new(0, dy, pz - 0.23 * u) * along(true),
		DARK,
		M.DiamondPlate,
		cyl
	)
	mount(
		Vector3.new(0.06 * u, 0.1 * u, 0.03 * u),
		CFrame.new(0, dy + 0.53 * u, pz - 0.015 * u),
		rgb(190, 44, 38),
		M.SmoothPlastic
	)
	-- The wheel: a hub, three spokes, a ball on each.
	local wy = -dh * 0.2
	local wz = pz - 0.2 * u
	mount(Vector3.new(0.3 * u, 0.2 * u, 0.2 * u), CFrame.new(0, wy, pz - 0.14 * u) * along(true), DARK, M.Metal, cyl)
	mount(
		Vector3.new(0.12 * u, 0.36 * u, 0.36 * u),
		CFrame.new(0, wy, wz) * along(true),
		CHROME,
		M.Metal,
		{ shape = Enum.PartType.Cylinder, rf = 0.3 }
	)
	for i = 0, 2 do
		local spin = CFrame.new(0, wy, wz) * CFrame.Angles(0, 0, math.rad(90 + i * 120))
		mount(
			Vector3.new(0.5 * u, 0.075 * u, 0.075 * u),
			spin * CFrame.new(0.36 * u, 0, 0),
			CHROME,
			M.Metal,
			{ rf = 0.3 }
		)
		mount(
			Vector3.new(0.17 * u, 0.17 * u, 0.17 * u),
			spin * CFrame.new(0.64 * u, 0, 0),
			CHROME,
			M.Metal,
			{ shape = Enum.PartType.Ball, rf = 0.3 }
		)
	end
	-- A brass plate at the top (blank: no maker's name), and a bolt head in each corner.
	mount(Vector3.new(0.74 * u, 0.2 * u, 0.02), CFrame.new(0, dh * 0.38, lz - 0.004), BRASS, M.Metal, { rf = 0.2 })
	for _, sx in { -1, 1 } do
		for _, sy in { -1, 1 } do
			mount(
				Vector3.new(0.05 * u, 0.13 * u, 0.13 * u),
				CFrame.new(sx * (pw / 2 - 0.07 * u), sy * (ph / 2 - 0.07 * u), pz - 0.02 * u) * along(true),
				CHROME,
				M.Metal,
				{ shape = Enum.PartType.Cylinder, rf = 0.2 }
			)
		end
	end
	-- The hinges: a barrel on the door's -X edge and a strap across the door from each.
	for _, sy in { -1, 1 } do
		local hy = sy * dh * 0.3
		mount(
			Vector3.new(0.62 * u, 0.24 * u, 0.24 * u),
			CFrame.new(-dw / 2 + 0.02 * u, hy, front - 0.02 * u) * along(false),
			DARK,
			M.Metal,
			cyl
		)
		mount(
			Vector3.new(0.5 * u, 0.3 * u, 0.04 * u),
			CFrame.new(-dw / 2 + 0.3 * u, hy, front - 0.02 * u),
			DARK,
			M.Metal
		)
	end
end

local function block(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function dress(p: Part, o: { [string]: any }?)
	if o and o.shape then
		p.Shape = o.shape
	end
	if o and o.rf then
		p.Reflectance = o.rf
	end
end

-- A cellar is cut out of the terrain by voxels (LandmarkKit's Kit.carve), which leaves earth over
-- its floor and banked against its walls: seen 2026-12-13 in the mansion's vault and the abandoned
-- house's cellar, where it filled the bottom of the safe and buried what the safe spilled. So a
-- safe that finds earth inside itself clears the voxels it stands in, and the one below (a voxel's
-- surface rides well above its own top). One above ground finds none and clears nothing. It looks
-- a moment after it's built: a ray doesn't meet terrain written in the same frame.
local SPOTS = { { 0, 0 }, { 0.3, 0.3 }, { -0.3, 0.3 }, { 0.3, -0.3 }, { -0.3, -0.3 } }
local function unearth(m: Model, base: CFrame, W: number, H: number, D: number, floor: number)
	task.delay(2, function()
		if not m.Parent then
			return
		end
		local terrain = workspace.Terrain
		local only = RaycastParams.new()
		only.FilterType = Enum.RaycastFilterType.Include
		only.FilterDescendantsInstances = { terrain }
		local drop = Vector3.new(0, -(H - 0.4 - floor), 0)
		local found = false
		for _, o in SPOTS do
			if workspace:Raycast(base * Vector3.new(o[1] * W, H - 0.4, o[2] * D), drop, only) then
				found = true
				break
			end
		end
		if not found then
			return
		end
		local c = base * Vector3.new(0, H / 2, 0)
		local r = math.max(W, D) / 2
		local region = Region3.new(c - Vector3.new(r, H / 2 + 4, r), c + Vector3.new(r, H / 2, r))
		pcall(function()
			terrain:FillRegion(region:ExpandToGrid(4), 4, Enum.Material.Air)
		end)
	end)
end

function SafeLook.build(
	parent: Instance,
	base: CFrame,
	size: Vector3,
	floor: number,
	tone: string?,
	dig: boolean?
): Model?
	if not Looks.on("TownSafe") then
		return nil
	end
	local W, H, D = size.X, size.Y, size.Z
	local u = H / 3.8
	local t = TONES[tone or "steel"] or TONES.steel
	local T = 0.3 * u -- the walls
	local dt = 0.34 * u -- the door
	local rim = 0.12 * u -- the frame showing beside and over the door
	local m = Instance.new("Model")
	m.Name = "Safe"
	local body = block(m, "Body", Vector3.new(W, floor, D), base * CFrame.new(0, floor / 2, 0), t.body, M.Metal)
	m.PrimaryPart = body
	-- The shell: two sides, the back and the top, behind the door.
	local ds = D - dt - 0.02
	local zs = (D - ds) / 2
	local hc = H - floor - T
	for _, sx in { -1, 1 } do
		block(
			m,
			"Shell",
			Vector3.new(T, hc, ds),
			base * CFrame.new(sx * (W / 2 - T / 2), floor + hc / 2, zs),
			t.body,
			M.Metal
		)
	end
	block(
		m,
		"Shell",
		Vector3.new(W - 2 * T, hc, T),
		base * CFrame.new(0, floor + hc / 2, D / 2 - T / 2),
		t.body,
		M.Metal
	)
	block(m, "Shell", Vector3.new(W, T, ds), base * CFrame.new(0, H - T / 2, zs), t.body, M.Metal)
	-- The frame the door shuts against: over it, and down its free side (none on the hinge's).
	local zf = -D / 2 + dt / 2 + 0.02
	block(m, "Shell", Vector3.new(W, rim, dt - 0.04), base * CFrame.new(0, H - rim / 2, zf), t.body, M.Metal)
	block(
		m,
		"Shell",
		Vector3.new(rim, H - floor - rim, dt - 0.04),
		base * CFrame.new(W / 2 - rim / 2, floor + (H - floor - rim) / 2, zf),
		t.body,
		M.Metal
	)
	-- Inside: felt on the floor and one steel shelf.
	local felt = block(
		m,
		"Felt",
		Vector3.new(W - 2 * T - 0.04, 0.04, ds - T - 0.06),
		base * CFrame.new(0, floor + 0.02, zs - T / 2),
		FELT,
		M.Fabric
	)
	felt.CanCollide = false
	felt.CastShadow = false
	local shelf = block(
		m,
		"Shelf",
		Vector3.new(W - 2 * T, 0.06 * u, (ds - T) * 0.8),
		base * CFrame.new(0, floor + hc * 0.58, zs - T / 2 + (ds - T) * 0.1),
		INNER,
		M.Metal
	)
	shelf.CanCollide = false
	-- The door: over the front, from just inside the hinge side to the frame on the other.
	local x0, x1 = -W / 2 + 0.04 * u, W / 2 - rim - 0.02
	local dw, dh = x1 - x0, H - floor - rim - 0.05
	local door = block(
		m,
		"Door",
		Vector3.new(dw, dh, dt),
		base * CFrame.new((x0 + x1) / 2, floor + 0.03 + dh / 2, -D / 2 + dt / 2),
		t.door,
		M.Metal
	)
	local function mount(s: Vector3, offset: CFrame, color: Color3, material: Enum.Material, o: { [string]: any }?)
		local q = Instance.new("Part")
		q.Name = "Fitting"
		q.Size = s
		q.CFrame = door.CFrame * offset
		q.Color = color
		q.Material = material
		q.TopSurface = Enum.SurfaceType.Smooth
		q.BottomSurface = Enum.SurfaceType.Smooth
		q.Anchored = false
		q.Massless = true
		q.CanCollide = false
		q.CanQuery = false
		q.CanTouch = false
		q.CastShadow = false
		dress(q, o)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = door
		weld.Part1 = q
		weld.Parent = q
		q.Parent = door
	end
	face(mount, dw, dh, dt, u, t)
	-- Behind the door: the block the bolts run in, set in from both edges, and three bolts drawn back.
	local bx0, bx1 = -dw / 2 + 0.36 * u, dw / 2 - 0.32 * u
	local bh = dh - 0.6 * u
	mount(Vector3.new(bx1 - bx0, bh, 0.12 * u), CFrame.new((bx0 + bx1) / 2, 0, dt / 2 + 0.06 * u), INNER, M.Metal)
	for i = -1, 1 do
		mount(
			Vector3.new(0.34 * u, 0.15 * u, 0.15 * u),
			CFrame.new(bx1 - 0.2 * u, i * bh * 0.32, dt / 2 + 0.06 * u),
			CHROME,
			M.Metal,
			{ shape = Enum.PartType.Cylinder, rf = 0.25 }
		)
	end
	door:SetAttribute("Hinge", door.CFrame * CFrame.new(-dw / 2, -dh / 2, 0))
	m:SetAttribute("Inside", base * CFrame.new(0, floor, zs - T / 2 - 0.15 * u))
	m:SetAttribute("Look", "new")
	m.Parent = parent
	if dig then
		unearth(m, base, W, H, D, floor)
	end
	return m
end

-- The small safe you carry (loot kind "Safe", 1.6 x 1.8 x 1.6): a solid block with the same face.
-- The first part is its Handle; Career/Loot welds the rest to it.
function SafeLook.loot(): (Model, BasePart)
	local W, H, D = 1.6, 1.8, 1.6
	local u = H / 3.8
	local t = TONES.steel
	local dt = 0.34 * u
	local m = Instance.new("Model")
	local handle = block(m, "Handle", Vector3.new(W, H, D - dt), CFrame.new(0, H / 2, dt / 2), t.body, M.Metal)
	local dw, dh = W - 0.16 * u, H - 0.16 * u
	local door = block(m, "Part", Vector3.new(dw, dh, dt), CFrame.new(0, H / 2, -D / 2 + dt / 2), t.door, M.Metal)
	face(function(s: Vector3, offset: CFrame, color: Color3, material: Enum.Material, o: { [string]: any }?)
		local q = block(m, "Part", s, door.CFrame * offset, color, material)
		q.CastShadow = false
		dress(q, o)
	end, dw, dh, dt, u, t)
	-- (four stub feet, so it reads as a thing set down, not a box)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			block(
				m,
				"Part",
				Vector3.new(0.2, 0.08, 0.2),
				CFrame.new(sx * (W / 2 - 0.16), 0.02, sz * (D / 2 - 0.2)),
				DARK,
				M.Metal
			)
		end
	end
	m.WorldPivot = CFrame.identity
	return m, handle
end

return SafeLook
