-- Characters, seen from every client:
--   • First-person body: you see your own arms, legs, torso and the flashlight in your hand.
--   • The held flashlight: the left arm aims it wherever that player is looking (local camera
--     pitch for you, a replicated LookPitch attribute for everyone else), and its lights are
--     switched locally from the owner's attributes, including the dying-battery flicker.
--   • Your own flashlight is lit by a local rig instead: it aims exactly where the camera points
--     (with a little hand sway) and layers a wide near spill, a shadowed main cone, a narrow
--     long throw and a soft scatter glow, so it fades with distance like a real torch instead
--     of hitting the far wall hardest. Other players see your held light.
--   • The gun light (Config.Perks "GunLight"): with a gun in hand the light is the lamp under
--     its barrel (server/Gun builds it): others see that lamp's lights instead of the
--     flashlight's; your own view light is the same local rig whatever you hold. Turned down
--     low (F: UI/Hotbar; the owner's GunLightLow, Config.GunLightLow) it's the plain bulb, never
--     the super one, at a share of its brightness and reach, for you and for everyone watching.
--   • The super flashlight (Config.Perks "SuperLight"): every layer reaches further and a little
--     wider and brighter (Config.SuperLight), the gun light too. Roblox lights stop at 60
--     studs, so your own view adds a "far" cone further down the beam for the extra reach.
--   • Career's headlamp (CareerHeadlamp, Config.headlamp): with anything but the flashlight (or
--     a gun with its gun light) in hand, the light is the lamp on their head (server Career/Body
--     builds it): others see its lights, your own view light shines from your brow, no sway.
--   • Real crouching: legs fold, torso leans, hips drop (HipHeight) and you waddle when moving.
--   • Hotbar items: only the equipped held prop shows (LocalTransparencyModifier); the bat and
--     other right-hand items get their own arm pose, and the bat swings (local click, or the
--     replicated `Swings` counter for everyone else). With nothing in hand (Config.Hands) both
--     arms hang as the avatar's own, and that same counter throws a punch with the right
--     (Config.Punch.Swing seconds: cocked, out, back). A gun is held in both hands down the look
--     (the rifle shouldered, the pistol at arm's length) and kicks up with each shot (Avatar.kick,
--     from client/Gun). Ragdolled players are left limp.
--   • The dodge roll (Config.DodgeRoll): a tucked forward turn, once round over Config.Dodge.Time,
--     on the replicated `Rolls` counter (your own from the press: Avatar.roll). Your own body in
--     first person ducks instead, and the eye with it: the camera never turns.
-- All poses are written to the joints' Transform in Stepped, after the Animator, so they layer
-- over the player's own avatar animations without needing uploaded animation assets. Works with
-- classic Motor6D rigs and the newer AnimationConstraint avatar joints.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Seated = require(ReplicatedStorage.Shared.Seated)
local CineView = require(script.Parent.CineView) -- (the view key's third stop: the cinematic view)

local Avatar = {}

local player = Players.LocalPlayer
local predictedLight: boolean? = nil
local predictedLow: boolean? = nil -- (your gun light's low setting, till the server's caught up)
local predictedLowAt = 0
local predictedEquip: string? = nil
local predictedEquipAt = 0
local SWING_TIME = 0.32 -- (shorter than the bat's cooldown allows: a spammed swing still reads)
local ROLL = Config.Dodge -- (the dodge roll's numbers: its Time is the turn's)
local getCrouch: () -> boolean = function()
	return false
end
local cameraLocked: () -> boolean = function()
	return false
end

local CROUCH_HIP = math.rad(62)
local CROUCH_KNEE = math.rad(112)
local SHADOWLESS = { LeftHand = true, LeftLowerArm = true, LeftUpperArm = true, ["Left Arm"] = true }
local LEG_JOINTS = { "LeftHip", "LeftKnee", "LeftAnkle", "RightHip", "RightKnee", "RightAnkle", "Waist" }

type Rig = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart?,
	isR6: boolean,
	joints: { [string]: any }, -- Motor6D | AnimationConstraint
	parts: { BasePart },
	baseHip: number,
	thigh: number,
	shin: number,
	crouch: number,
	pitch: number,
	phase: number,
	legsPosed: boolean,
	flicker: number,
	nextFlicker: number,
	beam: SpotLight?,
	spill: SpotLight?,
	glow: PointLight?,
	haze: Beam?,
	hazeEnd: Attachment?,
	lens: BasePart?,
	held: { [string]: { BasePart } },
	heldLights: { [string]: { Light } }, -- lights inside night props (candle, lantern...)
	-- The flames on held props (server/Gun's pilot flame and the staff's ember: their particles and
	-- their flickered FlameLight): lit only while that item's in hand, as heldLights.
	heldFx: { [string]: { ParticleEmitter | Light } },
	gunLamps: { [string]: GunLamp }, -- the gun light on each held gun (server/Gun addLamp)
	headlamp: GunLamp?, -- Career's headlamp on the head (server Career/Body), when they have one
	swingStart: number,
	swings: number,
	kickStart: number,
	leftPosed: boolean,
	rightPosed: boolean,
	rollStart: number, -- os.clock() their dodge roll began
	rolls: number, -- their `Rolls` counter, as last seen
	rollPosed: boolean,
	rollDip: number, -- studs your own eye is ducked this frame, mid-roll in first person
	camInRoot: Vector3?, -- your own camera in your root's space, taken at render (see viewEye)
	rideAt: number, -- os.clock() Career's scooter last held their gun for them (Avatar.rideGun)
}

type GunLamp = { beam: SpotLight?, spill: SpotLight?, lens: BasePart? }

local rigs: { [Model]: Rig } = {}

-- Local view flashlight --------------------------------------------------------------------
-- Roblox lights don't dim with distance: a light is flat out to ~3/4 of its Range and then
-- fades to nothing at Range, and a SpotLight's cone is already soft (half bright at ~45% of
-- its half-angle). One bright cone therefore paints the far wall as hard as the floor at
-- your feet (the far wall was the brightest thing on screen) and blows out pale paint, chalk
-- and metal. A real torch is brightest near you and fades out, so the rig fakes that falloff
-- the way Roblox horror games do: nested layers with shorter range and wider angle closer
-- in (the light thins out with distance and widens near you), each one dim on its own and
-- summing to about 4 at the centre instead of ~10, plus a shadowless "scatter" glow a few
-- studs down the beam for the bounce light a real torch throws back off nearby surfaces.
type ViewLight = {
	beam: BasePart,
	near: SpotLight,
	spill: SpotLight,
	throw: SpotLight,
	farPart: BasePart,
	far: SpotLight,
	deepPart: BasePart,
	deep: SpotLight,
	scatterPart: BasePart,
	scatter: PointLight,
	aim: CFrame?,
	scatterPos: Vector3?,
	super: boolean?, -- which layer set the cones were last given (nil: not yet)
	reach: number?, -- and at what share of their range (the gun light turned down low)
}
local view: ViewLight? = nil
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = true
-- Other players' torch haze card (Survivors.luau builds it 16 studs long, 10 wide at the end).
local HAZE_LENGTH, HAZE_WIDTH = 16, 10

-- A tungsten bulb, not an LED: warm amber-white like the street lamps (and why the battery
-- drains so fast).
local LIGHT_COLOR = Color3.fromRGB(255, 206, 150)
-- { angle, range, brightness, shadows }: near spill (no shadows: grass blades and your own
-- arm would shadow it), the main shadowed cone, and the narrow throw that reaches far.
local LAYERS = {
	near = { 150, 12, 1.8, false },
	spill = { 100, 30, 1.2, true },
	throw = { 45, 60, 1.1, true },
}
local SCATTER_REACH = 5 -- the glow sits at most this far down the beam (short of what you hit)
local SCATTER_LIFT = 1.8 -- and at least this high off the ground under it
local SCATTER_RANGE = 16
local SCATTER_BRIGHTNESS = 1
local SCATTER_GRASS = 1.6 -- grass blades swallow light; the woods need a bit more
-- The super flashlight's far cones: more throws riding down the beam, each lit only once the
-- beam's clear past its FROM (fading in over FADE), so it carries well over twice as far (a
-- Roblox light never reaches past 60): the far one from 36 studs out, the deep one from 82.
local FAR_AT = 36
local FAR_FROM, FAR_FADE = 45, 20
local FAR_ANGLE, FAR_BRIGHTNESS = 62, 1.5
local DEEP_AT = 82
local DEEP_FROM, DEEP_FADE = 92, 25
local DEEP_ANGLE, DEEP_BRIGHTNESS = 44, 1.3
local MAX_RANGE = 60
local AIM_REACH = 150 -- (how far down the view the beam looks for what it lands on)

-- Engine quirks behind these choices (measured in play):
--  * lights parented anywhere under workspace.Terrain never light terrain, so the view
--    lights ride invisible client-only parts instead of Terrain attachments;
--  * shadow-casting lights barely light terrain near them (the grass blades shadow it), so
--    the near layer and the scatter glow are shadowless.
local function holder(name: string): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace
	return p
end

local function makeViewLight(): ViewLight
	local beam = holder("GigglesViewLight")
	local farPart = holder("GigglesViewFar")
	local deepPart = holder("GigglesViewDeep")
	local scatterPart = holder("GigglesViewScatter")
	local scatter = Instance.new("PointLight")
	scatter.Name = "Scatter"
	scatter.Shadows = false
	scatter.Range = SCATTER_RANGE
	scatter.Color = Color3.fromRGB(255, 200, 146) -- the bounce off the ground, a touch warmer still
	scatter.Enabled = false
	scatter.Parent = scatterPart
	local function spot(name: string, layer: { any }, parent: BasePart?): SpotLight
		local l = Instance.new("SpotLight")
		l.Name = name
		l.Face = Enum.NormalId.Front
		l.Angle = layer[1]
		l.Range = layer[2]
		l.Shadows = layer[4]
		l.Color = LIGHT_COLOR
		l.Enabled = false
		l.Parent = parent or beam
		return l
	end
	return {
		beam = beam,
		near = spot("Near", LAYERS.near),
		spill = spot("Spill", LAYERS.spill),
		throw = spot("Throw", LAYERS.throw),
		farPart = farPart,
		far = spot("Far", { FAR_ANGLE, MAX_RANGE, FAR_BRIGHTNESS, true }, farPart),
		deepPart = deepPart,
		deep = spot("Deep", { DEEP_ANGLE, MAX_RANGE, DEEP_BRIGHTNESS, true }, deepPart),
		scatterPart = scatterPart,
		scatter = scatter,
		aim = nil,
		scatterPos = nil,
	}
end

local function setViewLight(v: ViewLight, on: boolean)
	v.near.Enabled = on
	v.spill.Enabled = on
	v.throw.Enabled = on
	v.scatter.Enabled = on
	if not on then
		v.far.Enabled = false
		v.deep.Enabled = false
		v.aim = nil
		v.scatterPos = nil
	end
end

-- The layers' cones, plain or super: each reaches Config.SuperLight.Range as far (up to Roblox's
-- 60) and the wider two wider. (The near layer's already as wide as it gets.) `reach`: a share of
-- that range (the gun light turned down low).
local function shapeViewLight(v: ViewLight, super: boolean, reach: number)
	if v.super == super and v.reach == reach then
		return
	end
	v.super = super
	v.reach = reach
	local S = Config.SuperLight
	for name, layer in LAYERS do
		local l = (v :: any)[name] :: SpotLight
		l.Range = math.min(MAX_RANGE, layer[2] * (if super then S.Range else 1) * reach)
		l.Angle = if super and name ~= "near" then math.min(160, layer[1] * S.Angle) else layer[1]
	end
end

-- (`fromHead`: Career's headlamp is the light, not the hand: it shines from your brow. `low`: the
-- gun light turned down: the plain layers whatever bulb you own, their range cut; `strength`
-- comes in already dimmed.)
local function viewLight(rig: Rig, on: boolean, strength: number, dt: number, fromHead: boolean?, low: boolean?)
	local cam = workspace.CurrentCamera
	if
		not view
		or not view.beam.Parent
		or not view.scatterPart.Parent
		or not view.farPart.Parent
		or not view.deepPart.Parent
	then
		if view then
			view.beam:Destroy()
			view.farPart:Destroy()
			view.deepPart:Destroy()
			view.scatterPart:Destroy()
		end
		view = makeViewLight()
	end
	local v = view :: ViewLight
	local emitter = rig.beam and rig.beam.Parent :: BasePart?
	on = on and cam ~= nil and (emitter ~= nil or fromHead == true)
	setViewLight(v, on)
	if not on then
		return
	end
	local super = Config.ownsPerk(player, "SuperLight") and not low
	shapeViewLight(v, super, if low then Config.GunLightLow.Range else 1)
	local camCF = (cam :: Camera).CFrame
	local look = camCF.LookVector
	aimParams.FilterDescendantsInstances = { rig.character }
	local hit = workspace:Raycast(camCF.Position, look * AIM_REACH, aimParams)
	local target = if hit then hit.Position else camCF.Position + look * AIM_REACH
	-- Emit from chest height just right of the head, not from the lens: when you look down
	-- the arm pose drops the lens to knee height, which only lit a tiny patch at your feet.
	local head = rig.character:FindFirstChild("Head") :: BasePart?
	local eye = if head then head.Position else camCF.Position
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	local origin = if fromHead
		then eye + Vector3.yAxis * 0.4 + flat * 0.45
		else eye + camCF.RightVector * 0.55 - Vector3.yAxis * 0.85 + flat * 0.5
	local toTarget = target - origin
	-- Aim at the crosshair point; for very near hits just follow the view so it never swings wide.
	local dir = if toTarget.Magnitude > 3 and toTarget.Unit:Dot(look) > 0.6 then toTarget.Unit else look
	local want = CFrame.lookAt(origin, origin + dir)
	-- A touch of lag reads as a hand holding it rather than a light glued to the screen. (A
	-- headlamp goes where your head does.)
	local prev = v.aim
	local aim = if prev and not fromHead
		then CFrame.new(origin) * (prev - prev.Position):Lerp(want - want.Position, 1 - math.exp(-dt * 30))
		else want
	v.aim = aim
	v.beam.CFrame = aim
	-- (Super: the spill and the throw much brighter; the near layer only a touch, or pale walls
	-- right in front of you would blow out.)
	local boost = if super then Config.SuperLight.Brightness else 1
	v.near.Brightness = LAYERS.near[3] * strength * (if super then Config.SuperLight.Near else 1)
	v.spill.Brightness = LAYERS.spill[3] * strength * boost
	v.throw.Brightness = LAYERS.throw[3] * strength * boost
	-- The far cones: each only once the beam runs clear past its FROM (a near wall gets nothing
	-- extra). The aim ray reaches AIM_REACH: past that it's open ground.
	local clear = (target - origin).Magnitude
	local farOn = super and clear > FAR_FROM
	v.far.Enabled = farOn
	if farOn then
		v.farPart.CFrame = aim + aim.LookVector * FAR_AT
		v.far.Brightness = FAR_BRIGHTNESS * strength * math.clamp((clear - FAR_FROM) / FAR_FADE, 0, 1)
	end
	local deepOn = super and clear > DEEP_FROM
	v.deep.Enabled = deepOn
	if deepOn then
		v.deepPart.CFrame = aim + aim.LookVector * DEEP_AT
		v.deep.Brightness = DEEP_BRIGHTNESS * strength * math.clamp((clear - DEEP_FROM) / DEEP_FADE, 0, 1)
	end
	-- Scatter: a soft glow a few studs down the beam (stopping short of whatever it hits) and
	-- held up off the floor, so the room around what you light picks up some of it the way
	-- bounce light does. It stays near you whatever you point at; it never rides the far hit.
	local d = (target - origin).Magnitude
	local spot = origin + dir * math.clamp(d - 1.2, 0.5, SCATTER_REACH)
	local ground = workspace:Raycast(spot + Vector3.yAxis * 2, Vector3.yAxis * -12, aimParams)
	local scatterWant = if ground
		then Vector3.new(spot.X, math.max(spot.Y, ground.Position.Y + SCATTER_LIFT), spot.Z)
		else spot
	local prevScatter = v.scatterPos
	local pos = if prevScatter and (prevScatter - scatterWant).Magnitude < 6
		then prevScatter:Lerp(scatterWant, 1 - math.exp(-dt * 20))
		else scatterWant
	v.scatterPos = pos
	v.scatterPart.CFrame = CFrame.new(pos)
	-- Strongest when the beam is on the ground ahead; aimed level, less of it comes back.
	local down = math.clamp(0.6 - look.Y, 0.6, 1)
	local onGrass = ground ~= nil
		and ground.Instance == workspace.Terrain
		and (ground.Material == Enum.Material.Grass or ground.Material == Enum.Material.LeafyGrass)
	v.scatter.Brightness = (if onGrass then SCATTER_GRASS else SCATTER_BRIGHTNESS) * strength * down
end
local lastSentPitch = 0
local lastSendTime = 0

-- Joint pivot in Part0 (side 0) or Part1 (side 1) space, for either joint type.
local function pivot(j: any, side: number): Vector3?
	if j:IsA("Motor6D") then
		return if side == 0 then j.C0.Position else j.C1.Position
	end
	local a = if side == 0 then j.Attachment0 else j.Attachment1
	return a and a.Position
end

local function measureLegs(rig: Rig)
	local hip, knee, ankle = rig.joints.LeftHip, rig.joints.LeftKnee, rig.joints.LeftAnkle
	local hip1, knee0 = hip and pivot(hip, 1), knee and pivot(knee, 0)
	if hip1 and knee0 then
		rig.thigh = (hip1 - knee0).Magnitude
	end
	local knee1, ankle0 = knee and pivot(knee, 1), ankle and pivot(ankle, 0)
	if knee1 and ankle0 then
		rig.shin = (knee1 - ankle0).Magnitude
	end
end

local function indexRig(rig: Rig)
	table.clear(rig.joints)
	table.clear(rig.parts)
	table.clear(rig.held)
	table.clear(rig.heldLights)
	table.clear(rig.heldFx)
	table.clear(rig.gunLamps)
	local function fxOf(d: Instance, item: string)
		local list = rig.heldFx[item]
		if not list then
			list = {}
			rig.heldFx[item] = list
		end
		table.insert(list, d :: any)
	end
	local function lampOf(d: Instance): GunLamp?
		local prop = d:FindFirstAncestorOfClass("Model")
		local item = prop and prop ~= rig.character and prop:GetAttribute("Item")
		if typeof(item) ~= "string" then
			return nil
		end
		local lamp = rig.gunLamps[item]
		if not lamp then
			lamp = {}
			rig.gunLamps[item] = lamp
		end
		return lamp
	end
	for _, d in rig.character:GetDescendants() do
		if d:IsA("SpotLight") and d.Parent and d.Parent.Name == "GunLightEmitter" then
			local lamp = lampOf(d)
			if lamp and d.Name == "Beam" then
				lamp.beam = d
			elseif lamp and d.Name == "Spill" then
				lamp.spill = d
			end
			continue
		end
		if d:IsA("BasePart") and d.Name == "GunLens" then
			local lamp = lampOf(d)
			if lamp then
				lamp.lens = d
			end
		end
		if d:IsA("Light") then
			local prop = d:FindFirstAncestorOfClass("Model")
			local item = prop and prop ~= rig.character and prop.Name ~= "HeldFlashlight" and prop:GetAttribute("Item")
			if typeof(item) == "string" and not d:GetAttribute("Manual") then
				local list = rig.heldLights[item]
				if not list then
					list = {}
					rig.heldLights[item] = list
				end
				table.insert(list, d :: Light)
			elseif typeof(item) == "string" and CollectionService:HasTag(d, "FlameLight") then
				fxOf(d, item)
			end
			continue
		end
		-- (Only the ones meant to burn while it's held: a muzzle flash is off and only ever Emit()s.
		-- HeldFx remembers it across re-indexes, while it's switched off here.)
		if d:IsA("ParticleEmitter") and (d.Enabled or d:GetAttribute("HeldFx")) then
			local prop = d:FindFirstAncestorOfClass("Model")
			local item = prop and prop ~= rig.character and prop.Name ~= "HeldFlashlight" and prop:GetAttribute("Item")
			if typeof(item) == "string" then
				d:SetAttribute("HeldFx", true)
				fxOf(d, item)
			end
			continue
		end
		if d:IsA("Motor6D") or d:IsA("AnimationConstraint") then
			rig.joints[d.Name] = d
		elseif d:IsA("BasePart") then
			table.insert(rig.parts, d)
			-- The flashlight bulb sits just past the hand; the holding arm's shadow would
			-- otherwise swallow the beam (Future lighting shadow maps start at the bulb).
			-- Your own body (and hats, hair, layered clothing) never shadows your own beam: the
			-- view light starts at the lens, right in front of you. Local-only; others still
			-- see your shadow.
			if SHADOWLESS[d.Name] or rig.player == player then
				d.CastShadow = false
			end
			local prop = d:FindFirstAncestorOfClass("Model")
			if prop and prop ~= rig.character then
				local item = if prop.Name == "HeldFlashlight" then "Flashlight" else prop:GetAttribute("Item")
				if typeof(item) == "string" then
					local list = rig.held[item]
					if not list then
						list = {}
						rig.held[item] = list
					end
					table.insert(list, d)
				end
			end
		end
	end
	local fl = rig.character:FindFirstChild("HeldFlashlight")
	local emitter = fl and fl:FindFirstChild("Emitter")
	if emitter then
		rig.beam = emitter:FindFirstChild("Beam") :: SpotLight?
		rig.spill = emitter:FindFirstChild("Spill") :: SpotLight?
		rig.glow = emitter:FindFirstChild("Glow") :: PointLight?
		rig.haze = emitter:FindFirstChild("Haze") :: Beam?
		rig.hazeEnd = emitter:FindFirstChild("BeamEnd") :: Attachment?
		rig.lens = fl:FindFirstChild("Lens") :: BasePart?
	end
	local hl = rig.character:FindFirstChild("Headlamp")
	local hlEmitter = hl and hl:FindFirstChild("Emitter")
	rig.headlamp = if hl and hlEmitter
		then {
			beam = hlEmitter:FindFirstChild("Beam") :: SpotLight?,
			spill = hlEmitter:FindFirstChild("Spill") :: SpotLight?,
			lens = hl:FindFirstChild("Lens") :: BasePart?,
		}
		else nil
	rig.root = rig.character:FindFirstChild("HumanoidRootPart") :: BasePart?
	measureLegs(rig)
end

local function track(p: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid or not character.Parent then
		return
	end
	local rig: Rig = {
		player = p,
		character = character,
		humanoid = humanoid,
		root = nil,
		isR6 = humanoid.RigType == Enum.HumanoidRigType.R6,
		joints = {},
		parts = {},
		baseHip = humanoid.HipHeight,
		thigh = 1.2,
		shin = 1.2,
		crouch = 0,
		pitch = 0,
		phase = 0,
		legsPosed = false,
		flicker = 0,
		nextFlicker = 0,
		held = {},
		heldLights = {},
		heldFx = {},
		gunLamps = {},
		swingStart = -10,
		swings = p:GetAttribute("Swings") or 0,
		kickStart = -10,
		leftPosed = false,
		rightPosed = false,
		rollStart = -10,
		rolls = tonumber(p:GetAttribute("Rolls")) or 0,
		rollPosed = false,
		rollDip = 0,
		rideAt = -99,
	}
	indexRig(rig)
	rigs[character] = rig
	local pending = false
	character.DescendantAdded:Connect(function()
		if pending then
			return
		end
		pending = true
		task.defer(function()
			pending = false
			if rigs[character] then
				indexRig(rig)
			end
		end)
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			rigs[character] = nil
		end
	end)
	-- Avatars can finish loading after spawn and change the hip height; keep the standing value.
	task.delay(1, function()
		if rigs[character] and rig.crouch < 0.01 then
			rig.baseHip = humanoid.HipHeight
			measureLegs(rig)
		end
	end)
end

local function watchPlayer(p: Player)
	if p.Character then
		task.spawn(track, p, p.Character)
	end
	p.CharacterAdded:Connect(function(c)
		track(p, c)
	end)
end

local function cameraPitch(): number
	local cam = workspace.CurrentCamera
	if not cam then
		return 0
	end
	return math.asin(math.clamp(cam.CFrame.LookVector.Y, -1, 1))
end

local function isActive(p: Player): boolean
	local status = p:GetAttribute("Status")
	return (status == "Alive" or status == "Lobby") and not p:GetAttribute("Hidden")
end

local function setT(rig: Rig, name: string, cf: CFrame)
	local j = rig.joints[name]
	if j and j.Parent then
		j.Transform = cf
	end
end

local function equippedOf(rig: Rig): string
	local server = rig.player:GetAttribute("Equipped") or "Flashlight"
	if rig.player == player and predictedEquip then
		if predictedEquip ~= server and os.clock() - predictedEquipAt < 1 then
			return predictedEquip
		end
		predictedEquip = nil
	end
	return server
end

-- Only the equipped prop is visible (everyone sees the same thing; local only).
local function seatedSelf(rig: Rig): boolean
	-- Your own body (and what's in your hand) vanishes while you sit in a seat, in first person:
	-- from the driver's seat you'd be staring at your own lap. Everyone else still sees you sitting
	-- there, and so do you with the camera out behind the car (2026-12-13, the owner: "in third
	-- person i dont see myself in a car while driving it").
	if rig.player ~= player then
		return false
	end
	local h = rig.character:FindFirstChildOfClass("Humanoid")
	if h == nil or h.SeatPart == nil then
		return false
	end
	if h.SeatPart:GetAttribute("GunSeat") then
		return false -- (on a moped, Career/Moped: out in the open, and a gun's fired from it)
	end
	local cam = workspace.CurrentCamera
	local head = rig.character:FindFirstChild("Head") :: BasePart?
	return cam == nil or head == nil or (cam.CFrame.Position - head.Position).Magnitude < 2
end

local function heldVisibility(rig: Rig)
	local item = equippedOf(rig)
	local mine = rig.player == player
	-- (Your own: hidden in a cutscene too, as firstPersonBody hides the body.)
	local hideAll = not isActive(rig.player) or seatedSelf(rig) or (mine and cameraLocked())
	for name, list in rig.held do
		local show = name == item and not hideAll
		for _, part in list do
			-- (Your own equipped prop is shown here too, every frame: in third person nothing else
			-- does, and one switched to there kept the hidden it had while stowed: no gun in hand.)
			part.LocalTransparencyModifier = if show then 0 else 1
		end
	end
	for name, list in rig.heldLights do
		local on = name == item and not hideAll
		for _, light in list do
			if light.Enabled ~= on then
				light.Enabled = on
			end
		end
	end
	-- (Stowed, a prop's flame burned on unseen: its glow and its sparks trailed after you.)
	for name, list in rig.heldFx do
		local on = name == item and not hideAll
		for _, fx in list do
			if fx.Enabled ~= on then
				fx.Enabled = on
			end
		end
	end
end

-- Guns, both hands (R15) -------------------------------------------------------------------
-- The gun is set in front of the eyes (GUN_HOLD, in the aim's frame: +X right, +Y up, -Z down
-- the look) and both arms reach for it: the right hand to its "AimGrip" attachment (the grip;
-- the wrist turns the hand so the barrel runs down the look), the left to its "AimSupport" (the
-- rifle's handguard, the pistol's grip). server/Gun marks both on every held gun. Each arm is a two-bone
-- reach from its own lengths, the elbow bent down and out, the upper arm twisted so the elbow
-- folds the way an elbow does (about the arm's X, as the plain poses bend it).
local GUN_HOLD = {
	Pistol = CFrame.new(0.14, -0.4, -1.45), -- arms out, both hands on the grip
	Rifle = CFrame.new(0.3, -0.55, -0.85), -- shouldered, low on the right
	Flamethrower = CFrame.new(0.32, -0.62, -0.9), -- like the rifle, a touch lower (the tank)
	-- (low on the right: its tube rides well over the grip, and at the rifle's height it filled
	-- the view)
	NapalmLauncher = CFrame.new(0.5, -1.15, -0.95),
	Minigun = CFrame.new(0.34, -0.8, -0.6), -- at the hip, low: it's heavy
	FireStaff = CFrame.new(0.36, -0.62, -0.7), -- held out down the look, the coal ahead
}
-- A shot throws the muzzle up (radians) and the gun back (studs); see `kickOf`.
local GUN_RECOIL = {
	Pistol = { 0.2, 0.06 },
	Rifle = { 0.12, 0.16 },
	Flamethrower = { 0.02, 0.03 },
	NapalmLauncher = { 0.05, 0.07 }, -- (a thump a glob)
	Minigun = { 0.025, 0.04 }, -- (a shudder each tick, not a kick)
	FireStaff = { 0.06, 0.08 },
}

-- 0..1: up fast after a shot, settled back by 0.32 s.
local function kickOf(rig: Rig): number
	local e = os.clock() - rig.kickStart
	return if e < 0 then 0 elseif e < 0.04 then e / 0.04 elseif e < 0.32 then (1 - (e - 0.04) / 0.28) ^ 2 else 0
end

-- A joint's frame on each side (Part1 = Part0 * f0 * Transform * f1:Inverse(), either joint type).
local function frames(j: any): (CFrame?, CFrame?)
	if j:IsA("Motor6D") then
		return j.C0, j.C1
	end
	local a0, a1 = j.Attachment0, j.Attachment1
	if a0 and a1 then
		return a0.CFrame, a1.CFrame
	end
	return nil, nil
end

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

-- Bend `side`'s arm ("Right"/"Left") from the torso's frame `torso`: a CFrame target puts the
-- hand exactly there (wrist turned to match), a Vector3 puts the hand's centre on that point
-- (wrist straight). The elbow goes toward world direction `pole`. False if a joint is missing.
local function reach(rig: Rig, torso: CFrame, side: string, target: CFrame | Vector3, pole: Vector3): boolean
	local sh, el, wr = rig.joints[side .. "Shoulder"], rig.joints[side .. "Elbow"], rig.joints[side .. "Wrist"]
	if not (sh and el and wr) then
		return false
	end
	local s0, s1 = frames(sh)
	local e0, e1 = frames(el)
	local w0, w1 = frames(wr)
	if not (s0 and s1 and e0 and e1 and w0 and w1) then
		return false
	end
	local base = torso * s0 -- the shoulder's joint frame before its Transform
	local S = base.Position
	local upper = e0.Position - s1.Position -- shoulder pivot → elbow pivot (upper arm space)
	local fore = w0.Position - e1.Position -- elbow pivot → wrist pivot (forearm space)
	local a, b = upper.Magnitude, fore.Magnitude
	if a < 0.05 or b < 0.05 then
		return false
	end
	local wrist
	if typeof(target) == "CFrame" then
		wrist = (target * w1).Position
	else
		local away = target - S
		wrist = target - (if away.Magnitude > 1e-3 then away.Unit else Vector3.zero) * w1.Position.Magnitude
	end
	local to = wrist - S
	local d = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, a + b - 0.002) -- (out of reach: arm straight at it)
	local dir = if to.Magnitude > 1e-3 then to.Unit else -torso.UpVector
	local cosA = math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
	local out = pole - dir * pole:Dot(dir)
	out = if out.Magnitude > 1e-3 then out.Unit else -torso.UpVector
	local E = S + dir * (a * cosA) + out * (a * math.sqrt(1 - cosA * cosA))
	local W = S + dir * d
	-- Shoulder: the upper arm onto S → E, twisted so its X (the elbow's hinge) is square to the
	-- arm's plane and the forearm folds forward.
	local along = base:VectorToObjectSpace(E - S).Unit
	local tS = turn(s1:VectorToObjectSpace(upper).Unit, along)
	local hinge = along:Cross(base:VectorToObjectSpace(W - E))
	if hinge.Magnitude > 1e-3 then
		local x = tS:VectorToWorldSpace(s1:VectorToObjectSpace(Vector3.xAxis))
		tS = twist(along, x, hinge.Unit) * tS
	end
	-- Elbow: the forearm onto E → W.
	local elbow = base * tS * s1:Inverse() * e0
	local tE = turn(e1:VectorToObjectSpace(fore).Unit, elbow:VectorToObjectSpace(W - E).Unit)
	local tW = CFrame.identity
	if typeof(target) == "CFrame" then
		local wristBase = elbow * tE * e1:Inverse() * w0
		tW = wristBase:ToObjectSpace(target * w1).Rotation
	end
	setT(rig, side .. "Shoulder", tS)
	setT(rig, side .. "Elbow", tE)
	setT(rig, side .. "Wrist", tW)
	return true
end

-- Both hands on gun `item`, aimed down the look (pitch, and the body's facing). False when this
-- rig can't (R6, a joint or the gun's marks missing, mid-respawn): the plain one-arm pose then.
-- `eye` (your own first-person view) aims from the camera instead of the head: see `viewEye`.
-- `chest`: where the upper torso is this frame, if it isn't where the part says yet (Avatar.rideGun).
local function holdGun(rig: Rig, item: string, pitch: number, eye: CFrame?, chest: CFrame?): boolean
	if rig.isR6 or not rig.root then
		return false
	end
	local c = rig.character
	local torso = c:FindFirstChild("UpperTorso") :: BasePart?
	local head = c:FindFirstChild("Head") :: BasePart?
	local hand = c:FindFirstChild("RightHand") :: BasePart?
	local held = c:FindFirstChild("Held" .. item)
	local aimMark = held and held:FindFirstChild("AimGrip", true) :: Attachment?
	local supportMark = held and held:FindFirstChild("AimSupport", true) :: Attachment?
	if not (torso and head and hand and aimMark and supportMark) then
		return false
	end
	local aim = eye or CFrame.new(head.Position) * rig.root.CFrame.Rotation * CFrame.Angles(pitch, 0, 0)
	-- (A night's own gun, Career's ARSENAL: held and kicked as the one of these its row names, HoldAs,
	-- moved by its HoldNudge: right, up, back.)
	local row = Config.Guns[item]
	local as = if row and row.HoldAs then row.HoldAs else item
	local recoil = GUN_RECOIL[as] or GUN_RECOIL.Pistol
	local k = kickOf(rig)
	local gun = aim
		* (GUN_HOLD[as] or GUN_HOLD.Pistol)
		* (if row and row.HoldNudge then CFrame.new(row.HoldNudge) else CFrame.identity)
		* CFrame.new(0, 0, recoil[2] * k)
		* CFrame.Angles(recoil[1] * k, 0, 0)
	-- Where the hand must be for its grip to sit at `gun` (the weld keeps the gun on the hand).
	local gripInHand = hand.CFrame:ToObjectSpace(aimMark.WorldCFrame)
	local support = gun * aimMark.WorldCFrame:PointToObjectSpace(supportMark.WorldPosition)
	local cf = chest or torso.CFrame
	local right, up = aim.RightVector, aim.UpVector
	if not reach(rig, cf, "Right", gun * gripInHand:Inverse(), right * 0.6 - up) then
		return false
	end
	if reach(rig, cf, "Left", support, -right * 0.3 - up) then
		rig.leftPosed = true
	end
	return true
end

-- Your own gun in first person: aimed from where the camera sits on the root (not the bobbing
-- head) with the torso held square to the root. Most avatars can't stretch to the hold, so the
-- hands end wherever the shoulders are: the walk cycle's torso bob and lean slid them around the
-- view and, backing up, off the ends of the forearms. (Crouching leans the torso on purpose:
-- left alone.) The camera's own CFrame is a frame stale here (Stepped runs after the render), so
-- moving shoved the gun in or out by a frame's travel; its place on the root (camInRoot, taken
-- at render, when the two agree) isn't.
local EYE_FROM_CAMERA = CFrame.new(0, -0.08, -0.2) -- where the head sits in first person (measured)
local function viewEye(rig: Rig, pitch: number): CFrame?
	local root = rig.root
	if rig.player ~= player or not root or not rig.camInRoot or not Avatar.isFirstPerson() or seatedSelf(rig) then
		return nil
	end
	if rig.crouch < 0.05 then
		setT(rig, "Root", CFrame.identity)
		setT(rig, "Waist", CFrame.identity)
	end
	local facing = root.CFrame.Rotation
	local seat = rig.humanoid.SeatPart
	local cam = workspace.CurrentCamera
	if seat and cam and seat:GetAttribute("GunSeat") then
		-- (On a moped, Career/Moped: the body rides with it and the view turns free of it. The gun
		-- goes where the view looks, a drive-by, not where the bars point.)
		local look = cam.CFrame.LookVector
		facing = CFrame.Angles(0, math.atan2(-look.X, -look.Z), 0)
	end
	return CFrame.new(root.CFrame * rig.camInRoot) * facing * CFrame.Angles(pitch, 0, 0) * EYE_FROM_CAMERA
end

-- A gun held on Career's scooter (2026-12-16, the owner: "also add it so you can shoot guns on a
-- scooter"; shared Nights/Career's SCOOTER_GUNS, by way of client Career/Scooter, which is all
-- that calls this). The rider's body is the scooter's to pose (the hips, the waist, the legs,
-- turned by the lean and the tricks), after this module's own pose and again after physics, so
-- the arms are put on the gun from there too: Avatar.rideGun(p, chest, spun, yaw, pitch, first),
-- once it has written its joints. `chest`: the upper torso in the root's space as it has just
-- posed it (the parts themselves are a frame behind). The gun points along the root's facing
-- turned by `spun` (the lean, a trick going round), then `yaw` round and `pitch` up (nil:
-- their own look, as on foot). `first`: your own first-person view: aimed from the camera, as
-- viewEye does. For RIDE_HOLD after a call `pose` leaves a gun's arms alone. False: not a gun
-- in their hands, or a rig that can't hold one in both (R6: `pose`'s one arm, as on foot).
local RIDE_HOLD = 0.25
function Avatar.rideGun(p: Player, chest: CFrame, spun: CFrame, yaw: number, pitch: number?, first: boolean?): boolean
	local c = p.Character
	local rig = c and rigs[c]
	local root = rig and rig.root
	if not rig or not root or rig.isR6 then
		return false
	end
	local item = equippedOf(rig)
	if Config.Guns[item] == nil then
		return false
	end
	local base = root.CFrame * spun
	local torso = root.CFrame * chest
	local facing = base.Rotation * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch or rig.pitch, 0, 0)
	local eye: CFrame
	if first and p == player and rig.camInRoot then
		eye = CFrame.new(base * rig.camInRoot) * facing * EYE_FROM_CAMERA
	else
		-- (From where the head sits on that chest, not where the part was last frame.)
		local neck = rig.joints.Neck
		local n0: CFrame?, n1: CFrame? = nil, nil
		if neck and neck.Parent then
			n0, n1 = frames(neck)
		end
		local head = c:FindFirstChild("Head") :: BasePart?
		local at = if n0 and n1
			then (torso * n0 * n1:Inverse()).Position
			elseif head then head.Position
			else torso.Position
		eye = CFrame.new(at) * facing
	end
	if not holdGun(rig, item, 0, eye, torso) then
		return false
	end
	rig.rideAt = os.clock()
	rig.rightPosed = true
	return true
end

-- The dodge roll (Config.DodgeRoll) ----------------------------------------------------------
-- `u`: 0..1 through it. Tucked (knees to the chest, back curled, chin down, arms round the
-- shins) and turned once forward about the middle of the tuck, the body let down so the ball it
-- makes rolls along the ground and not over it. All of it is the Root joint's and the limbs': the
-- root part never turns, so neither does the body's physics or anybody's camera. Each joint is
-- eased from wherever this frame's pose left it (`k`: in over the first of the roll, out over the
-- last), so it comes out of and goes back into whatever they were doing.
-- `duck`: your own body in first person. No turn: the legs fold into a squat deeper than the
-- crouch's, the body comes down by what that takes (rig.rollDip: the eye comes down with it, in
-- the render step) and the arms stay on whatever they hold. In and out slower than the turn's.
-- (For hips 2 studs up:) the middle of the tuck from the hips, up and ahead of the spine (the
-- knees, the chest and the head are all in front of it)...
local ROLL_PIVOT = Vector3.new(0, 0.55, -0.5)
local ROLL_RADIUS = 1.5 -- ...and how high that middle rides over the ground
local DUCK_HIP, DUCK_KNEE = 1.7, 3.0 -- radians at Config.Dodge.Duck 1: knees up, heels in
local function mixT(rig: Rig, name: string, cf: CFrame, k: number)
	local j = rig.joints[name]
	if j and j.Parent then
		j.Transform = j.Transform:Lerp(cf, k)
	end
end

local function rollPose(rig: Rig, u: number, duck: boolean)
	rig.rollPosed = true
	rig.legsPosed = true -- (the crouch's own reset puts the legs back after)
	local k = math.clamp(math.min(u / 0.18, (1 - u) / 0.22), 0, 1)
	k = k * k * (3 - 2 * k)
	if duck then
		local kd = math.clamp(math.min(u / 0.3, (1 - u) / 0.35), 0, 1)
		kd = kd * kd * (3 - 2 * kd)
		local c = kd * ROLL.Duck
		local a, b = DUCK_HIP * c, DUCK_KNEE * c
		mixT(rig, "LeftHip", CFrame.Angles(a, 0, -0.05 * c), kd)
		mixT(rig, "RightHip", CFrame.Angles(a, 0, 0.05 * c), kd)
		mixT(rig, "LeftKnee", CFrame.Angles(-b, 0, 0), kd)
		mixT(rig, "RightKnee", CFrame.Angles(-b, 0, 0), kd)
		mixT(rig, "LeftAnkle", CFrame.Angles(b - a, 0, 0), kd)
		mixT(rig, "RightAnkle", CFrame.Angles(b - a, 0, 0), kd)
		mixT(rig, "Waist", CFrame.Angles(-0.5 * c, 0, 0), kd)
		rig.rollDip = rig.thigh * (1 - math.cos(a)) + rig.shin * (1 - math.cos(b - a))
		setT(rig, "Root", CFrame.new(0, -rig.rollDip, 0))
		return
	end
	rig.rollDip = 0
	rig.leftPosed, rig.rightPosed = true, true -- (the arms' own resets put them back after)
	local size = math.clamp(rig.baseHip / 2, 0.5, 2)
	local mid = ROLL_PIVOT * size
	local lower = math.max(0, rig.baseHip + (ROLL_PIVOT.Y - ROLL_RADIUS) * size) * k
	local round = (u * 0.7 + u * u * (3 - 2 * u) * 0.3) * math.pi * 2
	local root = rig.joints.Root
	if root and root.Parent then
		root.Transform = CFrame.new(0, -lower, 0)
			* CFrame.new(mid)
			* CFrame.Angles(-round, 0, 0)
			* CFrame.new(-mid)
			* root.Transform:Lerp(CFrame.identity, k)
	end
	mixT(rig, "LeftHip", CFrame.Angles(1.9, 0, -0.06), k)
	mixT(rig, "RightHip", CFrame.Angles(1.9, 0, 0.06), k)
	mixT(rig, "LeftKnee", CFrame.Angles(-2.2, 0, 0), k)
	mixT(rig, "RightKnee", CFrame.Angles(-2.2, 0, 0), k)
	mixT(rig, "LeftAnkle", CFrame.Angles(0.3, 0, 0), k)
	mixT(rig, "RightAnkle", CFrame.Angles(0.3, 0, 0), k)
	mixT(rig, "Waist", CFrame.Angles(-0.75, 0, 0), k)
	mixT(rig, "Neck", CFrame.Angles(-0.65, 0, 0), k)
	mixT(rig, "LeftShoulder", CFrame.Angles(0.95, 0, -0.12), k)
	mixT(rig, "RightShoulder", CFrame.Angles(0.95, 0, 0.12), k)
	mixT(rig, "LeftElbow", CFrame.Angles(1.25, 0, 0), k)
	mixT(rig, "RightElbow", CFrame.Angles(1.25, 0, 0), k)
	mixT(rig, "LeftWrist", CFrame.identity, k)
	mixT(rig, "RightWrist", CFrame.identity, k)
end

-- Pose (Stepped: after the Animator, before physics) ---------------------------------------
local function pose(rig: Rig, dt: number)
	local isLocal = rig.player == player
	local active = isActive(rig.player)
	local crouchTarget = if not active
		then 0
		elseif isLocal then (if getCrouch() then 1 else 0)
		else (if rig.player:GetAttribute("Crouching") then 1 else 0)
	rig.crouch += (crouchTarget - rig.crouch) * math.min(1, dt * 10)
	local pitchTarget = if isLocal then cameraPitch() else (rig.player:GetAttribute("LookPitch") or 0)
	rig.pitch += (pitchTarget - rig.pitch) * math.min(1, dt * 14)
	local pitch = rig.pitch

	local item = equippedOf(rig)
	local limp = rig.player:GetAttribute("Ragdoll") == true
	-- Someone else swung: their Swings counter ticked up.
	local swings = rig.player:GetAttribute("Swings") or 0
	if swings ~= rig.swings then
		rig.swings = swings
		if not isLocal or os.clock() - rig.swingStart > SWING_TIME then
			rig.swingStart = os.clock()
		end
	end
	-- (Nothing in your hands, Config.Hands: both arms are the body's own, down at your sides. But
	-- for a punch: the right arm's ours while it's thrown, `jab` 0..1 over Config.Punch.Swing.)
	local bare = item == Config.Hands
	local jab = if bare and active and not limp then (os.clock() - rig.swingStart) / Config.Punch.Swing else -1
	local holdLight = active and not limp and item == "Flashlight"
	local holdRight = active and not limp and item ~= "Flashlight" and not bare
	-- (A gun on Career's scooter: both arms are posed from there, after the ride's own pose
	-- (rideGun). Neither is touched here: what this step leaves is what's drawn, and it may
	-- well run after the scooter's.)
	local ridden = Config.Guns[item] ~= nil and os.clock() - rig.rideAt < RIDE_HOLD
	if holdLight then
		-- Flashlight arm: aim along the look direction, angled slightly in toward the centre.
		rig.leftPosed = true
		if rig.isR6 then
			setT(rig, "Left Shoulder", CFrame.Angles(0, 0, -(math.pi / 2 + pitch)))
		else
			setT(rig, "LeftShoulder", CFrame.Angles(0, -0.04, 0) * CFrame.Angles(1.22 + pitch, 0, 0.04))
			setT(rig, "LeftElbow", CFrame.Angles(0.35, 0, 0))
			setT(rig, "LeftWrist", CFrame.Angles(0, 0, 0))
		end
	elseif rig.leftPosed and not ridden then
		rig.leftPosed = false
		for _, name in { "Left Shoulder", "LeftShoulder", "LeftElbow", "LeftWrist" } do
			setT(rig, name, CFrame.identity)
		end
	end
	if jab >= 0 and jab < 1 then
		-- A punch: the fist comes up beside the chest, elbow bent (cocked), drives straight out
		-- down the look, a touch in toward the middle (out, as the server lands it: Punch.Land),
		-- and drops back to your side. The same signs as the held arm's, below.
		rig.rightPosed = true
		local function ease(x: number): number
			return 1 - (1 - x) * (1 - x)
		end
		local function mix(a: number, b: number, k: number): number
			return a + (b - a) * k
		end
		local cYaw, cLift, cBend = -0.2, 0.45 + pitch * 0.5, 2.0
		local oYaw, oLift, oBend = 0.3, 1.34 + pitch, 0.06
		local yaw, lift, bend
		if jab < 0.2 then
			local k = ease(jab / 0.2)
			yaw, lift, bend = mix(0, cYaw, k), mix(0, cLift, k), mix(0, cBend, k)
		elseif jab < 0.45 then
			local k = ease((jab - 0.2) / 0.25)
			yaw, lift, bend = mix(cYaw, oYaw, k), mix(cLift, oLift, k), mix(cBend, oBend, k)
		else
			local k = ease((jab - 0.45) / 0.55)
			yaw, lift, bend = mix(oYaw, 0, k), mix(oLift, 0, k), mix(oBend, 0, k)
		end
		if rig.isR6 then
			setT(rig, "Right Shoulder", CFrame.Angles(0, 0, lift * 1.2) * CFrame.Angles(0, yaw, 0))
		else
			setT(rig, "RightShoulder", CFrame.Angles(0, yaw, 0) * CFrame.Angles(lift, 0, 0.15))
			setT(rig, "RightElbow", CFrame.Angles(bend, 0, 0))
			setT(rig, "RightWrist", CFrame.identity)
		end
	elseif holdRight then
		rig.rightPosed = true
		-- A gun: both arms on it (holdGun poses them), unless this rig can't.
		local aimed = Config.Guns[item] ~= nil and (ridden or holdGun(rig, item, pitch, viewEye(rig, pitch)))
		-- Rest: arm out front-right, bat upright off to the side. Swing: wind up back and out,
		-- whip across the body to a level bat out front, recover (u = 0..1 over SWING_TIME).
		-- Right arm signs: -yaw swings the arm outward, +tilt leans the item back toward you.
		local yaw, lift, bend, tilt = -0.5, 0.95 + pitch * 0.4, 0.3, 0.12
		local lean = if item == "Bat" then -0.12 else 0 -- bat tips slightly outward
		if item ~= "Bat" then
			yaw, lift, bend, tilt = -0.04, 1.15 + pitch * 0.8, 0.35, 0
		end
		if Config.Guns[item] then
			-- One-handed (R6, or no marks on the gun): the forearm straight down the look, turned in
			-- a touch toward the crosshair. A shot throws the muzzle up and it settles back.
			yaw, lift, bend, tilt = 0.2, 1.22 + pitch, 0.32, 0
			local k = kickOf(rig)
			lift += 0.16 * k
			tilt += 0.5 * k
		end
		local u = (os.clock() - rig.swingStart) / SWING_TIME
		if u >= 0 and u < 1 then
			local function ease(x: number): number
				return 1 - (1 - x) * (1 - x)
			end
			local wYaw, wLift, wBend, wTilt = yaw - 0.6, lift + 0.15, bend + 0.4, tilt + 0.6
			local sYaw, sLift, sBend, sTilt = 1.0, 1.45, 0.1, -1.25
			local function mix(a: number, b: number, k: number): number
				return a + (b - a) * k
			end
			if u < 0.22 then
				local k = ease(u / 0.22)
				yaw, lift, bend, tilt = mix(yaw, wYaw, k), mix(lift, wLift, k), mix(bend, wBend, k), mix(tilt, wTilt, k)
			elseif u < 0.5 then
				local k = ease((u - 0.22) / 0.28)
				yaw, lift, bend, tilt =
					mix(wYaw, sYaw, k), mix(wLift, sLift, k), mix(wBend, sBend, k), mix(wTilt, sTilt, k)
			else
				local k = ease((u - 0.5) / 0.5)
				yaw, lift, bend, tilt = mix(sYaw, yaw, k), mix(sLift, lift, k), mix(sBend, bend, k), mix(sTilt, tilt, k)
			end
		end
		if not aimed and rig.isR6 then
			setT(rig, "Right Shoulder", CFrame.Angles(0, 0, math.pi / 2 + lift - 1.2) * CFrame.Angles(0, yaw, 0))
		elseif not aimed then
			setT(rig, "RightShoulder", CFrame.Angles(0, yaw, 0) * CFrame.Angles(lift, 0, 0.15))
			setT(rig, "RightElbow", CFrame.Angles(bend, 0, 0))
			setT(rig, "RightWrist", CFrame.Angles(tilt, lean, 0))
		end
	elseif rig.rightPosed then
		rig.rightPosed = false
		for _, name in { "Right Shoulder", "RightShoulder", "RightElbow", "RightWrist" } do
			setT(rig, name, CFrame.identity)
		end
	end
	if active and not limp and not rig.isR6 and not isLocal then
		setT(rig, "Neck", CFrame.Angles(pitch * 0.6, 0, 0))
	end

	-- Crouch.
	local c = rig.crouch
	if rig.isR6 then
		return
	end
	if c > 0.01 then
		rig.legsPosed = true
		local speed = 0
		if rig.root then
			local v = rig.root.AssemblyLinearVelocity
			speed = Vector3.new(v.X, 0, v.Z).Magnitude
		end
		local moving = math.clamp(speed / Config.CrouchSpeed, 0, 1)
		rig.phase += dt * (3 + speed * 0.9)
		local s = math.sin(rig.phase) * 0.38 * moving
		local liftL = math.max(0, math.sin(rig.phase + 1.4)) * 0.45 * moving
		local liftR = math.max(0, math.sin(rig.phase + 1.4 + math.pi)) * 0.45 * moving
		local a, b = CROUCH_HIP * c, CROUCH_KNEE * c
		setT(rig, "LeftHip", CFrame.Angles(a + s, 0, -0.05 * c))
		setT(rig, "RightHip", CFrame.Angles(a - s, 0, 0.05 * c))
		setT(rig, "LeftKnee", CFrame.Angles(-b - liftL, 0, 0))
		setT(rig, "RightKnee", CFrame.Angles(-b - liftR, 0, 0))
		setT(rig, "LeftAnkle", CFrame.Angles(b - a - s * 0.5 + liftL * 0.6, 0, 0))
		setT(rig, "RightAnkle", CFrame.Angles(b - a + s * 0.5 + liftR * 0.6, 0, 0))
		setT(rig, "Waist", CFrame.Angles(-0.32 * c, s * 0.15, 0))
	elseif rig.legsPosed then
		rig.legsPosed = false
		for _, name in LEG_JOINTS do
			setT(rig, name, CFrame.identity)
		end
	end
	if isLocal then
		local drop = rig.thigh * (1 - math.cos(CROUCH_HIP)) + rig.shin * (1 - math.cos(CROUCH_KNEE - CROUCH_HIP))
		local target = rig.baseHip - drop * c
		if math.abs(rig.humanoid.HipHeight - target) > 0.01 then
			rig.humanoid.HipHeight = target
		end
	end
	-- The dodge roll: their Rolls counter ticked up (your own began at the press: Avatar.roll).
	local rolls = tonumber(rig.player:GetAttribute("Rolls")) or 0
	if rolls ~= rig.rolls then
		rig.rolls = rolls
		if not isLocal or os.clock() - rig.rollStart > ROLL.Time then
			rig.rollStart = os.clock()
		end
	end
	-- (RollHold: Studio's `night career dodge hold`, the body held part-way round for a picture.)
	local held = rig.player:GetAttribute("RollHold")
	local u = if typeof(held) == "number" then held else (os.clock() - rig.rollStart) / ROLL.Time
	if Config.DodgeRoll and active and not limp and u >= 0 and u < 1 then
		rollPose(rig, u, isLocal and Avatar.isFirstPerson())
	elseif rig.rollPosed then
		rig.rollPosed = false
		rig.rollDip = 0
		setT(rig, "Root", CFrame.identity)
		setT(rig, "Neck", CFrame.identity)
	end
end

-- Lights + first-person body (render, after the camera) -------------------------------------
-- Each held light's own Range / Angle / Brightness, as built (the first time it's seen).
local baseOf: { [Light]: { number } } = setmetatable({}, { __mode = "k" }) :: any

-- Switches one of a held model's lights, at the battery's strength and, with the super
-- flashlight, reaching further (up to Roblox's 60), a little wider and brighter. `share`: that
-- much of its range (the gun light turned down low).
local function drive(light: Light?, on: boolean, super: boolean, strength: number, share: number?)
	if not light then
		return
	end
	if light.Enabled ~= on then
		light.Enabled = on
	end
	if not on then
		return
	end
	local spot = if light:IsA("SpotLight") then light else nil
	local base = baseOf[light]
	if not base then
		base = { (light :: any).Range, if spot then spot.Angle else 0, light.Brightness }
		baseOf[light] = base
	end
	local S = Config.SuperLight
	local range = math.min(MAX_RANGE, base[1] * (if super then S.Range else 1) * (share or 1))
	local brightness = base[3] * strength * (if super then S.Brightness else 1)
	if (light :: any).Range ~= range then
		(light :: any).Range = range
	end
	if spot then
		local angle = if super then math.min(160, base[2] * S.Angle) else base[2]
		if spot.Angle ~= angle then
			spot.Angle = angle
		end
	end
	if light.Brightness ~= brightness then
		light.Brightness = brightness
	end
end

local function lights(rig: Rig, dt: number)
	local p = rig.player
	if not rig.beam and not rig.headlamp and p ~= player then
		return -- (your own view light works without either: it switches itself off)
	end
	local isLocal = p == player
	local on = p:GetAttribute("FlashlightOn") == true
	if isLocal and predictedLight ~= nil then
		on = predictedLight
	end
	local battery = p:GetAttribute("Battery") or 0
	on = on and battery > 0 and isActive(p)
	local t = os.clock()
	if on and battery < Config.LowBatteryFlicker then
		if t > rig.nextFlicker then
			rig.flicker = t + math.random() * 0.18
			rig.nextFlicker = t + 0.25 + math.random() * (battery / Config.LowBatteryFlicker) * 1.6
		end
		if t < rig.flicker then
			on = false
		end
	end
	local strength = math.clamp(battery / 30, 0.35, 1)
	-- Your own beam comes from the local aimed rig; the held model's lights are for others:
	-- the flashlight's, the lamp under the gun in their hands (the gun light), or with anything
	-- else in hand Career's headlamp (Config.headlamp).
	local item = equippedOf(rig)
	local gunLit = Config.gunLight(p, item)
	local lamp = if gunLit then rig.gunLamps[item] else nil
	local onHead = lamp == nil and Config.headlamp(p, item)
	local held = on and not isLocal and lamp == nil and not onHead
	local lampOn = on and not isLocal and lamp ~= nil
	-- (The gun light turned down low, Config.GunLightLow: dimmer, shorter, and never the super bulb.
	-- Yours as you set it, before the server's said so.
	-- With Config.LightSteps the flashlight in hand and the headlamp turn down the same way.)
	local low = (gunLit or Config.LightSteps)
		and (if isLocal then Avatar.isGunLightLow() else p:GetAttribute("GunLightLow") == true)
	local lowDim = if low then Config.GunLightLow.Brightness else 1
	local lowReach = if low then Config.GunLightLow.Range else 1
	if isLocal then
		viewLight(rig, on, strength * lowDim, dt, onHead, low)
	end
	local super = Config.ownsPerk(p, "SuperLight")
	-- (`low` is false for these two unless Config.LightSteps: then lowDim and lowReach are 1.)
	local lowHeld = low and not gunLit
	drive(
		rig.beam,
		held,
		super and not lowHeld,
		strength * (if lowHeld then lowDim else 1),
		if lowHeld then lowReach else 1
	)
	drive(
		rig.spill,
		held,
		super and not lowHeld,
		strength * (if lowHeld then lowDim else 1),
		if lowHeld then lowReach else 1
	)
	drive(rig.glow, held, false, strength)
	local hl = rig.headlamp
	if hl then
		local headOn = on and not isLocal and onHead
		drive(
			hl.beam,
			headOn,
			super and not lowHeld,
			strength * (if lowHeld then lowDim else 1),
			if lowHeld then lowReach else 1
		)
		drive(
			hl.spill,
			headOn,
			super and not lowHeld,
			strength * (if lowHeld then lowDim else 1),
			if lowHeld then lowReach else 1
		)
		local mat = if on and onHead then Enum.Material.Neon else Enum.Material.Glass
		if hl.lens and hl.lens.Material ~= mat then
			hl.lens.Material = mat
		end
	end
	if lamp then
		drive(lamp.beam, lampOn, super and not low, strength * lowDim, lowReach)
		drive(lamp.spill, lampOn, super and not low, strength * lowDim, lowReach)
	end
	for _, other in rig.gunLamps do
		if other ~= lamp then
			drive(other.beam, false, false, 1)
			drive(other.spill, false, false, 1)
		end
		local lens = other.lens
		local mat = if on and other == lamp then Enum.Material.Neon else Enum.Material.Glass
		if lens and lens.Material ~= mat then
			lens.Material = mat
		end
	end
	if rig.haze then
		rig.haze.Enabled = held
		-- The faint cone is a flat card: stop it where the light lands so it never pokes
		-- through the wall or floor they're pointing at (keeping the cone's taper).
		local hazeEnd = rig.hazeEnd
		local emitter = hazeEnd and hazeEnd.Parent
		if held and hazeEnd and emitter and emitter:IsA("BasePart") then
			aimParams.FilterDescendantsInstances = { rig.character }
			local hit = workspace:Raycast(emitter.Position, emitter.CFrame.LookVector * HAZE_LENGTH, aimParams)
			local len = if hit then math.max(0.5, hit.Distance - 0.4) else HAZE_LENGTH
			hazeEnd.Position = Vector3.new(0, 0, -len)
			rig.haze.Width1 = math.max(0.3, HAZE_WIDTH * len / HAZE_LENGTH)
		end
	end
	if rig.lens then
		local mat = if on and lamp == nil and not onHead then Enum.Material.Neon else Enum.Material.Glass
		if rig.lens.Material ~= mat then
			rig.lens.Material = mat
		end
	end
end

-- Your own body in first person (2026-12-16, the owner: "in first person we dont want to see our
-- own body"). "arms": on your own screen your chest and your legs aren't drawn in first person,
-- only your arms and hands and what they hold (a gun or a flashlight isn't left floating, a punch
-- is still seen): the rule a moped's saddle already had. "none": your arms neither, so what you
-- hold floats (on a moped the arms still show). "all": as it was till 2026-12-16, all of you but
-- your head and what's on it. Third person, and what everyone else sees of you, are untouched.
local FIRST_PERSON_BODY = "arms"

local function firstPersonBody(rig: Rig)
	local cam = workspace.CurrentCamera
	local head = rig.character:FindFirstChild("Head") :: BasePart?
	if not cam or not head then
		return
	end
	local hideAll = player:GetAttribute("Hidden") == true or cameraLocked() or seatedSelf(rig)
	-- (The cinematic view: the game's own camera isn't the picture, so one a wall has pushed up
	-- to your head hides nothing.)
	local firstPerson = not CineView.live() and (cam.CFrame.Position - head.Position).Magnitude < 2
	if not firstPerson and not hideAll then
		-- (Third person: all of you shows. Roblox's camera writes these only when the zoom moves,
		-- so a body hidden a moment ago (a seat, a hiding place, a cutscene) stayed invisible.
		-- What's in your hands is heldVisibility's, after this.)
		for _, part in rig.parts do
			if part.Parent and part.LocalTransparencyModifier ~= 0 then
				part.LocalTransparencyModifier = 0
			end
		end
		local face = head:FindFirstChildOfClass("Decal")
		if face and face.LocalTransparencyModifier ~= 0 then
			face.LocalTransparencyModifier = 0
		end
		return
	end
	-- (On a moped, Career/Moped: your arms and your gun show; your chest and your lap, sat in the
	-- bottom of the view, don't.)
	local seat = rig.humanoid.SeatPart
	local lap = seat ~= nil and seat:GetAttribute("GunSeat") == true
	for _, part in rig.parts do
		if part.Parent then
			local hidden = hideAll or part == head or part.Parent:IsA("Accessory") or part.Parent.Name == "Headlamp"
			if part.Parent == rig.character and (lap or FIRST_PERSON_BODY ~= "all") then
				-- (FIRST_PERSON_BODY: the same rule off the saddle; "none" takes the arms too, but not on it)
				local arm = string.find(part.Name, "Arm") ~= nil or string.find(part.Name, "Hand") ~= nil
				if not arm or (FIRST_PERSON_BODY == "none" and not lap) then
					hidden = true
				end
			end
			part.LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
	local face = head:FindFirstChildOfClass("Decal")
	if face then
		face.LocalTransparencyModifier = 1
	end
end

function Avatar.setPredictedLight(on: boolean?)
	predictedLight = on
end

-- Your gun light's low setting as you've just set it (UI/Hotbar's F), before the server has:
-- dropped once its attribute moves (Avatar.init), or after a moment if it never does.
function Avatar.setPredictedGunLow(low: boolean)
	predictedLow = low
	predictedLowAt = os.clock()
end

-- Is your gun light turned down low (Config.GunLightLow)? Kept while it's off or put away.
function Avatar.isGunLightLow(): boolean
	if predictedLow ~= nil and os.clock() - predictedLowAt < 1.5 then
		return predictedLow
	end
	predictedLow = nil
	return player:GetAttribute("GunLightLow") == true
end

function Avatar.setPredictedEquip(item: string)
	predictedEquip = item
	predictedEquipAt = os.clock()
end

-- A shot (client/Gun): `p`'s gun kicks up.
function Avatar.kick(p: Player)
	for _, rig in rigs do
		if rig.player == p then
			rig.kickStart = os.clock()
		end
	end
end

-- Your own dodge roll (client/Dodge): the turn starts at the press instead of waiting for the
-- server's counter.
function Avatar.roll()
	for _, rig in rigs do
		if rig.player == player then
			rig.rollStart = os.clock()
		end
	end
end

-- ...and it was cut short (something held you, or the server said no): the turn ends with it.
function Avatar.rollStop()
	for _, rig in rigs do
		if rig.player == player then
			rig.rollStart = -10
		end
	end
end

-- Local click: start the swing now instead of waiting for the server's counter.
function Avatar.swing()
	for _, rig in rigs do
		if rig.player == player then
			rig.swingStart = os.clock()
		end
	end
end

function Avatar.isLightOn(): boolean
	if predictedLight ~= nil then
		return predictedLight
	end
	return player:GetAttribute("FlashlightOn") == true
end

-- Camera: one Classic camera with a zoom range. Scroll / trackpad two-finger / pinch zooms;
-- zooming all the way in IS first person (the default camera locks the mouse there). Rounds
-- start zoomed in. V jumps between first person and over-the-shoulder. Spectating and the van
-- ride use a wider orbit range.
local ZOOM_MIN, ZOOM_MAX = 0.5, 14
local THIRD_PERSON_ZOOM = 8
-- THE SWITCH (2026-12-17, the owner: "also make it so we can zoom out more, it would be nice to
-- have a greater field of view for air battles"). In a town brawl the wheel (a trackpad's two
-- fingers, a pinch) takes the view out to BRAWL_ZOOM_MAX: on your feet, on a broom or a carpet,
-- with a pack on your back, and behind a car. V still snaps to THIRD_PERSON_ZOOM; the rest is the
-- wheel's. A click is aimed the same at any distance (client/Gun: from your head at whatever is
-- under the crosshair, and nothing between the camera and you counts). The helicopter has its own
-- range (Shared.Chopper's ZoomMax, further still). `false`: ZOOM_MAX everywhere, as it was.
local BRAWL_ZOOM_FAR = true
local BRAWL_ZOOM_MAX = 60
-- Where: `false`, a town brawl only (the player's Brawl attribute). `true`: a heist, base camp
-- and the lobby too. On since 2026-12-18, the owner: "when i pinch out, i want it so we can zoom
-- out more in third person, at least twice or three times as far potentially": the wheel went
-- out 14 studs there, and now BRAWL_ZOOM_MAX as in a brawl. (Indoors every wall pulls a camera
-- that far out straight back in, and outdoors on a job it looks over a house's fence for you.)
local ZOOM_FAR_ANYWHERE = true
local freeCamera = false
local zoomToken = 0
-- The cinematic view (2026-12-17; the switch, the owner's words and the lens: client/CineView):
-- V's third stop, where it's offered. Underneath it the game's own camera is third person's, held
-- at THIRD_PERSON_ZOOM and never drawn; the frame is drawn from CineView's far lens. Chosen
-- (cineOn) isn't always drawn: whatever takes the over-the-shoulder view away (a seat, down,
-- limp, hidden, a cutscene: wantShoulder) shows the game's own camera till it's over.
local cineOn = false
local cineTurn: Humanoid? = nil -- (whose body is turned to the aim here while it's drawn: farView)

local function setRange(lo: number, hi: number)
	-- Order matters: Min may never exceed Max, even for a moment.
	if lo > player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = hi
		player.CameraMinZoomDistance = lo
	else
		player.CameraMinZoomDistance = lo
		player.CameraMaxZoomDistance = hi
	end
end

-- How far out the wheel goes where you are (BRAWL_ZOOM_FAR).
local function zoomMax(): number
	if BRAWL_ZOOM_FAR and (ZOOM_FAR_ANYWHERE or player:GetAttribute("Brawl") == true) then
		return BRAWL_ZOOM_MAX
	end
	return ZOOM_MAX
end

-- Snap the zoom to a distance by briefly pinning the range there, then reopen the range.
local function zoomTo(distance: number)
	player.CameraMode = Enum.CameraMode.Classic
	zoomToken += 1
	local myToken = zoomToken
	setRange(distance, distance)
	task.delay(0.15, function()
		if myToken == zoomToken and not freeCamera then
			setRange(ZOOM_MIN, zoomMax())
		end
	end)
end

-- Knocked flat by a blast, you see yourself from outside till you're up (2026-12-14, the owner:
-- "if you get knocked down by a blast, it should put you in third person while you're in that
-- limp state, and then once you're out of it, put you back in your regular camera view before
-- the blast"). Limp is the Ragdoll attribute (server/Items' ragdoll, and Career/Wounds while
-- you're down); a blast's is one within LIMP_BLAST_GAP seconds of the server's BlastAt
-- (Career/Grenades: a grenade, a car or a pump going up). The zoom you had is kept (first
-- person, or however far back you were) and you're pulled out to LIMP_ZOOM; limp, the wheel
-- can't bring you nearer than LIMP_MIN, and V does nothing. On your feet again, the zoom you had.
-- Not in a seat, not spectating; a respawn or anything else that takes the camera
-- (Avatar.setFirstPerson) forgets it. LIMP_THIRD = false: the view stays where it is, as it was.
-- LIMP_BLAST_ONLY = false: any knock-down does it (a bat, a car, a bite), not only a blast's.
local LIMP_THIRD = true
local LIMP_BLAST_ONLY = true
local LIMP_ZOOM = 11
local LIMP_MIN = 6
local LIMP_BLAST_GAP = 1.5
local limpFrom: number? = nil -- (limp and pulled out: the zoom to go back to)

local function limpView()
	if not LIMP_THIRD then
		return
	end
	if player:GetAttribute("Ragdoll") ~= true then
		-- Up again: back to the view they had.
		local back = limpFrom
		limpFrom = nil
		if back and not freeCamera then
			zoomTo(back)
		end
		return
	end
	if limpFrom or freeCamera then
		return
	end
	if LIMP_BLAST_ONLY then
		local at = player:GetAttribute("BlastAt")
		if typeof(at) ~= "number" or math.abs(workspace:GetServerTimeNow() - at) > LIMP_BLAST_GAP then
			return
		end
	end
	local cam = workspace.CurrentCamera
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	if not cam or cam.CameraType ~= Enum.CameraType.Custom or not h or h.SeatPart then
		return
	end
	CineView.back() -- (this runs on the server's news: the cinematic view's lens may still be in the camera)
	local dist = (cam.CFrame.Position - cam.Focus.Position).Magnitude
	limpFrom = if dist < 1.6 then ZOOM_MIN else math.clamp(dist, ZOOM_MIN, zoomMax())
	-- (As zoomTo, but it reopens no nearer than LIMP_MIN while they're limp.)
	player.CameraMode = Enum.CameraMode.Classic
	zoomToken += 1
	local myToken = zoomToken
	local out = math.max(dist, LIMP_ZOOM)
	setRange(out, out)
	task.delay(0.15, function()
		if myToken == zoomToken and limpFrom and not freeCamera then
			setRange(LIMP_MIN, math.max(zoomMax(), out))
		end
	end)
end

-- Is the local camera currently in first person (zoomed fully in)?
function Avatar.isFirstPerson(): boolean
	local cam = workspace.CurrentCamera
	-- (The cinematic view: never, even with the game's own camera pushed up to your head by a wall.)
	if not cam or freeCamera or CineView.live() then
		return false
	end
	return (cam.CFrame.Position - cam.Focus.Position).Magnitude < 1.6
end

-- Spectate/escape call this with false; returning to play snaps back to first person.
function Avatar.setFirstPerson(on: boolean)
	limpFrom = nil -- (the camera's taken, or handed back in first person: no going back to before a blast)
	cineOn = false -- (...nor to the cinematic view)
	if on then
		freeCamera = false
		zoomTo(ZOOM_MIN)
	else
		freeCamera = true
		zoomToken += 1
		player.CameraMode = Enum.CameraMode.Classic
		setRange(6, 16)
	end
end

-- Aim the view along the body's facing, tipped down at the ground ahead: every spawn and the
-- end of every cutscene hand you control looking at the path, torch on it, instead of
-- wherever the last cutscene shot pointed. The default camera keeps whatever look it finds,
-- so setting it for a few frames after its update is enough.
local LOOK_DOWN = math.rad(-30)
local lookDownFrom, lookDownUntil = 0, 0
function Avatar.lookAtGround(delay: number?)
	lookDownFrom = os.clock() + (delay or 0)
	lookDownUntil = lookDownFrom + 0.12
end

local function applyLookDown()
	local t = os.clock()
	if t < lookDownFrom or t > lookDownUntil or freeCamera then
		return
	end
	local cam = workspace.CurrentCamera
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not cam or not root or cam.CameraType ~= Enum.CameraType.Custom or player:GetAttribute("Hidden") then
		return
	end
	local flat = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flat.Magnitude < 1e-3 then
		return
	end
	local dir = flat.Unit * math.cos(LOOK_DOWN) + Vector3.yAxis * math.sin(LOOK_DOWN)
	local pos = cam.CFrame.Position
	cam.CFrame = CFrame.lookAt(pos, pos + dir)
end

local SEATED_EYE = Vector3.new(0, -0.5, -0.1)

-- Third person is over the shoulder, as in a shooter: the mouse stays locked to the middle (it
-- turns the view without holding a button), the body turns with the view, and the camera sits
-- off the right shoulder so the crosshair (UI/HUD, local attribute ShoulderView) isn't on your
-- back. Shots go from your head to whatever's under the crosshair (client/Gun). Never seated,
-- hidden, crawling, limp, in a cutscene or with the camera taken.
local SHOULDER = Vector3.new(2.1, 0.35, 0)
local gameSettings = UserSettings():GetService("UserGameSettings")
local shoulderOn = false
local crosshairOn = false -- (the ShoulderView attribute: over the shoulder with the crosshair your aim)

local function wantShoulder(rig: Rig): boolean
	local cam = workspace.CurrentCamera
	if freeCamera or not cam or cam.CameraType ~= Enum.CameraType.Custom or Avatar.isFirstPerson() then
		return false
	end
	if rig.humanoid.SeatPart or rig.humanoid.Health <= 0 or cameraLocked() then
		return false
	end
	local status = player:GetAttribute("Status")
	return (status == "Alive" or status == "Lobby")
		and not player:GetAttribute("Hidden")
		and player:GetAttribute("Crawling") == nil
		and player:GetAttribute("Ragdoll") ~= true
		and player:GetAttribute("InCutscene") ~= true
end

-- (After the default camera's update, every frame: it sets these its own way out of first person.)
-- `far`: over the shoulder underneath the cinematic view. The mouse turns the aim as ever, but the
-- engine turns a body to the camera it draws from, the far lens: so not by the camera at all
-- (farView turns it to the aim), and no crosshair, the middle of that picture not being the aim.
local function setShoulder(on: boolean, far: boolean?)
	if on then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		gameSettings.RotationType = if far then Enum.RotationType.MovementRelative else Enum.RotationType.CameraRelative
	elseif shoulderOn and not Avatar.isFirstPerson() then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		gameSettings.RotationType = Enum.RotationType.MovementRelative
	end
	shoulderOn = on
	local crosshair = on and not far
	if crosshair ~= crosshairOn then
		crosshairOn = crosshair
		player:SetAttribute("ShoulderView", if crosshair then true else nil) -- (local only: never replicates)
	end
end

-- Over the shoulder right now (client/Gun aims from the head then)? Under the cinematic view too:
-- a shot is aimed there as it is over the shoulder.
function Avatar.isShoulderView(): boolean
	return shoulderOn
end

-- Is this frame drawn from the cinematic view's far lens (client/CineView)? Your own shots are
-- drawn whole then, as anybody's: nothing of them is by your eye.
function Avatar.isCinematic(): boolean
	return CineView.live()
end

-- The cinematic view, a frame of it (after the default camera's update, as shoulderPull).
local CINE_TURNS = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Landed] = true,
}

-- Out of it: your body's turning is the engine's again.
local function farViewOff()
	local h = cineTurn
	cineTurn = nil
	-- (On the scooter the turning is the scooter's: Career/Scooter gives it back itself.)
	if h and h.Parent and player:GetAttribute("CareerScooter") == nil then
		h.AutoRotate = true
	end
	CineView.stop()
end

local function farView(rig: Rig, dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		farViewOff()
		return
	end
	-- (The game's own camera stays third person's underneath: the wheel can't take it into first.)
	if player.CameraMinZoomDistance ~= THIRD_PERSON_ZOOM or player.CameraMaxZoomDistance ~= THIRD_PERSON_ZOOM then
		player.CameraMode = Enum.CameraMode.Classic
		zoomToken += 1 -- (nobody's about to open the range again)
		setRange(THIRD_PERSON_ZOOM, THIRD_PERSON_ZOOM)
	end
	-- Your body faces your aim, as over the shoulder: turned here, on your feet or in the air (a
	-- thing that flies you turns you itself, by the same camera; so does the scooter).
	local h = rig.humanoid
	if player:GetAttribute("CareerScooter") == nil then
		cineTurn = h
		if h.AutoRotate then
			h.AutoRotate = false
		end
		local root = rig.root
		if root and not h.PlatformStand and CINE_TURNS[h:GetState()] then
			local look = cam.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.05 then
				local at = root.Position
				root.CFrame = CFrame.lookAt(at, at + flat)
			end
		end
	end
	local head = rig.character:FindFirstChild("Head")
	local ok, err = pcall(CineView.step, cam, rig.character, if head and head:IsA("BasePart") then head else nil, dt)
	if not ok then
		warn("[Avatar] the cinematic view:", err)
		cineOn = false
		farViewOff()
		zoomTo(THIRD_PERSON_ZOOM)
	end
end

-- Aiming up, over the shoulder (2026-12-13). The default camera swings round a point by your
-- head, so looking up takes it down behind you, and through the ground: its own zoom lets it
-- pass a thin slab (a road's, a lawn's) and look up from under the map. Now the ground is a hard
-- limit: the camera stops AIM_CLEAR over it and, as you look further up, comes in along its own
-- line toward your shoulder instead (the owner's call: "the camera go closer to our player's
-- face"), about four studs off at the steepest and never under AIM_NEAR. A ray a frame, from the
-- swing point lowered by AIM_CLEAR, back along the look: where that meets ground (anything
-- facing up), the camera may be no further. Over open air (flying, a roof's edge) there's no
-- ground to meet and nothing changes.
local AIM_CLEAR = 2 -- (over the grass, too: nobody aims up to look at a lawn)
local AIM_NEAR = 2.2 -- (well clear of first person's 1.6: Avatar.isFirstPerson)
local AIM_EASE = 10 -- /s it eases back out as the ground lets go (in, it's at once)
local aimPull: number? = nil -- studs from the swing point it's held to; nil: not held
local pullParams = RaycastParams.new()
pullParams.FilterType = Enum.RaycastFilterType.Exclude
pullParams.IgnoreWater = true
pullParams.RespectCanCollide = true
local pullFor: Model? = nil

-- (After the default camera's update, each frame it's over the shoulder.)
local function shoulderPull(rig: Rig, dt: number)
	local cam = workspace.CurrentCamera
	if not cam then
		aimPull = nil
		return
	end
	if pullFor ~= rig.character then
		pullFor = rig.character
		pullParams.FilterDescendantsInstances = { rig.character }
	end
	local cf = cam.CFrame
	local focus, look = cam.Focus.Position, cf.LookVector
	local dist = (cf.Position - focus).Magnitude
	local limit = dist
	if look.Y > 0.03 and dist > AIM_NEAR then
		-- (Past a kerb's side, a low wall's: only what faces up is ground. The camera's own zoom
		-- still answers for whatever's really in the way.)
		local from, left = focus - Vector3.new(0, AIM_CLEAR, 0), dist
		for _ = 1, 3 do
			local hit = workspace:Raycast(from, -look * left, pullParams)
			if not hit then
				break
			end
			local gone = (hit.Position - from).Magnitude
			if hit.Normal.Y > 0.5 then
				limit = math.max(dist - left + gone, AIM_NEAR)
				break
			end
			left -= gone + 0.05
			if left <= 0.1 then
				break
			end
			from = hit.Position - look * 0.05
		end
	end
	local held = aimPull or dist
	held = if limit <= held then limit else held + (limit - held) * math.min(1, dt * AIM_EASE)
	if held >= dist - 0.02 then
		aimPull = nil
		return
	end
	aimPull = held
	cam.CFrame = cf.Rotation + (focus - look * held)
end

-- In a seat it's first person: no V. A bench, a stool: no zooming out either. A car's (or the
-- van's) seat: first person at the wheel, but scroll / pinch out to a view behind it, up to
-- CAR_ZOOM_MAX, to see the car on the road. Spectating / the escape shot (freeCamera) still take over.
local CAR_ZOOM_MAX = 32
local seatLocked = false
local function lockSeatedView(seated: boolean)
	local want = seated and not freeCamera
	if want == seatLocked then
		return
	end
	seatLocked = want
	if want then
		cineOn = false -- (a seat is first person: out of the cinematic view for good)
		zoomToken += 1
		if Seated.vehicle(player.Character) then
			player.CameraMode = Enum.CameraMode.Classic
			setRange(ZOOM_MIN, ZOOM_MIN)
			task.delay(0.2, function()
				if seatLocked and not freeCamera then
					setRange(ZOOM_MIN, math.max(CAR_ZOOM_MAX, zoomMax()))
				end
			end)
			return
		end
		setRange(ZOOM_MIN, ZOOM_MIN)
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		-- A lobby log or chair (Map/Props SitSpot): look the way it faces, at the fire. (A car's
		-- own camera, client/Vehicles/FreeCar, turns you to the windscreen.)
		local c = player.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local seat = h and h.SeatPart
		local camera = workspace.CurrentCamera
		if seat and seat.Name == "SitSpot" and camera then
			local eye = camera.CFrame.Position
			local look = seat.CFrame.LookVector
			camera.CFrame = CFrame.lookAt(eye, eye + Vector3.new(look.X, -0.18, look.Z))
		end
	elseif not freeCamera then
		zoomTo(ZOOM_MIN)
	end
end

-- V: first person <-> third person; where the cinematic view is offered (client/CineView: a town
-- brawl) it's the stop after third, and from it the key goes back to first. Returns true when
-- now out of first person.
function Avatar.toggleView(): boolean
	if freeCamera then
		return true
	end
	if seatLocked then
		return false
	end
	if limpFrom then
		return true -- (knocked flat by a blast: third person till they're up, limpView)
	end
	if cineOn then
		cineOn = false
		zoomTo(ZOOM_MIN)
		return false
	end
	local third = Avatar.isFirstPerson()
	if not third and CineView.offered() then
		-- (From third person. Its range is pinned where third person's zoom snaps to: farView.)
		cineOn = true
		player.CameraMode = Enum.CameraMode.Classic
		zoomToken += 1
		setRange(THIRD_PERSON_ZOOM, THIRD_PERSON_ZOOM)
		return true
	end
	zoomTo(if third then THIRD_PERSON_ZOOM else ZOOM_MIN)
	return third
end

function Avatar.init(crouchFn: () -> boolean, lockedFn: () -> boolean)
	getCrouch = crouchFn
	cameraLocked = lockedFn
	Avatar.setFirstPerson(true)
	player.CharacterAdded:Connect(function()
		-- every spawn (lobby, round start) begins in first person, looking at the ground ahead
		limpFrom = nil
		cineOn = false
		if not freeCamera then
			task.defer(zoomTo, ZOOM_MIN)
		end
		Avatar.lookAtGround(0.25) -- once the server has placed and turned the new body
	end)
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	player:GetAttributeChangedSignal("FlashlightOn"):Connect(function()
		predictedLight = nil
	end)
	player:GetAttributeChangedSignal("GunLightLow"):Connect(function()
		predictedLow = nil
	end)
	-- (Knocked flat by a blast: limpView. BlastAt too: it can land a moment after Ragdoll does.)
	player:GetAttributeChangedSignal("Ragdoll"):Connect(limpView)
	player:GetAttributeChangedSignal("BlastAt"):Connect(limpView)
	-- (Into a town brawl or out of one: how far out the wheel goes changes, BRAWL_ZOOM_FAR. Only a
	-- range that stands open on your feet: one pinned for a snap, the cinematic view, a seat or a
	-- limp body is opened again by whoever pinned it, with zoomMax then. Coming back in, the engine
	-- brings a camera that's further out than the new range to its edge.)
	player:GetAttributeChangedSignal("Brawl"):Connect(function()
		if freeCamera or seatLocked or cineOn or limpFrom then
			return
		end
		local lo, hi = player.CameraMinZoomDistance, player.CameraMaxZoomDistance
		if lo == ZOOM_MIN and hi > ZOOM_MIN and hi ~= zoomMax() then
			setRange(ZOOM_MIN, zoomMax())
		end
	end)

	RunService.Stepped:Connect(function(_, dt)
		for model, rig in rigs do
			if model.Parent and rig.humanoid.Health > 0 then
				pose(rig, dt)
			end
		end
	end)

	RunService:BindToRenderStep("GigglesAvatar", Enum.RenderPriority.Camera.Value + 10, function(dt)
		applyLookDown()
		local localRig = false
		for model, rig in rigs do
			if model.Parent then
				lights(rig, dt)
				localRig = localRig or rig.player == player
				if rig.player == player and rig.humanoid.Health > 0 then
					firstPersonBody(rig)
					local cam = workspace.CurrentCamera
					if cam and rig.root then
						rig.camInRoot = rig.root.CFrame:PointToObjectSpace(cam.CFrame.Position)
					end
					lockSeatedView(rig.humanoid.SeatPart ~= nil)
				elseif rig.player == player then
					lockSeatedView(false)
					setShoulder(false)
					if cineTurn or CineView.live() then
						farViewOff()
					end
				end
				heldVisibility(rig)
				if rig.player == player and rig.humanoid.Health > 0 then
					-- (Seated, the eye drops to where a sitting driver's is: the top of the car's
					-- own steering wheel shows at the bottom of the view.)
					local shoulder = wantShoulder(rig)
					if cineOn and not CineView.offered() then
						-- (The brawl's over: third person, as the game's own camera has been all along.)
						cineOn = false
						zoomTo(THIRD_PERSON_ZOOM)
					end
					local far = cineOn and shoulder
					setShoulder(shoulder, far)
					if far then
						farView(rig, dt)
					elseif cineTurn or CineView.live() then
						farViewOff()
					end
					if shoulder and not far then
						shoulderPull(rig, dt)
					else
						aimPull = nil
					end
					-- (Mid dodge roll in first person the eye ducks with the body: rollDip, 0 otherwise.)
					-- (The cinematic view, `far`: no offset, so the aim's line runs through your head, as a
					-- shot does.)
					rig.humanoid.CameraOffset = if rig.humanoid.SeatPart
						then SEATED_EYE
						elseif Avatar.isFirstPerson() then Vector3.new(0, -rig.rollDip, -0.35)
						elseif shoulder and not far then SHOULDER
						else Vector3.zero
				end
			end
		end
		if not localRig and view then
			setViewLight(view, false)
		end
		if not localRig and shoulderOn then
			setShoulder(false)
		end
		if not localRig and (cineTurn or CineView.live()) then
			farViewOff()
		end
		-- Share where we're looking so others see the flashlight arm move.
		local t = os.clock()
		local pitch = cameraPitch()
		if t - lastSendTime > 0.12 and math.abs(pitch - lastSentPitch) > 0.04 then
			lastSendTime = t
			lastSentPitch = pitch
			Net.Request:FireServer("Look", pitch)
		end
	end)
end

return Avatar
