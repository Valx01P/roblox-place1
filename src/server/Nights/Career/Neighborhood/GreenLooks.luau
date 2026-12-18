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

-- The park's gazebo (Neighborhood's gazebo) -----------------------------------------------------------------------

-- (the roofs' two pitches, each an eight-sided pyramid: its foot's height over the ground,
-- from its middle out to the middle of a side, and how much it rises a stud. The lower one
-- clears the three discs it's built over: their rims lie at 8.25, 5.75 and 3.25 out, 8.35,
-- 8.95 and 9.55 up.)
local GAZEBO = {
	lower = { y = 8.05, out = 9, pitch = 0.45 },
	upper = { y = 10.45, out = 3.3, pitch = 0.8 },
	posts = 6.7, -- (out to a post, the builder's)
	floor = 0.85, -- (the floor's top, the builder's)
}

-- "gazebo": the park's gazebo, round what its builder has laid into `m` (a round floor, a step,
-- eight posts, a beam and a rail between them, three discs stacked for a roof and a peg on top:
-- all of it stays, and it is still all that stops a body). `at`: the ground under its middle;
-- `face`: the way its open side looks (flat, a unit). An eight-sided roof over the discs in two
-- pitches, a cap down each hip and courses across each side, a fascia under the eave and a
-- finial; a plinth and a capital on each post; under the beams a frieze of spindles on a rail,
-- a bracket under it at each post; on the seven railed sides a foot rail, balusters and a cap
-- on the rail; the floor made eight-sided, with a skirt; a tread and two cheeks on the step.
-- Kept old: bare posts, one rail, the discs.
function GreenLooks.gazebo(m: Model, at: Vector3, face: Vector3)
	if not Looks.prop("gazebo") then
		return
	end
	local look = piece("Fittings", m)
	local white = Color3.fromRGB(206, 202, 192)
	local slate = Parts.C.Roof
	local deck = Parts.C.Deck
	local up = Vector3.yAxis
	local turn = math.atan2(face.Z, face.X)
	local T8 = math.tan(math.pi / 8)
	local function box(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, name: string)
		deco(look, size, cf, color, material, { Name = name })
	end
	-- (a side's way out, 0 the open one, and the way along it; a post's place, 0 to 7)
	local function out(j: number): (Vector3, Vector3)
		local a = turn + j * math.pi / 4
		local n = Vector3.new(math.cos(a), 0, math.sin(a))
		return n, up:Cross(n)
	end
	local function post(k: number): Vector3
		local a = turn + (k + 0.5) * math.pi / 4
		return at + Vector3.new(math.cos(a) * GAZEBO.posts, 0, math.sin(a) * GAZEBO.posts)
	end
	local function high(y: number): Vector3
		return Vector3.new(0, y, 0)
	end
	local function run(a: Vector3, b: Vector3, w: number, h: number, color: Color3, name: string)
		box(Vector3.new(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, M.Slate, name)
	end

	-- The roof: each pitch is sixteen corner wedges, two a side (a corner wedge's peak stands
	-- over the corner at its +X and -Z: Map/Nature's APEX).
	local function pyramid(p: { y: number, out: number, pitch: number }, name: string)
		local rise = p.out * p.pitch
		local half = p.out * T8
		local o = at + high(p.y + rise / 2)
		for j = 0, 7 do
			local n, t = out(j)
			for _, s in { 1, -1 } do
				local w = Instance.new("CornerWedgePart")
				w.Name = name
				w.Anchored = true
				w.CanCollide = false
				w.CanQuery = false
				w.CanTouch = false
				w.CastShadow = false
				w.Color = slate
				w.Material = M.Slate
				if s > 0 then
					w.Size = Vector3.new(p.out, rise, half)
					w.CFrame = CFrame.fromMatrix(o + n * (p.out / 2) + t * (half / 2), -n, up, t)
				else
					w.Size = Vector3.new(half, rise, p.out)
					w.CFrame = CFrame.fromMatrix(o + n * (p.out / 2) - t * (half / 2), t, up, n)
				end
				w.Parent = look
			end
		end
	end
	local lower, upper = GAZEBO.lower, GAZEBO.upper
	pyramid(lower, "Roof")
	pyramid(upper, "Roof")
	local peak = upper.y + upper.out * upper.pitch
	-- (where the upper pitch comes out of the lower one, out to the middle of a side)
	local crease = (peak - lower.y - lower.out * lower.pitch) / (upper.pitch - lower.pitch)
	local creaseY = lower.y + (lower.out - crease) * lower.pitch
	local corner = 1 / math.cos(math.pi / 8)
	local dim = shade(slate, 0.72)
	for k = 0, 7 do
		local c = (post(k) - at).Unit
		local eave = at + c * (lower.out * corner) + high(lower.y + 0.06)
		local mid = at + c * (crease * corner) + high(creaseY + 0.06)
		run(eave, mid, 0.34, 0.16, dim, "Hip")
		run(mid, at + high(peak + 0.04), 0.3, 0.16, dim, "Hip")
	end
	for j = 0, 7 do
		local n, t = out(j)
		local normal = (n * lower.pitch + up).Unit
		for i, far in { lower.out - 0.12, 7.4, 5.8, 4.2 } do
			box(
				Vector3.new(far * T8 * 2 - 0.2, if i == 1 then 0.14 else 0.08, 0.36),
				CFrame.fromMatrix(
					at + n * far + high(lower.y + (lower.out - far) * lower.pitch) + normal * 0.03,
					t,
					normal,
					t:Cross(normal)
				),
				if i == 1 then dim else shade(slate, 0.86),
				M.Slate,
				"Course"
			)
		end
		box(
			Vector3.new(lower.out * T8 * 2 + 0.1, 0.4, 0.14),
			CFrame.fromMatrix(at + n * (lower.out - 0.07) + high(lower.y - 0.16), t, up, n),
			white,
			M.Wood,
			"Fascia"
		)
	end
	local iron = Color3.fromRGB(52, 50, 50)
	for _, f in { { 0.6, 0.36, 0.1 }, { 0.3, 0.5, 0.5 }, { 0.12, 1.1, 1.3 } } do
		deco(
			look,
			Vector3.new(f[2], f[1], f[1]),
			CFrame.new(at + high(peak + f[3])) * CFrame.Angles(0, 0, math.rad(90)),
			iron,
			M.Metal,
			{ Name = "Finial", Shape = Enum.PartType.Cylinder }
		)
	end
	deco(look, Vector3.new(0.7, 0.7, 0.7), CFrame.new(at + high(peak + 0.86)), iron, M.Metal, {
		Name = "Finial",
		Shape = Enum.PartType.Ball,
	})

	-- The posts: a plinth and its cap, a necking and a capital under the beam.
	local floor = GAZEBO.floor
	local head = floor + 7 - 0.5 -- (the beams' underside)
	for k = 0, 7 do
		local p = post(k)
		local f = CFrame.lookAt(p, p + (p - at).Unit)
		box(Vector3.new(0.95, 0.62, 0.95), f * CFrame.new(0, floor + 0.31, 0), shade(white, 0.94), M.Wood, "Plinth")
		box(Vector3.new(1.1, 0.1, 1.1), f * CFrame.new(0, floor + 0.67, 0), white, M.Wood, "PlinthCap")
		box(Vector3.new(0.7, 0.1, 0.7), f * CFrame.new(0, head - 0.42, 0), white, M.Wood, "Necking")
		box(Vector3.new(0.95, 0.3, 0.95), f * CFrame.new(0, head - 0.15, 0), white, M.Wood, "Capital")
	end

	-- The sides: a frieze under every beam; a railing's worth under the rail of all but the
	-- open one.
	for j = 0, 7 do
		local a, b = post((j + 7) % 8), post(j)
		local way = (b - a).Unit
		local span = (b - a).Magnitude - 0.5 -- (between the posts' faces)
		local mid = (a + b) / 2
		local f = CFrame.lookAt(mid, mid + way) -- (its -Z along the side)
		local rail = head - 0.75
		box(Vector3.new(0.16, 0.16, span), f * CFrame.new(0, rail, 0), white, M.Wood, "FriezeRail")
		for i = 1, 8 do
			local z = -span / 2 + span * i / 9
			box(Vector3.new(0.1, 0.67, 0.1), f * CFrame.new(0, rail + 0.415, z), white, M.Wood, "Spindle")
		end
		for _, s in { -1, 1 } do
			-- (a wedge turned over: its square corner up against the post and the rail)
			Parts.wedge(
				look,
				Vector3.new(0.12, 0.85, 0.85),
				f
					* CFrame.new(0, rail - 0.08 - 0.425, s * (span / 2 - 0.425))
					* CFrame.Angles(0, if s > 0 then 0 else math.pi, 0)
					* CFrame.Angles(0, 0, math.pi),
				white,
				M.Wood,
				{ Name = "Bracket", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
			)
		end
		if j > 0 then
			box(Vector3.new(0.44, 0.08, span), f * CFrame.new(0, floor + 2.64, 0), white, M.Wood, "RailCap")
			box(Vector3.new(0.2, 0.22, span), f * CFrame.new(0, floor + 0.42, 0), white, M.Wood, "FootRail")
			for i = 1, 9 do
				local z = -span / 2 + span * i / 10
				box(Vector3.new(0.13, 1.77, 0.13), f * CFrame.new(0, floor + 1.415, z), white, M.Wood, "Baluster")
			end
		end
	end

	-- The floor, eight-sided: four runs of boards across the round one, each from a side to the
	-- side over from it (a hair over one another: no two tops lie in one plane), and a skirt.
	local side = 7.55
	for j = 0, 3 do
		local n, t = out(j)
		box(
			Vector3.new(side * T8 * 2, 0.04, side * 2),
			CFrame.fromMatrix(at + high(floor + 0.02 + j * 0.012), t, up, n),
			shade(deck, 0.96 - j * 0.03),
			M.WoodPlanks,
			"Boards"
		)
	end
	for j = 0, 7 do
		local n, t = out(j)
		box(
			Vector3.new(side * T8 * 2 + 0.1, 1, 0.1),
			CFrame.fromMatrix(at + n * (side + 0.05) + high(floor - 0.5), t, up, n),
			shade(deck, 0.78),
			M.WoodPlanks,
			"Skirt"
		)
	end
	-- The step (the builder's: 4 wide, 1.6 deep, its top 0.425 up, its middle 8.1 out).
	local sf = CFrame.lookAt(at, at + face)
	box(Vector3.new(4.24, 0.06, 1.72), sf * CFrame.new(0, 0.455, -8.14), shade(deck, 0.9), M.WoodPlanks, "Tread")
	for _, x in { -2.04, 2.04 } do
		box(Vector3.new(0.08, 0.42, 1.6), sf * CFrame.new(x, 0.21, -8.1), shade(deck, 0.78), M.WoodPlanks, "Cheek")
	end
end

-- The outskirts (Neighborhood's extras and Neighborhood/Field) -----------------------------------------------------
-- The field's fence and bales, the farmyard's wood pile, hay trailer and stock tank, the
-- scarecrow, the power line and the old rail line. None of them is a building: no blast moves
-- one, and what a car meets is what it met (every part here is a detail).

local CYLINDER = Enum.PartType.Cylinder
local TWINE = Color3.fromRGB(92, 70, 40)
local IRON = Color3.fromRGB(52, 50, 50)
local GALV = Color3.fromRGB(128, 132, 134)
local LONG_GRASS = Color3.fromRGB(54, 74, 50)

-- (a piece's Model under `parent`, made the first time it's asked for: one for a whole fence)
local function trim(name: string, parent: Instance): Model
	local m = parent:FindFirstChild(name)
	if m and m:IsA("Model") then
		return m
	end
	return piece(name, parent)
end

-- (a wedge that's a detail: its slope rises toward its own +Z)
local function slope(m: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, name: string)
	Parts.wedge(m, size, cf, color, material, {
		Name = name,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
	})
end

-- (a detail from a to b, `w` wide and `h` high)
local function rod(
	m: Instance,
	a: Vector3,
	b: Vector3,
	w: number,
	h: number,
	color: Color3,
	material: Enum.Material,
	name: string
)
	deco(m, Vector3.new(w, h, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), color, material, { Name = name })
end

-- "haybale": a round bale (`bale`: the cylinder it is, which stays: its axis is its X). Each
-- end shows the roll it was wound in, rings standing proud of one another round a dark core;
-- two more bands of wrap near its ends; loose hay under it where it lies and blown round its
-- foot. Kept old: the bare cylinder and its two bands.
function GreenLooks.bale(parent: Instance, bale: BasePart)
	if not Looks.prop("haybale") then
		return
	end
	local own = diceAt(bale.Position)
	local look = piece("Straw", parent)
	local cf, hay = bale.CFrame, bale.Color
	local long, d = bale.Size.X, bale.Size.Y
	for _, side in { -1, 1 } do
		for _, ring in { { 0.84, 0.05, 0.9 }, { 0.5, 0.11, 1.07 }, { 0.16, 0.17, 0.6 } } do
			deco(
				look,
				Vector3.new(ring[2], d * ring[1], d * ring[1]),
				cf * CFrame.new(side * long / 2, own:NextNumber(-0.04, 0.04) * d, own:NextNumber(-0.04, 0.04) * d),
				shade(hay, ring[3]),
				bale.Material,
				{ Name = "Roll", Shape = CYLINDER }
			)
		end
		deco(look, Vector3.new(0.1, d + 0.07, d + 0.07), cf * CFrame.new(side * long * 0.43, 0, 0), TWINE, SMOOTH, {
			Name = "Wrap",
			Shape = CYLINDER,
		})
	end
	deco(
		look,
		Vector3.new(long * 0.92, 0.36, d * 0.5),
		cf * CFrame.new(0, -d / 2 + 0.12, 0),
		shade(hay, 0.88),
		bale.Material,
		{
			Name = "LooseHay",
		}
	)
	for _ = 1, 8 do
		local side = if own:NextNumber() < 0.5 then -1 else 1
		deco(
			look,
			Vector3.new(0.1, 0.07, own:NextNumber(0.8, 1.6)),
			cf
				* CFrame.new(own:NextNumber(-0.5, 0.5) * long, -d / 2 + 0.26, side * own:NextNumber(0.24, 0.42) * d)
				* CFrame.Angles(0, own:NextNumber(-0.9, 0.9), 0)
				* CFrame.Angles(own:NextNumber(-0.12, 0.3) * side, 0, 0),
			jitter(own, shade(hay, 1.1), 0.3),
			SMOOTH,
			{ Name = "Straw" }
		)
	end
end

-- "woodpile": the farmyard's sawn logs (`m`: the pile; its logs and stakes stay). Each log's
-- two sawn ends, pale, with the heart off-centre; chips and bark on the ground round the
-- pile; three split billets lying at its end. Kept old: plain cylinders.
-- (The ends are named Log, as the logs are: what leaves a log where it is leaves its ends.)
function GreenLooks.woodPile(m: Model, frame: CFrame)
	if not Looks.prop("woodpile") then
		return
	end
	local own = diceAt(frame.Position)
	local logs: { BasePart } = {}
	for _, c in m:GetChildren() do
		if c:IsA("BasePart") and c.Name == "Log" then
			table.insert(logs, c)
		end
	end
	local look = piece("Sawn", m)
	for _, log in logs do
		local s = log.Size
		for _, side in { -1, 1 } do
			local face = log.CFrame * CFrame.new(side * s.X / 2, 0, 0)
			deco(look, Vector3.new(0.06, s.Y * 0.88, s.Y * 0.88), face, jitter(own, CUT, 0.16), M.Wood, {
				Name = "Log",
				Shape = CYLINDER,
			})
			deco(
				look,
				Vector3.new(0.1, s.Y * 0.3, s.Y * 0.3),
				face * CFrame.new(0, own:NextNumber(-0.1, 0.1) * s.Y, own:NextNumber(-0.1, 0.1) * s.Y),
				shade(CUT, 0.7),
				M.Wood,
				{ Name = "Log", Shape = CYLINDER }
			)
		end
	end
	for _ = 1, 14 do
		deco(
			look,
			Vector3.new(own:NextNumber(0.3, 0.7), 0.06, own:NextNumber(0.14, 0.3)),
			frame
				* CFrame.new(own:NextNumber(-3.4, 3.4), 0.04, own:NextNumber(-5.2, 5.2))
				* CFrame.Angles(0, own:NextNumber(0, 6.28), 0),
			jitter(own, if own:NextNumber() < 0.6 then CUT else BARK, 0.25),
			M.Wood,
			{ Name = "Chip" }
		)
	end
	for k = 1, 3 do
		-- (a quarter of a log: a wedge, its length along its X)
		slope(
			look,
			Vector3.new(own:NextNumber(2.6, 3.3), 0.75, 0.8),
			frame
				* CFrame.new(own:NextNumber(-0.5, 0.5), 0.36, 5.2 + k * 0.95)
				* CFrame.Angles(0, own:NextNumber(-0.35, 0.35), 0),
			jitter(own, CUT, 0.2),
			M.Wood,
			"Billet"
		)
	end
end

-- "stocktank": the farmyard's stock tank (`m`; `tank`: its wall, which stays, with its rim and
-- its water). Hoops pressed round the wall and a rolled foot; the fill pipe up its side and
-- over the rim to a float valve, its float on the water; a drain plug low on the wall;
-- duckweed on the water. Kept old: a drum, a rim, a disc of water.
function GreenLooks.stockTank(m: Model, at: Vector3, tank: BasePart)
	if not Looks.prop("stocktank") then
		return
	end
	local own = diceAt(at)
	local look = piece("Fittings", m)
	local tin = tank.Color
	local wide, high = tank.Size.Y, tank.Size.X
	local function ring(y: number, d: number, t: number, color: Color3, material: Enum.Material, name: string)
		deco(
			look,
			Vector3.new(t, d, d),
			CFrame.new(at + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			{
				Name = name,
				Shape = CYLINDER,
			}
		)
	end
	for _, k in { 0.22, 0.5, 0.78 } do
		ring(high * k - 0.1, wide + 0.09, 0.13, shade(tin, 0.84), M.Metal, "Hoop")
	end
	ring(0.05, wide + 0.18, 0.18, shade(tin, 0.66), M.CorrodedMetal, "Foot")
	local turn = CFrame.new(at) * CFrame.Angles(0, own:NextNumber(0, 6.28), 0)
	local r, top = wide / 2, high - 0.1
	-- the pipe: up the outside, over the rim, the valve and its float
	deco(
		look,
		Vector3.new(top + 0.5, 0.2, 0.2),
		turn * CFrame.new(r + 0.14, (top + 0.5) / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		GALV,
		M.Metal,
		{
			Name = "Pipe",
			Shape = CYLINDER,
		}
	)
	deco(
		look,
		Vector3.new(1.1, 0.2, 0.2),
		turn * CFrame.new(r - 0.34, top + 0.42, 0),
		GALV,
		M.Metal,
		{ Name = "Pipe", Shape = CYLINDER }
	)
	deco(
		look,
		Vector3.new(0.34, 0.34, 0.3),
		turn * CFrame.new(r - 0.9, top + 0.38, 0),
		Color3.fromRGB(150, 122, 70),
		M.Metal,
		{ Name = "Valve" }
	)
	rod(
		look,
		(turn * CFrame.new(r - 1.05, top + 0.34, 0)).Position,
		(turn * CFrame.new(r - 2.3, top + 0.2, 0)).Position,
		0.06,
		0.06,
		GALV,
		M.Metal,
		"FloatArm"
	)
	cushion(
		look,
		(turn * CFrame.new(r - 2.4, top + 0.16, 0)).Position,
		0.5,
		0.44,
		Color3.fromRGB(150, 92, 58),
		SMOOTH,
		"Float"
	)
	deco(look, Vector3.new(0.3, 0.36, 0.36), turn * CFrame.new(-r - 0.1, 0.42, 0), shade(tin, 0.6), M.CorrodedMetal, {
		Name = "DrainPlug",
		Shape = CYLINDER,
	})
	for _ = 1, 7 do
		local a, q = own:NextNumber(0, 6.28), math.sqrt(own:NextNumber()) * (r - 0.9)
		local d = own:NextNumber(0.3, 0.8)
		deco(
			look,
			Vector3.new(0.03, d, d),
			CFrame.new(at + Vector3.new(math.cos(a) * q, top + 0.185, math.sin(a) * q))
				* CFrame.Angles(0, 0, math.rad(90)),
			jitter(own, Color3.fromRGB(62, 88, 46), 0.3),
			SMOOTH,
			{ Name = "Duckweed", Shape = CYLINDER }
		)
	end
end

export type Scarecrow = {
	up: CFrame, -- its pole's frame at the ground (it faces its own -Z)
	bar: CFrame, -- the crossbar
	head: CFrame, -- the sack
	sleeves: { CFrame },
	hands: { CFrame }, -- the straw at the end of each sleeve
	coat: Color3,
	hay: Color3,
}

-- "scarecrow": what's on the scarecrow (`m`; everything it had stays but its hat's square
-- crown, which this builds round: answer true and the builder lays no box). A felt hat with a
-- band; button eyes and a stitched mouth on the sack; straw out at the neck and the cuffs; the
-- coat's collar, lapels, buttons, a patch, a rope round it and its hem in rags; old trousers
-- hung under it, straw at the ankles. Kept old: a box coat, box sleeves, a ball and a box hat.
function GreenLooks.scarecrow(m: Model, g: Scarecrow): boolean
	if not Looks.prop("scarecrow") then
		return false
	end
	local own = diceAt(g.up.Position)
	local look = piece("Rags", m)
	local up, head = g.up, g.head
	local felt = Color3.fromRGB(48, 42, 36)
	local function straw(cf: CFrame, long: number)
		deco(look, Vector3.new(0.09, long, 0.16), cf, jitter(own, g.hay, 0.3), GRASS, { Name = "Straw" })
	end
	-- the hat
	deco(
		look,
		Vector3.new(1, 1.46, 1.46),
		head * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		felt,
		M.Fabric,
		{
			Name = "Crown",
			Shape = CYLINDER,
		}
	)
	deco(
		look,
		Vector3.new(0.24, 1.53, 1.53),
		head * CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(94, 50, 40),
		M.Fabric,
		{
			Name = "HatBand",
			Shape = CYLINDER,
		}
	)
	deco(
		look,
		Vector3.new(0.14, 1.16, 1.16),
		head * CFrame.new(0, 1.72, 0.06) * CFrame.Angles(0.16, 0, math.rad(90)),
		shade(felt, 0.8),
		M.Fabric,
		{
			Name = "Crown",
			Shape = CYLINDER,
		}
	)
	-- the face (the sack's front is its -Z)
	for _, x in { -0.3, 0.3 } do
		-- (two odd buttons for eyes, a dark thread hole in each)
		local eye = head * CFrame.new(x, 0.12, -0.8) * CFrame.Angles(0, math.rad(90), 0)
		local across = if x < 0 then 0.34 else 0.27
		deco(
			look,
			Vector3.new(0.08, across, across),
			eye,
			Color3.fromRGB(176, 160, 120),
			SMOOTH,
			{ Name = "Eye", Shape = CYLINDER }
		)
		deco(
			look,
			Vector3.new(0.12, 0.1, 0.1),
			eye,
			Color3.fromRGB(30, 28, 28),
			SMOOTH,
			{ Name = "Eye", Shape = CYLINDER }
		)
	end
	for i, x in { -0.3, -0.1, 0.1, 0.3 } do
		deco(
			look,
			Vector3.new(0.24, 0.05, 0.06),
			head
				* CFrame.new(x, -0.34, -(0.8 - 0.2 * math.abs(x)))
				* CFrame.Angles(0, 0, math.rad(if i % 2 == 0 then 32 else -32)),
			Color3.fromRGB(40, 34, 30),
			SMOOTH,
			{ Name = "Stitch" }
		)
	end
	-- straw at the neck and out of the cuffs
	for k = 1, 10 do
		straw(
			up
				* CFrame.new(0, 7.3, 0)
				* CFrame.Angles(0, k * 0.63 + own:NextNumber(-0.2, 0.2), 0)
				* CFrame.Angles(math.rad(own:NextNumber(60, 88)), 0, 0)
				* CFrame.new(0, 0.66, 0),
			own:NextNumber(0.8, 1.15)
		)
	end
	for _, hand in g.hands do
		for _ = 1, 6 do
			straw(
				hand * CFrame.Angles(own:NextNumber(-0.6, 0.6), 0, own:NextNumber(-0.6, 0.6)) * CFrame.new(0, -0.6, 0),
				own:NextNumber(0.6, 1)
			)
		end
	end
	for i, sleeve in g.sleeves do
		local s = if i == 1 then -1 else 1
		deco(
			look,
			Vector3.new(0.3, 1.04, 1.04),
			sleeve * CFrame.new(s * 1.12, 0, 0),
			shade(g.coat, 0.72),
			M.Fabric,
			{ Name = "Cuff" }
		)
	end
	-- the coat
	local coat = g.coat
	deco(
		look,
		Vector3.new(1.6, 0.3, 1.34),
		up * CFrame.new(0, 7.12, 0),
		shade(coat, 0.75),
		M.Fabric,
		{ Name = "Collar" }
	)
	for _, s in { -1, 1 } do
		deco(
			look,
			Vector3.new(0.52, 1.5, 0.06),
			up * CFrame.new(s * 0.44, 6.25, -0.63) * CFrame.Angles(0, 0, math.rad(s * 17)),
			shade(coat, 1.3),
			M.Fabric,
			{
				Name = "Lapel",
			}
		)
	end
	for _, y in { 5.45, 4.85, 4.25 } do
		deco(
			look,
			Vector3.new(0.06, 0.2, 0.2),
			up * CFrame.new(0.14, y, -0.63) * CFrame.Angles(0, math.rad(90), 0),
			Color3.fromRGB(150, 128, 88),
			SMOOTH,
			{
				Name = "Button",
				Shape = CYLINDER,
			}
		)
	end
	deco(
		look,
		Vector3.new(0.7, 0.62, 0.05),
		up * CFrame.new(-0.74, 4.2, -0.62) * CFrame.Angles(0, 0, math.rad(9)),
		Color3.fromRGB(104, 66, 56),
		M.Fabric,
		{
			Name = "Patch",
		}
	)
	deco(
		look,
		Vector3.new(2.82, 0.16, 1.32),
		up * CFrame.new(0, 4.72, 0) * CFrame.Angles(0, 0, math.rad(-3)),
		Color3.fromRGB(124, 100, 62),
		M.Fabric,
		{
			Name = "Rope",
		}
	)
	for _, x in { 0.5, 0.66 } do
		deco(
			look,
			Vector3.new(0.09, own:NextNumber(0.5, 0.8), 0.09),
			up * CFrame.new(x, 4.4, -0.68) * CFrame.Angles(0, 0, own:NextNumber(-0.2, 0.2)),
			Color3.fromRGB(124, 100, 62),
			M.Fabric,
			{
				Name = "Rope",
			}
		)
	end
	for _, z in { -0.56, 0.56 } do
		for k = 0, 6 do
			local long = own:NextNumber(0.4, 1.15)
			deco(
				look,
				Vector3.new(0.36, long, 0.08),
				up
					* CFrame.new(-1.14 + k * 0.38, 3.55 - long / 2, z)
					* CFrame.Angles(own:NextNumber(-0.14, 0.14), 0, own:NextNumber(-0.1, 0.1)),
				jitter(own, coat, 0.25),
				M.Fabric,
				{ Name = "Rag" }
			)
		end
	end
	-- the trousers, hung under the coat either side of the pole
	local denim = Color3.fromRGB(66, 72, 84)
	for _, s in { -1, 1 } do
		local leg = up
			* CFrame.new(s * 0.62, 2.5, 0)
			* CFrame.Angles(own:NextNumber(-0.08, 0.08), 0, s * own:NextNumber(0.02, 0.1))
		deco(look, Vector3.new(0.86, 2.3, 0.78), leg, jitter(own, denim, 0.16), M.Fabric, { Name = "Leg" })
		for _ = 1, 5 do
			straw(
				leg
					* CFrame.new(own:NextNumber(-0.3, 0.3), -1.4, own:NextNumber(-0.25, 0.25))
					* CFrame.Angles(own:NextNumber(-0.4, 0.4), 0, own:NextNumber(-0.4, 0.4)),
				own:NextNumber(0.5, 0.8)
			)
		end
	end
	deco(
		look,
		Vector3.new(0.5, 0.5, 0.05),
		up * CFrame.new(0.66, 2.7, -0.41) * CFrame.Angles(0, 0, math.rad(-12)),
		Color3.fromRGB(120, 104, 80),
		M.Fabric,
		{
			Name = "Patch",
		}
	)
	return true
end

-- "haytrailer": the hay trailer's fittings (`m`; `body`: its deck's frame, the drawbar toward
-- its -Z; everything it had stays). Cross members under the deck and a rave down each side;
-- a rim in each wheel, its tread crowned, a hanger from the frame to the axle; the drawbar's
-- A-frame and hitch eye; the headboard's posts, top rail and brace; an iron pocket at each
-- stake's foot; a tail board and two reflectors; ropes over the bales from the headboard to
-- the tail. Kept old: a deck on two beams, plain wheels, a bare board.
function GreenLooks.trailer(m: Model, body: CFrame, tip: Vector3)
	if not Looks.prop("haytrailer") then
		return
	end
	local look = piece("Fittings", m)
	local wood = Color3.fromRGB(96, 88, 78)
	local function at(x: number, y: number, z: number): Vector3
		return (body * CFrame.new(x, y, z)).Position
	end
	for k = 0, 5 do
		deco(
			look,
			Vector3.new(5, 0.3, 0.3),
			body * CFrame.new(0, -0.35, -5.5 + k * 2.2),
			IRON,
			M.Metal,
			{ Name = "CrossMember" }
		)
	end
	for _, s in { -1, 1 } do
		deco(look, Vector3.new(0.18, 0.26, 13), body * CFrame.new(s * 3.2, 0.31, 0), wood, M.Wood, { Name = "Rave" })
		deco(
			look,
			Vector3.new(0.3, 0.72, 0.9),
			body * CFrame.new(s * 2.6, -0.98, 1.5),
			IRON,
			M.Metal,
			{ Name = "Hanger" }
		)
		rod(
			look,
			at(s * 2.6, -0.5, -6.6),
			(at(0, -0.5, -6.5) + tip) / 2 + Vector3.new(0, 0.1, 0),
			0.26,
			0.3,
			IRON,
			M.Metal,
			"DrawbarBrace"
		)
		deco(
			look,
			Vector3.new(0.32, 3, 0.36),
			body * CFrame.new(s * 3.14, 1.42, -6.35),
			wood,
			M.Wood,
			{ Name = "HeadPost" }
		)
		deco(
			look,
			Vector3.new(0.5, 0.3, 0.07),
			body * CFrame.new(s * 2.6, -0.5, 6.73),
			Color3.fromRGB(142, 40, 36),
			SMOOTH,
			{ Name = "Reflector" }
		)
		-- a rope over both bales, headboard to tail
		local x = s * 1.25
		local run = {
			at(x, 2.75, -6.3),
			at(x, 4.86, -3.2),
			at(x, 3.7, -0.35),
			at(x, 4.86, 2.5),
			at(x, 2.2, 5.2),
			at(x, 0.25, 6.45),
		}
		for i = 1, #run - 1 do
			rod(look, run[i], run[i + 1], 0.09, 0.09, TWINE, SMOOTH, "Rope")
		end
	end
	deco(look, Vector3.new(6.9, 0.26, 0.42), body * CFrame.new(0, 2.9, -6.35), wood, M.Wood, { Name = "HeadRail" })
	rod(look, at(-2.9, 0.4, -6.54), at(2.9, 2.6, -6.54), 0.12, 0.3, wood, M.Wood, "HeadBrace")
	deco(look, Vector3.new(6.6, 0.34, 0.2), body * CFrame.new(0, 0.33, 6.4), wood, M.Wood, { Name = "TailBoard" })
	deco(
		look,
		Vector3.new(0.16, 0.74, 0.74),
		CFrame.new(tip + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		IRON,
		M.Metal,
		{
			Name = "Hitch",
			Shape = CYLINDER,
		}
	)
	for _, c in m:GetChildren() do
		if c:IsA("BasePart") and c.Name == "Wheel" then
			deco(
				look,
				Vector3.new(c.Size.X + 0.03, c.Size.Y * 0.68, c.Size.Y * 0.68),
				c.CFrame,
				Color3.fromRGB(70, 72, 74),
				M.Metal,
				{
					Name = "Rim",
					Shape = CYLINDER,
				}
			)
			deco(
				look,
				Vector3.new(c.Size.X * 0.62, c.Size.Y + 0.1, c.Size.Y + 0.1),
				c.CFrame,
				shade(c.Color, 0.8),
				c.Material,
				{
					Name = "Tread",
					Shape = CYLINDER,
				}
			)
		elseif c:IsA("BasePart") and c.Name == "Stake" then
			deco(
				look,
				Vector3.new(c.Size.X + 0.14, 0.5, c.Size.Z + 0.14),
				c.CFrame * CFrame.new(0, -c.Size.Y / 2 + 0.2, 0),
				IRON,
				M.Metal,
				{
					Name = "StakePocket",
				}
			)
		end
	end
end

-- "powerline": a power pole's fittings (`m`; `cf`: its frame at its foot, leaning as it
-- leans; `h`: its height; its pole, crossarm and insulators stay). Two braces under the
-- crossarm and its bolt plate; a skirt and a cap on each insulator; a cap on the pole; step
-- pegs up it, an earth wire down it, a blank tag, the dark of the ground line at its foot;
-- and on the pole the farm's drop leaves (`drop`), a transformer can on its brackets.
-- Kept old: a pole, a bar and two short cylinders.
function GreenLooks.powerPole(m: Model, cf: CFrame, h: number, drop: boolean)
	if not Looks.prop("powerline") then
		return
	end
	local look = piece("Fittings", m)
	local function at(x: number, y: number, z: number): Vector3
		return (cf * CFrame.new(x, y, z)).Position
	end
	local function drum(
		x: number,
		y: number,
		z: number,
		d: number,
		t: number,
		color: Color3,
		material: Enum.Material,
		name: string
	)
		deco(
			look,
			Vector3.new(t, d, d),
			cf * CFrame.new(x, y, z) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			{
				Name = name,
				Shape = CYLINDER,
			}
		)
	end
	for _, s in { -1, 1 } do
		rod(look, at(0, h - 3.5, 0.52), at(s * 2.2, h - 1.78, 0.62), 0.22, 0.07, GALV, M.Metal, "Brace")
		drum(s * 3, h - 1.33, 0.6, 0.64, 0.1, shade(Parts.C.Porcelain, 0.88), SMOOTH, "InsulatorSkirt")
		drum(s * 3, h - 0.97, 0.6, 0.3, 0.08, Color3.fromRGB(96, 98, 100), M.Metal, "InsulatorCap")
	end
	deco(look, Vector3.new(0.7, 0.62, 0.1), cf * CFrame.new(0, h - 1.6, 0.89), IRON, M.Metal, { Name = "BoltPlate" })
	drum(0, h + 0.04, 0, 1.06, 0.1, GALV, M.Metal, "PoleCap")
	drum(0, 0.55, 0, 1.01, 1.5, Color3.fromRGB(34, 28, 24), M.Wood, "GroundLine")
	for k = 0, 6 do
		local y = 9 + k * (h - 15) / 6
		deco(
			look,
			Vector3.new(0.6, 0.09, 0.1),
			cf * CFrame.new((if k % 2 == 0 then 1 else -1) * 0.62, y, 0),
			IRON,
			M.Metal,
			{ Name = "Step" }
		)
	end
	deco(
		look,
		Vector3.new(0.05, h - 2.2, 0.05),
		cf * CFrame.new(-0.3, (h - 2.2) / 2 + 0.2, -0.4),
		Color3.fromRGB(112, 84, 60),
		M.Metal,
		{
			Name = "EarthWire",
		}
	)
	deco(look, Vector3.new(0.36, 0.5, 0.04), cf * CFrame.new(0, 5.6, -0.49), GALV, M.Metal, { Name = "Tag" })
	if drop then
		local grey = Color3.fromRGB(108, 112, 114)
		drum(0, h - 5.4, -1.3, 1.5, 2.3, grey, M.Metal, "Transformer")
		drum(0, h - 4.2, -1.3, 1.62, 0.12, shade(grey, 0.8), M.Metal, "TransformerLid")
		drum(0, h - 6.6, -1.3, 1.56, 0.14, shade(grey, 0.8), M.Metal, "TransformerFoot")
		for _, x in { -0.36, 0.36 } do
			drum(x, h - 3.9, -1.3, 0.2, 0.5, Parts.C.Porcelain, SMOOTH, "Bushing")
		end
		for _, y in { h - 4.8, h - 6 } do
			deco(look, Vector3.new(0.5, 0.26, 0.5), cf * CFrame.new(0, y, -0.58), IRON, M.Metal, { Name = "Bracket" })
		end
		rod(look, at(0.36, h - 3.66, -1.3), at(0.5, h - 1.5, 0.3), 0.06, 0.06, Parts.C.Black, SMOOTH, "Lead")
	end
end

-- "powerline", its wires: one from a to b hanging `sag` low in the middle, eight short runs
-- along the curve it hangs in (true: the builder lays none). Kept old: three straight runs.
function GreenLooks.wire(parent: Instance, a: Vector3, b: Vector3, sag: number): boolean
	if not Looks.prop("powerline") then
		return false
	end
	local look = piece("Wire", parent)
	local last = a
	for i = 1, 8 do
		local t = i / 8
		local p = a:Lerp(b, t) - Vector3.new(0, 4 * sag * t * (1 - t), 0)
		rod(look, last, p, 0.13, 0.13, Parts.C.Black, SMOOTH, "Wire")
		last = p
	end
	return true
end

-- "fieldfence": one post of the field's rail fence (`post`: it stays; `run`: the way the
-- fence runs, level; `parent`: the folder the fence is in). Its top weathered to a ridge; at
-- each rail's height the end of a rail lapped past it on one face (the run's rails are one
-- length each: this is what makes them read as rails nailed post to post); long grass left
-- standing round its foot where nothing mows. Kept old: a square post, two long beams.
function GreenLooks.fencePost(parent: Instance, post: BasePart, run: Vector3)
	if not Looks.prop("fieldfence") then
		return
	end
	local own = diceAt(post.Position)
	local look = trim("FenceTrim", parent)
	local s, wood = post.Size, post.Color
	local top = post.CFrame * CFrame.new(0, s.Y / 2 + 0.16, 0)
	slope(look, Vector3.new(s.X, 0.32, s.Z / 2), top * CFrame.new(0, 0, -s.Z / 4), shade(wood, 0.9), M.Wood, "PostTop")
	slope(
		look,
		Vector3.new(s.X, 0.32, s.Z / 2),
		top * CFrame.new(0, 0, s.Z / 4) * CFrame.Angles(0, math.pi, 0),
		shade(wood, 0.9),
		M.Wood,
		"PostTop"
	)
	local side = run:Cross(Vector3.yAxis).Unit * (if own:NextNumber() < 0.5 then -1 else 1)
	for _, y in { -0.2, 1.4 } do
		local c = post.Position + Vector3.new(0, y, 0) + side * (s.Z / 2 + 0.07) + run * own:NextNumber(-0.5, 0.5)
		deco(
			look,
			Vector3.new(0.16, 0.42, own:NextNumber(2.2, 3.1)),
			CFrame.lookAt(c, c + run) * CFrame.Angles(math.rad(own:NextNumber(-3.5, 3.5)), 0, 0),
			jitter(own, wood, 0.2),
			M.Wood,
			{ Name = "RailEnd" }
		)
	end
	local foot = post.Position - Vector3.new(0, 1.8, 0)
	for _ = 1, 7 do
		local a, long = own:NextNumber(0, 6.28), own:NextNumber(0.6, 1.5)
		deco(
			look,
			Vector3.new(0.05, long, 0.12),
			CFrame.new(foot + Vector3.new(math.cos(a) * 0.48, long / 2 - 0.1, math.sin(a) * 0.48))
				* CFrame.Angles(0, own:NextNumber(0, 6.28), 0)
				* CFrame.Angles(own:NextNumber(-0.35, 0.35), 0, own:NextNumber(-0.35, 0.35)),
			jitter(own, LONG_GRASS, 0.3),
			SMOOTH,
			{ Name = "Grass" }
		)
	end
end

-- "railline": the old rail line (`rl`: its folder; `ties` and `rails`: what Neighborhood
-- laid, which stay: a tie every seven studs, each rail one box). A rail's foot under the web
-- it was and its head on it, a fishplate at each end of a length; a plate on every tie under
-- each rail; two more ties, sunk and rotting, between every two that were laid (one in seven
-- gone, some slewed); the ballast the line lies on. Kept old: bare ties and two long boxes.
-- (All of it is in the RailLine folder: what leaves the line where it is leaves this.)
function GreenLooks.railLine(rl: Instance, ties: { BasePart }, rails: { BasePart })
	if not Looks.prop("railline") or #rails == 0 then
		return
	end
	local own = diceAt(rails[1].Position)
	local look = piece("Track", rl)
	local mid = 0
	for _, r in rails do
		mid += r.Position.Z / #rails
	end
	local ballast = Color3.fromRGB(74, 70, 66)
	for _, r in rails do
		local s, rust = r.Size, r.Color
		deco(
			look,
			Vector3.new(s.X, 0.1, 0.78),
			r.CFrame * CFrame.new(0, -s.Y / 2 + 0.05, 0),
			shade(rust, 0.8),
			r.Material,
			{ Name = "Rail" }
		)
		deco(
			look,
			Vector3.new(s.X, 0.17, 0.5),
			r.CFrame * CFrame.new(0, s.Y / 2 + 0.02, 0),
			shade(rust, 1.14),
			r.Material,
			{ Name = "Rail" }
		)
		for _, e in { -1, 1 } do
			deco(
				look,
				Vector3.new(1.4, 0.26, s.Z + 0.14),
				r.CFrame * CFrame.new(e * (s.X / 2 - 0.5), -0.02, 0),
				shade(rust, 0.7),
				r.Material,
				{
					Name = "Fishplate",
				}
			)
		end
		if r.Position.Z < mid then
			deco(
				look,
				Vector3.new(s.X, 0.2, 10.6),
				CFrame.new(r.Position.X, r.Position.Y - 0.47, mid),
				jitter(own, ballast, 0.08),
				M.Pebble,
				{
					Name = "Ballast",
				}
			)
		end
	end
	table.sort(ties, function(a, b)
		return a.Position.X < b.Position.X
	end)
	for i, tie in ties do
		for _, side in { -1, 1 } do
			deco(
				look,
				Vector3.new(1, 0.07, 0.9),
				CFrame.new(tie.Position + Vector3.new(0, tie.Size.Y / 2 + 0.03, side * 2.4)),
				IRON,
				M.CorrodedMetal,
				{
					Name = "TiePlate",
				}
			)
		end
		local nxt = ties[i + 1]
		if nxt and nxt.Position.X - tie.Position.X < 7.5 then
			for k = 1, 2 do
				if own:NextNumber() < 0.86 then
					local p = tie.Position:Lerp(nxt.Position, k / 3)
					local broken = own:NextNumber() < 0.14
					deco(
						look,
						Vector3.new(
							own:NextNumber(1.05, 1.25),
							tie.Size.Y,
							if broken then own:NextNumber(3.6, 5.4) else own:NextNumber(8.1, 8.7)
						),
						CFrame.new(p - Vector3.new(0, 0.07, if broken then own:NextNumber(-1.8, 1.8) else 0))
							* CFrame.Angles(0, own:NextNumber(-0.07, 0.07) * (if broken then 3 else 1), 0),
						jitter(own, tie.Color, 0.3),
						tie.Material,
						{ Name = "Tie" }
					)
				end
			end
		end
	end
end

-- The last plain pieces out there: what's kept under the lean-to, the field's gate, the rail
-- line's crossing signs and the barrier where the road's closed.

-- (a square bale: the flakes it was pressed in show round it, two strings hold it, straw
-- stands out of its cut faces, and one that lies on the ground has shed round its foot)
local function squareBale(look: Instance, bale: BasePart, own: Random, ground: number)
	local cf, hay, s = bale.CFrame, bale.Color, bale.Size
	for k = 0, 4 do
		deco(
			look,
			Vector3.new(0.05, s.Y + 0.04, s.Z + 0.04),
			cf * CFrame.new((k - 2) * s.X * 0.19 + own:NextNumber(-0.1, 0.1), 0, 0),
			shade(hay, 0.8),
			bale.Material,
			{ Name = "Flake" }
		)
	end
	for _, z in { -s.Z * 0.24, s.Z * 0.24 } do
		deco(look, Vector3.new(s.X + 0.07, s.Y + 0.07, 0.05), cf * CFrame.new(0, 0, z), TWINE, SMOOTH, {
			Name = "Twine",
		})
	end
	for _, side in { -1, 1 } do
		for _ = 1, 3 do
			local long = own:NextNumber(0.5, 0.9)
			deco(
				look,
				Vector3.new(0.06, 0.05, long),
				cf
					* CFrame.new(own:NextNumber(-0.45, 0.45) * s.X, own:NextNumber(-0.35, 0.3) * s.Y, side * s.Z / 2)
					* CFrame.Angles(own:NextNumber(-0.5, 0.5), own:NextNumber(-0.6, 0.6), 0)
					* CFrame.new(0, 0, side * long * 0.35),
				jitter(own, shade(hay, 1.12), 0.3),
				SMOOTH,
				{ Name = "Straw" }
			)
		end
	end
	if bale.Position.Y - s.Y / 2 < ground + 0.4 then
		deco(
			look,
			Vector3.new(s.X + 0.7, 0.07, s.Z + 0.8),
			cf * CFrame.new(0, -s.Y / 2 + 0.035 + own:NextNumber(0, 0.03), 0),
			shade(hay, 0.86),
			bale.Material,
			{ Name = "LooseHay" }
		)
	end
end

-- (an old tyre, round the cylinder it is: its shoulders, the tread and its lugs, and in each
-- side the bead round the dark of its well)
local function oldTyre(look: Instance, tyre: BasePart)
	local cf, thick, dia = tyre.CFrame, tyre.Size.X, tyre.Size.Y
	local rubber = Color3.fromRGB(34, 34, 36)
	local function drum(x: number, d: number, long: number, color: Color3, material: Enum.Material, name: string)
		deco(
			look,
			Vector3.new(long, d, d),
			cf * CFrame.new(x, 0, 0),
			color,
			material,
			{ Name = name, Shape = CYLINDER }
		)
	end
	drum(0, dia - 0.36, thick + 0.1, rubber, M.Rubber, "Shoulder")
	drum(0, dia + 0.06, thick * 0.55, rubber, M.Rubber, "Tread")
	for _, side in { -1, 1 } do
		drum(side * (thick / 2 + 0.058), dia * 0.56, 0.02, Color3.fromRGB(12, 12, 14), SMOOTH, "Well")
		drum(side * (thick / 2 + 0.052), dia * 0.64, 0.014, shade(rubber, 0.7), M.Rubber, "Bead")
	end
	-- (two rows of small blocks, each row's turned its own way and set half a block round from
	-- the other's: a tread, not a cog's teeth)
	for k = 0, 23 do
		local row = if k % 2 == 0 then -1 else 1
		deco(
			look,
			Vector3.new(thick * 0.27, 0.07, 0.2),
			cf
				* CFrame.Angles(k * math.pi / 12, 0, 0)
				* CFrame.new(row * thick * 0.14, dia / 2 + 0.03, 0)
				* CFrame.Angles(0, row * 0.4, 0),
			rubber,
			M.Rubber,
			{ Name = "Lug" }
		)
	end
end

-- "leanto": what's kept under the farm's lean-to (`m`: the lean-to, `frame`: the ground at its
-- middle; the builder's square bales, the last of them the one fallen open; its leaning planks;
-- its two tyres: all of them stay). The bales as squareBale has them, and the open one's flakes
-- fallen away from its end in a fan onto the hay it shed; each plank's sawn end, two knots, a
-- split and its nails, and offcuts stacked on the ground beside them; the tyres as oldTyre has
-- them. Kept old: boxes, boards and two cylinders.
function GreenLooks.leanTo(m: Model, frame: CFrame, bales: { BasePart }, planks: { BasePart }, tyres: { BasePart })
	if not Looks.prop("leanto") then
		return
	end
	local own = diceAt(frame.Position)
	local look = piece("Kept", m)
	local ground = frame.Position.Y
	for _, bale in bales do
		squareBale(look, bale, own, ground)
	end
	local open = bales[#bales]
	if open then
		local s, hay = open.Size, open.Color
		for k = 1, 4 do
			local lean = math.rad(({ 16, 38, 60, 79 })[k] + own:NextNumber(-4, 4))
			deco(
				look,
				Vector3.new(0.42, s.Y, s.Z),
				open.CFrame
					* CFrame.new(-s.X / 2 - 0.3 - (k - 1) * 0.64, -s.Y / 2, own:NextNumber(-0.12, 0.12))
					* CFrame.Angles(0, own:NextNumber(-0.08, 0.08), lean)
					* CFrame.new(0, s.Y / 2, 0),
				shade(hay, if k % 2 == 0 then 0.93 else 1.05),
				open.Material,
				{ Name = "Flake" }
			)
		end
		deco(
			look,
			Vector3.new(3.6, 0.1, s.Z + 1),
			open.CFrame * CFrame.new(-s.X / 2 - 1.6, -s.Y / 2 + 0.09, 0),
			shade(hay, 0.9),
			open.Material,
			{ Name = "LooseHay" }
		)
	end
	for _, p in planks do
		local cf, s, wood = p.CFrame, p.Size, p.Color
		deco(
			look,
			Vector3.new(s.X + 0.02, 0.06, s.Z + 0.02),
			cf * CFrame.new(0, s.Y / 2 + 0.02, 0),
			shade(CUT, 0.8),
			M.Wood,
			{ Name = "EndGrain" }
		)
		for _ = 1, 2 do
			deco(
				look,
				Vector3.new(0.02, 0.22, 0.22),
				cf
					* CFrame.new(own:NextNumber(-0.3, 0.3) * s.X, own:NextNumber(-0.3, 0.38) * s.Y, s.Z / 2)
					* CFrame.Angles(0, math.rad(90), 0),
				shade(wood, 0.55),
				M.Wood,
				{ Name = "Knot", Shape = CYLINDER }
			)
		end
		local split = s.Y * own:NextNumber(0.18, 0.32)
		deco(
			look,
			Vector3.new(0.035, split, 0.012),
			cf * CFrame.new(own:NextNumber(-0.22, 0.22) * s.X, s.Y / 2 - split / 2, s.Z / 2 + 0.002),
			shade(wood, 0.45),
			M.Wood,
			{ Name = "Split" }
		)
		for _, x in { -0.3, 0.3 } do
			deco(
				look,
				Vector3.new(0.07, 0.07, 0.03),
				cf * CFrame.new(x * s.X, s.Y / 2 - 0.4, s.Z / 2 + 0.01),
				IRON,
				M.Metal,
				{
					Name = "Nail",
				}
			)
		end
	end
	local first = planks[1]
	if first then
		for k = 1, 3 do
			deco(
				look,
				Vector3.new(own:NextNumber(0.7, 1), 0.2, own:NextNumber(1.6, 2.6)),
				frame
					* CFrame.new(
						12.4 + own:NextNumber(-0.3, 0.3),
						0.1 + (k - 1) * 0.2,
						-4.6 + own:NextNumber(-0.3, 0.3)
					)
					* CFrame.Angles(0, own:NextNumber(-0.7, 0.7) + (k - 1) * 0.9, 0),
				jitter(own, first.Color, 0.3),
				M.WoodPlanks,
				{ Name = "Offcut" }
			)
		end
	end
	for _, tyre in tyres do
		oldTyre(look, tyre)
	end
end

-- "fieldgate": the field's gate, left open (`parent`: the folder its posts and rails are in,
-- which stay: the fence's own parts; `swing`: the ground at its hinge, the gate out along its
-- +Z, `long` of it). An upright at its middle on the face the brace isn't on, two strap hinges
-- on their pins, a bolt where each rail meets an upright, a latch and its keeper at the far
-- end and the chain it was last shut with hung off the stile, and the grass grown up through
-- it since. Kept old: two posts, four rails and a brace.
function GreenLooks.fieldGate(parent: Instance, swing: CFrame, long: number)
	if not Looks.prop("fieldgate") then
		return
	end
	local own = diceAt(swing.Position)
	local look = piece("GateTrim", parent)
	local wood = Parts.C.Fence
	local function fit(size: Vector3, x: number, y: number, z: number, color: Color3, name: string)
		deco(look, size, swing * CFrame.new(x, y, z), color, M.Metal, { Name = name })
	end
	deco(
		look,
		Vector3.new(0.16, 2.74, 0.34),
		swing * CFrame.new(-0.19, 2.5, long / 2 + 0.1),
		shade(wood, 0.92),
		M.Wood,
		{ Name = "Upright" }
	)
	for _, y in { 1.3, 3.7 } do
		fit(Vector3.new(0.05, 0.16, 1.5), -0.135, y, 0.85, IRON, "Strap")
		deco(
			look,
			Vector3.new(0.4, 0.18, 0.18),
			swing * CFrame.new(0, y, -0.06) * CFrame.Angles(0, 0, math.rad(90)),
			IRON,
			M.Metal,
			{ Name = "Hinge", Shape = CYLINDER }
		)
	end
	for _, y in { 1.3, 2.1, 2.9, 3.7 } do
		fit(Vector3.new(0.04, 0.09, 0.09), -0.13, y, 0.2, IRON, "Bolt")
		fit(Vector3.new(0.04, 0.09, 0.09), -0.29, y, long / 2 + 0.1, IRON, "Bolt")
		fit(Vector3.new(0.04, 0.09, 0.09), -0.13, y, long, IRON, "Bolt")
	end
	fit(Vector3.new(0.05, 0.1, 1), -0.135, 3.3, long - 0.2, IRON, "Latch")
	fit(Vector3.new(0.09, 0.2, 0.06), -0.14, 3.3, long - 0.62, IRON, "Keeper")
	for k = 0, 6 do
		deco(
			look,
			Vector3.new(0.05, 0.17, 0.1),
			swing * CFrame.new(0, 4.02 - k * 0.14, long + 0.22) * CFrame.Angles(0, (k % 2) * math.rad(90), 0),
			Color3.fromRGB(96, 94, 92),
			M.Metal,
			{ Name = "Chain" }
		)
	end
	-- (in tufts, as it grows at a fence post's foot: a blade on its own reads as a dropped stick)
	for _ = 1, 4 do
		local tuft = swing * Vector3.new(own:NextNumber(-0.2, 0.2), 0, own:NextNumber(1, long - 0.4))
		for _ = 1, 4 do
			local a, tall = own:NextNumber(0, 6.28), own:NextNumber(0.6, 1.5)
			deco(
				look,
				Vector3.new(0.05, tall, 0.12),
				CFrame.new(tuft.X + math.cos(a) * 0.2, swing.Position.Y + tall / 2 - 0.1, tuft.Z + math.sin(a) * 0.2)
					* CFrame.Angles(0, own:NextNumber(0, 6.28), 0)
					* CFrame.Angles(own:NextNumber(-0.3, 0.3), 0, own:NextNumber(-0.3, 0.3)),
				jitter(own, LONG_GRASS, 0.3),
				SMOOTH,
				{ Name = "Grass" }
			)
		end
	end
end

-- "crossingsign": a rail crossing's sign, into its Model (a car knocks it down whole: its
-- fittings go with it). `front`: the ground under its post, -Z the way its blades face; `top`:
-- the post's height. The blades are as they were and nothing lies across either face of them:
-- a footing, a bolted flange and a sleeve at the foot, a clamp round the post over and under
-- the blades, a cap, and a plain reflecting strip down the post's front and back between two
-- bands. Kept old: a bare pole.
function GreenLooks.crossingSign(m: Model, front: CFrame, top: number)
	if not Looks.prop("crossingsign") then
		return
	end
	m:SetAttribute("PropLook", "build")
	local function drum(y: number, d: number, tall: number, color: Color3, material: Enum.Material, name: string)
		deco(
			m,
			Vector3.new(tall, d, d),
			front * CFrame.new(0, y, 0) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			{ Name = name, Shape = CYLINDER }
		)
	end
	drum(0.1, 1, 0.2, FOOTING, M.Concrete, "Footing")
	drum(0.24, 0.64, 0.08, IRON, M.Metal, "Flange")
	drum(0.44, 0.46, 0.34, GALV, M.Metal, "Sleeve")
	for _, x in { -0.2, 0.2 } do
		for _, z in { -0.2, 0.2 } do
			deco(m, Vector3.new(0.09, 0.1, 0.09), front * CFrame.new(x, 0.32, z), GALV, M.Metal, { Name = "Bolt" })
		end
	end
	for _, y in { 6.9, 8.7 } do
		drum(y, 0.46, 0.1, GALV, M.Metal, "Clamp")
	end
	drum(top + 0.04, 0.4, 0.08, GALV, M.Metal, "Cap")
	for _, y in { 2.2, 6.2 } do
		drum(y, 0.37, 0.07, IRON, M.Metal, "Band")
	end
	for _, z in { -0.158, 0.158 } do
		deco(m, Vector3.new(0.15, 3.9, 0.02), front * CFrame.new(0, 4.2, z), Color3.fromRGB(226, 226, 220), SMOOTH, {
			Name = "Reflector",
		})
	end
end

-- "roadbarrier": one of the barriers where the road's closed. A holder: the Model its builder
-- lays its board and two legs into (they stay what they were: all of it stops a car), or nil
-- when kept old (a bare orange board on two white ones). `c`: the ground under its middle; the
-- board 0.4 through, 5 long along Z and 3.2 high, its foot 1 up; the legs across it 2 either
-- side of the middle. On each face five white bands slanted across the orange (no letters), in
-- a steel edge all round; a skid under each leg and a brace up each side of it; a warning lamp
-- at each end of the top, its lens amber and unlit (nothing added glows).
function GreenLooks.roadBarrier(parent: Instance, c: Vector3): Model?
	if not Looks.prop("roadbarrier") then
		return nil
	end
	local look = piece("Barricade", parent)
	local f = CFrame.new(c)
	local white = Color3.fromRGB(232, 230, 222)
	local MID = 2.6 -- (the board's middle, up)
	for _, side in { -1, 1 } do
		for _, band in { { -2, 2.3, 3.9 }, { -1, 1.3, 3.9 }, { 0, 1.3, 3.9 }, { 1, 1.3, 3.9 }, { 2, 1.3, 2.9 } } do
			local y = (band[2] + band[3]) / 2
			deco(
				look,
				Vector3.new(0.03, (band[3] - band[2]) * math.sqrt(2), 0.36),
				f * CFrame.new(side * 0.215, y, band[1] + y - MID) * CFrame.Angles(math.rad(45), 0, 0),
				white,
				SMOOTH,
				{ Name = "Band" }
			)
		end
	end
	deco(look, Vector3.new(0.52, 0.1, 5.12), f * CFrame.new(0, MID + 1.64, 0), GALV, M.Metal, { Name = "Edge" })
	deco(look, Vector3.new(0.5, 0.1, 5.08), f * CFrame.new(0, MID - 1.58, 0), GALV, M.Metal, { Name = "Edge" })
	for _, z in { -2.52, 2.52 } do
		deco(look, Vector3.new(0.5, 3.2, 0.08), f * CFrame.new(0, MID, z), GALV, M.Metal, { Name = "Edge" })
	end
	for _, z in { -2, 2 } do
		deco(look, Vector3.new(2.7, 0.18, 0.52), f * CFrame.new(0, 0.09, z), RUBBER, M.Rubber, { Name = "Skid" })
		local out = if z > 0 then 0.17 else -0.17
		for _, x in { -1, 1 } do
			rod(
				look,
				f * Vector3.new(x * 1.25, 0.2, z + out),
				f * Vector3.new(x * 0.45, 2, z + out),
				0.1,
				0.1,
				GALV,
				M.Metal,
				"Brace"
			)
		end
	end
	local amber = Color3.fromRGB(222, 150, 44)
	local case = Color3.fromRGB(214, 180, 60)
	for _, z in { -1.9, 1.9 } do
		deco(look, Vector3.new(0.34, 0.3, 0.5), f * CFrame.new(0, MID + 1.84, z), case, SMOOTH, { Name = "LampBase" })
		deco(look, Vector3.new(0.3, 0.72, 0.72), f * CFrame.new(0, MID + 2.33, z), case, SMOOTH, {
			Name = "LampCase",
			Shape = CYLINDER,
		})
		deco(look, Vector3.new(0.42, 0.58, 0.58), f * CFrame.new(0, MID + 2.33, z), amber, SMOOTH, {
			Name = "AmberLens",
			Shape = CYLINDER,
		})
	end
	return look
end

return GreenLooks
