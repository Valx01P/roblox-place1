-- ModuleScript → ServerScriptService.Server.Flame
-- The fire: the flamethrower's stream, the napalm launcher's globs (Config.Guns, Config.Flame), and
-- every other fire's (the fire staff's bolts, the molotovs, a wreck, the oxygen's fireballs).
-- The FLAMETHROWER (Config.Guns.Flamethrower: .Flame, no .Lob). From server/Gun's "Use", every
--   Cooldown while it's held (0.1 s) is one tick of the stream (Flame.fire): from the head along the
--   look, Range studs at the most, stopped by the first solid thing. Whatever's in it (a cone of
--   ConeAngle either side, nothing solid between) burns: a minion takes StreamDamage a tick and
--   catches fire, the teacher's licked, a bystander goes down as if shot (once in a while), a car
--   takes StreamCarDamage a tick. Where it ends, the floor under it is left burning (a PATCH: down
--   a wall to its foot, out of thin air onto what's STREAM_DROP below). Everyone's client draws it
--   ("FlameFx": shooter, from, to; client/Flame, the shooter's own from the click).
-- The NAPALM LAUNCHER (Config.Guns.NapalmLauncher: .Flame, .Lob). Each click (held: every Cooldown,
--   ~0.28 s) is one glob (Flame.lob), from the head along the look (Gun.use already lined that up
--   with the crosshair, first or third person), at the gun's GlobSpeed (plus yours, flying on 100%
--   oxygen), falling at GlobGravity.
--   The server flies every glob itself (GLOB_STEP), along Gun.cast's path: through every player
--   and anything you'd walk through; a night's pane breaks as it gets there (Flame.paneHit, Career/
--   Arms) or takes it as a round (Gun.glassHit). It bursts on the first creature, the teacher,
--   person, car or solid thing; into water it goes out. Everyone's client draws it ("NapalmFx":
--   shooter, id, from, vel at the launch; "NapalmHit": id, at, normal, what where it ends; client/
--   Flame, the shooter's own from the click).
--   Where it bursts: a fire PATCH on the floor under it (down a wall, off a roof's edge onto the
--   roof), now and then a spatter beside it, and within GlobRadius (Flame.igniteNear) a minion takes
--   GlobDamage and catches fire. A bystander (a night's locals) in it goes down as if shot, once in
--   a while. A car struck takes GlobCarDamage (Gun.carHit).
-- BURNING. A minion alight burns BurnTime seconds (refreshed while it's still in the flames or a
--   patch) for BurnDps (Minions.damage { source = "Fire", burn = true }: no knock or stagger each
--   tick), flames and a flickering glow on it. What dies burning is left charred, smoking a while.
--   The teacher can't burn, but he catches fire (Monster's burn, Config.Monster.Burn): he screams
--   with the pain as he catches light and keeps coming, slower, while the flames lick up his body
--   (Burn.Time after the last of it). Three licks on him in a few seconds and he goes down (15 s,
--   half a gun's knockdown; not again for a while once he's up). (Career's, killable: damage too.)
-- A PATCH burns PatchLife seconds and dies out over PatchFade, lighting everything round it like
--   the super flashlight (client/Flame flickers it). One lit within PatchMerge studs of another
--   just keeps that one going; at most PatchCap (the one longest left alone goes out). A patch sets
--   any minion that walks through it alight, and hurts a bystander who walks into it (as the stream
--   does, once in a while). Nothing here hurts a player (Flame.patch's opts.hurt can, but no fire
--   in the game uses it: the crew never burn in their own flames).
--   2026-12-14, the police's own fire (Flame.patch's opts.police; Career/CopTiers; the owner:
--   "they dont deal any damage to each other, their weapons dont hurt each other"): a patch that
--   burns no officer (a body with the attribute Officer) and is no heat to a car (Flame.heatAt
--   doesn't count it: theirs don't cook in it, and nobody's goes up beside them for it). It and
--   the crew's fire never feed one another: each side's patch stays that side's.
-- A POOL of fire is one big patch (Flame.spill's opts.radius: the ground a fireball leaves burning,
--   Career/Oxygen): flames on its middle and on a ring of spots round it, each on the floor there
--   and this side of any wall; in the fire is within POOL_SPOT of any of them. One landing on
--   another feeds it; it swallows the ordinary patches under it; at most PoolCap of them.
-- It's heard (Noise "Flame"): the gun's Noise where the stream starts or a glob bursts (a third of
--   it where a glob's fired), each at most every NoiseGap seconds a shooter.
-- Debug: GigglesDebug "flame" (Flame.debugSpray: the stream), "napalm" (Flame.debugLob: a glob).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)
local Clones = require(ReplicatedStorage.Shared.BrawlClones) -- (the clone ring: a clone's glob bursts as the clone's)
local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Dodge = require(script.Parent.Dodge) -- (the dodge roll: fire takes nothing off someone mid-roll)

local Flame = {}

-- True while a Bystanders.shot from here is on its way through whoever's hit (the stream, a glob's
-- burst, burning ground): what hit them was fire, whatever the one who lit it is holding now.
-- Career/CopTiers' FLAME_SUITS reads it (2026-12-14).
Flame.searing = false

local Game
local F = Config.Flame
local LIGHT_TAG = "FlameLight" -- (client/Flame flickers every PointLight with it, from its Base)
local FIRE = "rbxasset://textures/particles/fire_main.dds" -- (built in)
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE_LIGHT = Color3.fromRGB(255, 150, 70)
local CHAR = Color3.fromRGB(30, 25, 22)
local QUIET = Color3.fromRGB(232, 224, 210)
local BYSTANDER_GAP = 2 -- (a bystander in the flames goes down again at most this often)

local folder: Folder? = nil
local nextNoise: { [Player]: number } = {}
local nextTeacher: { [Player]: number } = {}
local lastLine: { [Player]: number } = {}
local bystanderAt: { [Model]: number } = {}
local licked: { [Model]: { emitter: ParticleEmitter, untilT: number } } = {}

type Burn = { untilT: number, by: Player?, nextTick: number, fx: { Instance } }
local burning: { [Model]: Burn } = {}

type Patch = {
	part: BasePart,
	at: Vector3,
	born: number,
	untilT: number,
	by: Player?,
	emitters: { [ParticleEmitter]: number }, -- (each one's own rate, for the fade)
	light: PointLight,
	bright: number, -- (the light's Brightness, burning at full)
	hurt: boolean?, -- (Flame.patch's: it burns players who stand in it too)
	police: boolean?, -- (Flame.patch's: the police's own: no officer burns in it, no car cooks)
	reach: number, -- studs round `at` it burns, flat (PatchRadius; a pool's own radius)
	spots: { Vector3 }?, -- a pool's: where its flames stand (its middle, then the ring)
}
-- (In the order they were last lit or fed: the first is the one longest left alone.)
local patches: { Patch } = {}
local PLAYER_BURN = 10 -- hp/s, standing in a patch that burns players (Flame.patch opts.hurt)
Flame.PlayerBurn = PLAYER_BURN -- (Career/Launchers' plasma fire burns at a multiple of it)
-- A pool of fire (Flame.spill's opts.radius): one big patch.
local POOL_RING = 6 -- spots round its middle...
local POOL_OUT = 0.62 -- ...this share of its radius out
local POOL_SPOT = 4.7 -- studs round each spot that are in the fire (the ring's are ~7.4 apart at 12)
local POOL_BED = 5 -- studs square, the bed of flames at each spot
local POOL_MERGE = 0.75 -- × its radius: another pool landing this near its middle just feeds it
local POOL_SWALLOW = 0.85 -- × its radius: the ordinary patches this near go out into it
local POOL_HEAT = 2 -- patches a pool counts as, to what stands in it (Flame.heatAt)
local STREAM_DROP = 14 -- studs the stream's fire falls (or runs down a wall) to the floor it lights

-- Flame.burn's: anything set alight (a body, a burnt-out car), burning down on a timer.
-- (fade: once it's burnt down, each emitter's rate and the glow's Base as they were, dying away.)
type Blaze = { fx: { Instance }, untilT: number, charAt: number?, fade: { [Instance]: number }? }
local blazes: { [Model]: Blaze } = {}

local function flames(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "Flames"
	f.Parent = workspace
	folder = f
	return f
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function fireColors(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 170)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 50)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 40, 16)),
	})
end

-- Flames rising off `parent` (a part: they come out of its whole volume).
local function fireEmitter(parent: Instance, rate: number, size: number, life: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flames"
	e.Texture = FIRE
	e.Color = fireColors()
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = seq(size, size * 0.25)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.2, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(life * 0.6, life)
	e.Speed = NumberRange.new(2, 5)
	e.SpreadAngle = Vector2.new(18, 18)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0, 5, 0)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Rotation = NumberRange.new(0, 360)
	e.Rate = rate
	e.Parent = parent
	return e
end

local function smokeEmitter(parent: Instance, rate: number, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(42, 38, 36))
	e.LightInfluence = 1
	e.Size = seq(size * 0.4, size)
	e.Transparency = seq(0.55, 1)
	e.Lifetime = NumberRange.new(2.5, 4.5)
	e.Speed = NumberRange.new(1.5, 3.5)
	e.SpreadAngle = Vector2.new(20, 20)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = Vector3.new(0.6, 1.2, 0)
	e.Drag = 0.6
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rate = rate
	e.Parent = parent
	return e
end

local function glow(parent: Instance, range: number, brightness: number): PointLight
	local l = Instance.new("PointLight")
	l.Name = "FireLight"
	l.Color = FIRE_LIGHT
	l.Range = range
	l.Brightness = brightness
	l.Shadows = false
	l:SetAttribute("Base", brightness)
	CollectionService:AddTag(l, LIGHT_TAG)
	l.Parent = parent
	return l
end

-- The world's own ray: past creatures, people, held props and anything you'd walk through.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false
rayParams.RespectCanCollide = false

local function solidRay(from: Vector3, dir: Vector3, ignore: { Instance }): RaycastResult?
	local skip = table.clone(ignore)
	table.insert(skip, flames())
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(skip, minions)
	end
	for _ = 1, 10 do
		rayParams.FilterDescendantsInstances = skip
		local r = workspace:Raycast(from, dir, rayParams)
		if not r then
			return nil
		end
		local part = r.Instance
		local model = part:FindFirstAncestorOfClass("Model")
		local alive = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
		if part == workspace.Terrain or (part.CanCollide and not alive) then
			return r
		end
		table.insert(skip, if alive then model :: Instance else part)
	end
	return nil
end

-- In the stream (a cone from `from` down `look`, `length` long), with nothing solid between?
local CONE = math.tan(math.rad(F.ConeAngle))
local function inStream(from: Vector3, look: Vector3, length: number, at: Vector3, ignore: { Instance }): boolean
	local off = at - from
	local along = off:Dot(look)
	if along < 0 or along > length + 1.5 then
		return false
	end
	if (off - look * along).Magnitude > 1.4 + along * CONE then
		return false
	end
	local dist = off.Magnitude
	if dist < 2 then
		return true
	end
	local block = solidRay(from, off.Unit * dist, ignore)
	return block == nil or block.Distance > dist - 1.5
end

-- Charred: what burned to death stays a black husk, smoking a while.
local function char(model: Model)
	if model:GetAttribute("Charred") then
		return
	end
	model:SetAttribute("Charred", true)
	local torso: BasePart? = nil
	for _, d in model:GetDescendants() do
		if d:IsA("SurfaceAppearance") then
			d:Destroy()
		elseif d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			if d:IsA("MeshPart") then
				pcall(function()
					(d :: MeshPart).TextureID = ""
				end)
			end
			d.Color = CHAR
			d.Material = Enum.Material.Slate
			if not torso or d.Name == "UpperTorso" or d.Name == "Torso" then
				torso = d
			end
		end
	end
	if torso then
		local s = smokeEmitter(torso, 5, 3)
		task.delay(14, function()
			s.Enabled = false
			task.delay(5, function()
				s:Destroy()
			end)
		end)
	end
end

local function extinguish(model: Model)
	local b = burning[model]
	if not b then
		return
	end
	burning[model] = nil
	for _, fx in b.fx do
		fx:Destroy()
	end
end

-- Set minion `model` alight (or keep it burning). The first catch staggers it; after that the fire
-- just eats at it.
local function ignite(model: Model, by: Player?, from: Vector3)
	local root = model.PrimaryPart
	if not root or model:GetAttribute("MinionState") == "Dead" then
		return
	end
	local t = os.clock()
	local b = burning[model]
	if b then
		b.untilT = t + F.BurnTime
		b.by = by or b.by
		return
	end
	local e = fireEmitter(root, 26, 2.2, 0.9)
	local l = glow(root, 16, 1.6)
	burning[model] = { untilT = t + F.BurnTime, by = by, nextTick = t + 0.5, fx = { e, l } }
	if Game.Minions.damage(model, from, F.StreamDamage, by, { source = "Fire" }) then
		char(model)
		extinguish(model)
	end
end

-- The teacher in the flames: fire licking up his body while he's alight.
local function lick(model: Model)
	local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso") or model.PrimaryPart
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local t = os.clock()
	local l = licked[model]
	local burn = Config.Monster.Burn.Time
	if l and l.emitter.Parent then
		l.untilT = t + burn
		return
	end
	licked[model] = { emitter = fireEmitter(torso, 30, 2.4, 0.8), untilT = t + burn }
end

local function onTeacher(player: Player, model: Model)
	local t = os.clock()
	if (nextTeacher[player] or 0) > t then
		return
	end
	nextTeacher[player] = t + F.TeacherGap
	for _, inst in Game.Monster.all() do
		if inst.model() == model then
			local took, outcome = inst.burn(player)
			if took then
				lick(model)
				if outcome == "Downed" then
					lastLine[player] = t
					Net.Event:FireClient(player, "Notify", "He's down. He won't stay down. Go.", QUIET)
				elseif t - (lastLine[player] or -10) > 8 then
					lastLine[player] = t
					Net.Event:FireClient(player, "Notify", "He's burning. Keep it on him.", QUIET)
				end
			end
			return
		end
	end
end

-- The floor ---------------------------------------------------------------------------------------
-- The floor and walls only (not players, creatures, people or the fire).
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
floorParams.IgnoreWater = false
local floorAt = -1
local FLOOR_STALE = 0.2 -- s the list of who's left out of it is good for (a stream asks ten times a second)
local DRIP = 40 -- studs down from a glob's burst to the floor it runs down onto

local function everyone(): { Instance }
	local list: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

local function refreshFloor()
	local t = os.clock()
	if t - floorAt < FLOOR_STALE then
		return
	end
	floorAt = t
	local skip = everyone()
	table.insert(skip, flames())
	local minions = workspace:FindFirstChild("Minions")
	if minions then
		table.insert(skip, minions)
	end
	for _, m in Game.Monster.models() do
		table.insert(skip, m)
	end
	if Game.Bystanders then
		for model in Game.Bystanders.shootable() do
			table.insert(skip, model)
		end
	end
	floorParams.FilterDescendantsInstances = skip
end

-- The floor under fire at `at` (stepped `normal` off what it struck: a wall's runs down to its
-- foot, a ceiling's drips to the floor): nil over nothing within `drop` (DRIP), or onto water.
local function floorUnder(at: Vector3, normal: Vector3, drop: number?): Vector3?
	local start = at + normal * 0.8 + Vector3.new(0, 0.6, 0)
	local r = workspace:Raycast(start, Vector3.new(0, -(drop or DRIP), 0), floorParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

-- `dist` from a floor point toward `angle`, on the floor there and this side of any wall. (`step`:
-- how far up or down the floor may be by then; 2.8 by default, a pool's ring more.)
local function spotFrom(center: Vector3, angle: number, dist: number, step: number?): Vector3?
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local lift = Vector3.new(0, 1.2, 0)
	if workspace:Raycast(center + lift, dir * dist, floorParams) then
		return nil
	end
	local r = workspace:Raycast(center + lift + dir * dist, Vector3.new(0, -(1.2 + (step or 2.8)), 0), floorParams)
	if r and r.Material ~= Enum.Material.Water then
		return r.Position
	end
	return nil
end

-- Patches ---------------------------------------------------------------------------------------
-- (Creatures keep out of one: server/Steer steers round every part tagged PATCH_TAG, a circle of
-- its Radius; and its FireZone's PathfindingModifier makes their paths pay dear to cross it.)
local PATCH_TAG = "GroundFire"
local PATCH_LABEL = "Fire"

local function removePatch(p: Patch)
	local i = table.find(patches, p)
	if i then
		table.remove(patches, i)
	end
	p.part:Destroy()
end

-- Is `pos` in patch `p`'s flames: within its reach, flat, and no more than `below` under it or
-- `above` over it? (A pool: within POOL_SPOT of any of its spots, each at its own height.)
local function inPatch(p: Patch, pos: Vector3, below: number, above: number): boolean
	local spots = p.spots
	if not spots then
		local off = pos - p.at
		return off.Y > -below and off.Y < above and off.X * off.X + off.Z * off.Z < p.reach * p.reach
	end
	local far = p.reach + POOL_SPOT
	local dx, dz = pos.X - p.at.X, pos.Z - p.at.Z
	if dx * dx + dz * dz > far * far then
		return false
	end
	for _, s in spots do
		local off = pos - s
		if off.Y > -below and off.Y < above and off.X * off.X + off.Z * off.Z < POOL_SPOT * POOL_SPOT then
			return true
		end
	end
	return false
end

-- A part of a patch: unseen, in nothing's way.
local function bed(name: string, size: Vector3, cf: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.CFrame = cf
	return part
end

-- Fire on the floor at `at`: a patch, or with `radius` a pool of fire that wide. Fire already
-- there is fed instead (it burns on, `life` from now at the least): nil. Else the new patch.
local function startPatch(
	at: Vector3,
	by: Player?,
	life: number?,
	hurt: boolean?,
	radius: number?,
	police: boolean?
): Patch?
	local t = os.clock()
	local lasts = life or F.PatchLife
	local wide = radius ~= nil and radius > F.PatchRadius + 1
	for i, p in patches do
		local fed: boolean
		if (p.police == true) ~= (police == true) then
			fed = false -- (the police's fire and the crew's never feed one another)
		elseif p.spots then
			-- (A pool: anything landing in its flames; another pool, near its middle.)
			local off = p.at - at
			fed = if wide
				then Vector3.new(off.X, 0, off.Z).Magnitude < p.reach * POOL_MERGE and math.abs(off.Y) < 8
				else inPatch(p, at, 6, 6)
		else
			fed = not wide and (p.at - at).Magnitude < F.PatchMerge
		end
		if fed then
			p.untilT = math.max(p.untilT, t + lasts) -- (keeps it going, and brings a dying one back)
			p.by = by or p.by
			p.hurt = p.hurt or hurt
			table.remove(patches, i) -- (to the back: the one longest left alone goes out first)
			table.insert(patches, p)
			return nil
		end
	end
	local reach = if wide then radius :: number else F.PatchRadius
	if wide then
		-- The ordinary patches under it go out into it; and no more than PoolCap pools.
		local pools, oldest = 0, nil
		for i = #patches, 1, -1 do
			local p = patches[i]
			local off = p.at - at
			if p.spots then
				pools += 1
				oldest = p
			elseif
				not p.hurt
				and Vector3.new(off.X, 0, off.Z).Magnitude < reach * POOL_SWALLOW
				and math.abs(off.Y) < 6
			then
				removePatch(p)
			end
		end
		if oldest and pools >= (F.PoolCap or 16) then
			removePatch(oldest)
		end
	end
	if #patches >= F.PatchCap then
		removePatch(patches[1]) -- (the one longest left alone)
	end
	local side = if wide then POOL_BED + 1 else 3.2
	local part = bed(
		"FirePatch",
		Vector3.new(side, 0.6, side),
		CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
	)
	local emitters = {}
	local fire = if wide then fireEmitter(part, 30, 5, 1.4) else fireEmitter(part, 34, 2.4, 1.2)
	emitters[fire] = fire.Rate
	-- (A few tall ones.)
	local tongues = if wide then fireEmitter(part, 8, 7.5, 1.9) else fireEmitter(part, 10, 3.6, 1.5)
	tongues.Name = "Tongues"
	emitters[tongues] = tongues.Rate
	local smoke = if wide then smokeEmitter(part, 7, 13) else smokeEmitter(part, 5, 6)
	emitters[smoke] = smoke.Rate
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = SPARK
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 170, 80))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = seq(0.16, 0.04)
	embers.Lifetime = NumberRange.new(1.2, 2.4)
	embers.Speed = if wide then NumberRange.new(5, 12) else NumberRange.new(3, 7)
	embers.SpreadAngle = Vector2.new(30, 30)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Acceleration = Vector3.new(0, 2, 0)
	embers.Drag = 1
	embers.Rate = if wide then 14 else 6
	embers.Parent = part
	emitters[embers] = embers.Rate
	-- A pool's ring: a bed of flames at each spot the floor's there for.
	local spots: { Vector3 }? = nil
	if wide then
		local list = { at }
		refreshFloor()
		local turn = math.random() * math.pi * 2
		for i = 1, POOL_RING do
			local spot = spotFrom(at, turn + i / POOL_RING * math.pi * 2, reach * POOL_OUT, 6)
			if spot then
				table.insert(list, spot)
				local b = bed(
					"Spot",
					Vector3.new(POOL_BED, 0.5, POOL_BED),
					CFrame.new(spot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
				)
				local e = fireEmitter(b, 12, 3.6, 1.2)
				emitters[e] = e.Rate
				b.Parent = part
			end
		end
		spots = list
	end
	-- (Up off the ground, so it lights the walls, the trees and whoever's near, not just the dirt.)
	local lift = Instance.new("Attachment")
	lift.Name = "LightAt"
	lift.Position = Vector3.new(0, if wide then 4 else 2.5, 0)
	lift.Parent = part
	local bright = if wide then F.PatchBrightness * 1.4 else F.PatchBrightness
	local light = glow(lift, if wide then math.min(60, F.PatchRange * 1.2) else F.PatchRange, bright)
	if Sounds.FlameCrackle and Sounds.FlameCrackle ~= "" then
		local s = Instance.new("Sound")
		s.Name = "Crackle"
		s.SoundId = Sounds.FlameCrackle
		s.Looped = true
		s.Volume = if wide then 0.4 else 0.22
		s.PlaybackSpeed = (if wide then 0.27 else 0.33) + math.random() * 0.06
		s.RollOffMinDistance = if wide then 12 else 6
		s.RollOffMaxDistance = if wide then 110 else 60
		s.Parent = part
		s:Play()
	end
	part:SetAttribute("Radius", reach)
	CollectionService:AddTag(part, PATCH_TAG)
	local zone = bed("FireZone", Vector3.new(reach * 2 + 1, 6, reach * 2 + 1), CFrame.new(at + Vector3.new(0, 2, 0)))
	local cost = Instance.new("PathfindingModifier")
	cost.Label = PATCH_LABEL
	cost.Parent = zone
	zone.Parent = part
	part.Parent = flames()
	local patch: Patch = {
		part = part,
		at = at,
		born = t,
		untilT = t + lasts,
		by = by,
		emitters = emitters,
		light = light,
		bright = bright,
		hurt = hurt,
		police = police,
		reach = reach,
		spots = spots,
	}
	table.insert(patches, patch)
	return patch
end

-- Players standing in a patch that burns them (every tick, 0.25 s).
local function scorch(p: Patch)
	for _, pl in Players:GetPlayers() do
		local c = pl.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not h or not r or h.Health <= 0 or h.SeatPart or pl:GetAttribute("Status") ~= "Alive" then
			continue
		end
		-- (Not someone mid dodge roll, server/Dodge: they go through it.)
		if inPatch(p, r.Position, 2, 6) and not Dodge.refuse(pl, "Fire", true) then
			local amount = Perks.taken(pl, PLAYER_BURN * 0.25) -- (Shared.CareerPerks' Armor: its share off it)
			if amount >= h.Health then
				pl:SetAttribute("DeathCause", "Burned")
			end
			h:TakeDamage(amount)
		end
	end
end

-- Every so often: the patches burn down (and out), and catch whatever walks through them.
local function tickPatches(t: number)
	local minions = workspace:FindFirstChild("Minions")
	local live: { Model } = {}
	if minions then
		for _, m in minions:GetChildren() do
			if
				m:IsA("Model")
				and m:GetAttribute("Minion")
				and m:GetAttribute("MinionState") ~= "Dead"
				and m.PrimaryPart
			then
				table.insert(live, m)
			end
		end
	end
	local people = if #patches > 0 and Game.Bystanders then Game.Bystanders.shootable() else nil
	for i = #patches, 1, -1 do
		local p = patches[i]
		if not p.part.Parent then
			table.remove(patches, i)
			continue
		end
		local k = 1
		if t > p.untilT then
			k = 1 - (t - p.untilT) / F.PatchFade
			if k <= 0 then
				removePatch(p)
				continue
			end
		end
		for e, rate in p.emitters do
			e.Rate = rate * k
		end
		p.light:SetAttribute("Base", p.bright * k)
		p.light.Brightness = p.bright * k
		if k > 0.3 and p.hurt then
			scorch(p)
		end
		if k > 0.3 and Game.Brawl then
			-- (A town brawl, Career/Brawl: a rival's fire burns you; your own never does.)
			for _, r in Game.Brawl.rivals(p.by) do
				if inPatch(p, r.root.Position, 2, 6) then
					Game.Brawl.hit(p.by, r.who, "Fire")
				end
			end
		end
		if k > 0.3 and people then
			-- People who walk into it (residents, guards, police) are hurt by it, as by the stream.
			for npc, part in people do
				if p.police and npc:GetAttribute("Officer") then
					continue -- (the police's own fire: no officer burns in it)
				end
				if inPatch(p, part.Position, 3, 6) and t - (bystanderAt[npc] or -10) > BYSTANDER_GAP then
					bystanderAt[npc] = t
					local off = part.Position - p.at
					local away = Vector3.new(off.X, 0, off.Z)
					away = if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis
					Flame.searing = true -- (it's fire that's on them: Career/CopTiers' FLAME_SUITS)
					pcall(Game.Bystanders.shot, npc, p.at, p.by, away * 10 + Vector3.new(0, 12, 0))
					Flame.searing = false
				end
			end
		end
		if k > 0.3 then
			for _, m in live do
				if inPatch(p, (m.PrimaryPart :: BasePart).Position, 6, 6) then
					ignite(m, p.by, p.at)
				end
			end
		end
	end
end

local function tickBurning(t: number)
	for model, b in burning do
		local root = model.PrimaryPart
		if not model.Parent or not root then
			burning[model] = nil
			continue
		end
		if model:GetAttribute("MinionState") == "Dead" then
			char(model) -- (it died on fire, whatever finished it)
			extinguish(model)
		elseif t > b.untilT then
			extinguish(model)
		elseif t >= b.nextTick then
			b.nextTick = t + 0.5
			local opts = { source = "Fire", burn = true }
			if Game.Minions.damage(model, root.Position, F.BurnDps * 0.5, b.by, opts) then
				char(model)
				extinguish(model)
			end
		end
	end
	for model, l in licked do
		if t > l.untilT or not model.Parent then
			l.emitter:Destroy()
			licked[model] = nil
		end
	end
end

-- The stream -------------------------------------------------------------------------------------
-- (The flamethrower's. The napalm launcher lobs globs instead, Flame.lob below.)

-- One tick of `player`'s stream (server/Gun.use: owned, in hand, able, off cooldown). `from` and
-- `look` as Gun lined them up; `inRound`: out on a night (not the lobby). Returns where it ended,
-- the floor it lit there (nil: none within STREAM_DROP, or water) and how many it caught this
-- tick: creatures, the teacher, people, a car (Flame.debugSpray's).
function Flame.fire(
	player: Player,
	gun: any,
	from: Vector3,
	look: Vector3,
	inRound: boolean
): (Vector3, Vector3?, number)
	local character = player.Character
	local ignore: { Instance } = { character :: Instance }
	local hit = solidRay(from, look * gun.Range, ignore)
	local to = if hit then hit.Position else from + look * gun.Range
	local length = (to - from).Magnitude
	-- Where it ends, the floor burns: under what it struck (up a wall, the fire runs down to its
	-- foot), or out in thin air whatever's below what falls from it.
	local floor: Vector3? = nil
	if not hit or hit.Material ~= Enum.Material.Water then
		refreshFloor()
		floor = floorUnder(to, if hit then hit.Normal else Vector3.zero, STREAM_DROP)
		if floor then
			startPatch(floor, player)
		end
	end
	Net.Event:FireAllClients("FlameFx", player, from, to)
	local caught = 0
	if not inRound then
		return to, floor, caught -- (the lobby: the fire on the ground, nothing more)
	end
	local t = os.clock()
	local minions = workspace:FindFirstChild("Minions")
	for _, m in if minions then minions:GetChildren() else {} do
		local root = if m:IsA("Model") then m.PrimaryPart else nil
		if
			root
			and m:GetAttribute("Minion")
			and m:GetAttribute("MinionState") ~= "Dead"
			and inStream(from, look, length, root.Position, ignore)
		then
			caught += 1
			if burning[m] then
				burning[m].untilT = t + F.BurnTime
				if Game.Minions.damage(m, from, F.StreamDamage, player, { source = "Fire", burn = true }) then
					char(m)
					extinguish(m)
				end
			else
				ignite(m, player, from)
			end
		end
	end
	for _, model in Game.Monster.models() do
		local part = model:FindFirstChild("UpperTorso") or model.PrimaryPart
		if part and part:IsA("BasePart") and inStream(from, look, length, part.Position, ignore) then
			caught += 1
			onTeacher(player, model)
		end
	end
	-- (A town brawl, Career/Brawl: the stream's on a rival, a tick of it off their health.)
	for _, r in if Game.Brawl then Game.Brawl.rivals(player) else {} do
		if inStream(from, look, length, r.root.Position, ignore) then
			caught += 1
			Game.Brawl.hit(player, r.who, "Flamethrower")
		end
	end
	if Game.Bystanders then
		for npc, part in Game.Bystanders.shootable() do
			if part:IsA("BasePart") and inStream(from, look, length, part.Position, ignore) then
				caught += 1
				if t - (bystanderAt[npc] or -10) > BYSTANDER_GAP then
					bystanderAt[npc] = t
					local push = Vector3.new(look.X, 0, look.Z)
					push = if push.Magnitude > 0.1 then push.Unit * 26 else Vector3.zero
					Flame.searing = true -- (it's fire that's on them: Career/CopTiers' FLAME_SUITS)
					local ok, err = pcall(Game.Bystanders.shot, npc, from, player, push + Vector3.new(0, 12, 0))
					Flame.searing = false
					if not ok then
						error(err, 0)
					end
				end
			end
		end
	end
	-- A car it's playing on (its end on the bodywork).
	local G = Game.Gun
	if hit and G and typeof(G.carAt) == "function" and typeof(G.carHit) == "function" and G.carAt(hit.Instance) then
		caught += 1
		-- ("Stream": it leaves the car alight, Shared.Vehicles.Wreck.Lights: the fire it lays under
		-- it then burns it, with ONLY_ATTACKS on. So "Glob", below.)
		G.carHit(hit.Instance, gun.StreamCarDamage or 2, player, "Stream")
	end
	if t >= (nextNoise[player] or 0) then
		nextNoise[player] = t + F.NoiseGap
		Game.Noise.emit(from, gun.Noise, "Flame", player)
	end
	return to, floor, caught
end

-- Blazes: burning down, out, and charred when it's time.
local function tickBlazes(t: number)
	for model, b in blazes do
		if b.charAt and t >= b.charAt then
			b.charAt = nil
			if model.Parent then
				char(model)
			end
		end
		-- Burnt down: it dies away over PatchFade, as a patch does, then it's out. (Lit again by
		-- Flame.burn meanwhile, it's back as it was.)
		local k = if t > b.untilT then 1 - (t - b.untilT) / F.PatchFade else 1
		if k < 1 and k > 0 and model.Parent then
			local fade = b.fade
			if not fade then
				local saved: { [Instance]: number } = {}
				for _, fx in b.fx do
					if fx:IsA("ParticleEmitter") then
						saved[fx] = fx.Rate
					elseif fx:IsA("PointLight") then
						saved[fx] = tonumber(fx:GetAttribute("Base")) or fx.Brightness
					end
				end
				b.fade = saved
				fade = saved
			end
			for fx, base in fade :: { [Instance]: number } do
				if fx:IsA("ParticleEmitter") then
					fx.Rate = base * k
				elseif fx:IsA("PointLight") then
					fx:SetAttribute("Base", base * k)
					fx.Brightness = base * k
				end
			end
		elseif k >= 1 and b.fade then
			for fx, base in b.fade do
				if fx:IsA("ParticleEmitter") then
					fx.Rate = base
				elseif fx:IsA("PointLight") then
					fx:SetAttribute("Base", base)
					fx.Brightness = base
				end
			end
			b.fade = nil
		end
		if k <= 0 or not model.Parent then
			blazes[model] = nil
			for _, fx in b.fx do
				if fx:IsA("ParticleEmitter") or fx:IsA("PointLight") then
					(fx :: any).Enabled = false
				end
			end
			task.delay(4, function()
				for _, fx in b.fx do
					fx:Destroy()
				end
			end)
		end
	end
end

-- A fire patch on the ground at `at` (a spill of burning fuel: a car gone up, a bottle broken).
-- opts.life: how long it burns (default PatchLife); opts.hurt: it burns players who stand in it
-- (the flamethrower's never do). Creatures that walk through catch, as with any patch.
-- opts.police: the police's own fire (the header): no officer burns in it, no car cooks in it.
function Flame.patch(at: Vector3, by: Player?, opts: { [string]: any }?)
	local o = opts or {}
	startPatch(at, by, if typeof(o.life) == "number" then o.life else nil, o.hurt == true, nil, o.police == true)
end

-- Set `model` alight for `seconds` (a body thrown burning from a wreck, a burnt-out car): flames
-- off its biggest parts (or opts.parts), a glow, smoke if opts.smoke; opts.charAfter: seconds till
-- it's a black husk (nil: never). opts.rate / size / range: the flames' and the glow's.
function Flame.burn(model: Model, seconds: number, opts: { [string]: any }?)
	local o = opts or {}
	local t = os.clock()
	local b = blazes[model]
	if b then
		b.untilT = math.max(b.untilT, t + seconds)
		return
	end
	local parts: { BasePart } = {}
	if typeof(o.parts) == "table" then
		for _, p in o.parts do
			if typeof(p) == "Instance" and p:IsA("BasePart") then
				table.insert(parts, p)
			end
		end
	else
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 0.9 and d.Name ~= "HumanoidRootPart" then
				table.insert(parts, d)
			end
		end
		table.sort(parts, function(x, y)
			return x.Size.Magnitude > y.Size.Magnitude
		end)
	end
	local fx: { Instance } = {}
	local most = if typeof(o.count) == "number" then o.count else 6
	local rate = if typeof(o.rate) == "number" then o.rate else 16
	local size = if typeof(o.size) == "number" then o.size else 2.2
	for i = 1, math.min(#parts, most) do
		local e = fireEmitter(parts[i], rate, size, 1.1)
		-- (Whatever way up it lies, a wreck on its roof, a body on its side: the flames rise in the
		-- world, not off the part's own top.)
		e.Speed = NumberRange.new(0.3, 1.2)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, 11, 0)
		table.insert(fx, e)
	end
	local first = parts[1]
	if first then
		table.insert(fx, glow(first, if typeof(o.range) == "number" then o.range else 26, 1.8))
		if o.smoke then
			table.insert(fx, smokeEmitter(first, 10, 9))
		end
	end
	blazes[model] = {
		fx = fx,
		untilT = t + seconds,
		charAt = if typeof(o.charAfter) == "number" then t + o.charAfter else nil,
	}
end

-- Every patch out (Studio debug, or a fresh map).
function Flame.clear()
	for i = #patches, 1, -1 do
		removePatch(patches[i])
	end
	for model in burning do
		extinguish(model)
	end
	for model, b in blazes do
		blazes[model] = nil
		for _, fx in b.fx do
			fx:Destroy()
		end
	end
end

-- Fire round `pos` right now: how many live patches within `radius` (flat; up to 6 above or
-- below), and who lit the newest of them. A pool of fire counts from its edge, as POOL_HEAT of
-- them. (Career/Wrecks: a car left burning goes up.)
function Flame.heatAt(pos: Vector3, radius: number): (number, Player?)
	local t = os.clock()
	local n, by, newest = 0, nil, -math.huge
	for _, p in patches do
		if t > p.untilT or not p.part.Parent or p.police then
			continue -- (burnt down; or the police's own, which cooks no car)
		end
		local off = p.at - pos
		local reach = if p.spots then radius + p.reach - F.PatchRadius else radius
		if Vector3.new(off.X, 0, off.Z).Magnitude < reach and math.abs(off.Y) < 6 then
			n += if p.spots then POOL_HEAT else 1
			if p.born > newest then
				newest, by = p.born, p.by
			end
		end
	end
	return n, by
end

-- How many patches are burning, and how many of them are pools of fire (debug).
function Flame.count(): (number, number)
	local pools = 0
	for _, p in patches do
		if p.spots then
			pools += 1
		end
	end
	return #patches, pools
end

-- How many creatures are alight right now (debug).
function Flame.alight(): number
	local n = 0
	for _ in burning do
		n += 1
	end
	return n
end

-- (Arms, phase 2e: the fire staff and the molotov.) Fire round `pos` right now, a bolt landing or
-- a bottle bursting: every live creature within `radius` (flat; up to 6 above or below) catches
-- fire, or burns on, after opts.damage as a blow of fire first (Minions.damage { source = "Fire" });
-- so does the teacher, licked as by the stream (Monster's burn; killable in Career: opts.damage
-- too). opts.hit: a creature or the teacher struck square, counted whatever its distance. Never a
-- player. Returns how many caught.
function Flame.igniteNear(pos: Vector3, radius: number, by: Player?, opts: { [string]: any }?): number
	local o = opts or {}
	local dmg = if typeof(o.damage) == "number" then o.damage else 0
	local struck = if typeof(o.hit) == "Instance" then o.hit else nil
	local n = 0
	local function near(at: Vector3): boolean
		local off = at - pos
		return Vector3.new(off.X, 0, off.Z).Magnitude <= radius and math.abs(off.Y) < 6
	end
	local minions = workspace:FindFirstChild("Minions")
	for _, m in if minions then minions:GetChildren() else {} do
		local root = if m:IsA("Model") then m.PrimaryPart else nil
		if
			root
			and m:GetAttribute("Minion")
			and m:GetAttribute("MinionState") ~= "Dead"
			and (m == struck or near(root.Position))
		then
			n += 1
			if dmg > 0 and Game.Minions.damage(m, pos, dmg, by, { source = "Fire" }) then
				char(m)
				extinguish(m)
			else
				ignite(m, by, pos)
			end
		end
	end
	for _, model in Game.Monster.models() do
		local part = model:FindFirstChild("UpperTorso") or model.PrimaryPart
		if part and part:IsA("BasePart") and (model == struck or near(part.Position)) then
			n += 1
			if dmg > 0 and typeof(Game.Monster.damage) == "function" then
				pcall(Game.Monster.damage, model, dmg, by, "Fire", pos)
			end
			if by then
				onTeacher(by, model)
			end
		end
	end
	return n
end

-- (Arms, phase 2e.) A patch as Flame.patch lights one (a minute; never hurts a player), with
-- opts.glow its light's share of a patch's reach (0: no light of its own: a molotov's ring and a
-- bolt's spatters, lit by the patch in their middle). Merged into a patch already there, that one
-- keeps its own light. opts.radius (wider than a patch's own): a POOL of fire that many studs
-- round `at` instead (the oxygen's fireballs; `at` on the floor), its own light whatever opts.glow.
-- Returns whether a new patch was lit.
function Flame.spill(at: Vector3, by: Player?, opts: { [string]: any }?): boolean
	local o = opts or {}
	local life = if typeof(o.life) == "number" then o.life else nil
	local p = startPatch(at, by, life, false, if typeof(o.radius) == "number" then o.radius else nil)
	if not p then
		return false
	end
	if typeof(o.glow) == "number" and not p.spots then
		if o.glow <= 0 then
			p.light.Enabled = false
		else
			p.light.Range = F.PatchRange * math.min(o.glow, 1)
		end
	end
	return true
end

-- Napalm ------------------------------------------------------------------------------------------
-- (The launcher's globs, Flame.lob: flown here GLOB_STEP at a time, burst where they meet something.)

type Glob = {
	id: number,
	by: Player,
	gun: any,
	at: Vector3,
	vel: Vector3,
	born: number,
	last: number, -- (when it was last moved on)
	inRound: boolean,
	report: { [string]: any }?, -- (Flame.debugLob's: where it ended, and on what)
}
local globs: { Glob } = {}
local globSeq = 0
local globStepAt = 0
local GLOB_STEP = 1 / 20 -- s: how often the globs in the air move on (each a cast along the way)
local GLOBS_EACH = 30 -- in the air at once, a shooter (a cap on the server's work: more are refused)
local GLOB_SPATTER = 0.35 -- a glob's chance of a second patch beside the first
local SPATTER = { 5.2, 6 } -- studs out from the first (PatchMerge is 5: nearer would just feed it)
local INHERIT_MAX = 140 -- studs/s of a flier's own speed a glob carries, at the most
local nextBurstNoise: { [Player]: number } = {}

-- A night's glass in a glob's way, set by Career/Arms (its panes break outright as a glob gets
-- there): (pane, by, at, dir) → true when the glob goes on through. Unset, Gun.glassHit's rule
-- holds (a round's hole, and on).
Flame.paneHit = nil :: ((BasePart, Player?, Vector3, Vector3) -> boolean)?

-- Water by itself (a glob into it goes out).
local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.IgnoreWater = false

-- Glob `g` bursts on `hit` (Gun.cast's): the fire on the floor under it, and round it whatever's in
-- reach alight.
local function burst(g: Glob, hit: any)
	local gun, by = g.gun, g.by
	local centre = hit.position + hit.normal * 0.6
	Net.Event:FireAllClients("NapalmHit", g.id, hit.position, hit.normal, hit.kind)
	refreshFloor()
	local floor = floorUnder(hit.position, hit.normal)
	if floor then
		Flame.spill(floor, by)
		if math.random() < GLOB_SPATTER then
			local dist = SPATTER[1] + math.random() * (SPATTER[2] - SPATTER[1])
			local spot = spotFrom(floor, math.random() * math.pi * 2, dist)
			if spot then
				Flame.spill(spot, by, { glow = 0 })
			end
		end
	end
	if g.report then
		g.report.at, g.report.what, g.report.floor = hit.position, hit.kind, floor
	end
	if not g.inRound then
		return -- (the lobby: the fire on the ground, nothing more)
	end
	if hit.kind == "Car" and typeof(Game.Gun.carHit) == "function" then
		Game.Gun.carHit(hit.part, gun.GlobCarDamage or 8, by, "Glob")
	end
	local radius = gun.GlobRadius or 5
	local struck = if hit.kind == "Minion" or hit.kind == "Monster" then hit.who else nil
	local caught = Flame.igniteNear(centre, radius, by, { damage = gun.GlobDamage or 1, hit = struck })
	if g.report then
		g.report.caught = caught
	end
	if Game.Brawl then
		Game.Brawl.splash(by, gun.Id, centre, radius) -- (a town brawl: the burst's on a rival)
	end
	-- People in it go down as if shot (police count it, residents die of it), once in a while.
	local B = Game.Bystanders
	local t = os.clock()
	if B then
		local along = Vector3.new(g.vel.X, 0, g.vel.Z)
		along = if along.Magnitude > 0.1 then along.Unit else Vector3.xAxis
		for npc, part in B.shootable() do
			local square = hit.kind == "Bystander" and hit.who == npc
			if
				(square or (part.Position - centre).Magnitude <= radius + 1)
				and t - (bystanderAt[npc] or -10) > BYSTANDER_GAP
				and not B.isDead(npc)
			then
				bystanderAt[npc] = t
				local away = Vector3.new(part.Position.X - centre.X, 0, part.Position.Z - centre.Z)
				away = if away.Magnitude > 0.1 then away.Unit else along
				Flame.searing = true -- (it's fire that's on them: Career/CopTiers' FLAME_SUITS)
				local ok, err = pcall(B.shot, npc, centre, by, away * 18 + Vector3.new(0, 12, 0))
				Flame.searing = false
				if not ok then
					warn("[Flame] napalm on a bystander failed:", err)
				end
			end
		end
	end
	if Game.Noise and t >= (nextBurstNoise[by] or 0) then
		nextBurstNoise[by] = t + F.NoiseGap
		Game.Noise.emit(centre, gun.Noise, "Flame", by)
	end
end

-- Every glob in the air on by its own time since it last moved (gravity and all), along Gun.cast's
-- path: what it meets, it bursts on (after the loop: nothing in here waits); into water it goes out.
local function stepGlobs(t: number)
	local cast = Game.Gun and Game.Gun.cast
	if typeof(cast) ~= "function" then
		table.clear(globs)
		return
	end
	local skip = everyone()
	local hook = Flame.paneHit
	local glass = if hook
		then function(part: BasePart, at: Vector3, _normal: Vector3, shooter: Player, dir: Vector3): boolean
			local ok, through = pcall(hook, part, shooter, at, dir)
			return ok and through == true
		end
		else nil
	waterParams.FilterDescendantsInstances = { workspace.Terrain }
	local bursts: { { g: Glob, hit: any } } = {}
	for i = #globs, 1, -1 do
		local g = globs[i]
		if not g.by.Parent then
			table.remove(globs, i) -- (they left: their fire with them)
			continue
		end
		local dt = math.min(t - g.last, 0.25) -- (a hitch: on as far as the clients drew it, near enough)
		g.last = t
		local fall = Vector3.new(0, -(g.gun.GlobGravity or 55), 0)
		local nextAt = g.at + g.vel * dt + fall * (0.5 * dt * dt)
		local seg = nextAt - g.at
		local hit = cast(g.by, g.at, seg, { ignore = skip, glass = glass })
		local wet = workspace:Raycast(g.at, seg, waterParams)
		if
			wet
			and wet.Material == Enum.Material.Water
			and (not hit or wet.Distance <= (hit.position - g.at).Magnitude)
		then
			table.remove(globs, i)
			Net.Event:FireAllClients("NapalmHit", g.id, wet.Position, wet.Normal, "Water")
			if g.report then
				g.report.at, g.report.what = wet.Position, "Water"
			end
		elseif hit then
			table.remove(globs, i)
			table.insert(bursts, { g = g, hit = hit })
		else
			g.at = nextAt
			g.vel += fall * dt
			if t - g.born > (g.gun.GlobLife or 10) or nextAt.Y < workspace.FallenPartsDestroyHeight then
				table.remove(globs, i)
				Net.Event:FireAllClients("NapalmHit", g.id, nextAt, Vector3.yAxis, "Gone")
				if g.report then
					g.report.at, g.report.what = nextAt, "Gone"
				end
			end
		end
	end
	for _, b in bursts do
		local ok, err = pcall(Clones.run, b.g, burst, b.g, b.hit)
		if not ok then
			warn("[Flame] a glob's burst failed:", err)
		end
	end
end

local function launch(player: Player, gun: any, from: Vector3, vel: Vector3, inRound: boolean): Glob
	globSeq += 1
	local t = os.clock()
	local g: Glob = {
		id = globSeq,
		by = player,
		gun = gun,
		at = from,
		vel = vel,
		born = t,
		last = t,
		inRound = inRound,
	}
	table.insert(globs, g)
	Clones.mark(g)
	Net.Event:FireAllClients("NapalmFx", player, g.id, from, vel)
	if inRound and Game.Noise and t >= (nextNoise[player] or 0) then
		nextNoise[player] = t + F.NoiseGap
		Game.Noise.emit(from, gun.Noise / 3, "Flame", player)
	end
	return g
end

-- One glob from `player`'s launcher (server/Gun.use: owned, in hand, able, off its cooldown), from
-- `from` down `look` as Gun lined them up; `inRound`: out on a night (not the lobby). Flying on
-- 100% oxygen it carries your own speed, and leaves from `origin` (the camera's, at your head:
-- where you are on your own screen, the server's copy of you lagging behind).
function Flame.lob(player: Player, gun: any, from: Vector3, look: Vector3, inRound: boolean, origin: any?)
	local mine = 0
	for _, g in globs do
		if g.by == player then
			mine += 1
		end
	end
	if mine >= GLOBS_EACH then
		return
	end
	local vel = look * (gun.GlobSpeed or 110)
	local c = player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = c and c:FindFirstChild("Head") :: BasePart?
	if root and head and CareerShared.oxygenActive(player) then
		local v = root.AssemblyLinearVelocity
		if v.Magnitude > INHERIT_MAX then
			v = v.Unit * INHERIT_MAX
		end
		vel += v
		local slack = 6 + v.Magnitude * 0.35
		if typeof(origin) == "Vector3" and origin == origin and (origin - head.Position).Magnitude < slack then
			from = origin
		end
	end
	launch(player, gun, from, vel, inRound)
end

-- The look that lobs a glob from `from` onto `to` at `speed` under `g` (`high`: the mortar's steep
-- arc, not the flat one); out of reach, 45° toward it.
local function aimAt(from: Vector3, to: Vector3, speed: number, g: number, high: boolean): Vector3
	local d = to - from
	local level = Vector3.new(d.X, 0, d.Z)
	local x = level.Magnitude
	if x < 0.5 then
		return if d.Y >= 0 then Vector3.yAxis else -Vector3.yAxis
	end
	local v2 = speed * speed
	local disc = v2 * v2 - g * (g * x * x + 2 * d.Y * v2)
	local angle = math.rad(45)
	if disc >= 0 then
		local r = math.sqrt(disc)
		angle = math.atan((v2 + (if high then r else -r)) / (g * x))
	end
	return (level.Unit * math.cos(angle) + Vector3.yAxis * math.sin(angle)).Unit
end

-- The police's own fire ---------------------------------------------------------------------------
-- 2026-12-14 (Career/CopTiers; the owner: "super swat police ... some will have flame throwers,
-- napalm ... they dont deal any damage to each other, their weapons dont hurt each other"). Their
-- flamethrower's stream and their launcher's globs, with the police's own numbers. Unlike the
-- crew's, this fire burns players (the crew never burn in their own); like every patch it sets a
-- creature that walks through it alight. It burns no officer and cooks no car (a patch's
-- `police`, the header), and nobody answers for it.
local policeNight = 0 -- (Flame.clear: a glob still in the air when the heist ended never lands)

-- Players in fire the police lit: `amount` off each within `reach` of the line a → b (wider by
-- `flare` a stud along it: a cone), never one in a seat (the car's in the way), hidden or down
-- and out. How many it caught.
local function policeBurn(a: Vector3, b: Vector3, reach: number, flare: number, amount: number): number
	local d = b - a
	local len = d.Magnitude
	local dir = if len > 0.01 then d.Unit else Vector3.yAxis
	local n = 0
	for _, pl in Players:GetPlayers() do
		local c = pl.Character
		local h = c and c:FindFirstChildOfClass("Humanoid")
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if
			not h
			or not r
			or h.Health <= 0
			or h.SeatPart
			or pl:GetAttribute("Status") ~= "Alive"
			or pl:GetAttribute("Hidden")
			or pl:GetAttribute("InCutscene")
		then
			continue
		end
		local along = math.clamp((r.Position - a):Dot(dir), 0, len)
		if
			(r.Position - (a + dir * along)).Magnitude <= reach + along * flare
			and not Dodge.refuse(pl, "Fire", true) -- (mid dodge roll, server/Dodge)
		then
			n += 1
			local took = Perks.taken(pl, amount) -- (Shared.CareerPerks' Armor: its share off it)
			if took >= h.Health then
				pl:SetAttribute("DeathCause", "Burned")
			end
			h:TakeDamage(took)
		end
	end
	return n
end

-- One tick, `dt` seconds, of an officer's flamethrower from its nozzle at `from` to `to` (where
-- CopTiers aimed it: the stream's end, this side of any wall). Every client draws it ("FlameFx",
-- the players' stream, from `shooter`'s nozzle). A player in it takes opts.burn hp a second
-- (default 10); creatures at its end catch; the floor it lands on is left burning opts.life
-- seconds (default 6), a patch of the police's own that burns players (opts.patch false: none).
-- How many players it caught.
function Flame.policeStream(shooter: Model, from: Vector3, to: Vector3, dt: number, opts: { [string]: any }?): number
	local o = opts or {}
	Net.Event:FireAllClients("FlameFx", shooter, from, to)
	if (to - from).Magnitude < 0.5 then
		return 0
	end
	local n = policeBurn(from, to, 2.4, 0.09, (if typeof(o.burn) == "number" then o.burn else 10) * dt)
	pcall(Flame.igniteNear, to, 4, nil, { damage = 0 })
	if o.patch ~= false then
		refreshFloor()
		local floor = floorUnder(to, Vector3.yAxis, STREAM_DROP)
		if floor then
			startPatch(floor, nil, if typeof(o.life) == "number" then o.life else 6, true, nil, true)
		end
	end
	return n
end

-- A glob of napalm from an officer's launcher at `from`, lobbed onto `to` (the mortar's steep arc
-- unless opts.high is false; opts.speed studs/s, default 60, under the launcher's own gravity).
-- Every client draws it as a player's ("NapalmFx" / "NapalmHit"). Where it comes down, worked out
-- here once (the arc a tenth of a second at a time, past everybody): a pool of the police's own
-- fire opts.radius wide (default 7) for opts.life seconds (default 8) that burns players, opts.splash
-- hp (default 12) off any player within opts.reach (default 5) of the burst, and creatures there
-- alight. Returns its seconds in the air (the tell: it can be seen coming all that way).
function Flame.policeLob(shooter: Model?, from: Vector3, to: Vector3, opts: { [string]: any }?): number
	local o = opts or {}
	local gun = Config.Guns.NapalmLauncher or {}
	local g = gun.GlobGravity or 55
	local speed = if typeof(o.speed) == "number" then o.speed else 60
	local vel = aimAt(from, to, speed, g, o.high ~= false) * speed
	globSeq += 1
	local id = globSeq
	Net.Event:FireAllClients("NapalmFx", shooter, id, from, vel)
	refreshFloor()
	local fall = Vector3.new(0, -g, 0)
	local at, t = from, 0
	local hitAt: Vector3?, normal = nil, Vector3.yAxis
	for _ = 1, 90 do
		local nt = t + 0.1
		local nextAt = from + vel * nt + fall * (0.5 * nt * nt)
		local seg = nextAt - at
		local r = workspace:Raycast(at, seg, floorParams)
		if r then
			hitAt, normal = r.Position, r.Normal
			t += 0.1 * r.Distance / math.max(seg.Magnitude, 0.01)
			if r.Material == Enum.Material.Water then
				hitAt = nil -- (into water: it goes out)
				at = r.Position
			end
			break
		end
		at, t = nextAt, nt
		if at.Y < workspace.FallenPartsDestroyHeight then
			break
		end
	end
	local night = policeNight
	task.delay(t, function()
		if night ~= policeNight then
			return
		end
		if not hitAt then
			Net.Event:FireAllClients("NapalmHit", id, at, Vector3.yAxis, "Gone")
			return
		end
		Net.Event:FireAllClients("NapalmHit", id, hitAt, normal, "World")
		refreshFloor()
		local floor = floorUnder(hitAt, normal)
		if floor then
			local radius = if typeof(o.radius) == "number" then o.radius else 7
			startPatch(floor, nil, if typeof(o.life) == "number" then o.life else 8, true, radius, true)
		end
		local centre = hitAt + normal * 0.6
		local reach = if typeof(o.reach) == "number" then o.reach else 5
		policeBurn(centre, centre, reach, 0, if typeof(o.splash) == "number" then o.splash else 12)
		pcall(Flame.igniteNear, centre, reach, nil, { damage = gun.GlobDamage or 1 })
		if Game.Noise then
			Game.Noise.emit(centre, (gun.Noise or 180) / 2, "Flame", nil)
		end
	end)
	return t
end

-- The way `player` faces, tipped `degrees` up from level (-90 straight down); nil with no body.
local function debugAim(player: Player, degrees: any, default: number): (Vector3?, Vector3?)
	local c = player.Character
	local head = c and c:FindFirstChild("Head") :: BasePart?
	local root = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not head or not root then
		return nil, nil
	end
	local face = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	face = if face.Magnitude > 0.05 then face.Unit else Vector3.zAxis
	local pitch = math.rad(math.clamp(tonumber(degrees) or default, -90, 90))
	return head.Position, (face * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
end

-- Debug (GigglesDebug "napalm"): one glob from `player`'s head as if their launcher fired it (no
-- launcher needed, no cooldown). `what`: degrees up from level the way they face (default 45; -90
-- straight down), "monster" onto the teacher (the flat arc; `b` "high": the mortar's), a Vector3
-- onto that spot (`b` "high" too), "count" what's in the air and burning now. Waits for it to come
-- down (12 s at most): where, on what ("World", "Minion", "Monster", "Bystander", "Car", "Water",
-- "Gone"), the floor it lit, how long it flew, how many it set alight within its radius, and the
-- patches burning.
function Flame.debugLob(player: Player, what: any, b: any): any
	if what == "count" then
		local n, pools = Flame.count()
		return { InAir = #globs, Patches = n, Pools = pools, Alight = Flame.alight(), Cap = F.PatchCap }
	end
	local gun = Config.Guns.NapalmLauncher
	local speed = gun.GlobSpeed or 110
	local from, look = debugAim(player, what, 45)
	if not from or not look then
		return "no character"
	end
	local target: Vector3? = nil
	if what == "monster" then
		local m = Game.Monster.model()
		local part = m and (m:FindFirstChild("UpperTorso") or m.PrimaryPart)
		if not part or not part:IsA("BasePart") then
			return "no monster out"
		end
		target = part.Position
	elseif typeof(what) == "Vector3" then
		target = what
	end
	if target then
		look = aimAt(from, target, speed, gun.GlobGravity or 55, b == "high")
	end
	local report: { [string]: any } = {}
	local g = launch(player, gun, from, look * speed, player:GetAttribute("Status") == "Alive")
	g.report = report
	local t0 = os.clock()
	while report.what == nil and os.clock() - t0 < 12 do
		task.wait(0.05)
	end
	return {
		On = report.what or "still in the air",
		Landed = report.at,
		Floor = report.floor,
		Flew = string.format(
			"%.2f s, %.0f studs",
			os.clock() - t0,
			if report.at then (report.at - from).Magnitude else 0
		),
		Pitch = string.format("%.1f°", math.deg(math.asin(math.clamp(look.Y, -1, 1)))),
		Radius = gun.GlobRadius or 5,
		Caught = report.caught or 0, -- (creatures and the teacher set alight by it; none in the lobby)
		Alight = Flame.alight(),
		Patches = (Flame.count()),
	}
end

-- Debug (GigglesDebug "flame"): `player`'s flamethrower, as if held down (none needed), from their
-- head the way they face, tipped `degrees` up from level (default -12: onto the ground a few
-- strides off), for `seconds` (default 1, 5 at the most). What it did: how far the stream reached,
-- where it ended and the floor it lit there, how many it caught (the most in any one tick), the
-- patches it lit, and what's burning now.
function Flame.debugSpray(player: Player, degrees: any, seconds: any): any
	local gun = Config.Guns.Flamethrower
	local from, look = debugAim(player, degrees, -12)
	if not from or not look then
		return "no character"
	end
	local inRound = player:GetAttribute("Status") == "Alive"
	local before = Flame.count()
	local ticks = math.max(1, math.floor(math.clamp(tonumber(seconds) or 1, 0, 5) / gun.Cooldown + 0.5))
	local to, floor, most = from, nil :: Vector3?, 0
	for i = 1, ticks do
		local head = player.Character and player.Character:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			break
		end
		from = head.Position
		local caught: number
		to, floor, caught = Flame.fire(player, gun, from, look, inRound)
		most = math.max(most, caught)
		if i < ticks then
			task.wait(gun.Cooldown)
		end
	end
	local n, pools = Flame.count()
	return {
		Ticks = ticks,
		Reach = string.format("%.1f of %d studs", (to - from).Magnitude, gun.Range),
		Ended = to,
		Floor = floor or "none (nothing under it, or water)",
		Pitch = string.format("%.1f°", math.deg(math.asin(math.clamp(look.Y, -1, 1)))),
		Caught = most, -- (in the stream at once: creatures, the teacher, people, a car; none in the lobby)
		Alight = Flame.alight(),
		Lit = n - before,
		Patches = n,
		Pools = pools,
	}
end

-- (Flame.clear: the globs in the air go out too.)
local clearFires = Flame.clear
function Flame.clear()
	policeNight += 1 -- (the police's globs still in the air: they never land)
	for _, g in globs do
		Net.Event:FireAllClients("NapalmHit", g.id, g.at, Vector3.yAxis, "Gone")
	end
	table.clear(globs)
	clearFires()
end

function Flame.init(game_)
	Game = game_
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		if #globs > 0 and t - globStepAt >= GLOB_STEP then
			globStepAt = t
			stepGlobs(t)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local t = os.clock()
		tickPatches(t)
		tickBurning(t)
		tickBlazes(t)
	end)
	Players.PlayerRemoving:Connect(function(p)
		nextNoise[p] = nil
		nextTeacher[p] = nil
		lastLine[p] = nil
		nextBurstNoise[p] = nil
	end)
end

return Flame
