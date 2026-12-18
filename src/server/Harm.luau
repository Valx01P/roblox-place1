-- ModuleScript → Server.Harm
-- Who a player's own doing can reach: the one gate asked by every line that lets a player's
-- weapon, tool, blast or vehicle hurt, knock flat or throw another player. The lines are theirs
-- (server/Items' bat and punch, server/Gun's round on a friend, Career/Tools' axe, Career/
-- Grenades' blast and so every grenade, rocket, bomb, strike, pump, car and helicopter that goes
-- up, Career/Arsenal's plasma burst, Career/Scooter and Career/Packs ridden or flown into
-- someone, Vehicles/FreeCar's car into someone on foot and its riders when a weapon blows it);
-- the answer is here.
--   • On a job, at base camp and in the lobby (NO_FRIENDLY_FIRE): nothing of one player's lands
--     on another. What's theirs lands on themself as it always did: your own grenade at your
--     feet, the crash you rode into, the car you were driving when it went up.
--   • But the bat, at base camp (BASE_BATS): a crew mate's bat lays you flat there, as it used
--     to. Nothing else of theirs does, and nowhere else.
--   • Whose a blast is: whoever the game already names for it (`by`: who threw it, who shot the
--     pump or the car, who was driving the car or flying the helicopter that went up). With
--     nobody named (the police's own, a runaway with no driver) nothing here applies.
--   • Only players. A resident, a guard, an officer, a creature: nothing about them is asked
--     here, and what they do to a player isn't either.
--   • A town brawl (Career/Brawl, the player attribute Shared.Brawl.Attr): rivals hurt each other
--     by the brawl's own table, and nothing of this module stands in the way of that. What's
--     your own there does nothing to you (BRAWL_SPARES_OWN; Career/Brawl.hurt asks): your
--     grenade, rocket, bomb or strike going off beside you, a pump or a car you blew. A fall
--     and a crash are nobody's attack, and take what they took.
--   Harm.spares(by, victim, how?) -> boolean   true: `by`'s doing is nothing to `victim`, do
--                                              nothing to them. `how` "ram": a vehicle (RAMS_TOO);
--                                              "bat": the bat's blow (BASE_BATS).
--   Harm.fighting(p) -> boolean                is `p` a fighter in a town brawl right now
--   Harm.debug(d)                              night career harm [state | mate on | mate off]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CareerShared = require(ReplicatedStorage.Shared.Nights.Career)

local Harm = {}

-- 2026-12-16, the owner: "in regular mode, turn off friendly fire, we shouldnt have that,
-- especially since both players start with bats". Outside a town brawl one player's bat, punch,
-- axe, round, blast, plasma burst, scooter, pack or car does nothing to another: no health off,
-- nobody knocked flat, nobody thrown. A swing or a round still stops on them; it lands on
-- nothing. `false`: friendly fire exactly as it was: a bat, three punches, the axe or a round
-- lays a friend flat, a mate's blast takes their health and throws them, a mate's car, scooter
-- or pack knocks them down.
local NO_FRIENDLY_FIRE = true
-- The lobby is covered by it too (the bat everyone starts with is in their hands there, among
-- strangers). `false`: in the lobby alone a bat or three punches still lay another player flat,
-- as they did.
local LOBBY_TOO = true
-- So is being run into: a mate's car at speed puts you at its side (what it always did to
-- someone it couldn't knock down) instead of laying you flat, and a mate's scooter or pack
-- into you throws them alone. `false`: vehicles alone knock a crew mate flat, as they did.
local RAMS_TOO = true
-- 2026-12-16, the owner: "also in brawl mode your attacks shouldnt kill you". In a town brawl
-- nothing of a fighter's own comes off their own health: their blast beside them (a grenade, a
-- plasma grenade and its charges, a rocket, a plasma bomb and its bomblets, the orbital strike,
-- a pump or a car they set off) costs them nothing and never fells them. Rivals take it as they
-- did. `false`: your own blast catches you in a brawl exactly as it did, by Shared.Brawl.Blast's
-- table, and at none you fall (a death for you, nobody's kill).
local BRAWL_SPARES_OWN = true
-- 2026-12-18, the owner: "in base camp they can smack each other like they used to with their
-- bats to knock each other out, only in the heists and brawl mode cant they do that". At base
-- camp (Career's phase "Base": not the lobby, not a job, not a town brawl) a crew mate's bat
-- lays you flat for Config.BatRagdollTime, as it did before NO_FRIENDLY_FIRE; it takes no health
-- (a bat on a friend never did). Only the bat: a punch, a round, the axe, a blast and a vehicle
-- are still nothing to a mate there. `false`: the bat does nothing to a mate at base camp
-- either, as it has since 2026-12-16.
local BASE_BATS = true

local B = CareerShared.Brawl -- (nil with Shared's PVP off: there's never a brawl)

-- (Studio's test hand, `night career harm mate on`: that player's own doing is asked about as
-- if a crew mate had done it. One player is all a test place has.)
local asMate: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function isPlayer(x: any): boolean
	return typeof(x) == "Instance" and x:IsA("Player")
end

local function fighting(p: Instance): boolean
	return B ~= nil and p:GetAttribute(B.Attr) == true
end

-- The rule itself. `own`: it's their own doing; `brawl`: either of them is a fighter in a town
-- brawl; `lobby`: the one it would land on is in the lobby.
local function decide(own: boolean, brawl: boolean, lobby: boolean, how: string?): boolean
	if brawl then
		return own and BRAWL_SPARES_OWN -- (a rival's is the brawl's own to count)
	end
	if own or not NO_FRIENDLY_FIRE then
		return false -- (your own, or friendly fire left on: as it always was)
	end
	if lobby and not LOBBY_TOO then
		return false
	end
	if how == "ram" and not RAMS_TOO then
		return false
	end
	return true
end

local function lobbyOf(p: Instance): boolean
	local status = p:GetAttribute("Status")
	return status == nil or status == "Lobby"
end

-- The crew is at base camp: Career's own word for where it is (server Career/Session).
local function atBase(): boolean
	local gs = ReplicatedStorage:FindFirstChild("GameState")
	return gs ~= nil and gs:GetAttribute("Mode") == "Career" and gs:GetAttribute("CareerPhase") == "Base"
end

-- BASE_BATS: a bat's blow between two of the crew standing at base camp lands.
local function batAtBase(how: string?, own: boolean, brawl: boolean, byLobby: boolean, lobby: boolean): boolean
	return BASE_BATS and how == "bat" and not own and not brawl and not byLobby and not lobby and atBase()
end

-- Is `p` a fighter in a town brawl right now? (Vehicles/FreeCar: a wreck's rider there is thrown
-- by the brawl's own switch, Shared.Vehicles.Wreck.NoKillBrawl.)
function Harm.fighting(p: any): boolean
	return isPlayer(p) and fighting(p)
end

function Harm.spares(by: any, victim: any, how: string?): boolean
	if not isPlayer(by) or not isPlayer(victim) then
		return false -- (nobody's doing, or not a player's, or not a player it would land on)
	end
	local own = by == victim and not asMate[by]
	local brawl = fighting(by) or fighting(victim)
	if batAtBase(how, own, brawl, lobbyOf(by), lobbyOf(victim)) then
		return false
	end
	return decide(own, brawl, lobbyOf(victim), how)
end

-- Studio --------------------------------------------------------------------------------------------

function Harm.debug(d: { [string]: any })
	d.harm = function(p: Player, arg: any): any
		local words = string.split(string.lower(tostring(arg or "state")), " ")
		if words[1] == "mate" then
			if not RunService:IsStudio() then
				return "harm mate: Studio only"
			end
			if words[2] == "on" then
				asMate[p] = true
			elseif words[2] == "off" then
				asMate[p] = nil
			end
		end
		local brawl, lobby = fighting(p), lobbyOf(p)
		return {
			NoFriendlyFire = NO_FRIENDLY_FIRE,
			LobbyToo = LOBBY_TOO,
			RamsToo = RAMS_TOO,
			BrawlSparesOwn = BRAWL_SPARES_OWN,
			BaseBats = BASE_BATS,
			AtBase = atBase(),
			Status = p:GetAttribute("Status"),
			InBrawl = brawl,
			-- (What the gate answers right now, where this player stands. "Spared": nothing lands.)
			MineOnMe = if Harm.spares(p, p) then "spared" else "lands",
			MatesOnMe = if decide(false, brawl, lobby, nil) then "spared" else "lands",
			MatesRamOnMe = if decide(false, brawl, lobby, "ram") then "spared" else "lands",
			MatesBatOnMe = if batAtBase("bat", false, brawl, lobby, lobby) or not decide(false, brawl, lobby, nil)
				then "lands"
				else "spared",
			TestHand = if asMate[p] then "on: my own counts as a mate's" else "off",
		}
	end
end

return Harm
