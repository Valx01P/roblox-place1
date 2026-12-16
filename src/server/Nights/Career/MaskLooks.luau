-- ModuleScript → Server.Nights.Career.MaskLooks
-- What the monster mask looks like (shared Nights/Career's MONSTER_MASK; server Career/Mask wears
-- it on a face; docs/CAREER.md). Built here from plain shaped parts, nothing uploaded: one Model,
-- every part welded to its invisible "Mount", which Career/Mask welds to the wearer's head (or
-- anchors: the still copy the hotbar, the store and a dropped one show).
--   The look is this game's own: a horned thing's face carved in wood and lacquered red. A domed
--   face plate wider than the head it's on (so it reads as a mask, not a face), a heavy scowling
--   brow, two slanted sockets with an ember deep in each, a blunt snout, a wide dark mouth with
--   blunt teeth and two tusks, two ringed bone horns swept up and out, ochre paint on the crest
--   and the cheeks, and a leather strap round the back of the head with a brass buckle. Red,
--   so it reads against whatever's under it: players wear their own avatars here (server/
--   PlayerBody finds no template for Config.PlayerBody in this game), pale faces and white head
--   pieces among them. Everything round is an ellipsoid (a box wearing a sphere mesh, as
--   LootLooks' Kit.egg) or a cylinder.
--   The frame it's built in is the wearer's head: the origin at its middle, X to the wearer's
--   right, Y up, -Z out in front of the face. The builder works in the mask's own units (a head
--   1.2 studs tall, its face at Z -0.6) and every part comes out `scale` times that, with the
--   face plate laid on the front of the head it's for (`fit`).
--   The horns stand HORN_TOP over the top of the head at the most: under a rotor pack's blades
--   (server Career/PackLooks: its hub's that far up and more).
-- MaskLooks.build(fit?) -> Model, its Mount · MaskLooks.fitOf(character) -> fit?, the head.

local MaskLooks = {}

export type Fit = {
	scale: number, -- the mask's size on this head (1: a head 1.2 studs tall)
	front: number, -- studs from the head's middle to its face
	width: number, -- the head's (X), for the strap
	depth: number, -- (Z)
}

MaskLooks.NAMES = { Mount = "Mount", Ember = "Ember" }

local PLAIN: Fit = { scale = 1, front = 0.6, width = 1.2, depth = 1.2 }
local HEAD = 1.2 -- studs: the head the builder's units are a mask for
local FACE = -0.6 -- ...and where its face is (Z)
local HORN_TOP = 0.42 -- of the builder's units over the top of that head: the horns' tips
-- A face covering on the head (fitOf): a hat or a mask whose box reaches COVER_LOW of the head's
-- height below its middle and COVER_OUT studs out past its face. The mask sits that far out in
-- front of the head's own face, PROUD of the builder's units at the most.
local COVER_LOW = 0.25
local COVER_OUT = 0.15
local PROUD = 0.32

local SMOOTH = Enum.Material.SmoothPlastic
local LEATHER = Enum.Material.Fabric
local METAL = Enum.Material.Metal
local NEON = Enum.Material.Neon
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball

local LACQUER = Color3.fromRGB(168, 36, 32) -- the face: carved wood under red lacquer
local LACQUER_LIT = Color3.fromRGB(182, 46, 36) -- the cheeks and the chin, a shade up
local SHADE = Color3.fromRGB(110, 22, 26) -- the brow, the snout, the lips: the same red, darker
local EDGE = Color3.fromRGB(50, 14, 16) -- the plate's rim, seen from in front as its outline
local HOLLOW = Color3.fromRGB(18, 12, 12) -- the sockets, the mouth, the nostrils
local TOOTH = Color3.fromRGB(246, 240, 222)
local PAINT = Color3.fromRGB(228, 174, 62) -- ochre: the crest and the strokes on the cheeks
local EMBER = Color3.fromRGB(255, 186, 70)
local RING = Color3.fromRGB(58, 38, 30)
local STRAP = Color3.fromRGB(62, 43, 32)
local BRASS = Color3.fromRGB(192, 152, 74)
-- A horn, root to tip: old bone, paler as it thins.
local HORN_COLORS = {
	Color3.fromRGB(146, 124, 94),
	Color3.fromRGB(170, 150, 118),
	Color3.fromRGB(196, 180, 148),
	Color3.fromRGB(220, 208, 180),
}

local V = Vector3.new

-- The face plate: two ellipsoids run together, a wide brow and a narrower jaw under it (each its
-- middle `c` and its half-sizes `r`, the builder's units). What's on the face sits on whichever
-- stands further out there.
local PLATES = {
	{ name = "Brow", c = V(0, 0.1, -0.56), r = V(0.7, 0.66, 0.3) },
	{ name = "Jaw", c = V(0, -0.3, -0.56), r = V(0.52, 0.48, 0.29) },
}

-- A horn's spine on the wearer's right (mirrored for the left), root to tip, and how thick the
-- length that starts at each point is.
local HORN: { { at: Vector3, dia: number } } = {
	{ at = V(0.4, 0.5, -0.68), dia = 0.21 },
	{ at = V(0.6, 0.64, -0.67), dia = 0.17 },
	{ at = V(0.77, 0.77, -0.62), dia = 0.13 },
	{ at = V(0.88, 0.9, -0.53), dia = 0.095 },
	{ at = V(0.91, HEAD / 2 + HORN_TOP, -0.4), dia = 0.05 },
}

-- The builder ----------------------------------------------------------------------------------------

type Kit = {
	model: Model,
	mount: BasePart,
	-- a part `name`, `size`, at `cf` in the head's frame (the builder's units), welded to the Mount.
	-- `shape`: a Part's, or "Egg": an ellipsoid of that size
	part: (
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: (Enum.PartType | string)?
	) -> BasePart,
}

local function kit(fit: Fit?): Kit
	local real = fit or PLAIN
	local s = real.scale
	local model = Instance.new("Model")
	model.Name = "MonsterMask"
	local function raw(
		n: string,
		size: Vector3,
		color: Color3,
		material: Enum.Material,
		shape: (Enum.PartType | string)?
	): Part
		local p = Instance.new("Part")
		if shape == "Egg" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		elseif shape and typeof(shape) ~= "string" then
			p.Shape = shape
		end
		p.Name = n
		p.Size = size
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		-- (no shadow: a headlamp's beam starts at the brow, in among these)
		p.CastShadow = false
		return p
	end
	local mount = raw(MaskLooks.NAMES.Mount, V(0.2, 0.2, 0.2), LACQUER, SMOOTH)
	mount.Transparency = 1
	mount.Parent = model
	model.PrimaryPart = mount
	return {
		model = model,
		mount = mount,
		part = function(n, size, at, color, material, shape)
			-- (the builder's units to this head's studs: `s` times as big, its face on this face)
			local u = at.Position
			local cf = CFrame.new(u.X * s, u.Y * s, (u.Z - FACE) * s - real.front) * at.Rotation
			local p = raw(n, size * s, color, material, shape)
			p.CFrame = mount.CFrame * cf
			local w = Instance.new("Weld")
			-- (AccessoryWeld: what Survivors.ripApart spares, so the mask stays on a head in one piece)
			w.Name = "AccessoryWeld"
			w.Part0 = mount
			w.Part1 = p
			w.C0 = cf
			w.Parent = p
			p.Parent = model
			return p
		end,
	}
end

-- A frame centred on `c` with its X along `d` (a cylinder's axis).
local function along(c: Vector3, d: Vector3): CFrame
	local x = d.Unit
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.zAxis
	local z = x:Cross(ref).Unit
	return CFrame.fromMatrix(c, x, z:Cross(x), z)
end

-- The plate's face over (x, y): a frame there, `lift` off it along its normal, its -Z out of the
-- face and its X level, then turned `roll` degrees about that normal (more than 0: its +X end,
-- the wearer's right, comes up).
local function on(x: number, y: number, lift: number?, roll: number?): CFrame
	local p, n = V(x, y, 0), V(0, 0, -1)
	for _, plate in PLATES do
		local c, r = plate.c, plate.r
		local dx, dy = (x - c.X) / r.X, (y - c.Y) / r.Y
		local k = math.sqrt(math.max(0.03, 1 - dx * dx - dy * dy))
		local z = c.Z - r.Z * k
		if z < p.Z then
			p = V(x, y, z)
			n = V(dx / r.X, dy / r.Y, -k / r.Z).Unit
		end
	end
	local at = p + n * (lift or 0)
	return CFrame.lookAt(at, at + n) * CFrame.Angles(0, 0, math.rad(roll or 0))
end

-- The mask ---------------------------------------------------------------------------------------------

local function face(k: Kit)
	-- The plate, and a darker one a little bigger behind each half of it: its rim, the outline
	-- seen from in front.
	for _, plate in PLATES do
		k.part(plate.name, plate.r * 2, CFrame.new(plate.c), LACQUER, SMOOTH, "Egg")
		k.part(
			plate.name .. "Rim",
			V(plate.r.X * 2 + 0.09, plate.r.Y * 2 + 0.09, 0.4),
			CFrame.new(plate.c + V(0, 0, 0.05)),
			EDGE,
			SMOOTH,
			"Egg"
		)
	end
	-- The crest: a raised ridge up the forehead between the horns, painted.
	k.part("Crest", V(0.15, 0.46, 0.12), on(0, 0.5, 0.01), PAINT, SMOOTH, "Egg")
	-- The bridge of the nose and the snout under it, its two nostrils.
	k.part("Bridge", V(0.17, 0.4, 0.2), on(0, 0.05, 0.03), LACQUER_LIT, SMOOTH, "Egg")
	k.part("Snout", V(0.34, 0.22, 0.26), on(0, -0.15, 0.05), SHADE, SMOOTH, "Egg")
	for _, sd in { -1, 1 } do
		k.part("Nostril", V(0.075, 0.06, 0.06), on(sd * 0.075, -0.17, 0.165), HOLLOW, SMOOTH, "Egg")
	end
	for _, sd in { -1, 1 } do
		local side = if sd < 0 then "Left" else "Right"
		-- The brow: a heavy ridge over each socket, its inner end pulled down. A scowl.
		k.part("Brow" .. side, V(0.52, 0.17, 0.22), on(sd * 0.28, 0.25, 0.035, sd * 21), SHADE, SMOOTH, "Egg")
		-- The socket under it, slanted the same way, and the ember deep in it.
		k.part("Socket" .. side, V(0.32, 0.17, 0.1), on(sd * 0.27, 0.1, 0.0, sd * 15), HOLLOW, SMOOTH, "Egg")
		k.part(MaskLooks.NAMES.Ember, V(0.075, 0.075, 0.075), on(sd * 0.265, 0.095, 0.035), EMBER, NEON, BALL)
		-- The cheekbone, and two strokes of paint under it.
		k.part("Cheek" .. side, V(0.36, 0.18, 0.15), on(sd * 0.4, -0.08, 0.012, sd * 20), LACQUER_LIT, SMOOTH, "Egg")
		k.part("Stroke" .. side, V(0.2, 0.055, 0.04), on(sd * 0.46, -0.235, 0.008, sd * 34), PAINT, SMOOTH, "Egg")
		k.part("Stroke" .. side, V(0.16, 0.05, 0.04), on(sd * 0.41, -0.325, 0.008, sd * 34), PAINT, SMOOTH, "Egg")
	end
end

local function mouth(k: Kit)
	k.part("Mouth", V(0.66, 0.24, 0.12), on(0, -0.43, 0.0), HOLLOW, SMOOTH, "Egg")
	k.part("LipTop", V(0.72, 0.1, 0.15), on(0, -0.315, 0.03), SHADE, SMOOTH, "Egg")
	k.part("LipUnder", V(0.62, 0.11, 0.15), on(0, -0.555, 0.03), SHADE, SMOOTH, "Egg")
	k.part("Chin", V(0.4, 0.17, 0.16), on(0, -0.65, 0.02), LACQUER_LIT, SMOOTH, "Egg")
	-- Teeth: three blunt ones and a longer fang each side from the top lip, and a tusk up from
	-- each corner of the lower one, tipped a little out.
	for i = -1, 1 do
		k.part("Tooth", V(0.08, 0.11, 0.07), on(i * 0.095, -0.375, 0.05), TOOTH, SMOOTH, "Egg")
	end
	for _, sd in { -1, 1 } do
		k.part("Fang", V(0.09, 0.19, 0.08), on(sd * 0.2, -0.4, 0.055, sd * 5), TOOTH, SMOOTH, "Egg")
		k.part("Tusk", V(0.105, 0.27, 0.1), on(sd * 0.3, -0.46, 0.075, -sd * 13), TOOTH, SMOOTH, "Egg")
	end
end

-- A horn: lengths of round horn, each thinner than the last, a ball in every bend, a dark band
-- round the start of each length and a collar at its root, and a point for its tip.
local function horn(k: Kit, sd: number)
	local function pt(i: number): Vector3
		local a = HORN[i].at
		return V(a.X * sd, a.Y, a.Z)
	end
	local n = #HORN
	for i = 1, n - 2 do
		local a, b = pt(i), pt(i + 1)
		local d = HORN[i].dia
		local dir = (b - a).Unit
		local color = HORN_COLORS[math.min(i, #HORN_COLORS)]
		k.part("Horn", V((b - a).Magnitude, d, d), along((a + b) / 2, dir), color, SMOOTH, CYL)
		k.part("HornBend", V(d, d, d), CFrame.new(b), color, SMOOTH, BALL)
		local band = if i == 1 then 0.07 else 0.04
		k.part(
			"HornBand",
			V(band, d + 0.04, d + 0.04),
			along(a + dir * (if i == 1 then 0.02 else 0.05), dir),
			RING,
			SMOOTH,
			CYL
		)
	end
	-- The tip: a long ellipsoid from the last bend, half of it in the horn.
	local a, b = pt(n - 1), pt(n)
	local d = HORN[n - 1].dia
	k.part("HornTip", V((b - a).Magnitude * 2, d, d), along(a, b - a), TOOTH, SMOOTH, "Egg")
end

-- The strap: round the sides and the back of the head, below a headlamp's band, and its buckle.
local function strap(k: Kit, fit: Fit)
	local s = fit.scale
	local hw = fit.width / s / 2
	local back = FACE + (fit.depth / 2 + fit.front) / s -- (the back of this head, in the builder's units)
	local y = -0.08
	local mid = (FACE + back) / 2
	for _, sd in { -1, 1 } do
		k.part("Strap", V(0.05, 0.13, back - FACE + 0.06), CFrame.new(sd * (hw + 0.02), y, mid), STRAP, LEATHER)
	end
	k.part("StrapBack", V(hw * 2 + 0.09, 0.13, 0.05), CFrame.new(0, y, back + 0.02), STRAP, LEATHER)
	k.part("Buckle", V(0.17, 0.17, 0.04), CFrame.new(0, y, back + 0.05), BRASS, METAL)
	k.part("BuckleBar", V(0.03, 0.11, 0.05), CFrame.new(0, y, back + 0.06), RING, METAL)
end

-- Contract -------------------------------------------------------------------------------------------

-- The head `character` has, for the mask: what `fit` it wants, and the head. Nil with no head.
function MaskLooks.fitOf(character: Model): (Fit?, BasePart?)
	local head = character:FindFirstChild("Head") :: BasePart?
	if not head or not head:IsA("BasePart") then
		return nil, nil
	end
	-- (R6's head part is wider than the head looks.)
	local hs = V(math.min(head.Size.X, 1.4), head.Size.Y, math.min(head.Size.Z, 1.4))
	local fit: Fit = {
		scale = math.clamp(hs.Y / HEAD, 0.75, 1.5),
		front = hs.Z / 2,
		width = hs.X,
		depth = hs.Z,
	}
	-- A face that isn't the head's own: a hat or a mask on the head that reaches down over the
	-- face and stands out in front of it. (Players wear their own avatars, and some have one: a
	-- head piece with a face of its own, a muzzle's length further out than the Head part inside
	-- it. The avatar this was fitted on does.) The mask goes on in front of that: as far out as
	-- the thing's box, PROUD at the most (a brim is further out than the face under it).
	for _, a in character:GetChildren() do
		if not a:IsA("Accessory") or a.AccessoryType == Enum.AccessoryType.Hair then
			continue
		end
		-- (on the head: its attachment is one of the head's own, by name, as Roblox hangs it)
		local handle = a:FindFirstChild("Handle")
		local hook = handle and handle:FindFirstChildOfClass("Attachment")
		if not handle or not handle:IsA("BasePart") or not hook or not head:FindFirstChild(hook.Name) then
			continue
		end
		local rel = head.CFrame:ToObjectSpace(handle.CFrame)
		local half = handle.Size / 2
		local low, out = math.huge, -math.huge
		for _, sx in { -1, 1 } do
			for _, sy in { -1, 1 } do
				for _, sz in { -1, 1 } do
					local c = rel * V(sx * half.X, sy * half.Y, sz * half.Z)
					low = math.min(low, c.Y)
					out = math.max(out, -c.Z)
				end
			end
		end
		if low < -hs.Y * COVER_LOW and out > hs.Z / 2 + COVER_OUT then
			fit.front = math.max(fit.front, math.min(out, hs.Z / 2 + PROUD * fit.scale))
		end
	end
	return fit, head
end

-- The mask for a head of `fit` (none: a plain one), at the origin: the Model (unparented) and its
-- Mount.
function MaskLooks.build(fit: Fit?): (Model, BasePart)
	local k = kit(fit)
	face(k)
	mouth(k)
	horn(k, -1)
	horn(k, 1)
	strap(k, fit or PLAIN)
	return k.model, k.mount
end

return MaskLooks
