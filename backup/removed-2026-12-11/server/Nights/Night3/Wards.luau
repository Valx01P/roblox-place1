-- ModuleScript → Server.Nights.Night3.Wards
-- The Choir's candle circles. A LIT circle is a ward: the Unlit cannot step inside it, and
-- anyone standing inside can't be reached. Wards burn down on their own (guttering for a few
-- seconds first), and the Unlit snuffs any circle it has been kept out of for too long.
-- A TINDERBOX relights a dark circle. Salt poured from a SALT POUCH makes a short-lived ward it
-- can't snuff at all.
--
-- The darker the island gets (fewer circles lit), the faster the Unlit moves (Demon.luau).
--
-- Each ward's centre part carries the "N3Ward" tag and Lit / Guttering / Radius / Kind
-- attributes, so clients can gutter the flames and puff smoke when one dies.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Kit = require(script.Parent.Kit)

local Wards = {}

export type Ward = {
	id: number,
	pos: Vector3, -- world, on the floor
	radius: number,
	kind: string, -- Circle | Brazier | Lantern | Altar | Salt
	zone: string,
	permanent: boolean,
	lit: boolean,
	burnEnd: number,
	burn: { number },
	model: Model,
	anchor: Part,
	flames: { BasePart },
	lights: { Light },
	emitters: { ParticleEmitter },
	ring: { BasePart },
	modifier: Part,
	prompt: ProximityPrompt?,
	repelledSince: number?,
}

Wards.list = {} :: { Ward }

local Game
local folder: Folder
local nextId = 0
local salts: { Ward } = {}
local changed: { () -> () } = {}
local token = 0

local GUTTER = 12 -- seconds of guttering before a ward dies
local RING_LIT = Kit.C.Salt
local RING_DARK = Color3.fromRGB(104, 100, 92)

local BURN = {
	Basement = { 160, 320 },
	Temple = { 280, 480 },
	Island = { 380, 720 },
}
local RELIGHT_BURN = { 150, 240 }

local function fire(parent: BasePart, size: number): { ParticleEmitter }
	local flames = Instance.new("ParticleEmitter")
	flames.Name = "Fire"
	flames.Texture = "rbxasset://textures/particles/fire_main.dds"
	flames.Color = ColorSequence.new(Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 90, 30))
	flames.LightEmission = 1
	flames.LightInfluence = 0
	flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, size * 0.2),
	})
	flames.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	flames.Lifetime = NumberRange.new(0.5, 0.9)
	flames.Speed = NumberRange.new(1.5, 3.5)
	flames.SpreadAngle = Vector2.new(12, 12)
	flames.Rate = 22
	flames.Parent = parent
	local embers = Instance.new("ParticleEmitter")
	embers.Name = "Embers"
	embers.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 140, 60))
	embers.LightEmission = 1
	embers.LightInfluence = 0
	embers.Size = NumberSequence.new(0.18)
	embers.Lifetime = NumberRange.new(1.2, 2.4)
	embers.Speed = NumberRange.new(2, 5)
	embers.SpreadAngle = Vector2.new(25, 25)
	embers.Acceleration = Vector3.new(0, 1.5, 0)
	embers.Rate = 3
	embers.Parent = parent
	return { flames, embers }
end

-- Visuals per kind. Returns flames (Neon parts), emitters.
local function buildCircle(w: Ward, rng: Random)
	local m = w.model
	-- Candles standing on the circle, plus a cluster in the middle.
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2 + rng:NextNumber() * 0.3
		local p = w.pos + Vector3.new(math.cos(a) * w.radius, 0, math.sin(a) * w.radius)
		local f = Kit.candle(m, CFrame.new(p), 0.8 + rng:NextNumber() * 1.4, true)
		if f then
			table.insert(w.flames, f)
		end
	end
	for _, f in Kit.candleCluster(m, w.pos, rng, 6, 1.1, true) do
		table.insert(w.flames, f)
	end
end

local function buildBrazier(w: Ward, rng: Random)
	local m = w.model
	local base = CFrame.new(w.pos)
	for i = 0, 2 do
		local a = i / 3 * math.pi * 2
		local foot = w.pos + Vector3.new(math.cos(a) * 1.4, 0, math.sin(a) * 1.4)
		Kit.limb(
			m,
			foot,
			w.pos + Vector3.new(math.cos(a) * 0.5, 3.4, math.sin(a) * 0.5),
			0.22,
			Kit.C.Iron,
			Enum.Material.Metal
		)
	end
	local bowl = Kit.part(
		m,
		Vector3.new(0.9, 2.6, 2.6),
		base * CFrame.new(0, 3.7, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Kit.C.Iron,
		Enum.Material.CorrodedMetal
	)
	bowl.Shape = Enum.PartType.Cylinder
	Kit.disc(m, w.pos + Vector3.new(0, 4.1, 0), 2.2, 0.2, Color3.fromRGB(30, 20, 16), Enum.Material.Slate, {
		CanCollide = false,
	})
	local coals = Kit.deco(
		m,
		Vector3.new(1.6, 0.4, 1.6),
		base * CFrame.new(0, 4.25, 0) * CFrame.Angles(0, rng:NextNumber() * 3, 0),
		Color3.fromRGB(255, 96, 30),
		Enum.Material.Neon
	)
	coals.Shape = Enum.PartType.Ball
	table.insert(w.flames, coals)
	for _, e in fire(coals, 2.2) do
		table.insert(w.emitters, e)
	end
end

local function buildLantern(w: Ward, rng: Random)
	local m = w.model
	local stone = Kit.C.TempleDark
	local base = CFrame.new(w.pos) * CFrame.Angles(0, rng:NextNumber() * 6, 0)
	Kit.part(m, Vector3.new(1.6, 0.6, 1.6), base * CFrame.new(0, 0.3, 0), stone, Enum.Material.Slate)
	Kit.part(m, Vector3.new(0.8, 3.2, 0.8), base * CFrame.new(0, 2.2, 0), stone, Enum.Material.Slate)
	Kit.part(m, Vector3.new(1.8, 0.4, 1.8), base * CFrame.new(0, 3.9, 0), stone, Enum.Material.Slate)
	for _, x in { -0.7, 0.7 } do
		for _, z in { -0.7, 0.7 } do
			Kit.part(m, Vector3.new(0.3, 1.5, 0.3), base * CFrame.new(x, 4.85, z), stone, Enum.Material.Slate)
		end
	end
	Kit.part(m, Vector3.new(2.2, 0.5, 2.2), base * CFrame.new(0, 5.85, 0), stone, Enum.Material.Slate)
	Kit.part(m, Vector3.new(1, 0.6, 1), base * CFrame.new(0, 6.4, 0), stone, Enum.Material.Slate)
	local f = Kit.candle(m, base * CFrame.new(0, 4.1, 0), 0.7, true)
	if f then
		table.insert(w.flames, f)
	end
end

local function buildAltar(w: Ward, rng: Random)
	-- The altar itself is built by the crypt; here just the candles crowding its top and foot.
	local m = w.model
	-- (Standing on the altar's top slab, which is 4.1 up and 5.6 in front of the ward's centre.)
	for _, x in { -3.4, 3.8 } do
		for _, f in Kit.candleCluster(m, w.pos + Vector3.new(x, 4.1, -5.4), rng, 5, 2.2, true) do
			table.insert(w.flames, f)
		end
	end
	for _ = 1, 4 do
		local p = w.pos + Vector3.new(rng:NextNumber(-7, 7), 0, rng:NextNumber(1, 4))
		for _, f in Kit.candleCluster(m, p, rng, 4, 0.8, true) do
			table.insert(w.flames, f)
		end
	end
end

local BUILDERS = { Circle = buildCircle, Brazier = buildBrazier, Lantern = buildLantern, Altar = buildAltar }

local function notifyChanged()
	for _, fn in changed do
		task.spawn(fn)
	end
end

local function setVisual(w: Ward, lit: boolean)
	for _, f in w.flames do
		f.Transparency = if lit then 0 else 1
	end
	for _, l in w.lights do
		l.Enabled = lit
	end
	for _, e in w.emitters do
		e.Enabled = lit
	end
	for _, r in w.ring do
		r.Color = if lit then RING_LIT else RING_DARK
		r.Transparency = if lit then 0.05 else 0.35
	end
	w.modifier.Parent = if lit then w.model else nil
	w.anchor:SetAttribute("Lit", lit)
	if w.prompt then
		w.prompt.Enabled = not lit and w.permanent
	end
end

function Wards.light(w: Ward, seconds: number?)
	local burn = seconds or Random.new():NextNumber(RELIGHT_BURN[1], RELIGHT_BURN[2])
	w.lit = true
	w.burnEnd = os.clock() + burn
	w.repelledSince = nil
	w.anchor:SetAttribute("Guttering", false)
	setVisual(w, true)
	notifyChanged()
end

function Wards.extinguish(w: Ward, by: string?)
	if not w.lit then
		return
	end
	w.lit = false
	w.repelledSince = nil
	w.anchor:SetAttribute("Guttering", false)
	setVisual(w, false)
	Net.Event:FireAllClients("Night3", "WardOut", w.anchor, by)
	if not w.permanent then
		for _, r in w.ring do
			r:Destroy()
		end
		w.model:Destroy()
		local i = table.find(salts, w)
		if i then
			table.remove(salts, i)
		end
	end
	notifyChanged()
end

-- Adds one ward. `def` = { pos (world floor point), radius, kind, zone, shadows?, range? }
function Wards.add(parent: Instance, def: { [string]: any }): Ward
	nextId += 1
	local rng = Random.new(nextId * 977)
	local m = Instance.new("Model")
	m.Name = "Ward" .. nextId
	m.Parent = parent
	local anchor = Kit.part(
		m,
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(def.pos + Vector3.new(0, if def.kind == "Brazier" then 4.6 else 2.4, 0)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Name = "WardCore",
		}
	)
	local modifier = Kit.part(
		m,
		Vector3.new(def.radius * 2 + 3, 10, def.radius * 2 + 3),
		CFrame.new(def.pos + Vector3.new(0, 4, 0)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Name = "WardZone",
		}
	)
	local pm = Instance.new("PathfindingModifier")
	pm.Label = "N3Ward"
	pm.Parent = modifier
	local w: Ward = {
		id = nextId,
		pos = def.pos,
		radius = def.radius,
		kind = def.kind or "Circle",
		zone = def.zone or "Island",
		permanent = true,
		lit = true,
		burnEnd = math.huge,
		burn = def.burn or BURN[def.zone or "Island"] or BURN.Island,
		model = m,
		anchor = anchor,
		flames = {},
		lights = {},
		emitters = {},
		ring = {},
		modifier = modifier,
		prompt = nil,
		repelledSince = nil,
	}
	local build = BUILDERS[w.kind] or buildCircle
	build(w, rng)
	if not def.noRing then
		w.ring = Kit.ring(m, def.pos, def.radius, math.max(14, math.floor(def.radius * 2.2)), 0.5, RING_LIT)
	end
	local color = if w.kind == "Brazier" then Color3.fromRGB(255, 130, 60) else Kit.C.FlameLight
	local range = def.range or (def.radius * 1.9 + 5)
	local brightness = def.brightness or (if w.kind == "Brazier" then 1.8 else 1.3)
	local flicker = if w.kind == "Brazier" then 0.22 else 0.14
	local light = Kit.flameLight(anchor, color, range, brightness, def.shadows == true, flicker)
	table.insert(w.lights, light)
	-- A second, wide and dim spill around it. Lights don't fall off with distance (flat out to
	-- ~3/4 of their range, then a quick fade), so one light alone is a hard-edged pool; the spill
	-- lets the glow die away into the dark. Never shadowed: shadow-casting lights barely light
	-- grass terrain, and this is what lights the ground round the island's circles.
	local spill = Kit.flameLight(anchor, color, math.min(60, range * 1.8 + 4), brightness * 0.3, false, flicker)
	table.insert(w.lights, spill)
	anchor:SetAttribute("Radius", w.radius)
	anchor:SetAttribute("Kind", w.kind)
	anchor:SetAttribute("Lit", true)
	CollectionService:AddTag(anchor, "N3Ward")
	local prompt = Kit.prompt(anchor, "Relight", "Candle Circle", 2, 9)
	prompt.Enabled = false
	w.prompt = prompt
	local myId = w.id
	prompt.Triggered:Connect(function(player)
		Wards.onRelight(player, Wards.list[myId])
	end)
	Wards.list[myId] = w
	return w
end

-- Set by Objectives (needs the Tinderbox check + rewards).
function Wards.onRelight(_player: Player, _w: Ward) end

-- Salt -------------------------------------------------------------------------------------------

function Wards.salt(pos: Vector3, radius: number, seconds: number): Ward
	nextId += 1
	local m = Instance.new("Model")
	m.Name = "SaltRing"
	m.Parent = folder
	local rng = Random.new(nextId)
	local anchor = Kit.part(
		m,
		Vector3.new(0.5, 0.5, 0.5),
		CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{
			Transparency = 1,
			CanCollide = false,
			CanQuery = false,
			CanTouch = false,
			CastShadow = false,
			Name = "WardCore",
		}
	)
	local modifier = Kit.part(
		m,
		Vector3.new(radius * 2 + 3, 10, radius * 2 + 3),
		CFrame.new(pos + Vector3.new(0, 4, 0)),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic,
		{ Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
	)
	local pm = Instance.new("PathfindingModifier")
	pm.Label = "N3Ward"
	pm.Parent = modifier
	local ring = Kit.ring(m, pos, radius, 20, 0.7, Kit.C.Salt, Enum.Material.Salt)
	for _ = 1, 10 do
		local a = rng:NextNumber() * 6.28
		Kit.deco(
			m,
			Vector3.new(0.3, rng:NextNumber(0.5, 1.4), rng:NextNumber(0.5, 1.4)),
			CFrame.new(pos + Vector3.new(math.cos(a) * radius, 0.08, math.sin(a) * radius))
				* CFrame.Angles(0, rng:NextNumber() * 6, math.rad(90)),
			Kit.C.Salt,
			Enum.Material.Salt
		).Shape =
			Enum.PartType.Cylinder
	end
	anchor:SetAttribute("Radius", radius)
	anchor:SetAttribute("Kind", "Salt")
	anchor:SetAttribute("Lit", true)
	CollectionService:AddTag(anchor, "N3Ward")
	local w: Ward = {
		id = nextId,
		pos = pos,
		radius = radius,
		kind = "Salt",
		zone = "Any",
		permanent = false,
		lit = true,
		burnEnd = os.clock() + seconds,
		burn = { seconds, seconds },
		model = m,
		anchor = anchor,
		flames = {},
		lights = {},
		emitters = {},
		ring = ring,
		modifier = modifier,
		prompt = nil,
		repelledSince = nil,
	}
	table.insert(salts, w)
	return w
end

-- Queries ----------------------------------------------------------------------------------------

local function each(fn: (Ward) -> boolean?)
	for _, w in Wards.list do
		if w.lit and fn(w) then
			return
		end
	end
	for _, w in salts do
		if w.lit and fn(w) then
			return
		end
	end
end

local function flatDist(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end
Wards.flatDist = flatDist

-- The lit ward whose (radius + margin) contains `pos`, nearest first.
function Wards.at(pos: Vector3, margin: number?): (Ward?, number)
	local best, bestD = nil, math.huge
	local m = margin or 0
	each(function(w)
		local dy = pos.Y - w.pos.Y
		if dy > -4 and dy < 10 then
			local d = flatDist(pos, w.pos)
			if d < w.radius + m and d < bestD then
				best, bestD = w, d
			end
		end
		return false
	end)
	return best, bestD
end

-- Standing inside a lit circle (or salt)?
function Wards.protects(pos: Vector3): boolean
	return (Wards.at(pos, -0.2)) ~= nil
end

function Wards.litFraction(): number
	local total, lit = 0, 0
	for _, w in Wards.list do
		total += 1
		if w.lit then
			lit += 1
		end
	end
	return if total > 0 then lit / total else 1
end

function Wards.counts(): (number, number)
	local total, lit = 0, 0
	for _, w in Wards.list do
		total += 1
		if w.lit then
			lit += 1
		end
	end
	return lit, total
end

function Wards.onChanged(fn: () -> ())
	table.insert(changed, fn)
end

-- Lifecycle -------------------------------------------------------------------------------------

function Wards.clearSalt()
	for i = #salts, 1, -1 do
		local w = salts[i]
		w.model:Destroy()
		table.remove(salts, i)
	end
end

function Wards.reset()
	token += 1
	Wards.clearSalt()
	local rng = Random.new()
	for _, w in Wards.list do
		Wards.light(w, rng:NextNumber(w.burn[1], w.burn[2]))
	end
end

function Wards.stop()
	token += 1
	Wards.clearSalt()
	-- Stop the burn-down loop doing work between rounds; reset relights everything.
	for _, w in Wards.list do
		w.lit = false
	end
end

function Wards.allOut()
	for _, w in Wards.list do
		Wards.extinguish(w, "Debug")
	end
end

function Wards.init(game_, parent: Folder)
	Game = game_
	folder = parent
	local _ = Game
	-- Burn-down clock.
	task.spawn(function()
		while true do
			task.wait(0.5)
			local t = os.clock()
			for _, w in Wards.list do
				if w.lit then
					local gutter = w.burnEnd - t < GUTTER
					if w.anchor:GetAttribute("Guttering") ~= gutter then
						w.anchor:SetAttribute("Guttering", gutter)
					end
					if t >= w.burnEnd then
						Wards.extinguish(w, "Burnt")
					end
				end
			end
			for i = #salts, 1, -1 do
				local w = salts[i]
				if w.lit then
					local left = w.burnEnd - t
					if left < 3 then
						-- The salt scatters, grain by grain.
						for _, r in w.ring do
							r.Transparency = math.min(1, r.Transparency + 0.12)
						end
					end
					if left <= 0 then
						Wards.extinguish(w, "Burnt")
					end
				end
			end
		end
	end)
end

return Wards
