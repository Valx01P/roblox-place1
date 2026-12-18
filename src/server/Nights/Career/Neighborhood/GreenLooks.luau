-- ModuleScript → Server.Nights.Career.Neighborhood.GreenLooks
-- The new looks of the town's GREENERY and of the last plain pieces out of doors (2026-12-18):
-- bushes, hedges, the park's beds and playground, the party's fire pit, and what stands in the
-- field beyond the town. The owner: "we dont want just simple 3d shapes everywhere of cylinders,
-- spheres or squares", and of all the assets, "ensure it looks good and not too blocky or
-- simplistic". A bush was two or three balls; a hedge a row of boxes.
--
-- THE SWITCH is Shared.CareerLooks' NEW_HOUSE_PROPS, as Neighborhood/OutLooks': with it off
-- nothing here builds anything. Each piece has a kind of its own for Looks.OLD_PROPS (in quotes
-- at each function): listed there, that piece alone is the build it was. The rules are OutLooks':
--   • what collided still collides, the same size in the same place, and nothing more does:
--     everything added is a detail (Parts.deco: no collisions, no rays, no touches, no shadow);
--   • NO DRAWS from a builder's dice: what varies a piece is drawn from dice of its own, seeded
--     from where it stands (Parts.own, `diceAt`), so nothing else in the town moves;
--   • one Model a piece (attribute PropLook = "build"), nothing invisible in it and no tag on it.
--     A hedge's leaves are the exception: Career/Hedges cuts a car's gap out of a hedge by its
--     part's own children, so they are that part's children, as its leaf blocks were;
--   • a lit part stays the part it was; a thing a car knocks down keeps its Model;
--   • nothing lettered, no marks, nothing regulated.
--
-- GREENERY IS ALSO COVER. A bush is where a player hides (Map/Nature tags it, server/Survivors
-- reads its balls): the balls stay the parts they were, where they were, as big as they were,
-- still opaque, and all that is added lies in a Model of its own inside the bush, where
-- Survivors does not look. Parts.standClear slides a planted bush off a wall by every part in
-- it: each part added lies, on plan, inside one of the old balls' circles, so a bush is slid
-- exactly as the old one was and stands where it stood.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Looks = require(ReplicatedStorage.Shared.CareerLooks)
local Parts = require(script.Parent.Parts)

local M = Parts.M
local deco = Parts.deco

local GreenLooks = {}

local GRASS = M.Grass
local SMOOTH = M.SmoothPlastic

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- Dice of a piece's own, from where it stands on the ground.
local function diceAt(p: Vector3): Random
	return Random.new(math.floor(p.X * 31 + p.Z * 17) % 1000003)
end

local function shade(c: Color3, k: number): Color3
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

local function jitter(rng: Random, c: Color3, amount: number): Color3
	return shade(c, 1 + (rng:NextNumber() - 0.5) * amount)
end

-- A cushion: a ball `d` across pressed to `tall` high (a round mesh on a part), upright.
local function cushion(
	m: Instance,
	at: Vector3,
	d: number,
	tall: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local p = deco(m, Vector3.new(d, tall, d), CFrame.new(at), color, material, { Name = name })
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	return p
end

-- Bushes (Map/Nature.bush) ---------------------------------------------------------------------------------------

-- What a shrub is: the green in its shade and the green of this year's growth at its top.
local SHRUBS = {
	{ body = Color3.fromRGB(38, 58, 36), tip = Color3.fromRGB(62, 88, 48) },
	{ body = Color3.fromRGB(34, 54, 40), tip = Color3.fromRGB(52, 82, 58) },
	{ body = Color3.fromRGB(44, 60, 32), tip = Color3.fromRGB(76, 92, 46) },
	{ body = Color3.fromRGB(32, 50, 34), tip = Color3.fromRGB(56, 84, 46) },
}
local BLOSSOMS = {
	Color3.fromRGB(222, 214, 232),
	Color3.fromRGB(232, 226, 206),
	Color3.fromRGB(214, 160, 180),
	Color3.fromRGB(164, 180, 222),
}
local BUSH = {
	-- (a lobe is a round mesh, 432 triangles whatever its size: these counts are the bush's cost,
	-- so its lobes are few and big)
	upper = { 3, 4 }, -- lobes round a ball's shoulders...
	crown = { 1, 2 }, -- ...and on its top
	flowering = 0.35, -- of the bushes are in flower
	blossoms = { 22, 34 },
}

type Lump = { c: Vector3, r: number, k: number }

-- "bush": a shrub where there were two or three balls. `m` is the bush Map/Nature has just
-- built (its hide balls "Leaves", its small "Clump" balls), `base` the ground under it. The
-- balls stay what they were and are the inside of the shrub; out of each grow lobes of leaf,
-- big ones off its shoulders, one or two over its top (a shrub grows up: a lobe may stand well
-- over the ball) and two or three at its foot (where a ball curved away under itself and looked
-- set down on the grass), so the outline is a shrub's and no ball's; the green goes from deep
-- shade at the foot to this year's growth at the top; one bush in three is in flower. All of
-- it in a Model of its own inside the bush.
-- (Every lobe is upright and round on plan: Parts.standClear may turn a bush a quarter turn,
-- and it turns where its parts stand, not the parts. And every lobe lies, on plan, inside the
-- ball it grows from.)
function GreenLooks.bush(m: Model, base: Vector3): boolean
	if not Looks.prop("bush") then
		return false
	end
	local own = diceAt(base)
	type Old = { part: BasePart, c: Vector3, r: number, hide: boolean }
	local olds: { Old } = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local radius = p:GetAttribute("Radius")
			table.insert(olds, {
				part = p,
				c = p.Position,
				r = p.Size.X / 2,
				hide = typeof(radius) == "number" and radius > 0,
			})
		end
	end
	if #olds == 0 then
		return false
	end
	local kind = SHRUBS[own:NextInteger(1, #SHRUBS)]
	local look = piece("Bush", m) -- (named as the bush: a blast and the nuke take its parts as the bush's)
	-- Whether a part `r` across on plan, its middle at `p`, lies inside one old ball's circle
	-- (what Parts.standClear needs of it: see the header).
	local function fits(p: Vector3, r: number): boolean
		for _, b in olds do
			local dx, dz = p.X - b.c.X, p.Z - b.c.Z
			if math.sqrt(dx * dx + dz * dz) + r <= b.r then
				return true
			end
		end
		return false
	end
	-- (how deep a point lies inside another ball than `b`: none, 0)
	local function buried(b: Old, p: Vector3): number
		local deep = 0
		for _, o in olds do
			if o ~= b then
				deep = math.max(deep, o.r - (p - o.c).Magnitude)
			end
		end
		return deep
	end
	for _, b in olds do
		b.part.Material = GRASS
		b.part.Color = jitter(own, kind.body, 0.12)
	end
	local lumps: { Lump } = {}
	local function grow(b: Old, c: Vector3, s: number, tall: number, t: number)
		if not fits(c, s / 2) or buried(b, c) > s * 0.42 then
			return
		end
		local color = jitter(own, kind.body:Lerp(kind.tip, math.clamp(t, 0, 1)), 0.1)
		cushion(look, c, s, tall, color, GRASS, "Leaves")
		table.insert(lumps, { c = c, r = s / 2, k = tall / s })
	end
	-- A lobe `s` across and `tall` high growing out of ball `b` along (az, el), standing
	-- `proud` of the ball there; drawn in, on plan, to stay inside the ball's edge. `t` is its
	-- green, from the shade's (0) to new growth's (1).
	local function lobe(b: Old, az: number, el: number, proud: number, s: number, tall: number, t: number)
		local out = (b.r + proud - s / 2) * math.cos(el)
		local reach = math.clamp(out, 0, math.max(0, b.r - s / 2 - 0.01))
		local up = (b.r + proud) * math.sin(el) - tall / 2
		grow(b, Vector3.new(b.c.X + math.cos(az) * reach, b.c.Y + up, b.c.Z + math.sin(az) * reach), s, tall, t)
	end
	for _, b in olds do
		local d = b.r * 2
		local a0 = own:NextNumber() * math.pi * 2
		-- Its foot: a ball curved away under itself and looked set down on the grass. A drum of
		-- leaf from the ground to the ball's widest, as wide: the shrub comes down to the ground.
		local low = base.Y - 0.15
		if b.c.Y - low > 0.3 then
			deco(
				look,
				Vector3.new(b.c.Y - low, d * 0.992, d * 0.992),
				CFrame.new(b.c.X, (b.c.Y + low) / 2, b.c.Z) * CFrame.Angles(0, 0, math.rad(90)),
				b.part.Color,
				GRASS,
				{ Name = "Leaves", Shape = Enum.PartType.Cylinder }
			)
		end
		if b.hide then
			local n = own:NextInteger(BUSH.upper[1], BUSH.upper[2])
			for k = 1, n do
				local az = a0 + (k + own:NextNumber(-0.25, 0.25)) / n * math.pi * 2
				local el = math.rad(own:NextNumber(38, 58))
				local s = d * own:NextNumber(0.44, 0.58)
				lobe(
					b,
					az,
					el,
					d * own:NextNumber(0.07, 0.13),
					s,
					s * own:NextNumber(0.9, 1.2),
					own:NextNumber(0.3, 0.6)
				)
			end
			n = own:NextInteger(BUSH.crown[1], BUSH.crown[2])
			for k = 1, n do
				local az = a0 + 1 + (k + own:NextNumber(-0.3, 0.3)) / n * math.pi * 2
				local el = math.rad(own:NextNumber(68, 88))
				local s = d * own:NextNumber(0.38, 0.5)
				lobe(
					b,
					az,
					el,
					d * own:NextNumber(0.08, 0.17),
					s,
					s * own:NextNumber(0.9, 1.25),
					own:NextNumber(0.6, 1)
				)
			end
		else
			-- (one of the small clumps: a lobe over it)
			local s = d * own:NextNumber(0.6, 0.78)
			lobe(
				b,
				a0,
				math.rad(own:NextNumber(50, 80)),
				d * own:NextNumber(0.1, 0.2),
				s,
				s * own:NextNumber(0.9, 1.15),
				0.3
			)
		end
	end
	-- In flower: small blossoms on the outside of the shrub (where a line out of a ball's middle
	-- leaves the last of its balls and lobes).
	if own:NextNumber() < BUSH.flowering then
		local tint = BLOSSOMS[own:NextInteger(1, #BLOSSOMS)]
		local function surface(from: Vector3, dir: Vector3): Vector3?
			local best = 0
			-- (a round thing `r` across on plan at `c`, its height `k` of its width)
			local function try(c: Vector3, r: number, k: number)
				local squash = Vector3.new(1, 1 / k, 1)
				local oc = (from - c) * squash
				local d = dir * squash
				local a, bq = d:Dot(d), oc:Dot(d)
				local disc = bq * bq - a * (oc:Dot(oc) - r * r)
				if disc >= 0 then
					best = math.max(best, (-bq + math.sqrt(disc)) / a)
				end
			end
			for _, b in olds do
				try(b.c, b.r, 1)
			end
			for _, l in lumps do
				try(l.c, l.r, l.k)
			end
			return if best > 0 then from + dir * best else nil
		end
		local want = own:NextInteger(BUSH.blossoms[1], BUSH.blossoms[2])
		local made, tries = 0, 0
		while made < want and tries < want * 6 do
			tries += 1
			local b = olds[own:NextInteger(1, #olds)]
			local az = own:NextNumber() * math.pi * 2
			local el = math.rad(own:NextNumber(8, 82))
			local dir = Vector3.new(math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el))
			local p = surface(b.c, dir)
			local s = own:NextNumber(0.09, 0.15)
			if p and p.Y > base.Y + 0.8 and fits(p, s) then
				deco(
					look,
					Vector3.new(s, s, s),
					CFrame.new(p)
						* CFrame.Angles(own:NextNumber(0, 6.28), own:NextNumber(0, 6.28), own:NextNumber(0, 6.28)),
					jitter(own, tint, 0.08),
					SMOOTH,
					{ Name = "Blossom" }
				)
				made += 1
			end
		end
	end
	return true
end

-- Hedges (Neighborhood's, LandmarkKit.hedge's) -------------------------------------------------------------------

local BARK = Color3.fromRGB(44, 36, 29)

-- "hedge": a clipped hedge where there was a row of leaf blocks on a box. `hedge` is the box
-- (named Hedge: it collides, a car cuts its way through it, Career/Hedges), and it stays the
-- part it was, its colour and its material too (what a car tears out of it is made of them):
-- the inside of the hedge, seen at its foot and where a car has been through. Along it,
-- a length at a time: a body of leaf standing proud of both faces, a rounded top as wide as the
-- body and over the box's corners (a hedge clipped to a loaf, not to a box), and thin stems at
-- its foot under the leaves' overhang; each length a little wider, taller and a shade off its
-- neighbours. Its ends are cut flat, as a clipped hedge's are. All children of the box, as the
-- old leaf blocks were, and none longer than its own length of hedge (a car's gap takes the
-- leaves over it: Career/Hedges). Kept old: Parts.hedgeClumps' blocks.
function GreenLooks.hedge(hedge: Part)
	if not Looks.prop("hedge") then
		Parts.hedgeClumps(hedge)
		return
	end
	local size = hedge.Size
	local alongX = size.X > size.Z
	local len = if alongX then size.X else size.Z
	local w = if alongX then size.Z else size.X
	local h = size.Y
	local own = diceAt(hedge.Position)
	local green = hedge.Color
	local cf = hedge.CFrame
	-- (u along the hedge, y up from its middle, v across it)
	local function at(u: number, y: number, v: number): CFrame
		return cf * (if alongX then CFrame.new(u, y, v) else CFrame.new(v, y, u))
	end
	-- (a part's size from its length along the hedge, its height and its width across)
	local function sized(l: number, t: number, a: number): Vector3
		return if alongX then Vector3.new(l, t, a) else Vector3.new(a, t, l)
	end
	-- (a cylinder lying along the hedge: its axis is its own X)
	local lying = if alongX then CFrame.identity else CFrame.Angles(0, math.rad(90), 0)
	local n = math.max(1, math.floor(len / math.max(2.6, w * 1.3) + 0.5))
	local each = len / n
	for i = 1, n do
		local u = -len / 2 + (i - 0.5) * each
		local wide = w + 0.5 + own:NextNumber() * 0.3
		local radius = wide / 2
		-- (the roll's middle, as low as keeps the box's top corners inside it)
		local mid = h / 2 - (math.sqrt(radius * radius - w * w / 4) - 0.05)
		local foot = -h / 2 + math.min(0.5, h * 0.16) + own:NextNumber() * 0.16
		local turn = CFrame.Angles(0, math.rad((own:NextNumber() - 0.5) * 3), 0)
		local tone = jitter(own, green, 0.16)
		-- (a hair longer than its length of hedge: no line of the box between two, none at an end)
		local long = each + 0.06
		deco(hedge, sized(long, mid - foot, wide), at(u, (mid + foot) / 2, 0) * turn, tone, GRASS, { Name = "Leaves" })
		deco(
			hedge,
			Vector3.new(long, wide, wide),
			at(u, mid, 0) * turn * lying,
			shade(tone, 1.1),
			GRASS,
			{ Name = "Leaves", Shape = Enum.PartType.Cylinder }
		)
		-- stems at the foot, under the overhang: here and there, thin, leaning
		for _, side in { -1, 1 } do
			for _ = 1, own:NextInteger(0, 1) do
				local stemH = foot + h / 2 + 0.3
				local d = 0.1 + own:NextNumber() * 0.08
				deco(
					hedge,
					Vector3.new(d, stemH, d),
					at(
						u + (own:NextNumber() - 0.5) * each * 0.9,
						-h / 2 + stemH / 2 - 0.05,
						side * (w / 2 + 0.03 + d / 2)
					)
						* CFrame.Angles(
							math.rad((own:NextNumber() - 0.5) * 30),
							own:NextNumber() * 3,
							math.rad((own:NextNumber() - 0.5) * 30)
						),
					jitter(own, BARK, 0.2),
					M.Wood,
					{ Name = "Stem" }
				)
			end
		end
	end
end

return GreenLooks
