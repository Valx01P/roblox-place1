-- ModuleScript → Server.Nights.Career.Lasers
-- The police's laser guns, for Career/CopTiers (its helper, as Tesla, Prism and Launchers are: not
-- one of Career/init's parts). 2026-12-14, the owner: "also for cops level 5, instead of a mini gun
-- cop, they might have a laser mini gun, which does more damage and also can set you on fire very
-- briefly, cops level 4 might just have a regular laser auto rifle, but not a minigun laser".
--
-- The laser minigun (LASER_MINIGUN): tier 5's.
--   Who   LASER_MINIGUN_CHANCE of a tier 5 unit: its minigun officer carries this in the minigun's
--         place. Nobody below tier 5 ever does.
--   It's the minigun in everything that decides whether it lands: its row is the minigun's own
--         (the same wind-up, heard first; the same burst; the same share of the patrolman's chance
--         a round), fired as bolts of light. "accuracy however doesnt improve among cops".
--   A bolt that lands is a round, as the minigun's is (Wounds.shot: a plate or a car stops it, the
--         nitrogen shrugs it, the first one through wounds you, the next puts you down). The laser
--         adds its own to the one that wounds, and to no other (a plate that stops the round stops
--         the light; down, your health's held at 1 and nothing more is taken):
--           LASER_MINIGUN_SEAR of your max health more, there and then ("does more damage": the
--           minigun's round leaves you wounded at 0.35 of your health, this one at 0.30);
--           LASER_BURN_CHANCE of the time you're alight LASER_BURN_TIME seconds ("can set you on
--           fire very briefly"), at the game's own fire's rate (Flame.PlayerBurn hp a second),
--           small flames on you for that long. Lit again while alight, it runs from then: it
--           never burns twice as hard. It's out the moment you're down, dead or in a seat.
-- LASER_MINIGUN = false: no unit ever has one (every minigun officer carries the minigun).
--
-- The laser auto rifle (LASER_RIFLE): tier 4's, and only tier 4's ("cops level 4 might just have a
-- regular laser auto rifle, but not a minigun laser").
--   Who   LASER_RIFLE_CHANCE of an elite unit: its rifleman (the one with the automatic rifle and
--         the grenades) carries this in that rifle's place, and throws his grenades as before.
--   It's that rifle in everything that decides whether it lands: its row is the automatic rifle's
--         own (the same bursts of three, the same share of the patrolman's chance a round).
--   A bolt that wounds takes LASER_RIFLE_SEAR of your max health more (the rifle's round leaves
--         you at 0.35 of your health, this one at 0.32). It never sets anyone alight.
-- LASER_RIFLE = false: no unit ever has one (every such officer carries the automatic rifle).
--
-- Their light is red (LASER_RED). 2026-12-14, the owner: "i was thinking the laser rifle lasers would
-- be red, for level 4 cops,like the beams, and for the laser mini gun for the level 5 cops it would
-- also be red". The guns' lit parts (Lasers.tint, as CopTiers arms an officer) and the bolts the
-- clients draw (workspace's PoliceLaserColor: client Career/Cops reads it) are LASER_COLOR.
-- LASER_RED = false: both are the amber they first were (Armed's HEAT, client Cops' own colour).
--
--   Lasers.rows(GUNS)                 its guns' rows, added to CopTiers' GUNS
--   Lasers.swap(gun, tier) -> gun     what a seat's officer carries in that gun's place (CopTiers.crew)
--   Lasers.landed(o, p, result)       a round of his got to `p` (Cops' fire: Wounds.shot's answer)
--   Lasers.tint(model)                an officer's laser gun, just put on him: its lit parts the laser's colour
--   Lasers.bind(kit) · Lasers.clear()
--   Lasers.debug(d)                   career laser [on | off | chance | hit | burn], and the rifle's:
--                                     career laser [rifleon | rifleoff | riflechance | riflehit]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Perks = require(ReplicatedStorage.Shared.CareerPerks) -- (the endgame perks: what Armor leaves of this)
local Dodge = require(script.Parent.Parent.Parent.Dodge) -- (the dodge roll: being alight takes nothing while they roll)

local Lasers = {}

-- Tunables ---------------------------------------------------------------------------------------------

local LASER_MINIGUN = true -- false: no unit's minigun officer ever carries the laser one
local LASER_MINIGUN_CHANCE = 0.5 -- of a tier 5 unit's minigun being the laser one
local LASER_MINIGUN_SEAR = 0.05 -- of a player's max health more, off the bolt that wounds them
local LASER_BURN_CHANCE = 0.35 -- of that bolt setting them alight
local LASER_BURN_TIME = 1.5 -- seconds alight (the game's fire's rate: 10 hp a second, 15 hp in all)

local LASER_RIFLE = true -- false: no elite unit's rifleman ever carries the laser rifle
local LASER_RIFLE_CHANCE = 0.5 -- of a tier 4 unit's automatic rifle being the laser one
local LASER_RIFLE_SEAR = 0.03 -- of a player's max health more, off the bolt that wounds them (no burn)

local LASER_RED = true -- false: the laser guns' lit parts and bolts are amber, as they first were
local LASER_COLOR = Color3.fromRGB(255, 36, 30) -- the red of both guns' beams, lenses and cells

-- State ----------------------------------------------------------------------------------------------

local T: any = nil -- CopTiers' kit (bind)
local rng = Random.new()
local force: { [string]: boolean } = {} -- (career laser on | off: every unit to come has one, or none)
-- (What each one's bolt adds: its row's `laser`, and what the debug hook lands on you.)
local MINIGUN = {
	what = "laser minigun",
	sear = LASER_MINIGUN_SEAR,
	burn = LASER_BURN_CHANCE,
	time = LASER_BURN_TIME,
}
local RIFLE = { what = "laser rifle", sear = LASER_RIFLE_SEAR }
-- Who's alight: till when, and up to when it's been taken off them (os.clock). `burn` runs while
-- anyone is, and not otherwise.
local alight: { [Player]: { till: number, at: number } } = {}
local burning = false
local last: string? = nil -- (career laser: what the last bolt through did)

-- Helpers ----------------------------------------------------------------------------------------------

local function has(what: string, chance: number): boolean
	if force[what] ~= nil then
		return force[what]
	end
	return rng:NextNumber() < chance
end

local function humanoidOf(p: Player): Humanoid?
	return p.Character and p.Character:FindFirstChildOfClass("Humanoid")
end

-- Four times a second while anyone's alight: the game's own fire's rate off each of them.
local function burn()
	if burning then
		return
	end
	burning = true
	task.spawn(function()
		local Flame = T.K.flame()
		local rate = (Flame and Flame.PlayerBurn) or 10
		while next(alight) ~= nil do
			task.wait(0.25)
			local now = os.clock()
			for p, a in alight do
				local h = humanoidOf(p)
				if
					not h
					or h.Health <= 0
					or h.SeatPart
					or p:GetAttribute("CareerDowned")
					or p:GetAttribute("Status") ~= "Alive"
				then
					alight[p] = nil
					continue
				end
				-- (Its own seconds and no more: the last tick takes only what's left of them.)
				-- (Shared.CareerPerks' Armor: its share off the burn.)
				local amount = Perks.taken(p, rate * math.max(math.min(now, a.till) - a.at, 0))
				a.at = now
				-- (Mid dodge roll, server/Dodge: these seconds of it take nothing.)
				if not Dodge.refuse(p, "Fire", true) then
					if amount >= h.Health then
						p:SetAttribute("DeathCause", "Burned")
					end
					h:TakeDamage(amount)
					T.used("laser burns: hp taken", amount)
				end
				if now >= a.till then
					alight[p] = nil
				end
			end
		end
		burning = false
	end)
end

-- `p` is alight for `seconds` from now (longer, if they already were for longer).
local function light(p: Player, seconds: number)
	local now = os.clock()
	local a = alight[p]
	if a then
		a.till = math.max(a.till, now + seconds)
	else
		alight[p] = { till = now + seconds, at = now }
	end
	T.used("laser burns")
	Net.Event:FireAllClients("CareerEnergy", "alight", p.Character, seconds)
	burn()
end

-- Rows and seats -----------------------------------------------------------------------------------------

function Lasers.rows(GUNS: { [string]: any })
	-- (The minigun's own row: whatever it's tuned to, this is too.)
	local m = table.clone(GUNS.Minigun)
	m.gun, m.sound = "LaserMinigun", "LaserMinigun"
	m.laser = MINIGUN
	GUNS.LaserMinigun = m
	-- (The elite rifleman's own row, his grenades with it.)
	local r = table.clone(GUNS.Grenadier)
	r.gun, r.sound = "LaserRifle", "LaserRifle"
	r.laser = RIFLE
	GUNS.LaserRifle = r
end

function Lasers.swap(gun: string, tier: number): string
	if gun == "Minigun" and tier >= 5 and LASER_MINIGUN and has("minigun", LASER_MINIGUN_CHANCE) then
		return "LaserMinigun"
	elseif gun == "Grenadier" and tier == 4 and LASER_RIFLE and has("rifle", LASER_RIFLE_CHANCE) then
		return "LaserRifle"
	end
	return gun
end

-- A bolt through ---------------------------------------------------------------------------------------

-- What a laser's bolt adds once the round it is has done its own (`result`: Wounds.shot's answer).
local function through(p: Player, L: any, result: string)
	T.used(L.what .. " bolts: " .. result)
	last = L.what .. ": " .. result
	if result ~= "Wounded" then
		return
	end
	local h = humanoidOf(p)
	if not h or h.Health <= 0 then
		return
	end
	local amount = Perks.takenOfMax(p, h.MaxHealth * L.sear) -- (Shared.CareerPerks: Armor's share off it)
	if amount >= h.Health then
		p:SetAttribute("DeathCause", "Shot by the police")
	end
	h:TakeDamage(amount)
	T.used(L.what .. " sears")
	T.used(L.what .. " sears: % of max health taken", L.sear * 100)
	last ..= string.format(", seared %.0f%% of max health", L.sear * 100)
	if L.burn and h.Health > 0 and rng:NextNumber() < L.burn then
		light(p, L.time)
		last ..= string.format(", alight %.1f s", L.time)
	end
end

function Lasers.landed(o: any, p: Player, result: any)
	local L = o.spec and o.spec.g and o.spec.g.laser
	if L and type(result) == "string" then
		through(p, L, result)
	end
end

-- An officer's laser gun, as Armed built it (amber): its lit parts and its light the laser's red.
function Lasers.tint(model: Model)
	local gun = LASER_RED and model:FindFirstChild("Gun")
	if not gun then
		return
	end
	for _, d in gun:GetDescendants() do
		if (d:IsA("BasePart") and d.Material == Enum.Material.Neon) or d:IsA("PointLight") then
			(d :: any).Color = LASER_COLOR
		end
	end
end

function Lasers.bind(kit: any)
	T = kit
	-- (What the clients draw a laser gun's bolt in: client Career/Cops. Nothing set: its own amber.)
	workspace:SetAttribute("PoliceLaserColor", if LASER_RED then LASER_COLOR else nil)
end

function Lasers.clear()
	table.clear(force)
	table.clear(alight)
	last = nil
end

-- Debug ------------------------------------------------------------------------------------------------
--   night career laser           who's out with a laser gun, and what's landed, seared and burnt tonight
--   night career laser on | off | chance   every tier 5 unit to come has the laser minigun / none / by chance
--   night career laser hit       a laser minigun's bolt lands on you now, as a round through (Wounds.shot)
--   night career laser burn      you're alight now, as its bolt would leave you
--   night career laser rifleon | rifleoff | riflechance | riflehit   the same, for tier 4's laser rifle
function Lasers.debug(d: { [string]: any })
	d.laser = function(player: Player, arg: any): string
		local K = T.K
		local a = string.lower(tostring(arg or ""))
		-- (One word after the command: "rifle" in front of it means the laser rifle's.)
		local which, L, chance, unit = "minigun", MINIGUN, LASER_MINIGUN_CHANCE, "tier 5"
		if string.sub(a, 1, 5) == "rifle" and #a > 5 then
			which, L, chance, unit = "rifle", RIFLE, LASER_RIFLE_CHANCE, "tier 4"
			a = string.sub(a, 6)
		end
		if a == "on" or a == "off" then
			force[which] = a == "on"
			return string.format(
				"every %s unit to come has %s",
				unit,
				if a == "on" then "the " .. L.what else "the ordinary one"
			)
		elseif a == "chance" then
			force[which] = nil
			return string.format("a %s unit to come has the %s %d times in a hundred", unit, L.what, chance * 100)
		elseif a == "burn" then
			light(player, LASER_BURN_TIME)
			return string.format("alight %.1f s", LASER_BURN_TIME)
		elseif a == "hit" then
			local W = K.sibling("Wounds")
			local r = K.rootOf(player)
			local h = humanoidOf(player)
			if not (W and r and h) then
				return "no Wounds, or no character"
			end
			local was = h.Health
			local result = W.shot(player, r.Position + r.CFrame.LookVector * 20, "Shot by the police")
			local after = h.Health
			through(player, L, result)
			return string.format(
				"%s · health %.0f → %.0f by the round → %.0f with the laser's (max %.0f)",
				last or "?",
				was,
				after,
				h.Health,
				h.MaxHealth
			)
		end
		local rows = {}
		for _, o in K.officers do
			if o.spec and o.spec.g and o.spec.g.laser and K.canTask(o) then
				table.insert(rows, string.format("#%d %s hp%g %s", o.unit.id, o.spec.weapon, o.hp, o.state))
			end
		end
		local counts = T.counts()
		local tally = {}
		for k, v in counts do
			if string.find(k, "laser", 1, true) then
				table.insert(tally, string.format("%s %.4g", k, v))
			end
		end
		table.sort(tally)
		local lit = 0
		for _ in alight do
			lit += 1
		end
		return (if #rows > 0 then table.concat(rows, ", ") else "nobody out with a laser gun")
			.. " · "
			.. (if #tally > 0 then table.concat(tally, ", ") else "nothing landed")
			.. string.format(" · alight now: %d", lit)
			.. (if last then " · the last: " .. last else "")
			.. (if force.minigun ~= nil
				then " · every tier 5 unit to come: " .. (if force.minigun then "laser" else "minigun")
				else "")
			.. (if force.rifle ~= nil
				then " · every tier 4 unit to come: " .. (if force.rifle then "laser rifle" else "rifle")
				else "")
			.. (if LASER_MINIGUN then "" else " · LASER_MINIGUN is off")
			.. (if LASER_RIFLE then "" else " · LASER_RIFLE is off")
	end
end

-- (Players who leave: nothing of theirs is kept.)
Players.PlayerRemoving:Connect(function(p)
	alight[p] = nil
end)

return Lasers
