-- ModuleScript → Server.Nights.Career.Orbit
-- The orbital strike (2026-12-15; the switch, the owner's words and every number: ORBITAL_STRIKE
-- and ORBIT in Shared.Nights.Career, the prices Shared.Economy's Orbit). The controller is one of
-- Config.Guns' rows (Shared's ORBIT_ROW, `Arsenal = "Orbit"`), so buying it, its beacons, the
-- save, a tester's kit and the hotbar are the game's own. What's here:
--   • The controller in the hand and its pictures (`shape`: parts, built here): a grip, a case
--     with a red button under a flipped-up guard, a telescopic aerial with a lit tip, a lamp, a
--     screen, a strap. One hand: no "AimGrip" / "AimSupport" marks, so client/Avatar holds it out
--     in the right hand alone. The button's travel is on the held one (attributes Rest / Press,
--     its weld's two ends): client Career/Orbit pushes it down at a press. (No thumb is built: a
--     player's hand is one textured mesh, and a part beside it in the body's plain colour read as
--     a white block on a tattooed arm, 2026-12-15.)
--   • The call (server/Gun.use's hand-off, Gun.arsenalFor.Orbit): Gun.use has checked the click
--     (the controller's theirs and in their hand, they're on their feet, the Cooldown's run) and
--     taken a beacon. Here: on a job, the brawl's own wait, and where it lands (Shared.orbitMark
--     from the click's own line: the server's say alone, no point is ever sent). Refused, the
--     beacon's given back and only the caller is told ("CareerOrbit", "refused", why).
--   • The strike: "CareerOrbit", "call", id, caller, mark, ground, when (server time) to
--     everyone: Delay seconds of it coming (client Career/Orbit). Then "hit", id, mark, ground,
--     and the blast: Career/Grenades.explode at the ground under the mark (people, creatures,
--     players, glass, safes, the police called, and whatever hears a blast: cars, pumps), and
--     again up where it struck when that's Tall over the ground; every car, police car, pump and
--     helicopter within CarReach of its line hurt (server/Gun.carHit); and the building torn
--     down, Career/Demolish.blast in DemolishWaves waves from where it struck to the ground,
--     DemolishGap apart (the work of it spread over that many frames). A job that ends first
--     calls it off ("off", id).
-- Nothing here runs with ORBITAL_STRIKE off (Shared.Orbit nil: Career's init doesn't list it).
-- Debug (Studio): night career orbit [state | give | strikes <n> | fire | at <x> <z> | aim | numbers]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)

local Orbit = {}

local O: any = Shared.Orbit -- (nil with ORBITAL_STRIKE off: nothing below is reached)
local ID: string = if O then O.Id else "OrbitalStrike"
local GUN_FRAME = CFrame.Angles(-math.pi / 2, 0, 0) -- (server/Gun's: the gun's frame in the hand)
local UP = CFrame.Angles(0, 0, math.rad(90)) -- (a cylinder runs along its X: stood up)
local ALONG = CFrame.Angles(0, math.rad(90), 0) -- (...and laid front to back)
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball

local CASE = Color3.fromRGB(58, 64, 58)
local PLATE = Color3.fromRGB(146, 150, 154)
local STEEL = Color3.fromRGB(96, 100, 106)
local DARK = Color3.fromRGB(30, 31, 34)
local RUBBER = Color3.fromRGB(24, 25, 27)
local YELLOW = Color3.fromRGB(214, 168, 30)
local RED = Color3.fromRGB(214, 34, 34)
local TIP_RED = Color3.fromRGB(255, 70, 56)
local GREEN = Color3.fromRGB(90, 255, 150)

local Game: any = nil
local out: any = nil
local inited = false
local gs = Net.gameState()
local job = 0 -- (a job's start and end call off whatever's still coming)
type Strike = { id: number, by: Player?, mark: Vector3, ground: Vector3, at: number, landAt: number, job: number }
local strikes: { [number]: Strike } = {}
local seq = 0
local ready: { [Player]: number } = {} -- (the brawl's wait: os.clock() their next may be called)
local tally: { [string]: number } = {}
local last: { [string]: any }? = nil -- (the last strike landed: what it took and how long, for the debug)

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function used(what: string, n: number?)
	tally[what] = (tally[what] or 0) + (n or 1)
end

local function heist(): boolean
	return gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Heist"
end

local function groundY(): number
	local g = out and out.Ground
	return if typeof(g) == "number" then g else 2
end

local function brawling(): boolean
	local B = Game and Game.Brawl
	return B ~= nil and typeof(B.on) == "function" and B.on() == true
end

-- The controller --------------------------------------------------------------------------------------
-- In the gun's frame: forward -Z, up +Y, the fist at the origin.

type Piece = (string, Vector3, CFrame, Color3, Enum.Material, Enum.PartType?) -> BasePart

local BUTTON_AT = Vector3.new(0, 0.705, -0.14)
local PRESS = Vector3.new(0, -0.05, 0) -- (the button's travel)

local function shape(piece: Piece): { [string]: BasePart }
	local metal, plastic, rubber = Enum.Material.Metal, Enum.Material.SmoothPlastic, Enum.Material.Rubber
	local named: { [string]: BasePart } = {}
	-- The grip: ridged rubber, a steel cap under it, a strap off the cap.
	piece("Grip", Vector3.new(0.24, 0.74, 0.3), CFrame.new(0, -0.07, -0.02), RUBBER, rubber)
	for i, y in { -0.3, -0.12, 0.06 } do
		piece(
			"Ridge" .. i,
			Vector3.new(0.24, 0.13, 0.13),
			CFrame.new(0, y, -0.17),
			Color3.fromRGB(40, 41, 44),
			rubber,
			CYL
		)
	end
	piece("GripBack", Vector3.new(0.74, 0.24, 0.24), CFrame.new(0, -0.07, 0.07) * UP, RUBBER, rubber, CYL)
	piece("Pommel", Vector3.new(0.07, 0.36, 0.36), CFrame.new(0, -0.47, -0.02) * UP, STEEL, metal, CYL)
	local strap = Color3.fromRGB(20, 20, 22)
	piece("StrapEye", Vector3.new(0.28, 0.06, 0.06), CFrame.new(0, -0.52, 0.1), STEEL, metal, CYL)
	for _, side in { -1, 1 } do
		piece(
			"Strap",
			Vector3.new(0.045, 0.44, 0.03),
			CFrame.new(0.085 * side, -0.73, 0.1) * CFrame.Angles(0, 0, math.rad(8) * side),
			strap,
			Enum.Material.Fabric
		)
	end
	piece("StrapEnd", Vector3.new(0.25, 0.045, 0.03), CFrame.new(0, -0.94, 0.1), strap, Enum.Material.Fabric)
	-- The case on top of it: rounded along its four long edges and its nose, a bright plate on top.
	piece("Collar", Vector3.new(0.32, 0.07, 0.4), CFrame.new(0, 0.31, -0.06), STEEL, metal)
	piece("Case", Vector3.new(0.5, 0.26, 0.64), CFrame.new(0, 0.47, -0.1), CASE, metal)
	for _, x in { -0.25, 0.25 } do
		for _, y in { 0.39, 0.55 } do
			piece("Edge", Vector3.new(0.64, 0.1, 0.1), CFrame.new(x, y, -0.1) * ALONG, CASE, metal, CYL)
		end
		piece("Side", Vector3.new(0.1, 0.16, 0.64), CFrame.new(x, 0.47, -0.1), CASE, metal)
		-- (Three slots down each side, and a hazard band under them.)
		for i = 0, 2 do
			piece("Vent", Vector3.new(0.02, 0.025, 0.18), CFrame.new(x * 1.21, 0.44 + i * 0.045, -0.2), DARK, plastic)
		end
		piece("Band", Vector3.new(0.02, 0.04, 0.4), CFrame.new(x * 1.21, 0.39, -0.1), YELLOW, plastic)
	end
	piece("Top", Vector3.new(0.48, 0.025, 0.62), CFrame.new(0, 0.6125, -0.1), PLATE, metal)
	piece("Nose", Vector3.new(0.5, 0.26, 0.26), CFrame.new(0, 0.47, -0.42), CASE, metal, CYL)
	-- Its back, the side you see: hazard stripes, a screen with a mark on it, screws.
	for i = 0, 4 do
		piece(
			"Stripe",
			Vector3.new(0.1, 0.055, 0.02),
			CFrame.new(-0.2 + i * 0.1, 0.375, 0.225),
			if i % 2 == 0 then YELLOW else DARK,
			plastic
		)
	end
	piece("Screen", Vector3.new(0.24, 0.12, 0.02), CFrame.new(0.1, 0.5, 0.225), Color3.fromRGB(12, 26, 20), plastic)
	piece("ScreenH", Vector3.new(0.13, 0.012, 0.012), CFrame.new(0.1, 0.5, 0.237), GREEN, Enum.Material.Neon)
	piece("ScreenV", Vector3.new(0.012, 0.08, 0.012), CFrame.new(0.1, 0.5, 0.237), GREEN, Enum.Material.Neon)
	for _, at in
		{ Vector2.new(-0.215, 0.575), Vector2.new(0.24, 0.575), Vector2.new(-0.215, 0.43), Vector2.new(0.24, 0.43) }
	do
		piece("Screw", Vector3.new(0.02, 0.04, 0.04), CFrame.new(at.X, at.Y, 0.226) * ALONG, PLATE, metal, CYL)
	end
	piece("Dial", Vector3.new(0.045, 0.12, 0.12), CFrame.new(0.32, 0.47, 0.1), STEEL, metal, CYL)
	piece("DialMark", Vector3.new(0.02, 0.055, 0.02), CFrame.new(0.342, 0.49, 0.1), YELLOW, plastic)
	-- The button: a yellow ring, a dark collar, the red mushroom in it.
	piece("ButtonRing", Vector3.new(0.02, 0.44, 0.44), CFrame.new(0, 0.632, BUTTON_AT.Z) * UP, YELLOW, plastic, CYL)
	piece("ButtonCollar", Vector3.new(0.06, 0.38, 0.38), CFrame.new(0, 0.655, BUTTON_AT.Z) * UP, DARK, metal, CYL)
	named.Button = piece("Button", Vector3.new(0.09, 0.3, 0.3), CFrame.new(BUTTON_AT) * UP, RED, plastic, CYL)
	named.ButtonCap = piece(
		"ButtonCap",
		Vector3.new(0.27, 0.27, 0.27),
		CFrame.new(BUTTON_AT - Vector3.new(0, 0.005, 0)),
		RED,
		plastic,
		BALL
	)
	-- Its guard, flipped up and forward off the hinge at the front: a yellow frame, a red pane.
	piece("Hinge", Vector3.new(0.44, 0.06, 0.06), CFrame.new(0, 0.64, -0.4), STEEL, metal, CYL)
	local guard = CFrame.new(0, 0.64, -0.4) * CFrame.Angles(math.rad(-34), 0, 0)
	for _, x in { -0.2, 0.2 } do
		piece("Guard", Vector3.new(0.045, 0.4, 0.045), guard * CFrame.new(x, 0.2, 0), YELLOW, plastic)
	end
	piece("GuardTop", Vector3.new(0.445, 0.045, 0.045), guard * CFrame.new(0, 0.4, 0), YELLOW, plastic)
	local pane = piece(
		"GuardPane",
		Vector3.new(0.355, 0.36, 0.02),
		guard * CFrame.new(0, 0.2, 0),
		Color3.fromRGB(255, 90, 76),
		Enum.Material.Glass
	)
	pane.Transparency = 0.55
	-- The lamp, front right on the plate.
	piece("LampBase", Vector3.new(0.025, 0.11, 0.11), CFrame.new(0.17, 0.635, -0.31) * UP, DARK, metal, CYL)
	named.Lamp =
		piece("Lamp", Vector3.new(0.08, 0.08, 0.08), CFrame.new(0.17, 0.655, -0.31), GREEN, Enum.Material.Neon, BALL)
	-- The aerial, back right: three lengths, each thinner, a lit bead on the end.
	local mast = CFrame.new(0.17, 0.625, 0.13) * CFrame.Angles(math.rad(7), 0, math.rad(-5))
	piece("MastBase", Vector3.new(0.1, 0.15, 0.15), mast * CFrame.new(0, 0.05, 0) * UP, DARK, metal, CYL)
	local y = 0.1
	for i, seg in { { 0.46, 0.075 }, { 0.42, 0.052 }, { 0.38, 0.034 } } do
		piece(
			"Mast" .. i,
			Vector3.new(seg[1], seg[2], seg[2]),
			mast * CFrame.new(0, y + seg[1] / 2, 0) * UP,
			PLATE,
			metal,
			CYL
		)
		y += seg[1]
		if i < 3 then
			piece(
				"MastJoint" .. i,
				Vector3.new(0.03, seg[2] + 0.02, seg[2] + 0.02),
				mast * CFrame.new(0, y, 0) * UP,
				STEEL,
				metal,
				CYL
			)
		end
	end
	named.Tip = piece(
		"Tip",
		Vector3.new(0.11, 0.11, 0.11),
		mast * CFrame.new(0, y + 0.04, 0),
		TIP_RED,
		Enum.Material.Neon,
		BALL
	)
	return named
end

-- A beacon, for the store's row: a squat canister on three feet, a red dome, a stub of aerial.
local function shapeBeacon(piece: Piece)
	local metal, plastic = Enum.Material.Metal, Enum.Material.SmoothPlastic
	piece("Body", Vector3.new(0.5, 0.56, 0.56), CFrame.new(0, 0, 0) * UP, CASE, metal, CYL)
	piece("BandTop", Vector3.new(0.06, 0.6, 0.6), CFrame.new(0, 0.2, 0) * UP, YELLOW, plastic, CYL)
	piece("BandLow", Vector3.new(0.06, 0.6, 0.6), CFrame.new(0, -0.2, 0) * UP, DARK, plastic, CYL)
	piece("Cap", Vector3.new(0.06, 0.46, 0.46), CFrame.new(0, 0.28, 0) * UP, STEEL, metal, CYL)
	piece("Dome", Vector3.new(0.34, 0.34, 0.34), CFrame.new(0, 0.3, 0), TIP_RED, Enum.Material.Neon, BALL)
	piece("Stub", Vector3.new(0.46, 0.035, 0.035), CFrame.new(0.19, 0.5, 0.08) * UP, PLATE, metal, CYL)
	piece("StubTip", Vector3.new(0.07, 0.07, 0.07), CFrame.new(0.19, 0.74, 0.08), DARK, plastic, BALL)
	for i = 0, 2 do
		local turn = CFrame.Angles(0, math.rad(i * 120), 0)
		piece(
			"Foot",
			Vector3.new(0.3, 0.07, 0.07),
			turn * CFrame.new(0.26, -0.36, 0) * CFrame.Angles(0, 0, math.rad(-62)),
			STEEL,
			metal,
			CYL
		)
	end
	piece("Label", Vector3.new(0.2, 0.12, 0.02), CFrame.new(0, 0, -0.275), PLATE, metal)
end

-- The controller into `character`'s hand, if it's theirs (one nobody owns isn't carried about unseen).
local function hold(character: Model, hand: BasePart, isR6: boolean)
	local owner = Players:GetPlayerFromCharacter(character)
	if not owner or not Game.Data.ownsGear(owner, ID) or character:FindFirstChild("Held" .. ID) then
		return
	end
	local frame = (if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)) * GUN_FRAME
	local _, piece = Game.Items.prop(character, ID, hand, frame)
	local named = shape(piece)
	-- (What client Career/Orbit moves at a press: each one's weld, between these two.)
	local function travel(p: BasePart?, to: CFrame)
		local w = p and p:FindFirstChild("HeldGrip")
		if p and w and w:IsA("Weld") then
			p:SetAttribute("Rest", w.C0)
			p:SetAttribute("Press", frame * to)
		end
	end
	travel(named.Button, CFrame.new(BUTTON_AT + PRESS) * UP)
	travel(named.ButtonCap, CFrame.new(BUTTON_AT - Vector3.new(0, 0.005, 0) + PRESS))
	-- (Lit while it's out, client/Avatar's rule for a held thing's lights; brighter as a strike
	-- comes, client Career/Orbit.)
	local function lamp(p: BasePart?, name: string, color: Color3, brightness: number, range: number)
		if p then
			local l = Instance.new("PointLight")
			l.Name = name
			l.Color = color
			l.Brightness = brightness
			l.Range = range
			l.Shadows = false
			l.Parent = p
		end
	end
	lamp(named.Tip, "TipLight", TIP_RED, 0.4, 4) -- (a glow on the aerial, not a red room)
	lamp(named.Button, "ButtonLight", TIP_RED, 0, 6)
	lamp(named.Lamp, "LampLight", GREEN, 0.5, 3)
end

local function handOf(character: Model): (BasePart?, boolean)
	local h = character:FindFirstChildOfClass("Humanoid")
	local isR6 = h ~= nil and h.RigType == Enum.HumanoidRigType.R6
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand")
	return (if hand and hand:IsA("BasePart") then hand else nil), isR6
end

-- One that becomes theirs later (bought, loaded with the save, lent for a brawl): into their hand then.
local function watch(p: Player)
	p:GetAttributeChangedSignal(Config.gearAttr(ID)):Connect(function()
		local c = p.Character
		if c and Game.Data.ownsGear(p, ID) then
			local hand, isR6 = handOf(c)
			if hand then
				local ok, err = pcall(hold, c, hand, isR6)
				if not ok then
					warn("[Career/Orbit] the controller in hand failed:", err)
				end
			end
		end
	end)
end

-- Still copies for the pictures (the hotbar's square, the store, the inventory): client UI/ItemView
-- shows ReplicatedStorage.ItemModels.<id>.
local function publish()
	local folder = ReplicatedStorage:FindFirstChild("ItemModels")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "ItemModels"
		folder.Parent = ReplicatedStorage
	end
	local function still(name: string, build: (Piece) -> ())
		if folder:FindFirstChild(name) then
			return
		end
		local m = Instance.new("Model")
		m.Name = name
		build(
			function(
				pname: string,
				size: Vector3,
				offset: CFrame,
				color: Color3,
				material: Enum.Material,
				kind: Enum.PartType?
			): BasePart
				local p = Instance.new("Part")
				p.Name = pname
				p.Size = size
				p.Color = color
				p.Material = material
				if kind then
					p.Shape = kind
				end
				p.Anchored = true
				p.CanCollide = false
				p.CanQuery = false
				p.CanTouch = false
				p.CastShadow = false
				p.CFrame = offset
				p.Parent = m
				-- (The picture's fitted to the model's box, which lies as its main part does: one
				-- that's square to it.)
				if not m.PrimaryPart and offset.Rotation == CFrame.identity then
					m.PrimaryPart = p
				end
				return p
			end
		)
		m.Parent = folder
	end
	still(ID, function(piece: Piece)
		shape(piece)
	end)
	still(ID .. "Beacon", shapeBeacon)
end

-- The strike ------------------------------------------------------------------------------------------

-- How far `p` is from the strike's line: the ground under the mark up to where it struck.
local function fromLine(p: Vector3, foot: Vector3, top: number): number
	local y = math.clamp(p.Y, foot.Y, math.max(foot.Y, top))
	return (p - Vector3.new(foot.X, y, foot.Z)).Magnitude
end

local function land(s: Strike)
	strikes[s.id] = nil
	if s.job ~= job or not heist() then
		Net.Event:FireAllClients("CareerOrbit", "off", s.id)
		return
	end
	local by = if s.by and s.by.Parent then s.by else nil
	local centre = s.ground + Vector3.new(0, O.Lift, 0)
	local high = s.mark.Y - centre.Y > O.Tall -- (it struck well over the ground: a tall place, something in the air)
	local rec: { [string]: any } = {
		Id = s.id,
		Mark = s.mark,
		Delay = os.clock() - s.at,
		High = high,
		Waves = {},
		Loosened = 0,
		Cars = 0,
	}
	last = rec
	used("strikes landed")
	Net.Event:FireAllClients("CareerOrbit", "hit", s.id, s.mark, s.ground)
	local t0 = os.clock()
	local Grenades = sibling("Grenades")
	if Grenades and typeof(Grenades.explode) == "function" then
		local opts = {
			scale = O.Radius / (Grenades.PlayerRadius or 12),
			share = O.Share,
			edge = O.Edge,
			demolish = false, -- (the building's its own, below)
			brawl = ID,
		}
		local ok, err = pcall(Grenades.explode, centre, by, opts)
		if not ok then
			warn("[Career/Orbit] the blast failed:", err)
		end
		if high then
			ok, err = pcall(Grenades.explode, s.mark - Vector3.new(0, O.Lift, 0), by, opts)
			if not ok then
				warn("[Career/Orbit] the blast up top failed:", err)
			end
		end
	end
	rec.BlastMs = (os.clock() - t0) * 1000
	-- Cars, police cars, the pumps, the helicopter: whatever server/Gun hurts as a car.
	t0 = os.clock()
	local Gun = Game.Gun
	if Gun and typeof(Gun.cars) == "function" then
		for _, m in Gun.cars() do
			local pivot = m:GetPivot().Position
			if math.abs(pivot.X - centre.X) > O.CarReach + 40 or math.abs(pivot.Z - centre.Z) > O.CarReach + 40 then
				continue
			end
			local d = fromLine(m:GetBoundingBox().Position, centre, s.mark.Y)
			local part = m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
			if d < O.CarReach and part then
				rec.Cars += 1
				Gun.carHit(part, math.ceil(O.CarDamage * (1 - d / O.CarReach)), by)
			end
		end
	end
	rec.CarMs = (os.clock() - t0) * 1000
	-- The building: from where it struck down to the ground, a wave a time.
	local Demolish = sibling("Demolish")
	if Demolish and typeof(Demolish.blast) == "function" then
		local top = math.max(centre.Y, s.mark.Y - O.Lift)
		for i = 1, O.DemolishWaves do
			if i > 1 then
				task.wait(O.DemolishGap)
				if s.job ~= job or not heist() then
					break
				end
			end
			local k = if O.DemolishWaves > 1 then (i - 1) / (O.DemolishWaves - 1) else 1
			local at = Vector3.new(centre.X, top + (centre.Y - top) * k, centre.Z)
			t0 = os.clock()
			local ok, n = pcall(Demolish.blast, at, by, {
				radius = O.DemolishRadius,
				cap = O.DemolishCap,
				force = O.DemolishForce,
				volume = if i == 1 then 1 else 0.4,
			})
			if not ok then
				warn("[Career/Orbit] the demolition failed:", n)
				break
			end
			n = if typeof(n) == "number" then n else 0
			rec.Loosened += n
			table.insert(rec.Waves, string.format("%d in %.1f ms", n, (os.clock() - t0) * 1000))
		end
		if typeof(Demolish.stats) == "function" then
			local inAir, settled, moved = Demolish.stats()
			rec.InAir, rec.Settled, rec.Moved = inAir, settled, moved
		end
	end
end

-- A strike on its way to `mark`, `by`'s. Returns it.
local function strike(by: Player?, mark: Vector3): Strike
	seq += 1
	local s: Strike = {
		id = seq,
		by = by,
		mark = mark,
		ground = Vector3.new(mark.X, math.min(mark.Y, groundY()), mark.Z),
		at = os.clock(),
		landAt = workspace:GetServerTimeNow() + O.Delay,
		job = job,
	}
	strikes[s.id] = s
	used("strikes called")
	Net.Event:FireAllClients("CareerOrbit", "call", s.id, by, s.mark, s.ground, s.landAt)
	task.delay(O.Delay, land, s)
	return s
end

-- server/Gun.use's hand-off: `player`'s click with the controller out, checked, a beacon taken (`n`:
-- none in hands it's endless in). `live`: they're in the round.
local function fire(player: Player, row: any, from: Vector3, look: Vector3, live: boolean, n: number)
	local function refuse(why: string)
		Game.Gun.refund(player, row, n)
		used("refused: " .. why)
		Net.Event:FireClient(player, "CareerOrbit", "refused", why)
	end
	if not (live and heist()) then
		return refuse("job") -- (base camp, the ride, the lobby: nowhere to call one down on)
	end
	local now = os.clock()
	local wait: number = O.BrawlCooldown or 0 -- (0 with Shared's ORBIT_SPAM: no wait of the brawl's own)
	if wait > 0 and brawling() then
		if (ready[player] or 0) > now then
			return refuse("wait")
		end
	end
	local mark, why = Shared.orbitMark(from, look, { player.Character })
	if not mark then
		return refuse(why or "sky")
	end
	if wait > 0 and brawling() then
		ready[player] = now + wait
		player:SetAttribute("OrbitReadyAt", workspace:GetServerTimeNow() + wait) -- (the client's "can't" look)
	end
	strike(player, mark)
end

local function drop()
	job += 1
	for id in strikes do
		strikes[id] = nil
		Net.Event:FireAllClients("CareerOrbit", "off", id)
	end
	table.clear(ready)
	for _, p in Players:GetPlayers() do
		p:SetAttribute("OrbitReadyAt", nil)
	end
end

function Orbit.start(_out: any?)
	drop()
end

function Orbit.clear()
	drop()
end

function Orbit.stop()
	drop()
end

function Orbit.init(game_: any, out_: any?, _ctx: any?)
	if inited or not O then
		return
	end
	inited = true
	Game = game_
	out = out_
	publish()
	if Game.Gun then
		Game.Gun.arsenalFor.Orbit = fire
	end
	Game.Items.registerProp(ID, hold)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		ready[p] = nil
	end)
end

-- Debug --------------------------------------------------------------------------------------------------
--   night career orbit              the switch, what's yours (beacons in it, in the truck), what's coming,
--                                   and the last one landed: its measured wait, what it tore loose a wave,
--                                   how long each took
--   night career orbit give         the controller yours and brought, as many beacons as it carries
--   night career orbit "strikes <n>"   that many beacons in it
--   night career orbit fire         a strike called down your head's look, as a click's is (the same
--                                   rule for where: sky and base camp refused), the Cooldown and the
--                                   beacon aside
--   night career orbit "at <x> <z>" a strike on top of whatever is at that x, z (base camp still refused)
--   night career orbit aim          where a click now would put it, by the server's rule
--   night career orbit numbers      every number, as the shared file has them
--   night career orbit "set <Name> <n>"   one of those numbers changed on the server till the place
--                                   closes, to try it (DemolishWaves 10, Share 2, CarDamage 400...)

local function vec(v: Vector3): string
	return string.format("(%.1f, %.1f, %.1f)", v.X, v.Y, v.Z)
end

function Orbit.debug(d: { [string]: any })
	d.orbit = function(player: Player, arg: any): string
		if not O or not Game then
			return "ORBITAL_STRIKE is off"
		end
		local row = Config.Guns[ID]
		local a = tostring(arg or "")
		local word = string.lower(string.match(a, "^(%a+)") or "state")
		local c = player.Character
		local head = c and c:FindFirstChild("Head")
		if word == "give" then
			Game.Gun.grant(player, ID, row.Belt)
			player:SetAttribute(Shared.kitAttr(ID), true)
			return string.format("the controller's yours and brought, %d beacons in it", row.Belt)
		elseif word == "strikes" then
			local n = tonumber(string.match(a, "(%d+)"))
			if not n or not Game.Data.ownsGear(player, ID) then
				return "strikes <n>: a number, and the controller has to be yours (orbit give)"
			end
			player:SetAttribute(row.AmmoAttr, n)
			return string.format("%d beacons in it", n)
		elseif word == "numbers" then
			local list = {}
			for k, v in O do
				if typeof(v) == "table" then
					local inner = {}
					for k2, v2 in v do
						table.insert(inner, string.format("%s %s", tostring(k2), tostring(v2)))
					end
					table.sort(inner)
					table.insert(list, string.format("%s { %s }", k, table.concat(inner, ", ")))
				else
					table.insert(list, string.format("%s %s", k, tostring(v)))
				end
			end
			table.sort(list)
			local E = Config.Economy.Orbit
			return string.format(
				"controller $%d (R$%d) · beacon $%d (R$%d) · comes with %d · carries %d · %s",
				E.Controller,
				Config.Economy.robuxFor(E.Controller),
				E.Beacon,
				Config.Economy.robuxFor(E.Beacon),
				E.ComesWith,
				E.Carry,
				table.concat(list, " · ")
			)
		elseif word == "set" then
			-- (For trying a number out: the server's copy, till the place closes. What the client
			-- draws with its own copy, the ring and the look, stays as the file has it.)
			local key, value = string.match(a, "^%a+%s+(%a+)%s+(-?[%d%.]+)")
			local n = tonumber(value)
			if not key or not n or typeof(O[key]) ~= "number" then
				return "set <Name> <n>: one of the numbers `orbit numbers` lists, and a number"
			end
			local was = O[key]
			O[key] = n
			return string.format("%s %g (was %g), on the server, till the place closes", key, n, was)
		elseif word == "aim" or word == "fire" then
			if not (head and head:IsA("BasePart")) then
				return "no character"
			end
			local mark, why = Shared.orbitMark(head.Position, head.CFrame.LookVector, { c })
			if not mark then
				return "refused: " .. tostring(why)
			elseif word == "aim" then
				return string.format("it would land at %s, %.0f studs off", vec(mark), (mark - head.Position).Magnitude)
			elseif not heist() then
				return "only on a job (career phase Heist)"
			end
			local s = strike(player, mark)
			return string.format("strike %d called at %s: %g seconds", s.id, vec(mark), O.Delay)
		elseif word == "at" then
			local x, z = string.match(a, "^%a+%s+(-?[%d%.]+)%s+(-?[%d%.]+)")
			local nx, nz = tonumber(x), tonumber(z)
			if not nx or not nz then
				return "at <x> <z>: two numbers"
			elseif not heist() then
				return "only on a job (career phase Heist)"
			end
			-- (Straight down on it from the sky: the same rule finds its top.)
			local mark, why = Shared.orbitMark(Vector3.new(nx, groundY() + O.TopReach, nz), -Vector3.yAxis, {})
			if not mark then
				return "refused: " .. tostring(why)
			end
			local s = strike(player, mark)
			return string.format("strike %d called at %s: %g seconds", s.id, vec(mark), O.Delay)
		end
		local coming = {}
		for id, s in strikes do
			table.insert(
				coming,
				string.format("%d at %s in %.1f s", id, vec(s.mark), s.landAt - workspace:GetServerTimeNow())
			)
		end
		local counts = {}
		for k, v in tally do
			table.insert(counts, string.format("%s %g", k, v))
		end
		table.sort(counts)
		local owned = Game.Data.ownsGear(player, ID)
		local lastText = "none landed yet"
		if last then
			lastText = string.format(
				"last: strike %d at %s, %.3f s from the call to the blast%s · blast %.1f ms · cars hit %d (%.1f ms) · torn loose %d: %s · debris in the air %s, come down %s, pieces moved %s",
				last.Id,
				vec(last.Mark),
				last.Delay,
				if last.High then " (and a blast up where it struck)" else "",
				last.BlastMs or 0,
				last.Cars,
				last.CarMs or 0,
				last.Loosened,
				if #last.Waves > 0 then table.concat(last.Waves, ", ") else "no waves",
				tostring(last.InAir),
				tostring(last.Settled),
				tostring(last.Moved)
			)
		end
		return string.format(
			"ORBITAL_STRIKE on · yours: %s%s · in hand: %s · job: %s%s · coming: %s · %s · %s",
			if owned then "yes" else "no",
			if owned
				then string.format(
					", beacons %s in it, %s in the truck%s",
					tostring(player:GetAttribute(row.AmmoAttr)),
					tostring(player:GetAttribute(Config.reserveAttr(row)) or 0),
					if Config.endless(player, row) then " (endless in your hands)" else ""
				)
				else "",
			tostring(player:GetAttribute("Equipped")),
			if heist() then "on one" else "no",
			if brawling()
				then string.format(" (a brawl: your next in %.1f s)", math.max(0, (ready[player] or 0) - os.clock()))
				else "",
			if #coming > 0 then table.concat(coming, ", ") else "none",
			lastText,
			if #counts > 0 then table.concat(counts, ", ") else "none called yet"
		)
	end
end

return Orbit
