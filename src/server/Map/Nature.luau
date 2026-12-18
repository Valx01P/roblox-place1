-- Trees, undergrowth, bushes, rocks and lanterns built from primitives.
-- Everything is tuned to read as a silhouette through fog and moonlight:
--   • conifers are stacked "tent" tiers (crossed low down, single cards near the top) that are
--     offset, tilted and sized irregularly so no two outlines match; the canopy shades from
--     near-black at the skirt to a cold moonlit green at the crown;
--   • trunks lean (a few lean hard), carry bare dead stubs under the canopy, and splay surface
--     roots into the ground; some tops are snapped off;
--   • leafless trees mix through: crooked dead spars with snapped and hanging limbs, broad
--     gnarled skeletons with clawing crowns, and splintered snags, in weathered silver bark;
--   • the forest floor gets stumps, fallen logs, low brush and rock clusters so it never looks
--     like trees planted on a lawn.
-- Budget: ~12 parts per forest tree on average (the woods plant well over a thousand), and every
-- part that only decorates is non-colliding, non-queryable and casts no shadow.
--
-- Conifers, the tall dead spars and living saplings are realistic Creator Store meshes when
-- ServerStorage.CreatorStore.Trees is there (see `meshTree`); the primitive builders below are
-- the fallback, and still make the gnarled skeletons, snags and dead whips.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Build = require(script.Parent.Build)

local Nature = {}

local BARK = {
	Color3.fromRGB(46, 38, 32),
	Color3.fromRGB(54, 44, 37),
	Color3.fromRGB(40, 35, 32),
	Color3.fromRGB(50, 44, 40),
}
-- Dead wood weathers to grey; the pale ones catch the moon.
local DEAD_BARK = {
	Color3.fromRGB(62, 57, 51),
	Color3.fromRGB(54, 50, 46),
	Color3.fromRGB(70, 64, 56),
	Color3.fromRGB(47, 43, 40),
	Color3.fromRGB(84, 81, 75),
	Color3.fromRGB(92, 89, 84),
}
local NEEDLES = {
	Color3.fromRGB(21, 33, 26),
	Color3.fromRGB(25, 37, 28),
	Color3.fromRGB(19, 29, 25),
	Color3.fromRGB(28, 38, 28),
	Color3.fromRGB(24, 31, 23),
	Color3.fromRGB(22, 34, 33), -- blue spruce
	Color3.fromRGB(33, 36, 24), -- sickly, yellowing
}
-- What moonlight does to the top of a canopy: a cold, pale green-grey.
local MOONLIT = Color3.fromRGB(62, 80, 84)
local LEAF =
	{ Color3.fromRGB(24, 38, 26), Color3.fromRGB(30, 44, 28), Color3.fromRGB(20, 32, 24), Color3.fromRGB(34, 42, 26) }
local BRUSH = {
	Color3.fromRGB(28, 36, 24),
	Color3.fromRGB(36, 38, 24),
	Color3.fromRGB(44, 38, 26), -- dead bracken
	Color3.fromRGB(24, 32, 26),
}
local STONE = { Color3.fromRGB(66, 66, 68), Color3.fromRGB(58, 60, 60), Color3.fromRGB(74, 72, 68) }

local function pick(rng: Random, list)
	return list[rng:NextInteger(1, #list)]
end

local function jitter(rng: Random, c: Color3, amount: number): Color3
	local k = 1 + (rng:NextNumber() - 0.5) * amount
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local function scaleColor(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

-- Purely decorative part: no collisions, no raycasts, no shadow cost.
local function deco(props: { [string]: any }): Part
	props.CanCollide = false
	props.CanQuery = false
	props.CanTouch = false
	if props.CastShadow == nil then
		props.CastShadow = false
	end
	return Build.part(props)
end
Nature.deco = deco

-- Cylinder part whose axis runs from p0 to p1.
local function limb(
	parent: Instance,
	p0: Vector3,
	p1: Vector3,
	diameter: number,
	color: Color3,
	props: { [string]: any }?
)
	local len = (p1 - p0).Magnitude
	local cf = CFrame.lookAt((p0 + p1) / 2, p1) * CFrame.Angles(0, math.rad(90), 0)
	local p = Build.part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(len, diameter, diameter),
		CFrame = cf,
		Color = color,
		Material = Enum.Material.Wood,
	})
	if props then
		for k, v in props do
			(p :: any)[k] = v
		end
	end
	p.Parent = parent
	return p
end
Nature.limb = limb

-- A thin decorative limb: twigs, stubs, roots. Never collides, never blocks a ray.
local function twig(parent: Instance, p0: Vector3, p1: Vector3, diameter: number, color: Color3, name: string?)
	return limb(parent, p0, p1, diameter, color, {
		Name = name or "Twig",
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

-- Terrain surface height under (x, z), searching down from `fromY` (nil if there is none).
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include
groundRay.IgnoreWater = true
function Nature.surfaceY(x: number, z: number, fromY: number?): number?
	groundRay.FilterDescendantsInstances = { workspace.Terrain }
	local top = fromY or 200
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top + 300), 0), groundRay)
	return hit and hit.Position.Y
end

-- A random tilt about a horizontal axis: `deg` at most, usually much less.
local function leanRotation(rng: Random, deg: number): CFrame
	local yaw = rng:NextNumber() * math.pi * 2
	local tilt = math.rad(deg) * rng:NextNumber() ^ 1.5
	return CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0) * CFrame.Angles(0, -yaw, 0)
end

-- Creator Store trees: realistic mesh conifers (Letaij's silver fir and ponderosa packs,
-- GabeQZ's broad pine) and dead trees, sanitized into assets/CreatorStore.rbxm (no scripts;
-- anchored; pivot at the trunk base). Each template's meshes are non-colliding and
-- non-queryable; an invisible "Collider" cylinder stands in for the trunk, so the monster's
-- paths and sight lines and the player's body all meet the same simple shape. Attributes:
-- Kind ("conifer" / "dead"), Height (studs as saved), AssetId.
local meshTrees: { [string]: { Model } }? = nil

local function treeTemplates(kind: string): { Model }
	if not meshTrees then
		local lib: { [string]: { Model } } = { conifer = {}, fir = {}, dead = {}, snag = {}, stump = {}, log = {} }
		local store = ServerStorage:FindFirstChild("CreatorStore")
		local folder = store and store:FindFirstChild("Trees")
		if folder then
			for _, m in folder:GetChildren() do
				local k = m:GetAttribute("Kind")
				if m:IsA("Model") and type(k) == "string" and lib[k] then
					table.insert(lib[k], m)
					-- The firs are the narrow, spire-like ones: the spruce stands.
					if m.Name:match("^Fir") then
						table.insert(lib.fir, m)
					end
				end
			end
		end
		for _, list in lib do
			table.sort(list, function(a, b)
				return a.Name < b.Name
			end)
		end
		meshTrees = lib
	end
	return (meshTrees :: { [string]: { Model } })[kind] or {}
end

-- Plants a random `kind` template `height` studs tall at `base`, turned at random and leaning up
-- to `leanDeg`. Returns nil when the templates aren't loaded (the caller builds a primitive).
local function meshTree(
	parent: Instance,
	base: Vector3,
	rng: Random,
	kind: string,
	height: number,
	leanDeg: number
): Model?
	local list = treeTemplates(kind)
	if #list == 0 then
		return nil
	end
	local template = list[rng:NextInteger(1, #list)]
	local m = template:Clone()
	local k = height / ((template:GetAttribute("Height") :: number?) or 25)
	m:ScaleTo(k)
	-- Sunk a little (more for big trees) so no trunk base floats on a slope.
	local sink = 0.4 + 0.5 * math.min(k, 2.5)
	m:PivotTo(
		CFrame.new(base - Vector3.new(0, sink, 0))
			* leanRotation(rng, leanDeg)
			* CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	)
	m.Parent = parent
	return m
end

-- Surface roots: short limbs splaying out of the trunk base and diving into the ground. They
-- start at the trunk where it meets the real terrain surface, so they show on any slope.
local function roots(m: Instance, base: Vector3, d: number, color: Color3, rng: Random, n: number)
	local y = Nature.surfaceY(base.X, base.Z, base.Y + 30) or (base.Y + 2.4)
	local yaw0 = rng:NextNumber() * math.pi * 2
	for i = 1, n do
		local a = yaw0 + (i / n) * math.pi * 2 + (rng:NextNumber() - 0.5) * 0.9
		local out = Vector3.new(math.cos(a), 0, math.sin(a))
		local len = d * (1.1 + rng:NextNumber() * 1.1)
		local p0 = Vector3.new(base.X, y + d * 0.3, base.Z) + out * (d * 0.2)
		local tip = base + out * (d * 0.45 + len)
		-- The tip dives into the ground where it lands (the slope may fall away from the trunk).
		local y1 = Nature.surfaceY(tip.X, tip.Z, y + 30) or y
		local p1 = Vector3.new(tip.X, math.min(y, y1) - 0.7, tip.Z)
		local rd = d * (0.3 + rng:NextNumber() * 0.12)
		-- Over a dip or a bank it would hang in the air: leave that root out.
		local mid = (p0 + p1) / 2
		local ym = Nature.surfaceY(mid.X, mid.Z, y + 30) or y
		if mid.Y - rd / 2 <= ym + 0.25 then
			twig(m, p0, p1, rd, color, "Root")
		end
	end
end

-- Two wedges back to back: an isosceles triangular prism standing on `base` (its bottom
-- centre). The triangle (half-width r, height h) lies in the local YZ plane; t is the
-- thickness along local X. WedgeParts are tall at +Z and slope down towards -Z.
local function tent(parent: Instance, base: CFrame, r: number, h: number, t: number, props: { [string]: any })
	for k = 0, 1 do
		local w = Build.new("WedgePart", props)
		w.Size = Vector3.new(t, h, r)
		w.CFrame = base * CFrame.Angles(0, k * math.pi, 0) * CFrame.new(0, h / 2, -r / 2)
		w.Parent = parent
	end
end

-- Two crossed tents: a conifer tier that shows a triangle from any horizontal angle.
local function coneTier(parent: Instance, base: CFrame, r: number, h: number, t: number, props: { [string]: any })
	tent(parent, base, r, h, t, props)
	tent(parent, base * CFrame.Angles(0, math.pi / 2, 0), r, h, t, props)
end

local function needleProps(color: Color3, canopyCollide: boolean?): { [string]: any }
	return {
		Name = "Needles",
		Color = color,
		Material = Enum.Material.LeafyGrass,
		CanCollide = canopyCollide == true,
		CanTouch = false,
		CastShadow = true,
	}
end

-- Bare dead stubs on a trunk below the canopy (conifers shed their lower limbs in the shade).
local function stubs(m: Instance, from: Vector3, up: Vector3, h0: number, h1: number, s: number, rng: Random, n: number)
	local color = pick(rng, DEAD_BARK)
	for _ = 1, n do
		local h = h0 + rng:NextNumber() * math.max(0, h1 - h0)
		local yaw = rng:NextNumber() * math.pi * 2
		local dir = (Vector3.new(math.cos(yaw), (rng:NextNumber() - 0.6) * 0.7, math.sin(yaw))).Unit
		local p0 = from + up * h
		twig(m, p0, p0 + dir * (1.4 + rng:NextNumber() * 2.6) * s, (0.16 + rng:NextNumber() * 0.12) * s, color, "Stub")
	end
end

-- Conifer. opts.narrow makes a tall spruce; opts.tiers overrides the tier count; opts.broken
-- snaps the crown off.
function Nature.pine(parent: Instance, base: Vector3, rng: Random, scale: number?, opts: { [string]: any }?)
	local o = opts or {}
	local narrow = o.narrow == true
	do
		local s = (scale or 1) * (0.75 + rng:NextNumber() * 0.55)
		-- A snapped pine is a dead spar now; a few living ones lean hard.
		local mesh = if o.broken == true
			then meshTree(parent, base, rng, "dead", 34 * s, 6)
			else meshTree(
				parent,
				base,
				rng,
				if narrow then "fir" else "conifer",
				(if narrow then 38 else 30) * s,
				if rng:NextNumber() < 0.12 then 9 else 3
			)
		if mesh then
			mesh.Name = if o.broken == true then "DeadTree" elseif narrow then "Spruce" else "Pine"
			return mesh
		end
	end
	local s = (scale or 1) * (0.75 + rng:NextNumber() * 0.55)
	local m = Build.model(if narrow then "Spruce" else "Pine", parent)
	local height = (if narrow then 38 else 30) * s
	local tiers = o.tiers or (if narrow then 5 else 4)
	-- Only the lowest, widest whorls are crossed; higher ones are single cards at turning angles.
	local crossed = if narrow then 2 else 1
	local trunkD = (if narrow then 1.25 else 1.6) * s * (0.85 + rng:NextNumber() * 0.3)
	local bark = jitter(rng, pick(rng, BARK), 0.16)
	-- Most stand nearly straight; a few lean hard, as if the ground slid out from under them.
	local leanDeg = if rng:NextNumber() < 0.12 then 7 + rng:NextNumber() * 6 else 3.5
	local tilt = leanRotation(rng, leanDeg)
	local up = tilt.UpVector
	local broken = o.broken == true or rng:NextNumber() < 0.07
	local trunkTop = height * (if broken then 0.62 else 0.74)
	limb(m, base - up * 1.5, base + up * trunkTop, trunkD, bark, { Name = "Trunk" })

	local leaf = pick(rng, NEEDLES)
	local rBase = (if narrow then 6.4 else 9.2) * s * (0.9 + rng:NextNumber() * 0.25)
	local rTop = (if narrow then 2.4 else 3.1) * s
	local hBase = height * (if narrow then 0.3 else 0.42)
	local hTop = height * (if narrow then 0.26 else 0.36)
	-- Some pines grew up crowded: a long bare trunk with the crown held high.
	local bare = not narrow and rng:NextNumber() < 0.35
	local skirt = if bare
		then height * (0.34 + rng:NextNumber() * 0.12)
		else height * (if narrow then 0.1 else 0.17) * (0.7 + rng:NextNumber() * 0.6)
	if bare then
		hBase *= 0.8
		rBase *= 0.85
	end
	local yaw = rng:NextNumber() * math.pi * 2
	local shown = if broken then tiers - 1 else tiers
	local frame = CFrame.new(base) * tilt
	for i = 0, shown - 1 do
		local f = if tiers > 1 then i / (tiers - 1) else 1
		-- Irregular whorls: each tier a little bigger or smaller than the taper says, nudged off
		-- the axis and drooping a few degrees, so the outline is ragged rather than a stack.
		local r = (rBase + (rTop - rBase) * f) * (0.86 + rng:NextNumber() * 0.28)
		local h = (hBase + (hTop - hBase) * f) * (0.9 + rng:NextNumber() * 0.2)
		local y = skirt + (height - hTop - skirt) * f
		local t = r * (if i >= crossed then 0.36 else 0.42)
		local shift = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * (r * 0.16)
		local cf = frame
			* CFrame.new(shift + Vector3.new(0, y, 0))
			* CFrame.Angles(
				(rng:NextNumber() - 0.5) * 0.1,
				yaw + i * math.rad(37) + (rng:NextNumber() - 0.5) * 0.5,
				(rng:NextNumber() - 0.5) * 0.1
			)
		-- Dark at the skirt, cold and pale where the moon reaches the crown.
		local color = jitter(rng, scaleColor(leaf, 0.78 + 0.24 * f):Lerp(MOONLIT, 0.08 + f * 0.34), 0.12)
		if i >= crossed then
			-- Higher tiers: one card each, turned 37 degrees from the last, so the crown reads ragged.
			tent(m, cf, r, h, t, needleProps(color))
		else
			coneTier(m, cf, r, h, t, needleProps(color))
		end
	end
	if broken then
		-- The crown snapped off in a storm: a splintered spike above the last whorl.
		local splinter = Build.new("WedgePart", {
			Name = "Splinter",
			Size = Vector3.new(trunkD * 0.6, trunkD * 2.2, trunkD * 0.45),
			CFrame = frame * CFrame.new(0, trunkTop + trunkD * 0.9, 0) * CFrame.Angles(0, rng:NextNumber() * 6, 0),
			Color = pick(rng, DEAD_BARK),
			Material = Enum.Material.Wood,
			CanCollide = false,
			CanQuery = false,
			CastShadow = false,
		})
		splinter.Parent = m
	end
	-- Dead lower limbs, and roots on the bigger trees.
	if skirt > 6 and rng:NextNumber() < 0.8 then
		stubs(m, base, up, 4.5, skirt + 0.5, s, rng, if bare then rng:NextInteger(2, 3) else 1)
	end
	if s > 0.95 and rng:NextNumber() < 0.6 then
		roots(m, base, trunkD, bark, rng, rng:NextInteger(2, 3))
	end
	return m
end

-- A young conifer, chest to head high (sometimes a dead, needle-less one).
function Nature.sapling(parent: Instance, base: Vector3, rng: Random)
	local m = Build.model("Sapling", parent)
	local h = 5 + rng:NextNumber() * 5
	local tilt = leanRotation(rng, 8)
	local up = tilt.UpVector
	if rng:NextNumber() < 0.3 then
		-- Dead whip: a bare stem and a couple of brittle side twigs.
		local color = pick(rng, DEAD_BARK)
		local top = base + up * (h * 0.85)
		twig(m, base - up * 0.5, top, 0.32, color, "Stem")
		for _ = 1, 2 do
			local p0 = base:Lerp(top, 0.4 + rng:NextNumber() * 0.5)
			local yaw = rng:NextNumber() * math.pi * 2
			twig(
				m,
				p0,
				p0 + Vector3.new(math.cos(yaw), 0.7, math.sin(yaw)).Unit * (1 + rng:NextNumber() * 1.8),
				0.14,
				color
			)
		end
		return m
	end
	-- A young fir: walk-through, like the brush, and too small to bother casting shadows.
	local mesh = meshTree(parent, base, rng, "fir", h, 8)
	if mesh then
		m:Destroy()
		local collider = mesh:FindFirstChild("Collider")
		if collider then
			collider:Destroy()
		end
		for _, p in mesh:GetDescendants() do
			if p:IsA("BasePart") then
				p.CastShadow = false
			end
		end
		mesh.Name = "Sapling"
		return mesh
	end
	limb(m, base - up * 0.5, base + up * (h * 0.5), 0.35, pick(rng, BARK), {
		CanCollide = false,
		CastShadow = false,
	})
	local props = needleProps(jitter(rng, pick(rng, NEEDLES):Lerp(MOONLIT, 0.12), 0.15))
	props.CastShadow = false
	coneTier(
		m,
		CFrame.new(base) * tilt * CFrame.new(0, h * 0.2, 0) * CFrame.Angles(0, rng:NextNumber() * 6, 0),
		h * 0.34,
		h * 0.8,
		h * 0.14,
		props
	)
	return m
end

-- Bare, weathered tree: a tapered, crooked trunk, roots, and limbs that fork, snap off short
-- or hang broken from the crown. Upper limbs claw upward.
function Nature.deadTree(parent: Instance, base: Vector3, rng: Random, scale: number?)
	local s = scale or 1
	do
		local mesh = meshTree(
			parent,
			base,
			rng,
			"dead",
			(22 + rng:NextNumber() * 16) * s,
			if rng:NextNumber() < 0.15 then 20 else 7
		)
		if mesh then
			mesh.Name = "DeadTree"
			return mesh
		end
	end
	local m = Build.model("DeadTree", parent)
	local color = jitter(rng, pick(rng, DEAD_BARK), 0.1)
	local height = (22 + rng:NextNumber() * 16) * s
	local d0 = (1.5 + rng:NextNumber() * 1.1) * s
	local lean = if rng:NextNumber() < 0.15 then 0.45 else 0.22
	local dir = (Vector3.yAxis + Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * lean).Unit
	local pts = { base - Vector3.new(0, 2, 0) }
	local segLen = (height + 2) / 3
	for k = 1, 3 do
		dir = (dir + Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * 0.2).Unit
		pts[k + 1] = pts[k] + dir * segLen
	end
	for k = 1, 3 do
		limb(m, pts[k], pts[k + 1] + dir * (d0 * 0.2), d0 * (1 - (k - 1) * 0.27), color, { Name = "Trunk" })
	end
	local function along(t: number): Vector3
		local x = math.clamp(t, 0, 0.999) * 3
		local k = math.floor(x)
		return pts[k + 1]:Lerp(pts[k + 2], x - k)
	end
	local hung = false
	for _ = 1, rng:NextInteger(3, 5) do
		local t = 0.38 + rng:NextNumber() * 0.55
		local start = along(t)
		local yaw = rng:NextNumber() * math.pi * 2
		-- Higher limbs reach up like fingers; low ones stick out.
		local upness = 0.35 + t * 0.9 + rng:NextNumber() * 0.5
		local bdir = Vector3.new(math.cos(yaw), upness, math.sin(yaw)).Unit
		local len = (5 + rng:NextNumber() * 8) * s * (1.2 - t * 0.6)
		local bd = d0 * 0.34 * (1.1 - t * 0.5)
		local roll = rng:NextNumber()
		if roll < 0.25 then
			-- Snapped off: a short thick stump with a splintered end.
			twig(m, start, start + bdir * len * 0.32, bd * 1.1, color, "Snapped")
		elseif roll < 0.33 and not hung then
			-- Broken and hanging: still attached by bark, dangling down the trunk.
			hung = true
			local hang = (Vector3.new(math.cos(yaw) * 0.35, -1, math.sin(yaw) * 0.35)).Unit
			twig(m, start, start + hang * len * 0.8, bd * 0.85, color, "Hanging")
		else
			local tip = start + bdir * len
			limb(m, start, tip, bd, color, { Name = "Branch", CanCollide = false, CastShadow = true })
			if rng:NextNumber() < 0.7 then
				local dir2 = (bdir + Vector3.new(rng:NextNumber() - 0.5, 0.6, rng:NextNumber() - 0.5)).Unit
				twig(m, tip, tip + dir2 * len * 0.55, bd * 0.55, color)
			end
		end
	end
	if rng:NextNumber() < 0.7 then
		roots(m, pts[1] + Vector3.new(0, 2, 0), d0, color, rng, rng:NextInteger(2, 3))
	end
	return m
end

-- A broad, leafless hardwood skeleton: a short thick trunk that splits into big crooked limbs,
-- each ending in clawing twigs. The classic black shape against a moonlit sky.
function Nature.gnarled(parent: Instance, base: Vector3, rng: Random, scale: number?)
	-- (The primitive skeleton's fat cylinder limbs clashed with the mesh trees.)
	local mesh = meshTree(parent, base, rng, "dead", (18 + rng:NextNumber() * 10) * (scale or 1), 9)
	if mesh then
		mesh.Name = "Gnarled"
		return mesh
	end
	local s = (scale or 1) * (0.85 + rng:NextNumber() * 0.4)
	local m = Build.model("DeadOak", parent)
	local color = jitter(rng, pick(rng, DEAD_BARK), 0.1)
	local d0 = (2.4 + rng:NextNumber() * 0.9) * s
	local tilt = leanRotation(rng, 9)
	local up = tilt.UpVector
	local forkH = (9 + rng:NextNumber() * 6) * s
	local fork = base + up * forkH
	limb(m, base - up * 2, fork + up * (d0 * 0.3), d0, color, { Name = "Trunk" })
	local n = rng:NextInteger(2, 3)
	local yaw0 = rng:NextNumber() * math.pi * 2
	for i = 1, n do
		local yaw = yaw0 + (i / n) * math.pi * 2 + (rng:NextNumber() - 0.5) * 0.7
		local out = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
		local dir = (out * (0.65 + rng:NextNumber() * 0.4) + up * (0.8 + rng:NextNumber() * 0.5)).Unit
		local len = (9 + rng:NextNumber() * 7) * s
		local tip = fork + dir * len
		limb(m, fork, tip, d0 * 0.55, color, { Name = "Limb", CanCollide = false, CastShadow = true })
		for k = 1, 2 do
			local side = Vector3.new(-out.Z, 0, out.X) * (if k == 1 then 1 else -1)
			local cdir = (dir + side * (0.5 + rng:NextNumber() * 0.4) + Vector3.new(0, 0.5, 0)).Unit
			local from = fork:Lerp(tip, if k == 1 then 1 else 0.6)
			twig(m, from, from + cdir * len * (0.45 + rng:NextNumber() * 0.3), d0 * 0.26, color)
		end
	end
	roots(m, base, d0, color, rng, 3)
	return m
end

-- Broken-off dead trunk with a splintered top.
function Nature.snag(parent: Instance, base: Vector3, rng: Random, scale: number?)
	local mesh = meshTree(parent, base, rng, "snag", (8 + rng:NextNumber() * 9) * (scale or 1), 6)
	if mesh then
		mesh.Name = "Snag"
		return mesh
	end
	local s = (scale or 1) * (0.8 + rng:NextNumber() * 0.5)
	local m = Build.model("Snag", parent)
	local color = pick(rng, DEAD_BARK)
	local h = (8 + rng:NextNumber() * 10) * s
	local d = (1.7 + rng:NextNumber() * 1.1) * s
	local lean = Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * 0.35
	local top = base + (Vector3.yAxis + lean).Unit * h
	limb(m, base - Vector3.new(0, 1.5, 0), top, d, color, { Name = "Trunk" })
	local splinter = Build.new("WedgePart", {
		Name = "Splinter",
		Size = Vector3.new(d * 0.7, d * 1.8, d * 0.5),
		CFrame = CFrame.new(top) * CFrame.Angles(0, rng:NextNumber() * 6, 0) * CFrame.new(0, d * 0.7, 0),
		Color = color,
		Material = Enum.Material.Wood,
		CanCollide = false,
		CanQuery = false,
	})
	splinter.Parent = m
	if rng:NextNumber() < 0.5 then
		local yaw = rng:NextNumber() * math.pi * 2
		local start = base:Lerp(top, 0.6 + rng:NextNumber() * 0.3)
		twig(m, start, start + Vector3.new(math.cos(yaw), 0.5, math.sin(yaw)).Unit * 3.5 * s, d * 0.3, color)
	end
	if rng:NextNumber() < 0.5 then
		roots(m, base, d, color, rng, 2)
	end
	return m
end

-- Forest mixes by "biome": "mixed" (the default woods), "spruce" (dark, dense, tall) and
-- "dead" (the burned stretch: spars, snags and skeletons).
local MIXES = {
	mixed = {
		{ 0.36, "pine" },
		{ 0.22, "spruce" },
		{ 0.13, "dead" },
		{ 0.06, "gnarled" },
		{ 0.05, "snag" },
		{ 0.13, "sapling" },
		{ 0.05, "bigDead" },
	},
	spruce = {
		{ 0.22, "pine" },
		{ 0.52, "spruce" },
		{ 0.08, "dead" },
		{ 0.04, "snag" },
		{ 0.14, "sapling" },
	},
	dead = {
		{ 0.1, "brokenPine" },
		{ 0.32, "dead" },
		{ 0.16, "gnarled" },
		{ 0.26, "snag" },
		{ 0.08, "sapling" },
		{ 0.08, "bigDead" },
	},
}

function Nature.forestTree(parent: Instance, base: Vector3, rng: Random, biome: string?)
	local mix = MIXES[biome or "mixed"] or MIXES.mixed
	local r = rng:NextNumber()
	local kind = mix[#mix][2]
	for _, entry in mix do
		if r < entry[1] then
			kind = entry[2]
			break
		end
		r -= entry[1]
	end
	if kind == "pine" then
		return Nature.pine(parent, base, rng, 1.2)
	elseif kind == "spruce" then
		return Nature.pine(parent, base, rng, 1.25, { narrow = true })
	elseif kind == "brokenPine" then
		return Nature.pine(parent, base, rng, 1.15, { broken = true })
	elseif kind == "dead" then
		return Nature.deadTree(parent, base, rng)
	elseif kind == "bigDead" then
		return Nature.deadTree(parent, base, rng, 1.25)
	elseif kind == "gnarled" then
		return Nature.gnarled(parent, base, rng)
	elseif kind == "snag" then
		return Nature.snag(parent, base, rng)
	end
	return Nature.sapling(parent, base, rng)
end

-- The default forest mix: mostly conifers, plenty of dead wood.
function Nature.randomTree(parent: Instance, base: Vector3, rng: Random)
	return Nature.forestTree(parent, base, rng, "mixed")
end

-- 2026-12-14, the lead: "the trees in the far distance shouldnt look like cardboard cutouts of
-- triangles, they should be more like pyramids or low polygon trees". With FAR_TREES_SOLID the
-- far conifer (Nature.silhouette) is a low-poly tree with a body: a short trunk and three
-- square pyramids stacked and turned on each other, the top one catching a little of the moon.
-- 13 parts where the card was 2, still no collisions and no shadows. false: the flat card.
local FAR_TREES_SOLID = true

-- Four corner wedges round an upright axis: a square pyramid standing on `base` (its bottom
-- centre), half-width r, height h. (A CornerWedgePart's peak is over one corner of its foot:
-- APEX says which, in its own X and Z.)
local APEX = { x = 1, z = -1 }
local function pyramid(parent: Instance, base: CFrame, r: number, h: number, props: { [string]: any })
	for k = 0, 3 do
		local w = Build.new("CornerWedgePart", props)
		w.Size = Vector3.new(r, h, r)
		w.CFrame = base * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(-APEX.x * r / 2, h / 2, -APEX.z * r / 2)
		w.Parent = parent
	end
end

-- The far conifer with a body (FAR_TREES_SOLID): `h` tall, standing on `base`.
local function solidFar(m: Instance, base: Vector3, rng: Random, s: number, h: number, trunk: boolean)
	local turn = CFrame.new(base) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
	local color = jitter(rng, pick(rng, NEEDLES), 0.2)
	local foot = if trunk then h * 0.16 else h * 0.06
	deco({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(foot + h * 0.2, 1.7 * s, 1.7 * s),
		CFrame = CFrame.new(base + Vector3.new(0, (foot + h * 0.2) / 2 - 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = pick(rng, BARK),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- (Each tier: where its foot is and how tall, as shares of what's left over the trunk; how
	-- wide; how much of the moon it takes.)
	local body = h - foot
	for i, t in
		{
			{ y = 0, h = 0.5, r = 7.2, moon = 0 },
			{ y = 0.27, h = 0.48, r = 5.6, moon = 0.06 },
			{ y = 0.54, h = 0.46, r = 3.9, moon = 0.14 },
		}
	do
		local props = needleProps(color:Lerp(MOONLIT, t.moon))
		props.CanQuery = false
		props.CastShadow = false
		pyramid(
			m,
			turn * CFrame.new(0, foot + body * t.y, 0) * CFrame.Angles(0, i * 0.6, 0),
			t.r * s * (0.9 + rng:NextNumber() * 0.2),
			body * t.h,
			props
		)
	end
end

-- Cheap far-away conifer outline (beyond the playable edge): no collisions, no shadows. They
-- are only ever seen from inside the woods, so each was a single card turned to face the middle
-- of the map (`facing`, default the origin); since 2026-12-14 a low-poly tree with a body
-- (FAR_TREES_SOLID, above). `far` drops the trunk and the second tier for the deep backdrop
-- rows (the solid one: the trunk's hidden under its skirt).
function Nature.silhouette(
	parent: Instance,
	base: Vector3,
	rng: Random,
	scale: number?,
	far: boolean?,
	facing: Vector3?
)
	local m = Build.model("FarPine", parent)
	local s = (scale or 1) * (0.9 + rng:NextNumber() * 0.8)
	local h = 34 * s
	local to = facing or Vector3.zero
	if FAR_TREES_SOLID then
		solidFar(m, base, rng, s, h, not far)
		return m
	end
	-- The card's broad face is its local X axis: turn X toward the viewer, with a little slop.
	local face = CFrame.lookAt(base, Vector3.new(to.X, base.Y, to.Z))
		* CFrame.Angles(0, math.rad(90) + (rng:NextNumber() - 0.5) * 0.6, 0)
	local props = needleProps(jitter(rng, pick(rng, NEEDLES), 0.2))
	props.CanQuery = false
	props.CastShadow = false
	if far then
		tent(m, face, 6.5 * s, h, 1.2 * s, props)
		return m
	end
	deco({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h * 0.6, 1.6 * s, 1.6 * s),
		CFrame = CFrame.new(base + Vector3.new(0, h * 0.3 - 1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = pick(rng, BARK),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	tent(m, face * CFrame.new(0, h * 0.14, 0), 7.5 * s, h * 0.58, 3 * s, props)
	if rng:NextNumber() < 0.6 then
		local top = needleProps(jitter(rng, pick(rng, NEEDLES):Lerp(MOONLIT, 0.2), 0.2))
		top.CanQuery = false
		top.CastShadow = false
		tent(m, face * CFrame.new(0, h * 0.5, 0) * CFrame.Angles(0, 0.35, 0), 4.2 * s, h * 0.5, 1.5 * s, top)
	end
	return m
end

-- Low leafy brush and dead bracken around trunks: no collisions.
function Nature.undergrowth(parent: Instance, base: Vector3, rng: Random)
	local m = Build.model("Brush", parent)
	for i = 1, rng:NextInteger(2, 3) do
		local size = 1.6 + rng:NextNumber() * 2.6
		local offset = if i == 1
			then Vector3.zero
			else Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * 4
		deco({
			Name = "Brush",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(base + offset + Vector3.new(0, size * 0.12, 0)),
			Color = jitter(rng, pick(rng, BRUSH), 0.2),
			Material = Enum.Material.LeafyGrass,
			Parent = m,
		})
	end
	return m
end

-- Old cut stump, sometimes with its fallen top lying beside it.
function Nature.stump(parent: Instance, base: Vector3, rng: Random)
	local mesh = meshTree(parent, base + Vector3.new(0, 0.3, 0), rng, "stump", 1.6 + rng:NextNumber() * 1.8, 4)
	if mesh then
		mesh.Name = "Stump"
		return mesh
	end
	local m = Build.model("Stump", parent)
	local d = 1.8 + rng:NextNumber() * 1.6
	local h = 1.2 + rng:NextNumber() * 2
	local color = pick(rng, DEAD_BARK)
	Build.part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h + 0.8, d, d),
		CFrame = CFrame.new(base + Vector3.new(0, h / 2 - 0.4, 0))
			* CFrame.Angles(0, rng:NextNumber() * 6, math.rad(90) + (rng:NextNumber() - 0.5) * 0.15),
		Color = color,
		Material = Enum.Material.Wood,
		Parent = m,
	})
	if rng:NextNumber() < 0.3 then
		local yaw = rng:NextNumber() * math.pi * 2
		local dir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
		local a = base + dir * (d * 0.8) + Vector3.new(0, d * 0.35, 0)
		limb(m, a, a + dir * (6 + rng:NextNumber() * 6), d * 0.8, color)
	end
	return m
end

-- Fallen trunk lying across the forest floor, with its root plate and a couple of stubs.
function Nature.fallenLog(parent: Instance, base: Vector3, rng: Random, scale: number?)
	local s = (scale or 1) * (0.8 + rng:NextNumber() * 0.5)
	do
		-- A mesh log, scaled to length, turned at random and sunk a little into the floor.
		local list = treeTemplates("log")
		if #list > 0 then
			local template = list[rng:NextInteger(1, #list)]
			local m = template:Clone()
			local len = (14 + rng:NextNumber() * 12) * s
			local k = len / ((template:GetAttribute("Length") :: number?) or 14)
			m:ScaleTo(k)
			local h = ((template:GetAttribute("Height") :: number?) or 3) * k
			m:PivotTo(
				CFrame.new(base - Vector3.new(0, h * 0.22, 0))
					* CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0)
					* CFrame.Angles(0, 0, (rng:NextNumber() - 0.5) * 0.06)
			)
			m.Name = "FallenLog"
			m.Parent = parent
			return m
		end
	end
	local m = Build.model("FallenLog", parent)
	local color = pick(rng, DEAD_BARK)
	local len = (14 + rng:NextNumber() * 12) * s
	local d = (1.5 + rng:NextNumber() * 1.1) * s
	local yaw = rng:NextNumber() * math.pi * 2
	local dir = Vector3.new(math.cos(yaw), (rng:NextNumber() - 0.5) * 0.06, math.sin(yaw)).Unit
	local a = base + Vector3.new(0, d * 0.36, 0)
	local b = a + dir * len
	limb(m, a, b, d, color, { Name = "Log" })
	-- Root plate: a ragged disc of earth and roots at the base end.
	local plateD = d * 2.6
	Build.part({
		Name = "RootPlate",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.9, plateD, plateD),
		CFrame = CFrame.lookAt(a, a + dir) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(-0.3, plateD * 0.18, 0),
		Color = Color3.fromRGB(46, 39, 32),
		Material = Enum.Material.Ground,
		CanCollide = false,
		Parent = m,
	})
	for _ = 1, rng:NextInteger(1, 2) do
		local p = a:Lerp(b, 0.3 + rng:NextNumber() * 0.6)
		local side = Vector3.new(-dir.Z, 0, dir.X) * (if rng:NextNumber() < 0.5 then 1 else -1)
		local sdir = (side + Vector3.new(0, 0.8 + rng:NextNumber(), 0)).Unit
		limb(m, p, p + sdir * (2 + rng:NextNumber() * 3) * s, d * 0.28, color, {
			CanCollide = false,
			CanQuery = false,
		})
	end
	return m
end

-- A bush was those balls and no more. Its look as a shrub (the lumps of leaf over the balls,
-- the green, the blossom) is Neighborhood/GreenLooks.bush, under Shared.CareerLooks' switch
-- (kind "bush"): it adds to the bush built here and takes nothing from it, with dice of its own.
-- Required when the first bush is planted, not when this file loads: that module is the
-- town's, this one every map's.
local greenLooks: any = nil
local function shrub(m: Model, base: Vector3)
	if greenLooks == nil then
		local ok, mod = pcall(require, script.Parent.Parent.Nights.Career.Neighborhood.GreenLooks)
		greenLooks = if ok then mod else false
	end
	if greenLooks then
		greenLooks.bush(m, base)
	end
end

-- A bush the player can crouch inside to hide. Non-collidable. The parts with a positive
-- "Radius" attribute are the hide volumes; small decorative clumps carry Radius 0.
function Nature.bush(parent: Instance, base: Vector3, rng: Random, hideable: boolean?)
	local m = Build.model("Bush", parent)
	local leaf = pick(rng, LEAF)
	local count = rng:NextInteger(2, 3)
	for i = 1, count do
		local size = 6 + rng:NextNumber() * 3
		local offset = if i == 1
			then Vector3.zero
			else Vector3.new(rng:NextNumber() - 0.5, 0, rng:NextNumber() - 0.5) * 5
		local p = Build.part({
			Name = "Leaves",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(base + offset + Vector3.new(0, size * 0.28, 0)),
			Color = jitter(rng, leaf, 0.16),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = true,
			Parent = m,
		})
		p:SetAttribute("Radius", size / 2)
	end
	-- Lumpier outline: a few smaller clumps around the edge (decorative only).
	for _ = 1, rng:NextInteger(1, 3) do
		local a = rng:NextNumber() * math.pi * 2
		local size = 2.5 + rng:NextNumber() * 2.5
		local p = Build.part({
			Name = "Clump",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(size, size, size),
			CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 4, size * 0.2, math.sin(a) * 4)),
			Color = jitter(rng, leaf, 0.25),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CastShadow = false,
			Parent = m,
		})
		p:SetAttribute("Radius", 0)
	end
	shrub(m, base)
	if hideable ~= false then
		CollectionService:AddTag(m, Config.Tags.Bush)
	end
	return m
end

-- A lone rock was one box, a little tilted: a flat slab lying in the grass. With ROCK_FACETS
-- (2026-12-14, the owner's look over the game "to ensure it looks good and not too blocky or
-- simplistic") three more boxes of the same stone are turned every which way through its middle,
-- each a little smaller, so its outline is a boulder's: corners and faces at odd angles. They are
-- drawn with dice of their own (seeded from where it lies): the caller's stay as they were, and
-- false is the old rock exactly. The first box is still the one returned.
local ROCK_FACETS = true

function Nature.rock(parent: Instance, base: Vector3, rng: Random)
	local size = 2 + rng:NextNumber() * 5
	local main = Build.part({
		Name = "Rock",
		Size = Vector3.new(size * (1 + rng:NextNumber()), size, size * (1 + rng:NextNumber())),
		CFrame = CFrame.new(base + Vector3.new(0, size * 0.25, 0))
			* CFrame.Angles(rng:NextNumber() * 0.5, rng:NextNumber() * 6, rng:NextNumber() * 0.5),
		Color = jitter(rng, pick(rng, STONE), 0.15),
		Material = if rng:NextNumber() < 0.5 then Enum.Material.Slate else Enum.Material.Rock,
		Parent = parent,
	})
	if ROCK_FACETS then
		local own = Random.new(math.floor(base.X * 31 + base.Z * 17) % 1000003)
		local s = main.Size
		for _ = 1, 3 do
			local k = 0.62 + own:NextNumber() * 0.26
			Build.part({
				Name = "Rock",
				-- (taller for its width than the slab: it stands up through its top)
				Size = Vector3.new(s.X * k, math.min(s.Y * (0.9 + own:NextNumber() * 0.5), s.X * k), s.Z * k),
				CFrame = main.CFrame
					* CFrame.new((own:NextNumber() - 0.5) * s.X * 0.3, s.Y * 0.08, (own:NextNumber() - 0.5) * s.Z * 0.3)
					* CFrame.Angles(
						(own:NextNumber() - 0.5) * 1.3,
						own:NextNumber() * math.pi,
						(own:NextNumber() - 0.5) * 1.3
					),
				Color = jitter(own, main.Color, 0.08),
				Material = main.Material,
				Parent = parent,
			})
		end
	end
	return main
end

-- A small outcrop: one big boulder with smaller ones leaning on it.
function Nature.rockCluster(parent: Instance, base: Vector3, rng: Random)
	local m = Build.model("Outcrop", parent)
	local big = 4 + rng:NextNumber() * 5
	local color = pick(rng, STONE)
	Build.part({
		Name = "Rock",
		Size = Vector3.new(big * (1.1 + rng:NextNumber() * 0.6), big * 0.8, big),
		CFrame = CFrame.new(base + Vector3.new(0, big * 0.2, 0))
			* CFrame.Angles(rng:NextNumber() * 0.4, rng:NextNumber() * 6, rng:NextNumber() * 0.4),
		Color = jitter(rng, color, 0.12),
		Material = Enum.Material.Slate,
		Parent = m,
	})
	for _ = 1, rng:NextInteger(1, 3) do
		local a = rng:NextNumber() * math.pi * 2
		local sz = big * (0.3 + rng:NextNumber() * 0.35)
		Build.part({
			Name = "Rock",
			Size = Vector3.new(sz * 1.3, sz, sz),
			CFrame = CFrame.new(base + Vector3.new(math.cos(a) * big * 0.7, sz * 0.25, math.sin(a) * big * 0.7))
				* CFrame.Angles(rng:NextNumber() * 0.8, rng:NextNumber() * 6, rng:NextNumber() * 0.8),
			Color = jitter(rng, color, 0.2),
			Material = Enum.Material.Rock,
			Parent = m,
		})
	end
	return m
end

export type LanternOptions = {
	shadows: boolean?,
	brightness: number?,
	flicker: number?,
	halo: boolean?,
}

-- Hurricane lantern: metal base and cap, four corner posts, a glass chimney and a flame
-- (the "Glow" part) carrying a warm PointLight that the client flickers ("FlameLight" tag).
function Nature.lantern(parent: Instance, cf: CFrame, color: Color3?, range: number?, opts: LanternOptions?)
	local o = opts or {}
	local flameColor = color or Color3.fromRGB(255, 170, 80)
	local metal = Color3.fromRGB(32, 30, 28)
	local m = Build.model("Lantern", parent)
	local function metalPart(size: Vector3, offset: CFrame)
		return Build.part({
			Size = size,
			CFrame = cf * offset,
			Color = metal,
			Material = Enum.Material.Metal,
			CastShadow = false,
			Parent = m,
		})
	end
	metalPart(Vector3.new(0.9, 0.16, 0.9), CFrame.new(0, 0.08, 0))
	metalPart(Vector3.new(0.9, 0.14, 0.9), CFrame.new(0, 1.12, 0))
	metalPart(Vector3.new(0.5, 0.18, 0.5), CFrame.new(0, 1.28, 0))
	for _, x in { -0.38, 0.38 } do
		for _, z in { -0.38, 0.38 } do
			metalPart(Vector3.new(0.07, 1, 0.07), CFrame.new(x, 0.6, z))
		end
	end
	metalPart(Vector3.new(0.06, 0.55, 0.06), CFrame.new(0, 1.62, 0))
	Build.part({
		Name = "Glass",
		Size = Vector3.new(0.62, 0.86, 0.62),
		CFrame = cf * CFrame.new(0, 0.6, 0),
		Color = flameColor:Lerp(Color3.new(1, 1, 1), 0.5),
		Material = Enum.Material.Glass,
		Transparency = 0.55,
		CastShadow = false,
		CanCollide = false,
		Parent = m,
	})
	local flame = Build.part({
		Name = "Glow",
		Size = Vector3.new(0.2, 0.42, 0.2),
		CFrame = cf * CFrame.new(0, 0.52, 0),
		Color = flameColor,
		Material = Enum.Material.Neon,
		CastShadow = false,
		CanCollide = false,
		Parent = m,
	})
	local light = Build.new("PointLight", {
		Name = "LanternLight",
		Color = flameColor,
		Range = range or 20,
		Brightness = o.brightness or 1.5,
		Shadows = o.shadows ~= false,
		Parent = flame,
	})
	light:SetAttribute("Flicker", o.flicker or 0.14)
	CollectionService:AddTag(light, "FlameLight")
	if o.halo ~= false then
		-- A soft glowing haze around the flame, so the lantern blooms in the fog.
		Build.new("ParticleEmitter", {
			Name = "Halo",
			Texture = "rbxasset://textures/particles/smoke_main.dds",
			Color = ColorSequence.new(flameColor),
			LightEmission = 1,
			LightInfluence = 0,
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.6),
				NumberSequenceKeypoint.new(1, 4.2),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.4, 0.9),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Lifetime = NumberRange.new(2.5, 3.5),
			Rate = 1.6,
			Speed = NumberRange.new(0, 0.15),
			Rotation = NumberRange.new(0, 360),
			RotSpeed = NumberRange.new(-10, 10),
			LockedToPart = true,
			Parent = flame,
		})
	end
	return m
end

return Nature
