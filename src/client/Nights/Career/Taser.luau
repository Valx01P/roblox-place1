-- ModuleScript → Client.Nights.Career.Taser
-- The low tiers' tasers, client side: what they look and sound like (server Career/Taser says what
-- they do). 2026-12-14, the owner: "level one and two cops should also have tasers that they can
-- switch to at close range to stun you so they can cuff you". Everything here is drawn from the
-- server's "CareerTaser" events and none of it matters to the game: with this file gone the
-- wires still land, unseen. No words anywhere (the owner: "i dont want that text popup ... or
-- any in general of that style"): the tells are the thing in his hands, the arc, the line, the
-- sounds, and your own body going limp.
--   "draw", officer                 it's out of its holster: a click at his hands
--   "aim", officer, character, seconds   the tell. The arc between its two contacts (the model's
--                                   Core, server Career/Armed) crackles, faster, higher and
--                                   brighter the whole `seconds`; a thin red line runs from its
--                                   lens to that body's chest, with a red glint where it ends
--   "aimEnd", officer               ...called off: all of it gone
--   "shot", officer?, from, ends, foot, character?, seconds   the two wires. On someone
--                                   (`character`): from the taser to their chest, taut, arcing
--                                   and rattling for `seconds`. Else to where each came to rest
--                                   (`ends`): seen taut for a moment, then lying on the ground
--                                   from under the taser (`foot`) for a few seconds
--   "twitch", seconds               you're the one tased: your limbs jerk while you lie there
--                                   (yours to move: this client simulates your body, and
--                                   everyone else sees it)
-- (The sparks on a tased body and the flash and hum on their own screen are client
-- Career/Energy's "shock" and "stun", as for the Tesla gun's hold.)
-- Sounds are ones the game has, pitched: the fuse box's clicks for the arc and the rattle, the
-- fluorescent hum for its whine, the branch crack the Tesla gun uses for the pop of the
-- cartridge, the swing's whoosh for the wires, the pistol's handling click for the draw.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)

local Taser = {}

-- Tunables ---------------------------------------------------------------------------------------------

local WIRE = Color3.fromRGB(226, 232, 240) -- the wires: bare and pale, to be seen at night
local ARC = Color3.fromRGB(205, 235, 255) -- the arc's core (client Career/Energy's)
local ARC_GLOW = Color3.fromRGB(95, 140, 255) -- ...and the glow round it
local SIGHT = Color3.fromRGB(255, 60, 50) -- its red line and glint
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local WIRE_WIDTH = 0.045
local FLIGHT = 0.16 -- seconds a miss's wires are seen taut in the air
local LIE = 5 -- seconds they lie on the ground after
local TWITCH = { 5, 13 } -- studs/s a limb is jerked, a few times a second
local LIMBS = {
	"LeftHand",
	"RightHand",
	"LeftFoot",
	"RightFoot",
	"LeftLowerArm",
	"RightLowerArm",
	"LeftLowerLeg",
	"RightLowerLeg",
	"Head",
}

-- State ----------------------------------------------------------------------------------------------

local Audio: any = nil
local rng = Random.new()
-- An officer's tell while it runs: officer → what to take down when it's over.
local aims: { [Instance]: { Instance } } = setmetatable({}, { __mode = "k" }) :: any

-- Helpers ----------------------------------------------------------------------------------------------

local function host(at: Vector3, life: number): Part
	local p = Instance.new("Part")
	p.Name = "TaserFx"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	Debris:AddItem(p, life)
	return p
end

local function pin(h: Part, at: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = at - h.Position
	a.Parent = h
	return a
end

local function ribbon(a: Attachment, b: Attachment, color: Color3, width: number, clear: number, lit: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.Color = ColorSequence.new(color)
	beam.Width0 = width
	beam.Width1 = width
	beam.Transparency = NumberSequence.new(clear)
	beam.LightEmission = lit
	beam.LightInfluence = 0
	beam.Brightness = 2
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Parent = a
	return beam
end

local function emitter(parent: Instance, color: Color3, size: number, rate: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = SPARKLE
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.08, 0.2)
	e.Speed = NumberRange.new(1, 5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 4
	e.Rate = rate
	e.Parent = parent
	return e
end

-- His taser's lit strip and its lens (server Career/Armed's part-built "Taser").
local function partsOf(officer: any): (BasePart?, BasePart?)
	local model = typeof(officer) == "Instance" and officer:FindFirstChild("Taser")
	local core = model and model:FindFirstChild("Core")
	local lens = model and model:FindFirstChild("Lens")
	return if core and core:IsA("BasePart") then core else nil, if lens and lens:IsA("BasePart") then lens else nil
end

local function chestOf(character: any): BasePart?
	if typeof(character) ~= "Instance" then
		return nil
	end
	local chest = character:FindFirstChild("UpperTorso") or character:FindFirstChild("HumanoidRootPart")
	return if chest and chest:IsA("BasePart") then chest else nil
end

-- A run of the fuse box's clicks at `where` for `seconds`, pitched and paced by `shape(k)` (k: 0
-- at the start to 1 at the end) → speed, volume, gap. Stops when `alive()` says so.
local function crackle(
	where: BasePart,
	seconds: number,
	alive: () -> boolean,
	shape: (number) -> (number, number, number)
)
	if not Audio then
		return
	end
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds and where.Parent and alive() do
			local speed, volume, gap = shape((os.clock() - t0) / seconds)
			Audio.playAt("CareerSpark", where, {
				Volume = volume,
				PlaybackSpeed = speed * rng:NextNumber(0.94, 1.06),
				RollOffMaxDistance = 90,
				FadeAfter = 0.32,
			})
			task.wait(gap)
		end
	end)
end

-- The tell ---------------------------------------------------------------------------------------------

local function aimEnd(officer: any)
	local made = typeof(officer) == "Instance" and aims[officer]
	if made then
		aims[officer] = nil
		for _, x in made do
			if x.Parent then
				x:Destroy()
			end
		end
	end
end

local function aim(officer: any, character: any, seconds: any)
	local core, lens = partsOf(officer)
	if not core or type(seconds) ~= "number" then
		return
	end
	aimEnd(officer)
	local made: { Instance } = {}
	local rise = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	-- (The arc between its contacts: a few sparks and a faint light, then a lot and a bright one.)
	local arc = emitter(core, ARC, 0.24, 20)
	TweenService:Create(arc, rise, { Rate = 130 }):Play()
	local light = Instance.new("PointLight")
	light.Color = ARC_GLOW
	light.Brightness = 0.5
	light.Range = 5
	light.Shadows = false
	light.Parent = core
	TweenService:Create(light, rise, { Brightness = 5, Range = 11 }):Play()
	table.insert(made, arc)
	table.insert(made, light)
	-- (Its line on them, and the glint where it ends.)
	local chest = chestOf(character)
	if lens and chest then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = lens, chest
		local line = ribbon(a, b, SIGHT, 0.04, 0.4, 1)
		local glint = emitter(b, SIGHT, 0.5, 30)
		glint.Lifetime = NumberRange.new(0.12)
		glint.Speed = NumberRange.new(0)
		glint.LockedToPart = true
		table.insert(made, line)
		table.insert(made, glint)
		table.insert(made, a)
		table.insert(made, b)
	end
	aims[officer] = made
	if Audio then
		local whine = Audio.playAt("TeslaHum", core, { Volume = 0.2, PlaybackSpeed = 2.6, RollOffMaxDistance = 90 })
		if whine then
			TweenService:Create(whine, rise, { PlaybackSpeed = 4.6, Volume = 0.5 }):Play()
			table.insert(made, whine)
		end
	end
	crackle(core, seconds, function(): boolean
		return aims[officer] == made
	end, function(k: number): (number, number, number)
		return 2 + 1.8 * k, 0.3 + 0.4 * k, 0.15 - 0.09 * k
	end)
	task.delay(seconds + 0.05, function()
		if aims[officer] == made then
			aimEnd(officer)
		end
	end)
end

-- The wires --------------------------------------------------------------------------------------------

local function shot(officer: any, from: any, ends: any, foot: any, character: any, seconds: any)
	aimEnd(officer)
	if typeof(from) ~= "Vector3" or type(ends) ~= "table" or type(seconds) ~= "number" then
		return
	end
	local core = partsOf(officer)
	local at = if core then core.Position else from
	if Audio then
		-- (The cartridge's pop, and the wires going out.)
		Audio.playAt("TeslaCrack", at, { Volume = 0.75, PlaybackSpeed = 2.7, RollOffMaxDistance = 160 })
		Audio.playAt("Swing", at, { Volume = 0.3, PlaybackSpeed = 2.3, RollOffMaxDistance = 80 })
	end
	local chest = chestOf(character)
	local h = host(at, if chest then seconds + 0.3 else FLIGHT + 0.3)
	emitter(pin(h, at), ARC, 0.4, 0):Emit(10)
	if chest then
		-- (On them: from the taser, as he moves, to two spots on their chest, as they fall.)
		local made: { Instance } = {}
		local a = if core then Instance.new("Attachment") else pin(h, at)
		if core then
			a.Parent = core
			table.insert(made, a)
		end
		for i, x in { -0.28, 0.28 } do
			local b = Instance.new("Attachment")
			b.Position = Vector3.new(x, 0.35 - 0.3 * i, 0)
			b.Parent = chest
			ribbon(a, b, WIRE, WIRE_WIDTH, 0.05, 0.7)
			local glow = ribbon(b, a, ARC_GLOW, WIRE_WIDTH * 4, 0.8, 1)
			glow.Parent = b
			emitter(b, ARC, 0.34, 45)
			table.insert(made, b)
		end
		local light = Instance.new("PointLight")
		light.Color = ARC_GLOW
		light.Brightness = 2.5
		light.Range = 9
		light.Shadows = false
		light.Parent = chest
		table.insert(made, light)
		local live = true
		if Audio then
			local hum = Audio.loopAt("TeslaHum", chest, { Volume = 0.3, PlaybackSpeed = 3.6, RollOffMaxDistance = 80 })
			if hum then
				table.insert(made, hum)
			end
		end
		-- (Its rattle, as long as the current runs.)
		crackle(chest, seconds, function(): boolean
			return live
		end, function(_k: number): (number, number, number)
			return 2.9, 0.45, 0.1
		end)
		task.delay(seconds, function()
			live = false
			for _, x in made do
				if x.Parent then
					x:Destroy()
				end
			end
		end)
		return
	end
	-- (Off them: out to where each ended, for a moment; then lying where they fell.)
	local a = pin(h, at)
	local taut: { Beam } = {}
	for _, to in ends do
		if typeof(to) == "Vector3" then
			table.insert(taut, ribbon(a, pin(h, to), WIRE, WIRE_WIDTH, 0.05, 0.7))
		end
	end
	local under = if typeof(foot) == "Vector3" then foot else at - Vector3.new(0, 3, 0)
	task.delay(FLIGHT, function()
		for _, beam in taut do
			beam:Destroy() -- (they've dropped: the same two, on the ground now)
		end
		local lift = Vector3.new(0, 0.07, 0)
		local g = host(under, LIE)
		local near = pin(g, under + lift)
		for _, to in ends do
			if typeof(to) == "Vector3" then
				local far = pin(g, to + lift)
				ribbon(near, far, WIRE, WIRE_WIDTH, 0.2, 0.4).Brightness = 1 -- (dead wire: pale, not lit)
				emitter(far, ARC, 0.3, 0):Emit(6)
				if Audio then
					Audio.playAt("CareerRockDrop", to, {
						Volume = 0.22,
						PlaybackSpeed = 2.4,
						RollOffMaxDistance = 50,
						FadeAfter = 0.5,
					})
				end
			end
		end
	end)
end

-- The twitch -------------------------------------------------------------------------------------------

-- Your own body while it lies there: a limb or two jerked a few times a second.
local function twitch(seconds: any)
	if type(seconds) ~= "number" then
		return
	end
	local player = Players.LocalPlayer
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < seconds do
			local c = player.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			if not c or not h or h.Health <= 0 then
				return
			end
			-- (Limp only: the attribute can reach here a beat after the event.)
			if player:GetAttribute("Ragdoll") == true then
				for _ = 1, 2 do
					local limb = c:FindFirstChild(LIMBS[rng:NextInteger(1, #LIMBS)])
					if limb and limb:IsA("BasePart") then
						limb:ApplyImpulse(
							rng:NextUnitVector() * limb.AssemblyMass * rng:NextNumber(TWITCH[1], TWITCH[2])
						)
					end
				end
			elseif os.clock() - t0 > 0.6 then
				return -- (up again, or taken)
			end
			task.wait(rng:NextNumber(0.08, 0.2))
		end
	end)
end

-- Init ------------------------------------------------------------------------------------------------

function Taser.init(ctx)
	Audio = ctx.Audio
	Net.Event.OnClientEvent:Connect(function(kind: string, what: any, a: any, b: any, c: any, d: any, e: any, f: any)
		if kind ~= "CareerTaser" then
			return
		end
		local ok, err = pcall(function()
			if what == "aim" then
				aim(a, b, c)
			elseif what == "aimEnd" then
				aimEnd(a)
			elseif what == "shot" then
				shot(a, b, c, d, e, f)
			elseif what == "twitch" then
				twitch(a)
			elseif what == "draw" then
				local core = partsOf(a)
				if core and Audio then
					Audio.playAt("GunDry", core, {
						Volume = 0.45,
						PlaybackSpeed = 1.5,
						RollOffMaxDistance = 60,
						FadeAfter = 0.5,
					})
				end
			end
		end)
		if not ok then
			warn("[Career Taser]", what, err)
		end
	end)
end

return Taser
