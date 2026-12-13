-- ModuleScript → Server.Nights.Night3 (folder-module)
-- Night 3, Blackwick Isle. You wake as the offering in the cult's ritual basement under an
-- island temple; the thing the Choir called up (the teacher) wakes with you. Keep to the
-- candlelight, open the seal, climb into the temple, pry the planks off its doors, cross the
-- stormy island for fuel and get the boat at the dock going.
--
--   Kit        shared builders (parts, candles, bones, robes, hiding spots)
--   Hides      more hiding places: alcoves, sarcophagi, robe presses, reeds, boats, hollow trees
--   Wards      candle circles / braziers / salt rings: safe light the demon can't enter
--   Crypt      the basement: ritual chamber, catacombs, stair up
--   Temple     the temple above: hall, side rooms, sanctum, planked main doors, forecourt
--   Island     terrain, sea, jungle, landmarks, dock and boat
--   Rig/Demon  the monster's body and its brain (profile hooks for Server.Monster)
--   Husks      the Choir's husks: small crawling things you CAN fight (Game.Minions)
--   Cultists   the living Choir in their gold masks: kneeling at prayer or walking their rooms,
--              seven bat hits (Game.Minions, EnemyRig "Cultist")
--   Rats       a few temple rats at the refectory's supper (one hit)
--   Clutter    pots, candle stands, stools, bowls, buckets you can knock over (Map/Props LOOSE)
--   Tactics    what a cultist, seeker or husk does on spotting you: straight in, round to your
--              back, or off into the dark (a bullet may send one off too)
--   Attention  out on the island, the Choir searching for its offering: a light/noise meter per
--              survivor sends a seeker to where you last gave yourself away (Cultists' seekers)
--   Caches     the Choir's offerings (visitors' belongings) with boxes of rounds at a few of them
--   Coop       held two-person mechanisms (winch, door bar, primer) and handing items over
--   Loot       everything you can search or read (Game.Search), keys and locks, the loot dealt
--              out at random every round, the rockfall that closes a different passage each time
--   Objectives stages, pickups, prompts, items, events, cutscenes, the escape
--   Hazards    bone chimes, loose vault stones, rotten boards, wet stone, the sea, blackthorn

local Wards = require(script.Wards)
local Crypt = require(script.Crypt)
local Temple = require(script.Temple)
local Island = require(script.Island)
local Demon = require(script.Demon)
local Husks = require(script.Husks)
local Cultists = require(script.Cultists)
local Rats = require(script.Rats)
local Loot = require(script.Loot)
local Objectives = require(script.Objectives)
local Hides = require(script.Hides)
local Hazards = require(script.Hazards)
local Captives = require(script.Captives)
local Attention = require(script.Attention)
local Caches = require(script.Caches)
local Tactics = require(script.Tactics)
local Clutter = require(script.Clutter)

local Night = {}

local map: { [string]: any } = {}
local gameRef: any = nil

function Night.build(game_, root: Folder)
	gameRef = game_
	local out = { Lockers = {}, Nodes = {}, Root = root, Containers = {}, Notes = {} }
	Wards.init(game_, root)
	local t0 = os.clock()
	Island.build(root, out)
	local t1 = os.clock()
	Crypt.build(root, out)
	Temple.build(root, out)
	Loot.build(root, out)
	local loose = Clutter.build(root)
	Hazards.build(root, out, Hides.env())
	Caches.build(game_, root, out)
	Captives.build(game_, root)
	print(string.format("[Night3] island %.2fs, buildings %.2fs", t1 - t0, os.clock() - t1))
	print(string.format("[Night3] %d hiding places, %d searchables, %d loose", #out.Lockers, #out.Containers, loose))
	for _, why in Hides.skipped do
		warn("[Night3] hide skipped: " .. why)
	end
	game_.Survivors.registerLockers(out.Lockers)
	Demon.init(game_)
	Demon.setNodes(out.Nodes)
	Husks.define(game_)
	Cultists.define(game_)
	Rats.define(game_)
	-- The first cage wrenched open brings one of the Choir down to look.
	Captives.onRelease = function(pos: Vector3, player: Player)
		Cultists.cage(pos, player)
	end
	Objectives.init(game_, out)
	Hazards.init(game_)
	Attention.build(game_, Night.debug, Objectives.stageName, out.Nodes.Island or {})
	Night.debug.rounds = Caches.debug
	map = out
end

-- Everyone starts bound to a post around the pit.
function Night.spawns(): { CFrame }
	local list = {}
	for _, post in map.Posts do
		table.insert(list, post.Stand)
	end
	return list
end

-- Getting back up after being caught: inside a candle circle where the night has got to (the
-- basement, the temple, the island; near the dock once the boat's running), never the posts.
function Night.respawns(): { CFrame }
	return Objectives.respawns()
end

function Night.onPlayerRespawned(player: Player)
	Hazards.onPlayerRespawned(player)
	Objectives.onPlayerRespawned(player)
end

function Night.monster()
	return Demon.profile(map.PitCenter)
end

function Night.reset(difficulty)
	Tactics.reset()
	Demon.reset(difficulty)
	Wards.reset()
	Objectives.reset(difficulty)
	Hazards.reset(difficulty, Random.new())
	Captives.reset()
	Caches.reset()
	Attention.reset()
end

function Night.start()
	Objectives.start()
	Hazards.start()
end

function Night.stop()
	Attention.stop()
	Caches.stop()
	Captives.stop()
	Hazards.stop()
	Objectives.stop()
	Demon.stop()
	Wards.stop()
end

function Night.onPlayerDied(player: Player, position: Vector3?)
	Hazards.onPlayerDied(player)
	Objectives.onPlayerDied(player, position)
end

Night.debug = Objectives.debug
-- What's out this round (Studio: GigglesDebug "hazards").
Night.debug.hazards = function()
	return table.concat(Hazards.describe(), " · ")
end
Night.debug.hazardsAll = function()
	Hazards.armAll()
	return "every hazard out"
end

-- The cultist, seeker or husk nearest `player` within `range`.
local FIGHTERS = { Cultist = true, ChoirSeeker = true, Husk = true }
local function nearestFighter(player: Player, range: number): Model?
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	local folder = workspace:FindFirstChild("Minions")
	if not r or not folder then
		return nil
	end
	local best, bestDist = nil, range
	for _, m in folder:GetChildren() do
		local mr = m:IsA("Model") and m.PrimaryPart
		if mr and FIGHTERS[m:GetAttribute("Minion")] and m:GetAttribute("MinionState") ~= "Dead" then
			local dist = (mr.Position - r.Position).Magnitude
			if dist < bestDist then
				best, bestDist = m, dist
			end
		end
	end
	return best
end
-- "night tactic charge | flank | flee | auto": what every cultist, seeker and husk does on
-- spotting someone from now on (auto: the roll). No arg: what's set, and what the nearest is doing.
Night.debug.tactic = function(player: Player, arg: any)
	local set = if arg ~= nil then Tactics.force(arg) else nil
	local m = nearestFighter(player, 200)
	return {
		tactic = set or "(unchanged)",
		nearest = m and string.format(
			"%s %s %s",
			tostring(m:GetAttribute("Minion")),
			tostring(m:GetAttribute("MinionState")),
			tostring(Tactics.describe(m))
		),
	}
end
-- "night shoot [n]": up to n pistol rounds from you into the nearest cultist / seeker / husk within
-- 80, as real hits (the damage, the chance it backs off), stopping once it bolts or dies.
Night.debug.shoot = function(player: Player, n: any)
	local m = nearestFighter(player, 80)
	local c = player.Character
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not m or not r then
		return "nothing within 80"
	end
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local hits = 0
	for _ = 1, math.clamp(tonumber(n) or 1, 1, 12) do
		hits += 1
		local opts = { source = "Gun", gun = "Pistol" }
		if gameRef.Minions.damage(m, r.Position, Config.Guns.Pistol.Damage, player, opts) then
			return { hits = hits, result = "dead" }
		elseif Tactics.describe(m) == "flee" then
			return { hits = hits, result = "backed off" }
		end
	end
	return { hits = hits, result = tostring(Tactics.describe(m)) }
end

return Night
