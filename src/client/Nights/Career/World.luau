-- ModuleScript → Client.Nights.Career.World
-- The rural town, client side (server: Nights.Career.Neighborhood):
--   • area grades (client/Areas → Atmosphere): night, but much less dark than Night 1. The open
--     street under the sodium lamps reads across the road ("CareerStreet"; it also covers base
--     camp, at a low priority: Career/Session's morning there overrides it), the woods round it
--     are darker ("CareerWoods"), and inside a house the warm lamps carry it ("CareerIndoor"). From
--     about 05:30 on the heist clock (gs.CareerClock) the outside lifts toward a grey pre-dawn,
--     and from 06:00 the sky itself comes up: an early sun by 07:00 (skyStep).
--   • sound beds, no music: Night 1's crickets and wind (each area's `woods` level), a low
--     fridge-and-wiring hum indoors, the faint buzz of a sodium lamp when you stand under one;
--     now and then a dog far off, an owl out in the trees. Base camp by day (you come back at
--     dawn) is quiet countryside instead: birdsong and a light wind, no crickets (Career/Session's
--     CareerBase area), no dog, no owl, no lamp buzz or flicker.
--   • street lights: every so often one near you stutters for a second or two (client-local);
--     the one marked "Unsteady" (the last lamp on the abandoned house's dead-end lane) never
--     settles: it stutters every few seconds, then burns a little low.
--   • the park's fountain (tag "CareerFountain" on its water): its splash looped from there,
--     positional, fading out by about 60 studs. Each new town's fountain gets its own.
--   • a day brawl (Shared.Nights.Career's BRAWL_DAY; GameState BrawlDay): the whole town in
--     daylight. One grade for the street, the woods and indoors (DAY), no dawn and no walk of
--     the sky (the sky is Career/Session's, as base camp's morning is), birdsong for crickets, no
--     dog, no owl, no lamp buzz or stutter (the server has the lamps out: Career/Brawl).
--   • a brawl's time and weather (Shared.Nights.Career's BRAWL_WEATHER): its look's grade over
--     the street's, the woods' and a room's (client Career/BrawlWeather's look: the air's
--     thickness and colour, the light), and its say on the beds: the crickets and the birds
--     turned down or off under rain, no dog and no owl in a storm.
-- Inert outside the Career box (x 3000..5000, z -1000..1000).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local NightReady = require(script.Parent.Parent.Parent.NightReady)
local BrawlWeather = require(script.Parent.BrawlWeather) -- (Shared's BRAWL_WEATHER: a brawl's look)

local World = {}

local player = Players.LocalPlayer
local gs = Net.gameState()
local Audio: any
local Areas: any

local REGION = { x0 = 3000, x1 = 5000, z0 = -1000, z1 = 1000 }

type Rect = { x0: number, z0: number, x1: number, z1: number }
local core: { Rect } = {}
local base: Rect? = nil

local function rand(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function camPos(): Vector3
	local cam = workspace.CurrentCamera
	return if cam then cam.CFrame.Position else Vector3.zero
end

local function inRect(r: Rect, p: Vector3): boolean
	return p.X > r.x0 and p.X < r.x1 and p.Z > r.z0 and p.Z < r.z1
end

local function here(): boolean
	return gs:GetAttribute("Mode") == "Career"
end

-- Inside a house: the server's "CareerInside" boxes (one a storey, and garages).
local insideBoxes: { BasePart } = {}
local function inHouse(p: Vector3): boolean
	for _, b in insideBoxes do
		if b.Parent then
			local lp = b.CFrame:PointToObjectSpace(p)
			local s = b.Size
			if math.abs(lp.X) <= s.X / 2 and math.abs(lp.Y) <= s.Y / 2 + 0.5 and math.abs(lp.Z) <= s.Z / 2 then
				return true
			end
		end
	end
	return false
end

-- "Indoor" | "Street" | "Woods" | nil (outside the Career box), and what's out of doors there
-- ("Street" | "Woods": the ground a house stands on, for a room's view of the outside).
local cacheP: Vector3? = nil
local cacheZ: string? = nil
local cacheOut: string? = nil
local day = false -- (a day brawl is on, Shared's BRAWL_DAY: GameState BrawlDay, read in updateDawn)
local DAY_BRIM = 400 -- studs past the box's sides that are the day's too (client Career/Session's BRAWL_BRIM)
local function zoneOf(p: Vector3): (string?, string?)
	if p == cacheP then
		return cacheZ, cacheOut
	end
	local z: string? = nil
	local out: string? = nil
	-- (By day the box has no lid and a brim: a fighter flies to 500 studs, a camera behind someone
	-- at the ground's edge hangs out past it, and the day's sky is over all of that, Career/Session's
	-- brawlDay. At night over 400, or past the sides, is no area, as it always was.)
	local top = if day then math.huge else 400
	local brim = if day then DAY_BRIM else 0
	if
		p.X > REGION.x0 - brim
		and p.X < REGION.x1 + brim
		and p.Z > REGION.z0 - brim
		and p.Z < REGION.z1 + brim
		and p.Y < top
	then
		out = "Woods"
		if base and inRect(base :: Rect, p) then
			out = "Street"
		else
			for _, r in core do
				if inRect(r, p) then
					out = "Street"
					break
				end
			end
		end
		z = if inHouse(p) then "Indoor" else out
	end
	cacheP, cacheZ, cacheOut = p, z, out
	return z, out
end

-- Grades ------------------------------------------------------------------------------------------------

local function lerpGrade(a: { [string]: any }, b: { [string]: any }, k: number): { [string]: any }
	local g = {}
	for key, va in a do
		local vb = b[key]
		if vb == nil then
			g[key] = va
		elseif typeof(va) == "number" then
			g[key] = va + (vb - va) * k
		elseif typeof(va) == "Color3" or typeof(va) == "Vector3" then
			g[key] = va:Lerp(vb, k)
		else
			g[key] = if k < 0.5 then va else vb
		end
	end
	return g
end

-- The sky over the town: its lamps light the haze, so the night sky is a dim glow with the tree
-- line and the roofs dark against it, not black (2026-12-13, the owner: "the ground is dark as
-- it is, but maybe we can make the sky a bit brighter at night, like think light pollution, this
-- is a town after all, it would also make it easier to see"). Only the air's colour and haze:
-- nothing here lights the ground. The street, the woods and indoors share it, so the sky doesn't
-- change as you step off the road or look out of a window. (Tried in Studio that day from the
-- street: 0.9 less haze and the glow was a thin band on the horizon; a warmer colour, an olive
-- sky; more density, fog over the houses across the road.)
local SKY_FOG = Color3.new(0.42, 0.36, 0.33)
local SKY_DECAY = Color3.new(0.3, 0.24, 0.2)
-- 2026-12-14, the owner: "the sky could be a bit darker, like actually night, maybe some stars a
-- little", then "actually, wait i do see the stars, but the dark part of the sky could start a
-- little earlier": the glow is the same colour but a lower band, so the black with the stars in
-- it starts nearer the roofs. Only the haze: the fog in the distance (FAR_FOG) and the light on
-- the ground are as they were. SKY_LOW = false puts the band back where it was.
local SKY_LOW = true
local SKY_HAZE = if SKY_LOW then 0.28 else 0.5 -- (on top of the place's own 1.7)

-- Two things from the owner on 2026-12-14, each one number to undo:
--   "you could make the light on the ground just a bit more" / "the ground and trees could use
--   just a bit more light on them": GROUND_LIGHT multiplies the fill light out of doors (the
--   street's and the woods' ambient and outdoor). 1 = as it was. The grass and the pines are
--   dark things to start with, so under 1.25 it is hard to tell and at 1.5 the walls get it too.
--   "for the night you can add some fog in the distance so players dont see too clearly too far
--   away": FAR_FOG is added to the air's density all night, indoors too (so the view out of a
--   window is the one from the porch). 0 = as it was. Seen from the street in Studio: at 0.08
--   nothing changes, at 0.22 the houses across the road are clear, a house 250 studs off is a
--   grey shape and the far end of a 500-stud road is gone, at 0.26 the near houses mist over.
--   Dawn lifts it (DAWN's density is its own).
local GROUND_LIGHT = 1.35
local FAR_FOG = 0.22

-- Under the street lights: a cool moonlit night you can see across the road in, the lamps warm.
local STREET = {
	tint = Color3.new(0.94, 0.95, 1),
	saturation = -0.1,
	contrast = 0.06,
	brightness = 0.01,
	density = -0.2 + FAR_FOG,
	haze = SKY_HAZE,
	fog = SKY_FOG,
	decay = SKY_DECAY,
	-- (lifted twice on 2026-12-11 and a touch again on 12-12: the user wants the street and the
	-- houses across it readable without a flashlight. Still night. The sky and the fog stayed
	-- dark until 2026-12-13: SKY_FOG above. And once more on 12-14: GROUND_LIGHT.)
	ambient = 8.3 * GROUND_LIGHT,
	outdoor = Vector3.new(4.8, 4.95, 5.4) * GROUND_LIGHT,
	exposure = 0.36,
	bloom = 1.1,
	dof = 0.04,
	fogRate = 6,
	dustRate = 2,
	eyes = 0.6,
	baseContrast = 0.2,
}
-- The woods round the neighborhood: darker, but trunks and the ground still read nearby.
local WOODS = {
	tint = Color3.new(0.88, 0.93, 1),
	saturation = -0.12,
	contrast = 0.06,
	brightness = 0,
	density = -0.2 + FAR_FOG, -- (the street's, with the sky's glow: at -0.1 that colour is a mist over the trees)
	haze = SKY_HAZE,
	fog = SKY_FOG,
	decay = SKY_DECAY,
	ambient = 4.1 * GROUND_LIGHT, -- (a touch lighter, 2026-12-12, as the street)
	outdoor = Vector3.new(3.0, 3.1, 3.55) * GROUND_LIGHT,
	exposure = 0.22,
	bloom = 1,
	dof = 0.08,
	fogRate = 12,
	dustRate = 3,
	eyes = 0.85,
	baseContrast = 0.25,
}
-- Somebody's house with the lights on: warm, clear air, a little bloom on the bulbs.
local INDOOR = {
	tint = Color3.new(1, 0.95, 0.88),
	saturation = -0.04,
	contrast = 0.06,
	brightness = 0.005,
	density = -0.3 + FAR_FOG,
	haze = SKY_HAZE, -- (the sky through the windows: the town's)
	fog = SKY_FOG,
	decay = SKY_DECAY,
	ambient = 2.9,
	outdoor = Vector3.new(0.9, 0.9, 0.95),
	exposure = 0.06,
	bloom = 0.9,
	dof = 0,
	fogRate = 2,
	dustRate = 10,
	eyes = 0.2,
	baseContrast = 0.35,
}
-- Toward 07:00: the sky greys then pales, the fog lifts, the woods give their shapes back; by
-- seven it's an early morning out there (the sky itself: skyStep below).
local DAWN = {
	tint = Color3.new(1, 0.97, 0.93),
	saturation = -0.04,
	density = -0.25,
	haze = -0.6,
	fog = Color3.new(0.5, 0.52, 0.58),
	decay = Color3.new(0.3, 0.28, 0.3),
	ambient = 11,
	outdoor = Vector3.new(6.6, 6.5, 6.6),
	exposure = 0.42,
	bloom = 0.6,
	fogRate = 2,
	eyes = 0,
	baseContrast = 0.12,
}

-- A room's grade. The owner, 2026-12-14: "i still dont like that effect of when my camera view
-- is in something considered inside, then the colors of the outside view change" (the truck's
-- box was the same complaint the day before: Session's TRUCK_OWN_LIGHT). INDOOR set its own
-- tint, exposure, contrast, outdoor light and air, and all of those are the whole screen's: step
-- through a door and the street outside the window went warm and dark. So a room now wears the
-- grade of the ground it stands on, street or woods, dawn and all, and keeps only what stays
-- inside: its fill light (INDOOR_AMBIENT: Lighting.Ambient reaches nothing under the sky, and a
-- house with its lights off is still dark), the glow round you, the dust and the floor mist.
-- INDOOR_OWN_LIGHT = true: INDOOR whole, as it was.
local INDOOR_OWN_LIGHT = false
local INDOOR_AMBIENT = 2.4 -- (INDOOR's 2.9, less for the street's exposure: 0.36 against 0.06)
local function indoors(outside: { [string]: any }): { [string]: any }
	if INDOOR_OWN_LIGHT then
		return INDOOR
	end
	local g = table.clone(outside)
	g.ambient = INDOOR_AMBIENT
	g.eyes = INDOOR.eyes
	g.fogRate = INDOOR.fogRate
	g.dustRate = INDOOR.dustRate
	return g
end

-- One sky over the whole town. The owner, 2026-12-14: "the lighting outside isn't always
-- consistent, like it shouldn't be darker in the horizon when im in a darker section or whether
-- im in a lighter section or whether im inside or outside, it should be consistent, like when im
-- outside under a street lamp or something, it looks really good, but when i walk to a dark
-- section in the woods or something, suddenly the horizon and sky become slightly darker as
-- well, it's odd and inconsistent". WOODS had its own exposure (0.22 against the street's 0.36),
-- tint, far blur and fill light, and all of those are the whole screen's: step off the road and
-- within a second the sky, the glow on the horizon and every house behind you dimmed by a
-- third. So the woods now wear the street's grade whole, as a room does (indoors() above): the
-- trees are a dark place because no lamp stands there, not because the picture is turned down.
-- What the woods keep is what stays round you: the glow at your feet (eyes), the mist and the
-- dust. (A room's own fill light was checked the same day from the street, with Lighting.Ambient
-- at the room's 2.4 and at the street's 11.2: the two pictures of the house, the yard and the
-- sky are the same, so going indoors never moved the outside.)
-- ONE_SKY = false: WOODS whole, as it was (and its slower dawn).
local ONE_SKY = true
local function underOneSky(street: { [string]: any }, woods: { [string]: any }): { [string]: any }
	if not ONE_SKY then
		return woods
	end
	local g = table.clone(street)
	g.eyes = woods.eyes
	g.fogRate = woods.fogRate
	g.dustRate = woods.dustRate
	return g
end

-- A day brawl's town (Shared's BRAWL_DAY; 2026-12-16, the owner: "also in brawl mode, players
-- should be able to fight in night or day time, right now it's night by default"). The sun and
-- the sky are client Career/Session's (its BRAWL_SKY, held as base camp's morning is, and the
-- fields past the town's edge); this is the colour and the air under them, in place of STREET,
-- WOODS and DAWN for as long as GameState BrawlDay is set: no night tint, the place's own heavy
-- contrast eased, the colours richer than the night's, the picture a little brighter (the town's
-- grass and roads are dark ones, made for the night), shade that isn't black, clear air from one
-- end of the town to the other and from high over it, with a pale haze only far off over the
-- fields, no glow round you, no ground mist, no far blur to speak of. Set by the picture at
-- Quality Level 21: from the street, and from 150, 300 and 400 studs up.
local DAY = {
	tint = Color3.new(1, 0.985, 0.95),
	saturation = 0.32,
	contrast = 0.04,
	brightness = 0,
	density = -0.3,
	haze = -1.2,
	fog = Color3.new(0.78, 0.8, 0.84),
	decay = Color3.new(0.4, 0.47, 0.62),
	ambient = 7,
	outdoor = Vector3.new(6.6, 6.1, 5),
	exposure = 0.42,
	bloom = 0.35,
	dof = 0.02,
	fogRate = 0,
	dustRate = 0,
	eyes = 0,
	baseContrast = 0.6,
}
-- Indoors by day: the same picture (nothing of the outside moves as you step through a door:
-- INDOOR_OWN_LIGHT's rule), with motes in whatever light there is.
local DAY_DUST = 6

local dawnK = -1
-- (Shared's BRAWL_WEATHER: the look the grades were last made with, and what it leaves of the
-- crickets and the birds and whether it hushes the dog and the owl. Nil, 1, 1 and false without.)
local lookWas: any = nil
local crickets, birds, hushed = 1, 1, false
local function register()
	local k = math.max(dawnK, 0)
	local street = if day then DAY else lerpGrade(STREET, DAWN, k)
	local woods = if day then DAY else underOneSky(street, lerpGrade(WOODS, DAWN, k * 0.8))
	local room: { [string]: any }? = nil
	if day then
		room = table.clone(DAY)
		room.dustRate = DAY_DUST
	end
	-- (A brawl's time and weather over them: the same air and light on the street, in the woods
	-- and through a room's windows.)
	local look = lookWas
	if look then
		street, woods = look.grade(street), look.grade(woods)
		room = if room then look.grade(room) else nil
	end
	crickets = if look then look.crickets else 1
	birds = if look then look.birds else 1
	hushed = look ~= nil and look.quiet == true
	Areas.register({
		name = "CareerStreet",
		contains = function(p: Vector3): boolean
			return zoneOf(p) == "Street"
		end,
		woods = if day then 0 else 0.55 * crickets, -- (the crickets: none by day)
		reverb = Enum.ReverbType.Plain,
		priority = 2,
		grade = street,
	})
	Areas.register({
		name = "CareerWoods",
		contains = function(p: Vector3): boolean
			return zoneOf(p) == "Woods"
		end,
		woods = if day then 0 else crickets,
		reverb = Enum.ReverbType.Forest,
		priority = 2,
		grade = woods,
	})
	-- (Indoors, by what's outside the walls: a room on the street, a room in the woods.)
	for name, outside in { CareerIndoor = "Street", CareerIndoorWoods = "Woods" } do
		Areas.register({
			name = name,
			contains = function(p: Vector3): boolean
				local z, out = zoneOf(p)
				return z == "Indoor" and out == outside
			end,
			woods = if day then 0 else 0.12 * crickets,
			reverb = Enum.ReverbType.LivingRoom,
			priority = 5,
			grade = room or indoors(if outside == "Street" then street else woods),
		})
	end
end

-- Heist clock (game minutes since midnight; the heist runs 23:00 → 07:00): dawn from 05:30.
local function updateDawn()
	local clock = tonumber(gs:GetAttribute("CareerClock"))
	local k = 0
	-- (A day brawl: no dawn. Its job clock still runs 11 PM to 7 AM; the grade is DAY throughout.)
	local sunUp = gs:GetAttribute("BrawlDay") == true
	if clock and clock < 720 and gs:GetAttribute("CareerPhase") ~= "Base" and not sunUp then
		k = math.clamp((clock - 330) / 90, 0, 1)
	end
	k = math.floor(k * 20 + 0.5) / 20 -- (re-register only in steps)
	local look = BrawlWeather.look() -- (Shared's BRAWL_WEATHER: nil for a plain night or day)
	if k ~= dawnK or sunUp ~= day or look ~= lookWas then
		dawnK, day, lookWas = k, sunUp, look
		cacheP = nil -- (zoneOf's lid is the day's)
		register()
	end
end

-- The sky from 06:00: the night's clock and sun walked over to the morning by 07:00, the heist's
-- end: twilight by 06:12, the sun on the horizon by 06:25, a low morning sun (15 degrees) at
-- seven. The night's put back once it's over and the screen's black (not on the way back,
-- "Return": skyStep); base camp's morning is Career/Session's: no tug of war over Lighting there.
local SKY_FROM, SKY_TO = 360, 420 -- heist clock (game minutes)
-- { share of the hour, the sun's elevation (degrees), Lighting.Brightness }
local SKY_KEYS = { { 0.2, -8, 1.5 }, { 0.42, 0, 2.3 }, { 1, 15, 3 } }
type Sky = { clock: number, bright: number, at: { number } }
local skyFrom: Sky? = nil
local skyK, skyGoal = 0, 0

-- This latitude's morning clocks with the sun at each SKY_KEYS elevation (searched in one go, no
-- yield: no odd sky ever renders mid-search).
local function morningClocks(): { number }
	local orig = Lighting.ClockTime
	local out = {}
	for i, key in SKY_KEYS do
		local want = math.sin(math.rad(key[2]))
		out[i] = 5 + i * 0.5
		for step = 0, 200 do
			local c = 2 + step * 0.05
			Lighting.ClockTime = c
			if Lighting:GetSunDirection().Y >= want then
				out[i] = c
				break
			end
		end
	end
	Lighting.ClockTime = orig
	return out
end

local function skyStep(dt: number)
	local clock = tonumber(gs:GetAttribute("CareerClock"))
	local phase = gs:GetAttribute("CareerPhase")
	local career = gs:GetAttribute("Mode") == "Career"
	-- (The truck pulling out, "Return": the screen's still going to black over that morning, the
	-- server's FADE_IN of it. The sky's left as it stands till it's base camp's, under the black:
	-- put back at once, the night showed for a second before the fade closed. Lead, 2026-12-13.)
	if career and phase == "Return" and skyFrom then
		return
	end
	-- (Not in a day brawl: its sky is held by Career/Session from start to end, and two hands on
	-- Lighting.ClockTime would pull against each other.)
	local heist = phase == "Heist" and career and gs:GetAttribute("BrawlDay") ~= true
	skyGoal = if heist and clock and clock < 720 then math.clamp((clock - SKY_FROM) / (SKY_TO - SKY_FROM), 0, 1) else 0
	local from = skyFrom
	if not heist or (skyGoal <= 0 and skyK < 0.01) then
		if from then
			Lighting.ClockTime, Lighting.Brightness = from.clock, from.bright
			skyFrom, skyK = nil, 0
		end
		return
	end
	if not from then
		from = { clock = Lighting.ClockTime, bright = Lighting.Brightness, at = morningClocks() }
		skyFrom = from
	end
	local f = from :: Sky
	skyK += (skyGoal - skyK) * math.min(1, dt * 0.6) -- (the clock moves in steps: eased between)
	-- Between the two keys either side of skyK (the night's own clock and brightness first).
	local k0, c0, b0 = 0, f.clock, f.bright
	for i, key in SKY_KEYS do
		local k1, c1, b1 = key[1], f.at[i], key[3]
		if skyK <= k1 or i == #SKY_KEYS then
			local u = math.clamp((skyK - k0) / math.max(k1 - k0, 1e-3), 0, 1)
			Lighting.ClockTime = (c0 + ((c1 - c0) % 24) * u) % 24 -- (forward, past midnight)
			Lighting.Brightness = b0 + (b1 - b0) * u
			return
		end
		k0, c0, b0 = k1, c1, b1
	end
end

-- Street lights -----------------------------------------------------------------------------------------

local lamps: { BasePart } = {}
local flickering: { [BasePart]: boolean } = {}

local function lampLights(head: BasePart): { Light }
	local out = {}
	for _, d in (head.Parent or head):GetDescendants() do
		if d:IsA("Light") then
			table.insert(out, d)
		end
	end
	return out
end

-- One stutter: `len` seconds of it (default 1.1–2.3), then back to `rest` of full (default 1).
local function flicker(head: BasePart, len: number?, rest: number?)
	if flickering[head] or head:GetAttribute("Dead") then
		return
	end
	local lens = head.Parent and head.Parent:FindFirstChild("Lens")
	local lights = lampLights(head)
	if #lights == 0 then
		return
	end
	flickering[head] = true
	-- (Full brightness is kept on the light: an unsteady lamp rests below it between stutters.)
	local bright = {}
	for i, l in lights do
		local full = l:GetAttribute("FullBrightness")
		if typeof(full) ~= "number" then
			full = l.Brightness
			l:SetAttribute("FullBrightness", full)
		end
		bright[i] = full
	end
	local color: Color3? = nil
	if lens and lens:IsA("BasePart") then
		local full = lens:GetAttribute("FullColor")
		if typeof(full) ~= "Color3" then
			full = lens.Color
			lens:SetAttribute("FullColor", full)
		end
		color = full
	end
	local function set(on: number)
		for i, l in lights do
			l.Brightness = bright[i] * on
		end
		if lens and lens:IsA("BasePart") and color then
			lens.Color = color:Lerp(Color3.fromRGB(70, 60, 50), 1 - on)
		end
	end
	task.spawn(function()
		local stop = os.clock() + (len or rand(1.1, 2.3))
		-- (Dead mid-stutter: a car's knocked it down, server Career/Ram. Its light's off and its
		-- lens dark from there, and neither's lit again from here: only the brightness goes back to
		-- full, for a town that's kept and its lamp stood up again.)
		while os.clock() < stop and head.Parent and not head:GetAttribute("Dead") do
			set(if math.random() < 0.55 then rand(0, 0.15) else rand(0.6, 1))
			task.wait(rand(0.04, 0.18))
		end
		if head:GetAttribute("Dead") then
			for i, l in lights do
				l.Brightness = bright[i]
			end
		else
			set(rest or 1)
		end
		flickering[head] = nil
	end)
end

local function nearestLamp(p: Vector3): (BasePart?, number)
	local best, bestD = nil, math.huge
	for _, h in lamps do
		if h.Parent and not h:GetAttribute("Dead") then
			local d = (h.Position - p).Magnitude
			if d < bestD then
				best, bestD = h, d
			end
		end
	end
	return best, bestD
end

-- Beds + one-shots ------------------------------------------------------------------------------------------

type Bed = { sound: Sound?, cur: number, want: (z: string?) -> number }
local beds: { Bed } = {}
local lampD = math.huge
local dayCamp = false -- (at base camp by day: the camera's in the base rect, no heist on; or anywhere in a day brawl)

local function bed(name: string, speed: number, want: (z: string?) -> number)
	local s = Audio.loop(name, { Volume = 0, PlaybackSpeed = speed })
	table.insert(beds, { sound = s, cur = 0, want = want })
end

local function startBeds()
	-- A house with the power on: the fridge, the wiring.
	bed("LightHum", 0.55, function(z)
		return if z == "Indoor" then 0.05 else 0
	end)
	-- Right under a sodium lamp, its ballast buzzing.
	bed("LightHum", 0.85, function(z)
		if z ~= "Street" or lampD > 16 or dayCamp then
			return 0
		end
		return 0.06 * (1 - lampD / 16)
	end)
	-- Base camp by day: birds in the trees round the lot, a light wind (muffled in the truck).
	bed("CareerBirds", 1, function(z)
		if not dayCamp then
			return 0
		end
		return (if z == "Indoor" then 0.09 else 0.25) * birds
	end)
end

local nextDog, nextOwl, nextFlicker, nextLamp, nextUnsteady = 0, 0, 0, 0, 0

-- The unsteady lamps within earshot-and-sight: a stutter every 2–6 s, a dim, wrong glow between.
local function unsteady(t: number, p: Vector3)
	if t < nextUnsteady or day then -- (a day brawl: the lamps are out)
		return
	end
	nextUnsteady = t + rand(2, 6)
	for _, h in lamps do
		if h.Parent and h:GetAttribute("Unsteady") and (h.Position - p).Magnitude < 320 then
			flicker(h, rand(0.4, 1.6), rand(0.35, 0.7))
		end
	end
end

local function oneShots(t: number, z: string?, p: Vector3)
	if not z or z == "Indoor" or dayCamp or hushed or player:GetAttribute("Status") == "Dead" then
		return -- (base camp by day: birdsong only; a storm in a brawl: nothing's out in it)
	end
	local function around(r0: number, r1: number, up: number): Vector3
		local a = math.random() * math.pi * 2
		local r = rand(r0, r1)
		return p + Vector3.new(math.cos(a) * r, up, math.sin(a) * r)
	end
	if nextDog == 0 then
		nextDog = t + rand(25, 60)
		nextOwl = t + rand(40, 90)
		nextFlicker = t + rand(15, 30)
	end
	if t > nextDog then
		-- Somebody's dog, a long way off, at something.
		nextDog = t + rand(55, 130)
		Audio.playAt(if math.random() < 0.5 then "CareerFarDog1" else "CareerFarDog2", around(260, 420, 10), {
			Volume = rand(0.22, 0.36),
			PlaybackSpeed = rand(1.05, 1.2),
			RollOffMode = Enum.RollOffMode.InverseTapered,
			RollOffMinDistance = 60,
			RollOffMaxDistance = 800,
		})
	end
	if t > nextOwl then
		nextOwl = t + rand(60, 150)
		if z == "Woods" or math.random() < 0.4 then
			Audio.playAt("Owl", around(60, 140, 25), {
				Volume = rand(0.25, 0.45),
				PlaybackSpeed = rand(0.9, 1.05),
				RollOffMinDistance = 20,
				RollOffMaxDistance = 260,
			})
		end
	end
	if t > nextFlicker then
		nextFlicker = t + rand(20, 45)
		local pool = {}
		for _, h in lamps do
			local own = h:GetAttribute("Dead") or h:GetAttribute("Unsteady")
			if h.Parent and not own and (h.Position - p).Magnitude < 140 then
				table.insert(pool, h)
			end
		end
		if #pool > 0 then
			flicker(pool[math.random(1, #pool)])
		end
	end
end

local function updateBeds(dt: number, z: string?)
	local on = here() and z ~= nil
	local k = math.min(1, dt * 0.9)
	for _, b in beds do
		local target = if on then b.want(z) else 0
		b.cur += (target - b.cur) * k
		if b.sound then
			b.sound.Volume = b.cur
		end
	end
end

-- Init --------------------------------------------------------------------------------------------------

local function loadLayout(folder: Instance)
	local ok, list = pcall(function()
		return HttpService:JSONDecode(folder:GetAttribute("Core") or "[]")
	end)
	if ok and typeof(list) == "table" then
		local out = {}
		for _, r in list do
			if typeof(r) == "table" and #r == 4 then
				table.insert(out, { x0 = r[1], z0 = r[2], x1 = r[3], z1 = r[4] })
			end
		end
		core = out
	end
	local okB, b = pcall(function()
		return HttpService:JSONDecode(folder:GetAttribute("Base") or "[]")
	end)
	if okB and typeof(b) == "table" and #b == 4 then
		base = { x0 = b[1], z0 = b[2], x1 = b[3], z1 = b[4] }
	end
	cacheP = nil
end

local function track(tag: string, list: { BasePart })
	for _, x in CollectionService:GetTagged(tag) do
		if x:IsA("BasePart") then
			table.insert(list, x)
		end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(x)
		if x:IsA("BasePart") then
			table.insert(list, x)
			cacheP = nil
		end
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(x)
		local i = table.find(list, x :: any)
		if i then
			table.remove(list, i)
			cacheP = nil
		end
	end)
end

function World.init(ctx)
	Audio = ctx.Audio
	Areas = ctx.Areas
	track("CareerInside", insideBoxes)
	track("CareerStreetLight", lamps)
	-- (The fountain's sound goes with its part: a new town's fountain is a new part, so a new loop.)
	local function fountain(x: Instance)
		if x:IsA("BasePart") and not x:FindFirstChild("CareerFountain") then
			Audio.loopAt("CareerFountain", x, {
				Volume = 0.6,
				RollOffMode = Enum.RollOffMode.InverseTapered,
				RollOffMinDistance = 8,
				RollOffMaxDistance = 60,
			})
		end
	end
	for _, x in CollectionService:GetTagged("CareerFountain") do
		fountain(x)
	end
	CollectionService:GetInstanceAddedSignal("CareerFountain"):Connect(fountain)
	register()
	startBeds()
	task.spawn(function()
		local night = NightReady.root("Career")
		-- (A new town every heist, gs CareerTownSeed: its folder is a new one, with its own layout.)
		local current: Instance? = nil
		local function watchFolder(folder: Instance)
			if folder.Name ~= "Neighborhood" or folder == current then
				return
			end
			current = folder
			loadLayout(folder)
			for _, name in { "Core", "Base" } do
				folder:GetAttributeChangedSignal(name):Connect(function()
					loadLayout(folder)
				end)
			end
		end
		night.ChildAdded:Connect(watchFolder)
		gs:GetAttributeChangedSignal("CareerTownSeed"):Connect(function()
			local folder = night:FindFirstChild("Neighborhood")
			if folder then
				loadLayout(folder)
			end
		end)
		local folder = night:FindFirstChild("Neighborhood") or night:WaitForChild("Neighborhood", 120)
		if folder then
			watchFolder(folder)
		end
	end)
	RunService.RenderStepped:Connect(skyStep)
	-- (A day brawl's grade at once, on and off: both happen under a black screen, and the sky,
	-- Career/Session's, turns the same frame.)
	gs:GetAttributeChangedSignal("BrawlDay"):Connect(updateDawn)
	RunService.Heartbeat:Connect(function(dt)
		local t = os.clock()
		local p = camPos()
		local z = zoneOf(p)
		if t > nextLamp then
			nextLamp = t + 0.3
			dayCamp = gs:GetAttribute("Mode") == "Career"
				and base ~= nil
				and inRect(base :: Rect, p)
				and gs:GetAttribute("CareerPhase") ~= "Heist"
			dayCamp = dayCamp or (day and z ~= nil)
			if z == "Street" then
				local _, d = nearestLamp(p)
				lampD = d
			else
				lampD = math.huge
			end
			updateDawn()
		end
		updateBeds(dt, z)
		if here() then
			oneShots(t, z, p)
			unsteady(t, p)
		end
	end)
end

return World
