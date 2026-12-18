-- The hotbar, server side: what each player holds and what clicking it does.
--   Slot 1 Flashlight (always) · Slot 2 Bat (always) · then the pistol and the rifle once
--   bought (server/Gun) · then carried items in Config.ItemOrder: bolt cutters, fuses, the troll shop's
--   slap hand.
-- `Equipped` (player attribute) names the item in your hands; switching away from the
-- flashlight stows it, so its light goes off. Every held prop is built once per character and
-- each client shows only the equipped one (client/Avatar.luau), so switching is instant.
-- Nothing in them is Config.Hands: the key of the square you're on puts what you hold away
-- (UI/Hotbar asks: "Equip" with Config.Hands), and what's used up, dropped or left behind with no
-- flashlight to go back to leaves them empty too (Items.equip).
-- With nothing in them the click is a punch (`punch` below: three knock a person out, a creature
-- takes a fifth of the bat's damage, a window breaks as under the bat; Config.Punch).
-- The bat knocks a friend into a real limp ragdoll for a moment (no damage, but it's loud):
-- only with friendly fire on (server/Harm's NO_FRIENDLY_FIRE: off, a swing at a friend is a
-- swing at nothing, and so is a punch).
-- Career: on the nitrogen the bat kills people (Bystanders.kill) and hits creatures for
-- Tonic.BatDamage; both hands on something heavy (CarryingHeavy) nothing's used or switched.

local PhysicsService = game:GetService("PhysicsService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Vehicles = require(ReplicatedStorage.Shared.Vehicles)
local Dodge = require(script.Parent.Dodge) -- (the dodge roll: nobody mid-roll is knocked flat)
local Harm = require(script.Parent.Harm) -- (whose blow lands on a player: friendly fire)

local Items = {}

local HANDS = Config.Hands -- (`Equipped` with nothing in your hands)

local Game
local lastUse: { [Player]: number } = {}
local ragdollUntil: { [Player]: number } = {}

local function root(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function alive(player: Player): boolean
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	return h ~= nil and h.Health > 0
end

-- Lobby players can bonk each other too; in a round only the living play, and only once the
-- night is under way (not frozen for the intro or a cutscene, not on the results card).
local function canAct(player: Player): boolean
	local s = player:GetAttribute("Status")
	if s == "Alive" then
		if (Game and Game.Round and Game.Round.phase ~= "Playing") or player:GetAttribute("InCutscene") then
			return false
		end
	elseif s ~= "Lobby" then
		return false
	end
	return alive(player) and not player:GetAttribute("Hidden")
end
Items.canAct = canAct

-- (A night's own item, like Career's axe, only in a round of that night: Config.itemInReach.)
function Items.has(player: Player, item: string): boolean
	if item == HANDS then
		return true -- (empty hands: nothing to have, and never out of reach)
	end
	local info = Config.Items[item]
	if not info then
		return false
	elseif Config.lobbyBars(player, item) then
		return false -- (Config.LobbyBare: in the lobby, the flashlight and the bat only)
	elseif (info.Only or info.Kit) and not Config.itemInReach(player, item, Net.gameState():GetAttribute("Mode")) then
		return false
	end
	return Config.has(player, item)
end

-- Give / take carried items (generic "Inv_<Item>" attributes; see Config.itemAttr).
function Items.give(player: Player, item: string, n: number?)
	player:SetAttribute(Config.itemAttr(item), Config.itemCount(player, item) + (n or 1))
end

function Items.take(player: Player, item: string, n: number?): boolean
	local have = Config.itemCount(player, item)
	if have < (n or 1) then
		return false
	end
	local left = have - (n or 1)
	player:SetAttribute(Config.itemAttr(item), if left > 0 then left else nil)
	return true
end

-- Clear every night-specific carried item (round start/end).
function Items.clearInventory(player: Player)
	for id in Config.Items do
		local attr = Config.itemAttr(id)
		if string.sub(attr, 1, 4) == "Inv_" then
			player:SetAttribute(attr, nil)
		end
	end
	if Game and Game.Data then
		Game.Data.returnLent(player) -- (a gun found tonight goes back with the rest)
	end
end

-- Night modules hook their own items in:
--   Items.registerUse(item, fn(player, look: Vector3))   -- clicking while it's equipped
--   Items.registerProp(item, fn(character, hand, isR6))  -- builds the held prop (see Items.prop)
local useHandlers: { [string]: (Player, Vector3) -> () } = {}
local propBuilders: { [string]: (Model, BasePart, boolean) -> () } = {}

function Items.registerUse(item: string, fn: (Player, Vector3) -> ())
	useHandlers[item] = fn
end

function Items.registerProp(item: string, fn: (Model, BasePart, boolean) -> ())
	propBuilders[item] = fn
	-- Characters already spawned get it now.
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local hand = c and (c:FindFirstChild("RightHand") or c:FindFirstChild("Right Arm")) :: BasePart?
		if c and h and hand and not c:FindFirstChild("Held" .. item) then
			task.spawn(fn, c, hand, h.RigType == Enum.HumanoidRigType.R6)
		end
	end
end

function Items.equipped(player: Player): string
	return player:GetAttribute("Equipped") or "Flashlight"
end

-- `item` into their hands, or Config.Hands: nothing in them. Anything that can't be held (not
-- an item, a perk, not on them) is the flashlight instead, and with no flashlight on them either
-- (a Career job: left at base, dropped, lost) empty hands.
function Items.equip(player: Player, item: any)
	if
		item ~= HANDS
		and (
			typeof(item) ~= "string"
			or not Config.Items[item]
			or Config.Items[item].Perk -- (a perk's nothing to hold)
			or Config.Items[item].Toggle -- (nor a pack on your back: its square's a switch, Career/Packs)
			or not Items.has(player, item)
		)
	then
		item = if Items.has(player, "Flashlight") then "Flashlight" else HANDS
	end
	if player:GetAttribute("Equipped") == item then
		return
	end
	-- (Career: both hands on something heavy, CarryingHeavy: nothing changes hands, unless what you
	-- held is gone)
	if player:GetAttribute("CarryingHeavy") == true and Items.has(player, Items.equipped(player)) then
		return
	end
	player:SetAttribute("Equipped", item)
	if item ~= "Flashlight" then
		player:SetAttribute("Winding", false)
	end
	-- The light goes out unless what's in your hands now can shine too (a gun with the gun light:
	-- draw the pistol with your torch on and its light's already on, and back).
	if not Config.lightSource(player, item) then
		player:SetAttribute("FlashlightOn", false)
	end
end

-- Held props ------------------------------------------------------------------------------

local function propBuilder(model: Model, hand: BasePart, frame: CFrame)
	return function(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = material
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = hand.CFrame * frame * offset
		local w = Instance.new("Weld")
		w.Name = "HeldGrip"
		w.Part0 = hand
		w.Part1 = p
		w.C0 = frame * offset
		w.Parent = p
		p.Parent = model
		return p
	end
end

local function newModel(character: Model, item: string): Model
	local m = Instance.new("Model")
	m.Name = "Held" .. item
	m:SetAttribute("Item", item)
	m.Parent = character
	return m
end

-- Frames in hand space. Cylinders run along local X.
--   UP:   the item sticks out of the fist along the hand's -Z: upright when the arm reaches
--         forward (a bat held ready).
--   OUT:  along the hand's -Y: straight out past the fingers, wherever the arm points.
local X_TO_UP = CFrame.Angles(0, math.rad(90), 0)
local X_TO_OUT = CFrame.Angles(0, 0, math.rad(-90))

-- For night prop builders: `local model, part = Items.prop(character, "Crowbar", hand, frame)`
-- then `part(name, size, offset, color, material, shape?)` adds welded, non-colliding parts.
-- Lights inside a prop are switched on only while it's equipped (client/Avatar.luau).
Items.UP = X_TO_UP
Items.OUT = X_TO_OUT
function Items.prop(character: Model, item: string, hand: BasePart, frame: CFrame?)
	local m = newModel(character, item)
	return m, propBuilder(m, hand, frame or CFrame.new())
end

local function buildBat(character: Model, hand: BasePart, isR6: boolean)
	local m = newModel(character, "Bat")
	local grip = if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)
	local piece = propBuilder(m, hand, grip * X_TO_UP)
	local wood = Color3.fromRGB(176, 128, 82)
	local cyl = Enum.PartType.Cylinder
	piece(
		"Knob",
		Vector3.new(0.12, 0.34, 0.34),
		CFrame.new(-0.5, 0, 0),
		Color3.fromRGB(30, 26, 24),
		Enum.Material.Wood,
		cyl
	)
	piece(
		"Handle",
		Vector3.new(1.05, 0.2, 0.2),
		CFrame.new(0.02, 0, 0),
		Color3.fromRGB(32, 30, 30),
		Enum.Material.Fabric,
		cyl
	)
	piece("Taper", Vector3.new(0.7, 0.28, 0.28), CFrame.new(0.88, 0, 0), wood, Enum.Material.Wood, cyl)
	piece("Barrel", Vector3.new(1.25, 0.4, 0.4), CFrame.new(1.85, 0, 0), wood, Enum.Material.Wood, cyl)
	piece("Cap", Vector3.new(0.4, 0.4, 0.4), CFrame.new(2.47, 0, 0), wood, Enum.Material.Wood, Enum.PartType.Ball)
	-- Old tape and a dark stain: it's seen some things.
	piece(
		"Tape",
		Vector3.new(0.16, 0.42, 0.42),
		CFrame.new(1.55, 0, 0),
		Color3.fromRGB(150, 146, 136),
		Enum.Material.Fabric,
		cyl
	)
	piece(
		"Stain",
		Vector3.new(0.5, 0.41, 0.41),
		CFrame.new(2.15, 0, 0),
		Color3.fromRGB(78, 34, 28),
		Enum.Material.Wood,
		cyl
	)
end

local function buildCutters(character: Model, hand: BasePart, isR6: boolean)
	local m = newModel(character, "Cutters")
	local grip = if isR6 then CFrame.new(0, -0.95, 0) else CFrame.new(0, -0.2, 0)
	local piece = propBuilder(m, hand, grip * X_TO_OUT)
	local red = Color3.fromRGB(170, 30, 30)
	local steel = Color3.fromRGB(120, 122, 128)
	for _, side in { -1, 1 } do
		piece(
			"Handle",
			Vector3.new(1.1, 0.14, 0.14),
			CFrame.new(-0.15, 0, side * 0.09),
			red,
			Enum.Material.Plastic,
			Enum.PartType.Cylinder
		)
		piece(
			"Arm",
			Vector3.new(0.8, 0.1, 0.1),
			CFrame.new(0.75, 0, side * 0.05),
			steel,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		piece(
			"Jaw",
			Vector3.new(0.34, 0.12, 0.12),
			CFrame.new(1.28, 0, side * 0.03),
			Color3.fromRGB(70, 72, 76),
			Enum.Material.Metal
		)
	end
end

local function buildFuse(character: Model, hand: BasePart, isR6: boolean)
	local m = newModel(character, "Fuse")
	local grip = if isR6 then CFrame.new(0, -1.0, 0) else CFrame.new(0, -0.28, 0)
	local piece = propBuilder(m, hand, grip * X_TO_UP)
	local glass = piece(
		"Glass",
		Vector3.new(0.5, 0.2, 0.2),
		CFrame.new(0.15, 0, 0),
		Color3.fromRGB(200, 230, 255),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	glass.Transparency = 0.25
	for _, x in { -0.13, 0.43 } do
		piece(
			"Cap",
			Vector3.new(0.12, 0.23, 0.23),
			CFrame.new(x, 0, 0),
			Color3.fromRGB(190, 170, 110),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end
end

local function buildSlap(character: Model, hand: BasePart, isR6: boolean)
	local m = newModel(character, "Slap")
	local grip = if isR6 then CFrame.new(0, -1.1, 0) else CFrame.new(0, -0.35, 0)
	local piece = propBuilder(m, hand, grip)
	local pink = Color3.fromRGB(255, 140, 190)
	piece("Palm", Vector3.new(1.3, 1.5, 0.35), CFrame.new(0, -0.6, 0), pink, Enum.Material.SmoothPlastic)
	for i = -1.5, 1.5 do
		piece("Finger", Vector3.new(0.28, 0.9, 0.3), CFrame.new(i * 0.33, -1.7, 0), pink, Enum.Material.SmoothPlastic)
	end
	piece(
		"Thumb",
		Vector3.new(0.3, 0.7, 0.3),
		CFrame.new(0.85, -0.6, 0) * CFrame.Angles(0, 0, -0.7),
		pink,
		Enum.Material.SmoothPlastic
	)
end

-- A candy bar: a dark brown bar half out of its red wrapper, held flat in the fist.
local function buildSnack(character: Model, hand: BasePart, isR6: boolean)
	local m = newModel(character, "Snack")
	local grip = if isR6 then CFrame.new(0, -1.0, -0.15) else CFrame.new(0, -0.3, -0.1)
	local piece = propBuilder(m, hand, grip * X_TO_UP)
	piece(
		"Wrapper",
		Vector3.new(0.62, 0.16, 0.36),
		CFrame.new(-0.08, 0, 0),
		Color3.fromRGB(150, 34, 30),
		Enum.Material.Foil
	)
	piece(
		"Bar",
		Vector3.new(0.3, 0.13, 0.32),
		CFrame.new(0.38, 0, 0),
		Color3.fromRGB(74, 44, 28),
		Enum.Material.SmoothPlastic
	)
end

-- Right-hand props (the flashlight lives in the left hand, see Survivors).
function Items.buildProps(character: Model, isR6: boolean)
	local hand = character:FindFirstChild(if isR6 then "Right Arm" else "RightHand") :: BasePart?
	if not hand then
		return
	end
	for _, child in character:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("Item") and child.Name ~= "HeldFlashlight" then
			child:Destroy()
		end
	end
	buildBat(character, hand, isR6)
	buildCutters(character, hand, isR6)
	buildFuse(character, hand, isR6)
	if Config.Items.Slap then -- (Config.LobbyPranks: no slap, no hand for it)
		buildSlap(character, hand, isR6)
	end
	buildSnack(character, hand, isR6)
	for item, fn in propBuilders do
		local ok, err = pcall(fn, character, hand, isR6)
		if not ok then
			warn("[Items] prop failed:", item, err)
		end
	end
end

-- Ragdoll ---------------------------------------------------------------------------------
-- Switch the pose joints off so the body flops on its ball sockets. Modern avatars already
-- carry a BallSocketConstraint beside each AnimationConstraint; classic Motor6D rigs get
-- temporary sockets on their rig attachments. The owner's client tips the humanoid into the
-- Physics state and applies the knock (Scares "Slapped"), since it simulates its character.
-- A body only collides through its root box while standing, so a limp one would sink its head
-- and limbs (and the first-person camera with them) into the floor. While it's down, its body
-- parts are solid against the world in RAGDOLL_GROUP, which doesn't collide with itself (or the
-- limbs would shove each other apart at the joints).
local RAGDOLL_GROUP = "Ragdoll"

local function solidBody(c: Model): () -> ()
	local saved = {}
	for _, p in c:GetChildren() do
		if p:IsA("BasePart") then
			saved[p] = { p.CanCollide, p.CollisionGroup }
			if p.Name ~= "HumanoidRootPart" then
				p.CanCollide = true
			end
			p.CollisionGroup = RAGDOLL_GROUP
		end
	end
	return function()
		for p, s in saved do
			if p.Parent then
				p.CanCollide = s[1]
				p.CollisionGroup = s[2]
			end
		end
	end
end

function Items.ragdoll(victim: Player, impulse: Vector3, duration: number, byName: string, kind: string)
	local c = victim.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not c or not h or h.Health <= 0 or victim:GetAttribute("Hidden") or h.SeatPart then
		return false -- (nobody's knocked out of a seat: a car leaving would drag the ragdoll)
	end
	if victim:GetAttribute("Tent") then
		-- Someone in a lobby tent can't be knocked out of it: a stranger with a bat would
		-- otherwise stop the host's countdown over and over.
		return false
	end
	if victim:GetAttribute("CareerDowned") then
		return false -- (down already: Career/Wounds holds them, and getting up would stand them)
	end
	-- (Mid dodge roll, server/Dodge: whatever it was, a bat, a car, a bite, a blast, the taser,
	-- went by. Not a town brawl's fall: that's no blow, they're out of health.)
	if kind ~= "Brawl" and Dodge.refuse(victim, "Knock " .. kind) then
		return false
	end
	local t = os.clock()
	if (ragdollUntil[victim] or 0) > t then
		return false
	end
	ragdollUntil[victim] = t + duration + 0.6 -- a moment to get up before the next one
	victim:SetAttribute("Ragdoll", true)
	local disabled = {}
	local temp = {}
	for _, j in c:GetDescendants() do
		if
			(j:IsA("AnimationConstraint") or j:IsA("Motor6D"))
			and j.Enabled
			and j.Name ~= "Root"
			and j.Name ~= "RootJoint"
		then
			if j:IsA("Motor6D") and j.Part0 and j.Part1 then
				local a0 = j.Part0:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
				local a1 = j.Part1:FindFirstChild(j.Name .. "RigAttachment") :: Attachment?
				if a0 and a1 then
					local s = Instance.new("BallSocketConstraint")
					s.Name = "GigglesRagdoll"
					s.Attachment0 = a0
					s.Attachment1 = a1
					s.LimitsEnabled = true
					s.UpperAngle = 70
					s.Parent = j.Part1
					table.insert(temp, s)
				else
					continue -- no socket to hang it on: keep it rigid
				end
			end
			j.Enabled = false
			table.insert(disabled, j)
		end
	end
	local unsolid = solidBody(c)
	Net.Event:FireClient(victim, "Slapped", impulse, byName, kind, duration)
	task.delay(duration, function()
		unsolid()
		for _, j in disabled do
			if j.Parent then
				j.Enabled = true
			end
		end
		for _, s in temp do
			s:Destroy()
		end
		if victim.Parent and not victim:GetAttribute("CareerDowned") then
			victim:SetAttribute("Ragdoll", false) -- (downed meanwhile: still Wounds' to hold)
		end
	end)
	return true
end

-- Using what you hold ------------------------------------------------------------------------

-- The nearest other player in front of `from` within range (and not hiding), that a blow of
-- `player`'s would land on (server/Harm: with friendly fire off, nobody; `how` "bat": the bat's
-- blow, which Harm's BASE_BATS lets land on a crew mate at base camp).
local function victimInFront(player: Player, from: BasePart, look: Vector3, range: number, how: string?): Player?
	if Game and Game.Brawl and Game.Brawl.on() then
		return nil -- (a town brawl: a blow on a rival is Career/Brawl's to count, Brawl.melee below)
	end
	local best, bestD = nil, range
	for _, other in Players:GetPlayers() do
		if
			other ~= player
			and canAct(other)
			and other:GetAttribute("Status") == player:GetAttribute("Status")
			and not Harm.spares(player, other, how)
		then
			local r = root(other)
			if r then
				local offset = r.Position - from.Position
				local d = offset.Magnitude
				local flat = Vector3.new(offset.X, 0, offset.Z)
				local facing = if flat.Magnitude > 0.1 then look:Dot(flat.Unit) else 1
				if d < bestD and facing > 0.35 then
					best, bestD = other, d
				end
			end
		end
	end
	return best
end

-- Career's nitrogen on (Shared.Nights.Career.Tonic): the bat puts people down for good and
-- hits creatures harder.
local function tonicBat(player: Player): boolean
	return Net.gameState():GetAttribute("Mode") == "Career"
		and player:GetAttribute("Status") == "Alive"
		and CareerShared.tonicActive(player)
end

-- A swing at a car: three short rays from the chest along the swing find its hull (a car's
-- only queryable part). True if one was hit.
local carRay = RaycastParams.new()
carRay.FilterType = Enum.RaycastFilterType.Exclude
local FreeCarMod: any = nil
local function batCar(player: Player, from: BasePart, look: Vector3): boolean
	if FreeCarMod == nil then
		local mod = script.Parent:FindFirstChild("Vehicles")
		mod = mod and mod:FindFirstChild("FreeCar")
		local ok, fc = pcall(require, mod :: any)
		FreeCarMod = if ok and type(fc) == "table" then fc else false
	end
	local FC = FreeCarMod
	if not FC or typeof(FC.weaponHit) ~= "function" then
		return false
	end
	carRay.FilterDescendantsInstances = { player.Character :: Model }
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude > 0.1 then flatLook.Unit else from.CFrame.LookVector
	local origin = from.Position + Vector3.new(0, 0.6, 0)
	for _, yaw in { 0, 0.22, -0.22 } do
		local dir = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flatLook) * (Config.BatRange + 1)
		local hit = workspace:Raycast(origin, dir, carRay)
		if hit and FC.carAt(hit.Instance) then
			Net.Event:FireAllClients("Sfx", "Slap", hit.Position, { PlaybackSpeed = 0.45, Volume = 0.8 })
			pcall(FC.weaponHit, hit.Instance, Vehicles.Wreck.Bat, player, "Bat")
			return true
		end
		-- (Not a FreeCar: a police car's, say: Gun.carTarget's, through Gun.carHit.)
		local G = Game and Game.Gun
		if hit and G and typeof(G.carAt) == "function" and G.carAt(hit.Instance) then
			Net.Event:FireAllClients("Sfx", "Slap", hit.Position, { PlaybackSpeed = 0.45, Volume = 0.8 })
			pcall(G.carHit, hit.Instance, Vehicles.Wreck.Bat, player, "Bat")
			return true
		end
	end
	return false
end

-- What a swing can reach ---------------------------------------------------------------------------
-- A blow lands only on what's in the open before you: nothing solid between your eyes and it (a
-- wall, a door, a pane of glass: the glass takes the blow instead). Non-colliding bits (grass,
-- zones, accessories) and other bodies don't stand in the way.
local reachRay = RaycastParams.new()
reachRay.FilterType = Enum.RaycastFilterType.Exclude
reachRay.IgnoreWater = true
local PANE_TAG = "CareerWindow"

local function bodyOf(inst: Instance): Model?
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m and not m:FindFirstChildOfClass("Humanoid") do
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return m
end

local function inTheWay(inst: BasePart): boolean
	return inst.CanCollide or CollectionService:HasTag(inst, PANE_TAG)
end

-- The first solid thing along `dir` (length = the reach) from `from`, past every body: (part,
-- where) or nil.
local function firstSolid(from: Vector3, dir: Vector3): (BasePart?, Vector3?)
	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _ = 1, 6 do
		reachRay.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, dir, reachRay)
		if not hit then
			return nil, nil
		end
		local inst = hit.Instance :: BasePart
		if inTheWay(inst) and not bodyOf(inst) then
			return inst, hit.Position
		end
		table.insert(ignore, bodyOf(inst) or inst)
	end
	return nil, nil
end

-- Nothing solid between `from` and `at` (a point on `model`)?
function Items.clearReach(player: Player, from: Vector3, model: Instance?, at: Vector3): boolean
	local ignore: { Instance } = { player.Character :: Instance }
	for _ = 1, 6 do
		reachRay.FilterDescendantsInstances = ignore
		local hit = workspace:Raycast(from, at - from, reachRay)
		if not hit then
			return true
		end
		local inst = hit.Instance :: BasePart
		if model and inst:IsDescendantOf(model) then
			return true
		end
		local body = bodyOf(inst)
		if body or not inTheWay(inst) then
			table.insert(ignore, body or inst)
		else
			return false
		end
	end
	return true
end

-- A night's glass (Career's panes: Handling sets it): fn(pane, player, push, at) -> broke?
Items.batGlass = nil :: ((BasePart, Player, Vector3, Vector3) -> boolean)?
-- A night's street furniture (Career's mailboxes and bins: Ram sets it): fn(player, eye, look,
-- reach) -> took the blow? (`look` flat.)
Items.batProp = nil :: ((Player, Vector3, Vector3, number) -> boolean)?

-- Where a blow lands on `m` (a creature, a person): its root, else any part of it.
local function partOf(m: Model?): BasePart?
	if not m then
		return nil
	end
	local p = m:FindFirstChild("HumanoidRootPart") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	return if p and p:IsA("BasePart") then p else nil
end

-- The teacher within `range` in front of `r` (a killable one, Career's, is Minions' target first
-- and takes the blow there): a blow by hand doesn't even make him flinch (only a gun staggers
-- him: Monster's shot), but now he knows exactly where you are. True if the blow was his.
local function shrugOff(player: Player, r: BasePart, eye: Vector3, look: Vector3, range: number): boolean
	local hit = Game and Game.Monster and Game.Monster.nearest(r.Position)
	if not hit then
		return false
	end
	local _, _, mroot = hit.parts()
	if not mroot then
		return false
	end
	local offset = mroot.Position - r.Position
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local facing = if flat.Magnitude > 0.1 then look:Dot(flat.Unit) else 1
	if
		offset.Magnitude >= range + 2.5
		or facing <= 0.3
		or not Items.clearReach(player, eye, mroot.Parent, mroot.Position)
	then
		return false
	end
	Net.Event:FireAllClients("Sfx", "Slap", mroot.Position, { PlaybackSpeed = 0.32, Volume = 0.55 })
	Net.Event:FireClient(player, "Notify", "He didn't even flinch.", Color3.fromRGB(226, 220, 208))
	-- Only from the shared AI's own states: a night's custom ones (Rising, Frozen...)
	-- are scripted and mustn't be knocked out of their sequence.
	local state = hit.state()
	if state == "Patrol" or state == "Investigate" or state == "Search" or state == "Chase" or state == "Hunt" then
		hit.startChase(player)
	end
	return true
end

-- `look` is flat (who's in front of you); `aim` the camera's own, pitch and all (what you aimed at:
-- a pane above your head).
-- The bat across another player (one the gate let it land on: victimInFront): flat on their back
-- for Config.BatRagdollTime, no health off. True if it laid them flat.
local function batPlayer(player: Player, victim: Player, r: BasePart, look: Vector3): boolean
	local vr = root(victim)
	if not vr then
		return false
	end
	local push = Vector3.new(vr.Position.X - r.Position.X, 0, vr.Position.Z - r.Position.Z)
	push = if push.Magnitude > 0.1 then push.Unit else look
	if
		not Items.ragdoll(
			victim,
			push * Config.BatForce + Vector3.new(0, 26, 0),
			Config.BatRagdollTime,
			player.DisplayName,
			"Bat"
		)
	then
		return false
	end
	Net.Event:FireAllClients("BonkFx", vr.Position, player.DisplayName, victim.DisplayName)
	if Game and Game.Noise and player:GetAttribute("Status") == "Alive" then
		Game.Noise.emit(vr.Position, Config.Noise.Slap, "Bonk", player)
	end
	return true
end

local function swingBat(player: Player, look: Vector3, aim: Vector3?)
	local myRoot = root(player)
	if not myRoot then
		return
	end
	player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
	Net.Event:FireAllClients("Sfx", "Swing", myRoot.Position, { Volume = 0.3 })
	-- Land the hit as the bat comes round, not on the click.
	task.delay(0.12, function()
		if not canAct(player) or Items.equipped(player) ~= "Bat" then
			return
		end
		local r = root(player)
		if not r then
			return
		end
		-- (A town brawl, Career/Brawl: the blow's a rival's to take, off their health.)
		if Game and Game.Brawl and Game.Brawl.melee(player, "Bat", r, look, Config.BatRange) then
			return
		end
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		local eye = if head then head.Position else r.Position + Vector3.new(0, 1.5, 0)
		local function reaches(model: Instance?, part: BasePart?): boolean
			return model ~= nil and part ~= nil and Items.clearReach(player, eye, model, part.Position)
		end
		local victim = victimInFront(player, r, look, Config.BatRange, "bat")
		if victim and not reaches(victim.Character, root(victim)) then
			victim = nil -- (through a wall: no)
		end
		local inRound = player:GetAttribute("Status") == "Alive"
		local strong = tonicBat(player)
		-- Small enemies die to a couple of hits (server/Minions); prefer whichever is closer.
		if inRound and Game and Game.Minions then
			local minion, md = Game.Minions.inFront(r, look, Config.BatRange)
			if minion and not reaches(minion, partOf(minion)) then
				minion = nil
			end
			local vd = if victim then (root(victim) :: BasePart).Position - r.Position else nil
			if minion and (not vd or md <= vd.Magnitude) then
				Game.Minions.damage(minion, r.Position, if strong then CareerShared.Tonic.BatDamage else 1, player)
				Game.Noise.emit(r.Position, Config.Noise.Slap * 0.6, "Bonk", player)
				return
			end
		end
		-- A bystander (a night's harmless locals): down they go, and they'll complain about it.
		if Game and Game.Bystanders then
			local npc, nd = Game.Bystanders.inFront(r, look, Config.BatRange)
			if npc and not reaches(npc, partOf(npc)) then
				npc = nil
			end
			local vd = if victim then ((root(victim) :: BasePart).Position - r.Position).Magnitude else nil
			if npc and (not vd or nd <= vd) and strong and Game.Bystanders.kill then
				-- (the tonic: down for good, through the same kill a round is, so the night's hooks
				-- see who did it: the witnesses, the police, the count. A guard's partners see the
				-- blow first: Guards' onBonk.)
				local nr = npc:FindFirstChild("HumanoidRootPart") :: BasePart?
				local away = if nr
					then Vector3.new(nr.Position.X - r.Position.X, 0, nr.Position.Z - r.Position.Z)
					else look
				away = if away.Magnitude > 0.1 then away.Unit else look
				local push = away * 46 + Vector3.new(0, 24, 0)
				if npc:GetAttribute("Guard") ~= nil then
					Game.Bystanders.bonk(npc, r.Position, player, push)
				end
				if Game.Bystanders.kill(npc, r.Position, player, push) and Game.Noise then
					Game.Noise.emit(r.Position, Config.Noise.Slap, "Bonk", player)
				end
				return
			end
			if npc and (not vd or nd <= vd) then
				if Game.Bystanders.bonk(npc, r.Position, player) and inRound and Game.Noise then
					Game.Noise.emit(r.Position, Config.Noise.Slap, "Bonk", player)
				end
				return
			end
		end
		-- A body (anything killed this round): it takes the blow and thuds, just for the fun of it.
		if Game and Game.Minions and Game.Minions.bodyInFront then
			local body, bd = Game.Minions.bodyInFront(r, look, Config.BatRange)
			if body and not reaches(body, partOf(body)) then
				body = nil
			end
			local vd = if victim then ((root(victim) :: BasePart).Position - r.Position).Magnitude else nil
			if body and (not vd or bd <= vd) and Game.Minions.smackBody(body, r.Position, player) then
				return
			end
		end
		-- A bat doesn't even make him flinch (only a gun staggers him: Monster's shot), but now he knows
		-- exactly where you are.
		if inRound and not victim and shrugOff(player, r, eye, look, Config.BatRange) then
			return
		end
		-- Glass in the way (nobody this side of it): the bat goes through it (a night's panes:
		-- Items.batGlass; a storefront's takes two).
		if not victim and inRound and Items.batGlass then
			local pane, at = firstSolid(eye, (aim or look) * (Config.BatRange + 1))
			if aim and not (pane and CollectionService:HasTag(pane, PANE_TAG)) then
				pane, at = firstSolid(eye, look * (Config.BatRange + 1)) -- (or straight ahead)
			end
			if pane and at and CollectionService:HasTag(pane, PANE_TAG) then
				local ok, broke = pcall(Items.batGlass, pane, player, look * 30, at)
				if ok and broke ~= nil then
					return
				end
			end
		end
		-- A mailbox or a bin in front of you (a night's: Items.batProp): it takes the blow, and flies.
		if not victim and inRound and Items.batProp then
			local ok, took = pcall(Items.batProp, player, eye, look, Config.BatRange)
			if ok and took == true then
				return
			end
		end
		-- A car (one that wears: Career's): the bat dents it; past its hp, or on a dead engine, it
		-- goes up (FreeCar.weaponHit).
		if not victim and inRound and batCar(player, r, look) then
			return
		end
		if not victim then
			return
		end
		batPlayer(player, victim, r, look)
	end)
end

-- Bare hands -------------------------------------------------------------------------------------
-- Nothing in your hands (Config.Hands) and the click is a punch. Config.Punch has every number.
--   • A person (server/Bystanders: a resident, a guest, a guard, an officer): Bystanders.punch.
--     Punch.KnockOut punches, each within Punch.Window seconds of the one before, are the bat's
--     blow that knocks out; the ones before only make them flinch, and are a blow all the same to
--     whoever's watching (their onBonk, as the bat's). Never a kill, the nitrogen or not.
--   • A friend: the same count, then flat as the bat lays them (Items.ragdoll).
--   • A creature, the teacher (Minions.inFront / damage, the bat's own way in, so whatever being
--     hurt sets off is set off): Punch.Damage of the bat's damage, and a flinch (Punch.Flinch of
--     its knock and stagger), never a throw. One that can't be hurt shrugs it off, as the bat.
--   • A window (Items.batGlass, as the bat: Punch.Glass punches are one bat blow on it).
--   • Nothing else: a mailbox or a bin stays where it is (no Items.batProp), a car's not dented,
--     a body's left lying; a door, a safe, boards take nothing.
local PUNCH = Config.Punch
-- Punches that count so far: on a pane (toward one bat blow), and on a friend (toward flat).
local glassPunched: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
local friendPunched: { [Player]: { n: number, untilT: number } } = setmetatable({}, { __mode = "k" }) :: any

-- The hand's slap where a punch lands on something that isn't a Bystanders body (those have
-- their own: Bystanders.punch).
local function knuckles(at: Vector3)
	Net.Event:FireAllClients(
		"Sfx",
		"Slap",
		at,
		{ Volume = 0.7, PlaybackSpeed = 1.05, RollOffMinDistance = 5, RollOffMaxDistance = 70 }
	)
end

-- `look` flat, `aim` the camera's own: as swingBat's.
local function punch(player: Player, look: Vector3, aim: Vector3?)
	local myRoot = root(player)
	if not myRoot then
		return
	end
	player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
	-- (A miss is only this: a quiet whoosh, higher and shorter than the bat's.)
	Net.Event:FireAllClients("Sfx", "Swing", myRoot.Position, { Volume = PUNCH.Whoosh, PlaybackSpeed = 1.4 })
	task.delay(PUNCH.Land, function()
		if not canAct(player) or Items.equipped(player) ~= HANDS or player:GetAttribute("Ragdoll") then
			return
		end
		local r = root(player)
		if not r then
			return
		end
		-- (A town brawl, Career/Brawl: the punch is a rival's to take, off their health.)
		if Game and Game.Brawl and Game.Brawl.melee(player, "Punch", r, look, PUNCH.Range) then
			return
		end
		local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
		local eye = if head then head.Position else r.Position + Vector3.new(0, 1.5, 0)
		local function reaches(model: Instance?, part: BasePart?): boolean
			return model ~= nil and part ~= nil and Items.clearReach(player, eye, model, part.Position)
		end
		local range = PUNCH.Range
		local victim = victimInFront(player, r, look, range)
		if victim and not reaches(victim.Character, root(victim)) then
			victim = nil -- (through a wall: no)
		end
		local vd = if victim then ((root(victim) :: BasePart).Position - r.Position).Magnitude else nil
		local inRound = player:GetAttribute("Status") == "Alive"
		local noise = Game and Game.Noise
		-- A creature (the killable teacher among them): a little hurt, a flinch.
		if inRound and Game and Game.Minions then
			local minion, md = Game.Minions.inFront(r, look, range)
			if minion and not reaches(minion, partOf(minion)) then
				minion = nil
			end
			if minion and (not vd or md <= vd) then
				local bat = if tonicBat(player) then CareerShared.Tonic.BatDamage else 1
				local at = partOf(minion)
				if at then
					knuckles(at.Position)
				end
				Game.Minions.damage(
					minion,
					r.Position,
					bat * PUNCH.Damage,
					player,
					{ source = "Punch", flinch = PUNCH.Flinch }
				)
				if noise then
					noise.emit(r.Position, Config.Noise.Slap * 0.6 * PUNCH.Noise, "Bonk", player)
				end
				return
			end
		end
		-- A person: a flinch, a flinch, and out.
		if Game and Game.Bystanders and Game.Bystanders.punch then
			local npc, nd = Game.Bystanders.inFront(r, look, range)
			if npc and not reaches(npc, partOf(npc)) then
				npc = nil
			end
			if npc and (not vd or nd <= vd) then
				local landed, out = Game.Bystanders.punch(npc, r.Position, player, PUNCH.KnockOut, PUNCH.Window)
				if landed and inRound and noise then
					noise.emit(r.Position, Config.Noise.Slap * (if out then 1 else PUNCH.Noise), "Bonk", player)
				end
				return
			end
		end
		if inRound and not victim and shrugOff(player, r, eye, look, range) then
			return
		end
		-- Glass in the way (nobody this side of it): as the bat's blow on it, Punch.Glass punches a blow.
		if not victim and inRound and Items.batGlass then
			local pane, at = firstSolid(eye, (aim or look) * (range + 1))
			if aim and not (pane and CollectionService:HasTag(pane, PANE_TAG)) then
				pane, at = firstSolid(eye, look * (range + 1)) -- (or straight ahead)
			end
			if pane and at and CollectionService:HasTag(pane, PANE_TAG) then
				local n = (glassPunched[pane] or 0) + 1
				if n < PUNCH.Glass then
					glassPunched[pane] = n
					knuckles(at)
					return
				end
				glassPunched[pane] = nil
				local ok, broke = pcall(Items.batGlass, pane, player, look * 30, at)
				if ok and broke ~= nil then
					return
				end
			end
		end
		if not victim then
			return
		end
		if Dodge.refuse(victim, "Punch") then
			return -- (mid dodge roll, server/Dodge: it missed, and isn't one of the three)
		end
		-- A friend: the count is theirs (whoever's punching), then flat as the bat lays them.
		local vr = root(victim) :: BasePart
		local t = os.clock()
		local had = friendPunched[victim]
		local n = (if had and t < had.untilT then had.n else 0) + 1
		knuckles(vr.Position)
		if n < PUNCH.KnockOut then
			friendPunched[victim] = { n = n, untilT = t + PUNCH.Window }
			if noise and inRound then
				noise.emit(vr.Position, Config.Noise.Slap * PUNCH.Noise, "Bonk", player)
			end
			return
		end
		friendPunched[victim] = nil
		local push = Vector3.new(vr.Position.X - r.Position.X, 0, vr.Position.Z - r.Position.Z)
		push = if push.Magnitude > 0.1 then push.Unit else look
		if
			Items.ragdoll(
				victim,
				push * Config.BatForce + Vector3.new(0, 26, 0),
				Config.BatRagdollTime,
				player.DisplayName,
				"Punch"
			)
		then
			Net.Event:FireAllClients("BonkFx", vr.Position, player.DisplayName, victim.DisplayName, "Punch")
			if noise and inRound then
				noise.emit(vr.Position, Config.Noise.Slap, "Bonk", player)
			end
		end
	end)
end

-- Studio (`night career hands [put|punch]`): what's in `player`'s hands, and how the nearest person
-- stands: how far, the punches on them that still count, on their feet or not. `put`: empty hands
-- now (as the square's own key again). `punch`: that person takes a punch from `player` wherever
-- they're facing (Bystanders.punch itself: no reach, no aim), and the line says what it did.
-- `batme`: a crew mate's bat laid across you where you stand (a test place has one player: the
-- gate's asked as `night career harm "mate on"` has it asked, your own blow as a mate's), and
-- the line says whether it was spared or laid you flat.
function Items.debugHands(player: Player, arg: any): string
	local what = if typeof(arg) == "string" then string.lower(arg) else ""
	if what == "put" then
		Items.equip(player, HANDS)
	elseif what == "batme" then
		local r = root(player)
		if not RunService:IsStudio() or not r then
			return "batme: Studio only, and with a body"
		elseif Game and Game.Brawl and Game.Brawl.on() then
			-- (victimInFront's own first line: nobody is laid flat by a bat while a brawl is on.)
			return "batme: spared · a town brawl: the bat is a weapon there, off a rival's health"
		elseif Harm.spares(player, player, "bat") then
			return "batme: spared · a mate's bat is nothing to you here"
		end
		local flat = batPlayer(player, player, r, r.CFrame.LookVector)
		return if flat
			then string.format("batme: it landed · flat for %.1fs", Config.BatRagdollTime)
			else "batme: the gate let it land, but you weren't laid flat (in a seat, mid roll, down, or just got up)"
	end
	local held = Items.equipped(player)
	local line = string.format(
		"in hand: %s%s · %g to knock out, %gs between · reach %g",
		held,
		if held == HANDS then " (nothing)" else "",
		PUNCH.KnockOut,
		PUNCH.Window,
		PUNCH.Range
	)
	local r = root(player)
	local B = Game and Game.Bystanders
	if not r or not B or not B.punched then
		return line
	end
	local best: Model?, bestD = nil, math.huge
	for model, part in B.shootable() do
		local d = (part.Position - r.Position).Magnitude
		if d < bestD then
			best, bestD = model, d
		end
	end
	if not best then
		return line .. " · nobody about"
	end
	local did = ""
	if what == "punch" then
		local landed, out = B.punch(best, r.Position, player, PUNCH.KnockOut, PUNCH.Window)
		did = if out then " · that one knocked them out" elseif landed then " · it landed" else " · it didn't land"
	end
	local n, left = B.punched(best)
	return string.format(
		"%s · nearest: %s, %.1f studs, %s, punched %d of %g%s%s",
		line,
		tostring(best:GetAttribute("Bystander") or best.Name),
		bestD,
		if B.isDead(best)
			then "dead"
			elseif B.isStaggered(best) then "knocked over"
			elseif B.isDown(best) then "out cold"
			else "on their feet",
		n,
		PUNCH.KnockOut,
		if n > 0 then string.format(" (%.1fs left)", left) else "",
		did
	)
end

-- `lookValue` is the client's camera look; `originValue` its camera position (only the guns
-- use it, server/Gun).
function Items.use(player: Player, lookValue: any, originValue: any)
	if not canAct(player) or player:GetAttribute("Ragdoll") or player:GetAttribute("CarryingHeavy") == true then
		return -- (Career's heavy carry: both hands on it; the click throws it, client Carry)
	end
	local item = Items.equipped(player)
	local t = os.clock()
	if item == "Bat" or item == HANDS then
		-- (Config.BatCooldown less the network's slack, as the guns': a spammed swing isn't lost.
		-- Bare hands: Config.Punch.Cooldown, the same way.)
		if (lastUse[player] or 0) + Config.serverGap(item) > t then
			return
		end
		lastUse[player] = t
		local r = root(player)
		local look = if r then r.CFrame.LookVector else Vector3.zAxis
		-- The client sends its camera look (first person turns the body with it anyway);
		-- only trust a sane unit vector.
		local aim: Vector3? = nil
		if typeof(lookValue) == "Vector3" and lookValue.Magnitude > 0.5 and lookValue.Magnitude < 1.5 then
			look = lookValue
			aim = lookValue.Unit
		end
		look = Vector3.new(look.X, 0, look.Z)
		look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
		if item == HANDS then
			punch(player, look, aim)
		else
			swingBat(player, look, aim)
		end
	elseif item == "Slap" and Game and Game.Trolls then
		Game.Trolls.use(player, "Slap", lookValue)
	elseif Config.Guns[item] and Game and Game.Gun then
		-- (It checks the rest itself: owned, rounds, its own cooldown.)
		Game.Gun.use(player, item, lookValue, originValue)
	elseif useHandlers[item] and Items.has(player, item) then
		local info = Config.Items[item]
		-- (Its Cooldown; a weapon's, like Career's axe, less the network's slack: Config.serverGap.)
		local cooldown = Config.serverGap(item)
		if (lastUse[player] or 0) + cooldown > t then
			return
		end
		lastUse[player] = t
		local look = Vector3.zAxis
		if typeof(lookValue) == "Vector3" and lookValue.Magnitude > 0.5 and lookValue.Magnitude < 1.5 then
			look = lookValue.Unit
		end
		if info and info.Swing then
			player:SetAttribute("Swings", (player:GetAttribute("Swings") or 0) + 1)
		end
		local ok, err = pcall(useHandlers[item], player, look)
		if not ok then
			warn("[Items] use failed:", item, err)
		end
	end
end

-- A candy bar: eaten on the spot, it gives back Config.SnackHeal health and all your stamina (the
-- client refills it on "Stamina"). Unhurt and rested, it keeps. The wrapper's crinkle is about as
-- loud as a footstep.
local lastRun: { [Player]: number } = {} -- when each survivor last stopped (or was) running

useHandlers.Snack = function(player: Player)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = root(player)
	if not h or not r or h.Health <= 0 then
		return
	end
	-- (It heals and gives you your wind back, so it's worth eating mid-chase even unhurt.)
	local winded = player:GetAttribute("Sprinting") == true or os.clock() - (lastRun[player] or -math.huge) < 8
	if h.Health >= h.MaxHealth - 1 and not winded then
		Net.Event:FireClient(player, "Notify", "You're not hurt. Keep it for later.", Color3.fromRGB(190, 184, 172))
		return
	end
	if not Items.take(player, "Snack") then
		return
	end
	h.Health = math.min(h.MaxHealth, h.Health + Config.SnackHeal)
	Net.Event:FireClient(player, "Stamina")
	Net.Event:FireAllClients("Sfx", "SnackWrapper", r, { Volume = 0.45 })
	task.delay(0.45, function()
		if r.Parent then
			Net.Event:FireAllClients("Sfx", "SnackEat", r, { Volume = 0.6 })
		end
	end)
	if Game and Game.Noise then
		Game.Noise.emit(r.Position, 6, "Eat", player)
	end
end

-- If the equipped item is used up or dropped, go back to the flashlight (with none on you, to
-- empty hands: Items.equip). Empty hands stay empty.
local function watch(player: Player)
	player:GetAttributeChangedSignal("Sprinting"):Connect(function()
		lastRun[player] = os.clock()
	end)
	player.AncestryChanged:Connect(function()
		if not player.Parent then
			lastRun[player] = nil
		end
	end)
	for _, item in Config.ItemOrder do
		local attr = Config.itemAttr(item)
		local kit = Config.Items[item] and Config.Items[item].Kit -- (left at base: out of your hands too)
		for _, a in if kit then { attr, kit } else { attr } do
			player:GetAttributeChangedSignal(a):Connect(function()
				if not Items.has(player, Items.equipped(player)) then
					Items.equip(player, "Flashlight")
				end
			end)
		end
	end
end

function Items.onRequest(player: Player, action: string, value: any, extra: any)
	if action == "Equip" then
		if player:GetAttribute("Ragdoll") then
			return
		end
		Items.equip(player, value)
	elseif action == "Use" then
		Items.use(player, value, extra)
	end
end

function Items.init(game_)
	Game = game_
	pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(RAGDOLL_GROUP) then
			PhysicsService:RegisterCollisionGroup(RAGDOLL_GROUP)
		end
		PhysicsService:CollisionGroupSetCollidable(RAGDOLL_GROUP, RAGDOLL_GROUP, false)
	end)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	Players.PlayerRemoving:Connect(function(p)
		lastUse[p] = nil
		ragdollUntil[p] = nil
		friendPunched[p] = nil
	end)
end

return Items
