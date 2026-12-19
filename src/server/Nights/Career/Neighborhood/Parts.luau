-- ModuleScript → Server.Nights.Career.Neighborhood.Parts
-- Part helpers and the palette for the rural neighborhood. Everything is anchored; "deco" parts
-- never collide, never block raycasts or touches and cast no shadow (trim, curtains, lines).
-- Creator Store props come from ServerStorage.CreatorStore (assets/CreatorStore.rbxm), stripped
-- of anything that could run or talk. `Parts.fit` takes the heist models the lead stocks under
-- CreatorStore.Career (docs/CAREER.md, "Creator Store models"); every caller keeps a primitive
-- build for when the model isn't there. `Parts.standClear` moves a planted bush out of whatever
-- it was planted into (a wall, a window, a porch, a step): the houses' and the landmarks' yards.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Parts = {}

local M = Enum.Material
Parts.M = M

Parts.C = {
	Asphalt = Color3.fromRGB(58, 58, 60),
	Yellow = Color3.fromRGB(196, 160, 62),
	White = Color3.fromRGB(210, 208, 198),
	Trim = Color3.fromRGB(214, 210, 198),
	Concrete = Color3.fromRGB(128, 126, 120),
	Foundation = Color3.fromRGB(104, 100, 94),
	Pole = Color3.fromRGB(92, 90, 86),
	Lamp = Color3.fromRGB(70, 70, 72),
	Sodium = Color3.fromRGB(255, 196, 128),
	Bulb = Color3.fromRGB(255, 214, 168),
	Warm = Color3.fromRGB(255, 212, 166),
	Wood = Color3.fromRGB(118, 86, 58),
	DarkWood = Color3.fromRGB(84, 60, 42),
	PaleWood = Color3.fromRGB(168, 136, 98),
	Floor = Color3.fromRGB(128, 94, 64),
	Tile = Color3.fromRGB(176, 172, 162),
	Cabinet = Color3.fromRGB(196, 190, 176),
	Counter = Color3.fromRGB(150, 146, 140),
	Appliance = Color3.fromRGB(214, 212, 204),
	Steel = Color3.fromRGB(150, 152, 154),
	Black = Color3.fromRGB(40, 40, 42),
	Porcelain = Color3.fromRGB(220, 220, 214),
	Mattress = Color3.fromRGB(206, 202, 190),
	Glass = Color3.fromRGB(150, 168, 178),
	Roof = Color3.fromRGB(66, 62, 64),
	RoofRed = Color3.fromRGB(96, 58, 50),
	Fence = Color3.fromRGB(132, 116, 94),
	Mailbox = Color3.fromRGB(70, 74, 78),
	Hay = Color3.fromRGB(176, 150, 92),
	-- (phase 2: the town's new buildings)
	Iron = Color3.fromRGB(38, 38, 40),
	Hedge = Color3.fromRGB(60, 80, 50),
	BrickWall = Color3.fromRGB(124, 72, 58),
	Cap = Color3.fromRGB(170, 164, 152),
	Chainlink = Color3.fromRGB(146, 148, 146),
	Safe = Color3.fromRGB(64, 68, 72),
	Felt = Color3.fromRGB(42, 94, 66),
	Cardboard = Color3.fromRGB(162, 130, 90),
	Plywood = Color3.fromRGB(170, 144, 106),
	Flood = Color3.fromRGB(255, 240, 222),
	Deck = Color3.fromRGB(138, 112, 86),
}
local C = Parts.C

-- A solid, anchored part. `props` may override anything (Name, Shape, CanCollide...).
function Parts.part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- Decorative only: no collisions, raycasts, touches or shadows.
function Parts.deco(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Parts.part(parent, size, cf, color, material, props)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- WedgePart: the slope rises toward local +Z (high edge at +Z, low at -Z).
function Parts.wedge(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or M.SmoothPlastic
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- An upright cylinder (axis = world Y) standing on `base` (its bottom centre).
function Parts.post(
	parent: Instance,
	base: Vector3,
	height: number,
	d: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Parts.part(
		parent,
		Vector3.new(height, d, d),
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A flat disc lying on a horizontal surface: centre `at`, diameter d, thickness t.
function Parts.disc(
	parent: Instance,
	at: Vector3,
	d: number,
	t: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local p = Parts.part(
		parent,
		Vector3.new(t, d, d),
		CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material,
		props
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A square beam from a to b (w wide, h tall).
function Parts.beam(
	parent: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material?,
	props: { [string]: any }?
): Part
	local len = (b - a).Magnitude
	return Parts.part(parent, Vector3.new(w, h, len), CFrame.lookAt((a + b) / 2, b), color, material, props)
end

function Parts.model(name: string, parent: Instance): Model
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function Parts.folder(name: string, parent: Instance): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Street furniture a car knocks down (Career/Ram): `m` holds the whole prop, built and standing
-- where it stays. `kind`: "Lamp" | "Mailbox" | "Sign" | "Bin" | "Bench" (what it costs the car,
-- how it sounds), or "Barrel" | "Crate": a drum or a crate that's loose as a bin is (Ram's LOOSE_CLUTTER,
-- 2026-12-14; with it off these two are scenery to Ram, as they were). (Attr `Prop`, never `Kind`: that's a door's, to Search and Demolish.) What of it
-- collides is CarSolid: a car meets it however thin it is (FreeCar drives through small clutter,
-- and a post it drove through would never be knocked down).
Parts.PROP_TAG = "CareerBreakProp"
function Parts.breakable(m: Model?, kind: string): Model?
	if m then
		m:SetAttribute("Prop", kind)
		CollectionService:AddTag(m, Parts.PROP_TAG)
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.CanCollide then
				d:SetAttribute("CarSolid", true)
			end
		end
	end
	return m
end

-- Creator Store props (from Night4/Kit) ------------------------------------------------------------

local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
		then
			d:Destroy()
		end
	end
end
Parts.strip = strip

function Parts.template(path: string): Instance?
	local node: Instance? = ServerStorage:FindFirstChild("CreatorStore")
	for seg in string.gmatch(path, "[^/]+") do
		node = node and node:FindFirstChild(seg)
	end
	return node
end

-- Clones a Creator Store model, strips it, anchors it and sets its base centre down on `cf`
-- (front = -Z). `height` scales it to that many studs tall. Nil without the template.
function Parts.store(path: string, parent: Instance, cf: CFrame, height: number?): Model?
	local tpl = Parts.template(path)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	strip(m)
	local any = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			any = true
		end
	end
	if not any then
		m:Destroy()
		return nil
	end
	if height then
		local _, size = m:GetBoundingBox()
		if size.Y > 0.1 then
			m:ScaleTo(m:GetScale() * height / size.Y)
		end
	end
	local box, size = m:GetBoundingBox()
	local pivot = m:GetPivot()
	local base = pivot:ToObjectSpace(box * CFrame.new(0, -size.Y / 2, 0))
	m:PivotTo(cf * CFrame.new(-base.Position))
	m.Parent = parent
	return m
end

-- THE SWITCH (2026-12-18, the owner: "also i see a fridge in some home positioned very oddly",
-- then "yeah man, all these fridge positions are cooked in all the houses"). The stocked fridge's
-- doors are on its own -X side, not its -Z, so every kitchen stood it a quarter turn off: its
-- doors along the wall, its blank side to the room. `FIT_TURN` is the turn (about Y, radians)
-- that brings a stocked model's own front round to -Z, the front every piece is placed by.
-- false: every model is set down as it was stocked, as before.
local FIT_FACES_FRONT = true
local FIT_TURN: { [string]: number } = {
	Fridge = -math.pi / 2,
}

-- A heist model from ServerStorage.CreatorStore.Career (`name`: Safe, SecurityCamera, Sofa...),
-- stripped and anchored, scaled uniformly to fit inside `box` (x wide, y tall, z deep) and set
-- down with its base centre on `cf` (front = -Z). Nil without the template: callers then build
-- their own primitive version.
function Parts.fit(name: string, parent: Instance, cf: CFrame, box: Vector3): Model?
	local tpl = Parts.template("Career/" .. name)
	if not tpl or not tpl:IsA("Model") then
		return nil
	end
	local m = tpl:Clone()
	strip(m)
	local any = false
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			any = true
		end
	end
	if not any then
		m:Destroy()
		return nil
	end
	-- A model whose own front is not its -Z is turned to face the piece's front; for a quarter
	-- turn its wide and deep sides trade places, so it is measured against the box turned too.
	local turn = if FIT_FACES_FRONT then FIT_TURN[name] else nil
	local room = if turn then Vector3.new(box.Z, box.Y, box.X) else box
	local _, size = m:GetBoundingBox()
	local k =
		math.min(room.X / math.max(size.X, 0.05), room.Y / math.max(size.Y, 0.05), room.Z / math.max(size.Z, 0.05))
	if k > 0 and math.abs(k - 1) > 0.01 then
		m:ScaleTo(m:GetScale() * k)
	end
	local bb, s2 = m:GetBoundingBox()
	local base = m:GetPivot():ToObjectSpace(bb * CFrame.new(0, -s2.Y / 2, 0))
	local set = if turn then cf * CFrame.Angles(0, turn, 0) else cf
	m:PivotTo(set * CFrame.new(-base.Position))
	m.Parent = parent
	return m
end

-- Where things rest on a fitted store model. (Read from the fitted parts' boxes, in the piece's
-- frame `cf`: x across, y up from the floor, z out from the wall. A ray is no use here: a store
-- mesh's collision is its box, and a bed frame's box is the whole bed, as tall as the headboard.)
type Box = { part: BasePart, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number }
local function boxesIn(m: Model, cf: CFrame): { Box }
	local out: { Box } = {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.95 then
			local rel = cf:ToObjectSpace(d.CFrame)
			local s = d.Size / 2
			local rx, ry, rz = rel.XVector, rel.YVector, rel.ZVector
			local ex = math.abs(rx.X) * s.X + math.abs(ry.X) * s.Y + math.abs(rz.X) * s.Z
			local ey = math.abs(rx.Y) * s.X + math.abs(ry.Y) * s.Y + math.abs(rz.Y) * s.Z
			local ez = math.abs(rx.Z) * s.X + math.abs(ry.Z) * s.Y + math.abs(rz.Z) * s.Z
			table.insert(out, {
				part = d,
				x0 = rel.X - ex,
				x1 = rel.X + ex,
				y0 = rel.Y - ey,
				y1 = rel.Y + ey,
				z0 = rel.Z - ez,
				z1 = rel.Z + ez,
			})
		end
	end
	return out
end

-- The top of whatever part of `m` is over the piece's point (x, z): how high a thing set down
-- there stands (for models of plain parts, like the DJ table). Nil when nothing is under it.
function Parts.topAt(m: Model, cf: CFrame, x: number, z: number): number?
	local top: number? = nil
	for _, b in boxesIn(m, cf) do
		if x >= b.x0 and x <= b.x1 and z >= b.z0 and z <= b.z1 and (not top or b.y1 > top) then
			top = b.y1
		end
	end
	return top
end

-- Where a thing rests on a fitted store bed: on its mattress, in the stretch between the pillows
-- and the turned-back blanket (the first stretch down from the head with nothing on it but the
-- sheet), over the mattress's own middle. The height is the mattress's top and a sheet's
-- thickness: the sheet and the blanket are cloth meshes whose boxes stand 0.3 to 0.5 over where
-- they really lie, so their tops would leave a thing hanging. Nil without a mattress.
-- (2026-12-14: the spot used to be the built bed's, 2 studs up and 1.4 toward the foot, whatever
-- the store bed's size: "i saw like a floating cooler on a bed".)
function Parts.bedSpot(m: Model, cf: CFrame): CFrame?
	local list = boxesIn(m, cf)
	local base: Box? = nil
	local height = 0
	for _, b in list do
		height = math.max(height, b.y1)
		if string.find(string.lower(b.part.Name), "mattress", 1, true) then
			base = b
		end
	end
	if not base then
		return nil
	end
	local x = (base.x0 + base.x1) / 2
	local len = base.z1 - base.z0
	local best, first, last = math.huge, 0, 0
	for i = 4, 16 do
		local z = base.z1 - len * i / 20
		local over = 0 -- how far the highest thing lying there stands over the mattress
		for _, b in list do
			-- (not the frame: its box is the whole bed)
			if
				b ~= base
				and b.y1 - b.y0 < height * 0.7
				and x > b.x0
				and x < b.x1
				and z > b.z0 - 0.15
				and z < b.z1 + 0.15
			then
				over = math.max(over, b.y1 - base.y1)
			end
		end
		if over < best - 0.02 then
			best, first, last = over, z, z
		elseif over < best + 0.02 and last == base.z1 - len * (i - 1) / 20 then
			last = z
		end
	end
	return cf * CFrame.new(x, base.y1 + 0.05, (first + last) / 2)
end

-- A random stream of a piece's own, from where it stands: what varies a piece without a draw
-- from the room's stream (which the layout shares: one draw more and every piece after moves).
function Parts.own(cf: CFrame): Random
	local p = cf.Position
	return Random.new(math.floor(p.X * 31 + p.Y * 17 + p.Z * 13) % 2147483647)
end

-- Sets a placed model down on what's under it: its lowest visible part (a pivot isn't a model's
-- bottom, and an invisible box can hang below the mesh) onto the highest of five rays down, through
-- its middle and near each corner of its box, from a little above that bottom (so a rail or a shelf
-- over it isn't "under" it). Nothing under it within reach: it stays put. (Rays miss terrain
-- written the same frame: settle once the terrain's in.) Skips `skip` and the players.
local settleRay = RaycastParams.new()
settleRay.FilterType = Enum.RaycastFilterType.Exclude
settleRay.RespectCanCollide = true
settleRay.IgnoreWater = true
function Parts.settle(m: Model, skip: { Instance }?): boolean
	local lo = math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local cf, h = d.CFrame, d.Size / 2
			local ey = math.abs(cf.XVector.Y) * h.X + math.abs(cf.YVector.Y) * h.Y + math.abs(cf.ZVector.Y) * h.Z
			lo = math.min(lo, cf.Position.Y - ey)
		end
	end
	if lo == math.huge then
		return false
	end
	local list: { Instance } = { m }
	for _, s in skip or {} do
		table.insert(list, s)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	settleRay.FilterDescendantsInstances = list
	local box, size = m:GetBoundingBox()
	local best: number? = nil
	for _, o in { { 0, 0 }, { -0.35, -0.35 }, { 0.35, -0.35 }, { -0.35, 0.35 }, { 0.35, 0.35 } } do
		local p = box:PointToWorldSpace(Vector3.new(o[1] * size.X, 0, o[2] * size.Z))
		local hit = workspace:Raycast(Vector3.new(p.X, lo + 2.5, p.Z), Vector3.new(0, -14, 0), settleRay)
		if hit and (best == nil or hit.Position.Y > best) then
			best = hit.Position.Y
		end
	end
	if best == nil then
		return false
	end
	m:PivotTo(m:GetPivot() + Vector3.new(0, best - lo, 0))
	return true
end

-- Planting -------------------------------------------------------------------------------------------

-- A rectangle of ground, in some frame's local XZ, that planting keeps off: leaves stay `gap`
-- clear of it (default LEAF_GAP; 0 for flat ground such as a drive: they may come up to its edge).
export type Solid = { x0: number, x1: number, z0: number, z1: number, gap: number? }

local LEAF_GAP = 0.5
local SPOT_STEP = 0.25 -- the grid of spots a bush is tried on
local SPOT_REACH = 14 -- the furthest one is moved

-- That grid's offsets out to SPOT_REACH, nearest first (made once).
local spots: { Vector2 }? = nil
local function spotOffsets(): { Vector2 }
	if spots then
		return spots
	end
	local list: { Vector2 } = {}
	local n = math.floor(SPOT_REACH / SPOT_STEP)
	for i = -n, n do
		for k = -n, n do
			local o = Vector2.new(i * SPOT_STEP, k * SPOT_STEP)
			if (i ~= 0 or k ~= 0) and o.Magnitude <= SPOT_REACH then
				table.insert(list, o)
			end
		end
	end
	table.sort(list, function(a, b)
		local da, db = a.X * a.X + a.Y * a.Y, b.X * b.X + b.Y * b.Y
		if da ~= db then
			return da < db
		elseif a.X ~= b.X then
			return a.X < b.X
		end
		return a.Y < b.Y
	end)
	spots = list
	return list
end

-- Stands a planted bush clear of what's built round it. `m` is a model of leaf balls (Map/Nature's
-- bush or undergrowth), planted where the caller wants it; `solids` are rectangles in `frame`'s
-- local XZ (a building's walls out to their sills, its porch, steps, garage; a drive, a walk);
-- `within`, if given, is the ground it must stay on. A bush with a ball nearer a rectangle than
-- its gap (inside a wall, through a window, across a step) is slid, whole, to the nearest spot
-- where none is: as it stands, else turned a quarter about its first ball; taken out if there's
-- no such spot within SPOT_REACH. No randomness, and the bush keeps its shape: a seed's town is
-- the same but for where these stand. True if it's still there.
function Parts.standClear(m: Model, frame: CFrame, solids: { Solid }, within: Solid?): boolean
	local balls: { BasePart } = {}
	local xs: { number }, zs: { number }, rs: { number } = {}, {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local l = frame:PointToObjectSpace(d.Position)
			table.insert(balls, d)
			table.insert(xs, l.X)
			table.insert(zs, l.Z)
			table.insert(rs, math.max(d.Size.X, d.Size.Z) / 2)
		end
	end
	if #balls == 0 then
		return true
	end
	-- (x0, x1, z0, z1, gap) in order, whichever way round the caller gave them.
	local rects: { { number } } = {}
	for _, s in solids do
		table.insert(rects, {
			math.min(s.x0, s.x1),
			math.max(s.x0, s.x1),
			math.min(s.z0, s.z1),
			math.max(s.z0, s.z1),
			s.gap or LEAF_GAP,
		})
	end
	local px, pz = xs[1], zs[1]
	-- Ball i's centre, turned or not, moved by (ox, oz).
	local function at(i: number, turned: boolean, ox: number, oz: number): (number, number)
		if turned then
			return px - (zs[i] - pz) + ox, pz + (xs[i] - px) + oz
		end
		return xs[i] + ox, zs[i] + oz
	end
	local function clear(turned: boolean, ox: number, oz: number): boolean
		for i, r in rs do
			local x, z = at(i, turned, ox, oz)
			if within and (x - r < within.x0 or x + r > within.x1 or z - r < within.z0 or z + r > within.z1) then
				return false
			end
			for _, s in rects do
				local ex = x - math.clamp(x, s[1], s[2])
				local ez = z - math.clamp(z, s[3], s[4])
				local reach = r + s[5]
				if ex * ex + ez * ez < reach * reach then
					return false
				end
			end
		end
		return true
	end
	if clear(false, 0, 0) then
		return true
	end
	for _, turned in { false, true } do
		for _, o in spotOffsets() do
			if clear(turned, o.X, o.Y) then
				for i, p in balls do
					local x, z = at(i, turned, o.X, o.Y)
					local y = frame:PointToObjectSpace(p.Position).Y
					p.CFrame = p.CFrame.Rotation + frame:PointToWorldSpace(Vector3.new(x, y, z))
				end
				return true
			end
		end
	end
	m:Destroy()
	return false
end

-- Welds an unanchored `part` to `to` (it then moves with `to`: a safe's dial on its door).
function Parts.weld(to: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = to
	w.Part1 = part
	w.Parent = part
end

-- Lights ----------------------------------------------------------------------------------------------

function Parts.pointLight(
	parent: Instance,
	range: number,
	brightness: number,
	color: Color3?,
	shadows: boolean?
): PointLight
	local l = Instance.new("PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color or C.Warm
	l.Shadows = shadows == true
	l.Parent = parent
	return l
end

function Parts.spotLight(
	parent: Instance,
	face: Enum.NormalId,
	range: number,
	angle: number,
	brightness: number,
	color: Color3?,
	shadows: boolean?
): SpotLight
	local l = Instance.new("SpotLight")
	l.Face = face
	l.Range = range
	l.Angle = angle
	l.Brightness = brightness
	l.Color = color or C.Warm
	l.Shadows = shadows == true
	l.Parent = parent
	return l
end

-- Small helpers ------------------------------------------------------------------------------------

function Parts.jitter(rng: Random, c: Color3, amount: number): Color3
	local k = 1 + (rng:NextNumber() - 0.5) * amount
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

function Parts.pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- A hedge is one clipped box. HEDGE_CLUMPS gives it the leaves a box hasn't got (2026-12-14, the
-- owner: "do quality checks all around the game to ensure it looks good and not too blocky or
-- simplistic"): leafy blocks along it, each a little off square and a shade off, standing a
-- little proud of its top and of both faces, so its outline is broken and its faces are facets.
-- All trim (Parts.deco, children of the hedge: nothing meets them, a car goes through them with
-- the hedge), named Leaves so a blast leaves them as it leaves the hedge, and drawn with dice of
-- their own (the hedge's place), so `false` is the old hedge exactly and nothing else moves.
Parts.HEDGE_CLUMPS = true
function Parts.hedgeClumps(hedge: Part)
	if not Parts.HEDGE_CLUMPS then
		return
	end
	local size = hedge.Size
	local alongX = size.X > size.Z
	local len = if alongX then size.X else size.Z
	local w = if alongX then size.Z else size.X
	local h = size.Y
	local pos = hedge.Position
	local rng = Random.new(math.floor(pos.X * 31 + pos.Z * 17) % 1000003)
	local n = math.max(1, math.floor(len / math.max(1.6, w * 0.95)))
	local each = len / n
	for i = 1, n do
		local along = -len / 2 + (i - 0.5) * each + (rng:NextNumber() - 0.5) * each * 0.2
		local cw = w + 0.12 + rng:NextNumber() * 0.3
		local cl = each * (0.8 + rng:NextNumber() * 0.28)
		local top = h / 2 + 0.1 + rng:NextNumber() * 0.35
		local bottom = -h / 2 + 0.3 + rng:NextNumber() * 0.3
		local turn = CFrame.Angles(
			math.rad((rng:NextNumber() - 0.5) * 7),
			math.rad((rng:NextNumber() - 0.5) * 14),
			math.rad((rng:NextNumber() - 0.5) * 7)
		)
		local at = (top + bottom) / 2
		Parts.deco(
			hedge,
			if alongX then Vector3.new(cl, top - bottom, cw) else Vector3.new(cw, top - bottom, cl),
			hedge.CFrame * (if alongX then CFrame.new(along, at, 0) else CFrame.new(0, at, along)) * turn,
			Parts.jitter(rng, hedge.Color, 0.24),
			hedge.Material,
			{ Name = "Leaves" }
		)
	end
end

return Parts
