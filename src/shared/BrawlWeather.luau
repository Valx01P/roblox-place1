-- ModuleScript → ReplicatedStorage.Shared.BrawlWeather
-- The town brawl's time of day and weather (Shared.Nights.Career's BRAWL_WEATHER, where the switch
-- and the two lists are: Brawl.Times and Brawl.Weathers): what each one is, in numbers. The host
-- picks one of each on the brawl's card; any time goes with any weather.
--   • The time of day is the brawl's own pick (server Career/Brawl's chooseTime, GameState
--     BrawlTime and BrawlDay), with more to choose from: W.Times says what each does to the sky
--     and to the picture, and whether the town's lamps stay lit.
--   • The weather is the second pick (server Career/BrawlWeather: GameState W.Pick for the card,
--     W.Now while a match with weather in it runs): W.Weathers says what each does to the air,
--     the sky and the light, and what falls, blows and strikes.
--   • W.look(time, weather) is the two together, for the three places that draw it: client
--     Career/Session's sky (the sun, the clouds, the stars), client Career/World's grade (the
--     air's colour and thickness, the light, the crickets) and client Career/BrawlWeather (the
--     rain, the wind, the lightning, the sounds). Nil for a plain night and a plain day: those
--     are drawn exactly as they were before any of this.
-- Weather is seen and heard only: nothing here reaches a shot, a hit or anyone's health. The one
-- thing that moves anybody is WIND_PUSH, below, with its own switch.

local Career = require(script.Parent.Nights.Career)

-- 2026-12-17, the owner, of the hurricane: "a night time rainy hurricane battle for instance and
-- that would just be epic". The lead's reading left this one open ("whether the wind actually
-- pushes fliers ... is your call"), so it has its own switch: in a hurricane, whoever is flying
-- (a pack, the broom, the carpet, the oxygen) is carried Wind.Push studs/s the way the wind
-- blows, one steady direction for the whole match, shown by an arrow on the brawl's board. Mild:
-- 16 studs/s, where the slowest thing that flies does 90, the broom 150 (245 with Shift held)
-- and the carpet 105 (170): you feel it hovering and it bends a straight line a little, and
-- nobody is ever held back by it. Not on foot, not in a car or the helicopter, not under a roof,
-- and less the nearer the ground; it is added to the flight's own speed, so a wall stops it as
-- it stops any flight, and the town's edge pushes back harder than it carries. `false`: a
-- hurricane moves nobody, and no arrow.
local WIND_PUSH = true

local B: any = Career.Brawl -- (nil with PVP off)

local W = {}

W.On = B ~= nil and B.Weathers ~= nil
W.Push = WIND_PUSH
W.Kinds = (W.On and B.Weathers or {}) :: { string } -- the weathers, in the card's order
W.Hours = ((B and B.Times) or {}) :: { string } -- the times of day, in the card's order
-- GameState attributes (the server's; clients only read them).
W.Pick = "BrawlWeather" -- the host's pick, for the card (as BrawlTime is the time's)
W.Now = "BrawlWeatherOn" -- this match's weather, from under the fade out to under the fade home; nil for Clear
W.Wind = "BrawlWind" -- degrees round from +X toward +Z: the way this match's wind blows
W.Strike = "BrawlStrike" -- the next bolt: "serial when x z power" (`when`: the server's clock)
W.Tune = "BrawlWeatherTune" -- Studio only: numbers changed in a running test (W.tune)

-- The times of day. `Sun`: a day's pick (the brawl's clock twelve hours on, GameState BrawlDay,
-- the day's grade under it). `Lamps`: the town's lamps stay lit (server Career/Brawl's
-- `daylight` puts them out otherwise). `Mood`: how much of a weather's daytime air it wears (0 a
-- night's, 1 a day's). `Sky`: Lighting, set over the day brawl's own sky (client Career/Session's
-- BRAWL_SKY). `Grade`: set over the day's grade (client Career/World's DAY; client/Atmosphere's
-- Grade fields). `Clouds`, `Rays`: workspace.Terrain.Clouds and the sun rays' Intensity.
W.Times = {
	Night = { Sun = false, Lamps = true, Mood = 0 },
	-- (The day brawl as it was: a clear early afternoon.)
	Day = { Sun = true, Lamps = false, Mood = 1 },
	-- High noon: the sun nearly overhead, short hard shadows, white light, a deep sky.
	Noon = {
		Sun = true,
		Lamps = false,
		Mood = 1,
		Sky = {
			ClockTime = 12,
			GeographicLatitude = 18, -- (the sun 72 degrees up: walls still catch it)
			Brightness = 3.1,
			ColorShift_Top = Color3.new(0.2, 0.19, 0.15),
			ShadowSoftness = 0.08,
		},
		Grade = {
			tint = Color3.new(1, 0.995, 0.97),
			saturation = 0.38,
			contrast = 0.08,
			exposure = 0.48,
			haze = -1.5,
			outdoor = Vector3.new(6.9, 6.6, 5.9),
			bloom = 0.45,
		},
		Clouds = { Cover = 0.3, Density = 0.26, Color = Color3.fromRGB(246, 247, 250) },
		Rays = 0.03,
	},
	-- Dusk: the sun on the horizon, long shadows, the sky orange, the lamps on.
	Dusk = {
		Sun = true,
		Lamps = true,
		Mood = 0.45,
		Sky = {
			ClockTime = 17.72,
			Brightness = 1.7,
			ColorShift_Top = Color3.new(0.9, 0.46, 0.2),
			ShadowSoftness = 0.3,
			EnvironmentDiffuseScale = 0.75,
		},
		Grade = {
			tint = Color3.new(1, 0.9, 0.82),
			saturation = 0.2,
			contrast = 0.06,
			exposure = 0.3,
			density = -0.2,
			haze = 0.3,
			fog = Color3.new(0.78, 0.5, 0.4),
			decay = Color3.new(0.62, 0.34, 0.3),
			ambient = 5.2,
			outdoor = Vector3.new(5, 3.9, 3.5),
			bloom = 0.7,
			dof = 0.03,
			eyes = 0.15,
		},
		Clouds = { Cover = 0.52, Density = 0.3, Color = Color3.fromRGB(255, 186, 150) },
		Rays = 0.14,
	},
}

-- The weathers. For each:
--   Air      the picture and the air, by night and by day (a time's Mood blends the two):
--            density, haze, fog, decay: the grade's own (density and haze are offsets from the
--              place's, as every grade's are; a brawl's air is never thinner than its time's)
--            light: × the fill light, indoors and out · exposure, saturation: added
--            tint: × the picture's · bloom: × the bloom · mist: ground mist, puffs a second
--              (client/Atmosphere's own, never under the place's. Fog alone asks for more, and
--              no more than the woods have: at 34 a second it cost 8 ms a frame in a test, the
--              big soft puffs drawn over each other; at 12, nothing that could be measured)
--   Clouds   Cover and Density; the colour by night and by day
--   Sun      × the sun's brightness, in a day's sky · Shade: the sky's light toward this grey,
--            by Grey (0..1)
--   Stars    how many are left · Wet: the gloss on things (Lighting.EnvironmentSpecularScale)
--   Lamps    dark enough by day that the town's lamps stay lit (W.lampsOut)
--   Crickets, Birds   × the town's own beds · Quiet: no dog, no owl
--   Rain     Rate drops a second on each square stud of open sky round the camera; Speed
--            studs/s; Slant degrees off straight down, with the wind; Size and Stretch the
--            streak; Splash splashes a second on each square stud of ground by you; Volume out
--            of doors and Roof under one
--   Wind     Volume and Pitch of the gale, Roar the hiss under it; Leaves leaves and bits and
--            Sheets of spray a second past the camera, the spray at Speed studs/s and the leaves
--            at about half that; Push studs/s it carries a flier (WIND_PUSH)
--   Lightning  a bolt every Every[1]..Every[2] seconds, Near..Far studs from a fighter
--   Sight    studs, about, at which a fighter standing in the road is lost to the eye in it
--            (read off pictures of stand-ins at 50, 100, 150, 200 and 300 studs, 2026-12-17: a
--            note, nothing reads it but `weather list`. Rain's is a guess past the last of them,
--            which still showed faintly. A rival's marker shows at any range, as it always did.)
W.Weathers = {
	Clear = {},
	-- Fog: thick and still. Fighters lose each other at range; up close nothing changes.
	Fog = {
		Sight = 150,
		Air = {
			Night = {
				density = 0.28,
				haze = 2.4,
				fog = Color3.new(0.2, 0.215, 0.25),
				decay = Color3.new(0.1, 0.11, 0.135),
				light = 1.05,
				exposure = 0.02,
				saturation = -0.1,
				tint = Color3.new(0.96, 0.98, 1),
				bloom = 1.25,
				mist = 12,
			},
			-- (Warm of grey: the day's blue sky comes through any haze, and a neutral one reads blue.)
			Day = {
				density = 0.14,
				haze = 2.6,
				fog = Color3.new(0.87, 0.84, 0.785),
				decay = Color3.new(0.805, 0.785, 0.755),
				light = 0.9,
				exposure = -0.08,
				saturation = -0.32,
				tint = Color3.new(0.97, 0.985, 1),
				bloom = 1,
				mist = 12,
			},
		},
		Clouds = {
			Cover = 0.74,
			Density = 0.5,
			Night = Color3.fromRGB(34, 37, 44),
			Day = Color3.fromRGB(206, 209, 214),
		},
		Sun = 0.42,
		Shade = Color3.new(0.3, 0.31, 0.33),
		Grey = 0.85,
		Stars = 0,
		Crickets = 0.5,
		Birds = 0.4,
	},
	-- Rain: steady, straight down, the sky closed over, everything a little wet and grey.
	Rain = {
		Sight = 400,
		Air = {
			Night = {
				density = 0.09,
				haze = 1.6,
				fog = Color3.new(0.24, 0.25, 0.29),
				decay = Color3.new(0.13, 0.14, 0.17),
				light = 0.94,
				exposure = -0.02,
				saturation = -0.08,
				tint = Color3.new(0.94, 0.97, 1),
				bloom = 1.35,
			},
			Day = {
				density = -0.1,
				haze = 1.4,
				fog = Color3.new(0.66, 0.67, 0.66),
				decay = Color3.new(0.53, 0.55, 0.57),
				light = 0.9,
				exposure = -0.04,
				saturation = -0.4,
				tint = Color3.new(0.95, 0.975, 1),
				bloom = 1,
			},
		},
		Clouds = {
			Cover = 0.88,
			Density = 0.72,
			Night = Color3.fromRGB(36, 40, 48),
			Day = Color3.fromRGB(150, 156, 166),
		},
		Sun = 0.45,
		Shade = Color3.new(0.26, 0.29, 0.34),
		Grey = 0.9,
		Stars = 0,
		Wet = 1,
		Crickets = 0.2,
		Birds = 0,
		Rain = { Rate = 0.16, Speed = 88, Slant = 5, Size = 0.5, Stretch = 3, Splash = 0.1, Volume = 0.42, Roof = 0.4 },
	},
	-- Thunderstorm: harder rain under a darker sky, and lightning: the whole town lit for an
	-- instant, the thunder after it by how far off the bolt came down.
	Thunderstorm = {
		Sight = 300,
		Air = {
			Night = {
				density = 0.13,
				haze = 1.9,
				fog = Color3.new(0.17, 0.18, 0.22),
				decay = Color3.new(0.09, 0.1, 0.13),
				light = 0.86,
				exposure = -0.05,
				saturation = -0.12,
				tint = Color3.new(0.92, 0.96, 1),
				bloom = 1.4,
			},
			-- (A storm's day is grey, not dark: darker than this and it can't be told from its night.)
			Day = {
				density = -0.04,
				haze = 1.7,
				fog = Color3.new(0.59, 0.59, 0.575),
				decay = Color3.new(0.47, 0.48, 0.485),
				light = 0.8,
				exposure = -0.06,
				saturation = -0.5,
				tint = Color3.new(0.96, 0.972, 1),
				bloom = 1.1,
			},
		},
		Clouds = {
			Cover = 0.96,
			Density = 0.86,
			Night = Color3.fromRGB(22, 25, 32),
			Day = Color3.fromRGB(92, 98, 110),
		},
		Sun = 0.34,
		Shade = Color3.new(0.2, 0.23, 0.29),
		Grey = 1,
		Stars = 0,
		Wet = 1,
		Lamps = true,
		Crickets = 0,
		Birds = 0,
		Quiet = true,
		Rain = {
			Rate = 0.26,
			Speed = 96,
			Slant = 12,
			Size = 0.55,
			Stretch = 3.4,
			Splash = 0.16,
			Volume = 0.55,
			Roof = 0.5,
		},
		Wind = { Volume = 0.7, Pitch = 0.85, Roar = 0, Leaves = 0, Sheets = 0, Speed = 60, Push = 0 },
		Lightning = { Every = { 9, 22 }, Near = 120, Far = 900 },
	},
	-- Hurricane: the storm at its worst. The rain comes in sideways, the wind is the loudest
	-- thing there is, leaves and spray go by on it, and nobody sees far.
	Hurricane = {
		Sight = 200,
		Air = {
			Night = {
				density = 0.2,
				haze = 2.2,
				fog = Color3.new(0.16, 0.175, 0.21),
				decay = Color3.new(0.085, 0.095, 0.12),
				light = 0.84,
				exposure = -0.05,
				saturation = -0.16,
				tint = Color3.new(0.9, 0.95, 1),
				bloom = 1.4,
			},
			Day = {
				density = 0.12,
				haze = 2.2,
				fog = Color3.new(0.5, 0.505, 0.5),
				decay = Color3.new(0.39, 0.4, 0.41),
				light = 0.7,
				exposure = -0.14,
				saturation = -0.52,
				tint = Color3.new(0.94, 0.965, 1),
				bloom = 1.1,
			},
		},
		Clouds = {
			Cover = 1,
			Density = 0.95,
			Night = Color3.fromRGB(18, 21, 27),
			Day = Color3.fromRGB(82, 88, 98),
		},
		Sun = 0.28,
		Shade = Color3.new(0.19, 0.22, 0.27),
		Grey = 1,
		Stars = 0,
		Wet = 1,
		Lamps = true,
		Crickets = 0,
		Birds = 0,
		Quiet = true,
		Rain = {
			Rate = 0.62,
			Speed = 118,
			Slant = 38,
			Size = 0.7,
			Stretch = 4.5,
			Splash = 0.2,
			Volume = 0.62,
			Roof = 0.55,
		},
		Wind = { Volume = 1.9, Pitch = 0.62, Roar = 0.16, Leaves = 110, Sheets = 22, Speed = 120, Push = 16 },
		Lightning = { Every = { 7, 18 }, Near = 120, Far = 900 },
	},
}

-- Does the town's street lighting go out for `time` in `weather` (server Career/Brawl's
-- `daylight`): a day's pick whose row doesn't keep the lamps, under a sky that isn't dark enough
-- to bring them on. (With BRAWL_WEATHER off the only day's pick is Day and there's no weather.)
function W.lampsOut(time: any, weather: any): boolean
	local hour = W.Times[if typeof(time) == "string" then time else "Night"]
	local row = if W.On and typeof(weather) == "string" then W.Weathers[weather] else nil
	return hour ~= nil and hour.Sun == true and hour.Lamps ~= true and not (row ~= nil and row.Lamps == true)
end

local function mixed(a: any, b: any, k: number): any
	if typeof(a) == "number" and typeof(b) == "number" then
		return a + (b - a) * k
	elseif typeof(a) == "Color3" and typeof(b) == "Color3" then
		return a:Lerp(b, k)
	end
	return if k < 0.5 then a else b
end

-- A look: what one time and one weather together ask for.
--   key, time, weather   which it is ("Dusk|Rain")
--   sun                  a day's pick (GameState BrawlDay is set for it)
--   row                  the weather's row, for what falls, blows and strikes (W.Weathers)
--   sky(base)            Lighting's values to hold: `base` (the day brawl's own sky) with the
--                        time's and the weather's over it; by night only the weather's few
--   clouds, stars, rays  the clouds' values, the stars left, the sun rays' Intensity (nil: as
--                        the day's, or by night as they stand)
--   grade(base)          `base` (a grade of the town's) with the time's and the weather's over it
--   crickets, birds      × the town's beds · quiet: no dog, no owl
local looks: { [string]: any } = {}

function W.look(time: any, weather: any): any
	if not W.On then
		return nil
	end
	local t = if typeof(time) == "string" and W.Times[time] then time else "Night"
	local w = if typeof(weather) == "string" and W.Weathers[weather] then weather else "Clear"
	local hour, row = W.Times[t], W.Weathers[w]
	if not row.Air and not hour.Sky and not hour.Grade then
		return nil -- (a plain night, a plain day: as they were)
	end
	local key = t .. "|" .. w
	local look = looks[key]
	if look then
		return look
	end
	local mood: number = hour.Mood
	local air: { [string]: any }? = nil
	if row.Air then
		air = {}
		for k, v in row.Air.Night do
			(air :: any)[k] = mixed(v, row.Air.Day[k], mood)
		end
	end
	local clouds: { [string]: any }? = if hour.Clouds then table.clone(hour.Clouds) else nil
	if row.Clouds then
		clouds = {
			Cover = row.Clouds.Cover,
			Density = row.Clouds.Density,
			Color = row.Clouds.Night:Lerp(row.Clouds.Day, mood),
		}
	end
	local held: { [string]: any }? = nil
	look = {
		key = key,
		time = t,
		weather = w,
		sun = hour.Sun == true,
		row = row,
		clouds = clouds,
		stars = row.Stars,
		rays = if row.Sun then (hour.Rays or 0.06) * row.Sun else hour.Rays,
		crickets = row.Crickets or 1,
		birds = row.Birds or 1,
		quiet = row.Quiet == true,
	}
	function look.sky(base: { [string]: any }?): { [string]: any }
		if held then
			return held
		end
		local out: { [string]: any } = {}
		if hour.Sun then
			for k, v in base or {} do
				out[k] = v
			end
			for k, v in hour.Sky or {} do
				out[k] = v
			end
			if row.Sun then
				out.Brightness = (out.Brightness or 2) * row.Sun
				out.ShadowSoftness = 1
				if typeof(out.ColorShift_Top) == "Color3" and row.Shade then
					out.ColorShift_Top = out.ColorShift_Top:Lerp(row.Shade, row.Grey or 1)
				end
			end
		end
		if row.Wet then
			out.EnvironmentSpecularScale = row.Wet
		end
		held = out
		return out
	end
	function look.grade(base: { [string]: any }): { [string]: any }
		local g = table.clone(base)
		for k, v in hour.Grade or {} do
			g[k] = v
		end
		local a = air
		if a then
			g.density = math.max(g.density, a.density)
			g.haze = a.haze
			g.fog = a.fog
			g.decay = a.decay
			g.ambient *= a.light
			g.outdoor *= a.light
			g.exposure += a.exposure
			g.saturation += a.saturation
			g.tint = Color3.new(g.tint.R * a.tint.R, g.tint.G * a.tint.G, g.tint.B * a.tint.B)
			g.bloom *= a.bloom
			g.fogRate = math.max(g.fogRate, a.mist or 0)
			if row.Lightning then
				g.lightning = true -- (client/Atmosphere: a strike lights this grade)
			end
		end
		return g
	end
	looks[key] = look
	return look
end

-- Studio only (`night career weather "tune <path> <value>"`): one number or colour of the tables
-- above changed in a running test, so a look can be set by eye without a restart. `path` is from
-- W ("Weathers.Fog.Air.Night.density"); `value` a number, or "r,g,b" (0..255) for a colour. Every
-- look is made again from the tables. Returns what it set, or nil and why not.
function W.tune(path: string, value: string): (any, string?)
	local at: any = W
	local keys = string.split(path, ".")
	for i = 1, #keys - 1 do
		at = at[keys[i]]
		if typeof(at) ~= "table" then
			return nil, "no " .. keys[i] .. " in " .. path
		end
	end
	local last: any = keys[#keys]
	last = tonumber(last) or last -- (Every.1)
	local was = at[last]
	local v: any = nil
	local r, g, b = string.match(value, "^([%d%.]+),([%d%.]+),([%d%.]+)$")
	if r then
		v = Color3.fromRGB(tonumber(r) :: number, tonumber(g) :: number, tonumber(b) :: number)
	elseif value == "true" or value == "false" then
		v = value == "true"
	else
		v = tonumber(value)
	end
	if v == nil or (was ~= nil and typeof(was) ~= typeof(v)) then
		return nil, string.format("%s is a %s", path, typeof(was))
	end
	at[last] = v
	table.clear(looks)
	return v
end

return W
