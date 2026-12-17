-- ModuleScript → Server.Nights.Career.BrawlWeather
-- The town brawl's weather, the server's part (Shared.Nights.Career's BRAWL_WEATHER; 2026-12-17,
-- the owner: "you can customize if you want the map to be night, day, noon, foggy, rainy,
-- thunderstorm, or hurricane ... so like you could have a night time rainy hurricane battle").
-- Only listed in Career's PARTS while that switch is on. What each weather is, in numbers, is
-- Shared.BrawlWeather; everything seen and heard is client Career/BrawlWeather's. Here:
--   • The pick: the host's, on the brawl's card, by the rules of the count and the time of day
--     (server Career/Brawl's choose and chooseTime): theirs alone, never with a match on or on its
--     way out, kept for the session, saved nowhere, CLEAR to begin with and for anything not on
--     the card ("Drive" { career = "BrawlWeather", weather }, and the one that comes with the
--     start: Weather.choose). GameState BrawlWeather is the pick, for the card.
--   • A match's weather: GameState BrawlWeatherOn is its name from the brawl's start, under the
--     fade out, to its clear, under the fade home (never set for CLEAR, and never outside a
--     brawl). Every client in the brawl draws it from that, so it is the same for all of them and
--     a late joiner has it too. BrawlWind is the way its wind blows, in degrees: one steady
--     direction a match, picked here.
--   • Lightning: when and where, picked here so everyone sees the same bolt at the same moment.
--     GameState BrawlStrike is the next one, "serial when x z power", `when` on the server's own
--     clock a little ahead; a client that reads it late has missed that one and takes the next.
--     A bolt comes down somewhere round a fighter, inside the town. It hurts nobody.
-- Nothing here touches a shot, a hit or anyone's health.
--
-- Studio: `night career weather [cmd]`: see Weather.debug at the foot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Shared = require(ReplicatedStorage.Shared.Nights.Career)
local W = require(ReplicatedStorage.Shared.BrawlWeather)

local Weather = {}

local LEAD = 1.2 -- seconds ahead of its moment that a bolt is told (every client has it by then)
local FIRST = { 5, 9 } -- seconds into a match before its first bolt (the fade is off by 3.4)
local WINDS = 8 -- the compass points a match's wind is picked from

local gs = Net.gameState()
local Game: any = nil
local pick = "Clear" -- the host's pick: this session's brawls have this weather
local now: string? = nil -- this match's (nil: clear, or no match)
local token = 0 -- (a match's bolts: the loop that owns them)
local serial = 0
local rng = Random.new()

local function known(name: any): string?
	if typeof(name) ~= "string" then
		return nil
	end
	for _, kind in W.Kinds do
		if string.lower(kind) == string.lower(name) then
			return kind
		end
	end
	return nil
end

local function tell()
	gs:SetAttribute(W.Pick, pick)
end

-- A bolt, `secs` from now, at `at` (its foot; nil: somewhere round a fighter).
local function strike(row: any, secs: number, at: Vector3?)
	local spec = row.Lightning or {}
	local near: number, far: number = spec.Near or 120, spec.Far or 900
	local where = at
	if not where then
		local list = if Game then Game.Nights.participants() else {}
		local p = if #list > 0 then list[rng:NextInteger(1, #list)] else nil
		local c = p and p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		local from = if root and root:IsA("BasePart") then root.Position else Shared.Origin
		local a = rng:NextNumber(0, math.pi * 2)
		local u = rng:NextNumber()
		local d = near + (far - near) * u * u -- (near ones more often than far)
		where = from + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	end
	local town = Shared.Town
	local x = math.clamp((where :: Vector3).X, town.x0 + 20, town.x1 - 20)
	local z = math.clamp((where :: Vector3).Z, town.z0 + 20, town.z1 - 20)
	serial += 1
	gs:SetAttribute(
		W.Strike,
		string.format(
			"%d %.3f %.0f %.0f %.2f",
			serial,
			workspace:GetServerTimeNow() + secs,
			x,
			z,
			rng:NextNumber(0.75, 1)
		)
	)
end

-- This match's weather is `name` from here (nil or "Clear": none). Its wind and its bolts with it.
local function set(name: string?)
	token += 1
	local tok = token
	local row = if name then W.Weathers[name] else nil
	now = if row and row.Air then name else nil
	gs:SetAttribute(W.Now, now)
	gs:SetAttribute(W.Strike, nil)
	gs:SetAttribute(W.Wind, if now and row.Wind then rng:NextInteger(0, WINDS - 1) * (360 / WINDS) else nil)
	if now and row.Lightning then
		task.spawn(function()
			task.wait(rng:NextNumber(FIRST[1], FIRST[2]))
			while token == tok do
				strike(row, LEAD)
				local every = row.Lightning.Every
				task.wait(rng:NextNumber(every[1], every[2]))
			end
		end)
	end
end

-- The host's pick: `name` if the card offers it, CLEAR if it doesn't. False (and nothing changed)
-- when it isn't theirs to make, or a match is on or on its way out there.
function Weather.choose(player: Player, name: any): boolean
	local B = Game and Game.Brawl
	local host = if B and typeof(B.host) == "function" then B.host() else nil
	if gs:GetAttribute("CareerBrawl") == true or host ~= player then
		tell()
		return false
	end
	pick = known(name) or "Clear"
	tell()
	return true
end

-- The part's hooks ----------------------------------------------------------------------------------

function Weather.init(game_: any, _out: any?, _context: any?)
	Game = game_
	tell()
end

-- A job's start. Session has set GameState's CareerBrawl if it's the brawl.
function Weather.start(_out: any?)
	Weather.clear()
	if gs:GetAttribute("CareerBrawl") == true then
		set(pick)
	end
end

-- 7 AM, a session's end, a town about to be torn down (twice is fine): no weather.
function Weather.clear()
	if now ~= nil or gs:GetAttribute(W.Now) ~= nil then
		set(nil)
	end
end

function Weather.stop()
	Weather.clear()
end

function Weather.reset(_difficulty: any?)
	Weather.clear()
	pick = "Clear" -- (a new session: clear, as the count and the time start again)
	tell()
end

-- A "Drive" request with a `career` field (Career's onRequest): an arrow on the card.
function Weather.onRequest(player: Player, value: { [string]: any }): boolean
	if value.career == "BrawlWeather" then
		Weather.choose(player, value.weather)
		return true
	end
	return false
end

-- Studio ---------------------------------------------------------------------------------------------

-- `night career weather [cmd]` (Studio):
--   (nothing) | state     the switches, both picks, this match's time and weather, its wind, the
--                         last bolt told, whether the picks are yours to make
--   pick <weather>        the weather: as the host's arrow on the card would ask for it
--                         (Weather.choose), then the pick as it stands
--   force <time> <weather>  either or both, by name, in any order ("force night hurricane",
--                         "force fog"): in a running brawl, this match's time and weather at once
--                         (Brawl.forceTime and the weather's own), whoever asks; at base, the
--                         picks for the next start
--   strike [studs]        a bolt now, `studs` in front of you (200; a brawl with lightning in it)
--   wind <degrees>        this match's wind blows that way from here (0: toward +X, 90: toward +Z)
--   tune <path> <value>   one number or colour of Shared.BrawlWeather's tables, here and on every
--                         client, for this session ("tune Weathers.Fog.Air.Night.density 0.3",
--                         "tune Weathers.Rain.Clouds.Day 150,156,166"); the look follows at once
--   list                  every time and weather on the card, with what each has
function Weather.debug(d: { [string]: any })
	if not RunService:IsStudio() then
		return
	end
	local function state(player: Player): { [string]: any }
		return {
			Switch = W.On,
			WindPush = W.Push,
			Pick = pick,
			TimePick = gs:GetAttribute("BrawlTime"),
			Brawl = gs:GetAttribute("CareerBrawl") == true,
			Time = if gs:GetAttribute("CareerBrawl") ~= true
				then "no brawl on"
				elseif gs:GetAttribute("BrawlDay") == true then gs:GetAttribute("BrawlTime")
				else "Night",
			Weather = now or (if gs:GetAttribute("CareerBrawl") == true then "Clear" else "no brawl on"),
			Wind = gs:GetAttribute(W.Wind),
			Strike = gs:GetAttribute(W.Strike),
			Clock = string.format("%.3f", workspace:GetServerTimeNow()),
			Yours = gs:GetAttribute("BrawlHost") == player.UserId, -- (the picks are the host's)
			Tune = gs:GetAttribute(W.Tune),
		}
	end
	d.weather = function(player: Player, arg: any): any
		local words = string.split(tostring(arg or "state"), " ")
		local cmd = string.lower(words[1] or "")
		local B = Game and Game.Brawl
		if cmd == "state" or cmd == "" then
			return state(player)
		elseif cmd == "pick" then
			local took = Weather.choose(player, words[2])
			return string.format("weather %s · %s", pick, if took then "taken" else "refused")
		elseif cmd == "force" then
			local time: string?, kind: string? = nil, nil
			for i = 2, #words do
				kind = known(words[i]) or kind
				for _, name in W.Hours do
					if string.lower(name) == string.lower(words[i]) then
						time = name
					end
				end
			end
			if not time and not kind then
				return "force: name a time ("
					.. table.concat(W.Hours, ", ")
					.. ") or a weather ("
					.. table.concat(W.Kinds, ", ")
					.. ")"
			end
			local brawling = gs:GetAttribute("CareerBrawl") == true
			if kind then
				pick = kind
				tell()
			end
			-- (The time after the weather's pick, and again for a weather alone: the lamps go by both.)
			if B and typeof(B.forceTime) == "function" and (time or brawling) then
				B.forceTime(
					time or (if gs:GetAttribute("BrawlDay") == true then gs:GetAttribute("BrawlTime") else "Night")
				)
			end
			if kind and brawling then
				set(kind)
			end
			return state(player)
		elseif cmd == "strike" then
			local row = if now then W.Weathers[now] else nil
			local c = player.Character
			local root = c and c:FindFirstChild("HumanoidRootPart")
			if not row or not row.Lightning or not root or not root:IsA("BasePart") then
				return "strike: no lightning in this weather (" .. tostring(now) .. ")"
			end
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
			strike(row, LEAD, root.Position + look * (tonumber(words[2]) or 200))
			return gs:GetAttribute(W.Strike)
		elseif cmd == "wind" then
			local deg = tonumber(words[2])
			if not now or not deg then
				return "wind: needs a weather on and degrees"
			end
			gs:SetAttribute(W.Wind, deg % 360)
			return state(player)
		elseif cmd == "tune" then
			local path, value = words[2], words[3]
			if not path or not value then
				return "tune <path> <value>"
			end
			local v, why = W.tune(path, value)
			if v == nil then
				return "tune: " .. tostring(why)
			end
			-- (Every client's own copy of the tables follows: client Career/BrawlWeather.)
			gs:SetAttribute(W.Tune, (gs:GetAttribute(W.Tune) or "") .. path .. "=" .. value .. ";")
			return string.format("%s = %s", path, tostring(v))
		elseif cmd == "list" then
			local out: { [string]: any } = {}
			for _, name in W.Hours do
				local hour = W.Times[name]
				out[name] = string.format(
					"a time · sun %s · lamps %s",
					tostring(hour.Sun),
					if W.lampsOut(name, nil) then "out, but lit under a storm" else "lit"
				)
			end
			for _, name in W.Kinds do
				local row = W.Weathers[name]
				out[name] = string.format(
					"a weather · sight %s · rain %s · wind %s · lightning %s",
					tostring(row.Sight or "clear"),
					if row.Rain then string.format("%.2f at %d degrees", row.Rain.Rate, row.Rain.Slant) else "none",
					if row.Wind then string.format("%.1f, pushes %d", row.Wind.Volume, row.Wind.Push) else "none",
					if row.Lightning
						then string.format("every %d to %d s", row.Lightning.Every[1], row.Lightning.Every[2])
						else "none"
				)
			end
			return out
		end
		return "weather state|pick <weather>|force <time> <weather>|strike [studs]|wind <degrees>|tune <path> <value>|list"
	end
end

return Weather
