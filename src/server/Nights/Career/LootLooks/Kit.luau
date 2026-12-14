-- ModuleScript → Server.Nights.Career.LootLooks.Kit
-- What the loot builds are put together with (Career/LootLooks): parts placed about a model's base
-- centre (the origin, front -Z), anchored, the way Career/Loot's own builds are.

local Kit = {}

local V = Vector3.new
local SMOOTH = Enum.Material.SmoothPlastic

-- sh = "Cyl" | "Ball", r = degrees, t = transparency, rf = reflectance.
export type O = { sh: string?, r: Vector3?, t: number?, rf: number? }

-- A box: size, centre (the item's base centre is the origin, front -Z), colour, material, extras.
function Kit.box(
	m: Model,
	sx: number,
	sy: number,
	sz: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	mat: Enum.Material?,
	o: O?
): Part
	local q = Instance.new("Part")
	q.Name = "Part"
	q.Size = V(sx, sy, sz)
	if o and o.sh == "Cyl" then
		q.Shape = Enum.PartType.Cylinder
	elseif o and o.sh == "Ball" then
		q.Shape = Enum.PartType.Ball
	end
	local r = if o and o.r then o.r else Vector3.zero
	q.CFrame = CFrame.new(px, py, pz) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
	q.Color = c
	q.Material = mat or SMOOTH
	q.Transparency = if o and o.t then o.t else 0
	q.Reflectance = if o and o.rf then o.rf else 0
	q.TopSurface = Enum.SurfaceType.Smooth
	q.BottomSurface = Enum.SurfaceType.Smooth
	q.CastShadow = q.Size.Magnitude > 0.6
	q.Anchored = true
	q.Parent = m
	return q
end

-- An upright cylinder (height h, diameter d).
function Kit.ycyl(
	m: Model,
	h: number,
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	return Kit.box(m, h, d, d, px, py, pz, c, mat, { sh = "Cyl", r = V(0, 0, 90), rf = rf })
end

-- A cylinder lying along Z (a disc facing the front), length l, diameter d.
function Kit.zcyl(
	m: Model,
	l: number,
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	return Kit.box(m, l, d, d, px, py, pz, c, mat, { sh = "Cyl", r = V(0, 90, 0), rf = rf })
end

function Kit.ball(
	m: Model,
	d: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	return Kit.box(m, d, d, d, px, py, pz, c, mat, { sh = "Ball", rf = rf })
end

-- A round rod from a to b, d thick (a spout, a handle, a cable).
function Kit.rod(m: Model, a: Vector3, b: Vector3, d: number, c: Color3, mat: Enum.Material?, rf: number?): Part
	local p = Kit.box(m, (b - a).Magnitude, d, d, 0, 0, 0, c, mat, { sh = "Cyl", rf = rf })
	local mid = (a + b) / 2
	local dir = (b - a).Unit
	-- (a cylinder's length runs along its own X)
	p.CFrame = if math.abs(dir.Y) > 0.999
		then CFrame.new(mid) * CFrame.Angles(0, 0, math.rad(90))
		else CFrame.lookAt(mid, b) * CFrame.Angles(0, math.rad(90), 0)
	return p
end

-- An ellipsoid (a pot's belly, a dome): a box of that size wearing a sphere mesh.
function Kit.egg(
	m: Model,
	sx: number,
	sy: number,
	sz: number,
	px: number,
	py: number,
	pz: number,
	c: Color3,
	mat: Enum.Material?,
	rf: number?
): Part
	local p = Kit.box(m, sx, sy, sz, px, py, pz, c, mat, { rf = rf })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

return Kit
