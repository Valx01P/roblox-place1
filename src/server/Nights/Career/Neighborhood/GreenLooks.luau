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

-- The park's flower beds (Neighborhood's flowerBed) -------------------------------------------------------------

local SOIL = Color3.fromRGB(54, 44, 36)
local STALK = Color3.fromRGB(62, 88, 50)
local EYE = Color3.fromRGB(190, 150, 56)

-- (a part whose own +Y, or a cylinder whose own +X, its axis, lies along `d` at `at`)
local function along(at: Vector3, d: Vector3, cylinder: boolean): CFrame
	local cf = CFrame.lookAt(at, at + d)
	return cf * (if cylinder then CFrame.Angles(0, math.rad(90), 0) else CFrame.Angles(math.rad(-90), 0, 0))
end

export type Plant = { at: Vector3, size: number, leaf: Color3, flowers: { { at: Vector3, color: Color3 } } }

-- "flowerbed": a planted bed where there were five leaf balls with two small balls on each.
-- `m` is the bed (its eight lengths of curb stay as they are: they collide), `at` its middle on
-- the ground, `radius` out to the curb, `stone` the curb's colour, `plants` what the bed's own
-- dice planted (where, how big, which colours). The curb takes a coping stone on each length and
-- a capped pier at each corner; the soil is mounded; each plant is a cushion of leaf with
-- flowers standing out of it on stalks, daisies (a disc and its eye) or spikes, in the colours
-- drawn for it. Kept old: the balls.
function GreenLooks.flowerBed(m: Model, at: Vector3, radius: number, stone: Color3, plants: { Plant }): boolean
	if not Looks.prop("flowerbed") then
		return false
	end
	local own = diceAt(at)
	local look = piece("Planting", m)
	local middle = at + Vector3.new(0, 0.25, 0)
	for i = 0, 7 do
		local a = i * math.pi / 4
		local cf = CFrame.lookAt(middle + Vector3.new(math.cos(a) * radius, 0, math.sin(a) * radius), middle)
		deco(
			look,
			Vector3.new(3.66, 0.14, 0.8),
			cf * CFrame.new(0, 0.42, 0),
			jitter(own, shade(stone, 1.07), 0.06),
			M.Concrete,
			{
				Name = "Coping",
			}
		)
		local b = a + math.pi / 8
		local reach = radius / math.cos(math.pi / 8) - 0.12
		local corner = at + Vector3.new(math.cos(b) * reach, 0, math.sin(b) * reach)
		local turn = CFrame.lookAt(corner, Vector3.new(at.X, corner.Y, at.Z))
		deco(look, Vector3.new(0.8, 0.9, 0.8), turn * CFrame.new(0, 0.4, 0), jitter(own, stone, 0.08), M.Concrete, {
			Name = "Pier",
		})
		deco(
			look,
			Vector3.new(0.96, 0.12, 0.96),
			turn * CFrame.new(0, 0.91, 0),
			jitter(own, shade(stone, 1.07), 0.06),
			M.Concrete,
			{ Name = "PierCap" }
		)
	end
	-- the soil, mounded: a little under a stud high at the bed's middle
	local span, rise = (radius - 0.42) * 2, 0.8
	cushion(look, at - Vector3.new(0, 0.05, 0), span, rise * 2, SOIL, M.Ground, "Soil")
	local function soilAt(x: number, z: number): Vector3
		local r = math.sqrt((x - at.X) ^ 2 + (z - at.Z) ^ 2) / (span / 2)
		return Vector3.new(x, at.Y - 0.05 + rise * math.sqrt(math.max(0, 1 - r * r)), z)
	end
	for i, plant in plants do
		local s = plant.size
		local foot = soilAt(plant.at.X, plant.at.Z)
		local spikes = i % 2 == 0
		cushion(
			look,
			foot + Vector3.new(0, s * 0.16, 0),
			s * (if spikes then 1.05 else 1.3),
			s * (if spikes then 0.56 else 0.66),
			jitter(own, shade(plant.leaf, 1.15), 0.1),
			GRASS,
			"Leaves"
		)
		local n = own:NextInteger(5, 7)
		local a0 = own:NextNumber() * math.pi * 2
		for k = 1, n do
			local az = a0 + (k + own:NextNumber(-0.3, 0.3)) / n * math.pi * 2
			local out = Vector3.new(math.cos(az), 0, math.sin(az))
			local lean = math.rad(if spikes then own:NextNumber(3, 16) else own:NextNumber(8, 30))
			local d = out * math.sin(lean) + Vector3.new(0, math.cos(lean), 0)
			local from = foot + out * (s * own:NextNumber(0.08, 0.34)) + Vector3.new(0, s * 0.2, 0)
			local long = s * (if spikes then own:NextNumber(0.75, 1.2) else own:NextNumber(0.42, 0.78))
			local tint = jitter(own, plant.flowers[(k % #plant.flowers) + 1].color, 0.1)
			if spikes then
				-- a spike: a stalk, the flowers up its top half, a thinner tip
				deco(
					look,
					Vector3.new(0.07, long * 0.55, 0.07),
					along(from + d * (long * 0.275), d, false),
					STALK,
					SMOOTH,
					{
						Name = "Stalk",
					}
				)
				deco(look, Vector3.new(long * 0.4, 0.22, 0.22), along(from + d * (long * 0.7), d, true), tint, SMOOTH, {
					Name = "Flower",
					Shape = Enum.PartType.Cylinder,
				})
				deco(
					look,
					Vector3.new(long * 0.16, 0.13, 0.13),
					along(from + d * (long * 0.96), d, true),
					shade(tint, 1.12),
					SMOOTH,
					{ Name = "Flower", Shape = Enum.PartType.Cylinder }
				)
			else
				-- a daisy: a stalk, a disc of petals facing up and out, its eye
				local head = from + d * long
				local across = s * own:NextNumber(0.2, 0.3)
				deco(look, Vector3.new(0.07, long, 0.07), along(from + d * (long / 2), d, false), STALK, SMOOTH, {
					Name = "Stalk",
				})
				deco(look, Vector3.new(0.09, across, across), along(head, d, true), tint, SMOOTH, {
					Name = "Flower",
					Shape = Enum.PartType.Cylinder,
				})
				deco(
					look,
					Vector3.new(0.13, across * 0.4, across * 0.4),
					along(head + d * 0.02, d, true),
					EYE,
					SMOOTH,
					{ Name = "FlowerEye", Shape = Enum.PartType.Cylinder }
				)
			end
		end
	end
	return true
end

-- The park's playground (Neighborhood's playground) -------------------------------------------------------------

local FOOTING = Color3.fromRGB(122, 120, 114)
local RUBBER = Color3.fromRGB(30, 30, 32)

export type Playground = {
	cf: CFrame, -- its own frame (the swing set, the slide and the seesaw stand in it)
	steel: Color3, -- its paint
	swing: CFrame, -- the swing set: an A-frame at x = ±legX (feet at z = ±legZ), the bar at barY
	legX: number,
	legZ: number,
	barY: number,
	seats: { { x: number, y: number } }, -- its seats: where on the bar, how high (chains at x ± chainX)
	chainX: number,
	slide: CFrame, -- the slide: posts at ±post, the deck at deckY, the chute from chute0 to chute1
	post: number,
	deckY: number,
	chute0: Vector3,
	chute1: Vector3,
	seesaw: CFrame, -- the seesaw's pivot on the ground; its plank's frame
	plank: CFrame,
	plankLong: number,
}

-- "playground": the fittings of a playground that was 22 plain bars and boards. Everything it
-- had stays (it collides: the legs, the bar, the seats, the posts, the deck, the ladder, the
-- chute, the seesaw); `g` says where Neighborhood stood it. Added: a concrete footing under
-- every leg and post; the swing set's cross ties, apex plates, bar caps, the clamps and
-- shackles its chains hang from, links down the chains, a rolled edge front and back of each
-- seat; the slide's deck frame, post caps, a middle rail and bars each side, a grab bar over
-- the chute's top, the braces under the deck, a prop under the chute and its run-out; the
-- seesaw's side plates and axle, a handle and a seat pad each end, a tyre sunk under each.
function GreenLooks.playground(m: Model, g: Playground): boolean
	if not Looks.prop("playground") then
		return false
	end
	local look = piece("Fittings", m)
	local steel = g.steel
	local dark = shade(steel, 0.62)
	local function at(c: CFrame, x: number, y: number, z: number): Vector3
		return (c * CFrame.new(x, y, z)).Position
	end
	local function bar(a: Vector3, b: Vector3, w: number, color: Color3, name: string): Part
		return deco(
			look,
			Vector3.new(w, w, (b - a).Magnitude),
			CFrame.lookAt((a + b) / 2, b),
			color,
			M.Metal,
			{ Name = name }
		)
	end
	local function footing(p: Vector3)
		deco(look, Vector3.new(0.3, 1.1, 1.1), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), FOOTING, M.Concrete, {
			Name = "Footing",
			Shape = Enum.PartType.Cylinder,
		})
	end
	-- The swing set.
	local sw = g.swing
	local tieY = 3
	for _, sx in { -1, 1 } do
		local x = sx * g.legX
		for _, sz in { -1, 1 } do
			footing(at(sw, x, 0.05, sz * g.legZ))
		end
		-- (a leg runs from (-0.3, ±legZ) to (barY, 0): where it is at the tie's height)
		local z = g.legZ * (1 - (tieY + 0.3) / (g.barY + 0.3))
		bar(at(sw, x, tieY, -z - 0.1), at(sw, x, tieY, z + 0.1), 0.2, steel, "Tie")
		deco(
			look,
			Vector3.new(0.46, 0.8, 1.1),
			sw * CFrame.new(x, g.barY - 0.16, 0),
			dark,
			M.Metal,
			{ Name = "ApexPlate" }
		)
		deco(
			look,
			Vector3.new(0.16, 0.56, 0.56),
			sw * CFrame.new(sx * (g.legX + 0.28), g.barY, 0),
			dark,
			M.Metal,
			{ Name = "BarCap", Shape = Enum.PartType.Cylinder }
		)
	end
	for _, seat in g.seats do
		for _, sx in { -1, 1 } do
			local x = seat.x + sx * g.chainX
			deco(look, Vector3.new(0.26, 0.56, 0.56), sw * CFrame.new(x, g.barY, 0), dark, M.Metal, { Name = "Clamp" })
			deco(
				look,
				Vector3.new(0.14, 0.34, 0.2),
				sw * CFrame.new(x, g.barY - 0.42, 0),
				FOOTING,
				M.Metal,
				{ Name = "Shackle" }
			)
			-- links down the chain, every other one turned
			local top, bottom = g.barY - 0.6, seat.y + 0.3
			local links = math.floor((top - bottom) / 0.7)
			for k = 0, links do
				local y = top - (top - bottom) * k / math.max(1, links)
				deco(
					look,
					Vector3.new(0.16, 0.26, 0.05),
					sw * CFrame.new(x, y, 0) * CFrame.Angles(0, if k % 2 == 0 then 0 else math.rad(90), 0),
					FOOTING,
					M.Metal,
					{ Name = "Link" }
				)
			end
			deco(look, Vector3.new(0.12, 0.3, 0.62), sw * CFrame.new(x + sx * 0.1, seat.y + 0.08, 0), dark, M.Metal, {
				Name = "SeatIron",
			})
		end
		for _, sz in { -1, 1 } do
			deco(look, Vector3.new(1.9, 0.24, 0.24), sw * CFrame.new(seat.x, seat.y, sz * 0.4), RUBBER, M.Fabric, {
				Name = "SeatEdge",
				Shape = Enum.PartType.Cylinder,
			})
		end
	end
	-- The slide.
	local sl = g.slide
	local q, deckY = g.post, g.deckY
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			footing(at(sl, sx * q, 0.05, sz * q))
			deco(
				look,
				Vector3.new(0.5, 0.14, 0.5),
				sl * CFrame.new(sx * q, deckY + 3.26, sz * q),
				dark,
				M.Metal,
				{ Name = "PostCap" }
			)
		end
		-- each side: the deck's frame, a middle rail, bars between it and the top rail
		bar(at(sl, sx * (q + 0.24), deckY, -q - 0.3), at(sl, sx * (q + 0.24), deckY, q + 0.3), 0.36, dark, "DeckFrame")
		bar(at(sl, sx * q, deckY + 1.45, -q), at(sl, sx * q, deckY + 1.45, q), 0.18, steel, "MidRail")
		for _, z in { -q * 0.5, 0, q * 0.5 } do
			bar(at(sl, sx * q, deckY + 1.45, z), at(sl, sx * q, deckY + 2.8, z), 0.12, steel, "RailBar")
		end
		-- braces under the deck, corner to corner each side
		bar(at(sl, sx * q, 0.5, -q), at(sl, sx * q, deckY - 0.3, q), 0.14, dark, "Brace")
		bar(at(sl, sx * q, 0.5, q), at(sl, sx * q, deckY - 0.3, -q), 0.14, dark, "Brace")
	end
	for _, sz in { -1, 1 } do
		bar(
			at(sl, -q - 0.42, deckY, sz * (q + 0.24)),
			at(sl, q + 0.42, deckY, sz * (q + 0.24)),
			0.36,
			dark,
			"DeckFrame"
		)
	end
	-- (the grab bar a child sits down under, over the chute's top; the bar across over the ladder)
	bar(at(sl, -q, deckY + 2.5, -q), at(sl, q, deckY + 2.5, -q), 0.2, steel, "GrabBar")
	bar(at(sl, -q, deckY + 3.1, q), at(sl, q, deckY + 3.1, q), 0.2, steel, "TopBar")
	local c0, c1 = g.chute0, g.chute1
	local run = (c1 - c0).Unit
	local flat = Vector3.new(run.X, 0, run.Z).Unit
	local side = flat:Cross(Vector3.yAxis)
	-- a prop under the chute, two fifths of the way down
	local mid = c0:Lerp(c1, 0.42)
	for _, sx in { -1, 1 } do
		local top = mid + side * (sx * 0.8) - Vector3.new(0, 0.12, 0)
		bar(Vector3.new(top.X, c1.Y - 0.3, top.Z), top, 0.2, steel, "ChuteProp")
		footing(Vector3.new(top.X, c1.Y - 0.07, top.Z))
	end
	bar(mid + side * -0.9 - Vector3.new(0, 0.2, 0), mid + side * 0.9 - Vector3.new(0, 0.2, 0), 0.18, dark, "ChuteProp")
	-- its run-out: the chute levels off on the ground, a rolled lip at its end
	local chute = m:FindFirstChild("Chute")
	local paint = if chute and chute:IsA("BasePart") then chute.Color else steel
	local outCf = CFrame.lookAt(c1 + flat * 0.9 + Vector3.new(0, 0.02, 0), c1 + flat * 3)
	deco(look, Vector3.new(2, 0.2, 2), outCf, paint, M.Metal, { Name = "RunOut" })
	deco(look, Vector3.new(2.24, 0.3, 0.3), outCf * CFrame.new(0, 0, -1), paint, M.Metal, {
		Name = "RunOutLip",
		Shape = Enum.PartType.Cylinder,
	})
	for _, sx in { -1, 1 } do
		deco(
			look,
			Vector3.new(0.12, 0.5, 2),
			outCf * CFrame.new(sx * 1.05, 0.25, 0),
			steel,
			M.Metal,
			{ Name = "RunOutSide" }
		)
	end
	-- The seesaw.
	local ss, plank = g.seesaw, g.plank
	for _, sx in { -1, 1 } do
		deco(
			look,
			Vector3.new(0.14, 1.5, 1.5),
			ss * CFrame.new(sx * 0.52, 0.62, 0),
			dark,
			M.Metal,
			{ Name = "PivotPlate" }
		)
		footing(at(ss, sx * 0.52, 0.02, 0))
	end
	deco(look, Vector3.new(1.4, 0.34, 0.34), plank * CFrame.new(0, -0.02, 0), FOOTING, M.Metal, {
		Name = "Axle",
		Shape = Enum.PartType.Cylinder,
	})
	local pads = { Color3.fromRGB(132, 62, 52), Color3.fromRGB(58, 84, 116) }
	for i, sz in { -1, 1 } do
		local z = sz * (g.plankLong / 2)
		deco(
			look,
			Vector3.new(0.94, 0.14, 1.1),
			plank * CFrame.new(0, 0.16, z - sz * 0.62),
			pads[i],
			M.Fabric,
			{ Name = "SeatPad" }
		)
		-- a handle: two uprights and the grip across
		for _, sx in { -1, 1 } do
			deco(look, Vector3.new(0.1, 0.66, 0.1), plank * CFrame.new(sx * 0.34, 0.42, z - sz * 1.5), steel, M.Metal, {
				Name = "Handle",
			})
		end
		deco(look, Vector3.new(0.86, 0.14, 0.14), plank * CFrame.new(0, 0.78, z - sz * 1.5), steel, M.Metal, {
			Name = "Handle",
			Shape = Enum.PartType.Cylinder,
		})
		-- a tyre sunk in the ground under each end: its tread, the hollow of its middle
		local tyre = ss * CFrame.new(0, 0.12, z - sz * 0.5)
		deco(
			look,
			Vector3.new(0.5, 1.5, 1.5),
			tyre,
			RUBBER,
			M.Fabric,
			{ Name = "Tyre", Shape = Enum.PartType.Cylinder }
		)
		deco(
			look,
			Vector3.new(0.54, 0.8, 0.8),
			tyre,
			shade(RUBBER, 0.5),
			SMOOTH,
			{ Name = "TyreHollow", Shape = Enum.PartType.Cylinder }
		)
	end
	return true
end

-- The party's fire pit (Neighborhood's partyYard) ---------------------------------------------------------------

local ASH = Color3.fromRGB(84, 80, 76)
local CHAR = Color3.fromRGB(26, 24, 24)
local CUT = Color3.fromRGB(150, 122, 88)

-- "firepit", the first half: the Model one of the ring's stones is laid into (the builder lays
-- its stone there: its name, size and place are the builder's). nil: the old look, the stone
-- lies in the yard as it did. A Model of its own, so Career/Demolish throws the stone and the
-- faces added to it as one boulder.
function GreenLooks.fireStone(parent: Instance): Model?
	if not Looks.prop("firepit") then
		return nil
	end
	return piece("Stone", parent)
end

-- "firepit": a fire pit where there were six blocks round a glowing disc and three square
-- beams leant together. `pit` is its middle on the ground. `stones` are the ring's six (they
-- stay as they are: they collide), each in fireStone's Model: each takes two more faces of the
-- same stone turned through its middle, a boulder's outline for a block's, and a smaller stone
-- (a Model of its own) lies in each gap. `embers` is the glowing disc (it stays the part it is:
-- its light, its tags): a bed of ash lies round it and charcoal on it, so it glows between the
-- coals; nothing added glows. `logs` are where the three logs lean and each one's bark: round
-- logs, their feet charred, their sawn ends pale, and kindling leant in between.
--   The fire's own (ash, coals, logs, kindling) is a Model under the embers. The embers are a
-- ground fire (their tag), which Career/Demolish never moves, nor anything under one: the
-- fire stays where it burns when a blast scatters its stones, as the embers and the old logs
-- (by their name) always did.
-- Kept old: the blocks, the bare disc, the beams.
function GreenLooks.firePit(
	pit: CFrame,
	stones: { BasePart },
	embers: BasePart,
	logs: { { cf: CFrame, size: Vector3, color: Color3 } }
): boolean
	if not Looks.prop("firepit") then
		return false
	end
	local own = diceAt(pit.Position)
	local function turned(): CFrame
		return CFrame.Angles(own:NextNumber(-0.4, 0.4), own:NextNumber(0, 6.28), own:NextNumber(-0.4, 0.4))
	end
	for i, stone in stones do
		local holder = stone.Parent :: Instance
		for _ = 1, 2 do
			deco(
				holder,
				stone.Size * own:NextNumber(0.78, 0.94),
				stone.CFrame * turned(),
				jitter(own, stone.Color, 0.14),
				stone.Material,
				{
					Name = "Stone",
				}
			)
		end
		-- the gap to the next: a smaller stone, two faces of it
		local nxt = stones[i % #stones + 1]
		local gap = stone.Position:Lerp(nxt.Position, 0.5)
		local out = Vector3.new(gap.X - pit.Position.X, 0, gap.Z - pit.Position.Z)
		local at = gap + out.Unit * 0.34 - Vector3.new(0, 0.14, 0)
		local size = Vector3.new(own:NextNumber(0.7, 1), own:NextNumber(0.45, 0.62), own:NextNumber(0.6, 0.85))
		local tone = jitter(own, stone.Color, 0.2)
		local small = piece("Stone", holder.Parent :: Instance)
		for _ = 1, 2 do
			deco(
				small,
				size * own:NextNumber(0.85, 1),
				CFrame.new(at) * turned(),
				tone,
				stone.Material,
				{ Name = "Stone" }
			)
		end
	end
	local look = piece("Fire", embers)
	local ground = pit.Position
	deco(
		look,
		Vector3.new(0.14, 4.5, 4.5),
		CFrame.new(ground + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		ASH,
		M.Sand,
		{
			Name = "Ash",
			Shape = Enum.PartType.Cylinder,
		}
	)
	local top = embers.Position.Y + 0.1
	for _ = 1, 14 do
		local a, r = own:NextNumber() * math.pi * 2, math.sqrt(own:NextNumber()) * 1.5
		local s = own:NextNumber(0.3, 0.62)
		deco(
			look,
			Vector3.new(s, s * own:NextNumber(0.5, 0.8), s * own:NextNumber(0.7, 1.2)),
			CFrame.new(ground.X + math.cos(a) * r, top + s * 0.12, ground.Z + math.sin(a) * r) * turned(),
			jitter(own, if own:NextNumber() < 0.3 then ASH else CHAR, 0.3),
			M.Slate,
			{ Name = "Charcoal" }
		)
	end
	for _, log in logs do
		-- (the beam's length is its own Y: a cylinder's is its X)
		local cf = log.cf * CFrame.Angles(0, 0, math.rad(90))
		local long, d = log.size.Y, log.size.X * 1.08
		deco(look, Vector3.new(long, d, d), cf, log.color, M.Wood, { Name = "Log", Shape = Enum.PartType.Cylinder })
		-- (its foot, in the fire, is the beam's low end: -Y, the cylinder's -X)
		deco(
			look,
			Vector3.new(long * 0.36, d * 1.04, d * 1.04),
			cf * CFrame.new(-long * 0.32, 0, 0),
			jitter(own, CHAR, 0.2),
			M.Wood,
			{
				Name = "LogChar",
				Shape = Enum.PartType.Cylinder,
			}
		)
		deco(
			look,
			Vector3.new(0.05, d * 0.86, d * 0.86),
			cf * CFrame.new(long / 2 + 0.01, 0, 0),
			jitter(own, CUT, 0.12),
			M.Wood,
			{
				Name = "LogEnd",
				Shape = Enum.PartType.Cylinder,
			}
		)
	end
	for k = 1, 5 do
		local a = k * math.pi * 2 / 5 + own:NextNumber(-0.3, 0.3)
		local long = own:NextNumber(1.5, 2.3)
		deco(
			look,
			Vector3.new(0.12, long, 0.12),
			pit
				* CFrame.new(0, long * 0.36 + 0.15, 0)
				* CFrame.Angles(0, a, 0)
				* CFrame.new(0, 0, 0.55)
				* CFrame.Angles(math.rad(-own:NextNumber(30, 46)), 0, 0),
			jitter(own, Color3.fromRGB(70, 52, 38), 0.25),
			M.Wood,
			{ Name = "Kindling" }
		)
	end
	return true
end

return GreenLooks
