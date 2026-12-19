-- ModuleScript → Server.Nights.Career.Scanner
-- The police scanner (2026-12-18, the owner: "there should be more ways to get defenses over the
-- cops"). Shared.CareerDefenses' SCANNER: a perk bought at the base computer (Shared.Nights.
-- Career's UPGRADES "Scanner"; a player's level is the attribute "CareerScanner"). While anyone
-- on the job has it, every police car that is out is on the whole crew's minimap and big map
-- (client Career/Map).
-- A far car isn't on a player's machine at all (the place streams), so the client can't find
-- them itself: this writes where they are, BEAT times a second, to the game state's attribute
-- "CareerPoliceCars": JSON, a flat list of four numbers a car, [x, z, heading in degrees, 1 with
-- its lights on (on a call) or 0]. No attribute: no car out, nobody has the perk, or no job on.
-- The cars are the models tagged "CareerPoliceCar" (Career/Police's tag, every kind of police car).
--
-- SCANNER = false: nothing is written.
--
--   Scanner.init(Game, out) · Scanner.clear() / stop()
--   Scanner.debug(d)                 night career scanner

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Defenses = require(ReplicatedStorage.Shared.CareerDefenses)
local Net = require(ReplicatedStorage.Shared.Net)

local Scanner = {}

Scanner.ON = Defenses.SCANNER

local ATTR = "CareerPoliceCars"
local PERK = "Career" .. Defenses.Scanner.Perk
local TAG = "CareerPoliceCar"
local BEAT = 0.2 -- seconds between two writes

local gs = Net.gameState()
local inited = false
local shown = 0

local function owned(): boolean
	for _, p in Players:GetPlayers() do
		local level = p:GetAttribute(PERK)
		if typeof(level) == "number" and level >= 1 then
			return true
		end
	end
	return false
end

local function write()
	local list: { number } = {}
	if gs:GetAttribute("CareerPhase") == "Heist" and not gs:GetAttribute("CareerBrawl") and owned() then
		for _, car in CollectionService:GetTagged(TAG) do
			if car:IsA("Model") and car:IsDescendantOf(workspace) then
				local cf = car:GetPivot()
				local look = cf.LookVector
				table.insert(list, math.floor(cf.Position.X + 0.5))
				table.insert(list, math.floor(cf.Position.Z + 0.5))
				table.insert(list, math.floor(math.deg(math.atan2(look.Z, look.X)) + 0.5))
				table.insert(list, if car:GetAttribute("Lights") == true then 1 else 0)
			end
		end
	end
	shown = #list / 4
	local text = if #list > 0 then HttpService:JSONEncode(list) else nil
	if gs:GetAttribute(ATTR) ~= text then
		gs:SetAttribute(ATTR, text)
	end
end

function Scanner.clear()
	shown = 0
	gs:SetAttribute(ATTR, nil)
end

function Scanner.stop()
	Scanner.clear()
end

function Scanner.debug(d: { [string]: any })
	d.scanner = function(): string
		if not Scanner.ON then
			return "the police scanner is off (Shared.CareerDefenses' SCANNER)"
		end
		return string.format(
			"%s · %d police cars on the map",
			if owned() then "someone here has the scanner" else "nobody here has the scanner",
			shown
		)
	end
end

function Scanner.init(_game: any, _out: any?, _ctx: any?)
	if inited or not Scanner.ON then
		return
	end
	inited = true
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < BEAT then
			return
		end
		acc = 0
		local ok, err = pcall(write)
		if not ok then
			warn("[Scanner]", err)
		end
	end)
end

return Scanner
