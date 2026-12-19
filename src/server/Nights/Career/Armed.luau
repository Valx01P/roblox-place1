-- ModuleScript → Server.Nights.Career.Armed
-- The police's and the guards' guns, for Career/Cops and Career/Guards (their helper, not one of
-- Career/init's parts). Each one wears his own: the players' model of it (ServerStorage.CreatorStore
-- .Gear.Pistol / .Rifle, the ones server/Gun puts in your hand) when it's there, else one built of
-- dark parts. A little bigger than a player's (LENGTH): these blocky fists hid a smaller one.
--   Put away, it sits where `equip` says: the pistol in the holster at the right hip, the rifle
--   slung across the vest.
--   Drawn, it's up in front of his eyes in both hands, aimed: the right hand on the grip, the left
--   cupping the pistol's grip or under the rifle (as far along as these short arms reach). The
--   arms get there by client/Avatar's two-bone reach (the players' own gun hold), solved here once
--   per draw or new pitch, and stay there by Bystanders.hold (welds in place of the arm joints:
--   the walk and the run don't swing them). Nothing runs per frame.
--   Knocked down or dead, the arms go limp (Bystanders lets go before the ragdoll) and the gun
--   stays in the hand, or in the holster if it was away.
-- Its parts are massless and never collide, take a ray or a touch; nothing in a store model runs.
--
--   2026-12-14, the heavy weapons (Career/CopTiers' Super SWAT): "Minigun", "Flamethrower" and
--   "NapalmLauncher" too, the players' own (server/Gun.replica: the store's model, else Gun's
--   part-built one), carried low at the hip in both hands (HOLD), the launcher shouldered. And a
--   body that's been scaled up (Model:ScaleTo, Police's "Super" dress) wears its gun that much
--   bigger and holds it that much further out: every length here is × the body's scale.
--
--   2026-12-14, the Tesla gun (Career/Tesla, the elite's): "Tesla", built here of parts (`built`:
--   nobody else has one to copy): a short carbine with a copper coil for a barrel, three prongs
--   past it and a lit core between them (Core: client Career/Energy flares it as it charges).
--   Shouldered, as the rifle.
--
--   2026-12-14, the Prism unit's (Career/Prism), built here the same way: "Scatter" (the prism
--   laser: a long emitter with three lens rings and a cut crystal at its mouth), "Caster" (the
--   plasma caster: a short wide bore over a lit green chamber, at the hip) and "Lance" (the
--   electric lance: a long insulated shaft with a forked, lit head, at the hip, point forward).
--   Each has a Core part: what client Career/Energy flares.
--
--   2026-12-14, the Prism unit's rocket launcher (Career/Launchers): "Rocket", built here too: a
--   long tube on the shoulder, flared behind, a warhead's nose at its mouth and a sight box on its
--   left side whose lens is its Core (the red line client Career/Energy draws starts there).
--   And its plasma bomb launcher, "Bomb": a short fat bore at the hip, a caged green cell behind
--   it (its Core: what glows as it charges) and copper coils round the bore.
--
--   2026-12-14, the laser guns (Career/Lasers): "LaserMinigun", built here: four thin emitter rods
--   round a hub, each with a lit lens at its end, clamped twice along their length, a finned body
--   and a power cell where a minigun's drum would hang; at the hip, as the minigun. And
--   "LaserRifle" (the elite's): the rifle's shape, an emitter rod in two copper clamps for its
--   barrel with a lit lens at the mouth (its Core), a power cell for its magazine; shouldered.
--
--   2026-12-14, the low tiers' taser (Career/Taser, POLICE_TASERS): "Taser", built here: a stubby
--   yellow box of a pistol with two black bands round it, a black cartridge block at its mouth
--   with a lit strip between the two ports the wires leave by (its Core: what client Career/Taser
--   arcs and aims from) and a red lens under it. It is a second weapon: `equip` with `second`
--   puts it on him beside his gun (its model is named "Taser", not "Gun"), away at its own rest,
--   and `draw` says for how long it, not the gun, is the one in his hands. While it is, `aim` and
--   `muzzle` are the taser's, it stays up whatever `aim` is told (it's out because he means to
--   use it), and the gun is where it rests; the moment the time's up the taser is back at its
--   rest and everything is the gun's again. Nobody who was never given a second weapon is any
--   different for it.
--
--   Armed.equip(model, gun, rest, second?) -> boolean   gun "Pistol" | "Rifle" | "Minigun" |
--                                    "Flamethrower" | "NapalmLauncher" | "Tesla" | "Scatter" |
--                                    "Caster" | "Lance" | "Rocket" | "Bomb" | "LaserMinigun" |
--                                    "LaserRifle" | "Taser" | "Shotgun" (a homeowner's
--                                    pump shotgun, Career/HomeGuns: built here);
--                                    rest { part = "LowerTorso", at = CFrame }:
--                                    where its grip frame (barrel -Z, top +Y) sits when it's
--                                    away, in that body part's space (at the body's scale 1).
--                                    second: beside his gun, not in place of it (the taser)
--   Armed.draw(model, seconds?)     his second weapon is the one in his hands for `seconds` from
--                                    now (asked again for as long as it should stay out); nil or
--                                    0: back to his gun
--   Armed.aim(model, on, at?)       drawn and aimed (at: a point to pitch it at; else as it was),
--                                    or put away. Nothing while he's down: it stays as he fell
--   Armed.muzzle(model) -> Vector3?  where his round starts: the end of the barrel

local ServerStorage = game:GetService("ServerStorage")

local Server = script.Parent.Parent.Parent
local Bystanders = require(Server.Bystanders)
-- (COPS_OFF_WALLS, 2026-12-15, the owner: "i still see arms and guns going through walls": a gun
-- held in, not up, at a wall. The switch and the rule are Career/CopsWalls'.)
local Walls = require(script.Parent.CopsWalls)

local Armed = {}

-- Tunables ---------------------------------------------------------------------------------------------

-- studs, its longest side (a player's: 1.0, 3.2, 3.4, 3.2 and 3.1)
local LENGTH: { [string]: number } = {
	Pistol = 1.25,
	Rifle = 3.2,
	Minigun = 3.7,
	Flamethrower = 3.4,
	NapalmLauncher = 3.3,
	Tesla = 3.3,
	Scatter = 3.5,
	Caster = 3.0,
	Lance = 5.2,
	Rocket = 4.1,
	Bomb = 3.5,
	LaserMinigun = 3.7,
	LaserRifle = 3.2,
	Taser = 1.2,
	Shotgun = 3.3,
}
-- The ones only `built` makes (no store model, none of the players'): its own length, at k = 1.
local BUILT: { [string]: number } = {
	Tesla = 3.05,
	Scatter = 3.15,
	Caster = 2.5,
	Lance = 4.6,
	Rocket = 3.5,
	Bomb = 2.85,
	LaserMinigun = 3.05,
	LaserRifle = 3.2,
	Taser = 1.05,
	Shotgun = 3.3,
}
-- Where the right hand holds a store model: this share of its length in from its back end, this
-- far under the bore (a pistol's grip is at the back; a rifle's pistol grip a third along).
local GRIP_BACK: { [string]: number } = { Pistol = 0.2, Rifle = 0.34, NapalmLauncher = 0.3 }
local GRIP_UNDER_BORE: { [string]: number } = { Pistol = 0.33, Rifle = 0.25, NapalmLauncher = 0.3 }
-- Where the gun's grip frame is held, from the middle of his head along his aim (+X right, +Y up,
-- -Z ahead). Both arms reach for it; a hand that can't get all the way stops short, the gun with it.
local HOLD: { [string]: CFrame } = {
	Pistol = CFrame.new(0.1, -0.7, -1.75), -- arms out straight, both hands on it, under the eyes
	Rifle = CFrame.new(0.3, -0.95, -0.95), -- shouldered, low on the right, under the chin
	Minigun = CFrame.new(0.75, -2.15, -0.45), -- at the right hip, the left hand on its front grip
	Flamethrower = CFrame.new(0.7, -2.0, -0.5), -- at the hip, as the minigun
	NapalmLauncher = CFrame.new(0.32, -0.9, -0.8), -- shouldered, as the rifle
	Tesla = CFrame.new(0.3, -0.95, -0.95), -- shouldered, as the rifle
	Scatter = CFrame.new(0.3, -0.95, -0.95), -- shouldered, as the rifle
	Caster = CFrame.new(0.7, -2.0, -0.5), -- at the hip, as the flamethrower
	Lance = CFrame.new(0.75, -2.05, -0.2), -- at the hip, its head out in front
	Rocket = CFrame.new(0.42, -0.72, -0.7), -- on the right shoulder, the tube beside his head
	Bomb = CFrame.new(0.72, -2.0, -0.45), -- at the hip, as the caster
	LaserMinigun = CFrame.new(0.75, -2.15, -0.45), -- at the hip, as the minigun
	LaserRifle = CFrame.new(0.3, -0.95, -0.95), -- shouldered, as the rifle
	Taser = CFrame.new(0.1, -0.7, -1.75), -- arms out straight, both hands on it, as the pistol
	Shotgun = CFrame.new(0.3, -0.95, -0.95), -- shouldered, as the rifle
}
-- (The long ones: the left hand under them, along toward the muzzle. A pistol's is cupped.)
local LONG: { [string]: number } = {
	Rifle = 0.3,
	Minigun = 0.46,
	Flamethrower = 0.5,
	NapalmLauncher = 0.5,
	Tesla = 0.32,
	Scatter = 0.32,
	Caster = 0.5,
	Lance = 0.3,
	Rocket = 0.42,
	Bomb = 0.5,
	LaserMinigun = 0.46,
	LaserRifle = 0.3,
	Shotgun = 0.34, -- (the left hand on the pump)
}
-- The elbows go this way (aim space: +X right, +Y up): down and out, as client/Avatar's.
local POLE_RIGHT = Vector3.new(0.6, -1, 0)
local POLE_LEFT = Vector3.new(-0.3, -1, 0)
local PITCH = math.rad(35) -- the most he tips it up or down at what he's shooting
local PITCH_STEP = math.rad(4) -- (a new pitch closer than this to the last isn't worth new welds)
-- (COPS_OFF_WALLS: a gun held in, `solve`'s `low`.)
local LOW_PULL, LOW_PULL_LONG = 0.45, 0.8
local LOW_DOWN, LOW_UP = math.rad(60), math.rad(75)
-- The grip in the right hand: just in from the fingers' end (the hand's -Y), the slide along the
-- top of the fist (the hand's -Z), so it points wherever the forearm does (server/Gun's frame).
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0)

local BLACK = Color3.fromRGB(30, 30, 33)
local STEEL = Color3.fromRGB(52, 54, 58)
local DARK = Color3.fromRGB(40, 41, 45)
local COPPER = Color3.fromRGB(176, 104, 56)
local ARC = Color3.fromRGB(170, 225, 255) -- (the Tesla gun's lit parts: client Career/Energy's bolt colour)
local PRISM = Color3.fromRGB(255, 90, 215) -- (the prism laser's)
local PLASMA = Color3.fromRGB(110, 255, 150) -- (the plasma caster's)
local LASER = Color3.fromRGB(255, 60, 50) -- (a sight's red: the rocket launcher's)
local HEAT = Color3.fromRGB(255, 140, 50) -- (the laser guns' lit parts: client Career/Cops' bolt colour)
local OLIVE = Color3.fromRGB(64, 70, 52)
local YELLOW = Color3.fromRGB(238, 194, 32) -- (the taser's body: not a gun, and seen to be none)
local CERAMIC = Color3.fromRGB(206, 210, 222)
local WALNUT = Color3.fromRGB(96, 62, 38) -- (a shotgun's stock and pump)
local METAL = Enum.Material.Metal
local POLYMER = Enum.Material.SmoothPlastic
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- a cylinder's axis (local X) down the barrel

-- State ----------------------------------------------------------------------------------------------

type Frames = { [string]: { CFrame } } -- joint name → { f0, f1 } (Bystanders.rigFrames)

type Gun = {
	kind: string,
	scale: number, -- the body's (Model:GetScale): HOLD is × this
	model: Model, -- the gun
	handle: BasePart,
	offset: CFrame, -- the handle to the grip frame (the weld's C1)
	tip: Vector3, -- the muzzle, in the grip frame
	support: Vector3, -- where the left hand goes, in the grip frame
	weld: Weld,
	hand: BasePart,
	torso: BasePart, -- UpperTorso: the arms' and the aim's frame
	rest: BasePart,
	restAt: CFrame,
	grip: CFrame, -- the grip frame in the hand's space
	eye: Vector3, -- the middle of his head, in the torso's space
	frames: Frames,
	aimed: boolean,
	pitch: number,
	held: CFrame?, -- (aimed: the grip frame in the torso's space, as the arms hold it)
	low: boolean?, -- (COPS_OFF_WALLS: aimed, and held in: `solve`)
}

local guns: { [Model]: Gun } = setmetatable({}, { __mode = "k" }) :: any
-- A second weapon beside his gun (the taser: `equip`'s `second`), and os.clock() till when it's
-- the one in his hands (`draw`).
local sides: { [Model]: Gun } = setmetatable({}, { __mode = "k" }) :: any
local drawn: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Building -------------------------------------------------------------------------------------------

-- Nothing in a store model may run, talk or be clicked.
local function strip(m: Instance)
	for _, d in m:GetDescendants() do
		if
			d:IsA("LuaSourceContainer")
			or d:IsA("RemoteEvent")
			or d:IsA("RemoteFunction")
			or d:IsA("UnreliableRemoteEvent")
			or d:IsA("BindableEvent")
			or d:IsA("BindableFunction")
			or d:IsA("Sound")
			or d:IsA("LayerCollector")
			or d:IsA("ProximityPrompt")
			or d:IsA("ClickDetector")
			or d:IsA("Light")
		then
			d:Destroy()
		end
	end
end

-- The players' model (server/Gun's: a Model with PrimaryPart "Handle", the rest welded to it,
-- barrel along -Z, up +Y, a "Muzzle" part or attachment at the barrel's end), scaled to `length`,
-- its pivot moved to the grip. Returns the model, its handle and the muzzle in the grip frame.
local function fromStore(kind: string, length: number): (Model?, BasePart?, Vector3?)
	local store = ServerStorage:FindFirstChild("CreatorStore")
	local gear = store and store:FindFirstChild("Gear")
	local tpl = gear and gear:FindFirstChild(kind)
	if not tpl or not tpl:IsA("Model") then
		return nil, nil, nil
	end
	local m = tpl:Clone()
	strip(m)
	local handle = m.PrimaryPart or m:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		m:Destroy()
		return nil, nil, nil
	end
	local _, size = m:GetBoundingBox()
	local long = math.max(size.X, size.Y, size.Z)
	if long > 0.1 then
		pcall(function()
			m:ScaleTo(m:GetScale() * length / long)
		end)
	end
	local pivot = m:GetPivot()
	local muzzle = m:FindFirstChild("Muzzle", true)
	local holder = muzzle and muzzle.Parent
	local tip: Vector3
	if muzzle and muzzle:IsA("BasePart") then
		tip = pivot:PointToObjectSpace(muzzle.Position)
	elseif muzzle and muzzle:IsA("Attachment") and holder and holder:IsA("BasePart") then
		tip = pivot:PointToObjectSpace(holder.CFrame:PointToWorldSpace(muzzle.Position))
	else
		-- (None marked: the front of the bounding box, at the bore's height.)
		local box, extent = m:GetBoundingBox()
		tip = pivot:PointToObjectSpace((box * CFrame.new(0, extent.Y / 4, -extent.Z / 2)).Position)
	end
	-- Its back end, along the barrel (the farthest +Z of any corner, in the pivot's frame).
	local back = -math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local h = d.Size / 2
			for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1) } do
				for _, sign in { 1, -1 } do
					local z = pivot:PointToObjectSpace(d.CFrame:PointToWorldSpace(h * c * sign)).Z
					back = math.max(back, z)
				end
			end
		end
	end
	-- The grip, where the right hand goes: the model's pivot moved there (the players' rifle is
	-- pivoted near its butt; their pistol already at its grip).
	local big = length / (LENGTH[kind] or length) -- (a scaled-up body's: under the bore by that much more)
	local grip = Vector3.new(0, tip.Y - (GRIP_UNDER_BORE[kind] or 0.33) * big, back - (GRIP_BACK[kind] or 0.2) * length)
	if m.PrimaryPart == handle then
		handle.PivotOffset = handle.PivotOffset * CFrame.new(grip)
	else
		m.WorldPivot = pivot * CFrame.new(grip)
	end
	return m, handle, tip - grip
end

-- One of parts in server/Gun's shapes (a plain black 9mm; a plain rifle with a stock, a curved
-- magazine and a handguard), `k` times their size, the grip frame at the origin.
local function built(kind: string, k: number): (Model, BasePart, Vector3)
	local m = Instance.new("Model")
	local handle: BasePart? = nil
	local function part(
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * k
		p.Shape = shape or Enum.PartType.Block
		p.Color = color
		p.Material = material
		p.CFrame = CFrame.new(at.Position * k) * at.Rotation
		if handle then
			local w = Instance.new("Weld")
			w.Part0 = handle
			w.Part1 = p
			w.C0 = handle.CFrame:ToObjectSpace(p.CFrame)
			w.Parent = p
		else
			handle = p
		end
		p.Parent = m
		return p
	end
	local tip: Vector3
	if kind == "Tesla" then
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part("Receiver", Vector3.new(0.2, 0.3, 0.95), CFrame.new(0, 0.2, -0.2), STEEL, METAL)
		part("Cell", Vector3.new(0.17, 0.32, 0.36), CFrame.new(0, -0.1, -0.46), DARK, METAL)
		part("CellGlow", Vector3.new(0.18, 0.05, 0.24), CFrame.new(0, -0.1, -0.46), ARC, Enum.Material.Neon)
		part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
		part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
		part("Stock", Vector3.new(0.13, 0.28, 0.72), CFrame.new(0, 0.14, 0.62), BLACK, POLYMER)
		part("ButtPad", Vector3.new(0.14, 0.36, 0.06), CFrame.new(0, 0.12, 1.02), DARK, Enum.Material.Rubber)
		-- (The coil: a copper core in four dark rings, then the prongs and the lit core between them.)
		part(
			"Coil",
			Vector3.new(0.78, 0.22, 0.22),
			CFrame.new(0, 0.22, -1.06) * ALONG,
			COPPER,
			METAL,
			Enum.PartType.Cylinder
		)
		for i = 0, 3 do
			part(
				"Ring",
				Vector3.new(0.05, 0.31, 0.31),
				CFrame.new(0, 0.22, -0.78 - i * 0.19) * ALONG,
				DARK,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		for i = 0, 2 do
			local a = math.rad(90 + i * 120)
			part(
				"Prong",
				Vector3.new(0.6, 0.045, 0.045),
				CFrame.new(math.cos(a) * 0.12, 0.22 + math.sin(a) * 0.12, -1.74) * ALONG,
				STEEL,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		local core = part(
			"Core",
			Vector3.new(0.17, 0.17, 0.17),
			CFrame.new(0, 0.22, -1.6),
			ARC,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local glow = Instance.new("PointLight")
		glow.Color = ARC
		glow.Brightness = 0.8
		glow.Range = 5
		glow.Shadows = false
		glow.Parent = core
		tip = Vector3.new(0, 0.22, -2.0) * k
	elseif kind == "Scatter" or kind == "Caster" or kind == "Lance" then
		-- (The Prism unit's three. A shared grip and body, then each one's own front end.)
		local lit = if kind == "Scatter" then PRISM elseif kind == "Caster" then PLASMA else ARC
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		local core: Part
		if kind == "Scatter" then
			part("Receiver", Vector3.new(0.19, 0.3, 1.0), CFrame.new(0, 0.2, -0.22), CERAMIC, POLYMER)
			part("Stock", Vector3.new(0.13, 0.28, 0.72), CFrame.new(0, 0.14, 0.62), BLACK, POLYMER)
			part("ButtPad", Vector3.new(0.14, 0.36, 0.06), CFrame.new(0, 0.12, 1.02), DARK, Enum.Material.Rubber)
			part(
				"Tube",
				Vector3.new(1.1, 0.15, 0.15),
				CFrame.new(0, 0.22, -1.25) * ALONG,
				STEEL,
				METAL,
				Enum.PartType.Cylinder
			)
			for i = 0, 2 do
				part(
					"Lens",
					Vector3.new(0.05, 0.3 - i * 0.03, 0.3 - i * 0.03),
					CFrame.new(0, 0.22, -0.95 - i * 0.32) * ALONG,
					lit,
					Enum.Material.Glass,
					Enum.PartType.Cylinder
				)
			end
			core = part(
				"Core",
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.new(0, 0.22, -1.95) * CFrame.Angles(math.rad(45), 0, math.rad(45)),
				lit,
				Enum.Material.Neon
			)
			tip = Vector3.new(0, 0.22, -2.1) * k
		elseif kind == "Caster" then
			part("Receiver", Vector3.new(0.26, 0.34, 0.9), CFrame.new(0, 0.2, -0.2), CERAMIC, POLYMER)
			part("Stock", Vector3.new(0.13, 0.26, 0.5), CFrame.new(0, 0.14, 0.5), BLACK, POLYMER)
			core = part(
				"Core",
				Vector3.new(0.5, 0.36, 0.36),
				CFrame.new(0, 0.2, -0.85) * ALONG,
				lit,
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
			for i = 0, 1 do
				part(
					"Band",
					Vector3.new(0.07, 0.42, 0.42),
					CFrame.new(0, 0.2, -0.66 - i * 0.38) * ALONG,
					DARK,
					METAL,
					Enum.PartType.Cylinder
				)
			end
			part(
				"Bore",
				Vector3.new(0.5, 0.44, 0.44),
				CFrame.new(0, 0.2, -1.4) * ALONG,
				STEEL,
				METAL,
				Enum.PartType.Cylinder
			)
			part("ForeGrip", Vector3.new(0.12, 0.34, 0.14), CFrame.new(0, -0.14, -0.95), BLACK, POLYMER)
			tip = Vector3.new(0, 0.2, -1.68) * k
		else
			part(
				"Shaft",
				Vector3.new(3.4, 0.1, 0.1),
				CFrame.new(0, 0.12, -1.3) * ALONG,
				DARK,
				METAL,
				Enum.PartType.Cylinder
			)
			part(
				"Sleeve",
				Vector3.new(1.0, 0.16, 0.16),
				CFrame.new(0, 0.12, -0.1) * ALONG,
				BLACK,
				Enum.Material.Rubber,
				Enum.PartType.Cylinder
			)
			part("Cell", Vector3.new(0.2, 0.24, 0.5), CFrame.new(0, 0.12, 0.62), CERAMIC, POLYMER)
			part(
				"Collar",
				Vector3.new(0.14, 0.26, 0.26),
				CFrame.new(0, 0.12, -2.95) * ALONG,
				COPPER,
				METAL,
				Enum.PartType.Cylinder
			)
			for _, x in { -0.1, 0.1 } do
				part(
					"Tine",
					Vector3.new(0.7, 0.045, 0.045),
					CFrame.new(x, 0.12, -3.35) * ALONG,
					STEEL,
					METAL,
					Enum.PartType.Cylinder
				)
			end
			core = part(
				"Core",
				Vector3.new(0.2, 0.2, 0.2),
				CFrame.new(0, 0.12, -3.25),
				lit,
				Enum.Material.Neon,
				Enum.PartType.Ball
			)
			tip = Vector3.new(0, 0.12, -3.7) * k
		end
		local glow = Instance.new("PointLight")
		glow.Color = lit
		glow.Brightness = 0.9
		glow.Range = 6
		glow.Shadows = false
		glow.Parent = core
	elseif kind == "Rocket" then
		-- (The rocket launcher: the tube over the grip, its back end past his shoulder.)
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part(
			"RocketTube",
			Vector3.new(3.0, 0.42, 0.42),
			CFrame.new(0, 0.36, -0.4) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		for _, z in { -1.55, -0.2, 0.75 } do
			part(
				"Band",
				Vector3.new(0.12, 0.47, 0.47),
				CFrame.new(0, 0.36, z) * ALONG,
				CERAMIC,
				POLYMER,
				Enum.PartType.Cylinder
			)
		end
		part(
			"Mouth",
			Vector3.new(0.16, 0.54, 0.54),
			CFrame.new(0, 0.36, -1.9) * ALONG,
			STEEL,
			METAL,
			Enum.PartType.Cylinder
		)
		part(
			"Flare",
			Vector3.new(0.3, 0.6, 0.6),
			CFrame.new(0, 0.36, 1.22) * ALONG,
			STEEL,
			METAL,
			Enum.PartType.Cylinder
		)
		part("Nose", Vector3.new(0.36, 0.36, 0.36), CFrame.new(0, 0.36, -1.96), OLIVE, METAL, Enum.PartType.Ball)
		part("ForeGrip", Vector3.new(0.12, 0.36, 0.14), CFrame.new(0, -0.02, -0.95), BLACK, POLYMER)
		part("Pad", Vector3.new(0.3, 0.1, 0.5), CFrame.new(0, 0.12, 0.7), BLACK, Enum.Material.Rubber)
		part("Sight", Vector3.new(0.16, 0.22, 0.56), CFrame.new(-0.3, 0.52, -0.45), BLACK, POLYMER)
		local core = part(
			"Core",
			Vector3.new(0.13, 0.13, 0.13),
			CFrame.new(-0.3, 0.52, -0.76),
			LASER,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local glow = Instance.new("PointLight")
		glow.Color = LASER
		glow.Brightness = 0.6
		glow.Range = 4
		glow.Shadows = false
		glow.Parent = core
		tip = Vector3.new(0, 0.36, -2.15) * k
	elseif kind == "LaserMinigun" then
		-- (The laser minigun: the finned body over the grip, the cell under it, four rods out front.)
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part("Body", Vector3.new(0.36, 0.38, 1.0), CFrame.new(0, 0.24, 0.2), CERAMIC, POLYMER)
		for i = 0, 3 do
			part("Fin", Vector3.new(0.42, 0.14, 0.05), CFrame.new(0, 0.46, -0.1 + i * 0.2), DARK, METAL)
		end
		part(
			"Cell",
			Vector3.new(0.4, 0.46, 0.46),
			CFrame.new(0, -0.08, 0.5) * CFrame.Angles(0, 0, 0),
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part(
			"CellGlow",
			Vector3.new(0.42, 0.2, 0.2),
			CFrame.new(0, -0.08, 0.5),
			HEAT,
			Enum.Material.Neon,
			Enum.PartType.Cylinder
		)
		part(
			"Hub",
			Vector3.new(0.34, 0.5, 0.5),
			CFrame.new(0, 0.24, -0.46) * ALONG,
			STEEL,
			METAL,
			Enum.PartType.Cylinder
		)
		for i = 0, 3 do
			local a = math.rad(45 + i * 90)
			local x, y = math.cos(a) * 0.15, 0.24 + math.sin(a) * 0.15
			part(
				"Rod",
				Vector3.new(1.5, 0.075, 0.075),
				CFrame.new(x, y, -1.38) * ALONG,
				DARK,
				METAL,
				Enum.PartType.Cylinder
			)
			part(
				"Lens",
				Vector3.new(0.11, 0.11, 0.11),
				CFrame.new(x, y, -2.15),
				HEAT,
				Enum.Material.Neon,
				Enum.PartType.Ball
			)
		end
		for _, z in { -1.05, -1.75 } do
			part(
				"Clamp",
				Vector3.new(0.06, 0.46, 0.46),
				CFrame.new(0, 0.24, z) * ALONG,
				COPPER,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		part("Carry", Vector3.new(0.07, 0.07, 0.62), CFrame.new(0, 0.6, -0.5), BLACK, POLYMER)
		for _, z in { -0.76, -0.24 } do
			part("CarryPost", Vector3.new(0.06, 0.16, 0.06), CFrame.new(0, 0.52, z), BLACK, POLYMER)
		end
		part("ForeGrip", Vector3.new(0.12, 0.34, 0.14), CFrame.new(0, -0.12, -0.95), BLACK, POLYMER)
		local core = part(
			"Core",
			Vector3.new(0.16, 0.16, 0.16),
			CFrame.new(0, 0.24, -2.12),
			HEAT,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local glow = Instance.new("PointLight")
		glow.Color = HEAT
		glow.Brightness = 1
		glow.Range = 6
		glow.Shadows = false
		glow.Parent = core
		tip = Vector3.new(0, 0.24, -2.22) * k
	elseif kind == "LaserRifle" then
		-- (The laser auto rifle: the rifle's own lines, an emitter rod where its barrel was.)
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part("Receiver", Vector3.new(0.19, 0.3, 0.92), CFrame.new(0, 0.2, -0.23), CERAMIC, POLYMER)
		part("Rail", Vector3.new(0.1, 0.05, 0.8), CFrame.new(0, 0.375, -0.25), DARK, METAL)
		part("Shroud", Vector3.new(0.21, 0.22, 0.7), CFrame.new(0, 0.2, -1.03), BLACK, POLYMER)
		for i = 0, 2 do
			part("Vent", Vector3.new(0.22, 0.05, 0.1), CFrame.new(0, 0.24, -0.82 - i * 0.2), HEAT, Enum.Material.Neon)
		end
		part(
			"Rod",
			Vector3.new(0.74, 0.085, 0.085),
			CFrame.new(0, 0.22, -1.74) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		for _, z in { -1.5, -1.95 } do
			part(
				"Clamp",
				Vector3.new(0.06, 0.17, 0.17),
				CFrame.new(0, 0.22, z) * ALONG,
				COPPER,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		part("Cell", Vector3.new(0.15, 0.34, 0.3), CFrame.new(0, -0.1, -0.44), DARK, METAL)
		part("CellGlow", Vector3.new(0.16, 0.05, 0.2), CFrame.new(0, -0.1, -0.44), HEAT, Enum.Material.Neon)
		part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
		part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
		part("Stock", Vector3.new(0.13, 0.3, 0.78), CFrame.new(0, 0.14, 0.61), BLACK, POLYMER)
		part("ButtPad", Vector3.new(0.14, 0.38, 0.06), CFrame.new(0, 0.12, 1.03), DARK, Enum.Material.Rubber)
		local core = part(
			"Core",
			Vector3.new(0.14, 0.14, 0.14),
			CFrame.new(0, 0.22, -2.1),
			HEAT,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		local glow = Instance.new("PointLight")
		glow.Color = HEAT
		glow.Brightness = 0.8
		glow.Range = 5
		glow.Shadows = false
		glow.Parent = core
		tip = Vector3.new(0, 0.22, -2.17) * k
	elseif kind == "Bomb" then
		-- (The plasma bomb launcher: the cell in its cage over the grip, the fat bore out in front.)
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part("Receiver", Vector3.new(0.3, 0.3, 0.9), CFrame.new(0, 0.18, 0.2), CERAMIC, POLYMER)
		part("Stock", Vector3.new(0.14, 0.26, 0.4), CFrame.new(0, 0.14, 0.82), BLACK, POLYMER)
		local core = part(
			"Core",
			Vector3.new(0.56, 0.56, 0.56),
			CFrame.new(0, 0.3, -0.5),
			PLASMA,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		for _, z in { -0.72, -0.28 } do
			part(
				"Cage",
				Vector3.new(0.07, 0.68, 0.68),
				CFrame.new(0, 0.3, z) * ALONG,
				DARK,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		for _, x in { -0.31, 0.31 } do
			part("Rib", Vector3.new(0.05, 0.08, 0.5), CFrame.new(x, 0.3, -0.5), DARK, METAL)
		end
		part(
			"Bore",
			Vector3.new(0.95, 0.6, 0.6),
			CFrame.new(0, 0.3, -1.3) * ALONG,
			STEEL,
			METAL,
			Enum.PartType.Cylinder
		)
		for i = 0, 2 do
			part(
				"Coil",
				Vector3.new(0.08, 0.66, 0.66),
				CFrame.new(0, 0.3, -1.0 - i * 0.26) * ALONG,
				COPPER,
				METAL,
				Enum.PartType.Cylinder
			)
		end
		part(
			"Mouth",
			Vector3.new(0.12, 0.7, 0.7),
			CFrame.new(0, 0.3, -1.8) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part("ForeGrip", Vector3.new(0.12, 0.34, 0.14), CFrame.new(0, -0.12, -1.1), BLACK, POLYMER)
		local glow = Instance.new("PointLight")
		glow.Color = PLASMA
		glow.Brightness = 1.1
		glow.Range = 7
		glow.Shadows = false
		glow.Parent = core
		tip = Vector3.new(0, 0.3, -1.86) * k
	elseif kind == "Taser" then
		part(
			"Grip",
			Vector3.new(0.15, 0.46, 0.22),
			CFrame.new(0, -0.06, 0.07) * CFrame.Angles(math.rad(-14), 0, 0),
			BLACK,
			POLYMER
		)
		part("Cell", Vector3.new(0.17, 0.08, 0.26), CFrame.new(0, -0.31, 0.13), YELLOW, POLYMER)
		part("Body", Vector3.new(0.2, 0.27, 0.72), CFrame.new(0, 0.28, -0.23), YELLOW, POLYMER)
		for i = 0, 1 do
			part("Band", Vector3.new(0.21, 0.28, 0.07), CFrame.new(0, 0.28, -0.1 - i * 0.17), BLACK, POLYMER)
		end
		part("Cartridge", Vector3.new(0.22, 0.22, 0.18), CFrame.new(0, 0.29, -0.68), BLACK, POLYMER)
		for _, x in { -0.06, 0.06 } do
			part("Port", Vector3.new(0.05, 0.05, 0.02), CFrame.new(x, 0.31, -0.775), DARK, METAL)
		end
		-- (The lit strip between the ports: where its warning arc jumps and the wires leave from.)
		part("Core", Vector3.new(0.05, 0.03, 0.02), CFrame.new(0, 0.31, -0.775), ARC, Enum.Material.Neon)
		part("Lens", Vector3.new(0.05, 0.05, 0.04), CFrame.new(0, 0.21, -0.77), LASER, Enum.Material.Neon)
		part("Guard", Vector3.new(0.035, 0.03, 0.22), CFrame.new(0, 0.07, -0.16), BLACK, POLYMER)
		part("GuardFront", Vector3.new(0.035, 0.1, 0.03), CFrame.new(0, 0.1, -0.27), BLACK, POLYMER)
		part("Trigger", Vector3.new(0.03, 0.09, 0.035), CFrame.new(0, 0.11, -0.1), DARK, METAL)
		tip = Vector3.new(0, 0.31, -0.79) * k
	elseif kind == "Shotgun" then
		-- (A homeowner's pump shotgun, Career/HomeGuns: a walnut stock and pump, a long barrel over
		-- its magazine tube, a bead at the muzzle. The grip frame is at the stock's wrist.)
		part(
			"Wrist",
			Vector3.new(0.13, 0.3, 0.34),
			CFrame.new(0, -0.02, 0.1) * CFrame.Angles(math.rad(-24), 0, 0),
			WALNUT,
			Enum.Material.Wood
		)
		part("Receiver", Vector3.new(0.16, 0.26, 0.74), CFrame.new(0, 0.2, -0.3), STEEL, METAL)
		part("Port", Vector3.new(0.165, 0.09, 0.3), CFrame.new(0.004, 0.24, -0.3), DARK, METAL)
		part(
			"Stock",
			Vector3.new(0.13, 0.3, 0.72),
			CFrame.new(0, 0.04, 0.6) * CFrame.Angles(math.rad(-7), 0, 0),
			WALNUT,
			Enum.Material.Wood
		)
		part("ButtPad", Vector3.new(0.14, 0.4, 0.07), CFrame.new(0, 0.0, 0.98), BLACK, Enum.Material.Rubber)
		part(
			"Barrel",
			Vector3.new(1.62, 0.085, 0.085),
			CFrame.new(0, 0.27, -1.48) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part(
			"Magazine",
			Vector3.new(1.3, 0.09, 0.09),
			CFrame.new(0, 0.16, -1.32) * ALONG,
			STEEL,
			METAL,
			Enum.PartType.Cylinder
		)
		part(
			"MagazineCap",
			Vector3.new(0.06, 0.11, 0.11),
			CFrame.new(0, 0.16, -2.0) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part("Pump", Vector3.new(0.19, 0.17, 0.62), CFrame.new(0, 0.15, -1.2), WALNUT, Enum.Material.Wood)
		for i = 0, 3 do -- (the pump's grooves)
			part(
				"PumpGroove",
				Vector3.new(0.195, 0.1, 0.03),
				CFrame.new(0, 0.15, -0.98 - i * 0.14),
				DARK,
				Enum.Material.Wood
			)
		end
		part("BarrelBand", Vector3.new(0.11, 0.24, 0.05), CFrame.new(0, 0.215, -1.95), STEEL, METAL)
		part("Bead", Vector3.new(0.03, 0.05, 0.03), CFrame.new(0, 0.335, -2.24), CERAMIC, METAL)
		part("Guard", Vector3.new(0.035, 0.03, 0.24), CFrame.new(0, 0.03, -0.16), DARK, METAL)
		part("GuardFront", Vector3.new(0.035, 0.08, 0.03), CFrame.new(0, 0.06, -0.28), DARK, METAL)
		part("Trigger", Vector3.new(0.03, 0.09, 0.035), CFrame.new(0, 0.07, -0.12), DARK, METAL)
		tip = Vector3.new(0, 0.27, -2.29) * k
	elseif kind == "Rifle" then
		part(
			"Grip",
			Vector3.new(0.13, 0.44, 0.2),
			CFrame.new(0, -0.1, 0.08) * CFrame.Angles(math.rad(-18), 0, 0),
			BLACK,
			POLYMER
		)
		part("Receiver", Vector3.new(0.17, 0.28, 0.9), CFrame.new(0, 0.2, -0.23), STEEL, METAL)
		part("Rail", Vector3.new(0.1, 0.05, 0.8), CFrame.new(0, 0.365, -0.25), DARK, METAL)
		part("Handguard", Vector3.new(0.19, 0.2, 0.77), CFrame.new(0, 0.2, -1.065), BLACK, POLYMER)
		part(
			"Barrel",
			Vector3.new(0.72, 0.075, 0.075),
			CFrame.new(0, 0.22, -1.81) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part("FrontSight", Vector3.new(0.04, 0.17, 0.05), CFrame.new(0, 0.36, -1.5), DARK, METAL)
		part("RearSight", Vector3.new(0.07, 0.08, 0.1), CFrame.new(0, 0.43, 0.1), DARK, METAL)
		part(
			"Magazine",
			Vector3.new(0.11, 0.48, 0.2),
			CFrame.new(0, -0.14, -0.42) * CFrame.Angles(math.rad(14), 0, 0),
			DARK,
			METAL
		)
		part("Guard", Vector3.new(0.035, 0.03, 0.2), CFrame.new(0, 0.02, -0.14), BLACK, POLYMER)
		part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.08, -0.1), DARK, METAL)
		part("Stock", Vector3.new(0.13, 0.3, 0.78), CFrame.new(0, 0.14, 0.61), BLACK, POLYMER)
		part("ButtPad", Vector3.new(0.14, 0.38, 0.06), CFrame.new(0, 0.12, 1.03), DARK, Enum.Material.Rubber)
		tip = Vector3.new(0, 0.22, -2.19) * k
	else
		part(
			"Grip",
			Vector3.new(0.13, 0.46, 0.2),
			CFrame.new(0, -0.06, 0.07) * CFrame.Angles(math.rad(-14), 0, 0),
			BLACK,
			POLYMER
		)
		part("Frame", Vector3.new(0.12, 0.1, 0.62), CFrame.new(0, 0.21, -0.22), BLACK, POLYMER)
		part("Slide", Vector3.new(0.135, 0.15, 0.86), CFrame.new(0, 0.33, -0.3), STEEL, METAL)
		part(
			"Bore",
			Vector3.new(0.06, 0.07, 0.07),
			CFrame.new(0, 0.34, -0.75) * ALONG,
			DARK,
			METAL,
			Enum.PartType.Cylinder
		)
		part("Guard", Vector3.new(0.035, 0.03, 0.22), CFrame.new(0, 0.07, -0.16), BLACK, POLYMER)
		part("GuardFront", Vector3.new(0.035, 0.12, 0.03), CFrame.new(0, 0.12, -0.27), BLACK, POLYMER)
		part("Trigger", Vector3.new(0.03, 0.1, 0.035), CFrame.new(0, 0.13, -0.1), DARK, METAL)
		part("RearSight", Vector3.new(0.1, 0.05, 0.05), CFrame.new(0, 0.425, 0.09), DARK, METAL)
		part("FrontSight", Vector3.new(0.03, 0.05, 0.04), CFrame.new(0, 0.425, -0.68), DARK, METAL)
		tip = Vector3.new(0, 0.34, -0.79) * k
	end
	m.WorldPivot = CFrame.identity
	return m, handle :: BasePart, tip
end

-- The players' own gun `kind` (server/Gun.replica: the heavy ones the store has no model of), made
-- `length` long. Gun's loaded here, on the first one asked for: nothing of it runs till then.
local GunMod: any = nil
local function replica(kind: string, length: number): (Model?, BasePart?, Vector3?)
	if GunMod == nil then
		local ok, g = pcall(require, Server.Gun)
		GunMod = if ok and typeof(g) == "table" then g else false
	end
	if not GunMod or typeof(GunMod.replica) ~= "function" then
		return nil, nil, nil
	end
	local ok, m, handle, tip = pcall(GunMod.replica, kind)
	if not ok or not m or not handle or not tip then
		return nil, nil, nil
	end
	strip(m)
	local _, size = m:GetBoundingBox()
	local long = math.max(size.X, size.Y, size.Z)
	local scale = if long > 0.1 then length / long else 1
	pcall(function()
		m:ScaleTo(m:GetScale() * scale)
	end)
	return m, handle, tip * scale
end

-- The arms --------------------------------------------------------------------------------------------
-- (client/Avatar's reach, in the upper torso's own space: Part1 = Part0 * f0 * T * f1⁻¹ at each joint.)

-- The smallest turn taking unit direction `u` onto unit direction `w`.
local function turn(u: Vector3, w: Vector3): CFrame
	local axis = u:Cross(w)
	local s = axis.Magnitude
	if s < 1e-6 then
		return CFrame.identity -- (already along it; an arm never needs the half turn)
	end
	return CFrame.fromAxisAngle(axis / s, math.atan2(s, u:Dot(w)))
end

-- The turn about unit `axis` that brings `from` onto `to`, both seen square to the axis.
local function twist(axis: Vector3, from: Vector3, to: Vector3): CFrame
	local f = from - axis * from:Dot(axis)
	local t = to - axis * to:Dot(axis)
	if f.Magnitude < 1e-4 or t.Magnitude < 1e-4 then
		return CFrame.identity
	end
	f, t = f.Unit, t.Unit
	return CFrame.fromAxisAngle(axis, math.atan2(f:Cross(t):Dot(axis), f:Dot(t)))
end

-- `side`'s arm ("Right"/"Left") bent so a CFrame target puts the hand exactly there (the wrist
-- turned to it) or a Vector3 puts the hand's middle on that point (the wrist straight), the elbow
-- toward `pole`. The three joints' Transforms go into `pose`; returns where the hand ends up (nil:
-- a joint missing).
local function reach(
	f: Frames,
	side: string,
	target: CFrame | Vector3,
	pole: Vector3,
	pose: { [string]: CFrame }
): CFrame?
	local sh, el, wr = f[side .. "Shoulder"], f[side .. "Elbow"], f[side .. "Wrist"]
	if not (sh and el and wr) then
		return nil
	end
	local s0, s1 = sh[1], sh[2]
	local e0, e1 = el[1], el[2]
	local w0, w1 = wr[1], wr[2]
	local S = s0.Position
	local upper = e0.Position - s1.Position -- shoulder pivot → elbow pivot (upper arm space)
	local fore = w0.Position - e1.Position -- elbow pivot → wrist pivot (forearm space)
	local a, b = upper.Magnitude, fore.Magnitude
	if a < 0.05 or b < 0.05 then
		return nil
	end
	local wrist
	if typeof(target) == "CFrame" then
		wrist = (target * w1).Position
	else
		local away = target - S
		wrist = target - (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * w1.Position.Magnitude
	end
	local down = Vector3.new(0, -1, 0)
	local to = wrist - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.002) -- (out of reach: arm straight at it)
	local dir = if to.Magnitude > 1e-3 then to.Unit else down
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local out = pole - dir * pole:Dot(dir)
	out = if out.Magnitude > 1e-3 then out.Unit else down
	local E = S + dir * (a * cosA) + out * (a * math.sqrt(1 - cosA * cosA))
	local W = S + dir * d
	-- Shoulder: the upper arm onto S → E, twisted so its X (the elbow's hinge) is square to the
	-- arm's plane and the forearm folds forward.
	local along = s0:VectorToObjectSpace(E - S).Unit
	local tS = turn(s1:VectorToObjectSpace(upper).Unit, along)
	local hinge = along:Cross(s0:VectorToObjectSpace(W - E))
	if hinge.Magnitude > 1e-3 then
		local x = tS:VectorToWorldSpace(s1:VectorToObjectSpace(Vector3.xAxis))
		tS = twist(along, x, hinge.Unit) * tS
	end
	-- Elbow: the forearm onto E → W.
	local elbow = s0 * tS * s1:Inverse() * e0
	local tE = turn(e1:VectorToObjectSpace(fore).Unit, elbow:VectorToObjectSpace(W - E).Unit)
	local wristBase = elbow * tE * e1:Inverse() * w0
	local tW = CFrame.identity
	if typeof(target) == "CFrame" then
		tW = wristBase:ToObjectSpace(target * w1).Rotation
	end
	pose[side .. "Shoulder"] = tS
	pose[side .. "Elbow"] = tE
	pose[side .. "Wrist"] = tW
	return wristBase * tW * w1:Inverse()
end

-- Both arms on the gun aimed at `pitch` (radians up): the joints' Transforms, and where the grip
-- frame ends up in the torso's space. Nil when a joint's missing.
-- (COPS_OFF_WALLS, `low`: held in. Its grip where the hold has it, drawn back to LOW_PULL of the
-- way out from him, and the barrel tipped about the grip: a long gun's up past his head, a
-- pistol's down past his belt. Nothing of it more than a stud and a half ahead of his middle.)
local function solve(g: Gun, pitch: number, low: boolean?): ({ [string]: CFrame }?, CFrame?)
	local aim = CFrame.new(g.eye) * CFrame.Angles(pitch, 0, 0)
	local hold = HOLD[g.kind] or HOLD.Pistol
	local gun = aim * (CFrame.new(hold.Position * g.scale) * hold.Rotation)
	if low then
		local at = hold.Position * g.scale
		local long = LONG[g.kind] ~= nil
		aim = CFrame.new(g.eye)
		gun = aim
			* CFrame.new(at.X, at.Y, at.Z * (if long then LOW_PULL_LONG else LOW_PULL))
			* CFrame.Angles(if long then LOW_UP else -LOW_DOWN, 0, 0)
			* hold.Rotation
	end
	local pose: { [string]: CFrame } = {}
	local right, up = aim.RightVector, aim.UpVector
	local hand = reach(g.frames, "Right", gun * g.grip:Inverse(), right * POLE_RIGHT.X + up * POLE_RIGHT.Y, pose)
	if not hand then
		return nil, nil
	end
	reach(g.frames, "Left", gun * g.support, right * POLE_LEFT.X + up * POLE_LEFT.Y, pose)
	return pose, hand * g.grip
end

local function pitchTo(g: Gun, at: Vector3): number
	local eye = g.torso.CFrame:PointToWorldSpace(g.eye)
	local off = at - eye
	local flat = Vector3.new(off.X, 0, off.Z).Magnitude
	return math.clamp(math.atan2(off.Y, math.max(flat, 0.5)), -PITCH, PITCH)
end

local function stow(g: Gun)
	g.weld.Part0 = g.rest
	g.weld.C0 = g.restAt
end

-- Which of his two is in play: the second while it's drawn (Armed.draw), else his gun. The other
-- one, if it was up, is put away first (not while he's down: as he fell, it stays).
local function current(model: Model): Gun?
	local g, s = guns[model], sides[model]
	if not s then
		return g
	end
	local out = (drawn[model] or 0) > os.clock()
	local other = if out then g else s
	if other and other.aimed and not Bystanders.isDown(model) then
		other.aimed = false
		other.held = nil
		Bystanders.hold(model, nil)
		stow(other)
	end
	return if out then s else g
end

-- The API ----------------------------------------------------------------------------------------------

function Armed.equip(model: Model, kind: string, rest: { part: string, at: CFrame }, second: boolean?): boolean
	local hand = model:FindFirstChild("RightHand")
	local torso = model:FindFirstChild("UpperTorso")
	local restPart = model:FindFirstChild(rest.part)
	if
		not (hand and hand:IsA("BasePart"))
		or not (torso and torso:IsA("BasePart"))
		or not (restPart and restPart:IsA("BasePart"))
	then
		return false
	end
	local worn = if second then sides else guns
	local old = worn[model]
	if old then
		old.model:Destroy()
		worn[model] = nil
	end
	-- (A scaled-up body, Police's "Super": its gun, and everything measured off it, that much bigger.)
	local k = model:GetScale()
	local length = (LENGTH[kind] or LENGTH.Pistol) * k
	local m, handle, tip = nil, nil, nil
	if BUILT[kind] then
		m, handle, tip = built(kind, length / BUILT[kind]) -- (the Tesla gun: there's no other)
	else
		m, handle, tip = fromStore(kind, length)
	end
	if not (m and handle and tip) and kind ~= "Pistol" and kind ~= "Rifle" then
		m, handle, tip = replica(kind, length) -- (the players' own part-built one: server/Gun)
	end
	if not (m and handle and tip) then
		local plain = if kind == "Pistol" then "Pistol" else "Rifle"
		m, handle, tip = built(plain, length / (if plain == "Rifle" then 3.25 else 1.0))
	end
	local gm, gh, gt = m :: Model, handle :: BasePart, tip :: Vector3
	rest = { part = rest.part, at = CFrame.new(rest.at.Position * k) * rest.at.Rotation }
	gm.Name = if second then kind else "Gun" -- ("Gun" is his gun's alone: what the clients look for)
	gm:SetAttribute("Gun", kind)
	for _, d in gm:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.Massless = true
			d.CastShadow = false
		end
	end
	gm:PivotTo(restPart.CFrame * rest.at)
	local offset = gh.CFrame:ToObjectSpace(gm:GetPivot())
	local w = Instance.new("Weld")
	w.Name = "GunWeld"
	w.Part0 = restPart
	w.Part1 = gh
	w.C0 = rest.at
	w.C1 = offset
	w.Parent = gh
	gm.Parent = model
	-- The arms' frames, and the head's middle (the neck at rest).
	local frames: Frames = {}
	for _, side in { "Right", "Left" } do
		for _, j in { "Shoulder", "Elbow", "Wrist" } do
			local f0, f1 = Bystanders.rigFrames(model, side .. j)
			if f0 and f1 then
				frames[side .. j] = { f0, f1 }
			end
		end
	end
	local n0, n1 = Bystanders.rigFrames(model, "Neck")
	local eye = if n0 and n1
		then (n0 * n1:Inverse()).Position
		else Vector3.new(0, (torso :: BasePart).Size.Y / 2 + 0.6, 0)
	local hs = (hand :: BasePart).Size
	local long = LONG[kind]
	local support = if long
		then Vector3.new(0, gt.Y - 0.28 * k, gt.Z * long) -- (under it, a third of the way out: short arms)
		else Vector3.new(-0.45, -0.3, 0.12) * k -- (the left fist beside and under the right, cupping it)
	local g: Gun = {
		kind = kind,
		scale = k,
		model = gm,
		handle = gh,
		offset = offset,
		tip = gt,
		support = support,
		weld = w,
		hand = hand :: BasePart,
		torso = torso :: BasePart,
		rest = restPart :: BasePart,
		restAt = rest.at,
		grip = CFrame.new(0, -hs.Y * 0.4, -hs.Z * 0.1) * GUN_FRAME,
		eye = eye,
		frames = frames,
		aimed = false,
		pitch = 0,
		held = nil,
	}
	worn[model] = g
	-- (COPS_OFF_WALLS: how far ahead of him it reaches, held up. Career/CopsWalls.)
	Walls.equip(model, length - (HOLD[kind] or HOLD.Pistol).Position.Z * k)
	return true
end

function Armed.draw(model: Model, seconds: number?)
	drawn[model] = if seconds and seconds > 0 and sides[model] then os.clock() + seconds else nil
end

-- (COPS_OFF_WALLS, `low`: up, and held in: Cops.arm, for someone he has no sight of. Held in as
-- well, whoever asks, while a wall is inside its length ahead of him: Career/CopsWalls.)
function Armed.aim(model: Model, on: boolean, at: Vector3?, low: boolean?)
	local g = current(model)
	if not g or not g.model.Parent or not model.Parent or Bystanders.isDown(model) then
		return -- (down or dead: as he fell, it stays)
	end
	if g == sides[model] then
		on = true -- (his second weapon, drawn: up for as long as it's out)
	end
	if not on then
		if g.aimed then
			g.aimed = false
			g.held = nil
			Bystanders.hold(model, nil)
			stow(g)
		end
		return
	end
	local pitch = if at then pitchTo(g, at) else g.pitch
	local tuck = Walls.ON and (low == true or not Walls.fits(model, g.low == true))
	if
		g.aimed
		and (g.low == true) == tuck
		and math.abs(pitch - g.pitch) < PITCH_STEP
		and (g.held == nil or Bystanders.holding(model))
	then
		return
	end
	local pose, held = solve(g, pitch, tuck)
	g.aimed = true
	g.low = tuck
	g.pitch = pitch
	g.held = if pose and Bystanders.hold(model, pose) then held else nil
	g.weld.Part0 = g.hand
	g.weld.C0 = g.grip
end

function Armed.muzzle(model: Model): Vector3?
	local g = current(model)
	if not g or not g.handle.Parent then
		return nil
	end
	local held = g.held
	if g.aimed and held and Bystanders.holding(model) then
		return g.torso.CFrame:PointToWorldSpace(held:PointToWorldSpace(g.tip)) -- (as the arms hold it)
	end
	return (g.handle.CFrame * g.offset):PointToWorldSpace(g.tip)
end

-- 2026-12-14 (Career/Arsenal: the players' own of the ones only `built` makes): the same model,
-- `length` studs long (its own length when none's given), in nobody's hands. Returns the model (its
-- pivot the grip frame: barrel -Z, top +Y), its grip (every other part welded to it) and the muzzle
-- in that frame; nil for a kind `built` doesn't make.
function Armed.model(kind: string, length: number?): (Model?, BasePart?, Vector3?)
	local own = BUILT[kind]
	if not own then
		return nil, nil, nil
	end
	return built(kind, (length or own) / own)
end

return Armed
