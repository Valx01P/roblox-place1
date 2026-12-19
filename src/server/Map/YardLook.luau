-- ModuleScript → ServerScriptService.Server.Map.YardLook
-- What stands in the depot's two yards and in the backs of its trucks, finer than the boxes it
-- was: for both builders of them, the lobby (Map/TruckLobby) and the crew's base camp
-- (Nights/Career/Base), as Map/TruckLook is for the trucks' outsides. The owner (2026-12-17):
-- "the assets need to be more refined, like i dont like generic shapes, that looks bad", then "just
-- go through a complete pass of the entire game and all the indoor parts".
--
-- The switch is Shared.CareerLooks' (NEW_HOUSE_PROPS, and OLD_PROPS for one kind alone). Each
-- function here answers nil when its kind is kept old, or when a mesh it needs isn't in the
-- store, and the builder then lays the boxes it always did. The kinds:
--   in a truck's box   "truckbench" (the crew bench), "blankets", "trucklamp" (the dome's fitting),
--                      "truckcargo" (the lobby trucks' crates and duffel),
--                      "truckdesk" (the crew truck's workbench, its pegboard and the shop stool)
--   in a yard          "sellcrate" (its battens and iron), "lever" (the sell lever's fittings),
--                      "yardpallet", "tyres", "skip", "dumpster", "oildrum", "seatcrate" (round
--                      the lobby's burn barrel), "barrier", "dockload" (the boxes left on the
--                      dock), "tarp", "container"
--
-- What a piece is made of: one untagged Model a piece (attribute PropLook = "build"), on the
-- footprint the old boxes had. Whatever a body met before it meets still, in the same place: the
-- parts that collide are the old ones' sizes (a bench's seat, a desk's top and legs, a crate's
-- case), and everything added is trim (no collisions, no rays, no touches, no shadow), so a ray
-- that measured the old piece measures the new one the same (Career/Base finds the workbench's
-- top that way, Career/Stack the floor a load is stood on). The "fittings" go round a body the
-- builder still lays itself (a skip's walls, a drum, the sell crate): nothing of that body
-- changes. Nothing here draws from a builder's dice: a builder draws what it always drew and
-- hands the result in.
--
-- The soft things are generated meshes (ServerStorage.CreatorStore.Props, made as the houses'
-- are: tools/studio/loot_gen.py --set props): "Blanket", "Duffel", "Tyre", "TarpedCrate".

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local TruckLook = require(script.Parent.TruckLook)

-- (Map/TruckLook's CLEAN_FACES, 2026-12-18: no two faces of a piece in a truck's box in one plane.
-- `proud(new, old)`: the piece now, and what it was.)
local proud = TruckLook.proud

local YardLook = {}

local M = Enum.Material
local BLACK = Color3.new()
local WHITE = Color3.new(1, 1, 1)
local STEEL = Color3.fromRGB(120, 122, 126)
local IRON = Color3.fromRGB(58, 58, 62)

-- Parts ---------------------------------------------------------------------------------------------

local function make(
	m: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	if not solid then
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	p.Parent = m
	return p
end

-- A part that collides, its centre at (x, y, z) in the piece's frame.
local function box(
	m: Instance,
	cf: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	return make(m, name, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), color, material, true)
end

-- A detail: nothing meets it.
local function trim(
	m: Instance,
	cf: CFrame,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	return make(m, name, Vector3.new(sx, sy, sz), cf * CFrame.new(x, y, z), color, material, false)
end

-- A cylinder `len` long and `d` across, centred on `cf`, its axis along the piece's "x", "y" or
-- "z". A detail unless `solid`.
local function rod(
	m: Instance,
	cf: CFrame,
	d: number,
	len: number,
	axis: string,
	color: Color3,
	material: Enum.Material,
	name: string,
	solid: boolean?
): Part
	local turn = if axis == "y"
		then CFrame.Angles(0, 0, math.rad(90))
		elseif axis == "z" then CFrame.Angles(0, math.rad(90), 0)
		else CFrame.identity
	local p = make(m, name, Vector3.new(len, d, d), cf * turn, color, material, solid == true)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A cylinder from `a` to `b` (world points): a tube that leans. A detail unless `solid`.
local function tube(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string,
	solid: boolean?
): Part
	-- (a Cylinder's axis is its X: lookAt's -Z turned onto it)
	local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
	local p = make(m, name, Vector3.new((b - a).Magnitude, d, d), cf, color, material, solid == true)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A wedge that's a detail: `cf` its centre, the slope rising toward its +Z.
local function wedge(
	m: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	name: string
): WedgePart
	local p = Instance.new("WedgePart")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = m
	return p
end

local function dark(c: Color3, k: number): Color3
	return c:Lerp(BLACK, k)
end

local function pale(c: Color3, k: number): Color3
	return c:Lerp(WHITE, k)
end

local function piece(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("PropLook", "build")
	m.Parent = parent
	return m
end

-- The generated meshes ------------------------------------------------------------------------------

local function templateOf(id: string): (Model?, MeshPart?)
	local lib = ServerStorage:FindFirstChild("CreatorStore")
	local props = lib and lib:FindFirstChild("Props")
	local t = props and props:FindFirstChild(id)
	if t and t:IsA("Model") then
		local part = t:FindFirstChildWhichIsA("MeshPart", true)
		if part then
			return t, part
		end
	end
	return nil, nil
end

local function has(id: string): boolean
	return templateOf(id) ~= nil
end

-- A template's mesh set into the Model `m`, its base centre on `cf`, stretched `k` times across
-- (X), high (Y) and deep (Z). It collides as its template does. (A template stands on the origin
-- with its base centre there; the mesh's own axes may be turned in it, so each is matched to the
-- side it lies along. A clone carries none of the generator's tags or scripts.)
local function mesh(id: string, m: Model, cf: CFrame, k: Vector3?): MeshPart?
	local tpl, from = templateOf(id)
	if not tpl or not from then
		return nil
	end
	local p = from:Clone()
	for _, tag in CollectionService:GetTags(p) do
		CollectionService:RemoveTag(p, tag)
	end
	for _, d in p:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	p.Name = id
	if k then
		local r = p.CFrame
		local function along(axis: Vector3): number
			local ax, ay, az = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
			if ax >= ay and ax >= az then
				return k.X
			elseif az >= ay then
				return k.Z
			end
			return k.Y
		end
		p.Size = Vector3.new(p.Size.X * along(r.XVector), p.Size.Y * along(r.YVector), p.Size.Z * along(r.ZVector))
		p.CFrame = r.Rotation + Vector3.new(r.Position.X * k.X, r.Position.Y * k.Y, r.Position.Z * k.Z)
	end
	p.Anchored = true
	p.CFrame = cf * p.CFrame
	p.Parent = m
	local n = tpl:GetAttribute("Triangles")
	if typeof(n) == "number" then
		local was = m:GetAttribute("Triangles")
		m:SetAttribute("Triangles", (if typeof(was) == "number" then was else 0) + n)
	end
	return p
end

-- The mesh's pale texture multiplied by `c` (through the SurfaceAppearance its template was given).
local function tint(p: MeshPart?, c: Color3)
	local sa = p and p:FindFirstChildWhichIsA("SurfaceAppearance", true)
	if sa then
		sa.Color = c
	end
end

-- The mesh's pale cloth turned into the fabric `c` (a tint only ever darkens, so the colour is
-- lifted to full brightness and drawn part of the way back down to itself: `deep` of the way,
-- a third when nil).
local function dye(p: MeshPart?, c: Color3, deep: number?)
	local k = 1 / math.max(c.R, c.G, c.B, 0.01)
	tint(p, Color3.new(c.R * k, c.G * k, c.B * k):Lerp(c, deep or 0.35))
end

-- A lobby piece: nothing in the lobby listens for a touch (Map/TruckLobby's own parts are made so).
function YardLook.quiet(m: Model?): Model?
	if m then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanTouch = false
			end
		end
	end
	return m
end

-- In a truck's box ----------------------------------------------------------------------------------

-- The crew bench along a wall: a seat of three boards on leg frames, rails under it, a stretcher.
-- `cf` is the floor under its middle, its length `len` along Z, the wall at -X; the seat's top is
-- `seat` up. (The old one: a 1.3 plank on two slabs. The seat is that plank still, one part that
-- collides, and the joins between its boards are drawn on it: three boards with real gaps held a
-- body that walked onto them, at the gap, 2026-12-18.)
function YardLook.bench(parent: Instance, cf: CFrame, len: number, seat: number): Model?
	if not Looks.prop("truckbench") then
		return nil
	end
	local m = piece("Bench", parent)
	local wood = Color3.fromRGB(110, 86, 60)
	local frame = Color3.fromRGB(80, 62, 44)
	local join = dark(wood, 0.7)
	m.PrimaryPart = box(m, cf, 0, seat - 0.125, 0, 1.3, 0.25, len, wood, M.Wood, "Bench")
	for _, x in { -0.22, 0.22 } do
		-- (the drawn joins stand 0.03 off the seat: 0.006 flickered against it)
		local off, thick = proud(0.005, 0.003), proud(0.05, 0.006)
		trim(m, cf, x, seat + off, 0, 0.05, thick, len, join, M.Wood, "SeatGap")
		for _, z in { -(len / 2 + off), len / 2 + off } do
			trim(m, cf, x, seat - 0.125, z, 0.05, 0.25, thick, join, M.Wood, "SeatGap")
		end
	end
	local under = seat - 0.25
	local frames = { -(len / 2 - 0.45), len / 2 - 0.45 }
	if len > 5 then
		table.insert(frames, 2, 0)
	end
	for _, z in frames do
		for _, x in { -0.45, 0.45 } do
			box(m, cf, x, under / 2, z, 0.24, under, 0.24, frame, M.Wood, "BenchLeg")
		end
		trim(m, cf, 0, 0.5, z, 0.66, 0.14, 0.14, frame, M.Wood, "Stretcher")
		for _, x in { -0.44, 0, 0.44 } do
			rod(m, cf * CFrame.new(x, seat + 0.006, z), 0.1, 0.03, "y", IRON, M.Metal, "Bolt")
		end
	end
	for _, x in { -0.52, 0.52 } do
		trim(m, cf, x, under - 0.13, 0, 0.1, 0.26, len - 0.3, frame, M.Wood, "Rail")
	end
	trim(m, cf, 0, 0.5, 0, 0.14, 0.14, len - 1.1, frame, M.Wood, "Stretcher")
	return m
end

-- Two folded blankets, one on the other: `cf` is what they lie on under the lower one's middle
-- (1.15 across, 1.7 along Z), `lower` and `upper` their wool.
function YardLook.blankets(parent: Instance, cf: CFrame, lower: Color3, upper: Color3): Model?
	if not Looks.prop("blankets") or not has("Blanket") then
		return nil
	end
	local m = piece("Blankets", parent)
	local a = mesh("Blanket", m, cf)
	dye(a, lower, 0.6)
	local b = mesh(
		"Blanket",
		m,
		cf * CFrame.new(-0.02, 0.5, -0.05) * CFrame.Angles(0, math.rad(6), 0),
		Vector3.new(1.05 / 1.15, 0.32 / 0.5, 1.5 / 1.7)
	)
	dye(b, upper, 0.6)
	m.PrimaryPart = a
	return m
end

-- The fitting round a box's dome lamp (the lens and its light are the builder's own part): a
-- plate on the ceiling, a rim round the lens, the conduit that feeds it. `cf` is the ceiling over
-- the lens's middle, the lens `w` by `d`; `run` studs of conduit go off toward -Z (to the wall).
function YardLook.dome(parent: Instance, cf: CFrame, w: number, d: number, run: number): Model?
	if not Looks.prop("trucklamp") then
		return nil
	end
	local m = piece("LampFitting", parent)
	local grey = Color3.fromRGB(112, 114, 116)
	m.PrimaryPart = trim(m, cf, 0, -0.03, 0, w + 0.5, 0.06, d + 0.5, grey, M.Metal, "LampBase")
	for _, z in { -(d / 2 + 0.05), d / 2 + 0.05 } do
		trim(m, cf, 0, -0.16, z, w + 0.2, 0.2, 0.1, grey, M.Metal, "LampRim")
	end
	for _, x in { -(w / 2 + 0.05), w / 2 + 0.05 } do
		trim(m, cf, x, -0.16, 0, 0.1, 0.2, d, grey, M.Metal, "LampRim")
	end
	rod(m, cf * CFrame.new(0, -0.07, -(d / 2 + 0.25 + run / 2)), 0.12, run, "z", grey, M.Metal, "Conduit")
	for _, k in { 0.3, 0.7 } do
		trim(m, cf, 0, -0.05, -(d / 2 + 0.25 + run * k), 0.34, 0.1, 0.12, grey, M.Metal, "Saddle")
	end
	return m
end

-- A shipping crate on the box `size` (its base centre on `cf`): a boarded case that collides,
-- a post up each corner, a rail along the foot and the head of each side and a brace across it,
-- battens on its lid. `kind`: whose it is ("truckcargo", "seatcrate"). `faces`: which sides are
-- framed, each the turn about Y that brings the piece's -Z round to it (all four when nil: a
-- crate against a wall needs only the sides that show).
function YardLook.crate(
	parent: Instance,
	cf: CFrame,
	size: Vector3,
	color: Color3,
	kind: string,
	faces: { number }?
): Model?
	if not Looks.prop(kind) then
		return nil
	end
	local m = piece("Crate", parent)
	local sx, sy, sz = size.X, size.Y, size.Z
	local frame = dark(color, 0.22)
	local F = 0.22 -- a framing board's width
	m.PrimaryPart = box(m, cf, 0, sy / 2, 0, sx - 0.1, sy, sz - 0.1, color, M.WoodPlanks, "Crate")
	for _, x in { -(sx / 2 - F / 2), sx / 2 - F / 2 } do
		for _, z in { -(sz / 2 - F / 2), sz / 2 - F / 2 } do
			-- (a corner post's top was in the crate's: 0.03 over it)
			local tall = sy + proud(0.03, 0)
			trim(m, cf, x, tall / 2, z, F, tall, F, frame, M.Wood, "Post")
		end
	end
	for _, turn in faces or { 0, math.pi, math.pi / 2, -math.pi / 2 } do
		local face = cf * CFrame.Angles(0, turn, 0)
		local across = math.abs(math.sin(turn)) > 0.5 -- (a side along the piece's Z)
		local w, out = if across then sz else sx, if across then sx / 2 else sz / 2
		local span, rise = w - 2 * F, sy - 2 * F
		for _, y in { F / 2, sy - F / 2 } do
			trim(m, face, 0, y, -(out - 0.025), span, F, 0.05, frame, M.Wood, "Rail")
		end
		make(
			m,
			"Brace",
			Vector3.new(math.sqrt(span * span + rise * rise) - 0.12, F * 0.8, 0.04),
			face * CFrame.new(0, sy / 2, -(out - 0.03)) * CFrame.Angles(0, 0, math.atan2(rise, span)),
			frame,
			M.Wood,
			false
		)
	end
	for _, z in { -(sz / 2 - 0.32), sz / 2 - 0.32 } do
		trim(m, cf, 0, sy + 0.02, z, sx, 0.04, 0.26, frame, M.Wood, "LidBatten")
	end
	return m
end

-- A packed duffel lying on the floor (2.5 long along X): `cf` the floor under its middle.
function YardLook.duffel(parent: Instance, cf: CFrame, color: Color3): Model?
	if not Looks.prop("truckcargo") or not has("Duffel") then
		return nil
	end
	local m = piece("Duffel", parent)
	local bag = mesh("Duffel", m, cf)
	dye(bag, color)
	m.PrimaryPart = bag
	return m
end

-- The crew truck's workbench across the front wall: a plank top on a painted steel frame, a bank
-- of two drawers hung under it, a shelf near the floor with a toolbox, bins and a cord on it and
-- the computer's tower, a vise bolted on the end the computer isn't. `cf` is the floor under its
-- middle, its front -Z (toward whoever stands at it), `w` by `d`. The top and the four legs are
-- the old bench's own, so the computer stands on it where it did (Career/Base finds the top with
-- a ray). `pc`: the computer's place along it (the piece's x); the vise and the drawers are at
-- the other end.
function YardLook.desk(parent: Instance, cf: CFrame, w: number, d: number, pc: number): Model?
	if not Looks.prop("truckdesk") then
		return nil
	end
	local m = piece("Workbench", parent)
	local wood = Color3.fromRGB(128, 100, 70)
	local green = Color3.fromRGB(58, 78, 66)
	local shade = dark(green, 0.25)
	local far = if pc > 0 then -1 else 1 -- (the end the computer isn't at)
	m.PrimaryPart = box(m, cf, 0, 2.55, 0, w, 0.25, d, wood, M.WoodPlanks, "BenchTop")
	trim(m, cf, 0, 2.55, -(d / 2 + 0.02), w + 0.04, proud(0.33, 0.29), 0.06, dark(wood, 0.22), M.Wood, "Nose")
	for _, x in { -(w / 2 - 0.3), w / 2 - 0.3 } do
		for _, z in { -(d / 2 - 0.3), d / 2 - 0.3 } do
			box(m, cf, x, 1.225, z, 0.3, 2.45, 0.3, green, M.Metal, "BenchLeg")
		end
		trim(m, cf, x, 2.3, 0, 0.12, 0.24, d - 0.9, green, M.Metal, "Apron")
		trim(m, cf, x, 0.55, 0, 0.12, 0.16, d - 0.9, green, M.Metal, "Apron")
	end
	for _, z in { -(d / 2 - 0.3), d / 2 - 0.3 } do
		trim(m, cf, 0, 2.3, z, w - 0.9, 0.24, 0.12, green, M.Metal, "Apron")
	end
	-- The shelf near the floor, a lip along its front.
	trim(m, cf, 0, proud(0.62, 0.6), 0.02, w - 0.7, 0.08, d - 0.5, STEEL, M.Metal, "Shelf")
	trim(m, cf, 0, 0.6, -(d / 2 - 0.26), w - 0.9, 0.2, 0.06, green, M.Metal, "ShelfLip")
	-- The drawers, hung under the top at the far end.
	local dx = far * (w / 2 - 1.55)
	trim(m, cf, dx, 1.93, 0.02, 2.2, 1.0, d - proud(0.6, 0.5), shade, M.Metal, "Drawers")
	for _, y in { 2.17, 1.69 } do
		trim(m, cf, dx, y, -(d / 2 - 0.2), 2.08, 0.42, 0.06, green, M.Metal, "Drawer")
		trim(m, cf, dx, y + 0.02, -(d / 2 - 0.14), 0.9, 0.07, 0.08, STEEL, M.Metal, "Pull")
	end
	-- The vise on the top over them: its base, the body, two jaws, the slide, the screw's bar.
	local red = Color3.fromRGB(140, 46, 40)
	local vx, top = far * (w / 2 - 0.85), 2.675
	trim(m, cf, vx, top + 0.05, -0.25, 0.72, 0.1, 0.9, red, M.Metal, "Vise")
	trim(m, cf, vx, top + 0.28, -0.05, 0.5, 0.36, 0.5, red, M.Metal, "Vise")
	trim(m, cf, vx, top + 0.55, -0.34, 0.66, 0.3, 0.14, red, M.Metal, "ViseJaw")
	trim(m, cf, vx, top + 0.55, -0.7, 0.66, 0.3, 0.14, red, M.Metal, "ViseJaw")
	rod(m, cf * CFrame.new(vx, top + 0.32, -0.55), 0.18, 0.62, "z", STEEL, M.Metal, "ViseSlide")
	rod(m, cf * CFrame.new(vx, top + 0.32, -0.9), 0.07, 0.8, "x", STEEL, M.Metal, "ViseBar")
	-- On the shelf: a steel toolbox and two bins by the drawers' end, a coil of cord, the
	-- computer's tower under the computer.
	local on = 0.64
	local tx = far * 0.2
	trim(m, cf, tx, on + 0.33, 0.05, 1.5, 0.66, 0.8, Color3.fromRGB(150, 70, 44), M.Metal, "Toolbox")
	local lid = proud(0.04, 0)
	trim(m, cf, tx, on + 0.69, 0.05, 1.54 + lid, 0.08, 0.84 + lid, Color3.fromRGB(128, 58, 38), M.Metal, "ToolboxLid")
	trim(m, cf, tx, on + 0.8, 0.05, 0.7, 0.08, 0.1, IRON, M.Metal, "ToolboxHandle")
	for _, x in { -0.5, 0.5 } do
		trim(m, cf, tx + x, on + 0.55, -0.37, 0.14, 0.2, 0.05, STEEL, M.Metal, "Latch")
	end
	local bx = far * 1.6
	trim(m, cf, bx, on + 0.18, 0.1, 0.9, 0.36, 0.7, Color3.fromRGB(70, 96, 128), M.SmoothPlastic, "Bin")
	trim(m, cf, bx, on + 0.54, 0.14, 0.9, 0.36, 0.7, Color3.fromRGB(176, 150, 70), M.SmoothPlastic, "Bin")
	local cx = -far * 1.6
	rod(m, cf * CFrame.new(cx, on + 0.13, 0.05), 0.95, 0.26, "y", Color3.fromRGB(196, 110, 50), M.SmoothPlastic, "Cord")
	rod(m, cf * CFrame.new(cx, on + 0.14, 0.05), 0.5, 0.27, "y", IRON, M.SmoothPlastic, "CordEye")
	local px = pc + (if pc > 0 then 1 else -1) * math.min(1.9, w / 2 - 0.75 - math.abs(pc))
	trim(m, cf, px, on + 0.62, 0.15, 0.56, 1.24, 1.3, Color3.fromRGB(34, 34, 38), M.SmoothPlastic, "Tower")
	-- (the tower's front plate 0.04 proud of its case, the bay and the lamp 0.045 proud of the plate)
	local plateZ, plateT = proud(-0.5, -0.51), proud(0.08, 0.03)
	local bayZ, bayT = proud(-0.56, -0.53), proud(0.05, 0.02)
	trim(m, cf, px, on + 0.62, plateZ, 0.5, 1.16, plateT, Color3.fromRGB(52, 52, 58), M.SmoothPlastic, "TowerFront")
	trim(m, cf, px, on + 1.02, bayZ, 0.3, 0.08, bayT, Color3.fromRGB(24, 24, 26), M.SmoothPlastic, "TowerBay")
	trim(m, cf, px + 0.16, on + 0.3, bayZ, 0.06, 0.06, bayT, Color3.fromRGB(120, 220, 140), M.Neon, "Led")
	return m
end

-- The pegboard on the wall over that workbench (a piece of its own, kind "truckdesk"): a framed
-- board hung with a hammer, screwdrivers in a rail, two spanners and a hand saw at the end the
-- computer isn't, a spirit level over the monitor, a try square and a roll of tape past it: all
-- clear of the monitor (`pc` along it, 3 wide, to 4.9 over the floor). `cf` as the bench's; the
-- wall's face is `back` behind its middle.
function YardLook.pegboard(parent: Instance, cf: CFrame, w: number, back: number, pc: number): Model?
	if not Looks.prop("truckdesk") then
		return nil
	end
	local m = piece("Pegboard", parent)
	local board = Color3.fromRGB(168, 142, 104)
	local frame = dark(board, 0.38)
	local handle = Color3.fromRGB(120, 84, 52)
	local far = if pc > 0 then -1 else 1
	local zb = back - 0.06 -- the board's middle
	local z = back - 0.16 -- what hangs on it, just proud of its face
	local y0, y1 = 3.3, 6.2
	m.PrimaryPart = trim(m, cf, 0, (y0 + y1) / 2, zb, w - 0.3, y1 - y0, 0.1, board, M.Wood, "Board")
	-- (the frame laps the board's edges by 0.03: its outer faces were in the board's)
	local lap = proud(0.03, 0)
	for _, y in { y0 + 0.06 - lap / 2, y1 - 0.06 + lap / 2 } do
		trim(m, cf, 0, y, zb - 0.07, w - 0.3 + 2 * lap, 0.12 + lap, 0.06, frame, M.Wood, "Frame")
	end
	for _, x in { -(w / 2 - 0.21 + lap / 2), w / 2 - 0.21 + lap / 2 } do
		trim(m, cf, x, (y0 + y1) / 2, zb - 0.07, 0.12 + lap, y1 - y0 - 0.24, 0.06, frame, M.Wood, "Frame")
	end
	-- (the far end's tools: `u` studs in from the bench's end)
	local function ax(u: number): number
		return far * (w / 2 - u)
	end
	-- a claw hammer, head up
	rod(m, cf * CFrame.new(ax(0.7), 4.55, z), 0.12, 1.3, "y", Color3.fromRGB(176, 150, 112), M.Wood, "Hammer")
	rod(m, cf * CFrame.new(ax(0.7), 4.12, z), 0.17, 0.5, "y", Color3.fromRGB(52, 54, 60), M.SmoothPlastic, "Hammer")
	trim(m, cf, ax(0.7) - far * 0.04, 5.25, z, 0.56, 0.2, 0.16, Color3.fromRGB(96, 98, 104), M.Metal, "Hammer")
	-- three screwdrivers hung in a rail
	trim(m, cf, ax(1.75), 4.95, z + 0.02, 1.3, 0.07, 0.12, STEEL, M.Metal, "ToolRail")
	for i, col in { Color3.fromRGB(170, 52, 44), Color3.fromRGB(206, 164, 52), Color3.fromRGB(52, 92, 150) } do
		local x = ax(1.75) + (i - 2) * 0.42
		rod(m, cf * CFrame.new(x, 5.23, z), 0.17, 0.5, "y", col, M.SmoothPlastic, "Screwdriver")
		rod(m, cf * CFrame.new(x, 4.61, z), 0.05, 0.74, "y", STEEL, M.Metal, "Screwdriver")
	end
	-- two spanners: the bar, the open jaw up, the ring down
	for i, u in { 2.85, 3.3 } do
		local len = if i == 1 then 1.2 else 0.95
		trim(m, cf, ax(u), 4.7, z + 0.03, 0.1, len, 0.04, STEEL, M.Metal, "Spanner")
		rod(m, cf * CFrame.new(ax(u), 4.7 + len / 2, z + 0.03), 0.26, 0.04, "z", STEEL, M.Metal, "Spanner")
		rod(m, cf * CFrame.new(ax(u), 4.7 - len / 2, z + 0.03), 0.22, 0.04, "z", STEEL, M.Metal, "Spanner")
	end
	-- a hand saw over them: the blade (a strip, and the taper over it rising to the handle), the handle
	local sx = ax(2.3)
	trim(m, cf, sx, 5.72, z + 0.03, 1.9, 0.2, 0.03, STEEL, M.Metal, "Saw")
	wedge(
		m,
		cf * CFrame.new(sx, 5.93, z + 0.03) * CFrame.Angles(0, -far * math.rad(90), 0),
		Vector3.new(0.03, 0.22, 1.9),
		STEEL,
		M.Metal,
		"Saw"
	)
	-- (its handle: the cheek the blade is let into, the grip behind a hand hole, a horn top and bottom)
	local hx = sx - far * 0.95
	trim(m, cf, hx - far * 0.1, 5.8, z, 0.2, 0.5, 0.1, handle, M.Wood, "SawHandle")
	trim(m, cf, hx - far * 0.46, 5.76, z, 0.12, 0.5, 0.1, handle, M.Wood, "SawHandle")
	for _, y in { 5.56, 6.0 } do
		trim(m, cf, hx - far * 0.28, y, z, 0.48, 0.1, 0.1, handle, M.Wood, "SawHandle")
	end
	-- over the monitor: a spirit level (its body, three vials, the end caps)
	local ly = 5.75
	trim(m, cf, pc, ly, z, 2.4, 0.26, 0.08, Color3.fromRGB(206, 164, 52), M.SmoothPlastic, "Level")
	for _, x in { -0.85, 0, 0.85 } do
		trim(
			m,
			cf,
			pc + x,
			ly,
			z - proud(0.03, 0.02),
			0.3,
			0.13,
			proud(0.1, 0.06),
			Color3.fromRGB(150, 196, 120),
			M.Glass,
			"Vial"
		)
	end
	for _, x in { -1.22, 1.22 } do
		trim(m, cf, pc + x, ly, z, 0.06, 0.28, 0.1, IRON, M.SmoothPlastic, "Level")
	end
	-- past the monitor, where there's room before the board's end: a try square, a roll of tape
	local qx = pc - far * 1.95
	if math.abs(qx) < w / 2 - 0.6 then
		trim(m, cf, qx, 5.6, z + 0.03, 0.8, 0.12, 0.03, STEEL, M.Metal, "Square")
		trim(m, cf, qx - far * 0.33, 5.37, z, 0.14, 0.58, 0.09, handle, M.Wood, "Square")
		rod(m, cf * CFrame.new(qx, 4.4, z), 0.46, 0.14, "z", Color3.fromRGB(176, 176, 170), M.SmoothPlastic, "Tape")
		rod(m, cf * CFrame.new(qx, 4.4, z - 0.01), 0.24, 0.14, "z", board, M.Wood, "TapeEye")
	end
	return m
end

-- The shop stool before it: a round wooden seat on four splayed steel legs, a ring under the
-- seat and a rung between each pair of legs. `cf` is the floor under it; the seat's top is 2.1 up
-- (the old stool's, which Career/Base sits you at). Only the seat collides, as the old seat did.
function YardLook.stool(parent: Instance, cf: CFrame): Model?
	if not Looks.prop("truckdesk") then
		return nil
	end
	local m = piece("ShopStoolModel", parent)
	local wood = Color3.fromRGB(116, 88, 60)
	local steel = Color3.fromRGB(70, 72, 76)
	m.PrimaryPart = rod(m, cf * CFrame.new(0, 1.95, 0), 1.5, 0.3, "y", wood, M.Wood, "StoolTop", true)
	rod(m, cf * CFrame.new(0, 1.73, 0), 1.16, 0.14, "y", steel, M.Metal, "StoolRing")
	local rTop, rFoot, rung = 0.4, 0.62, 0.6
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local c, s = math.cos(a), math.sin(a)
		tube(
			m,
			cf * Vector3.new(c * rTop, 1.72, s * rTop),
			cf * Vector3.new(c * rFoot, 0.02, s * rFoot),
			0.14,
			steel,
			M.Metal,
			"StoolLeg"
		)
		-- (a rung to the next leg, at the height the legs stand `r` out)
		local b = math.rad(45 + (i + 1) * 90)
		local r = rFoot - (rFoot - rTop) * (rung / 1.7)
		tube(
			m,
			cf * Vector3.new(c * r, rung, s * r),
			cf * Vector3.new(math.cos(b) * r, rung, math.sin(b) * r),
			0.08,
			steel,
			M.Metal,
			"StoolRung"
		)
	end
	return m
end

-- In a yard -----------------------------------------------------------------------------------------

-- "desklamp": the task lamp beside the crew truck's computer (Career/Base's `computerOn`: `on`
-- is the bench top's middle under the monitor, its -Z toward whoever sits at it; `warm` the
-- lamp's light). The owner, 2026-12-18: "the model of that light next to our computer in the
-- truck sucks, update it or something" (it was a foot, a stick and a tilted block). A weighted
-- round base with its rocker switch where the old foot stood, two sprung arms of paired rods on
-- wing-nut joints, and a stepped bell of a shade with a rolled rim, a pale reflector and a lit
-- bulb in it, leaning over the keys' end of the desk: clear of the screen from the stool and of
-- the keyboard's prompt. The light is the old one's (its reach, its spread, its colour, no
-- shadows), in the bulb and aimed the way the shade looks. The base and the bell collide, as
-- the foot and the block did; the rest is trim.
function YardLook.deskLamp(parent: Instance, on: CFrame, warm: Color3): Model?
	if not Looks.prop("desklamp") then
		return nil
	end
	local m = piece("DeskLamp", parent)
	local green = Color3.fromRGB(44, 88, 74)
	local chrome = Color3.fromRGB(196, 200, 204)
	local black = Color3.fromRGB(26, 26, 28)
	-- (the arm's own frame: the base where the old foot stood, its -Z toward the keys)
	local arm = on * CFrame.new(-2.5, 0, 0.7) * CFrame.Angles(0, math.rad(-50), 0)
	-- a point of the arm: `y` up from the bench, `f` out toward the keys, `x` across
	local function P(y: number, f: number, x: number?): Vector3
		return arm * Vector3.new(x or 0, y, -f)
	end
	m.PrimaryPart = rod(m, arm * CFrame.new(0, 0.05, 0), 0.64, 0.08, "y", green, M.Metal, "LampBase", true)
	rod(m, arm * CFrame.new(0, 0.008, 0), 0.67, 0.016, "y", black, M.Rubber, "LampFoot")
	rod(m, arm * CFrame.new(0, 0.105, 0), 0.5, 0.035, "y", green, M.Metal, "LampBase")
	rod(m, arm * CFrame.new(0, 0.135, 0), 0.34, 0.03, "y", dark(green, 0.25), M.Metal, "LampBase")
	trim(
		m,
		arm * CFrame.new(0.2, 0.1, -0.13) * CFrame.Angles(math.rad(14), 0, 0),
		0,
		0,
		0,
		0.11,
		0.04,
		0.07,
		Color3.fromRGB(222, 214, 196),
		M.SmoothPlastic,
		"LampSwitch"
	)
	tube(m, P(0.03, -0.3), P(0.03, -0.5), 0.035, black, M.Rubber, "LampCord")
	rod(m, arm * CFrame.new(0, 0.2, 0.05), 0.09, 0.14, "y", chrome, M.Metal, "LampPost")
	-- the joints: shoulder, elbow, wrist
	local joints = { { 0.27, -0.05 }, { 1.2, -0.38 }, { 1.46, 0.86 } }
	for _, j in joints do
		local c = arm * CFrame.new(0, j[1], -j[2])
		rod(m, c, 0.14, 0.15, "x", black, M.Metal, "LampJoint")
		rod(m, c, 0.07, 0.22, "x", chrome, M.Metal, "LampPin")
		trim(m, c, 0.12, 0, 0, 0.025, 0.11, 0.045, chrome, M.Metal, "LampWingNut")
	end
	for i = 1, 2 do
		local a, b = joints[i], joints[i + 1]
		for _, x in { -0.045, 0.045 } do
			tube(m, P(a[1], a[2], x), P(b[1], b[2], x), 0.04, chrome, M.Metal, "LampArm")
		end
		-- (its spring: behind the lower arm, over the upper one)
		local dy, df = b[1] - a[1], b[2] - a[2]
		local len = math.sqrt(dy * dy + df * df)
		local ny, nf = df / len * 0.065, -dy / len * 0.065
		tube(
			m,
			P(a[1] + dy * 0.1 + ny, a[2] + df * 0.1 + nf),
			P(a[1] + dy * 0.52 + ny, a[2] + df * 0.52 + nf),
			0.055,
			Color3.fromRGB(150, 152, 156),
			M.DiamondPlate,
			"LampSpring"
		)
	end
	-- the head: down from the wrist and out toward the keys
	local wy, wf = joints[3][1], joints[3][2]
	local tilt = math.rad(38)
	local ay, af = -math.cos(tilt), math.sin(tilt)
	local function Q(a: number): Vector3
		return P(wy + ay * a, wf + af * a)
	end
	tube(m, Q(-0.2), Q(-0.12), 0.08, black, M.Metal, "LampGrip")
	tube(m, Q(-0.12), Q(0.12), 0.2, dark(green, 0.2), M.Metal, "LampSocket")
	-- (the bell: ten rings, flaring fast from the socket and flattening to the rim)
	local steps = { 0.24, 0.3, 0.355, 0.4, 0.44, 0.475, 0.505, 0.53, 0.548, 0.56 }
	for i, d in steps do
		local a0 = 0.12 + (i - 1) * 0.042
		tube(m, Q(a0), Q(a0 + 0.045), d, green, M.Metal, if i == 8 then "LampShade" else "LampBell", i == 8)
	end
	tube(m, Q(0.54), Q(0.57), 0.6, chrome, M.Metal, "LampRim")
	tube(m, Q(0.5), Q(0.555), 0.5, Color3.fromRGB(236, 228, 208), M.SmoothPlastic, "LampReflector")
	local bulb = tube(m, Q(0.53), Q(0.578), 0.2, Color3.fromRGB(255, 236, 196), M.Neon, "Bulb")
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Right -- (a tube's +X is the way it runs: out of the shade's mouth)
	light.Range = 9
	light.Brightness = 1
	light.Angle = 75
	light.Color = warm
	light.Shadows = false
	light.Parent = bulb
	return m
end

-- The sell crate's joinery, round the plank walls it has (nothing of the crate itself changes):
-- battens up the outside of its north, south and east walls and a cap along the top of each, an
-- iron band twice round each corner post. Nothing on the west wall: that's the way in's. `cf` is
-- the ground under its middle, `sx` by `sz` outside, its walls `t` thick and `sy` high over a
-- floor `t` thick, its posts `post` square (their middles `inset` in from the corners).
function YardLook.crateTrim(
	parent: Instance,
	cf: CFrame,
	sx: number,
	sy: number,
	sz: number,
	t: number,
	post: number,
	inset: number
): Model?
	if not Looks.prop("sellcrate") then
		return nil
	end
	local m = piece("SellCrateTrim", parent)
	local wood = Color3.fromRGB(92, 70, 46)
	local iron = Color3.fromRGB(52, 50, 48)
	local h = sy - t
	local mid = t + h / 2
	local px, pz = sx / 2 - inset, sz / 2 - inset
	for _, z in { -(sz / 2 + 0.05), sz / 2 + 0.05 } do
		for _, x in { -sx / 4, 0, sx / 4 } do
			local b = trim(m, cf, x, mid, z, 0.46, h - 0.06, 0.1, wood, M.Wood, "Batten")
			if not m.PrimaryPart then
				m.PrimaryPart = b
			end
		end
	end
	-- (a wall's top plank ends 0.075 under `sy`: the planks are laid with a gap between them)
	local cap = sy - 0.025
	for _, z in { -(sz - t) / 2, (sz - t) / 2 } do
		trim(m, cf, 0, cap, z, 2 * px - post, 0.1, t + 0.16, wood, M.Wood, "Cap")
	end
	for _, z in { -sz / 5, sz / 5 } do
		trim(m, cf, sx / 2 + 0.05, mid, z, 0.1, h - 0.06, 0.46, wood, M.Wood, "Batten")
	end
	trim(m, cf, (sx - t) / 2, cap, 0, t + 0.16, 0.1, 2 * pz - post, wood, M.Wood, "Cap")
	local out = post / 2 + 0.02
	for _, cx in { -1, 1 } do
		for _, cz in { -1, 1 } do
			for _, y in { t + 0.7, sy - 0.5 } do
				trim(m, cf, cx * px, y, cz * (pz + out), post + 0.04, 0.2, 0.04, iron, M.Metal, "Band")
				trim(m, cf, cx * (px + out), y, cz * pz, 0.04, 0.2, post + 0.04, iron, M.Metal, "Band")
			end
		end
	end
	return m
end

-- The sell lever's fittings, round the footing, box, arm and conduit it has: bolts in the footing,
-- a cap and a service door on the box, the cheeks and the pin the arm swings between, a hazard
-- plate under it, and the conduit's gland, a stand under its run, its elbow and the drop into the
-- ground (it ended in the air). `cf` is the ground under the box, the arm on its -X face, the
-- conduit off toward +Z.
function YardLook.leverFittings(parent: Instance, cf: CFrame): Model?
	if not Looks.prop("lever") then
		return nil
	end
	local m = piece("LeverFittings", parent)
	local grey = Color3.fromRGB(86, 88, 90)
	local shade = dark(grey, 0.3)
	local cable = Color3.fromRGB(40, 40, 42)
	m.PrimaryPart = trim(m, cf, 0, 3.14, 0, 1.14, 0.08, 0.94, shade, M.Metal, "Cap")
	for _, x in { -0.52, 0.52 } do
		for _, z in { -0.52, 0.52 } do
			rod(m, cf * CFrame.new(x, 0.55, z), 0.16, 0.12, "y", STEEL, M.Metal, "Bolt")
		end
	end
	-- the service door on its south face, over the conduit: the leaf, two hinges, a latch
	trim(m, cf, 0, 2.2, 0.42, 0.76, 1.3, 0.04, pale(grey, 0.12), M.Metal, "Door")
	for _, y in { 1.8, 2.6 } do
		trim(m, cf, 0.4, y, 0.44, 0.08, 0.26, 0.06, shade, M.Metal, "Hinge")
	end
	trim(m, cf, -0.28, 2.2, 0.45, 0.08, 0.3, 0.06, STEEL, M.Metal, "Latch")
	-- the arm's quadrant on the west face
	for _, z in { -0.19, 0.19 } do
		trim(m, cf, -0.63, 2.4, z, 0.3, 0.72, 0.05, shade, M.Metal, "Cheek")
	end
	rod(m, cf * CFrame.new(-0.55, 2.4, 0), 0.2, 0.52, "z", STEEL, M.Metal, "Pin")
	-- the hazard plate under it: yellow, three black bars across it
	trim(m, cf, -0.515, 1.35, 0, 0.03, 0.56, 0.7, Color3.fromRGB(206, 170, 60), M.SmoothPlastic, "Hazard")
	for _, z in { -0.17, 0, 0.17 } do
		make(
			m,
			"HazardBar",
			Vector3.new(0.02, 0.5, 0.09),
			cf * CFrame.new(-0.535, 1.35, z) * CFrame.Angles(math.rad(35), 0, 0),
			Color3.fromRGB(30, 30, 32),
			M.SmoothPlastic,
			false
		)
	end
	-- the conduit: a gland where it leaves the box, a stand under it, an elbow, down into a ground box
	rod(m, cf * CFrame.new(0, 1.2, 0.45), 0.44, 0.1, "z", STEEL, M.Metal, "Gland")
	trim(m, cf, 0, 0.51, 1.8, 0.12, 1.02, 0.12, shade, M.Metal, "Stand")
	trim(m, cf, 0, 1.03, 1.8, 0.42, 0.06, 0.2, shade, M.Metal, "Saddle")
	trim(m, cf, 0, 0.03, 1.8, 0.4, 0.06, 0.4, shade, M.Metal, "StandFoot")
	local ball = make(m, "Elbow", Vector3.new(0.36, 0.36, 0.36), cf * CFrame.new(0, 1.2, 3.1), cable, M.Rubber, false)
	ball.Shape = Enum.PartType.Ball
	rod(m, cf * CFrame.new(0, 0.66, 3.1), 0.3, 1.08, "y", cable, M.Rubber, "Conduit")
	trim(m, cf, 0, 0.1, 3.1, 0.7, 0.2, 0.7, Color3.fromRGB(110, 110, 108), M.Concrete, "GroundBox")
	return m
end

-- A stack of pallets: deck boards across three stringers. `list`: each pallet's frame (its base
-- centre, turned as it lies) and its wood, the lowest first; each `w` (the boards' length, X) by
-- `d` (the stringers', Z) and `h` high. The top one's deck is laid board by board; one under
-- another shows only its edge, so its deck is one board. Between the stringers a pallet is filled
-- (dark, set back from its ends: the gap you see into), so nothing small is lost inside one.
function YardLook.pallets(
	parent: Instance,
	list: { { cf: CFrame, color: Color3 } },
	w: number,
	d: number,
	h: number
): Model?
	if not Looks.prop("yardpallet") then
		return nil
	end
	local m = piece("Pallets", parent)
	local T = 0.1 -- a board's thickness
	for i, p in list do
		local cf, wood = p.cf, p.color
		local str = dark(wood, 0.16)
		-- (the lowest stands on its bottom boards; the rest sit straight on the deck below)
		local foot = if i == 1 then T else 0
		if i == 1 then
			trim(m, cf, 0, T / 2, 0, w, T, d, wood, M.WoodPlanks, "PalletFoot")
		end
		local sh = h - T - foot
		for _, x in { -(w / 2 - 0.17), 0, w / 2 - 0.17 } do
			local s = box(m, cf, x, foot + sh / 2, 0, 0.34, sh, d, str, M.Wood, "Stringer")
			if not m.PrimaryPart then
				m.PrimaryPart = s
			end
		end
		box(m, cf, 0, foot + sh / 2, 0, w - 0.68, sh, d - 1, dark(wood, 0.75), M.Wood, "PalletGap")
		if i == #list then
			local n = 5
			local gap = 0.18
			local bw = (d - (n - 1) * gap) / n
			for k = 0, n - 1 do
				box(m, cf, 0, h - T / 2, -d / 2 + bw / 2 + k * (bw + gap), w, T, bw, wood, M.Wood, "Pallet")
			end
		else
			box(m, cf, 0, h - T / 2, 0, w, T, d, wood, M.WoodPlanks, "Pallet")
		end
	end
	return m
end

-- Old tyres, one lying on the next: `list` is each one's frame (the middle of what it lies on),
-- each `dia` across and `thick` through.
function YardLook.tyres(parent: Instance, list: { CFrame }, dia: number, thick: number): Model?
	if not Looks.prop("tyres") or not has("Tyre") then
		return nil
	end
	local m = piece("Tyres", parent)
	for i, cf in list do
		-- (each turned its own way: no two treads line up)
		local t = mesh("Tyre", m, cf * CFrame.Angles(0, i * 2.4, 0), Vector3.new(dia / 3.2, thick / 1.1, dia / 3.2))
		-- (the generator's rubber came out pale: its texture, darkened to rubber)
		tint(t, Color3.fromRGB(58, 58, 60))
		if t and not m.PrimaryPart then
			m.PrimaryPart = t
		end
	end
	return m
end

-- A roll-off skip's fittings, round the floor and four walls it has: a rail round its top, ribs
-- up its sides and its nose, a rail along the foot of each side, a tail door (its seam, two lock
-- bars with their keepers and handles, hinges), the hook bar at its nose, the rollers at its
-- tail. `cf` is the ground under its middle, `len` along X by `wid`; the walls reach `top`, the
-- door is at +X.
function YardLook.skipFittings(
	parent: Instance,
	cf: CFrame,
	len: number,
	wid: number,
	top: number,
	color: Color3
): Model?
	if not Looks.prop("skip") then
		return nil
	end
	local m = piece("SkipFittings", parent)
	local shade = dark(color, 0.28)
	local hx, hz = len / 2, wid / 2
	local rib = top - 0.78
	for _, z in { -(hz + 0.04), hz + 0.04 } do
		local r = trim(m, cf, 0, top - 0.13, z, len + 0.3, 0.3, 0.34, shade, M.Metal, "TopRail")
		if not m.PrimaryPart then
			m.PrimaryPart = r
		end
		trim(m, cf, 0, 0.25, z + (if z < 0 then -0.06 else 0.06), len + 0.2, 0.5, 0.2, shade, M.Metal, "FootRail")
	end
	for _, x in { -(hx + 0.04), hx + 0.04 } do
		trim(m, cf, x, top - 0.13, 0, 0.34, 0.3, wid - 0.26, shade, M.Metal, "TopRail")
	end
	local n = math.max(3, math.floor(len / 2 + 0.5))
	for i = 1, n do
		local x = -hx + (i - 0.5) * len / n
		for _, z in { -(hz + 0.07), hz + 0.07 } do
			trim(m, cf, x, 0.5 + rib / 2, z, 0.3, rib, 0.14, shade, M.Metal, "Rib")
		end
	end
	-- the nose (-X): two ribs, the hook bar between its lugs
	for _, z in { -hz * 0.55, hz * 0.55 } do
		trim(m, cf, -(hx + 0.07), 0.5 + rib / 2, z, 0.14, rib, 0.3, shade, M.Metal, "Rib")
	end
	for _, z in { -0.42, 0.42 } do
		trim(m, cf, -(hx + 0.3), top * 0.62, z, 0.6, 0.7, 0.12, shade, M.Metal, "HookLug")
	end
	rod(m, cf * CFrame.new(-(hx + 0.42), top * 0.62, 0), 0.22, 0.96, "z", STEEL, M.Metal, "HookBar")
	-- the tail door (+X)
	trim(m, cf, hx + 0.02, 0.5 + rib / 2, 0, 0.04, rib, 0.08, dark(color, 0.5), M.Metal, "DoorSeam")
	for _, z in { -hz * 0.42, hz * 0.42 } do
		rod(m, cf * CFrame.new(hx + 0.12, 0.5 + rib / 2, z), 0.14, rib + 0.3, "y", STEEL, M.Metal, "LockBar")
		for _, y in { 0.9, top - 0.9 } do
			trim(m, cf, hx + 0.1, y, z, 0.2, 0.22, 0.34, shade, M.Metal, "Keeper")
		end
		trim(
			m,
			cf,
			hx + 0.2,
			top * 0.45,
			z + (if z < 0 then 0.32 else -0.32),
			0.08,
			0.12,
			0.7,
			STEEL,
			M.Metal,
			"Handle"
		)
	end
	for _, y in { 1.0, top / 2, top - 1.0 } do
		trim(m, cf, hx + 0.06, y, -(hz - 0.12), 0.16, 0.5, 0.3, shade, M.Metal, "Hinge")
	end
	for _, z in { -hz * 0.7, hz * 0.7 } do
		rod(m, cf * CFrame.new(hx + 0.2, 0.36, z), 0.72, 0.5, "z", IRON, M.Metal, "Roller")
	end
	return m
end

-- A lidded dumpster's fittings, round the body and lids it has: a band round its rim, two ribs
-- across its front and a blank plate, guards up its corners, the lids' hinge bar along the back
-- (`hinge` up), a grip and two ribs on each lid, and (`sleeves`) the fork sleeve down either
-- side. `cf` is the ground under its middle, its front -Z; the body `w` by `d`, from `y0` up to
-- `y1`. `lids`: each lid's top, its middle, turned as `cf` is (and tilted as the lid is), `lw`
-- across by `ld`.
function YardLook.dumpsterFittings(
	parent: Instance,
	cf: CFrame,
	w: number,
	d: number,
	y0: number,
	y1: number,
	color: Color3,
	sleeves: boolean,
	hinge: number,
	lids: { CFrame },
	lw: number,
	ld: number
): Model?
	if not Looks.prop("dumpster") then
		return nil
	end
	local m = piece("DumpsterFittings", parent)
	local shade = dark(color, 0.3)
	local hx, hz = w / 2, d / 2
	local h = y1 - y0
	m.PrimaryPart = trim(m, cf, 0, y1 - 0.13, -(hz + 0.03), w + 0.12, 0.26, 0.06, shade, M.Metal, "Rim")
	trim(m, cf, 0, y1 - 0.13, hz + 0.03, w + 0.12, 0.26, 0.06, shade, M.Metal, "Rim")
	for _, x in { -(hx + 0.03), hx + 0.03 } do
		trim(m, cf, x, y1 - 0.13, 0, 0.06, 0.26, d, shade, M.Metal, "Rim")
		for _, z in { -(hz + 0.03), hz + 0.03 } do
			trim(m, cf, x, y0 + h / 2 - 0.13, z, 0.18, h - 0.26, 0.18, shade, M.Metal, "Guard")
		end
	end
	for _, k in { 0.3, 0.62 } do
		trim(m, cf, 0, y0 + h * k, -(hz + 0.04), w - 0.5, 0.16, 0.08, shade, M.Metal, "Rib")
	end
	trim(
		m,
		cf,
		if sleeves then w * 0.24 else 0,
		y0 + h * 0.46,
		-(hz + 0.02),
		math.min(1.4, w * 0.2),
		0.62,
		0.03,
		pale(color, 0.55),
		M.SmoothPlastic,
		"Plate"
	)
	rod(m, cf * CFrame.new(0, hinge, hz - 0.1), 0.16, w - 0.2, "x", IRON, M.Metal, "HingeBar")
	for _, lid in lids do
		trim(m, lid, 0, 0.05, -(ld / 2 - 0.25), math.min(1.2, lw * 0.4), 0.1, 0.14, IRON, M.Metal, "LidGrip")
		for _, x in { -lw * 0.28, lw * 0.28 } do
			trim(m, lid, x, 0.025, 0.1, 0.16, 0.05, ld - 0.9, IRON, M.SmoothPlastic, "LidRib")
		end
	end
	if sleeves then
		for _, x in { -(hx + 0.17), hx + 0.17 } do
			trim(m, cf, x, y0 + h * 0.56, 0, 0.34, 0.62, d * 0.84, shade, M.Metal, "ForkSleeve")
			trim(m, cf, x, y0 + h * 0.56, -(d * 0.42 + 0.01), 0.24, 0.44, 0.03, BLACK, M.SmoothPlastic, "Slot")
		end
	end
	return m
end

-- A steel drum's fittings, round the cylinder it is: a chime at its foot and its head, two rolling
-- hoops (at `hoops` of its height: a third and two thirds up when nil), and (unless `open`) its
-- lid and two bungs. `cf` is the ground under it; `h` tall, `dia` across.
function YardLook.drumFittings(
	parent: Instance,
	cf: CFrame,
	h: number,
	dia: number,
	color: Color3,
	material: Enum.Material,
	open: boolean?,
	hoops: { number }?
): Model?
	if not Looks.prop("oildrum") then
		return nil
	end
	local m = piece("DrumFittings", parent)
	local shade = dark(color, 0.22)
	m.PrimaryPart = rod(m, cf * CFrame.new(0, 0.05, 0), dia + 0.07, 0.1, "y", shade, material, "Chime")
	rod(m, cf * CFrame.new(0, h - 0.05, 0), dia + 0.07, 0.1, "y", shade, material, "Chime")
	for _, k in hoops or { 0.35, 0.65 } do
		rod(m, cf * CFrame.new(0, h * k, 0), dia + 0.09, 0.11, "y", pale(color, 0.08), material, "Hoop")
	end
	if not open then
		rod(m, cf * CFrame.new(0, h + 0.005, 0), dia - 0.2, 0.03, "y", shade, material, "Lid")
		rod(m, cf * CFrame.new(dia * 0.27, h + 0.04, 0), 0.24, 0.07, "y", STEEL, M.Metal, "Bung")
		rod(m, cf * CFrame.new(-dia * 0.27, h + 0.035, dia * 0.1), 0.14, 0.06, "y", STEEL, M.Metal, "Bung")
	end
	return m
end

-- A road barrier's shoulders and marks, round the foot and the stem it has: the slope from the
-- foot's edge up to the stem on either side, two lifting slots in each side of the foot, the
-- joint down each end. `cf` is the ground under its middle, `len` along X; the foot `fw` wide and
-- `fh` high, the stem `sw` wide, up to `top`.
function YardLook.barrierFittings(
	parent: Instance,
	cf: CFrame,
	len: number,
	fw: number,
	fh: number,
	sw: number,
	top: number,
	color: Color3
): Model?
	if not Looks.prop("barrier") then
		return nil
	end
	local m = piece("BarrierFittings", parent)
	local run = (fw - sw) / 2
	local rise = math.min(top - fh - 0.4, run * 1.5)
	for _, side in { -1, 1 } do
		-- (a wedge is high at its +Z: turned so that's the stem's side)
		local w = wedge(
			m,
			cf
				* CFrame.new(0, fh + rise / 2, side * (sw / 2 + run / 2))
				* CFrame.Angles(0, if side > 0 then math.pi else 0, 0),
			Vector3.new(len, rise, run),
			color,
			M.Concrete,
			"Shoulder"
		)
		if not m.PrimaryPart then
			m.PrimaryPart = w
		end
		for _, x in { -len * 0.27, len * 0.27 } do
			trim(m, cf, x, 0.2, side * (fw / 2 + 0.005), 0.9, 0.34, 0.03, dark(color, 0.6), M.Concrete, "Slot")
		end
	end
	for _, x in { -(len / 2 + 0.005), len / 2 + 0.005 } do
		trim(m, cf, x, fh + (top - fh) / 2, 0, 0.03, top - fh - 0.3, 0.26, dark(color, 0.6), M.Concrete, "Slot")
	end
	return m
end

-- What marks a cardboard box as one: the tape along its lid and down either end, the seam under
-- it, a blank label on its front (+Z). `boxes`: each one's frame (its base centre) and size.
function YardLook.cartons(parent: Instance, boxes: { { cf: CFrame, size: Vector3 } }): Model?
	if not Looks.prop("dockload") then
		return nil
	end
	local m = piece("CartonMarks", parent)
	local tape = Color3.fromRGB(196, 178, 138)
	for _, b in boxes do
		local cf, s = b.cf, b.size
		local t = trim(m, cf, 0, s.Y + 0.006, 0, s.X + 0.02, 0.012, 0.3, tape, M.SmoothPlastic, "Tape")
		if not m.PrimaryPart then
			m.PrimaryPart = t
		end
		for _, x in { -(s.X / 2 + 0.006), s.X / 2 + 0.006 } do
			trim(m, cf, x, s.Y - 0.2, 0, 0.012, 0.4, 0.3, tape, M.SmoothPlastic, "Tape")
		end
		trim(m, cf, 0, s.Y + 0.014, 0, s.X - 0.04, 0.006, 0.03, dark(tape, 0.55), M.SmoothPlastic, "Seam")
		trim(
			m,
			cf,
			s.X * 0.18,
			s.Y * 0.55,
			s.Z / 2 + 0.006,
			0.6,
			0.4,
			0.012,
			Color3.fromRGB(214, 208, 192),
			M.SmoothPlastic,
			"Label"
		)
	end
	return m
end

-- A crate under a tied-down tarpaulin (2.8 by 2.4, 1.5 high): `cf` is what it stands on.
function YardLook.tarp(parent: Instance, cf: CFrame): Model?
	if not Looks.prop("tarp") or not has("TarpedCrate") then
		return nil
	end
	local m = piece("Tarp", parent)
	m.PrimaryPart = mesh("TarpedCrate", m, cf)
	return m
end

-- A shipping container's fittings, round the body, posts, rails, ribs and doors it has: a casting
-- on each of its eight corners, two narrow ribs in each flat between the wide ones down both
-- sides, three across its blind end, and on the doors a head and a sill, hinges down each leaf's
-- outer edge, a handle on each locking bar and the keepers its ends turn into. `cf` is the ground
-- under its middle, `wid` (X) by `len` (Z) and `h` high, the doors at -Z; `wide`: the wide ribs'
-- middles along it (from its middle), each `rw` wide. `bars`: each locking bar's x.
function YardLook.containerFittings(
	parent: Instance,
	cf: CFrame,
	wid: number,
	len: number,
	h: number,
	color: Color3,
	edge: Color3,
	wide: { number },
	rw: number,
	bars: { number }
): Model?
	if not Looks.prop("container") then
		return nil
	end
	local m = piece("ContainerFittings", parent)
	local hx, hz = wid / 2, len / 2
	local cast = dark(edge, 0.25)
	for _, x in { -(hx - 0.3), hx - 0.3 } do
		for _, z in { -(hz - 0.3), hz - 0.3 } do
			for _, y in { 0.3, h - 0.3 } do
				local c = trim(m, cf, x, y, z, 0.72, 0.62, 0.72, cast, M.Metal, "Casting")
				if not m.PrimaryPart then
					m.PrimaryPart = c
				end
			end
		end
	end
	-- (the flats: between one wide rib and the next, and from the last to each end's post)
	local edges = { -(hz - 0.6) }
	for _, z in wide do
		table.insert(edges, z - rw / 2)
		table.insert(edges, z + rw / 2)
	end
	table.insert(edges, hz - 0.6)
	for i = 1, #edges - 1, 2 do
		local a, b = edges[i], edges[i + 1]
		for _, k in { 1 / 3, 2 / 3 } do
			for _, x in { -(hx - 0.14), hx - 0.14 } do
				trim(m, cf, x, h / 2, a + (b - a) * k, 0.14, h - 1.2, 0.5, dark(color, 0.18), M.CorrodedMetal, "Rib")
			end
		end
	end
	for _, x in { -hx * 0.5, 0, hx * 0.5 } do
		trim(m, cf, x, h / 2, hz - 0.14, 0.9, h - 1.2, 0.14, dark(color, 0.18), M.CorrodedMetal, "Rib")
	end
	-- the doors (the posts' faces are at -hz, the leaves' 0.1 behind them, the bars just proud)
	trim(m, cf, 0, h - 0.3, -hz + 0.08, wid - 1.2, 0.6, 0.2, edge, M.Metal, "DoorHead")
	trim(m, cf, 0, 0.3, -hz + 0.08, wid - 1.2, 0.6, 0.2, edge, M.Metal, "DoorSill")
	for _, x in { -(hx - 0.62), hx - 0.62 } do
		for _, k in { 0.2, 0.5, 0.8 } do
			trim(m, cf, x, h * k, -hz + 0.04, 0.34, 0.5, 0.16, cast, M.Metal, "Hinge")
		end
	end
	for _, x in bars do
		for _, y in { 0.72, h - 0.72 } do
			trim(m, cf, x, y, -hz + 0.01, 0.4, 0.26, 0.22, cast, M.Metal, "Keeper")
		end
		trim(
			m,
			cf,
			x + (if x < 0 then 0.32 else -0.32),
			h * 0.42,
			-hz - 0.12,
			0.72,
			0.12,
			0.08,
			STEEL,
			M.Metal,
			"Handle"
		)
	end
	return m
end

return YardLook
