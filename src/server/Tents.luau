-- ModuleScript → ServerScriptService.Server.Tents
-- The lobby's party pads. Players are told they are TRUCKS (every notice, sign and panel says
-- truck); the code still calls them tents, and those names are kept on purpose: this module,
-- GameState.Tents, the "Tent" player attribute and the "TentSet" / "TentStart" / "TentLeave"
-- requests (see CLAUDE.md). The rest of this header uses the code's word.
--
-- The lobby's party tents (built by Map/Lobby). Walk in and you're in (until 2026-12-14 the door
-- took you from the ramp and put you on a place inside: DOOR_TAKES_YOU below);
-- jump (SPACE: client/UI/Tents sends "TentLeave"), walk out or press LEAVE to go. Jumping or
-- LEAVE puts you out past the door (with DOOR_TAKES_YOU, that tent won't take you again until
-- you've walked clear of its door, else stepping out would put you straight back in). The first
-- one in is the host, who picks:
--   • the night (one for now, Career; with more, Night N+1 opens once someone in the tent has
--     escaped Night N: Data.nightsBeaten),
--   • the mode (Config.Modes: Easy 3 lives each, Medium 2, Hard 1),
--   • friends only (only the host's Roblox friends can get in) and the party size (1-4),
-- then presses START. After Config.TentCountdown seconds everyone inside leaves together: to
-- their own reserved server in a live game (server/Party), or straight into the night in this
-- server (Studio, a party server's own campfire, or when the teleport can't start).
--
-- Replicated state, for the tent panel (client/UI/Tents): GameState.Tents.<TentN> folders with
--   Name, Index, Host (UserId; 0 = empty), Members ("id,id,..." in join order), Night, Mode,
--   FriendsOnly, MaxPlayers, Countdown (0 = not counting), Launching, Unlocked ("Career,..."),
--   Locks ("<NightId>=<why not>;...");
-- plus each player's "Tent" attribute (the TentN they're in, or nil).
-- Requests: "TentSet" (key, value) and "TentStart" from the host; "TentLeave" from anyone inside.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Tents = {}

type Tent = {
	spec: any, -- Map/Lobby's tent: Id, Name, Base, Width, Depth, Height, Slots, Exit, Prompt...
	id: string,
	folder: Folder,
	members: { Player },
	night: string,
	mode: string,
	friendsOnly: boolean,
	maxPlayers: number,
	countdown: number,
	launching: boolean,
	token: number,
}

local Game
local tents: { Tent } = {}
local tentOf: { [Player]: Tent } = {}
local friendCache: { [string]: boolean } = {}
local friendAsking: { [string]: boolean } = {}
local lastRefusal: { [Player]: number } = {}
-- Just left (or turned away from) this tent: its door doesn't take them again until they're
-- DOOR_CLEAR from it.
local leftDoor: { [Player]: Tent } = {}

-- 2026-12-14, the owner: "in the spawn when im walking in to the truck i get teleported inside of
-- it the first time, we dont want that". The door used to take you from DOOR_REACH out and put
-- you on a place inside the box. Off: you walk up the ramp and in on your own feet, and you're
-- in the party when you're standing in the box (the `inside` test below, as before). A full or
-- friends-only truck still puts you back out at the foot of the ramp. true is the old way.
local DOOR_TAKES_YOU = false
local DOOR_REACH = 3.6 -- studs out from the door (and across it) that count as walking up to it
local DOOR_CLEAR = 8 -- ...and how far away from it you've to get before it takes you again
local gs = Net.gameState()

local WARM = Color3.fromRGB(255, 214, 160)
local NO = Color3.fromRGB(230, 170, 150)

local function notify(p: Player, text: string, color: Color3?)
	if p.Parent == Players then
		Net.Event:FireClient(p, "Notify", text, color or WARM)
	end
end

local function notifyAll(tent: Tent, text: string, color: Color3?)
	for _, p in tent.members do
		notify(p, text, color)
	end
end

-- Friends ------------------------------------------------------------------------------------

-- Are they Roblox friends? nil while Roblox is still being asked (the answer is cached per pair).
local function friends(a: Player, b: Player): boolean?
	if a == b then
		return true
	end
	local key = math.min(a.UserId, b.UserId) .. ":" .. math.max(a.UserId, b.UserId)
	local known = friendCache[key]
	if known ~= nil then
		return known
	end
	if not friendAsking[key] then
		friendAsking[key] = true
		task.spawn(function()
			local ok, yes = pcall(a.IsFriendsWith, a, b.UserId)
			friendCache[key] = ok and yes == true
			friendAsking[key] = nil
		end)
	end
	return nil
end

-- Nights --------------------------------------------------------------------------------------

local function progressOf(list: { Player }): number
	local best = 0
	for _, p in list do
		best = math.max(best, Game.Data.nightsBeaten(p))
	end
	return best
end

-- Why this tent's party can't pick `night` (nil = it can).
local function lockReason(tent: Tent, night: string): string?
	local i = table.find(Config.Nights, night)
	if not i or not Config.isPlayable(night) or not Game.Nights.isBuilt(night) then
		return "Not open yet"
	end
	if #tent.members > Config.partySize(night) then
		return string.format("Up to %d players", Config.partySize(night))
	end
	if i > 1 and not Game.Data.allNightsOpen() and progressOf(tent.members) < i - 1 then
		return "Escape " .. (Config.getDifficulty(Config.Nights[i - 1]).Name or "the night before") .. " first"
	end
	return nil
end

-- A new party's pick: the first night nobody in it has beaten yet (or the last one open).
local function defaultNight(tent: Tent): string
	local want = Config.Nights[math.clamp(progressOf(tent.members) + 1, 1, #Config.Nights)]
	if want and not lockReason(tent, want) then
		return want
	end
	local best = Config.DefaultNight
	for _, n in Config.Nights do
		if not lockReason(tent, n) then
			best = n
		end
	end
	return best
end

-- State -> GameState + the tent in the world --------------------------------------------------

local function publish(tent: Tent)
	local f = tent.folder
	local spec = tent.spec
	local host = tent.members[1]
	local ids = {}
	for _, p in tent.members do
		table.insert(ids, tostring(p.UserId))
	end
	local open, locks = {}, {}
	for _, n in Config.Nights do
		local why = lockReason(tent, n)
		if why then
			table.insert(locks, n .. "=" .. why)
		else
			table.insert(open, n)
		end
	end
	f:SetAttribute("Host", if host then host.UserId else 0)
	f:SetAttribute("Members", table.concat(ids, ","))
	f:SetAttribute("Night", tent.night)
	f:SetAttribute("Mode", tent.mode)
	f:SetAttribute("FriendsOnly", tent.friendsOnly)
	f:SetAttribute("MaxPlayers", tent.maxPlayers)
	f:SetAttribute("Countdown", tent.countdown)
	f:SetAttribute("Launching", tent.launching)
	f:SetAttribute("Unlocked", table.concat(open, ","))
	f:SetAttribute("Locks", table.concat(locks, ";"))

	local sign
	if host then
		local d = Config.getDifficulty(tent.night)
		sign = string.format(
			"%s\n%s · %s\n%d/%d · %s%s",
			string.upper(spec.Name),
			d.Name or tent.night,
			tent.mode,
			#tent.members,
			tent.maxPlayers,
			host.DisplayName,
			if tent.friendsOnly then "\nfriends only" else ""
		)
	else
		sign = string.upper(spec.Name) .. "\nempty"
	end
	if spec.Sign and spec.Sign.Text ~= sign then
		spec.Sign.Text = sign
	end
	spec.Occupied.Enabled = host ~= nil
	local cd = if tent.launching then "LEAVING..." elseif tent.countdown > 0 then "LEAVING IN " .. tent.countdown else ""
	if spec.Countdown.Text ~= cd then
		spec.Countdown.Text = cd
	end
end

-- Membership ---------------------------------------------------------------------------------

local function inside(tent: Tent, pos: Vector3): boolean
	local spec = tent.spec
	local lp = spec.Base:PointToObjectSpace(pos)
	return math.abs(lp.X) < spec.Width / 2 - 1
		and lp.Z > -spec.Depth / 2 - 0.3
		and lp.Z < spec.Depth / 2
		and lp.Y > -1.5
		and lp.Y < spec.Height + 1
end

-- Walking up to the door: within DOOR_REACH in front of it (and a little either side).
local function atDoor(tent: Tent, pos: Vector3): boolean
	local door = tent.spec.Door :: BasePart?
	if not door then
		return false
	end
	local lp = door.CFrame:PointToObjectSpace(pos) -- (the door's -Z is out of the tent)
	return math.abs(lp.X) < door.Size.X / 2 + 0.6 and lp.Z > -DOOR_REACH and lp.Z < 1.5 and math.abs(lp.Y) < 4
end

local function clearOfDoor(tent: Tent, pos: Vector3): boolean
	local door = tent.spec.Door :: BasePart?
	return not door or Vector3.new(pos.X - door.Position.X, 0, pos.Z - door.Position.Z).Magnitude > DOOR_CLEAR
end

local function putOutside(player: Player, tent: Tent)
	leftDoor[player] = tent
	local c = player.Character
	if c and player:GetAttribute("Status") == "Lobby" then
		c:PivotTo(tent.spec.Exit)
	end
end

local function cancelCountdown(tent: Tent, text: string?)
	if tent.countdown <= 0 then
		return
	end
	tent.token += 1
	tent.countdown = 0
	if text then
		notifyAll(tent, text)
	end
end

local function leave(player: Player, tent: Tent, outside: boolean)
	local i = table.find(tent.members, player)
	if not i then
		return
	end
	table.remove(tent.members, i)
	if tentOf[player] == tent then
		tentOf[player] = nil
	end
	if player.Parent == Players then
		player:SetAttribute("Tent", nil)
	end
	leftDoor[player] = tent
	if outside then
		putOutside(player, tent)
	end
	if #tent.members == 0 then
		tent.token += 1
		tent.countdown = 0
		tent.launching = false
	elseif i == 1 then
		cancelCountdown(tent, player.DisplayName .. " left. Countdown stopped.")
		notify(tent.members[1], "You're the host now. Press START when you're ready.")
	end
	if lockReason(tent, tent.night) then
		tent.night = defaultNight(tent)
	end
	publish(tent)
end

-- Why `player` can't get into `tent` right now (nil = they can; false = still checking).
local function joinBlock(player: Player, tent: Tent): (string | boolean)?
	if tent.launching then
		return "That party's already leaving."
	end
	if Game.Party.isWaiting() then
		return "Your party is still arriving..."
	end
	if #tent.members >= tent.maxPlayers then
		return tent.spec.Name .. " is full."
	end
	local host = tent.members[1]
	if host and tent.friendsOnly then
		local yes = friends(host, player)
		if yes == nil then
			return false
		elseif not yes then
			return host.DisplayName .. "'s truck is friends only."
		end
	end
	return nil
end

local function refuse(player: Player, tent: Tent, why: string)
	putOutside(player, tent)
	if os.clock() - (lastRefusal[player] or 0) > 2 then
		lastRefusal[player] = os.clock()
		notify(player, why, NO)
	end
end

local function join(player: Player, tent: Tent, placeInside: boolean)
	local old = tentOf[player]
	if old == tent then
		return
	elseif old then
		leave(player, old, false)
	end
	table.insert(tent.members, player)
	tentOf[player] = tent
	player:SetAttribute("Tent", tent.id)
	if #tent.members == 1 then
		-- A new host: fresh settings.
		tent.mode = Config.DefaultMode
		tent.friendsOnly = false
		tent.night = defaultNight(tent)
		tent.maxPlayers = Config.partySize(tent.night)
		notify(player, "You're the host. Pick a mode, then START.")
	end
	if placeInside then
		local c = player.Character
		local slot = tent.spec.Slots[math.clamp(#tent.members, 1, #tent.spec.Slots)]
		if c and slot then
			c:PivotTo(slot)
		end
	end
	publish(tent)
end

-- At the door: in (to a place inside), or told why not. While Roblox is still saying whether
-- they're the host's friend, once more in a moment.
local function tryJoin(player: Player, tent: Tent)
	if player:GetAttribute("Status") ~= "Lobby" or tentOf[player] == tent then
		return
	end
	local why = joinBlock(player, tent)
	if why == false then
		leftDoor[player] = tent -- (not again from the door meanwhile)
		task.delay(1.5, function()
			if tentOf[player] == tent or player:GetAttribute("Status") ~= "Lobby" then
				return
			end
			local again = joinBlock(player, tent)
			if again == nil then
				join(player, tent, true)
			elseif typeof(again) == "string" then
				refuse(player, tent, again)
			end
		end)
	elseif typeof(why) == "string" then
		refuse(player, tent, why)
	else
		join(player, tent, true)
	end
end

-- Leaving -------------------------------------------------------------------------------------

local function launch(tent: Tent)
	local party = {}
	for _, p in tent.members do
		if p.Parent == Players and p:GetAttribute("Status") == "Lobby" then
			table.insert(party, p)
		end
	end
	tent.countdown = 0
	if #party == 0 then
		publish(tent)
		return
	end
	local settings = { night = tent.night, mode = tent.mode, host = party[1].UserId }
	if Game.Party.tentsTeleport() then
		tent.launching = true
		publish(tent)
		local my = tent.token
		local ok, err = Game.Party.launch(party, settings)
		if ok then
			-- They go over the next few seconds (PlayerRemoving empties the tent). Anyone still
			-- here after a while gets their tent back to try again.
			task.delay(30, function()
				if tent.token == my and tent.launching then
					tent.launching = false
					publish(tent)
					notifyAll(tent, "The trip failed. Press START to retry.")
				end
			end)
			return
		end
		warn("[Tents] teleport failed, starting the night here instead:", err)
		tent.launching = false
	end
	if Game.Round.phase ~= "Lobby" then
		publish(tent)
		notifyAll(tent, "A night's already running here. START again when it ends.")
		return
	end
	for _, p in party do
		leave(p, tent, false)
	end
	if not Game.Round.startParty(party, settings) then
		for _, p in party do
			notify(p, "Couldn't start the night. Try again.", NO)
		end
	end
end

local function start(tent: Tent, host: Player)
	local why = lockReason(tent, tent.night)
	if why then
		notify(host, why, NO)
		return
	end
	if not Game.Party.tentsTeleport() and Game.Round.phase ~= "Lobby" then
		notify(host, "A night's already running here. Wait for it to end.", NO)
		return
	end
	tent.token += 1
	local my = tent.token
	tent.countdown = Config.TentCountdown
	publish(tent)
	task.spawn(function()
		while tent.token == my and tent.countdown > 0 do
			task.wait(1)
			if tent.token ~= my then
				return
			end
			tent.countdown -= 1
			publish(tent)
		end
		if tent.token == my then
			launch(tent)
		end
	end)
end

-- API -----------------------------------------------------------------------------------------

function Tents.onRequest(player: Player, action: string, key: any, value: any)
	local tent = tentOf[player]
	if not tent then
		return
	end
	if action == "TentLeave" then
		if not tent.launching then
			leave(player, tent, true)
		end
		return
	end
	if tent.members[1] ~= player or tent.launching then
		return
	end
	if action == "TentStart" then
		if tent.countdown > 0 then
			cancelCountdown(tent, player.DisplayName .. " stopped the countdown.")
			publish(tent)
		else
			start(tent, player)
		end
	elseif action == "TentSet" and tent.countdown <= 0 then
		if key == "Night" and typeof(value) == "string" and not lockReason(tent, value) then
			-- (the size follows the night: still at the old one's most → the new one's most)
			local was = Config.partySize(tent.night)
			tent.night = value
			local cap = Config.partySize(value)
			tent.maxPlayers = if tent.maxPlayers >= was
				then cap
				else math.clamp(tent.maxPlayers, math.max(1, #tent.members), cap)
		elseif key == "Mode" and typeof(value) == "string" and Config.Modes[value] then
			tent.mode = value
		elseif key == "FriendsOnly" then
			tent.friendsOnly = value == true
		elseif key == "MaxPlayers" and typeof(value) == "number" and value == value then
			tent.maxPlayers = math.clamp(math.floor(value), math.max(1, #tent.members), Config.partySize(tent.night))
		end
		publish(tent)
	end
end

-- A party member's teleport failed for good (server/Party): out of the leaving tent.
function Tents.onTeleportFailed(player: Player)
	local tent = tentOf[player]
	if tent and tent.launching then
		leave(player, tent, true)
	end
end

-- Studio helper: put `player` in tent `index` (as if they'd walked up to its door), or out.
function Tents.debugJoin(player: Player, index: number?): string
	local cur = tentOf[player]
	if not index then
		if cur then
			leave(player, cur, true)
		end
		return "out"
	end
	local tent = tents[index]
	if not tent then
		return "no tent " .. tostring(index)
	end
	local why = joinBlock(player, tent)
	if why then
		return tostring(why)
	end
	join(player, tent, true)
	return tent.id
end

function Tents.init(game_)
	Game = game_
	local lobby = Game.Map and Game.Map.Lobby
	local folder = gs:FindFirstChild("Tents") or Instance.new("Folder")
	folder.Name = "Tents"
	folder.Parent = gs
	for _, spec in (lobby and lobby.Tents) or {} do
		local f = Instance.new("Folder")
		f.Name = spec.Id
		f:SetAttribute("Name", spec.Name)
		f:SetAttribute("Index", spec.Index)
		f.Parent = folder
		local tent: Tent = {
			spec = spec,
			id = spec.Id,
			folder = f,
			members = {},
			night = Config.DefaultNight,
			mode = Config.DefaultMode,
			friendsOnly = false,
			maxPlayers = Config.partySize(Config.DefaultNight),
			countdown = 0,
			launching = false,
			token = 0,
		}
		table.insert(tents, tent)
		publish(tent)
	end

	Players.PlayerRemoving:Connect(function(p)
		local tent = tentOf[p]
		if tent then
			leave(p, tent, false)
		end
		lastRefusal[p] = nil
		leftDoor[p] = nil
	end)
	-- Ask about friendships early, so "friends only" answers at once.
	Players.PlayerAdded:Connect(function(p)
		for _, q in Players:GetPlayers() do
			if q ~= p then
				friends(p, q)
			end
		end
	end)

	-- Who's standing in which tent (5 Hz), and a full refresh every second (night progress loads
	-- late, names, a party server's arrivals...).
	local ticks = 0
	task.spawn(function()
		while true do
			task.wait(0.2)
			ticks += 1
			for _, p in Players:GetPlayers() do
				local cur = tentOf[p]
				local root = Game.Survivors.root(p)
				local here: Tent? = nil
				local door: Tent? = nil
				if root and p:GetAttribute("Status") == "Lobby" then
					local gone = leftDoor[p]
					if gone and clearOfDoor(gone, root.Position) then
						leftDoor[p] = nil
					end
					for _, tent in tents do
						if inside(tent, root.Position) then
							here = tent
							break
						elseif not door and leftDoor[p] ~= tent and atDoor(tent, root.Position) then
							door = tent
						end
					end
				end
				if cur and here ~= cur and not cur.launching then
					leave(p, cur, false)
					cur = nil
				end
				if here and here ~= cur and not cur then
					local why = joinBlock(p, here)
					if why == nil then
						join(p, here, false)
					elseif typeof(why) == "string" then
						refuse(p, here, why)
					end
				elseif DOOR_TAKES_YOU and door and not here and not cur and leftDoor[p] ~= door then
					-- (leftDoor again: `door` was found before the leave() above, which is what
					-- sets it. Without this, walking out of a pad put you straight back in on the
					-- same tick, and only LEAVE got you out.)
					tryJoin(p, door)
				end
			end
			if ticks % 5 == 0 then
				for _, tent in tents do
					publish(tent)
				end
			end
		end
	end)
end

return Tents
