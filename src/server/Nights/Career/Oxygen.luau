-- ModuleScript → Server.Nights.Career.Oxygen
-- 100% oxygen (docs/CAREER.md, "As built (oxygen, demolition)"): bought gear (Shared.Gear
-- "Oxygen", a consumable: a pack of five a buy, ten at most), held as the hotbar's CareerOxygen.
--   • The breath: a click with the canister in hand spends one (Game.CareerGear.spend), on a job
--     only. The mask goes on over your face (a clear cup, its seal, the valve and the tube hanging
--     from it, the strap round the back of your head), the valve's click and a long hiss of gas, a
--     breath in; your hands start to glow, and the flashlight's back in them (the next click's
--     fire, not another canister). Player attrs: CareerOxygenAt = when (your feet leave the ground
--     Shared.Oxygen.Breath later), CareerOxygenUntil = when it's over (Time on top of that). A
--     breath while it's on starts the Time again from now, never more.
--   • The flight is the client's (client Career/Oxygen: LinearVelocity / AlignOrientation on your
--     root, where you look). Server Career/Body never counts it a fall (Shared.oxygenActive); worn
--     off up there, it does.
--   • Fire from the fingertips: while it's on (past the breath), the client's click is a "Drive"
--     { career = "Oxygen", fire = true, look, origin, head, hand }, Cooldown apart. A fireball from
--     your hand to the crosshair, BoltSpeed along Gun.cast's path (through players and anything you'd
--     walk through; each pane on the way breaks as it gets there), drawn by every other client
--     ("CareerBolt", client Career/Arms; yours at the click). Where it lands: a blast (Grenades.explode,
--     scale Blast: creatures and people hurt, players flung, but you never by your own), the house
--     there torn apart (Career/Demolish), a car struck takes CAR_DAMAGE (Gun.carHit), and fire on the
--     floor under it and round it (Flame.spill), creatures close by alight (Flame.igniteNear).
--   • It's over (the attrs, the mask, the glow gone) when the time's up, when you die, are downed,
--     respawn or leave, when the job ends (the phase off Heist, clear, stop), and between jobs.
--   Debug: `career oxygen [n]` (n canisters, 3 by default) · `career fly [off]` (a breath on the
--   house, anywhere in Career: no canister spent; `off` ends it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local Handling = require(script.Parent.Handling)

local Oxygen = {}

local O = Shared.Oxygen
local ITEM = "CareerOxygen"
local GEAR = "Oxygen"
local MASK = "CareerOxygenMask"
local GLOW = "CareerOxygenGlow"
local WINDOW_TAG = "CareerWindow"
local QUIET = Color3.fromRGB(220, 212, 196)
local CAR_DAMAGE = 45 -- a fireball into a car (FreeCar.weaponHit: a few of them and it goes up)
local FIRE_SLACK = 0.08 -- s off the cooldown (the network's jitter)
local FIRE_NOISE = 40 -- Noise "Flame" where it leaves your hand (the blast's own is Grenades')
local IGNITE_RADIUS = 6
local IGNITE_DAMAGE = 2
local EXTRA_FIRES = { 0.6, 0.3 } -- a second patch's chance, and then a third
local SPATTER = { 5.2, 6 } -- studs out (Config.Flame.PatchMerge is 5)
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local BLOCKED = { "Ragdoll", "CareerDowned", "Hidden", "InCutscene", "Grabbed", "Riding", "FreeCarSeat", "Crawling" }
local GREEN = Color3.fromRGB(46, 128, 78)
local WHITE = Color3.fromRGB(232, 232, 226)
local CLEAR = Color3.fromRGB(214, 232, 224)
local STEEL = Color3.fromRGB(150, 152, 156)
local STRAP = Color3.fromRGB(28, 28, 30)
local GLOW_COLOR = Color3.fromRGB(255, 150, 70)

type Dose = { untilT: number, token: number, free: boolean }

local Game: any = nil
local inited = false
local job = 0 -- (a job's start and end: fireballs still in the air land on nothing)
local gs = Net.gameState()
local rng = Random.new()
local doses: { [Player]: Dose } = {}
local lastFire: { [Player]: number } = {}
local lastSaid: { [Player]: number } = {}
local doseToken = 0

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true
groundParams.IgnoreWater = false

local function sibling(name: string): any?
	local mod = script.Parent:FindFirstChild(name)
	if not mod then
		return nil
	end
	local ok, m = pcall(require, mod)
	return if ok and typeof(m) == "table" then m else nil
end

local function inCareer(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

local function heist(): boolean
	return inCareer() and gs:GetAttribute("CareerPhase") == "Heist"
end

local function alive(p: Player): boolean
	return p.Parent ~= nil and Game ~= nil and Game.Survivors ~= nil and Game.Survivors.isAlive(p)
end

local function blocked(p: Player): boolean
	for _, a in BLOCKED do
		if p:GetAttribute(a) then
			return true
		end
	end
	local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
	return h == nil or h.SeatPart ~= nil
end

local function say(p: Player, text: string)
	local t = os.clock()
	if t - (lastSaid[p] or -99) < 2.5 then
		return
	end
	lastSaid[p] = t
	Net.Event:FireClient(p, "Notify", text, QUIET)
end

local function sfx(name: string, at: Vector3 | Instance, props: { [string]: any }?)
	Net.Event:FireAllClients("Sfx", name, at, props)
end

local function characters(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

local function handsOf(c: Model): { BasePart }
	local list = {}
	for _, name in { "LeftHand", "RightHand", "Left Arm", "Right Arm" } do
		local h = c:FindFirstChild(name)
		if h and h:IsA("BasePart") then
			table.insert(list, h)
		end
	end
	return list
end

-- The mask on your face ---------------------------------------------------------------------------------

-- A clear cup over the nose and mouth, its green seal, the valve and the tube hanging off it, and
-- the strap round the back of the head. Welded with AccessoryWeld: torn apart, it stays on the head
-- like a hat (Survivors.ripApart spares those).
local function buildMask(head: BasePart): Model
	local model = Instance.new("Model")
	model.Name = MASK
	-- (R6's head part is wider than the head looks.)
	local hs = Vector3.new(math.min(head.Size.X, 1.4), head.Size.Y, math.min(head.Size.Z, 1.4))
	local front = -hs.Z / 2
	local y = -hs.Y * 0.2
	local function piece(
		name: string,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		if shape then
			p.Shape = shape
		end
		p.Size = size
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CFrame = head.CFrame * at
		local w = Instance.new("Weld")
		w.Name = "AccessoryWeld"
		w.Part0 = head
		w.Part1 = p
		w.C0 = at
		w.Parent = p
		p.Parent = model
		return p
	end
	local forward = CFrame.Angles(0, math.rad(90), 0) -- (a cylinder's X along the face's -Z)
	local down = CFrame.Angles(0, 0, math.rad(90)) -- (...and along Y)
	local seal = piece(
		"Seal",
		Vector3.new(0.06, 0.56, 0.56),
		CFrame.new(0, y, front - 0.03) * forward,
		GREEN,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	seal.Transparency = 0.15
	local cup = piece(
		"Cup",
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(0, y, front - 0.12),
		CLEAR,
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	cup.Transparency = 0.45
	piece(
		"Valve",
		Vector3.new(0.14, 0.17, 0.17),
		CFrame.new(0, y - 0.03, front - 0.4) * forward,
		WHITE,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	piece(
		"Port",
		Vector3.new(0.12, 0.1, 0.1),
		CFrame.new(0, y - 0.14, front - 0.42) * down,
		GREEN,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	local tube = piece(
		"Tube",
		Vector3.new(1.1, 0.08, 0.08),
		CFrame.new(0, y - 0.74, front - 0.4) * CFrame.Angles(math.rad(-8), 0, 0) * down,
		CLEAR,
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	)
	tube.Transparency = 0.3
	for _, side in { -1, 1 } do
		piece(
			if side < 0 then "StrapLeft" else "StrapRight",
			Vector3.new(0.04, 0.07, hs.Z * 0.92),
			CFrame.new(side * (hs.X / 2 + 0.02), y + hs.Y * 0.08, 0.02),
			STRAP,
			Enum.Material.Fabric
		)
	end
	piece(
		"StrapBack",
		Vector3.new(hs.X + 0.06, 0.07, 0.04),
		CFrame.new(0, y + hs.Y * 0.14, hs.Z / 2 + 0.02),
		STRAP,
		Enum.Material.Fabric
	)
	model.PrimaryPart = seal
	model.Parent = head.Parent
	return model
end

-- A soft orange light and a lick of flame at each hand's fingertips.
local function glowOn(c: Model)
	for _, hand in handsOf(c) do
		if hand:FindFirstChild(GLOW) then
			continue
		end
		local att = Instance.new("Attachment")
		att.Name = GLOW
		att.Position = Vector3.new(0, -hand.Size.Y / 2, 0)
		local light = Instance.new("PointLight")
		light.Color = GLOW_COLOR
		light.Range = 8
		light.Brightness = 1.4
		light.Shadows = false
		light.Parent = att
		local fire = Instance.new("ParticleEmitter")
		fire.Texture = FIRE_TEX
		fire.Color = ColorSequence.new(Color3.fromRGB(255, 214, 150), Color3.fromRGB(220, 80, 24))
		fire.LightEmission = 1
		fire.LightInfluence = 0
		fire.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32),
			NumberSequenceKeypoint.new(1, 0),
		})
		fire.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		fire.Lifetime = NumberRange.new(0.25, 0.45)
		fire.Rate = 22
		fire.Speed = NumberRange.new(0.4, 1.2)
		fire.SpreadAngle = Vector2.new(30, 30)
		fire.Acceleration = Vector3.new(0, 3, 0)
		fire.Rotation = NumberRange.new(0, 360)
		fire.RotSpeed = NumberRange.new(-90, 90)
		fire.Parent = att
		att.Parent = hand
	end
end

local function dressDown(c: Model?)
	if not c then
		return
	end
	local m = c:FindFirstChild(MASK)
	if m then
		m:Destroy()
	end
	for _, hand in handsOf(c) do
		local g = hand:FindFirstChild(GLOW)
		if g then
			g:Destroy()
		end
	end
end

local function dressUp(c: Model?)
	local head = c and c:FindFirstChild("Head")
	if not c or not head or not head:IsA("BasePart") then
		return
	end
	local have = c:FindFirstChild(MASK)
	local seal = have and have:FindFirstChild("Seal")
	local weld = seal and seal:FindFirstChild("AccessoryWeld") :: Weld?
	if not weld or weld.Part0 ~= head then
		if have then
			have:Destroy()
		end
		buildMask(head)
	end
	glowOn(c)
end

-- The dose -------------------------------------------------------------------------------------------

local function endDose(p: Player)
	doses[p] = nil
	if p:GetAttribute("CareerOxygenUntil") ~= nil then
		p:SetAttribute("CareerOxygenUntil", nil)
	end
	if p:GetAttribute("CareerOxygenAt") ~= nil then
		p:SetAttribute("CareerOxygenAt", nil)
	end
	dressDown(p.Character)
end

local function endAll()
	for p in doses do
		endDose(p)
	end
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("CareerOxygenUntil") ~= nil or p:GetAttribute("CareerOxygenAt") ~= nil then
			endDose(p)
		end
	end
end

-- A breath: the mask on, the gas, Time from when your feet leave the ground (from now again, when
-- it's on already).
local function breathe(p: Player, free: boolean)
	local now = workspace:GetServerTimeNow()
	local was = doses[p] ~= nil and Shared.oxygenActive(p)
	local at = p:GetAttribute("CareerOxygenAt")
	local untilT
	if was and typeof(at) == "number" then
		untilT = math.max(now, at + O.Breath) + O.Time
	else
		untilT = now + O.Breath + O.Time
		p:SetAttribute("CareerOxygenAt", now)
	end
	doseToken += 1
	local d: Dose = { untilT = untilT, token = doseToken, free = free or (doses[p] ~= nil and doses[p].free) }
	doses[p] = d
	p:SetAttribute("CareerOxygenUntil", untilT)
	dressUp(p.Character)
	local c = p.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	if head then
		-- (the valve, the gas into the mask, a long breath in, and out: close by only)
		sfx("CareerOxygenValve", head, { Volume = 0.35, PlaybackSpeed = 0.8, RollOffMaxDistance = 30 })
		task.delay(0.12, function()
			if head.Parent and doses[p] == d then
				sfx("CareerOxygenHiss", head, {
					Volume = 0.42,
					PlaybackSpeed = 0.55,
					RollOffMaxDistance = 40,
					PlaybackRegionsEnabled = true,
					PlaybackRegion = NumberRange.new(0, 1.35),
				})
			end
		end)
		task.delay(0.3, function()
			if head.Parent and doses[p] == d then
				sfx("CareerOxygenInhale", head, { Volume = 0.32, PlaybackSpeed = 0.78, RollOffMaxDistance = 25 })
			end
		end)
		task.delay(O.Breath, function()
			if head.Parent and doses[p] == d then
				sfx("CareerOxygenExhale", head, { Volume = 0.28, PlaybackSpeed = 0.9, RollOffMaxDistance = 25 })
			end
		end)
	end
	task.delay(untilT - now + 0.25, function()
		if doses[p] == d then
			endDose(p)
		end
	end)
end

-- The hotbar's canister clicked (server Items' use).
local function use(player: Player, _look: Vector3)
	if not inCareer() then
		return
	end
	if not heist() then
		say(player, "Save it for a job.")
		return
	end
	if not alive(player) or blocked(player) then
		return
	end
	local gear = Game and Game.CareerGear
	local spend = if gear and typeof(gear.spend) == "function" then gear.spend else Shared.spend
	if not spend(player, GEAR) then
		say(player, "No oxygen left.")
		return
	end
	breathe(player, false)
	-- (Your hands empty for the fire: the next click mustn't spend another canister.)
	if Game.Items and typeof(Game.Items.equip) == "function" then
		Game.Items.equip(player, "Flashlight")
	end
end

-- The canister in your hand: white, a green shoulder, the valve and the regulator with its gauge,
-- the tube coming off it and the mask hanging on the end.
local function buildCanister(character: Model, hand: BasePart, isR6: boolean)
	local Items = Game and Game.Items
	if not Items or not Items.prop then
		return
	end
	local grip = if isR6 then CFrame.new(0, -1.05, -0.1) else CFrame.new(0, -0.3, -0.1)
	local _, piece = Items.prop(character, ITEM, hand, grip)
	local up = Items.UP or CFrame.identity
	local cyl = Enum.PartType.Cylinder
	piece("Body", Vector3.new(1.45, 0.42, 0.42), up * CFrame.new(-0.12, 0, 0), WHITE, Enum.Material.SmoothPlastic, cyl)
	piece(
		"Shoulder",
		Vector3.new(0.26, 0.425, 0.425),
		up * CFrame.new(0.66, 0, 0),
		GREEN,
		Enum.Material.SmoothPlastic,
		cyl
	)
	piece(
		"Dome",
		Vector3.new(0.42, 0.42, 0.42),
		up * CFrame.new(0.78, 0, 0),
		GREEN,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Ball
	)
	piece("Base", Vector3.new(0.06, 0.43, 0.43), up * CFrame.new(-0.84, 0, 0), STEEL, Enum.Material.Metal, cyl)
	piece("Valve", Vector3.new(0.2, 0.16, 0.16), up * CFrame.new(1.02, 0, 0), STEEL, Enum.Material.Metal, cyl)
	piece("Regulator", Vector3.new(0.2, 0.22, 0.24), up * CFrame.new(1.2, 0, 0), STEEL, Enum.Material.Metal)
	piece(
		"Gauge",
		Vector3.new(0.05, 0.2, 0.2),
		up * CFrame.new(1.2, 0, -0.14) * CFrame.Angles(0, math.rad(90), 0),
		WHITE,
		Enum.Material.SmoothPlastic,
		cyl
	)
	piece("Knob", Vector3.new(0.08, 0.2, 0.2), up * CFrame.new(1.35, 0, 0), GREEN, Enum.Material.SmoothPlastic, cyl)
	local tube = piece(
		"Tube",
		Vector3.new(1.05, 0.07, 0.07),
		up * CFrame.new(0.68, 0.28, 0) * CFrame.Angles(0, 0, math.rad(-6)),
		CLEAR,
		Enum.Material.Glass,
		cyl
	)
	tube.Transparency = 0.3
	local cup = piece(
		"Mask",
		Vector3.new(0.38, 0.38, 0.38),
		up * CFrame.new(0.1, 0.36, 0),
		CLEAR,
		Enum.Material.Glass,
		Enum.PartType.Ball
	)
	cup.Transparency = 0.45
	piece(
		"MaskSeal",
		Vector3.new(0.05, 0.42, 0.42),
		up * CFrame.new(0.1, 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
		GREEN,
		Enum.Material.SmoothPlastic,
		cyl
	)
end

-- Fire from the fingertips -----------------------------------------------------------------------------

local function refreshGround()
	local skip = characters()
	for _, name in { "Minions", "Flames" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(skip, f)
		end
	end
	local B = Game and Game.Bystanders
	if B then
		for model in B.shootable() do
			table.insert(skip, model)
		end
	end
	groundParams.FilterDescendantsInstances = skip
end

-- The floor under `at` (stepped off a wall it struck first), nil over nothing within 16 or water.
local function groundUnder(at: Vector3, normal: Vector3?): Vector3?
	local start = at + (if normal then normal * 0.8 else Vector3.zero) + Vector3.new(0, 0.6, 0)
	local r = workspace:Raycast(start, Vector3.new(0, -16, 0), groundParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

-- `dist` from a floor point toward `angle`, on the floor there and this side of any wall.
local function spotFrom(center: Vector3, angle: number, dist: number): Vector3?
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local lift = Vector3.new(0, 1.2, 0)
	if workspace:Raycast(center + lift, dir * dist, groundParams) then
		return nil
	end
	local r = workspace:Raycast(center + lift + dir * dist, Vector3.new(0, -4, 0), groundParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

-- The fireball gets there (`hit`: Gun.cast's, nil for open air at the end of its range).
local function land(player: Player, at: Vector3, hit: any, look: Vector3)
	local normal = if hit then hit.normal else -look
	local centre = at + normal * 0.6
	if hit and hit.kind == "Car" and Game.Gun and typeof(Game.Gun.carHit) == "function" then
		Game.Gun.carHit(hit.part, CAR_DAMAGE, player)
	end
	local Grenades = Game.Grenades or sibling("Grenades")
	if Grenades and typeof(Grenades.explode) == "function" then
		local ok, err = pcall(Grenades.explode, centre, player, { scale = O.Blast, spare = { player } })
		if not ok then
			warn("[Career/Oxygen] the blast failed:", err)
		end
	end
	if not hit then
		return -- (in the air: the blast and nothing more)
	end
	local Demolish = sibling("Demolish")
	if Demolish and typeof(Demolish.blast) == "function" then
		local ok, err = pcall(Demolish.blast, centre, player, { radius = O.DemolishRadius })
		if not ok then
			warn("[Career/Oxygen] the demolition failed:", err)
		end
	end
	local F = Game.Flame
	if not F then
		return
	end
	refreshGround()
	local ground = groundUnder(at, normal)
	if ground then
		if typeof(F.spill) == "function" then
			F.spill(ground, player)
			local a = rng:NextNumber(0, math.pi * 2)
			for i, chance in EXTRA_FIRES do
				if rng:NextNumber() >= chance then
					break
				end
				local spot = spotFrom(ground, a + (i - 1) * 2.4, rng:NextNumber(SPATTER[1], SPATTER[2]))
				if spot then
					F.spill(spot, player, { glow = 0 })
				end
			end
		elseif typeof(F.patch) == "function" then
			F.patch(ground, player)
		end
	end
	if typeof(F.igniteNear) == "function" then
		local struck = (hit.kind == "Minion" or hit.kind == "Monster") and hit.who or nil
		F.igniteNear(centre, IGNITE_RADIUS, player, { damage = IGNITE_DAMAGE, hit = struck })
	end
end

local function vec(v: any): Vector3?
	return if typeof(v) == "Vector3" and v.X == v.X and v.Y == v.Y and v.Z == v.Z then v else nil
end

-- { career = "Oxygen", fire = true, look, origin (the camera), head, hand }: a fireball.
local function fire(player: Player, value: { [string]: any })
	local d = doses[player]
	if not d or not Shared.oxygenActive(player) or not Game then
		return
	end
	local now = workspace:GetServerTimeNow()
	local at = player:GetAttribute("CareerOxygenAt")
	if typeof(at) == "number" and now < at + O.Breath - 0.3 then
		return -- (still breathing in)
	end
	if not alive(player) or blocked(player) or (not d.free and not heist()) then
		return
	end
	local equipped = if Game.Items then Game.Items.equipped(player) else "Flashlight"
	if Config.Guns[equipped] then
		return -- (a gun in hand: it's the gun that fires)
	end
	local t = os.clock()
	if t - (lastFire[player] or -99) < math.max(O.ClickGap - FIRE_SLACK, O.ClickGap * 0.6) then
		return
	end
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c or not head or not root then
		return
	end
	local look = vec(value.look)
	if not look or look.Magnitude < 0.5 or look.Magnitude > 1.5 then
		return
	end
	look = look.Unit
	lastFire[player] = t
	-- Where you are on your own screen (you fly fast: the server's copy lags behind it).
	local slack = 6 + root.AssemblyLinearVelocity.Magnitude * 0.35
	local headAt = head.Position
	local clientHead = vec(value.head)
	if clientHead and (clientHead - headAt).Magnitude < slack then
		headAt = clientHead
	end
	-- (The camera's ray through the head, as Gun.use: the fire lands on the crosshair.)
	local from = headAt
	local origin = vec(value.origin)
	if origin and (origin - headAt).Magnitude < 24 then
		local onRay = origin + look * math.max(0, (headAt - origin):Dot(look))
		if (onRay - headAt).Magnitude < 1.5 then
			from = onRay
		end
	end
	local hands = handsOf(c)
	local handAt = if hands[1] then hands[1].Position + (headAt - head.Position) else headAt
	local clientHand = vec(value.hand)
	if clientHand and (clientHand - headAt).Magnitude < 5 then
		handAt = clientHand
	end
	local G = Game.Gun
	if not G or typeof(G.cast) ~= "function" then
		return
	end
	local panes: { { pane: BasePart, d: number } } = {}
	local hit = G.cast(player, from, look * O.Range, {
		ignore = characters(),
		glass = function(part: BasePart, p: Vector3): boolean
			if CollectionService:HasTag(part, WINDOW_TAG) and not Handling.isBroken(part) then
				table.insert(panes, { pane = part, d = (p - from).Magnitude })
				return true -- (it breaks as the fireball gets there, below)
			end
			return false
		end,
	})
	local to = if hit then hit.position else from + look * O.Range
	local speed = math.max(O.BoltSpeed, 1)
	for _, p in Players:GetPlayers() do
		if p ~= player then
			Net.Event:FireClient(p, "CareerBolt", player, handAt, to, speed)
		end
	end
	if Game.Noise then
		Game.Noise.emit(handAt, FIRE_NOISE, "Flame", player)
	end
	local mine = job
	for _, p in panes do
		task.delay(p.d / speed, function()
			if mine == job and p.pane.Parent and not Handling.isBroken(p.pane) then
				pcall(Handling.breakWindow, p.pane, player, look * 60)
			end
		end)
	end
	task.delay((to - handAt).Magnitude / speed, function()
		if mine ~= job then
			return
		end
		local ok, err = pcall(land, player, to, hit, look)
		if not ok then
			warn("[Career/Oxygen] a fireball's landing failed:", err)
		end
	end)
end

-- Hooks -------------------------------------------------------------------------------------------------

function Oxygen.init(game_: any, _out: any?, _ctx: any?)
	if inited then
		return
	end
	inited = true
	Game = game_
	local items = Game.Items
	if items and items.registerUse then
		items.registerUse(ITEM, use)
	end
	if items and items.registerProp and items.prop then
		items.registerProp(ITEM, buildCanister)
	end
	Players.PlayerRemoving:Connect(function(p)
		doses[p], lastFire[p], lastSaid[p] = nil, nil, nil
	end)
	-- The keeper: a dose ends with the job, a fall to the floor (downed), or a life; a new head (a
	-- late avatar) gets its mask again.
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(function()
				local now = workspace:GetServerTimeNow()
				for p, d in doses do
					local over = p.Parent == nil
						or now > d.untilT + 0.2
						or not inCareer()
						or (not d.free and not heist())
						or not alive(p)
						or p:GetAttribute("CareerDowned") == true
					if over then
						endDose(p)
					else
						dressUp(p.Character)
					end
				end
			end)
			if not ok then
				warn("[Career/Oxygen] keeper:", err)
			end
		end
	end)
end

function Oxygen.start(_out: any?)
	job += 1
	endAll()
end

function Oxygen.clear()
	job += 1
	endAll()
end

function Oxygen.stop()
	Oxygen.clear()
end

function Oxygen.onPlayerDied(player: Player, _pos: any?)
	endDose(player)
end

function Oxygen.onPlayerRespawned(player: Player)
	endDose(player)
end

function Oxygen.onRequest(player: Player, value: any): boolean?
	if typeof(value) ~= "table" or value.career ~= "Oxygen" then
		return nil
	end
	if value.fire == true then
		fire(player, value)
	end
	return true
end

-- Studio helpers ------------------------------------------------------------------------------------------

function Oxygen.debug(d: { [string]: any })
	-- `career oxygen [n]`: n canisters (3 by default; the cap holds).
	d.oxygen = function(player: Player, arg: any): string
		local n = math.max(1, math.floor(tonumber(arg) or 3))
		local gear = Game and Game.CareerGear
		local give = if gear and typeof(gear.give) == "function" then gear.give else Shared.give
		give(player, GEAR, n)
		return string.format("oxygen: %d canister(s) · equip it on the hotbar and click", Shared.count(player, GEAR))
	end
	-- `career fly [off]`: a breath on the house (anywhere in Career), or over now.
	d.fly = function(player: Player, arg: any): string
		if string.lower(tostring(arg or "")) == "off" then
			endDose(player)
			return "oxygen over"
		end
		if not inCareer() then
			return "only in Career"
		end
		if not alive(player) then
			return "not alive"
		end
		breathe(player, true)
		local untilT = player:GetAttribute("CareerOxygenUntil")
		local left = if typeof(untilT) == "number" then untilT - workspace:GetServerTimeNow() else 0
		return string.format("oxygen on: %.0f s (the first %.1f the breath in)", left, O.Breath)
	end
end

return Oxygen
