-- ModuleScript → ServerScriptService.Server.Party
-- Moving parties between servers.
--
-- A tent that starts in a live game sends its players to a fresh reserved server of this same
-- place (TeleportService:TeleportAsync, ShouldReserveServer) with TeleportData
--   { Kind = "GigglesParty", Night, Mode, Host, Members = { "<UserId>", ... }, Progress }.
-- That server (Party.isReserved) waits for them at its own campfire, then starts the night at
-- once. After each night its players vote (server/Round) to play on there or to go back to
-- the main lobby: Party.toLobby sends them all to a public server of the place together.
--
-- In Studio nothing teleports (Party.canTeleport): tents start the night in this server, which
-- is also the fallback whenever a teleport can't start. Everyone's data is saved right before
-- they leave, so the next server loads fresh coins and night progress.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage.Shared.Config)
local Net = require(ReplicatedStorage.Shared.Net)

local Party = {}

-- One of our reserved servers (a player-owned private server has an owner).
Party.isReserved = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
-- The teleport data the party arrived with (reserved servers only).
Party.data = nil :: { [string]: any }?

local Game
local gs = Net.gameState()
local waiting = false
-- Someone whose teleport failed on the way: try them again into the same reserved server.
local retries: { [Player]: { options: TeleportOptions, tries: number } } = {}

local WAIT_FOR_PARTY = 30 -- seconds a party server waits for everyone before starting anyway
local WARM = Color3.fromRGB(255, 214, 160)

function Party.canTeleport(): boolean
	return not RunService:IsStudio() and game.PlaceId ~= 0
end

-- Do this server's tents send parties away? (The main lobby in a live game. In Studio, and at a
-- party server's own campfire, they start the night right here instead.)
function Party.tentsTeleport(): boolean
	return Party.canTeleport() and not Party.isReserved
end

-- A party server still gathering its players (its tents stay shut meanwhile).
function Party.isWaiting(): boolean
	return waiting
end

local function progressOf(players: { Player }): { [string]: number }
	local out = {}
	for _, p in players do
		out[tostring(p.UserId)] = Game.Data.nightsBeaten(p)
	end
	return out
end

-- Save everyone before they go (in parallel, at most a few seconds).
local function saveAll(players: { Player })
	local left = #players
	for _, p in players do
		task.spawn(function()
			pcall(Game.Data.save, p)
			left -= 1
		end)
	end
	local t0 = os.clock()
	while left > 0 and os.clock() - t0 < 6 do
		task.wait(0.1)
	end
end

local function teleport(players: { Player }, options: TeleportOptions): (boolean, any)
	-- Saving first yields, and one player who left meanwhile fails the whole call.
	local going = {}
	for _, p in players do
		if p.Parent == Players then
			table.insert(going, p)
		end
	end
	if #going == 0 then
		return false, "nobody left to send"
	end
	return pcall(function()
		return TeleportService:TeleportAsync(game.PlaceId, going, options)
	end)
end

-- A tent's party → its own reserved server. settings = { night, mode, host }. Returns ok, error.
function Party.launch(players: { Player }, settings: { [string]: any }): (boolean, string?)
	if not Party.canTeleport() then
		return false, "teleports are off here"
	end
	local members = {}
	for _, p in players do
		table.insert(members, tostring(p.UserId))
	end
	local data = {
		Kind = "GigglesParty",
		Night = settings.night,
		Mode = settings.mode,
		Host = tostring(settings.host or players[1].UserId),
		Members = members,
		Progress = progressOf(players),
	}
	local options = Instance.new("TeleportOptions")
	options.ShouldReserveServer = true
	options:SetTeleportData(data)
	saveAll(players)
	local ok, result = teleport(players, options)
	if not ok then
		return false, tostring(result)
	end
	local code = result and (result :: any).ReservedServerAccessCode
	if typeof(code) == "string" and code ~= "" then
		local again = Instance.new("TeleportOptions")
		again.ReservedServerAccessCode = code
		again:SetTeleportData(data)
		for _, p in players do
			retries[p] = { options = again, tries = 0 }
		end
	end
	return true, nil
end

-- Everyone back to the main lobby (a public server of this place, all together).
function Party.toLobby(players: { Player }): boolean
	if not Party.canTeleport() or #players == 0 then
		return false
	end
	local options = Instance.new("TeleportOptions")
	options:SetTeleportData({ Kind = "GigglesReturn" })
	saveAll(players)
	local ok, err = teleport(players, options)
	if not ok then
		warn("[Party] back to the lobby failed:", err)
	end
	return ok
end

local function onTeleportFailed(player: Player, result: Enum.TeleportResult, message: string)
	if result == Enum.TeleportResult.IsTeleporting or player.Parent ~= Players then
		return
	end
	local r = retries[player]
	if r and r.tries < 2 then
		r.tries += 1
		task.delay(2, function()
			if player.Parent == Players and retries[player] == r then
				local ok = teleport({ player }, r.options)
				if not ok then
					retries[player] = nil
					onTeleportFailed(player, Enum.TeleportResult.Failure, "the server didn't answer")
				end
			end
		end)
		return
	end
	retries[player] = nil
	warn("[Party] teleport failed for", player.Name, result, message)
	Net.Event:FireClient(player, "Notify", "Couldn't travel: " .. tostring(message), WARM)
	if Game.Tents then
		Game.Tents.onTeleportFailed(player)
	end
end

local function joinData(player: Player): { [string]: any }?
	local ok, jd = pcall(function()
		return player:GetJoinData()
	end)
	local td = ok and typeof(jd) == "table" and jd.TeleportData
	return if typeof(td) == "table" then td else nil
end

-- A party server: wait for the party (or WAIT_FOR_PARTY s), then go straight into the night.
local function gatherAndStart(data: { [string]: any })
	waiting = true
	-- Build the party's night while they gather (this server builds nights on demand), so their
	-- clients are already downloading it at the campfire.
	if typeof(data.Night) == "string" then
		Game.Nights.ensure(data.Night)
	end
	local members = if typeof(data.Members) == "table" then data.Members else {}
	local want = math.max(1, #members)
	local t0 = os.clock()
	while os.clock() - t0 < WAIT_FOR_PARTY do
		-- Here = loaded in: data read (Main's join sets Status after it) and standing at the fire.
		local here = 0
		for _, p in Players:GetPlayers() do
			if
				table.find(members, tostring(p.UserId))
				and p:GetAttribute("Status") == "Lobby"
				and Game.Survivors.root(p)
			then
				here += 1
			end
		end
		gs:SetAttribute("PartyWaiting", string.format("Waiting for your party... (%d/%d)", here, want))
		if here >= want then
			break
		end
		task.wait(0.5)
	end
	task.wait(1)
	gs:SetAttribute("PartyWaiting", "")
	waiting = false
	local started = Game.Round.startParty(Players:GetPlayers(), {
		night = data.Night,
		mode = data.Mode,
		host = tonumber(data.Host),
	})
	if not started then
		warn("[Party] couldn't start the party's night", data.Night, data.Mode)
	end
end

local function onPartyJoin(player: Player)
	if #Players:GetPlayers() > Config.MaxPartySize then
		player:Kick(string.format("This party is full (%d players).", Config.MaxPartySize))
		return
	end
	local td = joinData(player)
	if not td or td.Kind ~= "GigglesParty" then
		return
	end
	-- Their progress as the lobby knew it, in case this server's data load beats its save.
	local progress = typeof(td.Progress) == "table" and td.Progress[tostring(player.UserId)]
	if progress then
		Game.Data.mergeProgress(player, progress)
	end
	if not Party.data then
		Party.data = td
		task.spawn(gatherAndStart, td)
	end
end

function Party.init(game_)
	Game = game_
	gs:SetAttribute("PartyServer", Party.isReserved)
	gs:SetAttribute("Teleports", Party.tentsTeleport())
	gs:SetAttribute("PartyWaiting", "")
	TeleportService.TeleportInitFailed:Connect(function(player, result, message)
		onTeleportFailed(player, result, message)
	end)
	Players.PlayerRemoving:Connect(function(p)
		retries[p] = nil
	end)
	if Party.isReserved then
		Players.PlayerAdded:Connect(onPartyJoin)
		for _, p in Players:GetPlayers() do
			task.spawn(onPartyJoin, p)
		end
	end
end

return Party
