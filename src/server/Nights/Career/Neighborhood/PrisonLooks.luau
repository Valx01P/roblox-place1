-- ModuleScript → Server.Nights.Career.Neighborhood.PrisonLooks
-- What stands in and round the prison (Neighborhood/Prison, 2026-12-18; the owner: "there are
-- patrol towers along the corners of the outside prison chainlink walls ideally with barbwire
-- above them for cosmetics", and of every new building "some nice assets for them that aren't
-- just simple shapes ... ensure the assets are quality though"): the chain-link fence with its
-- coils of wire, the guard towers, the sally port's gate leaves, the tiers' railings, a cell's
-- barred front and what's in a cell, the mess hall's tables, the showers, the yard's hoop,
-- weights and benches, the flood masts. All of it parts put together here, the way
-- Neighborhood/LabLooks' pieces are, and by the same rules:
--   • `cf` is a piece's base centre on the floor, its front -Z, unless it says;
--   • one Model a piece, its PrimaryPart its body, nothing invisible in it and no tag on it:
--     Career/Demolish takes one 18 studs or less across as one rigid piece;
--   • what collides is the body a hand would meet; the rest is detail (Parts.deco);
--   • a lit detail is a Neon part named "Screen", "Led" or "Glow": Career/RoomLights leaves
--     those lit in a dark room, and they carry no Light;
--   • nothing lettered and no maker's mark.
-- These are new pieces (there was no prison before), so none has an old build to go back to:
-- the building's own switch (Prison.ON) is what takes them away.

local Parts = require(script.Parent.Parts)
local PropLooks = require(script.Parent.PropLooks)

local M = Parts.M
local C = Parts.C
local T = PropLooks.tools
local at, dark, pale = T.at, T.dark, T.pale
local solid, slim, trim, rod, post = T.solid, T.slim, T.trim, T.rod, T.post
local deco = Parts.deco

local PrisonLooks = {}

local SMOOTH = M.SmoothPlastic
local GALV = Color3.fromRGB(150, 154, 156) -- galvanised steel: posts, rails, the wire
local WIRE = Color3.fromRGB(176, 180, 184)
local STEEL = Color3.fromRGB(128, 132, 138)
local DARK = Color3.fromRGB(52, 56, 62)
local INK = Color3.fromRGB(28, 30, 34)
local PAINT = Color3.fromRGB(86, 104, 112) -- the block's painted steel: bars, rails, doors
local CONCRETE = Color3.fromRGB(150, 148, 142)
local TOWER = Color3.fromRGB(196, 196, 188)
local ROOF = Color3.fromRGB(70, 74, 80)
local GLASS = Color3.fromRGB(170, 196, 208)
local AMBER = Color3.fromRGB(255, 178, 60)
local RED = Color3.fromRGB(236, 66, 54)
local GREEN = Color3.fromRGB(90, 230, 130)
local FLOOD = Color3.fromRGB(236, 244, 255)
local ORANGE = Color3.fromRGB(214, 110, 40)
local RUBBER = Color3.fromRGB(34, 34, 36)

PrisonLooks.PAINT = PAINT
PrisonLooks.GALV = GALV

local function piece(name: string, p: Instance): Model
	local m = Parts.model(name, p)
	m:SetAttribute("PropLook", "build")
	return m
end

-- A cylinder from `a` to `b` (world points): a strut, a brace, a strand of wire. A detail.
local function pipe(
	m: Instance,
	a: Vector3,
	b: Vector3,
	d: number,
	color: Color3,
	material: Enum.Material,
	name: string
): Part
	local dir = (b - a).Unit
	local up = if math.abs(dir.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local c = CFrame.lookAt((a + b) / 2, b, up) * CFrame.Angles(0, math.rad(90), 0)
	local p = deco(m, Vector3.new((b - a).Magnitude, d, d), c, color, material, { Name = name })
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function lit(m: Instance, cf: CFrame, sx: number, sy: number, sz: number, color: Color3, name: string): Part
	return deco(m, Vector3.new(sx, sy, sz), cf, color, M.Neon, { Name = name })
end

-- A loop of wire ----------------------------------------------------------------------------------------
-- One loop of a coil: a thin ring, cut once (a cylinder with a smaller one taken out of its
-- middle) and copied for every loop after it. Its axis is its own X. If the cut can't be made
-- here (false), a coil is drawn with see-through discs instead.
local ring: BasePart? | false = nil
local function ringOf(): BasePart?
	if ring == nil then
		ring = false
		local ok, res = pcall(function()
			local outer = Instance.new("Part")
			outer.Shape = Enum.PartType.Cylinder
			outer.Size = Vector3.new(0.09, 2, 2)
			outer.Anchored = true
			local inner = Instance.new("Part")
			inner.Shape = Enum.PartType.Cylinder
			inner.Size = Vector3.new(0.4, 1.82, 1.82)
			inner.Anchored = true
			local hold = Instance.new("Folder")
			hold.Name = "PrisonLooksCut"
			hold.Parent = workspace
			outer.Parent = hold
			inner.Parent = hold
			local done: any = nil
			local fine, err = pcall(function()
				done = (outer :: any):SubtractAsync(
					{ inner },
					Enum.CollisionFidelity.Box,
					Enum.RenderFidelity.Automatic
				)
			end)
			hold:Destroy()
			if not fine then
				error(err)
			end
			return done
		end)
		if ok and typeof(res) == "Instance" and res:IsA("BasePart") then
			res.Name = "WireLoop"
			res.Anchored = true
			res.CanCollide = false
			res.CanQuery = false
			res.CanTouch = false
			res.CastShadow = false
			res.Material = M.Metal
			res.Color = WIRE;
			(res :: any).UsePartColor = true
			ring = res
		else
			warn("[PrisonLooks] no wire loop (the coils are discs): " .. tostring(res))
		end
	end
	return if ring then ring else nil
end

-- A coil of wire from `a` to `b` (world points on its axis), `d` across: loops leaning one way
-- and the other in turn, as a concertina's do, and a strand through them. One Model.
function PrisonLooks.coil(parent: Instance, a: Vector3, b: Vector3, d: number, loops: number?): Model
	local m = piece("WireCoil", parent)
	local len = (b - a).Magnitude
	local n = loops or math.max(2, math.floor(len / 3 + 0.5))
	m.PrimaryPart = pipe(m, a, b, 0.07, WIRE, M.Metal, "Strand")
	local axis = CFrame.lookAt(a, b) * CFrame.Angles(0, math.rad(90), 0) -- (its X along the run)
	local tpl = ringOf()
	for i = 1, n do
		local u = len * (i - 0.5) / n
		local lean = if i % 2 == 0 then 0.42 else -0.42
		local cf = axis * CFrame.new(u, 0, 0) * CFrame.Angles(0, lean, 0)
		if tpl then
			local loop = tpl:Clone()
			loop.Size = Vector3.new(0.09, d, d)
			loop.CFrame = cf
			loop.Parent = m
		else
			local disc = deco(m, Vector3.new(0.05, d, d), cf, WIRE, M.Metal, { Name = "WireLoop" })
			disc.Shape = Enum.PartType.Cylinder
			disc.Transparency = 0.72
		end
	end
	return m
end

-- The fence -----------------------------------------------------------------------------------------------

-- A run of chain-link fence from `a` to `b` (world points on the ground), `h` high: a post every
-- ten studs or less (a cap on each, and an arm leaning out over the top toward `out`, a flat
-- world direction), and between each pair the mesh (see-through, solid), a rail along its top
-- and one along its foot, and a coil of wire on the arms. Span by span, so a blast or a car takes
-- what it hits. `o.first == false` / `o.last == false`: no post at that end (a corner's, stood
-- by the run before); `o.coil == false`: no wire; `o.low`: a second coil along its foot, inside.
function PrisonLooks.fence(parent: Instance, a: Vector3, b: Vector3, h: number, out: Vector3?, o: { [string]: any }?)
	local opts = o or {}
	local len = (b - a).Magnitude
	if len < 1 then
		return
	end
	local n = math.max(1, math.ceil(len / 10))
	local lean = (out or Vector3.zero) * 0.9
	local prev: Vector3? = nil
	for i = 0, n do
		local here = a:Lerp(b, i / n)
		if not ((i == 0 and opts.first == false) or (i == n and opts.last == false)) then
			Parts.post(parent, here - Vector3.new(0, 0.4, 0), h + 0.4, 0.42, GALV, M.Metal, { Name = "FencePost" })
			if opts.coil == false then
				deco(parent, Vector3.new(0.52, 0.52, 0.52), CFrame.new(here + Vector3.new(0, h, 0)), GALV, M.Metal, {
					Name = "PostCap",
					Shape = Enum.PartType.Ball,
				})
			end
			if opts.coil ~= false then
				pipe(
					parent,
					here + Vector3.new(0, h - 0.1, 0),
					here + Vector3.new(0, h + 1.5, 0) + lean,
					0.22,
					GALV,
					M.Metal,
					"WireArm"
				)
			end
		end
		if prev then
			local up = Vector3.new(0, h / 2 + 0.1, 0)
			Parts.beam(parent, prev + up, here + up, 0.12, h - 0.4, C.Chainlink, M.DiamondPlate, {
				Name = "FenceMesh",
				Transparency = 0.55,
				CastShadow = false,
			})
			for j, y in { h - 0.05 } do -- (the top rail; the mesh stands on the ground)
				local lift = Vector3.new(0, y, 0)
				Parts.beam(parent, prev + lift, here + lift, 0.16, 0.16, GALV, M.Metal, {
					Name = if j == 1 then "FenceRail" else "FenceFoot",
					CanCollide = j == 1,
					CastShadow = false,
				})
			end
			if opts.coil ~= false then
				local top = Vector3.new(0, h + 1.35, 0) + lean * 0.8
				PrisonLooks.coil(parent, prev + top, here + top, 1.9)
			end
			if opts.low then
				local foot = Vector3.new(0, 1.0, 0) - lean * 1.5
				PrisonLooks.coil(parent, prev + foot, here + foot, 1.7)
			end
		end
		prev = here
	end
end

-- A leaf of the sally port's gate, `w` wide and `h` high, shut across `cf` (its foot's middle,
-- x along it): a tube frame with a brace across it, chain link in it (solid), rollers on a track
-- and a coil along its top. One Model.
function PrisonLooks.gate(parent: Instance, cf: CFrame, w: number, h: number): Model
	local m = piece("PrisonGate", parent)
	local mesh = slim(m, cf, 0, h / 2 + 0.25, 0, w - 0.3, h - 0.5, 0.12, C.Chainlink, M.DiamondPlate, "GateMesh")
	mesh.Transparency = 0.5
	m.PrimaryPart = mesh
	for _, y in { 0.45, h } do
		solid(m, cf, 0, y, 0, w, 0.3, 0.3, DARK, M.Metal, "GateRail")
	end
	for _, x in { -w / 2 + 0.15, 0, w / 2 - 0.15 } do
		solid(m, cf, x, h / 2 + 0.2, 0, 0.3, h - 0.2, 0.3, DARK, M.Metal, "GateStile")
	end
	for _, s in { -1, 1 } do
		pipe(
			m,
			(cf * CFrame.new(s * 0.2, 0.6, 0)).Position,
			(cf * CFrame.new(s * (w / 2 - 0.3), h - 0.2, 0)).Position,
			0.14,
			DARK,
			M.Metal,
			"GateBrace"
		)
		rod(m, at(cf, s * (w / 2 - 1.2), 0.25, 0), 0.5, 0.3, "z", RUBBER, M.Metal, "GateRoller")
	end
	trim(m, cf, 0, 0.04, 0, w + 1, 0.08, 0.5, DARK, M.Metal, "GateTrack")
	-- (a striped plate at a driver's eye, and a lamp on the post side)
	for i = -2, 2 do
		trim(
			m,
			cf,
			i * 0.6,
			4.2,
			-0.12,
			0.3,
			0.9,
			0.03,
			if i % 2 == 0 then Color3.fromRGB(226, 186, 52) else INK,
			SMOOTH,
			"Stripe"
		)
	end
	PrisonLooks.coil(
		m,
		(cf * CFrame.new(-w / 2, h + 1.1, 0)).Position,
		(cf * CFrame.new(w / 2, h + 1.1, 0)).Position,
		1.8
	)
	return m
end

-- A gate post, `h` high, with a lamp on its head (amber: the gate's shut).
function PrisonLooks.gatePost(parent: Instance, cf: CFrame, h: number): Model
	local m = piece("GatePost", parent)
	m.PrimaryPart = solid(m, cf, 0, h / 2 - 0.2, 0, 1, h + 0.4, 1, DARK, M.Metal, "GatePost")
	trim(m, cf, 0, h + 0.1, 0, 1.2, 0.2, 1.2, GALV, M.Metal, "Cap")
	trim(m, cf, 0, 0.2, 0, 1.5, 0.4, 1.5, CONCRETE, M.Concrete, "Footing")
	rod(m, at(cf, 0, h + 0.5, 0), 0.5, 0.6, "y", AMBER, M.Neon, "Led")
	rod(m, at(cf, 0, h + 0.85, 0), 0.6, 0.1, "y", INK, M.Metal, "LampCap")
	return m
end

-- The towers ------------------------------------------------------------------------------------------------

PrisonLooks.TOWER_DECK = 20 -- a tower's deck, over the ground
PrisonLooks.TOWER_HALF = 5 -- half its deck's width

-- A guard tower on `cf` (the ground under its middle), its ladder on its -Z side: four legs on
-- footings, braced crosswise and tied half way; a deck (solid, PrisonLooks.TOWER_DECK up) with a
-- kick plate and a rail round it; the cabin on it (a low wall, glass over it all round, corner
-- posts, a door's gap over the ladder); a roof with deep eaves, a vent and a mast with a lamp; a
-- searchlight on the rail aimed along `aim` (a flat world direction; its lens named "Glow"); and
-- the ladder, a real one (a TrussPart: it climbs), in a cage of hoops. The cabin, the walkway's
-- rail and the searchlight go into `open` (they're in the way of nobody's eyes: Neighborhood/
-- Prison says so to the guards), the rest into `parent`. Returns the searchlight's lens.
function PrisonLooks.tower(parent: Instance, open: Instance, cf: CFrame, aim: Vector3): Part
	local D = PrisonLooks.TOWER_DECK
	local R = PrisonLooks.TOWER_HALF
	-- The legs and their braces: each its own part (the whole is far taller than a rigid piece).
	local legs = Parts.folder("TowerLegs", parent)
	local foot = R - 1
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local base = at(cf, sx * foot, 0, sz * foot)
			Parts.part(legs, Vector3.new(1.8, 0.8, 1.8), base * CFrame.new(0, 0.2, 0), CONCRETE, M.Concrete, {
				Name = "TowerFooting",
			})
			Parts.part(
				legs,
				Vector3.new(0.7, D - 1.2, 0.7),
				base * CFrame.new(0, (D - 1.2) / 2 + 0.6, 0),
				DARK,
				M.Metal,
				{
					Name = "TowerLeg",
				}
			)
			deco(
				legs,
				Vector3.new(1.1, 0.12, 1.1),
				base * CFrame.new(0, 0.66, 0),
				GALV,
				M.Metal,
				{ Name = "BasePlate" }
			)
		end
	end
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		-- (two bays of crossed braces a side, and a tie between them)
		local nx, nz = side[1], side[2]
		local function corner(s: number, y: number): Vector3
			if nx ~= 0 then
				return (cf * CFrame.new(nx * foot, y, s * foot)).Position
			end
			return (cf * CFrame.new(s * foot, y, nz * foot)).Position
		end
		local mid = D / 2
		for _, bay in { { 1.2, mid }, { mid, D - 1.2 } } do
			pipe(legs, corner(-1, bay[1]), corner(1, bay[2]), 0.22, DARK, M.Metal, "TowerBrace")
			pipe(legs, corner(1, bay[1]), corner(-1, bay[2]), 0.22, DARK, M.Metal, "TowerBrace")
		end
		pipe(legs, corner(-1, mid), corner(1, mid), 0.26, DARK, M.Metal, "TowerTie")
	end
	-- The deck.
	local deck = piece("TowerDeck", parent)
	deck.PrimaryPart = solid(deck, cf, 0, D - 0.3, 0, R * 2, 0.6, R * 2, DARK, M.DiamondPlate, "TowerDeck")
	for _, s in { -1, 1 } do
		trim(deck, cf, s * (R - 0.2), D - 0.9, 0, 0.4, 0.6, R * 2, DARK, M.Metal, "DeckBeam")
		trim(deck, cf, 0, D - 0.9, s * (R - 0.2), R * 2, 0.6, 0.4, DARK, M.Metal, "DeckBeam")
	end
	-- The cabin: 8 x 8 inside the deck's walkway.
	local cabin = piece("TowerCabin", open)
	local H = R - 1 -- half the cabin
	local wall = 3.2
	local top = 8.2
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local nx, nz = side[1], side[2]
		local door = nz == -1 -- (the ladder's side: a gap in the middle of it)
		local runs = if door then { { -H, -1.5 }, { 1.5, H } } else { { -H, H } }
		for _, r in runs do
			local c, w = (r[1] + r[2]) / 2, r[2] - r[1]
			local x, z = if nx ~= 0 then nx * H else c, if nx ~= 0 then c else nz * H
			local sx, sz = if nx ~= 0 then 0.3 else w, if nx ~= 0 then w else 0.3
			local low = solid(cabin, cf, x, D + wall / 2, z, sx, wall, sz, TOWER, M.Metal, "CabinWall")
			if not cabin.PrimaryPart then
				cabin.PrimaryPart = low
			end
			trim(
				cabin,
				cf,
				x + nx * 0.17,
				D + wall * 0.5,
				z + nz * 0.17,
				if nx ~= 0 then 0.04 else w,
				0.5,
				if nx ~= 0 then w else 0.04,
				ORANGE,
				SMOOTH,
				"Band"
			)
			trim(
				cabin,
				cf,
				x,
				D + wall + 0.08,
				z,
				if nx ~= 0 then 0.5 else w,
				0.16,
				if nx ~= 0 then w else 0.5,
				DARK,
				M.Metal,
				"Sill"
			)
			local pane = deco(
				cabin,
				Vector3.new(if nx ~= 0 then 0.08 else w, top - wall - 0.5, if nx ~= 0 then w else 0.08),
				at(cf, x, D + (wall + top) / 2 - 0.1, z),
				GLASS,
				M.Glass,
				{ Name = "CabinGlass" }
			)
			pane.Transparency = 0.72
			pane.Reflectance = 0.08
		end
		-- (mullions, a third of the way along each side)
		for _, u in { -H / 3, H / 3 } do
			if not (door and math.abs(u) < 1.6) then
				trim(
					cabin,
					cf,
					if nx ~= 0 then nx * H else u,
					D + (wall + top) / 2,
					if nx ~= 0 then u else nz * H,
					0.14,
					top - wall,
					0.14,
					DARK,
					M.Metal,
					"Mullion"
				)
			end
		end
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			slim(cabin, cf, sx * H, D + top / 2, sz * H, 0.5, top, 0.5, DARK, M.Metal, "CabinPost")
		end
	end
	for _, sx in { -1, 1 } do
		trim(cabin, cf, sx * 1.6, D + top / 2, -H, 0.3, top, 0.4, DARK, M.Metal, "DoorJamb")
	end
	-- (a shelf with a radio and a lamp, a stool)
	trim(cabin, cf, 0, D + 2.9, H - 0.9, 5, 0.14, 1.5, DARK, M.Metal, "Shelf")
	trim(cabin, cf, -1.4, D + 3.3, H - 0.9, 1.3, 0.7, 0.8, INK, SMOOTH, "Radio")
	lit(cabin, at(cf, -1.4, D + 3.35, H - 1.31), 0.7, 0.2, 0.02, GREEN, "Led")
	rod(cabin, at(cf, -0.85, D + 4.0, H - 0.7), 0.05, 1.0, "y", INK, M.Metal, "Aerial")
	rod(cabin, at(cf, 1.5, D + 3.1, H - 0.9), 0.5, 0.26, "y", STEEL, M.Metal, "Mug")
	rod(cabin, at(cf, 2.3, D + 1.9, 1.0), 1.1, 0.14, "y", INK, M.Fabric, "Stool")
	rod(cabin, at(cf, 2.3, D + 0.95, 1.0), 0.18, 1.8, "y", STEEL, M.Metal, "StoolLeg")
	-- The roof: a slab with deep eaves, a second step, a vent, a mast with a lamp.
	local roof = piece("TowerRoof", parent)
	roof.PrimaryPart = solid(roof, cf, 0, D + top + 0.25, 0, R * 2 + 2.4, 0.5, R * 2 + 2.4, ROOF, M.Metal, "TowerRoof")
	trim(roof, cf, 0, D + top + 0.75, 0, R * 2 - 1, 0.5, R * 2 - 1, dark(ROOF, 0.15), M.Metal, "RoofStep")
	trim(roof, cf, 0, D + top + 1.2, 0, R * 2 - 5, 0.4, R * 2 - 5, ROOF, M.Metal, "RoofCap")
	for _, s in { -1, 1 } do
		trim(roof, cf, s * (R + 1.2), D + top + 0.1, 0, 0.14, 0.5, R * 2 + 2.4, GALV, M.Metal, "Gutter")
		trim(roof, cf, 0, D + top + 0.1, s * (R + 1.2), R * 2 + 2.4, 0.5, 0.14, GALV, M.Metal, "Gutter")
	end
	rod(roof, at(cf, 2.2, D + top + 1.9, 2.2), 1.1, 1.0, "y", GALV, M.Metal, "Vent")
	rod(roof, at(cf, 2.2, D + top + 2.5, 2.2), 1.5, 0.16, "y", GALV, M.Metal, "VentCap")
	rod(roof, at(cf, -2.4, D + top + 3.4, -2.4), 0.16, 4.0, "y", DARK, M.Metal, "Mast")
	local beacon = deco(
		roof,
		Vector3.new(0.5, 0.5, 0.5),
		at(cf, -2.4, D + top + 5.5, -2.4),
		RED,
		M.Neon,
		{ Name = "Led", Shape = Enum.PartType.Ball }
	)
	beacon.CastShadow = false
	lit(roof, at(cf, 0, D + top - 0.02, 0), 2.2, 0.06, 0.7, FLOOD, "Glow") -- (the cabin's own strip)
	-- The walkway's rail: posts at the corners and the middles, three rails and a kick plate.
	local rail = piece("TowerRail", open)
	for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local nx, nz = side[1], side[2]
		local door = nz == -1
		local e = R - 0.15
		local runs = if door then { { -e, -1.5 }, { 1.5, e } } else { { -e, e } }
		for _, r in runs do
			local c, w = (r[1] + r[2]) / 2, r[2] - r[1]
			local x, z = if nx ~= 0 then nx * e else c, if nx ~= 0 then c else nz * e
			for j, y in { 3.4, 2.2, 1.1 } do
				local bar = if j == 1 then slim else trim
				local p = bar(
					rail,
					cf,
					x,
					D + y,
					z,
					if nx ~= 0 then 0.16 else w,
					0.16,
					if nx ~= 0 then w else 0.16,
					GALV,
					M.Metal,
					"Rail"
				)
				if not rail.PrimaryPart then
					rail.PrimaryPart = p
				end
			end
			trim(
				rail,
				cf,
				x,
				D + 0.3,
				z,
				if nx ~= 0 then 0.1 else w,
				0.6,
				if nx ~= 0 then w else 0.1,
				DARK,
				M.Metal,
				"Kick"
			)
		end
		for _, u in { -e, 0, e } do
			if not (door and u == 0) and (u ~= e or nx ~= 0) and (u ~= -e or nx ~= 0) then
				trim(
					rail,
					cf,
					if nx ~= 0 then nx * e else u,
					D + 1.7,
					if nx ~= 0 then u else nz * e,
					0.2,
					3.4,
					0.2,
					GALV,
					M.Metal,
					"RailPost"
				)
			end
		end
	end
	-- The searchlight, on the rail at the corner toward `aim`.
	local local_ = cf:VectorToObjectSpace(aim)
	local sx = if local_.X >= 0 then 1 else -1
	local sz = if local_.Z >= 0 then 1 else -1
	local light = piece("Searchlight", open)
	local stand = at(cf, sx * (R - 0.5), D, sz * (R - 0.5))
	light.PrimaryPart = slim(light, stand, 0, 2.0, 0, 0.3, 4.0, 0.3, DARK, M.Metal, "LightStand")
	local headAt = stand.Position + Vector3.new(0, 4.4, 0)
	local look = CFrame.lookAt(headAt, headAt + aim.Unit * 10 - Vector3.new(0, 4.5, 0))
	rod(light, look * CFrame.Angles(0, math.rad(90), 0), 1.5, 1.3, "x", DARK, M.Metal, "LightDrum")
	rod(
		light,
		look * CFrame.new(0, 0, 0.75) * CFrame.Angles(0, math.rad(90), 0),
		1.1,
		0.3,
		"x",
		INK,
		M.Metal,
		"LightBack"
	)
	local lens = rod(
		light,
		look * CFrame.new(0, 0, -0.68) * CFrame.Angles(0, math.rad(90), 0),
		1.3,
		0.08,
		"x",
		FLOOD,
		M.Neon,
		"Glow"
	)
	rod(
		light,
		look * CFrame.new(0, 0, -0.74) * CFrame.Angles(0, math.rad(90), 0),
		1.56,
		0.1,
		"x",
		GALV,
		M.Metal,
		"LightRim"
	)
	for _, s in { -1, 1 } do
		trim(light, look, s * 0.84, -0.3, 0, 0.1, 1.3, 0.3, DARK, M.Metal, "LightYoke")
		rod(light, look * CFrame.new(s * 0.92, 0, 0), 0.3, 0.12, "x", GALV, M.Metal, "YokeKnob")
	end
	trim(light, stand, 0, 3.7, 0, 1.9, 0.14, 0.4, DARK, M.Metal, "YokeFoot")
	-- The ladder: a truss (it climbs) from the ground to the deck's edge, caged above head height.
	local ladder = Instance.new("TrussPart")
	ladder.Name = "TowerLadder"
	ladder.Anchored = true
	ladder.Size = Vector3.new(2, D + 3, 2)
	ladder.CFrame = at(cf, 0, (D + 3) / 2, -(R + 1))
	ladder.Color = GALV
	ladder.Material = M.Metal
	ladder.Parent = legs
	local tpl = ringOf()
	for y = 8, D - 2, 3 do
		local c = at(cf, 0, y, -(R + 2.4)) * CFrame.Angles(0, 0, math.rad(90))
		if tpl then
			local hoop = tpl:Clone()
			hoop.Name = "LadderHoop"
			hoop.Size = Vector3.new(0.14, 3.4, 3.4)
			hoop.Color = GALV
			hoop.CFrame = c
			hoop.Parent = legs
		end
	end
	for _, s in { -1, 1 } do
		trim(legs, cf, s * 1.5, (8 + D) / 2, -(R + 3.3), 0.1, D - 8, 0.1, GALV, M.Metal, "CageStrap")
	end
	trim(legs, cf, 0, (8 + D) / 2, -(R + 4.05), 0.1, D - 8, 0.1, GALV, M.Metal, "CageStrap")
	return lens
end

-- The tiers' rail ------------------------------------------------------------------------------------------

-- A gallery's rail from `a` to `b` (world points on the floor's edge), 3.6 high: a post every
-- four studs or so, a round top rail (solid: it stops a body), a mid rail, a kick plate, and
-- wire mesh between them. In Models no longer than 16 studs, into `parent`.
function PrisonLooks.rail(parent: Instance, a: Vector3, b: Vector3, color: Color3?)
	local c = color or PAINT
	local len = (b - a).Magnitude
	if len < 0.5 then
		return
	end
	local pieces = math.max(1, math.ceil(len / 16))
	local dir = (b - a).Unit
	for k = 1, pieces do
		local p0 = a + dir * (len * (k - 1) / pieces)
		local p1 = a + dir * (len * k / pieces)
		local run = (p1 - p0).Magnitude
		local m = piece("TierRail", parent)
		local f = CFrame.lookAt(p0, p1) * CFrame.Angles(0, math.rad(90), 0) -- (x along the run)
		local mid = f * CFrame.new(run / 2, 0, 0)
		local mesh = solid(m, mid, 0, 1.9, 0, run, 3.4, 0.12, c, M.DiamondPlate, "RailMesh")
		mesh.Transparency = 0.7
		mesh.CastShadow = false
		m.PrimaryPart = mesh
		local top = pipe(m, p0 + Vector3.new(0, 3.6, 0), p1 + Vector3.new(0, 3.6, 0), 0.3, c, M.Metal, "TopRail")
		top.CanCollide = true
		top.CanQuery = true
		pipe(m, p0 + Vector3.new(0, 1.9, 0), p1 + Vector3.new(0, 1.9, 0), 0.16, c, M.Metal, "MidRail")
		trim(m, mid, 0, 0.3, 0, run, 0.6, 0.1, dark(c, 0.3), M.Metal, "Kick")
		local n = math.max(1, math.floor(run / 4 + 0.5))
		for i = 0, n do
			if i < n or k == pieces then
				trim(m, f, run * i / n, 1.8, 0, 0.22, 3.6, 0.22, c, M.Metal, "RailPost")
			end
		end
	end
end

-- A cell ---------------------------------------------------------------------------------------------------

-- A cell's barred front, `w` wide and `h` high, on `cf` (the middle of its foot, x along it), with
-- a doorway `door` wide at `dc` along it left open for the cell's door (LandmarkKit's "bars"
-- leaf): round bars either side (solid: they stop a body, and a round goes between them), three
-- flat rails through them, a sill and a head, and over the doorway a steel header with a lamp
-- (green: `led`) and a row of short bars. One Model. Returns it.
function PrisonLooks.cellFront(
	parent: Instance,
	cf: CFrame,
	w: number,
	h: number,
	dc: number,
	door: number,
	top: number
): Model
	local m = piece("CellBars", parent)
	local x0, x1 = -w / 2, w / 2
	local d0, d1 = dc - door / 2, dc + door / 2
	for _, r in { { x0, d0 }, { d1, x1 } } do
		local run = r[2] - r[1]
		if run > 0.4 then
			local n = math.max(1, math.floor(run / 0.72))
			for i = 0, n do
				local x = r[1] + 0.14 + (run - 0.28) * i / n
				local bar = post(m, at(cf, x, h / 2, 0), 0.2, h, PAINT, M.Metal, "Bar")
				bar.CastShadow = false
			end
			local c = (r[1] + r[2]) / 2
			for _, y in { 0.5, h * 0.5, h - 0.5 } do
				local rail = trim(m, cf, c, y, 0, run, 0.3, 0.28, dark(PAINT, 0.2), M.Metal, "BarRail")
				if not m.PrimaryPart then
					m.PrimaryPart = rail
				end
			end
		end
	end
	-- (the header over the doorway: a solid plate, short bars to the ceiling over it)
	local head = solid(m, cf, dc, top + 0.35, 0, door + 0.3, 0.7, 0.34, dark(PAINT, 0.2), M.Metal, "DoorHead")
	if not m.PrimaryPart then
		m.PrimaryPart = head
	end
	local nb = math.max(2, math.floor(door / 0.72))
	for i = 0, nb do
		local x = d0 + 0.14 + (door - 0.28) * i / nb
		local bar = post(m, at(cf, x, (top + 0.7 + h) / 2, 0), 0.2, h - top - 0.7, PAINT, M.Metal, "Bar")
		bar.CastShadow = false
	end
	for _, x in { d0 - 0.12, d1 + 0.12 } do
		slim(m, cf, x, top / 2, 0, 0.26, top, 0.36, dark(PAINT, 0.2), M.Metal, "DoorJamb")
	end
	-- (the lock's box on the jamb, and the lamp over the door)
	trim(m, cf, d1 + 0.5, 3.5, -0.2, 0.7, 1.0, 0.3, DARK, M.Metal, "LockBox")
	rod(m, at(cf, d1 + 0.5, 3.5, -0.37), 0.22, 0.06, "z", GALV, M.Metal, "Keyhole")
	lit(m, at(cf, dc, top + 0.35, -0.2), 0.5, 0.2, 0.04, RED, "Led")
	return m
end

-- A cell's steel basin on its back wall (`cf`: the floor under it, the wall at +Z): a bowl on
-- a pedestal, a spout, a push button, a polished plate for a mirror over it.
function PrisonLooks.sink(parent: Instance, cf: CFrame): Model
	local m = piece("CellSink", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.7, 0.1, 1.6, 0.5, 1.2, STEEL, M.Metal, "CellSink")
	trim(m, cf, 0, 2.93, 0.05, 1.2, 0.06, 0.8, dark(STEEL, 0.35), M.Metal, "Bowl")
	trim(m, cf, 0, 1.25, 0.35, 0.7, 2.5, 0.6, STEEL, M.Metal, "Pedestal")
	rod(m, at(cf, 0, 3.25, 0.5), 0.12, 0.5, "y", GALV, M.Metal, "Spout")
	rod(m, at(cf, 0, 3.45, 0.32), 0.1, 0.4, "z", GALV, M.Metal, "SpoutArm")
	rod(m, at(cf, 0.5, 3.05, 0.5), 0.16, 0.1, "y", GALV, M.Metal, "Button")
	local mirror = trim(m, cf, 0, 5.0, 0.66, 1.3, 1.6, 0.04, Color3.fromRGB(196, 204, 210), M.Metal, "Mirror")
	mirror.Reflectance = 0.35
	trim(m, cf, 0, 5.0, 0.68, 1.46, 1.76, 0.03, DARK, M.Metal, "MirrorFrame")
	return m
end

-- A cell's shelf on a wall (`cf`: the wall's face at the shelf's height, the room at -Z): a
-- steel shelf on two brackets with a few things on it (books, a cup, a folded towel), and
-- three hooks under it.
function PrisonLooks.shelf(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("CellShelf", parent)
	m.PrimaryPart = solid(m, cf, 0, 0, -0.45, w, 0.1, 0.9, STEEL, M.Metal, "CellShelf")
	for _, s in { -1, 1 } do
		trim(m, cf, s * (w / 2 - 0.3), -0.3, -0.3, 0.08, 0.5, 0.6, DARK, M.Metal, "Bracket")
	end
	local dice = Parts.own(cf)
	local x = -w / 2 + 0.3
	local spines = {
		Color3.fromRGB(120, 60, 52),
		Color3.fromRGB(58, 84, 110),
		Color3.fromRGB(196, 186, 150),
		Color3.fromRGB(70, 98, 70),
	}
	for i = 1, 3 do
		local thick = dice:NextNumber(0.18, 0.3)
		local tall = dice:NextNumber(0.7, 0.9)
		trim(
			m,
			cf,
			x + thick / 2,
			0.05 + tall / 2,
			-0.4,
			thick,
			tall,
			0.6,
			spines[(i - 1) % #spines + 1],
			SMOOTH,
			"Book"
		)
		x += thick + 0.02
	end
	rod(m, at(cf, w / 2 - 0.45, 0.3, -0.5), 0.36, 0.5, "y", pale(STEEL, 0.4), SMOOTH, "Cup")
	trim(m, cf, 0.2, 0.17, -0.45, 0.8, 0.24, 0.6, Color3.fromRGB(216, 214, 204), M.Fabric, "Towel")
	for i = -1, 1, 2 do
		rod(m, at(cf, i * 0.5, -0.5, -0.1), 0.06, 0.2, "z", GALV, M.Metal, "Hook")
	end
	return m
end

-- A caged lamp on a wall or a ceiling (`cf`: its base's middle, the light out along -Z): a
-- base, a lit lens (named "Glow": no Light of its own) and a wire guard over it.
function PrisonLooks.cageLamp(parent: Instance, cf: CFrame): Model
	local m = piece("CageLamp", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.1, 1.5, 0.7, 0.2, DARK, M.Metal, "LampBase")
	lit(m, at(cf, 0, 0, -0.3), 1.2, 0.44, 0.3, FLOOD, "Glow")
	for i = -1, 1 do
		trim(m, cf, i * 0.45, 0, -0.5, 0.04, 0.6, 0.04, GALV, M.Metal, "Guard")
	end
	for _, y in { -0.3, 0.3 } do
		trim(m, cf, 0, y, -0.5, 1.4, 0.04, 0.04, GALV, M.Metal, "Guard")
	end
	return m
end

-- The mess hall -----------------------------------------------------------------------------------------

-- A mess table, `w` long (along x): a steel top on a pedestal bolted down, and a round stool on
-- an arm at each place (`w` / 2.4 a side). Solid: the top and the stools.
function PrisonLooks.messTable(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("MessTable", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.75, 0, w, 0.2, 3, STEEL, M.Metal, "MessTable")
	trim(m, cf, 0, 2.6, 0, w - 0.3, 0.12, 2.7, dark(STEEL, 0.25), M.Metal, "Apron")
	for _, x in { -w / 2 + 1.2, w / 2 - 1.2 } do
		slim(m, cf, x, 1.35, 0, 0.5, 2.5, 0.5, DARK, M.Metal, "Pedestal")
		trim(m, cf, x, 0.06, 0, 1.6, 0.12, 2.2, DARK, M.Metal, "Flange")
	end
	local n = math.max(2, math.floor(w / 2.4))
	for i = 1, n do
		local x = -w / 2 + w * (i - 0.5) / n
		for _, s in { -1, 1 } do
			local seat = post(m, at(cf, x, 1.7, s * 2.5), 1.3, 0.2, ORANGE, SMOOTH, "Stool")
			seat.CastShadow = false
			rod(m, at(cf, x, 0.85, s * 2.5), 0.24, 1.6, "y", DARK, M.Metal, "StoolPost")
			rod(m, at(cf, x, 0.5, s * 1.7), 0.18, 1.7, "z", DARK, M.Metal, "StoolArm")
		end
	end
	-- (trays left on it)
	local dice = Parts.own(cf)
	for i = 1, math.max(1, n - 1) do
		local x = -w / 2 + w * (i - 0.2) / n + dice:NextNumber(-0.3, 0.3)
		local z = if i % 2 == 0 then 0.8 else -0.8
		local tray = at(cf, x, 2.88, z) * CFrame.Angles(0, dice:NextNumber(-0.2, 0.2), 0)
		trim(m, tray, 0, 0, 0, 1.5, 0.06, 1.0, Color3.fromRGB(150, 110, 78), SMOOTH, "Tray")
		rod(m, at(tray, -0.35, 0.1, 0), 0.5, 0.14, "y", pale(STEEL, 0.5), SMOOTH, "Bowl")
		rod(m, at(tray, 0.45, 0.17, -0.2), 0.26, 0.3, "y", pale(STEEL, 0.3), SMOOTH, "Cup")
	end
	return m
end

-- The mess hall's serving counter, `w` long: a steel cabinet with a tray rail along its front,
-- wells let into its top (three of them lidded), a sneeze guard on posts and a lit strip under
-- its shelf.
function PrisonLooks.servery(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("Servery", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.6, 0, w, 3.2, 2.4, STEEL, M.Metal, "Servery")
	trim(m, cf, 0, 0.2, -0.1, w - 0.2, 0.4, 2.3, DARK, M.Metal, "Kick")
	trim(m, cf, 0, 3.26, 0, w + 0.1, 0.12, 2.6, pale(STEEL, 0.2), M.Metal, "Top")
	for _, z in { -1.55, -1.85 } do
		rod(m, at(cf, 0, 2.9, z), 0.1, w, "x", GALV, M.Metal, "TrayRail")
	end
	local n = math.max(2, math.floor(w / 2.6))
	for i = 1, n do
		local x = -w / 2 + w * (i - 0.5) / n
		trim(m, cf, x, 3.33, 0.1, w / n - 0.5, 0.04, 1.6, dark(STEEL, 0.4), M.Metal, "Well")
		if i % 2 == 1 then
			trim(m, cf, x, 3.42, 0.1, w / n - 0.6, 0.12, 1.5, pale(STEEL, 0.3), M.Metal, "Lid")
			rod(m, at(cf, x, 3.54, 0.1), 0.1, 0.6, "x", INK, SMOOTH, "LidHandle")
		end
		trim(m, cf, x, 1.7, -1.22, w / n - 0.3, 2.4, 0.03, dark(STEEL, 0.12), M.Metal, "Panel")
	end
	for _, x in { -w / 2 + 0.3, 0, w / 2 - 0.3 } do
		trim(m, cf, x, 4.3, -0.9, 0.1, 2.0, 0.1, GALV, M.Metal, "GuardPost")
	end
	local glass = deco(
		m,
		Vector3.new(w - 0.4, 1.3, 0.06),
		at(cf, 0, 4.5, -1.1) * CFrame.Angles(math.rad(-18), 0, 0),
		GLASS,
		M.Glass,
		{
			Name = "SneezeGuard",
		}
	)
	glass.Transparency = 0.7
	trim(m, cf, 0, 5.34, -0.6, w - 0.2, 0.08, 1.0, STEEL, M.Metal, "Shelf")
	lit(m, at(cf, 0, 5.27, -0.6), w - 1, 0.05, 0.2, FLOOD, "Led")
	return m
end

-- The showers ------------------------------------------------------------------------------------------

-- A shower place on a wall (`cf`: the floor at the wall's foot, the room at -Z): a riser, a
-- head on an arm, a push valve, a soap dish, a drain in the floor and a low tiled screen on
-- its left.
function PrisonLooks.shower(parent: Instance, cf: CFrame, screen: boolean?): Model
	local m = piece("Shower", parent)
	m.PrimaryPart = slim(m, cf, 0, 3.6, -0.12, 0.5, 7.2, 0.14, pale(STEEL, 0.2), M.Metal, "ShowerPlate")
	rod(m, at(cf, 0, 4.2, -0.3), 0.14, 5.6, "y", GALV, M.Metal, "Riser")
	rod(m, at(cf, 0, 7.0, -0.7), 0.12, 0.9, "z", GALV, M.Metal, "ShowerArm")
	rod(m, at(cf, 0, 6.85, -1.15) * CFrame.Angles(math.rad(-20), 0, 0), 0.7, 0.16, "y", GALV, M.Metal, "ShowerHead")
	rod(m, at(cf, 0, 3.9, -0.32), 0.34, 0.14, "z", GALV, M.Metal, "Valve")
	trim(m, cf, 0.6, 3.4, -0.22, 0.6, 0.08, 0.36, pale(STEEL, 0.2), M.Metal, "SoapDish")
	trim(m, cf, 0.6, 3.5, -0.22, 0.34, 0.12, 0.2, Color3.fromRGB(232, 226, 190), SMOOTH, "Soap")
	rod(m, at(cf, 0, 0.03, -1.4), 0.7, 0.06, "y", DARK, M.Metal, "Drain")
	if screen then
		solid(m, cf, -1.9, 2.4, -1.5, 0.3, 4.8, 3.0, Color3.fromRGB(206, 214, 214), M.Marble, "ShowerScreen")
		trim(m, cf, -1.9, 4.85, -1.5, 0.4, 0.1, 3.1, STEEL, M.Metal, "ScreenCap")
	end
	return m
end

-- A row of steel lockers, `n` doors, on `cf` (their backs at +Z): a vent and a handle on each
-- door, a sloped top, a plinth.
function PrisonLooks.lockers(parent: Instance, cf: CFrame, n: number, color: Color3?): Model
	local m = piece("Lockers", parent)
	local c = color or PAINT
	local w = n * 1.5
	m.PrimaryPart = solid(m, cf, 0, 3.4, 0, w, 6.4, 1.6, c, M.Metal, "Lockers")
	trim(m, cf, 0, 0.1, 0.05, w - 0.1, 0.2, 1.5, DARK, M.Metal, "Plinth")
	local slope = deco(
		m,
		Vector3.new(w, 0.1, 1.7),
		at(cf, 0, 6.85, 0) * CFrame.Angles(math.rad(-16), 0, 0),
		dark(c, 0.15),
		M.Metal,
		{
			Name = "LockerTop",
		}
	)
	slope.CastShadow = false
	for i = 1, n do
		local x = -w / 2 + (i - 0.5) * 1.5
		trim(m, cf, x, 3.4, -0.81, 1.38, 6.2, 0.03, pale(c, 0.08), M.Metal, "LockerDoor")
		for k = 0, 1 do
			trim(m, cf, x, 5.6 - k * 0.24, -0.83, 0.8, 0.07, 0.02, dark(c, 0.45), M.Metal, "Vent")
		end
		trim(m, cf, x + 0.45, 3.4, -0.85, 0.12, 0.5, 0.06, GALV, M.Metal, "Handle")
	end
	return m
end

-- A walk-through metal detector (the intake's): two posts and a head, a lamp on each post.
function PrisonLooks.detector(parent: Instance, cf: CFrame): Model
	local m = piece("Detector", parent)
	for _, s in { -1, 1 } do
		local p = solid(m, cf, s * 1.7, 3.6, 0, 0.5, 7.2, 1.8, Color3.fromRGB(206, 208, 206), SMOOTH, "DetectorPost")
		if s == -1 then
			m.PrimaryPart = p
		end
		trim(m, cf, s * 1.7, 0.1, 0, 0.8, 0.2, 2.2, DARK, M.Metal, "Foot")
		lit(m, at(cf, s * 1.7, 6.2, -0.91), 0.2, 0.9, 0.03, GREEN, "Led")
	end
	trim(m, cf, 0, 7.45, 0, 3.9, 0.5, 1.8, Color3.fromRGB(206, 208, 206), SMOOTH, "DetectorHead")
	trim(m, cf, 0, 7.45, -0.92, 1.4, 0.26, 0.03, INK, SMOOTH, "Panel")
	lit(m, at(cf, 0.4, 7.45, -0.94), 0.14, 0.14, 0.02, GREEN, "Led")
	lit(m, at(cf, -0.4, 7.45, -0.94), 0.14, 0.14, 0.02, AMBER, "Led")
	return m
end

-- The yard --------------------------------------------------------------------------------------------------

-- A basketball hoop on `cf` (the ground under its post, the court at -Z): a post on a padded
-- base, an arm out, the backboard with its square, the rim (a ring) and a chain net.
function PrisonLooks.hoop(parent: Instance, cf: CFrame): Model
	local m = piece("Hoop", parent)
	m.PrimaryPart = post(m, at(cf, 0, 5.5, 0), 0.6, 11, DARK, M.Metal, "HoopPost")
	trim(m, cf, 0, 1.6, 0, 1.3, 3.2, 1.3, Color3.fromRGB(46, 70, 110), M.Fabric, "PostPad")
	trim(m, cf, 0, 0.15, 0, 2, 0.3, 2, CONCRETE, M.Concrete, "Footing")
	pipe(
		m,
		(cf * CFrame.new(0, 10.6, 0)).Position,
		(cf * CFrame.new(0, 11.6, -2.6)).Position,
		0.4,
		DARK,
		M.Metal,
		"HoopArm"
	)
	pipe(
		m,
		(cf * CFrame.new(0, 8.6, 0)).Position,
		(cf * CFrame.new(0, 10.4, -2.5)).Position,
		0.2,
		DARK,
		M.Metal,
		"HoopStay"
	)
	slim(m, cf, 0, 11.6, -2.8, 6, 3.6, 0.2, Color3.fromRGB(226, 226, 220), SMOOTH, "Backboard")
	for _, e in { { 0, 12.6, 1.9, 0.1 }, { 0, 11.2, 1.9, 0.1 }, { -0.95, 11.9, 0.1, 1.5 }, { 0.95, 11.9, 0.1, 1.5 } } do
		trim(m, cf, e[1], e[2], -2.92, e[3], e[4], 0.03, ORANGE, SMOOTH, "Square")
	end
	trim(m, cf, 0, 9.85, -2.92, 6, 0.12, 0.05, ORANGE, SMOOTH, "BoardEdge")
	local rimAt = at(cf, 0, 10.6, -3.85)
	local tpl = ringOf()
	if tpl then
		local rim = tpl:Clone()
		rim.Name = "Rim"
		rim.Size = Vector3.new(0.12, 1.9, 1.9)
		rim.Color = ORANGE
		rim.CFrame = rimAt * CFrame.Angles(0, 0, math.rad(90))
		rim.Parent = m
	else
		rod(m, rimAt, 1.9, 0.08, "y", ORANGE, M.Metal, "Rim").Transparency = 0.5
	end
	trim(m, cf, 0, 10.55, -3.0, 0.5, 0.2, 0.3, ORANGE, M.Metal, "RimPlate")
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local topP = rimAt * CFrame.new(math.cos(a) * 0.9, 0, math.sin(a) * 0.9)
		local low = rimAt * CFrame.new(math.cos(a) * 0.55, -1.5, math.sin(a) * 0.55)
		pipe(m, topP.Position, low.Position, 0.05, WIRE, M.Metal, "Net")
	end
	return m
end

-- A weights bench with its rack and a loaded bar on it: a padded board on a frame, two
-- uprights with hooks, the bar and two plates an end.
function PrisonLooks.weightBench(parent: Instance, cf: CFrame): Model
	local m = piece("WeightBench", parent)
	m.PrimaryPart = solid(m, cf, 0, 1.75, 0.4, 1.3, 0.34, 4.6, RUBBER, M.Fabric, "WeightBench")
	trim(m, cf, 0, 1.5, 0.4, 1.0, 0.16, 4.4, DARK, M.Metal, "BenchFrame")
	for _, z in { -1.5, 2.3 } do
		trim(m, cf, 0, 0.75, z, 0.24, 1.5, 0.24, DARK, M.Metal, "BenchLeg")
		trim(m, cf, 0, 0.06, z, 1.9, 0.12, 0.3, DARK, M.Metal, "BenchFoot")
	end
	for _, s in { -1, 1 } do
		slim(m, cf, s * 1.6, 2.3, -1.9, 0.26, 4.6, 0.26, DARK, M.Metal, "Upright")
		trim(m, cf, s * 1.6, 0.06, -1.6, 0.3, 0.12, 2.0, DARK, M.Metal, "UprightFoot")
		trim(m, cf, s * 1.6, 4.2, -1.65, 0.2, 0.3, 0.5, DARK, M.Metal, "BarHook")
		for k, x in { 2.5, 2.75 } do
			rod(m, at(cf, s * x, 4.5, -1.6), if k == 1 then 1.7 else 1.3, 0.2, "x", INK, M.Metal, "Plate")
		end
		rod(m, at(cf, s * 2.95, 4.5, -1.6), 0.3, 0.16, "x", GALV, M.Metal, "Collar")
	end
	rod(m, at(cf, 0, 4.5, -1.6), 0.14, 6.6, "x", GALV, M.Metal, "Bar")
	return m
end

-- A rack of dumbbells, `w` long: two sloped rails on end frames, pairs along them.
function PrisonLooks.dumbbells(parent: Instance, cf: CFrame, w: number): Model
	local m = piece("DumbbellRack", parent)
	for _, s in { -1, 1 } do
		local leg = solid(m, cf, s * (w / 2 - 0.15), 1.4, 0, 0.3, 2.8, 1.8, DARK, M.Metal, "RackEnd")
		if s == -1 then
			m.PrimaryPart = leg
		end
	end
	for k, y in { 1.2, 2.5 } do
		trim(m, cf, 0, y, 0, w - 0.3, 0.14, 1.3, DARK, M.Metal, "RackShelf")
		local n = math.max(2, math.floor(w / 1.5))
		for i = 1, n do
			local x = -w / 2 + w * (i - 0.5) / n
			local d = if k == 1 then 0.8 else 0.6
			rod(m, at(cf, x, y + 0.1 + d / 2, 0), 0.14, 1.1, "z", GALV, M.Metal, "Grip")
			for _, z in { -0.5, 0.5 } do
				rod(m, at(cf, x, y + 0.1 + d / 2, z), d, 0.34, "z", INK, M.Metal, "Bell")
			end
		end
	end
	return m
end

-- A pull-up frame: two posts, a bar across, a lower dip bar each side.
function PrisonLooks.pullUp(parent: Instance, cf: CFrame): Model
	local m = piece("PullUpBars", parent)
	for _, s in { -1, 1 } do
		local p = post(m, at(cf, s * 2.6, 4.4, 0), 0.4, 8.8, GALV, M.Metal, "BarPost")
		if s == -1 then
			m.PrimaryPart = p
		end
		trim(m, cf, s * 2.6, 0.12, 0, 1.2, 0.24, 1.2, CONCRETE, M.Concrete, "Footing")
		rod(m, at(cf, s * 3.4, 4.0, 0), 0.16, 1.6, "x", GALV, M.Metal, "DipBar")
		rod(m, at(cf, s * 4.2, 2.0, 0), 0.3, 4.0, "y", GALV, M.Metal, "DipPost")
	end
	rod(m, at(cf, 0, 8.4, 0), 0.2, 5.2, "x", GALV, M.Metal, "PullBar")
	return m
end

-- A yard table bolted to its slab: a steel top, a bench either side on the same frame.
function PrisonLooks.yardTable(parent: Instance, cf: CFrame): Model
	local m = piece("YardTable", parent)
	m.PrimaryPart = solid(m, cf, 0, 2.7, 0, 6, 0.2, 2.6, STEEL, M.DiamondPlate, "YardTable")
	for _, s in { -1, 1 } do
		slim(m, cf, 0, 1.6, s * 2.4, 6, 0.18, 1.1, STEEL, M.DiamondPlate, "YardBench")
		for _, x in { -2.2, 2.2 } do
			trim(m, cf, x, 0.8, s * 2.4, 0.2, 1.6, 0.2, DARK, M.Metal, "BenchLeg")
			pipe(
				m,
				(cf * CFrame.new(x, 0.5, s * 2.3)).Position,
				(cf * CFrame.new(x, 2.5, s * 0.5)).Position,
				0.18,
				DARK,
				M.Metal,
				"TableStay"
			)
		end
	end
	for _, x in { -2.2, 2.2 } do
		trim(m, cf, x, 1.3, 0, 0.24, 2.6, 0.24, DARK, M.Metal, "TableLeg")
		trim(m, cf, x, 0.06, 0, 0.5, 0.12, 5.6, DARK, M.Metal, "TableFoot")
	end
	return m
end

-- A flood mast, `h` high, on `cf` (the ground under it), its heads facing `aim` (a flat world
-- direction): a tapered pole on a bolted footing, a crossarm and a bank of four heads, each a
-- lit lens (named "Glow") in a hooded housing with fins. No Light: whoever places it adds one,
-- to the lens this returns (its front is the way it shines).
function PrisonLooks.floodMast(parent: Instance, cf: CFrame, h: number, aim: Vector3): Part
	local pole = piece("FloodMast", parent)
	pole.PrimaryPart = post(pole, at(cf, 0, h * 0.3, 0), 0.9, h * 0.6, GALV, M.Metal, "MastPole")
	post(pole, at(cf, 0, h * 0.8, 0), 0.6, h * 0.4, GALV, M.Metal, "MastPole")
	rod(pole, at(cf, 0, h * 0.6, 0), 1.0, 0.3, "y", dark(GALV, 0.25), M.Metal, "MastCollar")
	rod(pole, at(cf, 0, 0.3, 0), 2.2, 0.6, "y", CONCRETE, M.Concrete, "Footing")
	rod(pole, at(cf, 0, 0.66, 0), 1.6, 0.12, "y", dark(GALV, 0.2), M.Metal, "Flange")
	for i = 0, 3 do
		local a = i * math.pi / 2 + math.pi / 4
		rod(pole, at(cf, math.cos(a) * 0.62, 0.78, math.sin(a) * 0.62), 0.16, 0.14, "y", INK, M.Metal, "Bolt")
	end
	trim(pole, cf, 0.52, 3.2, 0, 0.3, 1.4, 0.7, DARK, M.Metal, "MastBox")
	local topAt = cf.Position + Vector3.new(0, h, 0)
	local dir = Vector3.new(aim.X, 0, aim.Z).Unit
	local face = CFrame.lookAt(topAt, topAt + dir)
	local bank = piece("FloodBank", parent)
	bank.PrimaryPart = slim(bank, face, 0, 0.2, 0, 7, 0.36, 0.36, DARK, M.Metal, "Crossarm")
	trim(bank, face, 0, -0.5, 0.3, 0.3, 1.4, 0.3, DARK, M.Metal, "ArmStay")
	local tilt = CFrame.Angles(math.rad(-38), 0, 0)
	local lens: Part? = nil
	for i = 0, 3 do
		local x = -2.55 + i * 1.7
		local head = face * CFrame.new(x, 0.95, -0.2) * tilt
		trim(bank, head, 0, 0, 0.2, 1.5, 1.1, 0.7, DARK, M.Metal, "FloodHousing")
		local glow = lit(bank, at(head, 0, 0, -0.17), 1.3, 0.9, 0.06, FLOOD, "Glow")
		if i == 1 then
			lens = glow
		end
		trim(bank, head, 0, 0.6, -0.3, 1.6, 0.06, 0.6, DARK, M.Metal, "Visor")
		for k = -1, 1 do
			trim(bank, head, k * 0.4, 0, 0.6, 0.06, 0.9, 0.2, INK, M.Metal, "Fin")
		end
		trim(bank, head, 0, -0.68, 0.2, 0.2, 0.3, 0.2, DARK, M.Metal, "Yoke")
	end
	return lens :: Part
end

-- A dome camera under a ceiling or a soffit (`cf`: the ceiling over it): a plate and a dark
-- dome with a small red lamp. A look-alike: it watches nothing.
function PrisonLooks.dome(parent: Instance, cf: CFrame): Model
	local m = piece("DomeCamera", parent)
	m.PrimaryPart = trim(m, cf, 0, -0.06, 0, 1.1, 0.12, 1.1, Color3.fromRGB(214, 214, 208), SMOOTH, "DomePlate")
	local dome = deco(m, Vector3.new(0.9, 0.9, 0.9), at(cf, 0, -0.2, 0), INK, M.Glass, {
		Name = "Dome",
		Shape = Enum.PartType.Ball,
	})
	dome.Reflectance = 0.2
	lit(m, at(cf, 0.36, -0.14, 0.36), 0.08, 0.08, 0.08, RED, "Led")
	return m
end

-- A wall phone for the block (`cf`: the wall's face at its middle, the room at -Z): a steel
-- box, a handset on an armoured cord, a keypad of blank studs.
function PrisonLooks.phone(parent: Instance, cf: CFrame): Model
	local m = piece("WallPhone", parent)
	m.PrimaryPart = trim(m, cf, 0, 0, -0.15, 1.3, 2.0, 0.3, STEEL, M.Metal, "PhoneBox")
	trim(m, cf, -0.35, 0.1, -0.36, 0.34, 1.3, 0.2, INK, SMOOTH, "Handset")
	for i = 0, 2 do
		for j = 0, 3 do
			trim(m, cf, 0.1 + i * 0.22, 0.5 - j * 0.24, -0.31, 0.16, 0.16, 0.04, pale(STEEL, 0.4), M.Metal, "Key")
		end
	end
	pipe(
		m,
		(cf * CFrame.new(-0.35, -0.55, -0.36)).Position,
		(cf * CFrame.new(0, -1.5, -0.2)).Position,
		0.08,
		GALV,
		M.Metal,
		"Cord"
	)
	return m
end

-- Painted lines on a slab: a half court for the hoop at `cf` (the hoop's post, the court at
-- -Z), `w` wide and `d` deep, lines `y` up.
function PrisonLooks.court(parent: Instance, cf: CFrame, w: number, d: number, color: Color3?)
	local c = color or Color3.fromRGB(226, 224, 210)
	local m = piece("CourtLines", parent)
	local function line(x: number, z: number, sx: number, sz: number)
		local p = trim(m, cf, x, 0.02, z, sx, 0.04, sz, c, SMOOTH, "Line")
		if not m.PrimaryPart then
			m.PrimaryPart = p
		end
	end
	local z0 = -2
	line(0, z0, w, 0.3)
	line(0, z0 - d, w, 0.3)
	line(-w / 2, z0 - d / 2, 0.3, d)
	line(w / 2, z0 - d / 2, 0.3, d)
	-- (the key and the free-throw line)
	line(-3, z0 - 4.5, 0.3, 9)
	line(3, z0 - 4.5, 0.3, 9)
	line(0, z0 - 9, 6.3, 0.3)
	local tpl = ringOf()
	if tpl then
		local arc = tpl:Clone()
		arc.Name = "Line"
		arc.Size = Vector3.new(0.05, 6, 6)
		arc.Color = c
		arc.Material = SMOOTH
		arc.CFrame = at(cf, 0, 0.03, z0 - 9) * CFrame.Angles(0, 0, math.rad(90))
		arc.Parent = m
	end
end

return PrisonLooks
