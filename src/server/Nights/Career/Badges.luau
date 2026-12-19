-- ModuleScript → Server.Nights.Career.Badges
-- Roblox badges for Career (2026-12-18, the owner: "maybe there can be an achievement for beating
-- all the cops in one night or winning some crazy amount from the casino ... assuming roblox has
-- achievements". It has: badges, made by the game's owner on the Creator Hub and given by the
-- server with BadgeService:AwardBadge).
--
-- A badge exists only once the owner has made it: IDS below holds each one's id, 0 until then.
-- With 0 nothing is called and nothing is said. To switch one on: Creator Hub → the experience →
-- Engagement → Badges → Create a Badge (a picture, a name, a description), then copy the Badge ID
-- from its page into IDS here.
--   CleanSweep   every police tier beaten in one night. Exactly: Career/CopTiers says tier 5 is
--                beaten (every officer of the response's tier 5 units dead and none on its way),
--                on a night in which at least one officer of each of tiers 1, 2, 3 and 4 has died
--                too (counted here from the night's start; a tier that started over in between
--                still counts). Given to everyone in the crew on that job at that moment, on
--                their feet or not. A tier held by a debug word with nobody of the lower tiers
--                dead doesn't count.
--   HighRoller   not given by anything yet: the casino's to call, Badges.award(player,
--                "HighRoller"), when it has a winnings count and the owner has said how much.
-- An award is tried once a player a session (a badge is kept by Roblox for good, and a second
-- call for one already owned does nothing there either), in its own thread, inside a pcall: a
-- failed call warns and is not tried again that session. In Studio nothing is called at all
-- (the debug word says what would have been).
--   Badges.award(player, key) -> boolean    false: no such key, no id yet, or already tried
--   Badges.officers(tier, n) · Badges.fiveBeaten() · Badges.night()   Career/CopTiers' three words
--   Badges.init(Game) · Badges.debug(d)     night career badges [dead <a,b,c,d,e> | five | clear]

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Badges = {}

-- Badge ids, by key. 0: not made yet, nothing is called.
Badges.IDS = {
	CleanSweep = 0,
	Lockdown = 0, -- (Career/Lockdown: the whole of a lockdown's roster dead)
	HighRoller = 0,
}

local TIERS = 5
local STUDIO = RunService:IsStudio()

local Game: any = nil
local tried: { [Player]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local dead: { number } = table.create(TIERS, 0) -- officers dead tonight, by tier
local sweeps = 0 -- times the whole of it was met tonight
local log: { string } = {} -- (the debug word's: what was given, or would have been)

local function note(text: string)
	table.insert(log, text)
	if #log > 12 then
		table.remove(log, 1)
	end
end

function Badges.award(player: Player, key: string): boolean
	local id = (Badges.IDS :: any)[key]
	if typeof(id) ~= "number" or not player or not player.Parent then
		return false
	end
	local mine = tried[player]
	if not mine then
		mine = {}
		tried[player] = mine
	end
	if mine[key] then
		return false
	end
	mine[key] = true
	if id <= 0 then
		note(string.format("%s for %s: no badge id yet, nothing called", key, player.Name))
		return false
	elseif STUDIO then
		note(string.format("%s for %s: would be awarded (Studio: nothing called)", key, player.Name))
		return true
	end
	local userId = player.UserId
	task.spawn(function()
		local ok, res = pcall(BadgeService.AwardBadge, BadgeService, userId, id)
		if not ok then
			warn("[Badges] " .. key .. " was not awarded:", res)
		end
	end)
	note(string.format("%s for %s: awarded", key, player.Name))
	return true
end

-- A night's start and its end (Career/CopTiers.clear): the count from nought.
function Badges.night()
	for i = 1, TIERS do
		dead[i] = 0
	end
	sweeps = 0
end

-- `n` officers of `tier` died (Career/CopTiers.fallen and .lost).
function Badges.officers(tier: number, n: number)
	local i = math.clamp(math.floor(tonumber(tier) or 1), 1, TIERS)
	dead[i] += math.max(0, math.floor(tonumber(n) or 0))
end

local function swept(): boolean
	for i = 1, TIERS - 1 do
		if dead[i] <= 0 then
			return false
		end
	end
	return true
end

-- Tier 5 is beaten (Career/CopTiers' respTick, as it counts it). CleanSweep, if every tier under
-- it lost someone tonight too. Returns how many players it went to.
function Badges.fiveBeaten(): number
	if not swept() then
		note("tier 5 beaten, but not every tier under it lost an officer tonight: no CleanSweep")
		return 0
	end
	sweeps += 1
	local n = 0
	for _, p in Players:GetPlayers() do
		local inMatch = Game ~= nil and Game.Survivors ~= nil and Game.Survivors.inMatch(p)
		if inMatch then
			Badges.award(p, "CleanSweep")
			n += 1
		end
	end
	return n
end

function Badges.init(game_: any)
	Game = game_
	Game.CareerBadges = Badges
end

-- Studio: `night career badges` (the ids, tonight's dead by tier, what was given) ·
-- `badges "dead 2,1,3,4,0"` (tonight's dead by tier set to that) · `badges five` (tier 5 beaten
-- now, as CopTiers would say it) · `badges clear` (the night's count and this session's tries).
function Badges.debug(d: { [string]: any })
	d.badges = function(_player: Player, arg: any): string
		local words = string.split(tostring(arg or ""), " ")
		local what = string.lower(words[1] or "")
		local said = ""
		if what == "dead" then
			local list = string.split(words[2] or "", ",")
			for i = 1, TIERS do
				dead[i] = math.max(0, math.floor(tonumber(list[i]) or 0))
			end
		elseif what == "five" then
			said = string.format("tier 5 beaten: CleanSweep went to %d · ", Badges.fiveBeaten())
		elseif what == "clear" then
			Badges.night()
			table.clear(tried)
			table.clear(log)
		end
		local ids = {}
		for key, id in Badges.IDS :: { [string]: number } do
			table.insert(ids, string.format("%s %s", key, if id > 0 then tostring(id) else "0 (not made)"))
		end
		table.sort(ids)
		return string.format(
			"%sids: %s · officers dead tonight by tier: %s · every tier under 5 has lost one: %s · sweeps tonight %d · %s",
			said,
			table.concat(ids, ", "),
			table.concat(dead, ","),
			tostring(swept()),
			sweeps,
			if #log > 0 then table.concat(log, " | ") else "nothing given yet"
		)
	end
end

return Badges
