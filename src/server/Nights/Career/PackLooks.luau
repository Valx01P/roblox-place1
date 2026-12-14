-- ModuleScript → Server.Nights.Career.PackLooks
-- What the flying packs look like (docs/CAREER.md; server Career/Packs wears them, client
-- Career/Packs turns the rotors and lights the burners). Built here from plain shaped parts,
-- nothing uploaded: one Model a pack, every part welded to its invisible "Mount", which
-- Career/Packs welds to the wearer's torso (or anchors: the still copy the hotbar, the store and
-- a dropped one show).
--   The frame they're built in is the wearer's back: the origin on the back of the torso at its
--   middle, X to the wearer's right, Y up, +Z out behind them. `fit` is the body it's for: the
--   torso's size, how far the head stands over and behind that origin, and the size the pack
--   itself should be on it (`scale`: 1 on a block R15's torso, less on a slim avatar's), so the
--   straps meet the shoulders, the pack's no wider than the back it's on and a rotor's mast clears
--   the head on any avatar. The builders work in the pack's own units (a block R15's) and every
--   part comes out `scale` times that.
--   What the client looks for, by name (PackLooks.NAMES):
--     the rotor pack: the Motor6D Rotor on the hub (turned by its Transform), a Motor6D BladeFold
--       on every blade (its C0 holds the blade folded down round the mast; its Transform swings it
--       out level), Lamp (the status light), and the model's attributes Blades (how many), Fold
--       (degrees a blade's joint swings from folded to level) and Reach (a blade's, studs).
--     the jetpack: an Attachment Jet under each rocket's nozzle (its +Y the way the exhaust goes)
--       holding the ParticleEmitters Pilot (the small flame it flies on), Burn and Smoke (the
--       rockets lit) and the PointLight Glow, all off as built; the nozzles' Throat discs (lit
--       with them); Lamp.
--   The rotor's blades are solid, shaped and few, made to be watched going round (2026-12-14, the
--   owner: "dude i should be able to see the propeller blades spinning, i dont want to see a blur,
--   its funnier if they spin and its slow or something looking"): no blur disc, nothing that
--   fades. How fast they turn is shared Nights/Career's (PACKS.RotorPack.Turns).
-- PackLooks.build(id, fit?) -> Model, its Mount · PackLooks.fitOf(character) -> fit?, the torso.

local PackLooks = {}

export type Fit = {
	scale: number, -- the pack's size on this body (1: a block R15's torso)
	reach: number, -- studs: a rotor's radius (by how tall the body stands, not how wide)
	width: number, -- the torso's (X)
	height: number, -- (Y: an R15's upper torso)
	depth: number, -- (Z)
	headTop: number, -- studs the top of the head stands over the origin
	headBack: number, -- studs the back of the head stands out past the back (+Z; less than 0: it doesn't)
	waist: number, -- studs below the origin the hips are (where the belt goes)
}

PackLooks.NAMES = {
	Mount = "Mount",
	Rotor = "Rotor",
	Fold = "BladeFold",
	Lamp = "Lamp",
	Jet = "Jet",
	Pilot = "Pilot",
	Burn = "Burn",
	Smoke = "Smoke",
	Glow = "Glow",
	Throat = "Throat",
}
-- The rotor: how many blades, and the degrees one hangs down from level when it's folded (its
-- Motor6D's C0), at the most; the client's Transform takes it back out. (Not straight down: they
-- hang round the mast like a shut umbrella, one straight back and the others to the sides, and
-- less shut where they'd otherwise hang into the shell: FOLD_MIN at the least. What a pack was
-- built with is its model's "Fold" attribute.)
PackLooks.BLADES = 3
PackLooks.FOLD = 80
PackLooks.FOLD_MIN = 60

-- An R15 block rig's, for the still copy and any body that can't be measured.
local PLAIN: Fit =
	{ scale = 1, reach = 3.17, width = 2, height = 1.6, depth = 1, headTop = 2.1, headBack = 0.1, waist = 0.95 }
local HAT = 0.9 -- studs of hair or hat over the head a mast makes room for (a taller hat pokes through)

local SMOOTH = Enum.Material.SmoothPlastic
local METAL = Enum.Material.Metal
local FABRIC = Enum.Material.Fabric
local GLASS = Enum.Material.Glass
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball

local SHELL = Color3.fromRGB(214, 160, 30) -- signal yellow, a tool's
local SHELL_DARK = Color3.fromRGB(150, 108, 18)
local FRAME = Color3.fromRGB(38, 40, 44) -- black powder coat
local ALLOY = Color3.fromRGB(168, 172, 178)
local STEEL = Color3.fromRGB(118, 122, 128)
local RUBBER = Color3.fromRGB(24, 24, 26)
local STRAP = Color3.fromRGB(36, 38, 42)
local PAD = Color3.fromRGB(52, 54, 58)
local BLADE = Color3.fromRGB(204, 206, 200) -- pale grey: seen going round against a night sky
local EDGE = Color3.fromRGB(34, 36, 40) -- a blade's leading edge strip
local TIP = Color3.fromRGB(232, 98, 30)
local LAMP_OFF = Color3.fromRGB(96, 34, 28)
local RED = Color3.fromRGB(176, 40, 34)
local AMBER = Color3.fromRGB(222, 150, 40)

local ROCKET = Color3.fromRGB(190, 40, 32) -- a firework's red
local ROCKET_DARK = Color3.fromRGB(128, 26, 22)
local CREAM = Color3.fromRGB(236, 232, 218)
local SOOT = Color3.fromRGB(46, 44, 44)
local THROAT_OFF = Color3.fromRGB(70, 44, 36)
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds" -- (the engine's own)
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"

local UP = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder stood on end (its X along Y)

-- The builder ----------------------------------------------------------------------------------------

type Kit = {
	model: Model,
	mount: BasePart,
	s: number, -- the fit's scale: what a unit here comes out as, in studs
	fit: Fit, -- the body, in the pack's own units (its lengths over `s`)
	-- a part `name`, `size`, at `cf` in the back's frame (or in `on`'s own frame), welded to the
	-- Mount (or to `on`). `shape`: a Part's, or "Wedge": a WedgePart (thick at its +Z, flat under)
	part: (
		name: string,
		size: Vector3,
		cf: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: (Enum.PartType | string)?,
		on: BasePart?
	) -> BasePart,
}

local function kit(name: string, fit: Fit?): Kit
	local model = Instance.new("Model")
	model.Name = name
	local function raw(
		n: string,
		size: Vector3,
		color: Color3,
		material: Enum.Material,
		shape: (Enum.PartType | string)?
	): BasePart
		local p: BasePart
		if shape == "Wedge" then
			p = Instance.new("WedgePart")
		else
			local block = Instance.new("Part")
			if shape and typeof(shape) ~= "string" then
				block.Shape = shape
			end
			p = block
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
		return p
	end
	local mount = raw("Mount", Vector3.new(0.2, 0.2, 0.2), FRAME, SMOOTH)
	mount.Transparency = 1
	mount.CastShadow = false
	mount.Parent = model
	model.PrimaryPart = mount
	local real = fit or PLAIN
	local s = real.scale
	local k: Kit
	k = {
		model = model,
		mount = mount,
		s = s,
		fit = {
			scale = s,
			reach = real.reach / s,
			width = real.width / s,
			height = real.height / s,
			depth = real.depth / s,
			headTop = real.headTop / s,
			headBack = real.headBack / s,
			waist = real.waist / s,
		},
		part = function(n, size, at, color, material, shape, on)
			local holder = on or mount
			local cf = CFrame.new(at.Position * s) * at.Rotation
			local p = raw(n, size * s, color, material, shape)
			p.CFrame = holder.CFrame * cf
			local w = Instance.new("Weld")
			-- (AccessoryWeld: what Survivors.ripApart spares, so a pack comes off a body in one piece)
			w.Name = "AccessoryWeld"
			w.Part0 = holder
			w.Part1 = p
			w.C0 = cf
			w.Parent = p
			p.Parent = model
			return p
		end,
	}
	return k
end

-- A frame centred on `c` with its X along `d` (a cylinder's axis).
local function along(c: Vector3, d: Vector3): CFrame
	local x = d.Unit
	local ref = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.zAxis
	local z = x:Cross(ref).Unit
	return CFrame.fromMatrix(c, x, z:Cross(x), z)
end

-- A round tube from `a` to `b`.
local function tube(
	k: Kit,
	name: string,
	dia: number,
	a: Vector3,
	b: Vector3,
	color: Color3,
	material: Enum.Material
): BasePart
	return k.part(name, Vector3.new((b - a).Magnitude, dia, dia), along((a + b) / 2, b - a), color, material, CYL)
end

-- A cylinder stood on end, `h` tall, centred at `at`.
local function post(
	k: Kit,
	name: string,
	dia: number,
	h: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material,
	on: BasePart?
): BasePart
	return k.part(name, Vector3.new(h, dia, dia), CFrame.new(at) * UP, color, material, CYL, on)
end

local function ball(k: Kit, name: string, dia: number, at: Vector3, color: Color3, material: Enum.Material): BasePart
	return k.part(name, Vector3.new(dia, dia, dia), CFrame.new(at), color, material, BALL)
end

local function box(k: Kit, name: string, size: Vector3, at: Vector3, color: Color3, material: Enum.Material): BasePart
	return k.part(name, size, CFrame.new(at), color, material)
end

-- What holds it on: a pad against the back, a strap over each shoulder and down the chest, the
-- strap across the chest with its buckle, and the belt round the hips with its own. The same on
-- every pack.
local function harness(k: Kit)
	local f = k.fit
	local top = f.height / 2 -- the shoulders
	local front = -f.depth -- the chest
	local sx = math.min(0.44, f.width / 2 - 0.3)
	box(k, "BackPad", Vector3.new(f.width * 0.66, f.height + 0.25, 0.1), Vector3.new(0, -0.12, 0.05), PAD, FABRIC)
	for _, side in { -1, 1 } do
		local x = side * sx
		box(
			k,
			"StrapOver",
			Vector3.new(0.27, 0.05, f.depth + 0.12),
			Vector3.new(x, top + 0.03, -f.depth / 2 + 0.01),
			STRAP,
			FABRIC
		)
		box(
			k,
			"StrapChest",
			Vector3.new(0.27, top + 0.72, 0.05),
			Vector3.new(x, (top - 0.72) / 2 + 0.03, front - 0.03),
			STRAP,
			FABRIC
		)
		box(k, "StrapPad", Vector3.new(0.31, 0.5, 0.07), Vector3.new(x, top - 0.3, front - 0.04), PAD, FABRIC)
		box(
			k,
			"BeltSide",
			Vector3.new(0.05, 0.2, f.depth + 0.1),
			Vector3.new(side * (f.width / 2 + 0.03), -f.waist, -f.depth / 2),
			STRAP,
			FABRIC
		)
	end
	box(k, "StrapAcross", Vector3.new(sx * 2, 0.09, 0.04), Vector3.new(0, top - 0.55, front - 0.06), STRAP, FABRIC)
	box(k, "ChestBuckle", Vector3.new(0.16, 0.13, 0.05), Vector3.new(0, top - 0.55, front - 0.08), ALLOY, METAL)
	box(k, "BeltFront", Vector3.new(f.width + 0.1, 0.2, 0.05), Vector3.new(0, -f.waist, front - 0.03), STRAP, FABRIC)
	box(k, "BeltBuckle", Vector3.new(0.24, 0.17, 0.06), Vector3.new(0, -f.waist, front - 0.05), ALLOY, METAL)
	-- (the switch on the right strap, its guard and the button)
	box(k, "Switch", Vector3.new(0.17, 0.24, 0.08), Vector3.new(sx, top - 0.72, front - 0.09), FRAME, SMOOTH)
	ball(k, "SwitchKnob", 0.08, Vector3.new(sx, top - 0.68, front - 0.14), RED, SMOOTH)
end

-- The rotor pack -------------------------------------------------------------------------------------

-- A pack frame with a small motor in a yellow shell, a thin mast up behind the head and one rotor
-- on it: BLADES long pale blades, each a proper blade (a round leading edge, a section that thins
-- to the trailing edge, narrower and flatter toward its orange tip), turning slowly enough to
-- watch. Off, they hang folded down round the mast (FOLD).
local function rotorPack(fit: Fit?): (Model, BasePart)
	local k = kit("RotorPack", fit)
	local f = k.fit
	local s = k.s
	local N = PackLooks.NAMES
	local V = Vector3.new
	harness(k)

	-- The tube frame: two uprights, the bars across top and bottom, round corners, and the two
	-- feet it stands on when it's set down.
	local fx, fz = math.clamp(f.width / 2 - 0.2, 0.42, 0.7), 0.17
	local fTop, fBot = f.height / 2 - 0.06, -f.height / 2 - 0.3
	for _, side in { -1, 1 } do
		local x = side * fx
		tube(k, "Upright", 0.09, V(x, fBot, fz), V(x, fTop, fz), FRAME, METAL)
		ball(k, "Elbow", 0.1, V(x, fTop, fz), FRAME, METAL)
		ball(k, "Elbow", 0.1, V(x, fBot, fz), FRAME, METAL)
		tube(k, "Foot", 0.08, V(x, fBot, fz), V(x, fBot - 0.06, 0.9), FRAME, METAL)
		ball(k, "FootPad", 0.14, V(x, fBot - 0.06, 0.9), RUBBER, SMOOTH)
	end
	tube(k, "BarTop", 0.09, V(-fx, fTop, fz), V(fx, fTop, fz), FRAME, METAL)
	tube(k, "BarLow", 0.09, V(-fx, fBot, fz), V(fx, fBot, fz), FRAME, METAL)

	-- The shell: the tank and the battery in one rounded case (a box, a cylinder down each side and
	-- along the top and bottom, a ball at each corner: no hard edge anywhere on it). It sits low on
	-- the frame, its top under the shoulders.
	local sw, sh, sd = 1.02, 0.86, 0.5 -- the box's width and height, and the case's depth
	local sy, sz = math.min(-0.36, fTop - 0.5 - sh / 2 - sd / 2), 0.52 -- its middle
	box(k, "Shell", V(sw, sh, sd), V(0, sy, sz), SHELL, SMOOTH)
	for _, side in { -1, 1 } do
		post(k, "ShellSide", sd, sh, V(side * sw / 2, sy, sz), SHELL, SMOOTH)
		k.part("ShellEdge", V(sw, sd, sd), CFrame.new(0, sy + side * sh / 2, sz), SHELL, SMOOTH, CYL)
		for _, up in { -1, 1 } do
			ball(k, "ShellCorner", sd, V(side * sw / 2, sy + up * sh / 2, sz), SHELL, SMOOTH)
		end
		-- (a latch on each side, and the rubber bumper under each bottom corner)
		box(k, "Latch", V(0.03, 0.2, 0.12), V(side * (sw / 2 + sd / 2), sy + 0.12, sz), ALLOY, METAL)
		ball(k, "Bumper", 0.2, V(side * sw / 2, sy - sh / 2 - sd / 2 + 0.04, sz + 0.1), RUBBER, SMOOTH)
	end
	-- (the black band round its middle with the hazard marks on it, the vent in its back with four
	-- slats, the maker's plate, the filler cap, the fuel's sight glass, the status light)
	box(k, "Band", V(sw + sd + 0.012, 0.1, sd + 0.012), V(0, sy + 0.3, sz), FRAME, SMOOTH)
	for i = -2, 2 do
		k.part(
			"Hazard",
			V(0.06, 0.1, 0.012),
			CFrame.new(i * 0.2, sy + 0.3, sz + sd / 2 + 0.008) * CFrame.Angles(0, 0, math.rad(-35)),
			SHELL,
			SMOOTH
		)
	end
	box(k, "Vent", V(0.7, 0.42, 0.03), V(0, sy - 0.14, sz + sd / 2 + 0.005), SHELL_DARK, SMOOTH)
	for i = 0, 3 do
		box(k, "Slat", V(0.6, 0.035, 0.02), V(0, sy - 0.29 + i * 0.1, sz + sd / 2 + 0.02), FRAME, SMOOTH)
	end
	box(k, "Plate", V(0.26, 0.09, 0.015), V(-0.3, sy + 0.17, sz + sd / 2 + 0.003), ALLOY, METAL)
	post(k, "Filler", 0.17, 0.07, V(-0.36, sy + sh / 2 + sd / 2 - 0.02, sz), FRAME, SMOOTH)
	local sight = box(k, "Sight", V(0.012, 0.4, 0.07), V(-(sw / 2 + sd / 2), sy - 0.12, sz + 0.02), AMBER, GLASS)
	sight.Transparency = 0.25
	local lamp = ball(k, N.Lamp, 0.1, V(0.36, sy + 0.17, sz + sd / 2), LAMP_OFF, SMOOTH)
	lamp.CastShadow = false

	-- The motor on top of it: a finned barrel, its cap, the exhaust stub out to one side, the pull
	-- start's handle on the other, and the fuel line up from the shell.
	local mz = sz - 0.02
	local mBase = sy + sh / 2 + sd / 2 - 0.06 -- (sunk a little into the shell's top)
	post(k, "Motor", 0.44, 0.46, V(0, mBase + 0.23, mz), ALLOY, METAL)
	for i = 0, 3 do
		post(k, "Fin", 0.56, 0.028, V(0, mBase + 0.09 + i * 0.1, mz), STEEL, METAL)
	end
	post(k, "MotorCap", 0.34, 0.1, V(0, mBase + 0.51, mz), FRAME, METAL)
	tube(k, "Exhaust", 0.1, V(0.18, mBase + 0.2, mz + 0.1), V(0.46, mBase + 0.1, mz + 0.34), STEEL, METAL)
	tube(k, "ExhaustTip", 0.13, V(0.44, mBase + 0.107, mz + 0.323), V(0.5, mBase + 0.086, mz + 0.374), FRAME, METAL)
	tube(k, "PullCord", 0.035, V(-0.2, mBase + 0.22, mz + 0.08), V(-0.36, mBase + 0.2, mz + 0.2), FRAME, SMOOTH)
	ball(k, "PullGrip", 0.1, V(-0.38, mBase + 0.2, mz + 0.22), RED, SMOOTH)
	tube(k, "FuelLine", 0.04, V(-0.36, mBase + 0.02, mz), V(-0.3, mBase + 0.3, mz - 0.06), RUBBER, SMOOTH)
	tube(k, "FuelLine", 0.04, V(-0.3, mBase + 0.3, mz - 0.06), V(-0.2, mBase + 0.32, mz - 0.04), RUBBER, SMOOTH)
	-- (a red tag on a cord off the frame's corner: the pin somebody forgot to pull)
	tube(k, "TagCord", 0.02, V(fx, fTop, fz + 0.04), V(fx + 0.1, fTop - 0.2, fz + 0.1), FRAME, SMOOTH)
	k.part(
		"Tag",
		V(0.11, 0.34, 0.015),
		CFrame.new(fx + 0.12, fTop - 0.37, fz + 0.11) * CFrame.Angles(0, math.rad(25), math.rad(8)),
		RED,
		FABRIC
	)

	-- The rotor's size, and how it folds. A blade's as long as the body's tall (the fit's reach),
	-- whatever size the pack is. Folded they hang round the mast: one straight back, the others out
	-- to the sides and a little forward. As far shut as FOLD, less where a side blade would hang
	-- into the shell's shoulders; and the mast stands far enough back that they clear the head.
	local blades = PackLooks.BLADES
	local reach = math.max(f.reach, 1.6)
	local hinge = 0.16 -- from the mast's axis out to a blade's hinge
	local span = reach - hinge
	local mastLow = mBase + 0.52
	local hub = math.max(f.headTop + 0.5, mastLow + 1.2) -- the rotor's height
	local shellTop, shellOut = sy + sh / 2 + sd / 2 + 0.1, sw / 2 + sd / 2 + 0.1
	local side = math.sin(math.rad(60)) -- (a side blade's share of its reach that's sideways...)
	local ahead = math.cos(math.rad(60)) -- (...and forward)
	local fold = PackLooks.FOLD
	local function outAt(y: number, by: number): number -- how far out a blade folded `by` is, down at height y
		local a = math.rad(by)
		return hinge + math.min((hub - y) / math.sin(a), span) * math.cos(a)
	end
	while fold > PackLooks.FOLD_MIN do
		local endsAt = hub - span * math.sin(math.rad(fold))
		if endsAt > shellTop or outAt(shellTop, fold) * side > shellOut then
			break
		end
		fold -= 2
	end
	local shoulders = f.height / 2 + 0.1
	local mastZ = math.max(mz, f.headBack + 0.08 + outAt(shoulders, fold) * ahead)

	-- The mast: thin, up from the motor, leaning back clear of the head, braced to the frame's top
	-- corners; two collars on it, and the plate under the rotor that tilts it.
	local lean = V(0, hub - 0.2 - mastLow, mastZ - mz)
	local mastFoot, mastHead = V(0, mastLow, mz), V(0, mastLow, mz) + lean
	tube(k, "Mast", 0.1, mastFoot, mastHead, ALLOY, METAL)
	tube(k, "MastTop", 0.08, mastHead, V(0, hub + 0.02, mastZ), ALLOY, METAL)
	for _, at in { 0.25, 0.55 } do
		k.part("Collar", V(0.07, 0.17, 0.17), along(mastFoot + lean * at, lean), FRAME, METAL, CYL)
	end
	local brace = mastFoot + lean * 0.55
	for _, x in { -1, 1 } do
		tube(k, "Brace", 0.045, V(x * fx, fTop, fz), brace + V(x * 0.05, 0, 0), FRAME, METAL)
	end
	post(k, "Swash", 0.3, 0.045, V(0, hub - 0.24, mastZ), STEEL, METAL)

	-- The rotor. The hub turns on a Motor6D (the client's Transform); each blade hangs on a Motor6D
	-- of its own, folded down in its C0 till the client's Transform swings it out level.
	local pivot = k.part(N.Rotor, V(0.1, 0.1, 0.1), CFrame.new(0, hub, mastZ), FRAME, SMOOTH)
	pivot.Transparency = 1
	pivot.CastShadow = false
	local held = pivot:FindFirstChildOfClass("Weld")
	if held then
		held:Destroy() -- (its Motor6D holds it)
	end
	local spin = Instance.new("Motor6D")
	spin.Name = N.Rotor
	spin.Part0 = k.mount
	spin.Part1 = pivot
	spin.C0 = CFrame.new(V(0, hub, mastZ) * s)
	spin.Parent = pivot
	pivot.CFrame = k.mount.CFrame * spin.C0
	post(k, "Hub", 0.3, 0.14, V(0, 0, 0), FRAME, METAL, pivot)
	post(k, "HubPlate", 0.4, 0.035, V(0, -0.06, 0), STEEL, METAL, pivot)
	k.part("HubCap", V(0.2, 0.2, 0.2), CFrame.new(0, 0.09, 0), ALLOY, METAL, BALL, pivot)
	-- A blade, in its hinge's frame: X out along it, Y up, its leading edge to -Z (the way it
	-- turns). The cuff, a narrow neck, then SECTIONS lengths of blade, each a round leading edge
	-- and a wedge thinning to the trailing edge, narrower, thinner and flatter toward the tip (its
	-- twist); the last length and the rounded end are the orange tip.
	local SECTIONS = {
		-- { share of the blade's length, chord, thickness, pitch in degrees }
		{ 0.34, 0.44, 0.085, 10 },
		{ 0.3, 0.4, 0.075, 7 },
		{ 0.24, 0.34, 0.065, 4 },
		{ 0.12, 0.29, 0.055, 2 }, -- (the tip)
	}
	local wide = math.clamp(reach / PLAIN.reach, 0.85, 1.6) -- (a longer blade's a wider one)
	local cuff, neck = 0.2, 0.26
	local function blade(root: BasePart)
		k.part("Cuff", V(cuff, 0.09, 0.15), CFrame.new(cuff / 2, 0, 0), STEEL, METAL, nil, root)
		k.part("Neck", V(neck + 0.04, 0.05, 0.17 * wide), CFrame.new(cuff + neck / 2, 0, 0), EDGE, METAL, nil, root)
		local x = cuff + neck
		local len = span - x
		for i, sec in SECTIONS do
			local l, c, t, pitch = sec[1] * len, sec[2] * wide, sec[3], sec[4]
			local tipped = i == #SECTIONS
			local at = CFrame.new(x + l / 2, 0, 0) * CFrame.Angles(math.rad(pitch), 0, 0)
			-- (the round nose, then the wedge behind it: thick where it meets the nose, flat underneath)
			k.part(
				"BladeEdge",
				V(l, t, t),
				at * CFrame.new(0, 0, -c / 2 + t / 2),
				if tipped then TIP else EDGE,
				SMOOTH,
				CYL,
				root
			)
			k.part(
				"Blade",
				V(l, t, c - t / 2),
				at * CFrame.new(0, 0, t / 4) * CFrame.Angles(0, math.pi, 0),
				if tipped then TIP else BLADE,
				SMOOTH,
				"Wedge",
				root
			)
			if tipped then
				-- (the end, rounded off: a thin disc half out past it)
				k.part(
					"BladeEnd",
					V(t * 0.7, c * 0.92, c * 0.92),
					at * CFrame.new(l / 2, -t * 0.12, 0) * UP,
					TIP,
					SMOOTH,
					CYL,
					root
				)
			end
			x += l
		end
	end
	for i = 0, blades - 1 do
		-- (At rest: the first straight back, +Z, the rest evenly round from it.)
		local turn = CFrame.Angles(0, math.rad(-90 + i * 360 / blades), 0)
		local root = k.part("BladeRoot", V(0.11, 0.11, 0.11), turn * CFrame.new(hinge, 0, 0), STEEL, METAL, BALL, pivot)
		local rootWeld = root:FindFirstChildOfClass("Weld")
		if rootWeld then
			rootWeld:Destroy()
		end
		local joint = Instance.new("Motor6D")
		joint.Name = N.Fold
		joint.Part0 = pivot
		joint.Part1 = root
		joint.C0 = turn * CFrame.new(hinge * s, 0, 0) * CFrame.Angles(0, 0, -math.rad(fold))
		joint.Parent = root
		root.CFrame = pivot.CFrame * joint.C0
		-- (the yoke it hinges in, on the hub)
		k.part("Yoke", V(0.2, 0.06, 0.2), turn * CFrame.new(hinge - 0.06, 0, 0), STEEL, METAL, nil, pivot)
		blade(root)
	end
	k.model:SetAttribute("Blades", blades)
	k.model:SetAttribute("Reach", reach * s) -- (a blade's, from the mast's axis, studs)
	k.model:SetAttribute("Fold", fold) -- (how far a blade's joint swings from folded to level, degrees)
	return k.model, k.mount
end

-- The jetpack ----------------------------------------------------------------------------------------

-- What comes out of a nozzle, all off as built (client Career/Packs lights them): the small blue
-- flame it flies on, the long orange one and its smoke when the rockets are lit, the light they
-- throw. On the Attachment `at`, down its +Y. `s`: the pack's scale.
local function exhaust(at: Attachment, s: number)
	local N = PackLooks.NAMES
	local function emitter(name: string, texture: string): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Name = name
		e.Texture = texture
		e.Enabled = false
		e.EmissionDirection = Enum.NormalId.Top
		e.Rotation = NumberRange.new(0, 360)
		e.LightInfluence = 0
		e.Parent = at
		return e
	end
	local pilot = emitter(N.Pilot, FIRE_TEX)
	pilot.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(150, 200, 255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 190, 90)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 110, 40)),
	})
	pilot.LightEmission = 1
	pilot.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.34 * s),
		NumberSequenceKeypoint.new(1, 0.06 * s),
	})
	pilot.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	pilot.Lifetime = NumberRange.new(0.12, 0.2)
	pilot.Speed = NumberRange.new(6, 9)
	pilot.SpreadAngle = Vector2.new(6, 6)
	pilot.Rate = 46
	pilot.LockedToPart = true -- (a flame on its nozzle, however fast the nozzle's going)
	local burn = emitter(N.Burn, FIRE_TEX)
	burn.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 200)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 170, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 60, 24)),
	})
	burn.LightEmission = 0.9
	burn.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5 * s),
		NumberSequenceKeypoint.new(0.3, 1.25 * s),
		NumberSequenceKeypoint.new(1, 0.25 * s),
	})
	burn.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	burn.Lifetime = NumberRange.new(0.28, 0.46)
	burn.Speed = NumberRange.new(15, 21)
	burn.SpreadAngle = Vector2.new(9, 9)
	burn.RotSpeed = NumberRange.new(-120, 120)
	burn.Rate = 95
	burn.LockedToPart = true -- (...and the long one: five to nine studs of it behind the nozzle at any speed)
	local smoke = emitter(N.Smoke, SMOKE_TEX)
	smoke.Color = ColorSequence.new(Color3.fromRGB(178, 174, 168), Color3.fromRGB(96, 94, 92))
	smoke.LightEmission = 0
	smoke.LightInfluence = 1
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7 * s),
		NumberSequenceKeypoint.new(1, 3.6 * s),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.6, 0.78),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(1, 1.7)
	smoke.Speed = NumberRange.new(10, 16)
	smoke.Drag = 2.2
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.RotSpeed = NumberRange.new(-50, 50)
	smoke.Acceleration = Vector3.new(0, 2, 0)
	smoke.Rate = 70 -- (left behind where it was made: a trail, a puff every few studs at full speed)
	local glow = Instance.new("PointLight")
	glow.Name = N.Glow
	glow.Color = Color3.fromRGB(255, 168, 80)
	glow.Brightness = 2.4
	glow.Range = 18
	glow.Shadows = false
	glow.Enabled = false
	glow.Parent = at
end

-- Two fat red rockets side by side on a back plate, each a firework's shape (a domed top and a
-- pointed cream nose, a white band, two stub fins, a flared black nozzle under it), the bare
-- alloy fuel tank between them with its gauge and valve, and the pipes across. No arms: your
-- hands stay free.
local function jetPack(fit: Fit?): (Model, BasePart)
	local k = kit("Jetpack", fit)
	local f = k.fit
	local s = k.s
	local N = PackLooks.NAMES
	local V = Vector3.new
	harness(k)

	local rx = math.clamp(f.width / 2 - 0.5, 0.36, 0.52) -- a rocket's middle, out from the spine
	local dia = math.min(0.56, rx * 2 - 0.04) -- (the two never meet)
	local rz = 0.2 + dia / 2
	local top, bot = math.min(0.55, f.height / 2 - 0.2), -math.max(0.95, f.waist)
	local mid, tall = (top + bot) / 2, top - bot
	-- (the plate they're bolted to, its carry handle, the two brackets a side)
	box(k, "Plate", V(rx * 2 + dia * 0.7, tall * 0.86, 0.1), V(0, mid, 0.15), FRAME, METAL)
	tube(k, "Handle", 0.07, V(-rx * 0.6, top + 0.1, 0.24), V(rx * 0.6, top + 0.1, 0.24), FRAME, METAL)
	for _, side in { -1, 1 } do
		local x = side * rx
		tube(
			k,
			"HandleLeg",
			0.07,
			V(side * rx * 0.6, top + 0.1, 0.24),
			V(side * rx * 0.6, top - 0.1, 0.2),
			FRAME,
			METAL
		)
		for _, y in { top - 0.25, bot + 0.3 } do
			box(k, "Bracket", V(dia + 0.06, 0.09, 0.16), V(x, y, 0.22), STEEL, METAL)
		end
		-- The rocket: the body, the dome and the nose, the bands.
		post(k, "Rocket", dia, tall, V(x, mid, rz), ROCKET, SMOOTH)
		ball(k, "Dome", dia, V(x, top, rz), ROCKET, SMOOTH)
		post(k, "NoseBase", dia * 0.74, 0.16, V(x, top + dia * 0.3, rz), CREAM, SMOOTH)
		post(k, "NoseMid", dia * 0.5, 0.16, V(x, top + dia * 0.3 + 0.14, rz), CREAM, SMOOTH)
		ball(k, "NoseTip", dia * 0.36, V(x, top + dia * 0.3 + 0.24, rz), TIP, SMOOTH)
		post(k, "Band", dia + 0.02, 0.13, V(x, top - 0.28, rz), CREAM, SMOOTH)
		post(k, "BandLow", dia + 0.02, 0.07, V(x, bot + 0.2, rz), ROCKET_DARK, SMOOTH)
		post(k, "Skirt", dia + 0.03, 0.08, V(x, bot + 0.02, rz), FRAME, METAL)
		-- (a row of rivets down its back, the stencil plate)
		for i = 0, 3 do
			ball(k, "Rivet", 0.05, V(x, bot + 0.42 + i * (tall - 0.9) / 3, rz + dia / 2), ALLOY, METAL)
		end
		box(k, "Stencil", V(0.2, 0.1, 0.012), V(x, top - 0.52, rz + dia / 2 - 0.004), CREAM, SMOOTH)
		-- The two stub fins: one out to the side, one straight back, swept.
		k.part(
			"Fin",
			V(0.3, 0.44, 0.035),
			CFrame.new(x + side * (dia / 2 + 0.1), bot + 0.24, rz) * CFrame.Angles(0, 0, side * math.rad(-16)),
			CREAM,
			SMOOTH
		)
		k.part(
			"Fin",
			V(0.035, 0.44, 0.3),
			CFrame.new(x, bot + 0.24, rz + dia / 2 + 0.1) * CFrame.Angles(math.rad(16), 0, 0),
			CREAM,
			SMOOTH
		)
		-- The nozzle: a neck, and a bell that flares in three steps; the throat inside it.
		post(k, "Neck", dia * 0.46, 0.14, V(x, bot - 0.07, rz), STEEL, METAL)
		for i = 1, 3 do
			post(k, "Bell", dia * (0.46 + i * 0.13), 0.085, V(x, bot - 0.1 - i * 0.08, rz), SOOT, METAL)
		end
		local throat = post(k, N.Throat, dia * 0.6, 0.02, V(x, bot - 0.385, rz), THROAT_OFF, SMOOTH)
		throat.CastShadow = false
		local jet = Instance.new("Attachment")
		jet.Name = N.Jet
		-- (down, and a little out behind: its +Y is the way the exhaust goes)
		jet.CFrame = CFrame.new(V(x, bot - 0.4, rz) * s) * CFrame.Angles(math.rad(168), 0, 0)
		jet.Parent = k.mount
		exhaust(jet, s)
		-- (the feed pipe over from the tank)
		tube(
			k,
			"Feed",
			0.06,
			V(side * 0.1, top - 0.02, rz + 0.04),
			V(x - side * dia * 0.3, top + 0.02, rz),
			STEEL,
			METAL
		)
	end
	-- The tank between them: bare alloy, a ball at each end, the valve on top, the gauge and the
	-- status light on its back.
	local td = math.min(0.36, rx * 2 - dia + 0.2)
	local tz = rz + dia / 2 - td / 2 + 0.03
	local tTop, tBot = top - 0.22, bot + 0.38
	post(k, "Tank", td, tTop - tBot, V(0, (tTop + tBot) / 2, tz), ALLOY, METAL)
	ball(k, "TankTop", td, V(0, tTop, tz), ALLOY, METAL)
	ball(k, "TankEnd", td, V(0, tBot, tz), ALLOY, METAL)
	post(k, "Valve", 0.1, 0.12, V(0, tTop + td / 2 + 0.03, tz), STEEL, METAL)
	box(k, "ValveWheel", V(0.2, 0.03, 0.2), V(0, tTop + td / 2 + 0.1, tz), RED, SMOOTH)
	k.part(
		"Gauge",
		V(0.03, 0.2, 0.2),
		CFrame.new(0, (tTop + tBot) / 2 + 0.12, tz + td / 2) * CFrame.Angles(0, math.rad(90), 0),
		CREAM,
		SMOOTH,
		CYL
	)
	k.part(
		"Needle",
		V(0.02, 0.09, 0.012),
		CFrame.new(0.02, (tTop + tBot) / 2 + 0.14, tz + td / 2 + 0.018) * CFrame.Angles(0, 0, math.rad(-35)),
		RED,
		SMOOTH
	)
	box(k, "TankStrap", V(td + 0.03, 0.07, td + 0.03), V(0, (tTop + tBot) / 2 - 0.16, tz), FRAME, SMOOTH)
	local lamp = ball(k, N.Lamp, 0.1, V(0, (tTop + tBot) / 2 - 0.3, tz + td / 2), LAMP_OFF, SMOOTH)
	lamp.CastShadow = false
	return k.model, k.mount
end

local BUILDERS: { [string]: (fit: Fit?) -> (Model, BasePart) } = {
	RotorPack = rotorPack,
	Jetpack = jetPack,
}

-- Contract -------------------------------------------------------------------------------------------

-- The body `character` is, for a pack: its torso and what `fit` it wants. Nil with no torso.
function PackLooks.fitOf(character: Model): (Fit?, BasePart?)
	local torso = (character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")) :: BasePart?
	if not torso or not torso:IsA("BasePart") then
		return nil, nil
	end
	local r6 = torso.Name == "Torso"
	local size = torso.Size
	-- (an R6 torso is the whole trunk: the pack sits on its upper part)
	local height = math.clamp(if r6 then size.Y * 0.8 else size.Y, 0.7, 2.6)
	local fit: Fit = {
		-- (as wide and as tall as the back it's on, taken together: a slim avatar's is a small pack)
		scale = math.clamp((size.X / PLAIN.width + height / PLAIN.height) / 2, 0.55, 1.3),
		reach = PLAIN.reach,
		width = math.clamp(size.X, 0.7, 3),
		height = height,
		depth = math.clamp(size.Z, 0.5, 2),
		headTop = PLAIN.headTop,
		headBack = PLAIN.headBack,
		waist = if r6 then size.Y / 2 - 0.15 else size.Y / 2 + 0.15,
	}
	local head = character:FindFirstChild("Head") :: BasePart?
	if head and head:IsA("BasePart") then
		-- (an R6 head part is wider than the head looks, and an R15 one's a box round a mesh)
		local rel = torso.CFrame:ToObjectSpace(head.CFrame).Position
		local hs = Vector3.new(math.min(head.Size.X, 1.4), head.Size.Y, math.min(head.Size.Z, 1.4))
		local top = rel.Y + hs.Y / 2
		local back = rel.Z + hs.Z / 2 - size.Z / 2
		-- (Hair and a hat: room for HAT studs of them over the head, and whatever's behind it.)
		local crown = top
		for _, a in character:GetChildren() do
			local handle = a:IsA("Accessory") and a:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local at = torso.CFrame:ToObjectSpace(handle.CFrame).Position
				if at.Y > rel.Y then
					crown = math.max(crown, at.Y + handle.Size.Y / 2)
					back = math.max(back, math.min(at.Z + handle.Size.Z / 2 - size.Z / 2, back + 0.4))
				end
			end
		end
		fit.headTop = math.clamp(math.min(crown, top + HAT), 1, 5)
		fit.headBack = math.clamp(back, -0.5, 1.2)
		-- (a rotor as wide as the body's tall, near enough: head to heel off the humanoid's own numbers)
		local hum = character:FindFirstChildOfClass("Humanoid")
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hum and root and root:IsA("BasePart") and not r6 then
			local soles = torso.CFrame:ToObjectSpace(root.CFrame).Position.Y - root.Size.Y / 2 - hum.HipHeight
			fit.reach = math.clamp((top - soles) * 0.62, 2.4, 3.6)
		end
	end
	return fit, torso
end

-- Where a pack's Mount sits on `torso` (Career/Packs' weld): the back's frame.
function PackLooks.seat(torso: BasePart): CFrame
	local r6 = torso.Name == "Torso"
	return CFrame.new(0, if r6 then torso.Size.Y * 0.1 else 0, torso.Size.Z / 2)
end

-- Pack `id` (a Shared.Packs key), for a body of `fit` (none: a plain one), at the origin: the
-- Model (unparented) and its Mount. Nil for a pack there's no look for.
function PackLooks.build(id: string, fit: Fit?): (Model?, BasePart?)
	local fn = BUILDERS[id]
	if not fn then
		return nil, nil
	end
	return fn(fit)
end

return PackLooks
