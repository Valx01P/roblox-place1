-- Script → ServerScriptService.Server.Main
-- Boots every server system in order and routes client requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Server = script.Parent
local Map = require(Server.Map)

-- Everyone's body (before anyone spawns): CreatorStore.Characters.<Config.PlayerBody>.
require(Server.PlayerBody).install()

local Game = {}
Game.Map = Map.build()
Game.Noise = require(Server.Noise)
Game.Motion = require(Server.Motion)
Game.Data = require(Server.Data)
Game.Survivors = require(Server.Survivors)
Game.Items = require(Server.Items)
Game.Monster = require(Server.Monster)
Game.Struggle = require(Server.Struggle) -- caught: the last-chance escapes (Monster profiles with grabEscape)
Game.Trolls = require(Server.Trolls)
Game.Round = require(Server.Round)
Game.Minions = require(Server.Minions)
Game.Search = require(Server.Search)
Game.Nights = require(Server.Nights)
Game.Party = require(Server.Party)
Game.Tents = require(Server.Tents)
Game.Bystanders = require(Server.Bystanders) -- harmless locals to bonk (nights spawn them)
Game.Gun = require(Server.Gun) -- the shop's pistol and rifle (Config.Guns)
Game.FreeCar = require(Server.Vehicles.FreeCar) -- drivable cars (nights spawn them)
Game.Dodge = require(Server.Dodge) -- the dodge roll: who may, and the window nothing lands in (Config.DodgeRoll)

Game.Data.init()
Game.Survivors.init(Game)
Game.Items.init(Game)
Game.Monster.init(Game)
Game.Trolls.init(Game)
Game.Minions.init(Game)
Game.Search.init(Game)
Game.Bystanders.init(Game)
Game.Gun.init(Game)
Game.FreeCar.init(Game) -- (run-overs: Items / Bystanders / Minions / Monster)
Game.Dodge.init(Game)
Game.Nights.init(Game) -- builds the nights' maps (Server.Map built the lobby)
Game.Round.init(Game)
Game.Party.init(Game) -- teleports; a party (reserved) server starts its night once everyone's in
Game.Tents.init(Game) -- the lobby's party trucks (called tents in the code)

Net.Request.OnServerEvent:Connect(function(player, action, a, b, c)
	if typeof(action) ~= "string" then
		return
	end
	if action == "EndVote" or action == "GetUp" then
		Game.Round.onRequest(player, action, a)
	elseif action == "TentSet" or action == "TentStart" or action == "TentLeave" then
		Game.Tents.onRequest(player, action, a, b)
	elseif action == "Buy" then
		Game.Trolls.buy(player, a, if typeof(b) == "number" then b else nil)
	elseif action == "BuyGear" then
		Game.Gun.buy(player, a)
	elseif action == "BuyPerk" then
		Game.Gun.buyPerk(player, a) -- (Config.Perks: the gun light, the super flashlight)
	elseif action == "BuyAmmo" then
		Game.Gun.buyAmmo(player, a) -- (`a`: rounds in bulk, how many boxes: Shared.Economy's BULK_ROUNDS)
	elseif action == "GetCoins" then
		-- (the Robux offer on a refusal for lack of cash: `a`, `b`, `c` are the order that was
		-- refused, as its own request: server/Trolls.getCoins)
		Game.Trolls.getCoins(player, a, b, c)
	elseif action == "RobuxBuy" then
		-- (the store's Robux button, Config.RobuxBuy: `a`, `b` name the thing, kind and id; what it
		-- costs is the server's to say: server/Trolls.robuxBuy. `c`: rounds in bulk, how many boxes)
		Game.Trolls.robuxBuy(player, a, b, nil, c)
	elseif action == "GunLight" then
		Game.Gun.setLight(player, a) -- (UI/Hotbar's light key with a lit gun in hand: "Low" | "Full")
	elseif action == "Reload" then
		Game.Gun.reload(player) -- (client/Gun's R, or its click on an empty magazine)
	elseif action == "Equip" or action == "Use" then
		Game.Items.onRequest(player, action, a, b) -- ("Use": the camera's look, and its origin)
	elseif action == "Struggle" then
		Game.Struggle.onRequest(player, a, b)
	elseif action == "NightLoaded" then
		Game.Nights.onLoaded(player, a) -- (client/NightReady: this night's map has all arrived)
	elseif action == "Brightness" then
		Game.Data.setBrightness(player, a) -- (client/Brightness: their setting, saved with the coins)
	elseif action == "PoliceMusic" then
		Game.Data.setPoliceMusicOff(player, a == false) -- (client Career/Heat's switch: true on, false off)
	elseif action == "Dodge" then
		Game.Dodge.request(player) -- (client/Dodge: a second press of jump in the air)
	elseif action == "Drive" then
		-- Night-specific input (Career's requests all come this way): the night module handles it.
		local night = Game.Round.night()
		if night and night.onRequest then
			night.onRequest(player, action, a)
		end
	elseif action == "SkipCutscene" then
		-- Skip on a night's opening (client/Cutscene): everyone in it has to.
		Game.Nights.skipCutscene(player, a)
	else
		Game.Survivors.onRequest(player, action, a)
	end
end)

local function onPlayerAdded(player: Player)
	Game.Data.load(player)
	Game.Survivors.onPlayerAdded(player)
	Game.Round.onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayerAdded, p)
end

-- Studio-only test hook (playtest automation): ServerStorage.GigglesDebug:Invoke(cmd, ...)
if RunService:IsStudio() then
	local hook = Instance.new("BindableFunction")
	hook.Name = "GigglesDebug"
	hook.OnInvoke = function(cmd: string, a: any, b: any, c: any): any
		local player = Players:GetPlayers()[1]
		local character = player and player.Character
		if cmd == "tp" and character then
			character:PivotTo(if typeof(a) == "CFrame" then a else CFrame.new(a :: Vector3))
		elseif cmd == "give" and player then
			player:SetAttribute(a, b)
		elseif cmd == "coins" and player then
			-- add `a` coins (default 100); returns the new balance
			Game.Data.addCoins(player, tonumber(a) or 100)
			return Game.Data.coins(player)
		elseif cmd == "troll" and player then
			-- add `b` charges (default 3) of troll `a` ("Slap" | "Jumpscare" | "Fart"); returns the count
			Game.Trolls.grant(player, a, tonumber(b) or 3)
			return Game.Data.trollCharges(player, a)
		elseif cmd == "gun" then
			-- gun [Pistol|Rifle|all] [rounds] [player]: the gun(s) for the first player (or the one
			-- named), the pocket set to `rounds` (default: each gun's own load more). "take
			-- [Pistol|Rifle|all] [player]" = lose it (all: the rounds too; try the shop). "where" =
			-- this round's boxes of rounds. "endless [on|off]" = the tester's pistol that never runs
			-- out (TestAmmo), on or off for this session: off, the magazine and R are the real game's.
			-- Returns what they hold.
			if a == "where" then
				return Game.Gun.where()
			elseif a == "endless" and player then
				if b ~= nil then
					player:SetAttribute("TestAmmo", if tostring(b):lower() == "off" then nil else true)
				end
				local pistol = Config.Guns.Pistol
				return string.format(
					"endless %s · pocket %d · magazine %s/%d",
					if player:GetAttribute("TestAmmo") == true then "on" else "off",
					Game.Data.ammo(player),
					tostring(Config.magRounds(player, pistol) or "-"),
					pistol.Mag
				)
			end
			local take = a == "take"
			local which, rounds, name = a, b, c
			if take then
				which, rounds, name = b, nil, c
			end
			if tonumber(which) then
				which, rounds, name = nil, which, rounds -- (gun 30 [player])
			elseif typeof(which) == "string" and which:lower() == "all" then
				which = nil
			elseif typeof(which) == "string" then
				local id = which:sub(1, 1):upper() .. which:sub(2):lower()
				for gid in Config.Guns do -- (FireStaff: any case)
					if gid:lower() == which:lower() then
						id = gid
					end
				end
				if Config.Guns[id] then
					which = id
				else
					which, rounds, name = nil, nil, which -- (gun [player]: maybe a name)
				end
			end
			local who = if typeof(name) == "string" then Players:FindFirstChild(name) else player
			if not who or not who:IsA("Player") then
				return "no such player (or gun)"
			end
			if take then
				Game.Gun.take(who, which)
			else
				Game.Gun.grant(who, which, tonumber(rounds))
			end
			return {
				Pistol = Game.Data.ownsGear(who, "Pistol"),
				Rifle = Game.Data.ownsGear(who, "Rifle"),
				Flamethrower = Game.Data.ownsGear(who, "Flamethrower"), -- (the stream)
				NapalmLauncher = Game.Data.ownsGear(who, "NapalmLauncher"), -- (its own item, 2026-12-13)
				Minigun = Game.Data.ownsGear(who, "Minigun"),
				FireStaff = Game.Data.ownsGear(who, "FireStaff"),
				Belt = who:GetAttribute(Config.Guns.Minigun.AmmoAttr),
				Ammo = Game.Data.ammo(who),
			}
		elseif cmd == "napalm" and player then
			-- napalm [degrees | "monster" ["high"] | Vector3 ["high"] | "count"]: one napalm glob from
			-- player 1's head as if their launcher fired it (no launcher or cooldown needed): `a`
			-- degrees up the way they face (45 by default; -90 straight down), lobbed onto the
			-- teacher (the flat arc; "high": the mortar's), or onto a spot. Waits till it's down (12 s
			-- at most) and returns where, on what, the floor it lit, how long it flew, the patches
			-- burning. "count": globs in the air and patches burning now.
			return Game.Flame.debugLob(player, a, b)
		elseif cmd == "flame" and player then
			-- flame [degrees] [seconds]: player 1's flamethrower as if held down (none needed), from
			-- their head the way they face, `a` degrees up from level (-12 by default: onto the ground
			-- a few strides off), for `b` seconds (1; 5 at most). Returns how far the stream reached,
			-- where it ended, the floor it lit, how many it caught, the patches burning.
			return Game.Flame.debugSpray(player, a, b)
		elseif cmd == "monster" then
			if a == "activate" then
				Game.Monster.activate()
			elseif a == "hunt" then
				Game.Monster.hunt(b)
			elseif a == "say" then
				Game.Monster.say(b)
			elseif a == "shoot" and player then
				-- shoot [Pistol|Rifle] ["head"]: one round from player 1 into the monster (wherever
				-- you stand, no rounds spent; even while he holds you), as a real hit: the sound,
				-- the line, the noise. Returns what it did and the stun meter.
				local id = if typeof(b) == "string" then b:sub(1, 1):upper() .. b:sub(2):lower() else "Pistol"
				local outcome = Game.Gun.debugHit(player, id, c == "head" or b == "head")
				return { Outcome = outcome, Pacing = Game.Monster.pacingReport() }
			elseif a == "stun" and player then
				-- stun [seconds]: stunned now as if player 1 shot him, whatever the hits or the
				-- immunity (with someone in his grip, they tear free)
				local outcome = Game.Monster.forceStun(player, tonumber(b))
				return { Outcome = outcome, Pacing = Game.Monster.pacingReport() }
			elseif a == "down" and player then
				-- down [seconds]: shot to the ground now as if player 1 did it (default 30 s)
				local outcome = Game.Monster.forceDown(player, tonumber(b))
				return { Outcome = outcome, State = Game.Monster.state() }
			elseif a == "grab" and player then
				-- grab: he steps up in front of player 1 and grabs them (to test a shot breaking it)
				return { Grabbed = Game.Monster.debugGrab(player), State = Game.Monster.state() }
			elseif a == "pacing" then
				-- pacing ["rest"|"press"]: the report (stun meter, immunity, each survivor's breather
				-- and drift chance); "rest" = player 1 gets a breather now; "press" = every breather
				-- over and the pressure at full
				return Game.Monster.pacingReport(b, player)
			end
			local m = Game.Monster.model()
			return { State = Game.Monster.state(), Position = m and m:GetPivot().Position, Goal = Game.Monster.goal() }
		elseif cmd == "start" then
			-- start night `a` (Config.DefaultNight when nil) now with everyone in the lobby (bypasses
			-- the trucks + unlocks); b = mode
			Game.Round.forceStart(a or Config.DefaultNight, b)
			return { Mode = Game.Round.mode, Difficulty = Game.Round.difficultyName, Phase = Game.Round.phase }
		elseif cmd == "progress" and player then
			-- set how many nights player 1 has beaten (0 to #Config.Nights): opens nights in the trucks
			player:SetAttribute("NightsBeaten", math.clamp(tonumber(a) or 0, 0, #Config.Nights))
			return player:GetAttribute("NightsBeaten")
		elseif cmd == "tent" and player then
			-- get into truck `a` (1-4; Server.Tents) as if by its door prompt; no `a` = get out
			return Game.Tents.debugJoin(player, tonumber(a))
		elseif cmd == "lives" and player then
			-- set player 1's lives left this night
			player:SetAttribute("Lives", math.max(0, tonumber(a) or 1))
			return player:GetAttribute("Lives")
		elseif cmd == "die" and player then
			-- player 1 is "caught" (ripped apart): uses a life, or ends their night
			Game.Survivors.ripApart(player)
			return player:GetAttribute("Lives")
		elseif cmd == "escape" and player then
			-- player 1 escapes the night now (results + the next-night vote once nobody's left)
			Game.Nights.escape(player)
			return player:GetAttribute("Status")
		elseif cmd == "vote" and player then
			-- player 1's end-of-night vote: "Next" | "Lobby"
			Game.Round.onRequest(player, "EndVote", a)
			return player:GetAttribute("EndVote")
		elseif cmd == "endround" then
			-- end the night now (results + the vote); dying no longer does if you have lives left
			Game.Round.checkEnd(true)
			return Game.Round.phase
		elseif cmd == "round" then
			local gs = Net.gameState()
			return {
				Phase = Game.Round.phase,
				Night = Game.Round.mode,
				Difficulty = Game.Round.difficultyName,
				Lives = player and player:GetAttribute("Lives"),
				Status = player and player:GetAttribute("Status"),
				Tent = player and player:GetAttribute("Tent"),
				NightsBeaten = player and player:GetAttribute("NightsBeaten"),
				EndOption = gs:GetAttribute("EndOption"),
				EndNight = gs:GetAttribute("EndNight"),
				EndChoice = gs:GetAttribute("EndChoice"),
			}
		elseif (cmd == "objective" or cmd == "night") and player then
			-- run the current night's debug helper `a` (Career's: `night career ...`, docs/CAREER.md)
			local night = Game.Round.night()
			local debug = night and night.debug
			local fn = debug and debug[a]
			if fn then
				return fn(player, b, c)
			end
			return Net.gameState():GetAttribute("Stage")
		elseif cmd == "pause" then
			-- hold every minion still for `a` seconds (default 600); "monster" also pauses the monster;
			-- "teacher" pauses only the monster (to test minions in peace)
			local secs = tonumber(a) or 600
			if b == "teacher" then
				Game.Monster.pauseFor(secs)
				return secs
			end
			Game.Minions.pauseFor(secs)
			if b == "monster" then
				Game.Monster.pauseFor(secs)
			end
			return secs
		elseif cmd == "hitminions" then
			-- one hit (as from a friend's bat) on every minion within `a` studs (default 25) of the
			-- first player: tests a finisher being broken off its victim. With `b`, that much damage,
			-- credited to the first player (so a kill drops loot: tests where drops land)
			local p = Players:GetPlayers()[1]
			local r = p and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local n = 0
			for _, m in (workspace:FindFirstChild("Minions") or workspace):GetChildren() do
				local mr = m:IsA("Model") and m.PrimaryPart
				if
					r
					and mr
					and m:GetAttribute("Minion")
					and (mr.Position - r.Position).Magnitude < (tonumber(a) or 25)
				then
					Game.Minions.damage(m, r.Position, tonumber(b) or 1, if b then p else nil)
					n += 1
				end
			end
			return n
		elseif cmd == "steer" then
			-- steer: how every minion is getting about, nearest player 1 first (server/Steer and
			-- Minions' moveTo: straight | path | car = round a parked car | fire = off a fire |
			-- boxed = fire every way | sidestep; "brave" = charging through fire), how long it's been
			-- getting nowhere and the sidesteps that took, and the parked cars and fires Steer knows.
			-- steer fire [n]: a line of n (3) fire patches across the way halfway between player 1 and
			-- the nearest live minion (it should go round). steer ring: a ring round player 1 (no way
			-- round: it circles, then charges through). Patches never hurt players. A car to test
			-- against: `night career parked here`, then `night career spawn creep`.
			local Steer = require(Server.Steer)
			local r = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if (a == "fire" or a == "ring") and r and Game.Flame then
				local spots: { Vector3 } = {}
				if a == "ring" then
					for i = 0, 8 do
						local ang = i / 9 * math.pi * 2
						table.insert(spots, r.Position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 8)
					end
				else
					local near: BasePart? = nil
					local nearD = math.huge
					for _, m in (workspace:FindFirstChild("Minions") or workspace):GetChildren() do
						local mr = m:IsA("Model") and m.PrimaryPart
						if mr and m:GetAttribute("Minion") and m:GetAttribute("MinionState") ~= "Dead" then
							local dd = (mr.Position - r.Position).Magnitude
							if dd < nearD then
								near, nearD = mr, dd
							end
						end
					end
					if not near then
						return "no minion"
					end
					local along = Vector3.new(near.Position.X - r.Position.X, 0, near.Position.Z - r.Position.Z)
					along = if along.Magnitude > 0.1 then along.Unit else Vector3.zAxis
					local across = Vector3.new(-along.Z, 0, along.X)
					local mid = (r.Position + near.Position) / 2
					local n = math.clamp(math.floor(tonumber(b) or 3), 1, 12)
					for i = 1, n do
						table.insert(spots, mid + across * ((i - (n + 1) / 2) * 5.5)) -- (past Flame's merge)
					end
				end
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				local skip: { Instance } = { character :: Instance }
				for _, name in { "Minions", "Flames" } do
					local f = workspace:FindFirstChild(name)
					if f then
						table.insert(skip, f)
					end
				end
				params.FilterDescendantsInstances = skip
				local lit = 0
				for _, p in spots do
					local hit = workspace:Raycast(p + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), params)
					if hit then
						Game.Flame.patch(hit.Position, player)
						lit += 1
					end
				end
				return string.format("%d patches lit (%s)", lit, Steer.report())
			end
			return { Steer = Steer.report(), Minions = Game.Minions.steerReport(r and r.Position) }
		elseif cmd == "walls" then
			-- walls [on|off]: server/Clearance's switch (creatures kept out of walls), to look at a
			-- pack at a wall with it and without. No argument: which it is.
			local Clearance = require(Server.Clearance)
			if a == "on" or a == "off" then
				Clearance.ON = a == "on"
			end
			return "creatures keep out of walls: " .. (if Clearance.ON then "on" else "off")
		elseif cmd == "crowd" then
			-- crowd [on|off]: server/Minions' CROWD switch (creatures don't pile up on each other or on
			-- whoever they're after), to look at a pack with it and without. No argument: which it is.
			return Game.Minions.crowd(if a == "on" then true elseif a == "off" then false else nil)
		elseif cmd == "floating" then
			-- list mid-air part groups under workspace.Map[a] (a night folder) or a given Instance
			local Audit = require(Server.Audit)
			local root = if typeof(a) == "Instance" then a else workspace.Map:FindFirstChild(a or "")
			if not root then
				return "no such root"
			end
			local report, checked = Audit.floating(root, b)
			for _, r in report do
				print(string.format("[floating] %s  at %s  (%d parts)", r.name, tostring(r.position), r.parts))
			end
			print(string.format("[floating] %d floating groups among %d parts in %s", #report, checked, root.Name))
			return #report
		elseif cmd == "selftest" and character then
			-- framework smoke test: a = "minion" | "search" | "cutscene" | "seen"
			local here = character:GetPivot()
			if a == "minion" then
				Game.Minions.define("TestRat", {
					build = function(cf: CFrame): Model
						local m = Instance.new("Model")
						m.Name = "TestRat"
						local r = Instance.new("Part")
						r.Name = "HumanoidRootPart"
						r.Size = Vector3.new(1.6, 1.2, 2.4)
						r.Color = Color3.fromRGB(60, 50, 45)
						r.CFrame = cf
						r.Parent = m
						local hum = Instance.new("Humanoid")
						hum.HipHeight = 0.4
						hum.Parent = m
						m.PrimaryPart = r
						return m
					end,
					health = 2,
					shriek = 0,
				})
				local model = Game.Minions.spawn("TestRat", here * CFrame.new(0, 0, -12))
				return model and model:GetFullName()
			elseif a == "search" then
				local box = Instance.new("Part")
				box.Name = "TestCrate"
				box.Anchored = true
				box.Size = Vector3.new(3, 2, 2)
				box.CFrame = here * CFrame.new(0, -1.5, -5)
				box.Parent = workspace
				Game.Search.container(box, { group = "SelfTest", label = "Test crate", time = 0.2 })
				Game.Search.fill("SelfTest", { { item = "Fuse", n = 2 } })
				return box:GetFullName()
			elseif a == "cutscene" then
				local p = here.Position
				return Game.Nights.cutscene({
					{
						from = CFrame.lookAt(p + Vector3.new(20, 10, 20), p),
						to = CFrame.lookAt(p + Vector3.new(-20, 8, 20), p),
						time = 3,
						text = "Something is watching.",
						fadeIn = true,
					},
					{ from = CFrame.lookAt(p + Vector3.new(0, 4, -10), p), time = 2, fadeOut = true },
				})
			elseif a == "seen" then
				return { Seen = player:GetAttribute("Seen"), State = Game.Monster.state() }
			end
			return "selftest: minion|search|cutscene|seen"
		end
		return "ok"
	end
	hook.Parent = game:GetService("ServerStorage")
end

print("[Server] running")
